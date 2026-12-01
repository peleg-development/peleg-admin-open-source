RegisterNUICallback('cuffPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:cuffAction', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId, 'cuff')
end)

RegisterNUICallback('cuffAction', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:cuffAction', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId, data.action)
end)

RegisterNUICallback('killPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:killPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('burnPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:burnPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('explodePlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:explodePlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('slapPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:slapPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('openClothing', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:openClothing', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('giveFood', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:giveFood', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('giveWater', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:giveWater', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('deleteCharacter', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:deleteCharacter', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('screenshotPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:screenshotPlayer', function(response)
        if type(response) ~= "table" then
            cb({ status = "error", message = "Screenshot callback timeout" })
            return
        end

        cb(response)
    end, data.playerId)
end)

RegisterNUICallback('getPlayerInventory', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inventory)
        local respInv = (inventory and inventory.items) or {}
        local inventoryMeta = (inventory and inventory.inventoryMeta) or nil
        if inventory then
            SendNUIMessage({
                action = 'updatePlayerInventory',
                inventory = respInv,
                inventoryMeta = inventoryMeta,
                playerId = data.playerId,
                playerName = inventory.playerName
            })
        end
        cb({ status = "ok", inventory = respInv, inventoryMeta = inventoryMeta })
    end, data.playerId, data.isOffline == true, data.identifier)
end)

RegisterNUICallback('getPlayerData', function(data, cb)
    Callbacks.TriggerServerCallback('getPlayerData', function(playerData)
        if playerData then
            SendNUIMessage({
                action = 'updatePlayerData',
                player = playerData
            })
            cb({ status = "ok", player = playerData })
        else
            cb({ status = "error", message = "Failed to get player data" })
        end
    end, data.playerId or nil, data.identifier or nil)
end)

---@param response any
---@return table
local function normalizePlayerCallbackResponse(response)
    if type(response) == "table" then
        return response
    end

    return {
        status = "error",
        message = "No response from server"
    }
end

RegisterNUICallback('addPlayerVehicle', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:addPlayerVehicle', function(response)
        response = normalizePlayerCallbackResponse(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Vehicle added successfully', 'success')
            SendNUIMessage({
                action = 'refreshPlayerVehicles',
                playerId = data.playerId
            })
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to add vehicle: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.playerId, data.model, data.plate, data.garage, data.isOffline == true, data.identifier)
end)

RegisterNUICallback('deletePlayerVehicle', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:deletePlayerVehicle', function(response)
        response = normalizePlayerCallbackResponse(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Vehicle deleted successfully', 'success')
            SendNUIMessage({
                action = 'refreshPlayerVehicles',
                playerId = data.playerId
            })
        else
            TriggerEvent('peleg-admin:client:notify',
            'Failed to delete vehicle: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.playerId, data.plate, data.isOffline == true, data.identifier)
end)

RegisterNUICallback('getPlayerVehicles', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getPlayerVehicles', function(response)
        response = normalizePlayerCallbackResponse(response)
        if response.status == "ok" then
            SendNUIMessage({
                action = 'updatePlayerVehicles',
                playerId = data.playerId,
                vehicles = response.vehicles
            })
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to get player vehicles: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.playerId, data.isOffline, data.identifier)
end)

RegisterNUICallback('spectatePlayer', function(data, cb)
    -- Prevent self-spectate on client side as an extra guard
    local targetId = tonumber(data.playerId)
    print(("^3[PelegAdmin][NUI] spectatePlayer request targetId=%s self=%s^7"):format(tostring(targetId), tostring(GetPlayerServerId(PlayerId()))))
    if targetId and targetId == GetPlayerServerId(PlayerId()) then
        TriggerEvent('peleg-admin:client:notify', 'Cannot spectate yourself', 'error')
        cb({ status = "error", message = "self" })
        return
    end
    Callbacks.TriggerServerCallback('peleg-admin:spectatePlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('teleportToPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:teleportToPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('teleportPlayerToMe', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:teleportPlayerToMe', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('healPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:healPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('revivePlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:revivePlayer', function(result)
        if result and result.status == "ok" then
            cb({ status = "ok", message = result.message })
        else
            cb({ status = "error", message = result and result.message or "Failed to revive player" })
        end
    end, data.playerId)
end)

RegisterNUICallback('freezePlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:freezePlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

RegisterNUICallback('bringPlayer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:bringPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId)
end)

---@todo - fix this 
RegisterNUICallback('openPlayerInventory', function(data, cb)
    local sys = Config and Config.InventorySystem or 'qb'
    local target = tonumber(data.playerId)
    if not target then cb({ status = "error", message = "invalid id" }); return end
    if sys == 'qb' or sys == 'qbx' then
        if GetResourceState('qb-inventory') == 'started' then
            TriggerEvent('qb-inventory:client:openInventory', 'otherplayer', target)
        elseif GetResourceState('qbx_inventory') == 'started' then
            TriggerEvent('qbx_inventory:client:openOtherPlayerInventory', target)
        else
            Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inv)
                if inv then
                    SendNUIMessage({ action = 'updatePlayerInventory', inventory = inv.items, playerId = target, playerName = inv.playerName })
                end
            end, target)
        end
    elseif sys == 'ox_inv' then
        if GetResourceState('ox_inventory') == 'started' then
            TriggerEvent('ox_inventory:openInventory', 'player', target)
        else
            Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inv)
                if inv then
                    SendNUIMessage({ action = 'updatePlayerInventory', inventory = inv.items, playerId = target, playerName = inv.playerName })
                end
            end, target)
        end
    elseif sys == 'qs_inv' then
        if GetResourceState('qs-inventory') == 'started' then
            TriggerEvent('qs-inventory:openInventory', 'player', target)
        else
            Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inv)
                if inv then
                    SendNUIMessage({ action = 'updatePlayerInventory', inventory = inv.items, playerId = target, playerName = inv.playerName })
                end
            end, target)
        end
    elseif sys == 'esx' then
        if GetResourceState('ox_inventory') == 'started' then
            TriggerEvent('ox_inventory:openInventory', 'player', target)
        else
            Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inv)
                if inv then
                    SendNUIMessage({ action = 'updatePlayerInventory', inventory = inv.items, playerId = target, playerName = inv.playerName })
                end
            end, target)
        end
    else
        Callbacks.TriggerServerCallback('peleg-admin:getPlayerInventory', function(inv)
            if inv then
                SendNUIMessage({ action = 'updatePlayerInventory', inventory = inv.items, playerId = target, playerName = inv.playerName })
            end
        end, target)
    end
    cb({ status = "ok" })
end)

RegisterNUICallback('updatePlayerItem', function(data, cb)
    local playerId = tonumber(data.playerId)
    local item = tostring(data.item or '')
    local amount = tonumber(data.amount or 0)
    if not playerId or item == '' or amount == nil then
        cb({ status = 'error', message = 'invalid params' })
        return
    end
    Callbacks.TriggerServerCallback('peleg-admin:updatePlayerItem', function(success, message)
        cb({ status = success and 'ok' or 'error', message = message })
    end, playerId, item, amount)
end)

RegisterNUICallback('removePlayerItem', function(data, cb)
    local playerId = tonumber(data.playerId)
    local item = tostring(data.item or '')
    local amount = tonumber(data.amount or 1)
    if not playerId or item == '' or amount == nil then
        cb({ status = 'error', message = 'invalid params' })
        return
    end
    Callbacks.TriggerServerCallback('peleg-admin:removePlayerItem', function(success, message)
        cb({ status = success and 'ok' or 'error', message = message })
    end, playerId, item, amount)
end)
