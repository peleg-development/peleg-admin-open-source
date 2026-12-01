--- NUI deleteVehicle
---@param data table
---@param cb function
RegisterNUICallback('deleteVehicle', function(data, cb)
    if data and data.deleteFromDatabase and data.playerId and (data.vehicleId or data.vehiclePlate) then
        TriggerServerEvent('peleg-admin:server:deleteVehicleFromDB', data.playerId, data.vehicleId or 0, data.vehiclePlate or '')
        cb({ status = "ok" })
        return
    end

    -- Default: delete current/nearest vehicle entity
    Callbacks.TriggerServerCallback('peleg-admin:deleteVehicle', function(result)
        local ok = (type(result) == 'table' and (result.status == 'ok' or result[1] == true)) or (result == true)
        cb({ status = ok and "ok" or "error" })
    end)
end)

RegisterNUICallback('spawnVehicleForPlayer', function(data, cb)
    if not data.playerId or not data.vehicleModel then
        cb({ status = "error", message = "Missing player ID or vehicle model" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:giveVehicleToPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId, data.vehicleModel, data.characterId)
end)

RegisterNUICallback('getVehicles', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getVehicles', function(vehicles)
        if vehicles then
            SendNUIMessage({ action = 'updateVehiclesList', vehicles = vehicles })
        end
        cb({ status = "ok" })
    end)
end)

RegisterNUICallback('fixVehicle', function(data, cb)
    if not data.vehicleNetId then
        cb({ status = "error", message = "No vehicle ID provided" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:fixVehicle', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.vehicleNetId)
end)

RegisterNUICallback('deleteRemoteVehicle', function(data, cb)
    if not data.vehicleNetId then
        cb({ status = "error", message = "No vehicle ID provided" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:deleteRemoteVehicle', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.vehicleNetId)
end)

RegisterNUICallback('setVehicleOwner', function(data, cb)
    if not data.vehicleNetId or not data.playerId then
        cb({ status = "error", message = "Missing vehicle ID or player ID" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:setVehicleOwner', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.vehicleNetId, data.playerId)
end)

RegisterNUICallback('spawnVehicleForPlayerLive', function(data, cb)
    local targetId = tonumber(data and data.playerId)
    local model = tostring((data and (data.model or data.vehicleModel)) or '')
    if not targetId or model == '' then
        cb({ status = "error", message = "Missing player ID or vehicle model" })
        return
    end

    TriggerServerEvent('peleg-admin:server:spawnVehicleForPlayerLive', targetId, model)
    cb({ status = "ok" })
end)

RegisterNUICallback('deleteCurrentVehicle', function(data, cb)
    local targetId = tonumber(data and data.playerId)
    if not targetId then
        cb({ status = "error", message = "Missing player ID" })
        return
    end

    TriggerServerEvent('peleg-admin:server:deleteCurrentVehicleForPlayerLive', targetId)
    cb({ status = "ok" })
end)
