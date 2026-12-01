local activeSelfModes = _G.PelegActiveSelfModes or {}
_G.PelegActiveSelfModes = activeSelfModes

local selfModeOrder = {
    'noclip',
    'godmode',
    'invisible',
    'superJump',
    'fastRun',
    'infiniteAmmo',
    'noRagdoll',
    'nightVision',
    'thermalVision'
}

local selfModeLabels = {
    noclip = 'Noclip',
    godmode = 'Godmode',
    invisible = 'Invisible',
    superJump = 'Super Jump',
    fastRun = 'Fast Run',
    infiniteAmmo = 'Infinite Ammo',
    noRagdoll = 'No Ragdoll',
    nightVision = 'Night Vision',
    thermalVision = 'Thermal Vision'
}

local selfModeDisableCallbacks = {
    noclip = 'peleg-admin:toggleNoClip',
    godmode = 'peleg-admin:toggleGodMode',
    invisible = 'peleg-admin:toggleInvisibility',
    superJump = 'peleg-admin:toggleSuperJump',
    fastRun = 'peleg-admin:toggleFastRun',
    infiniteAmmo = 'peleg-admin:toggleInfiniteAmmo',
    noRagdoll = 'peleg-admin:toggleNoRagdoll',
    nightVision = 'peleg-admin:toggleNightVision',
    thermalVision = 'peleg-admin:toggleThermalVision'
}

local function setSelfModeState(mode, enabled)
    if mode then
        activeSelfModes[mode] = enabled == true
    end
end

local function getActiveSelfModes()
    local activeModes = {}
    for i = 1, #selfModeOrder do
        local mode = selfModeOrder[i]
        if activeSelfModes[mode] then
            activeModes[#activeModes + 1] = mode
        end
    end
    return activeModes
end

local lastSelfContextSignature = '__init__'

local function pushSelfModeContextToUi(activeModes)
    local labels = {}
    for i = 1, #activeModes do
        local mode = activeModes[i]
        labels[#labels + 1] = selfModeLabels[mode] or mode
    end

    local signature = (#labels > 0) and table.concat(labels, '|') or '__none__'
    if signature == lastSelfContextSignature then
        return
    end
    lastSelfContextSignature = signature

    SendNUIMessage({
        action = 'selfModeContext',
        enabled = #labels > 0,
        modes = labels
    })
end

CreateThread(function()
    while true do
        local activeModes = getActiveSelfModes()
        if #activeModes == 0 then
            pushSelfModeContextToUi(activeModes)
            Wait(2500)
        else
            pushSelfModeContextToUi(activeModes)
            Wait(0)

            if IsControlJustPressed(0, 38) then
                for i = 1, #activeModes do
                    local mode = activeModes[i]
                    local callbackName = selfModeDisableCallbacks[mode]
                    if callbackName then
                        setSelfModeState(mode, false)
                        Callbacks.TriggerServerCallback(callbackName, function()
                        end, false)
                    end
                end
                TriggerEvent('peleg-admin:client:notify', 'Disabled active self modes', 'success')
            end
        end
    end
end)

RegisterNUICallback('getAllVehicles', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getAllVehicles', function(result)
        if result and result.status == "ok" then
            SendNUIMessage({ action = 'updateVehicleList', vehicles = result.vehicles })
        end
        cb(result or { status = "error" })
    end, data and data.search or '', data and data.limit or 40)
end)

RegisterNUICallback('getVehicleCategories', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getVehicleCategories', function(result)
        if result and result.status == "ok" then
            SendNUIMessage({ action = 'updateVehicleCategories', categories = result.categories })
        end
        cb(result or { status = "error" })
    end)
end)

RegisterNUICallback('getPlayerState', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getPlayerState', function(playerState)
        if playerState then
            SendNUIMessage({ action = 'updatePlayerState', playerState = playerState })
        end
        cb({ status = "ok", playerState = playerState or {} })
    end)
end)

RegisterNUICallback('teleportToCoords', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:teleportToCoords', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.x, data.y, data.z)
end)

RegisterNUICallback('teleportToMarker', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:teleportToMarker', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('teleportToWaypoint', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:teleportToWaypoint', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('deleteAllVehicles', function(data, cb)
    -- Reuse dashboard clear area with huge radius but only vehicles
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local deleted = 0
    CreateThread(function()
        for vehicle in EnumerateVehicles() do
            if DoesEntityExist(vehicle) and vehicle ~= GetVehiclePedIsIn(playerPed, false) then
                SetEntityAsMissionEntity(vehicle, true, true)
                DeleteVehicle(vehicle)
                deleted = deleted + 1
            end
            Wait(0)
        end
    end)
    cb({ status = 'ok', deleted = deleted })
end)

RegisterNUICallback('deleteAllEntities', function(data, cb)
    local playerPed = PlayerPedId()
    local deleted = 0
    CreateThread(function()
        for vehicle in EnumerateVehicles() do
            if DoesEntityExist(vehicle) and vehicle ~= GetVehiclePedIsIn(playerPed, false) then
                SetEntityAsMissionEntity(vehicle, true, true)
                DeleteVehicle(vehicle)
                deleted = deleted + 1
            end
            Wait(0)
        end
        for ped in EnumeratePeds() do
            if DoesEntityExist(ped) and ped ~= playerPed and not IsPedAPlayer(ped) then
                SetEntityAsMissionEntity(ped, true, true)
                DeletePed(ped)
                deleted = deleted + 1
            end
            Wait(0)
        end
        for object in EnumerateObjects() do
            if DoesEntityExist(object) then
                SetEntityAsMissionEntity(object, true, true)
                DeleteObject(object)
                deleted = deleted + 1
            end
            Wait(0)
        end
    end)
    cb({ status = 'ok', deleted = deleted })
end)

RegisterNUICallback('deleteAllObjects', function(data, cb)
    local deleted = 0
    CreateThread(function()
        for object in EnumerateObjects() do
            if DoesEntityExist(object) then
                SetEntityAsMissionEntity(object, true, true)
                DeleteObject(object)
                deleted = deleted + 1
            end
            Wait(0)
        end
    end)
    cb({ status = 'ok', deleted = deleted })
end)

RegisterNUICallback('deleteAllPeds', function(data, cb)
    local playerPed = PlayerPedId()
    local deleted = 0
    CreateThread(function()
        for ped in EnumeratePeds() do
            if DoesEntityExist(ped) and ped ~= playerPed and not IsPedAPlayer(ped) then
                SetEntityAsMissionEntity(ped, true, true)
                DeletePed(ped)
                deleted = deleted + 1
            end
            Wait(0)
        end
    end)
    cb({ status = 'ok', deleted = deleted })
end)

RegisterNUICallback('repairVehicle', function(data, cb)
    local targetId = data and tonumber(data.playerId) or nil
    local selfId = GetPlayerServerId(PlayerId())
    local endpoint = (targetId and targetId > 0 and targetId ~= selfId) and 'peleg-admin:repairPlayerVehicle' or 'peleg-admin:repairVehicle'
    Callbacks.TriggerServerCallback(endpoint, function(success)
        cb({ status = success and "ok" or "error" })
    end, targetId)
end)

RegisterNUICallback('repairAllVehicles', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:repairAllVehicles', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('flipVehicle', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:flipVehicle', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('cleanVehicle', function(data, cb)
    local targetId = data and tonumber(data.playerId) or nil
    local selfId = GetPlayerServerId(PlayerId())
    local endpoint = (targetId and targetId > 0 and targetId ~= selfId) and 'peleg-admin:cleanPlayerVehicle' or 'peleg-admin:cleanVehicle'
    Callbacks.TriggerServerCallback(endpoint, function(success)
        cb({ status = success and "ok" or "error" })
    end, targetId)
end)

RegisterNUICallback('toggleVehicleEngine', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleVehicleEngine', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('setVehicleLicensePlate', function(data, cb)
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then
        TriggerEvent('peleg-admin:client:notify', 'You must be in a vehicle to change the plate.', 'error')
        cb({ status = "error" })
        return
    end

    local currentPlate = vehicle ~= 0 and GetVehicleNumberPlateText(vehicle) or nil

    Callbacks.TriggerServerCallback('peleg-admin:setVehicleLicensePlate', function(result)
        cb({ status = result and result.status or "error" })
    end, data.plate, currentPlate)
end)

RegisterNUICallback('performanceBoostVehicle', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:performanceBoostVehicle', function(success)
        cb({ status = success and "ok" or "error" })
    end)
end)

RegisterNUICallback('setNoClipSpeed', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:setNoClipSpeed', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.speed)
end)

RegisterNUICallback('toggleNoclip', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleNoClip', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleGodmode', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleGodMode', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleInvisible', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleInvisibility', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleSuperJump', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleSuperJump', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleFastRun', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleFastRun', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleInfiniteAmmo', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleInfiniteAmmo', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleNoRagdoll', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleNoRagdoll', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleNightVision', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleNightVision', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)

RegisterNUICallback('toggleThermalVision', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:toggleThermalVision', function(success)
        cb({ status = success and "ok" or "error" })
    end, data.enabled)
end)


--> [Events] <--

-- Self Options events
RegisterNetEvent('peleg-admin:client:toggleGodMode', function(enabled)
    SelfOptions.ToggleGodMode(enabled)
    setSelfModeState('godmode', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleInvisibility', function(enabled)
    SelfOptions.ToggleInvisibility(enabled)
    setSelfModeState('invisible', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleSuperJump', function(enabled)
    SelfOptions.ToggleSuperJump(enabled)
    setSelfModeState('superJump', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleFastRun', function(enabled)
    SelfOptions.ToggleFastRun(enabled)
    setSelfModeState('fastRun', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleInfiniteAmmo', function(enabled)
    SelfOptions.ToggleInfiniteAmmo(enabled)
    setSelfModeState('infiniteAmmo', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleNoRagdoll', function(enabled)
    SelfOptions.ToggleNoRagdoll(enabled)
    setSelfModeState('noRagdoll', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleNightVision', function(enabled)
    SelfOptions.ToggleNightVision(enabled)
    setSelfModeState('nightVision', enabled)
end)

RegisterNetEvent('peleg-admin:client:toggleThermalVision', function(enabled)
    SelfOptions.ToggleThermalVision(enabled)
    setSelfModeState('thermalVision', enabled)
end)

RegisterNetEvent('peleg-admin:client:setNoClipSpeed', function(speed)
    SelfOptions.SetNoClipSpeed(speed)
end)

RegisterNetEvent('peleg-admin:client:teleportToWaypoint', function()
    SelfOptions.TeleportToWaypoint()
end)

RegisterNetEvent('peleg-admin:client:teleportToMarker', function()
    SelfOptions.TeleportToMarker()
end)

RegisterNetEvent('peleg-admin:client:spawnVehicle', function(model, withUpgrades)
    if source ~= 65535 then return end
    SelfOptions.SpawnVehicle(model, withUpgrades)
end)

RegisterNetEvent('peleg-admin:client:deleteVehicle', function(vehicleNetId)
    SelfOptions.DeleteVehicle(vehicleNetId)
end)

RegisterNetEvent('peleg-admin:client:repairVehicle', function()
    SelfOptions.RepairVehicle()
end)

RegisterNetEvent('peleg-admin:client:repairAllVehicles', function()
    SelfOptions.RepairAllVehicles()
end)

RegisterNetEvent('peleg-admin:client:flipVehicle', function()
    SelfOptions.FlipVehicle()
end)

RegisterNetEvent('peleg-admin:client:cleanVehicle', function()
    SelfOptions.CleanVehicle()
end)

RegisterNetEvent('peleg-admin:client:fuelVehicle', function()
    local ped = PlayerPedId()
    if not IsPedInAnyVehicle(ped, false) then
        return
    end

    local vehicle = GetVehiclePedIsIn(ped, false)
    SetVehicleFuelLevel(vehicle, 100.0)
    if Entity and Entity(vehicle) and Entity(vehicle).state then
        Entity(vehicle).state:set('fuel', 100.0, true)
    end
end)

RegisterNetEvent('peleg-admin:client:toggleVehicleEngine', function()
    SelfOptions.ToggleVehicleEngine()
end)

RegisterNetEvent('peleg-admin:client:setVehicleLicensePlate', function(plate)
    SelfOptions.SetVehicleLicensePlate(plate)
end)

RegisterNetEvent('peleg-admin:client:performanceBoostVehicle', function()
    SelfOptions.PerformanceBoostVehicle()
end)
