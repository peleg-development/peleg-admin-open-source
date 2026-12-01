---@class SelfOptions
SelfOptions = {}

-- Player states cache
local playerStates = {}

--- Initialize player state
---@param playerId number
function SelfOptions.InitializePlayer(playerId)
    if not playerId then return end

    playerStates[playerId] = {
        noclip = false,
        godmode = false,
        invisible = false,
        superJump = false,
        fastRun = false,
        infiniteAmmo = false,
        noRagdoll = false,
        nightVision = false,
        thermalVision = false,
        noClipSpeed = 1.0,
        lastPosition = { x = 0, y = 0, z = 0 },
        lastHeading = 0
    }
end

--- Get player state
---@param playerId number
---@return table
function SelfOptions.GetPlayerState(playerId)
    if not playerId then return {} end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    local ped = GetPlayerPed(playerId)
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local health = GetEntityHealth(ped)
    local armor = GetPedArmour(ped)

    return {
        noclip = playerStates[playerId].noclip,
        godmode = playerStates[playerId].godmode,
        invisible = playerStates[playerId].invisible,
        superJump = playerStates[playerId].superJump,
        fastRun = playerStates[playerId].fastRun,
        infiniteAmmo = playerStates[playerId].infiniteAmmo,
        noRagdoll = playerStates[playerId].noRagdoll,
        nightVision = playerStates[playerId].nightVision,
        thermalVision = playerStates[playerId].thermalVision,
        noClipSpeed = playerStates[playerId].noClipSpeed,
        coords = { x = coords.x, y = coords.y, z = coords.z },
        heading = heading,
        health = health,
        armor = armor
    }
end

--- Log admin action
---@param playerId number
---@param action string
---@param details string
local function LogAction(playerId, action, details)
    if not Database or not Database.LogAdminAction then return end

    local adminIdentifier = nil
    if Bridge then
        adminIdentifier = Bridge.GetIdentifier(playerId)
    end

    local adminName = GetPlayerName(playerId) or "Unknown"
    local ok, err = pcall(Database.LogAdminAction, adminIdentifier, adminName, action, nil, details)
    if not ok then
        print(('^1[peleg-admin] Failed to log self action %s: %s^7'):format(tostring(action), tostring(err)))
    end
end

---@param playerId number
---@param enabled boolean
function SelfOptions.SetNoClipState(playerId, enabled)
    if not playerId then
        return
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].noclip = enabled == true
end

--- Toggle NoClip
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleNoClip(playerId, enabled)
    if not Permissions.has_permission(playerId, 'self.noclip') then
        print("^1[ERROR] Player " .. playerId .. " does not have noclip permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use NoClip.', 'error')
        return false
    end

    SelfOptions.SetNoClipState(playerId, enabled)
    TriggerClientEvent('peleg-admin:client:toggleNoClip', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_noclip', 'NoClip ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'NoClip ' .. action, 'success')
    return true
end

--- Toggle God Mode
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleGodMode(playerId, enabled)
    if not (Permissions.has_permission(playerId, 'self.godmode') or Permissions.has_permission(playerId, 'dev.godmode')) then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use God Mode.', 'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].godmode = enabled
    TriggerClientEvent('peleg-admin:client:toggleGodMode', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_godmode', 'God Mode ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'God Mode ' .. action, 'success')
    return true
end

--- Toggle Invisibility
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleInvisibility(playerId, enabled)
    if not Permissions.has_permission(playerId, 'dev.invisible') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Invisibility.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].invisible = enabled
    TriggerClientEvent('peleg-admin:client:toggleInvisibility', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_invisibility', 'Invisibility ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Invisibility ' .. action, 'success')
    return true
end

--- Toggle Super Jump
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleSuperJump(playerId, enabled)
    if not Permissions.has_permission(playerId, 'dev.superjump') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Super Jump.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].superJump = enabled
    TriggerClientEvent('peleg-admin:client:toggleSuperJump', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_superjump', 'Super Jump ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Super Jump ' .. action, 'success')
    return true
end

--- Toggle Fast Run
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleFastRun(playerId, enabled)
    if not Permissions.has_permission(playerId, 'dev.fastrun') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Fast Run.', 'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].fastRun = enabled
    TriggerClientEvent('peleg-admin:client:toggleFastRun', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_fastrun', 'Fast Run ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Fast Run ' .. action, 'success')
    return true
end

--- Toggle Infinite Ammo
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleInfiniteAmmo(playerId, enabled)
    if not Permissions.has_permission(playerId, 'self.infiniteammo') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Infinite Ammo.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].infiniteAmmo = enabled
    TriggerClientEvent('peleg-admin:client:toggleInfiniteAmmo', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_infiniteammo', 'Infinite Ammo ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Infinite Ammo ' .. action, 'success')
    return true
end

--- Toggle No Ragdoll
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleNoRagdoll(playerId, enabled)
    if not Permissions.has_permission(playerId, 'self.noragdoll') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use No Ragdoll.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].noRagdoll = enabled
    TriggerClientEvent('peleg-admin:client:toggleNoRagdoll', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_noragdoll', 'No Ragdoll ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'No Ragdoll ' .. action, 'success')
    return true
end

--- Toggle Night Vision
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleNightVision(playerId, enabled)
    if not Permissions.has_permission(playerId, 'self.nightvision') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Night Vision.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].nightVision = enabled
    TriggerClientEvent('peleg-admin:client:toggleNightVision', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_nightvision', 'Night Vision ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Night Vision ' .. action, 'success')
    return true
end

--- Toggle Thermal Vision
---@param playerId number
---@param enabled boolean
function SelfOptions.ToggleThermalVision(playerId, enabled)
    if not Permissions.has_permission(playerId, 'self.thermalvision') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to use Thermal Vision.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].thermalVision = enabled
    TriggerClientEvent('peleg-admin:client:toggleThermalVision', playerId, enabled)

    local action = enabled and 'enabled' or 'disabled'
    LogAction(playerId, 'toggle_thermalvision', 'Thermal Vision ' .. action)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Thermal Vision ' .. action, 'success')
    return true
end

--- Set NoClip Speed
---@param playerId number
---@param speed number
function SelfOptions.SetNoClipSpeed(playerId, speed)
    if not Permissions.has_permission(playerId, 'self.noclip') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to modify NoClip speed.',
            'error')
        return false
    end

    if not playerStates[playerId] then
        SelfOptions.InitializePlayer(playerId)
    end

    playerStates[playerId].noClipSpeed = speed
    TriggerClientEvent('peleg-admin:client:setNoClipSpeed', playerId, speed)

    LogAction(playerId, 'set_noclip_speed', 'NoClip speed set to ' .. speed .. 'x')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'NoClip speed set to ' .. speed .. 'x', 'success')
    return true
end

--- Teleport Player
---@param playerId number
---@param x number
---@param y number
---@param z number
function SelfOptions.TeleportPlayer(playerId, x, y, z)
    if not Permissions.has_permission(playerId, 'player.teleport.to') then
        print("^1[ERROR] Player " .. playerId .. " does not have teleport permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to teleport.', 'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:teleportToCoords', playerId, x, y, z)

    LogAction(playerId, 'teleport', 'Teleported to coordinates: ' .. x .. ', ' .. y .. ', ' .. z)

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Teleported to coordinates', 'success')
    return true
end

--- Teleport to Waypoint
---@param playerId number
function SelfOptions.TeleportToWaypoint(playerId)
    if not Permissions.has_permission(playerId, 'player.teleport.marker') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to teleport.', 'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:teleportToWaypoint', playerId)

    LogAction(playerId, 'teleport_waypoint', 'Teleported to waypoint')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Teleported to waypoint', 'success')
    return true
end

--- Teleport to Marker
---@param playerId number
function SelfOptions.TeleportToMarker(playerId)
    if not Permissions.has_permission(playerId, 'player.teleport.marker') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to teleport.', 'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:teleportToMarker', playerId)

    LogAction(playerId, 'teleport_marker', 'Teleported to marker')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Teleported to marker', 'success')
    return true
end

--- Heal Player
---@param playerId number
function SelfOptions.HealPlayer(playerId)
    if not (Permissions.has_permission(playerId, 'self.heal') or Permissions.has_permission(playerId, 'player.heal')) then
        print("^1[ERROR] Player " .. playerId .. " does not have heal permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to heal.', 'error')
        return false
    end

    if PelegAdminMedical and PelegAdminMedical.ApplyHeal then
        PelegAdminMedical.ApplyHeal(playerId)
    else
        if RevivePlayer then
            RevivePlayer(playerId)
        end
        TriggerClientEvent('peleg-admin:client:healPlayer', playerId)
    end

    LogAction(playerId, 'heal_self', 'Healed self')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'You have been healed', 'success')
    return true
end

--- Revive Player
---@param playerId number
function SelfOptions.RevivePlayer(playerId)
    if not (
        Permissions.has_permission(playerId, 'player.revive')
        or Permissions.has_permission(playerId, 'self.heal')
        or Permissions.has_permission(playerId, 'self.revive')
    ) then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to revive.', 'error')
        return false
    end

    if PelegAdminMedical and PelegAdminMedical.ApplyRevive then
        PelegAdminMedical.ApplyRevive(playerId)
    else
        if RevivePlayer then
            RevivePlayer(playerId)
        else
            TriggerClientEvent('peleg-admin:client:revivePlayer', playerId)
        end
        TriggerClientEvent('peleg-admin:client:healPlayer', playerId)
    end

    LogAction(playerId, 'revive_self', 'Revived self')
    TriggerClientEvent('peleg-admin:client:notify', playerId, 'You have been revived', 'success')
    return true
end

function SelfOptions.SpawnVehicle(playerId, model, withUpgrades)
    return AdminVehicles.RequestSpawn(playerId, playerId, model, withUpgrades)
end

--- Delete Vehicle
---@param playerId number
function SelfOptions.DeleteVehicle(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.delete') then
        print("^1[ERROR] Player " .. playerId .. " does not have vehicles permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to delete vehicles.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:deleteVehicle', playerId)

    LogAction(playerId, 'delete_vehicle', 'Deleted nearby vehicle')
    return true
end

--- Repair Vehicle
---@param playerId number
function SelfOptions.RepairVehicle(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.repair') then
        print("^1[ERROR] Player " .. playerId .. " does not have vehicles permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to repair vehicles.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:repairVehicle', playerId)

    LogAction(playerId, 'repair_vehicle', 'Repaired vehicle')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle repaired', 'success')
    return true
end

--- Repair All Nearby Vehicles
---@param playerId number
function SelfOptions.RepairAllVehicles(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.repair') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to repair vehicles.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:repairAllVehicles', playerId)

    LogAction(playerId, 'repair_all_vehicles', 'Repaired all nearby vehicles')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'All nearby vehicles repaired', 'success')
    return true
end

--- Flip Vehicle
---@param playerId number
function SelfOptions.FlipVehicle(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.flip') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to flip vehicles.', 'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:flipVehicle', playerId)

    LogAction(playerId, 'flip_vehicle', 'Flipped vehicle')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle flipped', 'success')
    return true
end

--- Clean Vehicle
---@param playerId number
function SelfOptions.CleanVehicle(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.clean') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to clean vehicles.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:cleanVehicle', playerId)

    LogAction(playerId, 'clean_vehicle', 'Cleaned vehicle')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle cleaned', 'success')
    return true
end

--- Toggle Vehicle Engine
---@param playerId number
function SelfOptions.ToggleVehicleEngine(playerId)
    if not Permissions.has_permission(playerId, 'vehicle.engine') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to toggle vehicle engine.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:toggleVehicleEngine', playerId)

    LogAction(playerId, 'toggle_vehicle_engine', 'Toggled vehicle engine')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle engine toggled', 'success')
    return true
end

--- Set Vehicle License Plate
---@param playerId number
---@param plate string
---@param currentPlate string|nil
function SelfOptions.SetVehicleLicensePlate(playerId, plate, currentPlate)
    if not Permissions.has_permission(playerId, 'vehicle.licenseplate') then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to set license plates.',
            'error')
        return false
    end

    local newPlate = tostring(plate or ''):gsub("^%s+", ""):gsub("%s+$", "")
    if newPlate == '' then
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'Invalid license plate.', 'error')
        return false
    end

    local previousPlate = tostring(currentPlate or ''):gsub("^%s+", ""):gsub("%s+$", "")
    local persisted = false
    local persistError = nil
    local shouldPersistEsxPlate = GetResourceState('es_extended') == 'started' and Bridge.UpdateVehiclePlateForPlayer ~= nil

    if shouldPersistEsxPlate and previousPlate ~= '' and previousPlate ~= newPlate and Bridge.UpdateVehiclePlateForPlayer then
        persisted, persistError = Bridge.UpdateVehiclePlateForPlayer(playerId, previousPlate, newPlate)
        if not persisted and persistError and persistError ~= 'Vehicle not found in database' then
            TriggerClientEvent('peleg-admin:client:notify', playerId, 'Failed to save license plate: ' .. tostring(persistError), 'error')
            return false
        end
    end

    TriggerClientEvent('peleg-admin:client:setVehicleLicensePlate', playerId, newPlate)

    LogAction(playerId, 'set_license_plate', 'Set vehicle license plate to: ' .. newPlate)

    local message = persisted and ('License plate saved as: ' .. newPlate) or ('License plate set to: ' .. newPlate)
    TriggerClientEvent('peleg-admin:client:notify', playerId, message, 'success')
    return true
end

--- Performance Boost Vehicle
---@param playerId number
function SelfOptions.PerformanceBoostVehicle(playerId)

    if not Permissions.has_permission(playerId, 'vehicle.performance') then
        print("^1[ERROR] Player " .. playerId .. " does not have vehicles permission^7")
        TriggerClientEvent('peleg-admin:client:notify', playerId, 'You do not have permission to boost vehicles.',
            'error')
        return false
    end

    TriggerClientEvent('peleg-admin:client:performanceBoostVehicle', playerId)

    LogAction(playerId, 'performance_boost_vehicle', 'Applied performance boost to vehicle')

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle performance boosted', 'success')
    return true
end

--- Clear Player State
---@param playerId number
function SelfOptions.ClearPlayerState(playerId)
    if playerStates[playerId] then
        playerStates[playerId] = nil
    end
end

RegisterNetEvent('peleg-admin:server:syncNoClipState', function(enabled)
    local src = source
    if not src or src <= 0 then
        return
    end

    if not Permissions.has_permission(src, 'self.noclip') then
        return
    end

    SelfOptions.SetNoClipState(src, enabled == true)
end)
