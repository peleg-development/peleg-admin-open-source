-- ESX Framework Inventory Bridge
-- Only load if ESX framework is detected
if not (GetResourceState('es_extended') == 'started') then
    return
end

local success, ESX = pcall(function() return exports['es_extended']:getSharedObject() end)
if not success or not ESX then
    return
end

local itemLabelCache = {}

local function getItemLabels(itemNames)
    local missing = {}
    for i = 1, #itemNames do
        local itemName = itemNames[i]
        if itemName and itemName ~= "" and not itemLabelCache[itemName] then
            missing[#missing + 1] = itemName
        end
    end

    if #missing > 0 then
        local placeholders = {}
        for i = 1, #missing do
            placeholders[i] = "?"
        end

        local query = "SELECT name, label FROM items WHERE name IN (" .. table.concat(placeholders, ",") .. ")"
        local rows = Database.fetchAll(query, missing) or {}
        local found = {}

        for i = 1, #rows do
            local row = rows[i]
            if row and row.name then
                itemLabelCache[row.name] = row.label or row.name
                found[row.name] = true
            end
        end

        for i = 1, #missing do
            local itemName = missing[i]
            if not found[itemName] then
                itemLabelCache[itemName] = itemName
            end
        end
    end
end

--- Give an item to a player (ESX Framework).
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean
function Bridge.GiveItem(playerId, itemName, amount)
    if not playerId or not itemName or not amount then return false end
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if xPlayer then
        xPlayer.addInventoryItem(itemName, amount)
        return true
    end
    return false
end

--- Give a weapon to a player (ESX Framework).
---@param playerId number
---@param weaponName string
---@param ammo number
---@return boolean
function Bridge.GiveWeapon(playerId, weaponName, ammo)
    if not playerId or not weaponName then return false end
    ammo = ammo or 100
    return Bridge.GiveItem(playerId, weaponName, 1)
end

--- Get player inventory (ESX Framework).
---@param playerId number|string Player ID or identifier for offline
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerInventory(playerId, isOffline)
    local items = {}
    
    if not isOffline then
        -- Handle online player inventory
        local xPlayer = ESX.GetPlayerFromId(playerId)
        if xPlayer then
            for _, item in pairs(xPlayer.getInventory()) do
                if item.count > 0 then
                    table.insert(items, {
                        name = item.name,
                        label = item.label,
                        count = item.count,
                        weight = item.weight or 0.0,
                        type = item.type or "item",
                        usable = true,
                        rare = false,
                        canRemove = true
                    })
                end
            end
        end
    else
        -- Handle offline player inventory
        local esxIdentifier = playerId
        if type(esxIdentifier) == 'number' then
            -- If it's a number, we need to convert to identifier
            local result = Database.fetchAll("SELECT identifier FROM users WHERE id = ?", {esxIdentifier})
            if result and result[1] then
                esxIdentifier = result[1].identifier
            else
                return items
            end
        end
        
        local result = Database.fetchAll("SELECT * FROM user_inventory WHERE identifier = ?", {esxIdentifier})
        if result and #result > 0 then
            local itemNames = {}
            local seenNames = {}
            for _, item in ipairs(result) do
                if item.name and not seenNames[item.name] then
                    seenNames[item.name] = true
                    itemNames[#itemNames + 1] = item.name
                end
            end
            getItemLabels(itemNames)

            for _, item in ipairs(result) do
                if item.count and item.count > 0 then
                    local itemLabel = itemLabelCache[item.name] or item.name
                    
                    table.insert(items, {
                        name = item.name,
                        label = itemLabel,
                        count = item.count,
                        weight = 0.0, -- Not stored in standard ESX
                        type = "item",
                        usable = true,
                        rare = false,
                        canRemove = true
                    })
                end
            end
        else
            -- ESX occasionally stores inventory in user_inventory2
            local result = Database.fetchAll("SELECT * FROM user_inventory2 WHERE identifier = ?", {esxIdentifier})
            if result and #result > 0 then
                local itemNames = {}
                local seenNames = {}
                for _, item in ipairs(result) do
                    if item.name and not seenNames[item.name] then
                        seenNames[item.name] = true
                        itemNames[#itemNames + 1] = item.name
                    end
                end
                getItemLabels(itemNames)

                for _, item in ipairs(result) do
                    if item.count and item.count > 0 then
                        local itemLabel = itemLabelCache[item.name] or item.name
                        
                        table.insert(items, {
                            name = item.name,
                            label = itemLabel,
                            count = item.count,
                            weight = 0.0,
                            type = "item",
                            usable = true,
                            rare = false,
                            canRemove = true
                        })
                    end
                end
            end
        end
    end
    
    return items
end
