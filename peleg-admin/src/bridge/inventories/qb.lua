-- QB Framework Inventory Bridge
-- Only load if QB framework is detected
if not (GetResourceState('qb-inventory') == 'started') then
    return
end

local success, QBCore = pcall(function() return exports['qb-core']:GetCoreObject() end)
if not success or not QBCore then
    return
end

--- Give an item to a player (QB Framework).
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean
function Bridge.GiveItem(playerId, itemName, amount)
    if not playerId or not itemName or not amount then return false end
    local Player = QBCore.Functions.GetPlayer(playerId)
    if Player then
        Player.Functions.AddItem(itemName, amount)
        return true
    end
    return false
end

--- Give a weapon to a player (QB Framework).
---@param playerId number
---@param weaponName string
---@param ammo number
---@return boolean
function Bridge.GiveWeapon(playerId, weaponName, ammo)
    if not playerId or not weaponName then return false end
    ammo = ammo or 100
    return Bridge.GiveItem(playerId, weaponName, 1)
end

--- Get player inventory (QB Framework).
---@param playerId number|string Player ID or identifier for offline
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerInventory(playerId, isOffline)
    local items = {}
    
    if not isOffline then
        -- Handle online player inventory
        local Player = QBCore.Functions.GetPlayer(playerId)
        if Player and Player.PlayerData.items then
            for _, item in pairs(Player.PlayerData.items) do
                if item.amount and item.amount > 0 then
                    table.insert(items, {
                        name = item.name,
                        label = item.label,
                        count = item.amount,
                        weight = item.weight or 0.0,
                        type = item.type or "item",
                        slot = item.slot,
                        info = item.info or {},
                        usable = true,
                        rare = false,
                        canRemove = true
                    })
                end
            end
        end
    else
        -- Handle offline player inventory
        local citizenid = playerId
        if type(citizenid) == 'number' then
            -- If it's a number, we need to convert to citizenid
            local result = Database.fetchAll("SELECT citizenid FROM players WHERE id = ?", {citizenid})
            if result and result[1] then
                citizenid = result[1].citizenid
            else
                return items
            end
        end
        
        local result = Database.fetchAll("SELECT inventory FROM players WHERE citizenid = ?", {citizenid})
        if result and result[1] and result[1].inventory then
            local inventory = json.decode(result[1].inventory)
            if inventory then
                for _, item in pairs(inventory) do
                    if item.amount and item.amount > 0 then
                        table.insert(items, {
                            name = item.name,
                            label = item.label or item.name,
                            count = item.amount,
                            weight = item.weight or 0.0,
                            type = item.type or "item",
                            slot = item.slot or 1,
                            info = item.info or {},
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
