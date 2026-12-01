local distancePenaltyState = {}
local taskStarts = {}
local pendingWrites = {}

local writeLock = {
    __close = function(lock)
        pendingWrites[lock.license] = nil
    end
}

local function lockPlayerData(license)
    if pendingWrites[license] then return nil end
    local lock = setmetatable({ license = license }, writeLock)
    pendingWrites[license] = lock
    return lock
end

local function isFiniteNumber(value)
    local numberValue = tonumber(value)
    return numberValue ~= nil
        and numberValue == numberValue
        and numberValue ~= math.huge
        and numberValue ~= -math.huge
end

local function normalizeLocation(location)
    if type(location) ~= 'table' then
        return nil
    end

    local x = tonumber(location.x or location[1])
    local y = tonumber(location.y or location[2])
    local z = tonumber(location.z or location[3])
    if not (isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z)) then
        return nil
    end

    local normalized = {
        x = x,
        y = y,
        z = z
    }

    local heading = tonumber(location.h or location.w or location.heading or location[4])
    if isFiniteNumber(heading) then
        normalized.h = heading
    end

    return normalized
end

local function capturePlayerLocation(playerId)
    local ped = GetPlayerPed(playerId)
    if not ped or ped == 0 then
        return nil
    end

    local coords = GetEntityCoords(ped)
    if not coords then
        return nil
    end

    return normalizeLocation({
        x = coords.x,
        y = coords.y,
        z = coords.z,
        h = GetEntityHeading(ped)
    })
end

local function getComserveConfig()
    local cfg = Config and Config.Comserve or {}
    local penaltyCfg = cfg.DistancePenalty or {}
    local clothingCfg = cfg.Clothing or {}

    return {
        enabled = cfg.Enabled ~= false,
        defaultTasks = tonumber(cfg.DefaultTasks) or 10,
        minTasks = tonumber(cfg.MinTasks) or 1,
        maxTasks = tonumber(cfg.MaxTasks) or 250,
        teleportOnAssign = cfg.TeleportOnAssign ~= false,
        teleportEachTask = cfg.TeleportEachTask == true,
        actionDurationMs = tonumber(cfg.ActionDurationMs) or tonumber(cfg.CleanDurationMs) or 4500,
        animationScenario = tostring(cfg.AnimationScenario or 'WORLD_HUMAN_JANITOR'),
        interactionRadius = tonumber(cfg.InteractionRadius) or 2.0,
        maxDistance = tonumber(cfg.MaxDistance) or 140.0,
        locations = cfg.Locations or {},
        returnLocation = normalizeLocation(cfg.ReturnLocation),
        distancePenalty = {
            enabled = penaltyCfg.Enabled == true and (tonumber(penaltyCfg.ExtraTasks) or 0) > 0,
            extraTasks = math.max(1, tonumber(penaltyCfg.ExtraTasks) or 1),
            cooldownMs = math.max(1000, tonumber(penaltyCfg.CooldownMs) or 15000)
        },
        clothing = {
            restoreOnFinish = clothingCfg.RestoreOnFinish ~= false
        }
    }
end

local function getPlayerLicense(playerId)
    if not playerId then return nil end
    local identifiers = GetPlayerIdentifiers(playerId)
    for _, identifier in ipairs(identifiers) do
        if type(identifier) == 'string' and identifier:sub(1, 8) == 'license:' then
            return identifier
        end
    end
    return Bridge.GetIdentifier(playerId)
end

local function clampTasks(tasks, cfg)
    local requested = tonumber(tasks) or cfg.defaultTasks
    if requested < cfg.minTasks then
        requested = cfg.minTasks
    elseif requested > cfg.maxTasks then
        requested = cfg.maxTasks
    end
    return math.floor(requested)
end

local function buildComservePayload(data)
    local cfg = getComserveConfig()
    return {
        active = true,
        reason = tostring(data.reason or 'No reason'),
        remaining = tonumber(data.remaining) or 0,
        total = tonumber(data.total) or tonumber(data.remaining) or 0,
        admin = tostring(data.admin or 'Unknown'),
        assignedAt = tonumber(data.assignedAt) or os.time(),
        applyClothing = data.applyClothing == true,
        teleportOnAssign = cfg.teleportOnAssign,
        teleportEachTask = cfg.teleportEachTask,
        actionDurationMs = cfg.actionDurationMs,
        cleanDurationMs = cfg.actionDurationMs,
        animationScenario = cfg.animationScenario,
        interactionRadius = cfg.interactionRadius,
        maxDistance = cfg.maxDistance,
        locations = cfg.locations
    }
end

local function pushRefreshPlayerData(playerId)
    if not playerId then return end
    TriggerClientEvent('peleg-admin:client:updatePlayerData', -1, {
        action = 'refreshPlayerData',
        playerId = playerId
    })
end

local function appendComserveHistory(playerData, entry)
    playerData.comserveHistory = playerData.comserveHistory or {}
    table.insert(playerData.comserveHistory, 1, entry)
end

local function assignComserve(adminSrc, targetId, reason, tasks, applyClothing)
    local cfg = getComserveConfig()
    if not cfg.enabled then
        return false, 'Comserve is disabled'
    end

    if not targetId or not GetPlayerName(targetId) then
        return false, 'Player not found'
    end

    local targetLicense = getPlayerLicense(targetId)
    if not targetLicense then
        return false, 'Could not resolve player license'
    end

    local lock <close> = lockPlayerData(targetLicense)
    if not lock then return false, 'Player data is busy. Try again.' end
    taskStarts[targetId] = nil
    local taskCount = clampTasks(tasks, cfg)
    local adminName = GetPlayerName(adminSrc) or 'Unknown'
    local adminIdentifier = Bridge.GetIdentifier(adminSrc) or 'unknown'
    local now = os.time()
    local playerData = Bridge.GetSQLPlayerData(targetLicense)
    local existingActive = type(playerData.comserve) == 'table' and playerData.comserve or nil
    local preservedReturnLocation = existingActive and normalizeLocation(existingActive.returnLocation) or nil
    local capturedReturnLocation = capturePlayerLocation(targetId)

    playerData.comserve = {
        active = true,
        reason = tostring(reason or 'No reason'),
        remaining = taskCount,
        total = taskCount,
        admin = adminName,
        adminIdentifier = adminIdentifier,
        assignedAt = now,
        updatedAt = now,
        applyClothing = applyClothing == true,
        returnLocation = preservedReturnLocation or capturedReturnLocation or cfg.returnLocation
    }

    local ok = Bridge.UpdatePlayerPlayData(targetLicense, playerData)
    if not ok then
        return false, 'Failed to save player data'
    end

    TriggerClientEvent('peleg-admin:client:startComserve', targetId, buildComservePayload(playerData.comserve))
    TriggerClientEvent('peleg-admin:client:notify', targetId,
        ('You were assigned comserve (%d tasks). Reason: %s'):format(taskCount, playerData.comserve.reason),
        'warning')
    TriggerClientEvent('peleg-admin:client:notify', adminSrc,
        ('Assigned %d comserve tasks to %s.'):format(taskCount, GetPlayerName(targetId) or ('ID ' .. targetId)),
        'success')

    if Database then
        Database.LogAdminAction(
            adminIdentifier,
            adminName,
            'comserve_assign',
            GetPlayerName(targetId) or targetLicense,
            ('Tasks: %d | Reason: %s'):format(taskCount, playerData.comserve.reason),
            nil,
            adminSrc,
            targetLicense
        )
    end

    pushRefreshPlayerData(targetId)
    return true, 'Comserve assigned'
end

Callbacks.RegisterServerCallback('peleg-admin:assignComserve', function(source, cb, playerId, reason, tasks, applyClothing)
    local src = source
    local canAssign = Permissions.has_permission(src, 'player.comserve')

    if not canAssign then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to assign comserve.', 'error')
        cb(false, 'No permission')
        return
    end

    local targetId = tonumber(playerId)
    local success, message = assignComserve(src, targetId, reason, tasks, applyClothing)
    cb(success, message)
end)

Callbacks.RegisterServerCallback('peleg-admin:removeComserve', function(source, cb, playerId, reason)
    local src = source
    local cfg = getComserveConfig()
    local canRemove = Permissions.has_permission(src, 'player.comserve.remove')

    if not canRemove then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to remove comserve.', 'error')
        cb(false, 'No permission')
        return
    end

    local targetId = tonumber(playerId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local targetLicense = getPlayerLicense(targetId)
    if not targetLicense then
        cb(false, 'Could not resolve player license')
        return
    end

    local lock <close> = lockPlayerData(targetLicense)
    if not lock then return cb(false, 'Player data is busy. Try again.') end
    taskStarts[targetId] = nil
    local playerData = Bridge.GetSQLPlayerData(targetLicense)
    local active = playerData.comserve
    if not active or not active.active then
        cb(false, 'Player has no active comserve')
        return
    end

    local returnLocation = normalizeLocation(active.returnLocation) or cfg.returnLocation

    appendComserveHistory(playerData, {
        reason = tostring(active.reason or reason or 'No reason'),
        admin = tostring(active.admin or 'Unknown'),
        adminIdentifier = tostring(active.adminIdentifier or ''),
        assignedAt = tonumber(active.assignedAt) or os.time(),
        completedAt = os.time(),
        total = tonumber(active.total) or tonumber(active.remaining) or 0,
        applyClothing = active.applyClothing == true,
        status = 'removed'
    })

    playerData.comserve = nil
    local ok = Bridge.UpdatePlayerPlayData(targetLicense, playerData)
    if not ok then
        cb(false, 'Failed to save player data')
        return
    end

    TriggerClientEvent('peleg-admin:client:stopComserve', targetId, {
        removed = true,
        returnLocation = returnLocation
    })
    TriggerClientEvent('peleg-admin:client:notify', targetId, 'Comserve was removed by staff.', 'info')
    TriggerClientEvent('peleg-admin:client:notify', src, 'Removed player comserve.', 'success')
    pushRefreshPlayerData(targetId)

    if Database then
        Database.LogAdminAction(
            Bridge.GetIdentifier(src),
            GetPlayerName(src) or 'Unknown',
            'comserve_remove',
            GetPlayerName(targetId) or targetLicense,
            tostring(reason or 'Removed by staff'),
            nil,
            src,
            targetLicense
        )
    end

    cb(true, 'Comserve removed')
end)

Callbacks.RegisterServerCallback('peleg-admin:getMyComserve', function(source, cb)
    local license = getPlayerLicense(source)
    if not license then
        cb({ status = 'ok', comserve = nil })
        return
    end

    local playerData = Bridge.GetSQLPlayerData(license)
    local active = playerData and playerData.comserve or nil

    if active and active.active and (tonumber(active.remaining) or 0) > 0 then
        cb({ status = 'ok', comserve = buildComservePayload(active) })
    else
        cb({ status = 'ok', comserve = nil })
    end
end)

local function getNearestCheckpointDistance(playerId, locations)
    local ped = GetPlayerPed(playerId)
    if not ped or ped == 0 then
        return nil
    end

    local coords = GetEntityCoords(ped)
    local nearestDistance = nil

    for _, location in ipairs(locations or {}) do
        local x = tonumber(location.x or location[1])
        local y = tonumber(location.y or location[2])
        local z = tonumber(location.z or location[3])
        if x and y and z then
            local dist = #(coords - vector3(x, y, z))
            if not nearestDistance or dist < nearestDistance then
                nearestDistance = dist
            end
        end
    end

    return nearestDistance
end

RegisterNetEvent('peleg-admin:server:comserveBeginTask', function()
    local playerId = source
    if taskStarts[playerId] then return end
    local config = getComserveConfig()
    local distance = getNearestCheckpointDistance(playerId, config.locations)
    if not distance or distance > config.interactionRadius + 1.0 then return end
    local license = getPlayerLicense(playerId)
    if not license then return end
    local lock <close> = lockPlayerData(license)
    if not lock then return end

    local player = Bridge.GetSQLPlayerData(license)
    local sentence = player and player.comserve
    if not sentence or not sentence.active then return end
    local task = { started = GetGameTimer(), assignedAt = sentence.assignedAt }
    taskStarts[playerId] = task
    SetTimeout(config.actionDurationMs + 8000, function()
        if taskStarts[playerId] == task then taskStarts[playerId] = nil end
    end)
end)

RegisterNetEvent('peleg-admin:server:comserveCompleteTask', function()
    local src = source
    local task = taskStarts[src]
    if not task then return end
    local cfg = getComserveConfig()
    local elapsed = GetGameTimer() - task.started
    if elapsed < cfg.actionDurationMs - 250 or elapsed > cfg.actionDurationMs + 8000 then return end
    local distance = getNearestCheckpointDistance(src, cfg.locations)
    if not distance or distance > cfg.interactionRadius + 1.0 then return end
    local license = getPlayerLicense(src)
    if not license then return end
    local lock <close> = lockPlayerData(license)
    if not lock then return end
    taskStarts[src] = nil

    local playerData = Bridge.GetSQLPlayerData(license)
    local active = playerData and playerData.comserve or nil
    if not active or not active.active or active.assignedAt ~= task.assignedAt then return end

    local remaining = tonumber(active.remaining) or 0
    local total = tonumber(active.total) or remaining
    if remaining <= 0 then return end

    local returnLocation = normalizeLocation(active.returnLocation) or cfg.returnLocation
    remaining = remaining - 1
    active.remaining = remaining
    active.updatedAt = os.time()

    if remaining <= 0 then
        appendComserveHistory(playerData, {
            reason = tostring(active.reason or 'Comserve'),
            admin = tostring(active.admin or 'Unknown'),
            adminIdentifier = tostring(active.adminIdentifier or ''),
            assignedAt = tonumber(active.assignedAt) or os.time(),
            completedAt = os.time(),
            total = total,
            applyClothing = active.applyClothing == true,
            status = 'completed'
        })
        playerData.comserve = nil
    else
        playerData.comserve = active
    end

    local ok = Bridge.UpdatePlayerPlayData(license, playerData)
    if not ok then return end

    if remaining <= 0 then
        TriggerClientEvent('peleg-admin:client:stopComserve', src, {
            completed = true,
            returnLocation = returnLocation
        })
        TriggerClientEvent('peleg-admin:client:notify', src, 'Comserve completed.', 'success')
    else
        TriggerClientEvent('peleg-admin:client:comserveTaskUpdate', src, {
            remaining = remaining,
            total = total
        })
    end

    pushRefreshPlayerData(src)
end)

RegisterNetEvent('peleg-admin:server:comserveDistancePenalty', function()
    local src = source
    local cfg = getComserveConfig()
    local penaltyCfg = cfg.distancePenalty
    if not penaltyCfg.enabled then
        return
    end

    local now = GetGameTimer()
    local lastPenaltyAt = distancePenaltyState[src] or 0
    if now - lastPenaltyAt < penaltyCfg.cooldownMs then
        return
    end

    local license = getPlayerLicense(src)
    if not license then
        return
    end

    local nearestDistance = getNearestCheckpointDistance(src, cfg.locations)
    if not nearestDistance or nearestDistance <= cfg.maxDistance then return end
    local lock <close> = lockPlayerData(license)
    if not lock then return end
    distancePenaltyState[src] = now

    local playerData = Bridge.GetSQLPlayerData(license)
    local active = playerData and playerData.comserve or nil
    if not active or not active.active then
        return
    end

    local remaining = tonumber(active.remaining) or 0
    if remaining <= 0 then
        return
    end

    local total = tonumber(active.total) or remaining
    active.remaining = remaining + penaltyCfg.extraTasks
    active.total = math.max(total, remaining) + penaltyCfg.extraTasks
    active.updatedAt = os.time()
    playerData.comserve = active

    local ok = Bridge.UpdatePlayerPlayData(license, playerData)
    if not ok then
        return
    end

    TriggerClientEvent('peleg-admin:client:comserveTaskUpdate', src, {
        remaining = active.remaining,
        total = active.total,
        penaltyAdded = penaltyCfg.extraTasks
    })
    TriggerClientEvent('peleg-admin:client:notify', src,
        ('You went too far and received %d extra comserve task(s).'):format(penaltyCfg.extraTasks),
        'error')

    pushRefreshPlayerData(src)
end)

AddEventHandler('playerJoining', function()
    local src = source
    SetTimeout(6000, function()
        if not src or not GetPlayerName(src) then return end
        local license = getPlayerLicense(src)
        if not license then return end

        local playerData = Bridge.GetSQLPlayerData(license)
        local active = playerData and playerData.comserve or nil
        if active and active.active and (tonumber(active.remaining) or 0) > 0 then
            TriggerClientEvent('peleg-admin:client:startComserve', src, buildComservePayload(active))
        end
    end)
end)

AddEventHandler('playerDropped', function()
    distancePenaltyState[source] = nil
end)
