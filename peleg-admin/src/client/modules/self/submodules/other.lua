---@class SelfOptions
SelfOptions = {}


function SelfOptions.Setup(configTable)
    Config = configTable
    return SelfOptions
end

-- Shared local state used across self submodules (including noclip.lua)
local playerState = _G.PelegSelfState
if type(playerState) ~= 'table' then
    playerState = {
        noclip = false,
        godmode = false,
        invisible = false,
        superJump = false,
        fastRun = false,
        infiniteAmmo = false,
        noRagdoll = false,
        nightVision = false,
        thermalVision = false,
        noClipSpeed = 1.0
    }
end
_G.PelegSelfState = playerState

-- Thread references for cleanup
local activeThreads = {
    superJump = nil,
    fastRun = nil,
    infiniteAmmo = nil,
    noRagdoll = nil
}

---@param x number
---@param y number
---@param z number
---@param timeoutMs number
local function loadCollisionAtCoord(x, y, z, timeoutMs)
    RequestCollisionAtCoord(x, y, z)
    RequestAdditionalCollisionAtCoord(x, y, z)

    NewLoadSceneStart(x, y, z, x, y, z, 50.0, 0)
    local deadline = GetGameTimer() + (timeoutMs or 2000)

    while GetGameTimer() < deadline do
        if IsNewLoadSceneLoaded() then
            break
        end

        Wait(0)
        RequestCollisionAtCoord(x, y, z)
        RequestAdditionalCollisionAtCoord(x, y, z)
    end

    NewLoadSceneStop()
end

---@param x number
---@param y number
---@param z number
---@param allowFallbackZ boolean
---@return boolean, number|nil
local function resolveSafeTeleportZ(x, y, z, allowFallbackZ)
    local probeHeights = { 50.0, 100.0, 250.0, 500.0, 750.0, 1000.0 }
    local fallbackZ = tonumber(z) or 0.0

    for i = 1, #probeHeights do
        local probeZ = probeHeights[i]
        loadCollisionAtCoord(x, y, probeZ, 1500)

        local foundGround, groundZ = GetGroundZFor_3dCoord(x, y, probeZ, false)
        if foundGround then
            return true, groundZ + 1.0
        end
    end

    if allowFallbackZ and fallbackZ > 0.0 then
        return true, fallbackZ + 1.0
    end

    return false, nil
end

---@param x number
---@param y number
---@param z number
---@param allowFallbackZ boolean
---@return boolean
local function teleportPlayerSafely(x, y, z, allowFallbackZ)
    local ped = PlayerPedId()
    local foundGround, safeZ = resolveSafeTeleportZ(x, y, z, allowFallbackZ)

    if not foundGround or not safeZ then
        return false
    end

    FreezeEntityPosition(ped, true)
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)
    SetPedCoordsKeepVehicle(ped, x, y, safeZ)
    loadCollisionAtCoord(x, y, safeZ, 2000)
    FreezeEntityPosition(ped, false)
    return true
end

function SelfOptions.Cleanup()
    SelfOptions.ToggleNoClip(false)
    SelfOptions.ToggleGodMode(false)
    SelfOptions.ToggleInvisibility(false)
    SelfOptions.ToggleSuperJump(false)
    SelfOptions.ToggleFastRun(false)
    SelfOptions.ToggleInfiniteAmmo(false)
    SelfOptions.ToggleNoRagdoll(false)
    SelfOptions.ToggleNightVision(false)
    SelfOptions.ToggleThermalVision(false)

    -- Reset player state
    playerState = {
        noclip = false,
        godmode = false,
        invisible = false,
        superJump = false,
        fastRun = false,
        infiniteAmmo = false,
        noRagdoll = false,
        nightVision = false,
        thermalVision = false,
        noClipSpeed = 1.0
    }
    _G.PelegSelfState = playerState

    print("^2[PelegAdmin] SelfOptions cleanup completed^7")
end

--- Reset all states to normal
function SelfOptions.ResetAllStates()
    local ped = PlayerPedId()

    SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
    SetPedMoveRateOverride(ped, 1.0)

    SetPedInfiniteAmmo(ped, false, GetSelectedPedWeapon(ped))

    SetPedCanRagdoll(ped, true)

    SetEntityInvincible(ped, false)
    SetEntityVisible(ped, true, false)
    SetEntityAlpha(ped, 255, false)

    SetNightvision(false)
    SetSeethrough(false)
end

--- Toggle God Mode
---@param enabled boolean
function SelfOptions.ToggleGodMode(enabled)
    playerState.godmode = enabled
    SetEntityInvincible(PlayerPedId(), enabled)
    SetPlayerInvincible(PlayerId(), enabled)
end

--- Toggle Invisibility
---@param enabled boolean
function SelfOptions.ToggleInvisibility(enabled)
    playerState.invisible = enabled
    SetEntityVisible(PlayerPedId(), not enabled, false)

    if enabled then
        SetEntityAlpha(PlayerPedId(), 0, false)
    else
        SetEntityAlpha(PlayerPedId(), 255, false)
    end
end

--- Toggle Super Jump
---@param enabled boolean
function SelfOptions.ToggleSuperJump(enabled)
    playerState.superJump = enabled

    if enabled then
        activeThreads.superJump = CreateThread(function()
            while playerState.superJump do
                Wait(0)
                SetSuperJumpThisFrame(PlayerId())
            end
            activeThreads.superJump = nil
        end)
    end
end

--- Toggle Fast Run
---@param enabled boolean
function SelfOptions.ToggleFastRun(enabled)
    playerState.fastRun = enabled

    if enabled then
        activeThreads.fastRun = CreateThread(function()
            while playerState.fastRun do
                Wait(0)
                SetRunSprintMultiplierForPlayer(PlayerId(), 1.49)
            end
            SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
            SetPedMoveRateOverride(PlayerPedId(), 1.0)
            activeThreads.fastRun = nil
        end)
    else
        SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
        SetPedMoveRateOverride(PlayerPedId(), 1.0)
        -- Force reset sprint state
        SetPedCanPlayAmbientAnims(PlayerPedId(), true)
        SetPedCanSwitchWeapon(PlayerPedId(), true)
    end
end

--- Toggle Infinite Ammo
---@param enabled boolean
function SelfOptions.ToggleInfiniteAmmo(enabled)
    playerState.infiniteAmmo = enabled

    if enabled then
        activeThreads.infiniteAmmo = CreateThread(function()
            while playerState.infiniteAmmo do
                Wait(0)
                local playerPed = PlayerPedId()
                local ped = PlayerPedId()
                local w = GetSelectedPedWeapon(ped)
                if w and w ~= `WEAPON_UNARMED` then
                    SetPedAmmo(ped, w, 250)
                    SetAmmoInClip(ped, w, 250) -- fill mag so HUD updates
                end
                
                SetPedInfiniteAmmo(PlayerPedId(), true, GetSelectedPedWeapon(PlayerPedId()))
            end
            activeThreads.infiniteAmmo = nil
        end)
    else
        SetPedInfiniteAmmo(PlayerPedId(), false, GetSelectedPedWeapon(PlayerPedId()))
    end
end

--- Toggle No Ragdoll
---@param enabled boolean
function SelfOptions.ToggleNoRagdoll(enabled)
    playerState.noRagdoll = enabled

    if enabled then
        activeThreads.noRagdoll = CreateThread(function()
            while playerState.noRagdoll do
                Wait(0)
                SetPedCanRagdoll(PlayerPedId(), false)
            end
            activeThreads.noRagdoll = nil
        end)
    else
        SetPedCanRagdoll(PlayerPedId(), true)
        SetPedToRagdoll(PlayerPedId(), 0, 0, 0, false, false, false)
    end
end

--- Toggle Night Vision
---@param enabled boolean
function SelfOptions.ToggleNightVision(enabled)
    playerState.nightVision = enabled
    SetNightvision(enabled)
end

--- Toggle Thermal Vision
---@param enabled boolean
function SelfOptions.ToggleThermalVision(enabled)
    playerState.thermalVision = enabled
    SetSeethrough(enabled)
end

--- Teleport to Coordinates
---@param x number
---@param y number
---@param z number
function SelfOptions.TeleportToCoords(x, y, z)
    if not teleportPlayerSafely(x, y, z, true) then
        TriggerEvent('peleg-admin:client:notify', 'Could not find a safe place to teleport', 'error')
        return false
    end

    TriggerEvent('peleg-admin:client:notify', 'Teleported to coordinates', 'success')
    return true
end

function SelfOptions.TeleportToWaypoint()
    local waypoint = GetFirstBlipInfoId(8)
    if not DoesBlipExist(waypoint) then
        TriggerEvent('peleg-admin:client:notify', 'Set a waypoint first', 'error')
        return false
    end

    local coords = GetBlipInfoIdCoord(waypoint)
    if not teleportPlayerSafely(coords.x, coords.y, coords.z, false) then
        TriggerEvent('peleg-admin:client:notify', 'Could not find safe ground at the waypoint', 'error')
        return false
    end

    TriggerEvent('peleg-admin:client:notify', 'Teleported to waypoint', 'success')
    return true
end

--- Teleport to Marker
function SelfOptions.TeleportToMarker()
    local waypoint = GetFirstBlipInfoId(1)
    if not DoesBlipExist(waypoint) then
        TriggerEvent('peleg-admin:client:notify', 'Set a marker first', 'error')
        return false
    end

    local coords = GetBlipInfoIdCoord(waypoint)
    if not teleportPlayerSafely(coords.x, coords.y, coords.z, false) then
        TriggerEvent('peleg-admin:client:notify', 'Could not find safe ground at the marker', 'error')
        return false
    end

    TriggerEvent('peleg-admin:client:notify', 'Teleported to marker', 'success')
    return true
end

function SelfOptions.HealPlayer()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetPedArmour(ped, 100)
end

--- Spawn Vehicle
---@param model string
---@param withUpgrades boolean
function SelfOptions.SpawnVehicle(model, withUpgrades)
    local hash = type(model) == 'string' and joaat(model) or model
    if type(hash) ~= 'number' or not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle model not found.', 'error')
        return
    end
    if not pcall(lib.requestModel, hash, 5000) then
        SetModelAsNoLongerNeeded(hash)
        TriggerEvent('peleg-admin:client:notify', 'Vehicle model did not load.', 'error')
        return
    end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local currentVehicle = GetVehiclePedIsIn(ped, false)
    local vehicle = CreateVehicle(hash, coords.x, coords.y, coords.z, GetEntityHeading(ped), true, false)
    if vehicle == 0 or not DoesEntityExist(vehicle) then
        SetModelAsNoLongerNeeded(hash)
        TriggerEvent('peleg-admin:client:notify', 'Failed to spawn vehicle.', 'error')
        return
    end
    if currentVehicle ~= 0 and GetPedInVehicleSeat(currentVehicle, -1) == ped then
        DeleteEntity(currentVehicle)
    end

    if withUpgrades then
        SetVehicleModKit(vehicle, 0)
        SetVehicleMod(vehicle, 11, 3, false) -- Engine
        SetVehicleMod(vehicle, 12, 2, false) -- Brakes
        SetVehicleMod(vehicle, 13, 2, false) -- Transmission
        SetVehicleMod(vehicle, 15, 3, false) -- Suspension
        SetVehicleMod(vehicle, 16, 4, false) -- Armor
        ToggleVehicleMod(vehicle, 18, true)  -- Turbo
        SetVehicleFixed(vehicle)
        SetVehicleDeformationFixed(vehicle)
        SetVehicleUndriveable(vehicle, false)
        SetVehicleEngineOn(vehicle, true, true, true)
    end

    SetPedIntoVehicle(ped, vehicle, -1)

    local playerId = GetPlayerServerId(PlayerId())
    local plate = GetVehicleNumberPlateText(vehicle)
    if plate and plate ~= '' then
        TriggerServerEvent('peleg-admin:server:giveVehicleKeys', {
            vehicle = NetworkGetNetworkIdFromEntity(vehicle),
            playerId = playerId
        })
    end

    SetModelAsNoLongerNeeded(hash)
    TriggerEvent('peleg-admin:client:notify', 'Vehicle spawned.', 'success')
end

---@param vehicleNetId number|nil
function SelfOptions.DeleteVehicle(vehicleNetId)
    local ped = PlayerPedId()
    local vehicle = 0
    local shouldNotify = not vehicleNetId

    if vehicleNetId ~= nil then
        local networkId = math.tointeger(tonumber(vehicleNetId) or 0)
        if not networkId or networkId < 1 or networkId > 65535 then return end
        vehicle = NetworkGetEntityFromNetworkId(networkId)
        if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then return end
    else
        vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle == 0 or not DoesEntityExist(vehicle) then
            local coords = GetEntityCoords(ped)
            vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 10.0, 0, 70)
        end
    end

    if vehicle == 0 or not DoesEntityExist(vehicle) then
        if shouldNotify then
            TriggerEvent('peleg-admin:client:notify', 'No vehicle found nearby', 'error')
        end
        return
    end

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

    if shouldNotify then
        TriggerEvent('peleg-admin:client:notify', DoesEntityExist(vehicle) and 'Failed to delete vehicle' or 'Vehicle deleted', DoesEntityExist(vehicle) and 'error' or 'success')
    end
end

--- Repair Vehicle
function SelfOptions.RepairVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        SetVehicleFixed(vehicle)
        SetVehicleDeformationFixed(vehicle)
        SetVehicleUndriveable(vehicle, false)
        SetVehicleEngineOn(vehicle, true, true, true)
    end
end

--- Repair All Nearby Vehicles
function SelfOptions.RepairAllVehicles()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)

    local vehicles = GetGamePool('CVehicle')
    for _, vehicle in pairs(vehicles) do
        local vehicleCoords = GetEntityCoords(vehicle)
        local distance = #(coords - vehicleCoords)

        if distance <= 50.0 then
            SetVehicleFixed(vehicle)
            SetVehicleDeformationFixed(vehicle)
            SetVehicleUndriveable(vehicle, false)
            SetVehicleEngineOn(vehicle, true, true, true)
        end
    end
end

--- Flip Vehicle
function SelfOptions.FlipVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        local coords = GetEntityCoords(vehicle)
        local heading = GetEntityHeading(vehicle)
        SetEntityCoords(vehicle, coords.x, coords.y, coords.z + 1.0, false, false, false, true)
        SetEntityHeading(vehicle, heading)
    end
end

--- Clean Vehicle
function SelfOptions.CleanVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        SetVehicleDirtLevel(vehicle, 0.0)
        WashDecalsFromVehicle(vehicle, 1.0)
    end
end

--- Toggle Vehicle Engine
function SelfOptions.ToggleVehicleEngine()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        local engineRunning = GetIsVehicleEngineRunning(vehicle)
        SetVehicleEngineOn(vehicle, not engineRunning, false, true)
    end
end

--- Set Vehicle License Plate
---@param plate string
function SelfOptions.SetVehicleLicensePlate(plate)
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        SetVehicleNumberPlateText(vehicle, plate)
    end
end

--- Performance Boost Vehicle
function SelfOptions.PerformanceBoostVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle ~= 0 then
        SetVehicleModKit(vehicle, 0)
        SetVehicleMod(vehicle, 11, 3, false) -- Engine
        SetVehicleMod(vehicle, 12, 2, false) -- Brakes
        SetVehicleMod(vehicle, 13, 2, false) -- Transmission
        SetVehicleMod(vehicle, 15, 3, false) -- Suspension
        ToggleVehicleMod(vehicle, 18, true)  -- Turbo
        SetVehicleFixed(vehicle)
        SetVehicleDeformationFixed(vehicle)
        SetVehicleUndriveable(vehicle, false)
        SetVehicleEngineOn(vehicle, true, true, true)
    end
end

--- Get Player State
---@return table
function SelfOptions.GetPlayerState()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local health = GetEntityHealth(ped)
    local armor = GetPedArmour(ped)

    return {
        noclip = playerState.noclip,
        godmode = playerState.godmode,
        invisible = playerState.invisible,
        superJump = playerState.superJump,
        fastRun = playerState.fastRun,
        infiniteAmmo = playerState.infiniteAmmo,
        noRagdoll = playerState.noRagdoll,
        nightVision = playerState.nightVision,
        thermalVision = playerState.thermalVision,
        noClipSpeed = playerState.noClipSpeed,
        coords = { x = coords.x, y = coords.y, z = coords.z },
        heading = heading,
        health = health,
        armor = armor
    }
end

--- Show Notification
---@param message string
---@param type string
function SelfOptions.ShowNotification(message, type)
    if type == 'success' then
        SetNotificationTextEntry('STRING')
        AddTextComponentString(message)
        DrawNotification(false, false)
    elseif type == 'error' then
        SetNotificationTextEntry('STRING')
        AddTextComponentString('~r~' .. message)
        DrawNotification(false, false)
    end
end
