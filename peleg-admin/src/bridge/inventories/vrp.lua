-- VRP Inventory Bridge
-- Only load if VRP framework is detected
if GetResourceState('vrp') == 'started' and not vRP and type(_G.PelegEnsureVrp) == 'function' then
    pcall(_G.PelegEnsureVrp, false)
end

if not (GetResourceState('vrp') == 'started' and vRP) then
    return
end

if (Config and Config.InventorySystem or 'vrp') ~= 'vrp' then
    return
end

local schemaTableCache = {}
local schemaColumnCache = {}

local function tableExists(tableName)
    if schemaTableCache[tableName] ~= nil then
        return schemaTableCache[tableName]
    end
    if not Database or not Database.scalar then
        schemaTableCache[tableName] = false
        return false
    end

    local count = tonumber(Database.scalar([[
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
    ]], { tableName })) or 0
    local exists = count > 0
    schemaTableCache[tableName] = exists
    return exists
end

local function columnExists(tableName, columnName)
    schemaColumnCache[tableName] = schemaColumnCache[tableName] or {}
    if schemaColumnCache[tableName][columnName] ~= nil then
        return schemaColumnCache[tableName][columnName]
    end
    if not tableExists(tableName) or not Database or not Database.scalar then
        schemaColumnCache[tableName][columnName] = false
        return false
    end

    local count = tonumber(Database.scalar([[
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
    ]], { tableName, columnName })) or 0
    local exists = count > 0
    schemaColumnCache[tableName][columnName] = exists
    return exists
end

local function resolveInventoryUserId(value, isOffline)
    if not value then
        return nil
    end

    if not isOffline then
        local serverId = tonumber(value)
        if not serverId then
            return nil
        end
        local ok, userId = pcall(vRP.getUserId, { serverId })
        if ok and userId ~= nil then
            return tonumber(userId) or userId
        end
        return nil
    end

    local userId = tonumber(value)
    if userId and userId > 0 then
        return math.floor(userId)
    end
    return nil
end

local function pushInventoryItem(items, name, amount, rawItem)
    local itemName = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local count = tonumber(amount) or 0
    if itemName == "" or count <= 0 then
        return
    end

    local entry = {
        name = itemName,
        label = itemName,
        count = count,
        weight = 0.0,
        type = "item",
        usable = true,
        rare = false,
        canRemove = true
    }

    if type(rawItem) == "table" then
        if rawItem.label then
            entry.label = tostring(rawItem.label)
        end
        if rawItem.slot then
            entry.slot = tonumber(rawItem.slot) or rawItem.slot
        end
        if type(rawItem.info) == "table" then
            entry.info = rawItem.info
        elseif type(rawItem.metadata) == "table" then
            entry.info = rawItem.metadata
        elseif type(rawItem.data) == "table" then
            entry.info = rawItem.data
        end
    end

    items[#items + 1] = entry
end

local function decodeInventoryPayload(payload)
    if type(payload) == "string" and payload ~= "" then
        local ok, decoded = pcall(json.decode, payload)
        if ok then
            payload = decoded
        end
    end

    if type(payload) ~= "table" then
        return {}
    end

    if type(payload.inventory) == "table" then
        payload = payload.inventory
    elseif type(payload.items) == "table" then
        payload = payload.items
    elseif type(payload.data) == "table" then
        if type(payload.data.inventory) == "table" then
            payload = payload.data.inventory
        elseif type(payload.data.items) == "table" then
            payload = payload.data.items
        else
            payload = payload.data
        end
    end

    if type(payload) ~= "table" then
        return {}
    end

    local items = {}
    for key, value in pairs(payload) do
        if type(value) == "table" then
            local itemName = value.name or value.item or (type(key) == "string" and key or nil)
            local amount = value.amount or value.count or value.qty or value.quantity or value.num or value.amt
            pushInventoryItem(items, itemName, amount, value)
        elseif type(key) == "string" then
            pushInventoryItem(items, key, value, nil)
        end
    end

    return items
end

local function readOfflineInventoryFromUserData(userId)
    if not Database or not tableExists('vrp_user_data') then
        return {}
    end
    if not (columnExists('vrp_user_data', 'user_id') and columnExists('vrp_user_data', 'dkey') and columnExists('vrp_user_data', 'dvalue')) then
        return {}
    end

    local rows = Database.fetchAll(
        "SELECT dvalue FROM vrp_user_data WHERE user_id = ? AND dkey IN (?, ?, ?, ?) ORDER BY user_id DESC",
        { userId, 'vRP:datatable', 'Datatable', 'vRP:inventory', 'inventory' }
    ) or {}

    for _, row in ipairs(rows) do
        local items = decodeInventoryPayload(row and row.dvalue or nil)
        if #items > 0 then
            return items
        end
    end

    return {}
end

local function readOfflineInventoryFromUsers(userId)
    if not Database or not tableExists('vrp_users') then
        return {}
    end

    local fields = {}
    if columnExists('vrp_users', 'inventory') then fields[#fields + 1] = 'inventory' end
    if columnExists('vrp_users', 'items') then fields[#fields + 1] = 'items' end
    if columnExists('vrp_users', 'data') then fields[#fields + 1] = 'data' end
    if #fields == 0 then
        return {}
    end

    local row = Database.fetchSingle("SELECT " .. table.concat(fields, ", ") .. " FROM vrp_users WHERE id = ? LIMIT 1", { userId })
    if type(row) ~= "table" then
        return {}
    end

    for _, field in ipairs(fields) do
        local items = decodeInventoryPayload(row[field])
        if #items > 0 then
            return items
        end
    end

    return {}
end

--- Give an item to a player (VRP Framework).
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean
function Bridge.GiveItem(playerId, itemName, amount)
    local serverId = tonumber(playerId)
    local userId = resolveInventoryUserId(serverId, false)
    amount = tonumber(amount) or 0

    if not userId or not itemName or amount <= 0 then
        return false
    end
    if not vRP.giveInventoryItem then
        return false
    end

    local ok = pcall(vRP.giveInventoryItem, { userId, itemName, amount, true })
    return ok
end

--- Give a weapon to a player (VRP Framework).
---@param playerId number
---@param weaponName string
---@param ammo number
---@return boolean
function Bridge.GiveWeapon(playerId, weaponName, ammo)
    if not playerId or not weaponName then
        return false
    end
    return Bridge.GiveItem(playerId, weaponName, 1)
end

--- Get player inventory (VRP Framework).
---@param playerId number|string Player ID or identifier for offline lookups
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerInventory(playerId, isOffline)
    local userId = resolveInventoryUserId(playerId, isOffline)
    if not userId then
        return {}
    end

    if not isOffline then
        if vRP.getInventory then
            local ok, inventory = pcall(vRP.getInventory, { userId })
            if ok and type(inventory) == "table" then
                local items = decodeInventoryPayload(inventory)
                if #items > 0 then
                    return items
                end
            end
        end
    end

    local items = readOfflineInventoryFromUserData(userId)
    if #items > 0 then
        return items
    end

    return readOfflineInventoryFromUsers(userId)
end
