AdminVehicles = {}

local lastSpawnAt = {}

local function isVehicleModelReference(model)
    if type(model) == 'string' then
        return #model <= 80 and model:match('^[%w_-]+$') ~= nil
    end

    return type(model) == 'number' and math.tointeger(model) ~= nil
        and model >= -0x80000000 and model <= 0xffffffff
end

function AdminVehicles.RequestSpawn(actor, target, model, withUpgrades)
    actor = math.tointeger(tonumber(actor) or 0)
    if not actor or actor <= 0 or not GetPlayerName(actor) then return false end
    if not Permissions.has_permission(actor, 'vehicle.spawn') then
        TriggerClientEvent('peleg-admin:client:notify', actor, 'You do not have permission to spawn vehicles.', 'error')
        return false
    end

    target = math.tointeger(tonumber(target) or 0)
    if not target or target <= 0 or not GetPlayerName(target) or not isVehicleModelReference(model) then
        TriggerClientEvent('peleg-admin:client:notify', actor, 'Invalid vehicle model or target player.', 'error')
        return false
    end

    local now = GetGameTimer()
    local previous = lastSpawnAt[actor]
    if previous and now >= previous and now - previous < 750 then return false end

    lastSpawnAt[actor] = now
    TriggerClientEvent('peleg-admin:client:spawnVehicle', target, model, withUpgrades == true)

    if Database then
        Database.LogAdminAction(Bridge.GetIdentifier(actor), GetPlayerName(actor), 'vehicle.spawn',
            GetPlayerName(target), 'Requested vehicle: ' .. tostring(model), nil, actor, Bridge.GetIdentifier(target))
    end
    return true
end

AddEventHandler('playerDropped', function()
    local actor = tonumber(source)
    if actor then lastSpawnAt[actor] = nil end
end)

RegisterNetEvent('peleg-admin:server:spawnVehicle', function(model)
    local actor = source
    AdminVehicles.RequestSpawn(actor, actor, model)
end)
