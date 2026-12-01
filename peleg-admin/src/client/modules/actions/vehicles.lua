---@class Vehicles
Vehicles = {}

local spawnedVehicles = {}
local currentVehicle = nil
local modOptions = {
    colors = {
        { name = "Black", index = 0 },
        { name = "Graphite", index = 1 },
        { name = "Black Steel", index = 2 },
        { name = "Silver", index = 3 },
        { name = "Blue Silver", index = 4 },
        { name = "Steel Gray", index = 5 },
        { name = "Shadow Silver", index = 6 },
        { name = "Stone Silver", index = 7 },
        { name = "Midnight Silver", index = 8 },
        { name = "Gun Metal", index = 9 },
        { name = "Anthracite Grey", index = 10 },
        { name = "Black Steel", index = 11 },
        { name = "Matte Black", index = 12 },
        { name = "Matte Gray", index = 13 },
        { name = "Matte Light Grey", index = 14 },
        { name = "Util Black", index = 15 },
        { name = "Util Black Poly", index = 16 },
        { name = "Util Dark silver", index = 17 },
        { name = "Util Silver", index = 18 },
        { name = "Util Gun Metal", index = 19 },
        { name = "Util Shadow Silver", index = 20 },
        { name = "Worn Black", index = 21 },
        { name = "Worn Graphite", index = 22 },
        { name = "Worn Silver Grey", index = 23 },
        { name = "Worn Silver", index = 24 },
        { name = "Worn Blue Silver", index = 25 },
        { name = "Worn Shadow Silver", index = 26 },
        { name = "Red", index = 27 },
        { name = "Torino Red", index = 28 },
        { name = "Formula Red", index = 29 },
        { name = "Blaze Red", index = 30 },
        { name = "Grace Red", index = 31 },
        { name = "Garnet Red", index = 32 },
        { name = "Sunset Red", index = 33 },
        { name = "Cabernet Red", index = 34 },
        { name = "Candy Red", index = 35 },
        { name = "Sunrise Orange", index = 36 },
        { name = "Gold", index = 37 },
        { name = "Orange", index = 38 },
        { name = "Blue", index = 64 },
        { name = "Green", index = 53 },
        { name = "Yellow", index = 42 },
        { name = "Purple", index = 145 }
    }
}

---Spawns a vehicle with the given parameters.
---@param modelName string Vehicle model name.
---@param spawnInside boolean Whether to warp the player into the vehicle.
---@param fullUpgrade boolean Whether to apply full upgrades.
---@param customPlate string|nil Custom license plate text.
---@return number|nil The spawned vehicle entity or nil if failed.
function Vehicles.SpawnVehicle(modelName, spawnInside, fullUpgrade, customPlate)
    local modelHash = GetHashKey(modelName)
    if not IsModelInCdimage(modelHash) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle model not found: ' .. modelName, 'error')
        return nil
    end

    RequestModel(modelHash)
    while not HasModelLoaded(modelHash) do Wait(10) end

    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local heading = GetEntityHeading(playerPed)
    local forward = GetEntityForwardVector(playerPed)
    local spawnCoords = vector3(coords.x + forward.x * 5.0, coords.y + forward.y * 5.0, coords.z)

    local vehicle = CreateVehicle(modelHash, spawnCoords.x, spawnCoords.y, spawnCoords.z, heading, true, false)
    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Failed to spawn vehicle', 'error')
        SetModelAsNoLongerNeeded(modelHash)
        return nil
    end

    SetVehicleOnGroundProperly(vehicle)
    SetEntityAsMissionEntity(vehicle, true, true)
    SetModelAsNoLongerNeeded(modelHash)
    SetVehicleDirtLevel(vehicle, 0.0)
    WashDecalsFromVehicle(vehicle, 1.0)

    if customPlate then
        SetVehicleNumberPlateText(vehicle, customPlate)
    end

    if fullUpgrade then
        Vehicles.UpgradeVehicle(vehicle)
    end

    if spawnInside then
        TaskWarpPedIntoVehicle(playerPed, vehicle, -1)
    end

    TriggerServerEvent('peleg-admin:server:logAdminAction', 'vehicle.spawn', modelName)
    TriggerEvent('peleg-admin:client:notify', 'Vehicle spawned: ' .. modelName, 'success')

    table.insert(spawnedVehicles, {
        entity = vehicle,
        model = modelName,
        netId = NetworkGetNetworkIdFromEntity(vehicle)
    })
    currentVehicle = vehicle
    return vehicle
end

---Applies full upgrades to the specified vehicle.
---@param vehicle number Vehicle entity.
---@return boolean True if upgrades were applied.
function Vehicles.UpgradeVehicle(vehicle)
    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    SetVehicleModKit(vehicle, 0)
    SetVehicleMod(vehicle, 11, GetNumVehicleMods(vehicle, 11) - 1, false) -- Engine
    SetVehicleMod(vehicle, 12, GetNumVehicleMods(vehicle, 12) - 1, false) -- Brakes
    SetVehicleMod(vehicle, 13, GetNumVehicleMods(vehicle, 13) - 1, false) -- Transmission
    SetVehicleMod(vehicle, 15, GetNumVehicleMods(vehicle, 15) - 1, false) -- Suspension
    SetVehicleMod(vehicle, 16, GetNumVehicleMods(vehicle, 16) - 1, false) -- Armor
    ToggleVehicleMod(vehicle, 18, true) -- Turbo
    SetVehicleWindowTint(vehicle, 1)
    SetVehicleTyresCanBurst(vehicle, false)
    return true
end

---Repairs the specified vehicle or the vehicle the player is in.
---@param vehicle number|nil Vehicle entity; if nil, uses player's current vehicle.
---@return boolean True if the vehicle was repaired.
function Vehicles.RepairVehicle(vehicle)
    if not vehicle then
        vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        if vehicle == 0 then
            TriggerEvent('peleg-admin:client:notify', 'You are not in a vehicle', 'error')
            return false
        end
    end

    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    SetVehicleFixed(vehicle)
    SetVehicleDirtLevel(vehicle, 0.0)
    SetVehicleUndriveable(vehicle, false)
    WashDecalsFromVehicle(vehicle, 1.0)
    TriggerEvent('peleg-admin:client:notify', 'Vehicle repaired', 'success')
    return true
end

---Deletes the specified vehicle or a nearby vehicle.
---@param vehicle number|nil Vehicle entity; if nil, attempts to delete player's current or nearest vehicle.
---@return boolean True if the vehicle was deleted.
function Vehicles.DeleteVehicle(vehicle)
    if not vehicle then
        vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        if vehicle == 0 then
            local playerPed = PlayerPedId()
            local coords = GetEntityCoords(playerPed)
            vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 5.0, 0, 71)
            if vehicle == 0 then
                TriggerEvent('peleg-admin:client:notify', 'No vehicle found nearby', 'error')
                return false
            end
        end
    end

    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    local model = GetEntityModel(vehicle)
    local modelName = GetDisplayNameFromVehicleModel(model)
    local entity = vehicle
    NetworkRequestControlOfEntity(entity)
    local timeout = 0
    while not NetworkHasControlOfEntity(entity) and timeout < 5000 do
        timeout = timeout + 100
        Wait(100)
    end

    if NetworkHasControlOfEntity(entity) then
        SetEntityAsMissionEntity(entity, true, true)
        DeleteVehicle(entity)
        if DoesEntityExist(entity) then
            DeleteEntity(entity)
        end
    end

    for i, veh in ipairs(spawnedVehicles) do
        if veh.entity == vehicle then
            table.remove(spawnedVehicles, i)
            break
        end
    end

    if currentVehicle == vehicle then
        currentVehicle = nil
    end

    TriggerEvent('peleg-admin:client:notify', 'Vehicle deleted: ' .. modelName, 'success')
    return true
end

---Sets the vehicle's primary and secondary color.
---@param vehicle number Vehicle entity.
---@param colorIndex number Index referring to modOptions.colors.
---@return boolean True if the color was set.
function Vehicles.SetVehicleColor(vehicle, colorIndex)
    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    local color = modOptions.colors[colorIndex]
    if not color then
        TriggerEvent('peleg-admin:client:notify', 'Invalid color index', 'error')
        return false
    end

    SetVehicleColours(vehicle, color.index, color.index)
    TriggerEvent('peleg-admin:client:notify', 'Vehicle color set to ' .. color.name, 'success')
    return true
end

---Retrieves the current vehicle entity.
---@return number|nil
function Vehicles.GetCurrentVehicle()
    return currentVehicle
end

---Retrieves a table of all spawned vehicles.
---@return table
function Vehicles.GetSpawnedVehicles()
    return spawnedVehicles
end

---Freezes or unfreezes the specified vehicle.
---@param vehicle number Vehicle entity.
---@param state boolean True to freeze, false to unfreeze.
---@return boolean True if the operation succeeded.
function Vehicles.FreezeVehicle(vehicle, state)
    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    FreezeEntityPosition(vehicle, state)
    TriggerEvent('peleg-admin:client:notify', state and 'Vehicle frozen' or 'Vehicle unfrozen', 'success')
    return true
end

---Deletes all vehicles within a specified radius.
---@param radius number? The radius to search (default 50.0).
---@return number The count of vehicles deleted.
function Vehicles.CleanAreaVehicles(radius)
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    radius = radius or 50.0
    local vehicles = GetGamePool('CVehicle')
    local count = 0

    for _, vehicle in ipairs(vehicles) do
        if DoesEntityExist(vehicle) then
            local vehCoords = GetEntityCoords(vehicle)
            if #(coords - vehCoords) <= radius and vehicle ~= GetVehiclePedIsIn(playerPed, false) then
                NetworkRequestControlOfEntity(vehicle)
                local timeout = 0
                while not NetworkHasControlOfEntity(vehicle) and timeout < 2000 do
                    timeout = timeout + 100
                    Wait(100)
                end
                if NetworkHasControlOfEntity(vehicle) then
                    SetEntityAsMissionEntity(vehicle, true, true)
                    DeleteVehicle(vehicle)
                    if DoesEntityExist(vehicle) then
                        DeleteEntity(vehicle)
                    end
                    count = count + 1
                end
            end
        end
    end

    TriggerEvent('peleg-admin:client:notify', 'Deleted ' .. count .. ' vehicles in area', 'success')
    return count
end

---Toggles the engine state of the specified vehicle.
---@param vehicle number|nil Vehicle entity; if nil, uses the player's current vehicle.
---@param state boolean|nil Desired engine state; if nil, toggles current state.
---@return boolean True if the engine state was toggled.
function Vehicles.ToggleEngine(vehicle, state)
    if not vehicle then
        vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        if vehicle == 0 then
            TriggerEvent('peleg-admin:client:notify', 'You are not in a vehicle', 'error')
            return false
        end
    end

    if not DoesEntityExist(vehicle) then
        TriggerEvent('peleg-admin:client:notify', 'Vehicle does not exist', 'error')
        return false
    end

    if state == nil then
        state = not GetIsVehicleEngineRunning(vehicle)
    end

    SetVehicleEngineOn(vehicle, state, true, true)
    TriggerEvent('peleg-admin:client:notify', state and 'Engine turned on' or 'Engine turned off', 'success')
    return true
end

