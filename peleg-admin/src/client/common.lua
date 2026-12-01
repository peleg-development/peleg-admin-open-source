
---@todo - this should be done with a bridge or create a ui for it
RegisterNetEvent('peleg-admin:client:notify', function(message, type)
    SendNUIMessage({ 
        action = 'notification', 
        message = message, 
        type = type or 'info' 
    })
end)


RegisterNetEvent('peleg-admin:client:deleteNearestVehicle', function()
    local ped = PlayerPedId()
    local vehicle = 0
    if IsPedInAnyVehicle(ped, false) then
        vehicle = GetVehiclePedIsIn(ped, false)
    else
        local pos = GetEntityCoords(ped)
        local radius = 7.5
        vehicle = GetClosestVehicle(pos.x, pos.y, pos.z, radius, 0, 71)
    end
    if vehicle ~= 0 and DoesEntityExist(vehicle) then
        if IsPedInVehicle(ped, vehicle, false) then
            TaskLeaveVehicle(ped, vehicle, 16)
            local leaveDeadline = GetGameTimer() + 1500
            while IsPedInVehicle(ped, vehicle, false) and GetGameTimer() < leaveDeadline do
                Wait(0)
            end
        end

        NetworkRequestControlOfEntity(vehicle)
        local controlDeadline = GetGameTimer() + 2000
        while DoesEntityExist(vehicle) and not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < controlDeadline do
            Wait(0)
            NetworkRequestControlOfEntity(vehicle)
        end

        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteVehicle(vehicle)
        if DoesEntityExist(vehicle) then
            DeleteEntity(vehicle)
        end

        TriggerEvent('peleg-admin:client:notify', DoesEntityExist(vehicle) and 'Failed to delete vehicle' or 'Vehicle deleted', DoesEntityExist(vehicle) and 'error' or 'success')
    else
        TriggerEvent('peleg-admin:client:notify', 'No vehicle found nearby', 'error')
    end
end)

RegisterNetEvent('peleg-admin:client:killPlayer', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, 0)
end)

RegisterNetEvent('peleg-admin:client:setArmor', function(amount)
    local armorAmount = math.floor(tonumber(amount) or 100)
    if armorAmount < 0 then armorAmount = 0 end
    if armorAmount > 100 then armorAmount = 100 end
    SetPedArmour(PlayerPedId(), armorAmount)
end)

RegisterNetEvent('peleg-admin:client:freeze', function()
    local playerPed = PlayerPedId()
    local isFrozen = IsPedInAnyVehicle(playerPed, true) and IsEntityPositionFrozen(GetVehiclePedIsIn(playerPed, false)) or IsEntityPositionFrozen(playerPed)
    if isFrozen then
        if IsPedInAnyVehicle(playerPed, true) then
            FreezeEntityPosition(GetVehiclePedIsIn(playerPed, false), false)
        else
            FreezeEntityPosition(playerPed, false)
        end
        TriggerEvent('peleg-admin:client:notify', 'You have been unfrozen', 'success')
    else
        if IsPedInAnyVehicle(playerPed, true) then
            FreezeEntityPosition(GetVehiclePedIsIn(playerPed, false), true)
        else
            FreezeEntityPosition(playerPed, true)
        end
        TriggerEvent('peleg-admin:client:notify', 'You have been frozen', 'info')
    end
end)
RegisterNetEvent('peleg-admin:client:unfreeze', function()
    local playerPed = PlayerPedId()
    if IsPedInAnyVehicle(playerPed, true) then
        FreezeEntityPosition(GetVehiclePedIsIn(playerPed, false), false)
    else
        FreezeEntityPosition(playerPed, false)
    end
end)
RegisterNetEvent('peleg-admin:client:applyBurn', function()
    local ped = PlayerPedId()
    StartEntityFire(ped)
    SetTimeout(5000, function()
        StopEntityFire(ped)
    end)
end)

RegisterNetEvent('peleg-admin:client:explodeAtPlayer', function(targetId)
    local localServerId = GetPlayerServerId(PlayerId())
    if tonumber(targetId) ~= localServerId then
        return
    end

    local targetPed = PlayerPedId()
    if targetPed == 0 or not DoesEntityExist(targetPed) then
        return
    end

    local coords = GetEntityCoords(targetPed)
    AddExplosion(coords.x, coords.y, coords.z, 2, 2.0, true, false, 1.0)
end)

RegisterNetEvent('peleg-admin:client:slap', function()
    local ped = PlayerPedId()
    ApplyForceToEntity(ped, 1, 0.0, 0.0, 50.0, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
end)

RegisterNetEvent('peleg-admin:client:forceRagdoll', function(durationMs)
    local ped = PlayerPedId()
    local duration = tonumber(durationMs) or 6000
    SetPedToRagdoll(ped, duration, duration, 0, false, false, false)
end)

RegisterNetEvent('peleg-admin:client:applyDrunk', function(durationMs)
    local ped = PlayerPedId()
    local duration = math.max(5000, tonumber(durationMs) or 30000)
    local clipset = 'move_m@drunk@verydrunk'

    RequestAnimSet(clipset)
    while not HasAnimSetLoaded(clipset) do
        Wait(0)
    end

    SetPedMovementClipset(ped, clipset, 1.0)
    SetTimecycleModifier('spectator5')
    ShakeGameplayCam('DRUNK_SHAKE', 1.0)

    TriggerEvent('peleg-admin:client:notify', 'You feel dizzy...', 'warning')

    SetTimeout(duration, function()
        if not DoesEntityExist(ped) then
            return
        end
        ResetPedMovementClipset(ped, 1.0)
        ClearTimecycleModifier()
        StopGameplayCamShaking(true)
    end)
end)

RegisterNetEvent('peleg-admin:client:modifyNeeds', function(delta)
    if type(delta) ~= 'table' then
        return
    end

    local function toEsxStatusValue(value)
        local normalized = math.max(0, math.min(100, tonumber(value) or 0))
        return math.floor((normalized / 100) * 1000000)
    end

    if GetResourceState('esx_status') == 'started' then
        if delta.hunger ~= nil then
            TriggerEvent('esx_status:set', 'hunger', toEsxStatusValue(delta.hunger))
        end
        if delta.thirst ~= nil then
            TriggerEvent('esx_status:set', 'thirst', toEsxStatusValue(delta.thirst))
        end
        if delta.stress ~= nil then
            TriggerEvent('esx_status:set', 'stress', toEsxStatusValue(delta.stress))
        end
    end
end)
