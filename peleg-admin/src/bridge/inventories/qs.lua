-- QS Inventory Bridge
-- Only load if qs-inventory is detected
if not (GetResourceState('qs-inventory') == 'started') then
    return
end

--- Give an item to a player (QS Inventory).
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean
function Bridge.GiveItem(playerId, itemName, amount)
    if not playerId or not itemName or not amount then return false end
    local success = exports['qs-inventory']:AddItem(playerId, itemName, amount)
    return success or false
end

--- Give a weapon to a player (QS Inventory).
---@param playerId number
---@param weaponName string
---@param ammo number
---@return boolean
function Bridge.GiveWeapon(playerId, weaponName, ammo)
    if not playerId or not weaponName then return false end
    ammo = ammo or 100
    return Bridge.GiveItem(playerId, weaponName, 1)
end

--- Get player inventory (QS Inventory).
---@param playerId number|string Player ID or identifier for offline
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerInventory(playerId, isOffline)
    local items = {}
    
    if not isOffline then
        -- Handle online player inventory
        local inventory = exports['qs-inventory']:GetInventory(playerId)
        if inventory then
            for _, item in pairs(inventory) do
                if item.amount and item.amount > 0 then
                    table.insert(items, {
                        name = item.name,
                        label = item.label or item.name,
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
        -- Handle offline player inventory for QS
        -- This would need to be adapted based on QS inventory DB structure
        return items -- For now, return empty for offline QS inventory
    end
    
    return items
end
