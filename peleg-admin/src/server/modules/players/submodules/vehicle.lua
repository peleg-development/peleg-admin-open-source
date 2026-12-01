Callbacks.RegisterServerCallback('peleg-admin:deleteRemoteVehicle', function(source, cb, vehicleNetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.delete') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to delete vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    vehicleNetId = math.tointeger(tonumber(vehicleNetId) or 0)
    if not vehicleNetId or vehicleNetId < 1 or vehicleNetId > 65535 then
        cb(false, 'Invalid vehicle ID')
        return
    end

    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then
        cb(false, 'Vehicle not found')
        return
    end

    DeleteEntity(vehicle)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'delete_vehicle', nil, 'Vehicle deleted')
    end

    cb(true, 'Vehicle deleted successfully')
end)

RegisterNetEvent('peleg-admin:server:spawnVehicleForPlayerLive', function(targetId, model)
    AdminVehicles.RequestSpawn(source, targetId, model, true)
end)

RegisterNetEvent('peleg-admin:server:deleteCurrentVehicleForPlayerLive', function(targetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.delete') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to delete vehicles.', 'error')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Invalid target player.', 'error')
        return
    end

    local ped = GetPlayerPed(targetId)
    local vehicle = ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Player is not in a vehicle.', 'error')
        return
    end
    DeleteEntity(vehicle)
    TriggerClientEvent('peleg-admin:client:notify', src, 'Player vehicle deleted.', 'success')
end)


Callbacks.RegisterServerCallback('peleg-admin:giveVehicleToPlayer', function(source, cb, playerId, vehicleModel, characterId)
    local src = source

    if not Permissions.has_permission(src, 'vehicle.give') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to give vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    playerId = tonumber(playerId)
    if (not playerId and not characterId) or not vehicleModel then
        cb(false, 'Invalid player ID or vehicle model')
        return
    end

    local isOnline = playerId and GetPlayerName(tonumber(playerId)) ~= nil

    local success, message

    local status = xpcall(function()
        if isOnline then
            success, message = Bridge.GiveVehicle(playerId, vehicleModel, false, characterId)
        else
            -- Offline give using explicit character identifier
            success, message = Bridge.GiveVehicle(characterId or playerId, vehicleModel, true, characterId)
        end
        return true
    end, function(err)
        success, message = false, "Server error: " .. tostring(err)
        return false
    end)

    if not status then
        cb(false, 'Server error occurred')
        return
    end

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(playerId)

        xpcall(function()
            local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(playerId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'give_vehicle', targetName,
                'Gave vehicle: ' .. vehicleModel, nil, src, targetIdentifier)
        end, function(err)
        end)
    end

    -- Notify the admin
    TriggerClientEvent('peleg-admin:client:notify', src,
        success and 'Vehicle added to player' or 'Failed to add vehicle: ' .. message, success and 'success' or 'error')

    cb(success, success and 'Vehicle added successfully' or 'Failed to add vehicle: ' .. message)
end)


Callbacks.RegisterServerCallback('peleg-admin:getVehicles', function(source, cb)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.list') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view vehicles.', 'error')
        cb(nil)
        return
    end

    local playerPed = GetPlayerPed(src)
    local playerCoords = GetEntityCoords(playerPed)
    local vehicles = {}

    local allVehicles = GetAllVehicles()
    for i = 1, #allVehicles do
        local vehicle = allVehicles[i]
        local vehicleCoords = GetEntityCoords(vehicle)
        local distance = #(playerCoords - vehicleCoords)

        if distance <= 100.0 then
            local model = GetEntityModel(vehicle)
            local modelName = GetDisplayNameFromVehicleModel(model)
            local plate = GetVehicleNumberPlateText(vehicle)
            local networkId = NetworkGetNetworkIdFromEntity(vehicle)
            local owner = Bridge.GetVehicleOwner(vehicle)

            table.insert(vehicles, {
                id = vehicle,
                netId = networkId,
                model = modelName ~= "CARNOTFOUND" and modelName or "Unknown",
                plate = plate,
                owner = owner,
                distance = distance
            })
        end
    end

    table.sort(vehicles, function(a, b)
        return a.distance < b.distance
    end)

    cb(vehicles)
end)


Callbacks.RegisterServerCallback('peleg-admin:fixVehicle', function(source, cb, vehicleNetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.repair') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to repair vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    vehicleNetId = tonumber(vehicleNetId)
    if not vehicleNetId then
        cb(false, 'Invalid vehicle ID')
        return
    end

    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not DoesEntityExist(vehicle) then
        cb(false, 'Vehicle not found')
        return
    end

    TriggerClientEvent('peleg-admin:client:fixVehicle', -1, vehicleNetId)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'fix_vehicle', nil, 'Vehicle fixed')
    end

    cb(true, 'Vehicle repaired successfully')
end)

---@todo check if its even a thing
Callbacks.RegisterServerCallback('peleg-admin:setVehicleOwner', function(source, cb, vehicleNetId, playerId)
    local src = source
    if not Permissions.has_permission(src, 'admin.vehicles.setowner') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to set vehicle owners.', 'error')
        cb(false, 'Permission denied')
        return
    end

    vehicleNetId = tonumber(vehicleNetId)
    playerId = tonumber(playerId)
    if not vehicleNetId or not playerId then
        cb(false, 'Invalid vehicle ID or player ID')
        return
    end

    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not DoesEntityExist(vehicle) then
        cb(false, 'Vehicle not found')
        return
    end

    if not GetPlayerName(playerId) then
        cb(false, 'Player not found')
        return
    end

    local success = Bridge.SetVehicleOwner(playerId, vehicleNetId)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(playerId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'set_vehicle_owner',
            GetPlayerName(targetId) or targetIdentifier, 'Set vehicle owner', nil, src, targetIdentifier)
    end

    cb(success, success and 'Vehicle owner set successfully' or 'Failed to set vehicle owner')
end)

RegisterNetEvent('peleg-admin:server:deleteVehicleFromDB', function(playerId, vehicleId, vehiclePlate)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.remove') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to delete vehicles.', 'error')
        return
    end

    playerId = math.tointeger(tonumber(playerId) or 0)
    if not playerId or playerId < 1 or not GetPlayerName(playerId) then return end
    local deleted, message = Bridge.DeleteVehicleForPlayer(playerId, vehicleId, vehiclePlate, false)
    if not deleted then
        TriggerClientEvent('peleg-admin:client:notify', src, message or 'Vehicle could not be deleted.', 'error')
        return
    end

    local adminIdentifier = Bridge.GetIdentifier(src)
    local adminName = GetPlayerName(src)
    local targetIdentifier = Bridge.GetIdentifier(playerId) or ""
    local targetName = GetPlayerName(playerId) or "Unknown"

    Database.LogAdminAction(
        adminIdentifier,
        adminName,
        'delete_vehicle',
        targetIdentifier,
        ('Deleted vehicle ID: %s, Plate: %s from player: %s'):format(tostring(vehicleId), tostring(vehiclePlate), targetName)
    )

    TriggerClientEvent('peleg-admin:client:notify', src, 'Vehicle deleted from database successfully', 'success')
end)
