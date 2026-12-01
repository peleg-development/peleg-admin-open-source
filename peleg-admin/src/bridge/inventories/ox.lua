-- OX Inventory Bridge
-- Only load if ox_inventory is detected
if not (GetResourceState('ox_inventory') == 'started') then
    return
end

if (Config and Config.InventorySystem or 'qb') ~= 'ox_inv' then
    return
end

local function trimValue(value)
    if value == nil then
        return ''
    end

    return tostring(value):gsub('^%s+', ''):gsub('%s+$', '')
end

---@param target number|string|table
---@return string|nil
local function resolveOfflineOwner(target)
    if type(target) == 'table' then
        target = target.owner or target.identifier or target.citizenid or target.license
    end

    local owner = trimValue(target)
    if owner ~= '' then
        return owner
    end

    local numeric = tonumber(target)
    if numeric and numeric > 0 then
        return tostring(math.floor(numeric))
    end

    return nil
end

---@param target number|string|table
---@param isOffline boolean
---@return table
local function getInventoryReferences(target, isOffline)
    if not isOffline then
        local serverId = tonumber(target)
        if serverId and serverId > 0 then
            return { serverId }
        end

        return {}
    end

    local owner = resolveOfflineOwner(target)
    if not owner then
        return {}
    end

    return {
        { id = 'player', owner = owner },
        { id = 'inventory', owner = owner }
    }
end

---@param target number|string|table
---@param isOffline boolean
---@param operation fun(ref: number|table): any
---@param isValid fun(result: any): boolean
---@return any
local function withInventoryReference(target, isOffline, operation, isValid)
    local references = getInventoryReferences(target, isOffline)

    for i = 1, #references do
        local reference = references[i]
        local ok, result = pcall(operation, reference)
        if ok and isValid(result) then
            return result
        end
    end

    return nil
end

---@param itemName string
---@return table|nil
local function getItemDefinition(itemName)
    if trimValue(itemName) == '' then
        return nil
    end

    local okSingle, itemData = pcall(function()
        return exports.ox_inventory:Items(itemName)
    end)
    if okSingle and type(itemData) == 'table' then
        return itemData
    end

    local okAll, allItems = pcall(function()
        return exports.ox_inventory:Items()
    end)
    if okAll and type(allItems) == 'table' then
        return allItems[itemName]
    end

    return nil
end

---@param target number|string|table
---@param itemName string
---@param isOffline boolean
---@return number
function Bridge.GetInventoryItemCount(target, itemName, isOffline)
    if trimValue(itemName) == '' then
        return 0
    end

    local count = withInventoryReference(target, isOffline == true, function(reference)
        return exports.ox_inventory:GetItemCount(reference, itemName)
    end, function(result)
        return result ~= nil
    end)

    return tonumber(count) or 0
end

---@param target number|string|table
---@param itemName string
---@param amount number
---@param metadata table|nil
---@param isOffline boolean
---@return boolean
function Bridge.AddInventoryItem(target, itemName, amount, metadata, isOffline)
    amount = tonumber(amount) or 0
    if trimValue(itemName) == '' or amount <= 0 then
        return false
    end

    local result = withInventoryReference(target, isOffline == true, function(reference)
        return exports.ox_inventory:AddItem(reference, itemName, amount, metadata)
    end, function(value)
        return value == true or type(value) == 'table'
    end)

    return result ~= nil
end

---@param target number|string|table
---@param itemName string
---@param amount number
---@param metadata table|nil
---@param isOffline boolean
---@return boolean
function Bridge.RemoveInventoryItem(target, itemName, amount, metadata, isOffline)
    amount = tonumber(amount) or 0
    if trimValue(itemName) == '' or amount <= 0 then
        return false
    end

    local result = withInventoryReference(target, isOffline == true, function(reference)
        return exports.ox_inventory:RemoveItem(reference, itemName, amount, metadata)
    end, function(value)
        return value == true
    end)

    return result == true
end

---@param target number|string|table
---@param isOffline boolean
---@return table|nil
function Bridge.GetPlayerInventoryMeta(target, isOffline)
    local meta = withInventoryReference(target, isOffline == true, function(reference)
        return exports.ox_inventory:GetInventory(reference)
    end, function(value)
        return type(value) == 'table'
    end)

    if type(meta) ~= 'table' then
        return nil
    end

    return {
        totalWeight = tonumber(meta.weight) or 0,
        maxWeight = tonumber(meta.maxWeight) or 0,
        slots = tonumber(meta.slots) or 0
    }
end

--- Give an item to a player (OX Inventory).
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean
function Bridge.GiveItem(playerId, itemName, amount)
    return Bridge.AddInventoryItem(playerId, itemName, amount, nil, false)
end

--- Give a weapon to a player (OX Inventory).
---@param playerId number
---@param weaponName string
---@param ammo number
---@return boolean
function Bridge.GiveWeapon(playerId, weaponName, ammo)
    if not playerId or not weaponName then return false end
    ammo = ammo or 100
    return Bridge.GiveItem(playerId, weaponName, 1)
end

---@param playerId number|string|table -- online: server id; offline: owner identifier (citizenid/license/identifier) or table with one of those
---@param isOffline boolean
---@return table items
function Bridge.GetPlayerInventory(playerId, isOffline)
    local items = {}

    local function push(slot)
        local count = tonumber(slot and (slot.count or slot.quantity)) or 0
        local name = trimValue(slot and slot.name)
        if name == '' or count <= 0 then
            return
        end

        local itemDefinition = getItemDefinition(name)
        local stackWeight = tonumber(slot and slot.weight) or 0.0
        local unitWeight = tonumber(itemDefinition and itemDefinition.weight) or 0.0

        if unitWeight <= 0 and stackWeight > 0 and count > 0 then
            unitWeight = stackWeight / count
        end
        if stackWeight <= 0 and unitWeight > 0 and count > 0 then
            stackWeight = unitWeight * count
        end

        items[#items + 1] = {
            name = name,
            label = slot.label or (itemDefinition and itemDefinition.label) or name,
            count = count,
            weight = unitWeight,
            stackWeight = stackWeight,
            type = (itemDefinition and itemDefinition.type) or slot.type or 'item',
            slot = slot.slot or slot.slotId,
            metadata = slot.metadata or slot.info or {},
            usable = true,
            rare = false,
            canRemove = true
        }
    end

    local slots = nil
    if not isOffline then
        local ox = exports.ox_inventory
        slots = ox.GetInventoryItems and ox:GetInventoryItems(playerId)
        if not slots then
            local inventory = ox:GetInventory(playerId)
            slots = inventory and inventory.items
        end
    else
        local owner = resolveOfflineOwner(playerId)
        if not owner then
            print('^3[Bridge]^7 Offline OX inventory lookup requires an owner identifier (citizenid/license/identifier).')
            return items
        end

        local inventory = withInventoryReference(owner, true, function(reference)
            return exports.ox_inventory:GetInventory(reference)
        end, function(value)
            return type(value) == 'table'
        end)
        if inventory and type(inventory.items) == 'table' then
            slots = inventory.items
        end

        if not slots then
            local rows = MySQL.query.await(
                'SELECT name, data FROM ox_inventory WHERE owner = ? AND name IN (?, ?)',
                { owner, 'player', 'inventory' }
            )

            if not rows or #rows == 0 then
                return items
            end

            slots = {}
            for i = 1, #rows do
                local data = rows[i].data
                if data and data ~= '' then
                    local ok, decoded = pcall(json.decode, data)
                    if ok and type(decoded) == 'table' then
                        local list = decoded.items or decoded
                        if type(list) == 'table' then
                            for key, value in pairs(list) do
                                if type(value) == 'table' then
                                    value.slot = value.slot or (type(key) == 'number' and key or value.slot)
                                    slots[#slots + 1] = value
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if slots then
        for _, slot in pairs(slots) do
            push(slot)
        end
    end

    return items
end
