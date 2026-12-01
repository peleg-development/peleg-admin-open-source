Callbacks.RegisterServerCallback('peleg-admin:getPlayerState', function(source, cb)
    if not Permissions.has_permission(source, 'admin.menu') then
        cb({})
        return
    end
    local playerState = SelfOptions.GetPlayerState(source)
    cb(playerState)
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleNoClip', function(source, cb, enabled)
    local success = SelfOptions.ToggleNoClip(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleGodMode', function(source, cb, enabled)
    local success = SelfOptions.ToggleGodMode(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleInvisibility', function(source, cb, enabled)
    local success = SelfOptions.ToggleInvisibility(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleSuperJump', function(source, cb, enabled)
    local success = SelfOptions.ToggleSuperJump(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleFastRun', function(source, cb, enabled)
    local success = SelfOptions.ToggleFastRun(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleInfiniteAmmo', function(source, cb, enabled)
    local success = SelfOptions.ToggleInfiniteAmmo(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleNoRagdoll', function(source, cb, enabled)
    local success = SelfOptions.ToggleNoRagdoll(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleNightVision', function(source, cb, enabled)
    local success = SelfOptions.ToggleNightVision(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleThermalVision', function(source, cb, enabled)
    local success = SelfOptions.ToggleThermalVision(source, enabled)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:setNoClipSpeed', function(source, cb, speed)
    local success = SelfOptions.SetNoClipSpeed(source, speed)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:teleportToCoords', function(source, cb, x, y, z)
    local success = SelfOptions.TeleportPlayer(source, x, y, z)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:teleportToWaypoint', function(source, cb)
    local success = SelfOptions.TeleportToWaypoint(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:teleportToMarker', function(source, cb)
    local success = SelfOptions.TeleportToMarker(source)
    cb({status = success and "ok" or "error"})
end)

-- Player actions
Callbacks.RegisterServerCallback('peleg-admin:self:healPlayer', function(source, cb)
    local success = SelfOptions.HealPlayer(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:self:revivePlayer', function(source, cb)
    local success = SelfOptions.RevivePlayer(source)
    cb({status = success and "ok" or "error"})
end)

-- Vehicle callbacks
Callbacks.RegisterServerCallback('peleg-admin:spawnVehicle', function(source, cb, model, withUpgrades)
    local success = SelfOptions.SpawnVehicle(source, model, withUpgrades)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:deleteVehicle', function(source, cb)
    local success = SelfOptions.DeleteVehicle(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:repairVehicle', function(source, cb)
    local success = SelfOptions.RepairVehicle(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:repairAllVehicles', function(source, cb)
    local success = SelfOptions.RepairAllVehicles(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:flipVehicle', function(source, cb)
    local success = SelfOptions.FlipVehicle(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:cleanVehicle', function(source, cb)
    local success = SelfOptions.CleanVehicle(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:toggleVehicleEngine', function(source, cb)
    local success = SelfOptions.ToggleVehicleEngine(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:setVehicleLicensePlate', function(source, cb, plate, currentPlate)
    local success = SelfOptions.SetVehicleLicensePlate(source, plate, currentPlate)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:performanceBoostVehicle', function(source, cb)
    local success = SelfOptions.PerformanceBoostVehicle(source)
    cb({status = success and "ok" or "error"})
end)

Callbacks.RegisterServerCallback('peleg-admin:getAllVehicles', function(source, cb, search, limit)
    local vehicles = Bridge.GetAllVehicles() or {}
    local query = tostring(search or ''):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local maxResults = tonumber(limit) or 40
    if maxResults < 1 then maxResults = 1 end
    if maxResults > 200 then maxResults = 200 end

    local filtered = {}
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        local model = tostring(vehicle and vehicle.model or ''):lower()
        local name = tostring(vehicle and vehicle.name or ''):lower()
        local brand = tostring(vehicle and vehicle.brand or ''):lower()
        if query == '' or string.find(model, query, 1, true) or string.find(name, query, 1, true) or string.find(brand, query, 1, true) then
            filtered[#filtered + 1] = vehicle
            if #filtered >= maxResults then
                break
            end
        end
    end

    cb({status = "ok", vehicles = filtered})
end)

Callbacks.RegisterServerCallback('peleg-admin:getVehicleCategories', function(source, cb)
    local categories = Bridge.GetVehicleCategories()
    cb({status = "ok", categories = categories})
end)
