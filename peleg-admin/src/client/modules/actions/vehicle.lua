Vehicle = {
    godmode = false,
    frozen = false
}

---Get the vehicle the player is in or near
---@return number|nil vehicleHandle
function Vehicle.GetVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    
    if vehicle == 0 then
        vehicle = GetVehicleInDirection()
    end
    
    return vehicle ~= 0 and vehicle or nil
end

---Get vehicle in direction player is looking
---@return number vehicleHandle
function Vehicle.GetVehicleInDirection()
    local playerPed = PlayerPedId()
    local coordA = GetEntityCoords(playerPed, 1)
    local coordB = GetOffsetFromEntityInWorldCoords(playerPed, 0.0, 5.0, 0.0)
    
    local rayHandle = StartExpensiveSynchronousShapeTestLosProbe(coordA.x, coordA.y, coordA.z, coordB.x, coordB.y, coordB.z, 10, playerPed, 0)
    local _, _, _, _, vehicle = GetShapeTestResult(rayHandle)
    
    return vehicle
end

---Repair the current or nearby vehicle
function Vehicle.Repair()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleUndriveable(vehicle, false)
    SetVehicleEngineOn(vehicle, true, true, false)
end

---Clean the current or nearby vehicle
function Vehicle.Clean()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    SetVehicleDirtLevel(vehicle, 0.0)
end

---Flip the current or nearby vehicle
function Vehicle.Flip()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    local rotation = GetEntityRotation(vehicle, 2)
    SetEntityRotation(vehicle, 0.0, rotation.y, rotation.z, 2, true)
end

---Toggle godmode for the current or nearby vehicle
function Vehicle.ToggleGodmode()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    Vehicle.godmode = not Vehicle.godmode
    
    SetEntityInvincible(vehicle, Vehicle.godmode)
    SetVehicleCanBreak(vehicle, not Vehicle.godmode)
    SetVehicleCanBeVisiblyDamaged(vehicle, not Vehicle.godmode)
    SetVehicleEngineCanDegrade(vehicle, not Vehicle.godmode)
    SetVehicleStrong(vehicle, Vehicle.godmode)
end

---Check if vehicle godmode is enabled
---@return boolean
function Vehicle.IsGodmodeEnabled()
    return Vehicle.godmode
end

---Toggle freeze for the current or nearby vehicle
function Vehicle.ToggleFreeze()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    Vehicle.frozen = not Vehicle.frozen
    
    FreezeEntityPosition(vehicle, Vehicle.frozen)
end

---Check if vehicle is frozen
---@return boolean
function Vehicle.IsFrozen()
    return Vehicle.frozen
end

---Delete the current or nearby vehicle
function Vehicle.Delete()
    local vehicle = Vehicle.GetVehicle()
    if not vehicle then return end
    
    SetEntityAsMissionEntity(vehicle, false, true)
    DeleteVehicle(vehicle)
end
