---@param value any
---@return string
local function normalize_group_value(value)
    return tostring(value or ''):gsub("^%s+", ""):gsub("%s+$", ""):lower()
end

---@param playerId number
---@return boolean
local function apply_framework_group_for_player(playerId)
    local src = tonumber(playerId)
    if not src or src <= 0 then
        return false
    end

    if not GetPlayerName(src) then
        return false
    end

    if not Permissions or not Permissions.get_player_framework_group then
        return false
    end

    local frameworkGroup, adminGroupName = Permissions.get_player_framework_group(src)
    local targetGroup = normalize_group_value(frameworkGroup)
    if targetGroup == '' then
        return false
    end

    local currentGroup = ''
    if Bridge and Bridge.GetFrameworkPermissionGroup then
        local okCurrent, current = pcall(Bridge.GetFrameworkPermissionGroup, src)
        if okCurrent then
            currentGroup = normalize_group_value(current)
        end
    end

    if currentGroup == targetGroup then
        return true
    end

    if not Bridge or not Bridge.SetFrameworkPermissionGroup then
        return false
    end

    local okApply, applied = pcall(Bridge.SetFrameworkPermissionGroup, src, frameworkGroup)
    if okApply and applied == true then
        print(("^2[INFO] Synced framework group for %s (%s): %s -> %s^7"):format(GetPlayerName(src) or 'unknown', tostring(src), tostring(adminGroupName or 'unknown'), tostring(frameworkGroup)))
        return true
    end

    return false
end

---@param playerId number
---@param attempts number|nil
---@param waitMs number|nil
---@return boolean
local function sync_player_with_retries(playerId, attempts, waitMs)
    local src = tonumber(playerId)
    if not src or src <= 0 then
        return false
    end

    local maxAttempts = tonumber(attempts) or 6
    local delayMs = tonumber(waitMs) or 1000

    for _ = 1, maxAttempts do
        if apply_framework_group_for_player(src) then
            return true
        end
        Wait(delayMs)
    end

    return false
end

---@param playerId number
---@param delayMs number|nil
local function queue_player_framework_sync(playerId, delayMs)
    local src = tonumber(playerId)
    if not src or src <= 0 then
        return
    end

    local waitFor = tonumber(delayMs) or 0
    CreateThread(function()
        Wait(waitFor)
        sync_player_with_retries(src, 8, 1000)
    end)
end

AddEventHandler('playerJoining', function()
    queue_player_framework_sync(source, 4000)
end)

AddEventHandler('QBCore:Server:PlayerLoaded', function(playerData)
    local src = nil
    if type(playerData) == 'table' and type(playerData.PlayerData) == 'table' then
        src = tonumber(playerData.PlayerData.source)
    elseif type(playerData) == 'number' then
        src = tonumber(playerData)
    end
    if (not src or src <= 0) and source and source > 0 then
        src = tonumber(source)
    end
    if src and src > 0 then
        queue_player_framework_sync(src, 1000)
    end
end)

AddEventHandler('esx:playerLoaded', function(playerId)
    local src = tonumber(playerId)
    if src and src > 0 then
        queue_player_framework_sync(src, 1000)
    end
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    CreateThread(function()
        Wait(6000)
        local players = GetPlayers() or {}
        for _, playerId in ipairs(players) do
            local parsedPlayerId = tonumber(playerId)
            if parsedPlayerId and parsedPlayerId > 0 then
                sync_player_with_retries(parsedPlayerId, 5, 750)
            end
        end
    end)
end)

RegisterNetEvent('peleg-admin:server:syncFrameworkGroups', function(targetId)
    local src = tonumber(source) or 0
    if src ~= 0 and not Permissions.has_permission(src, 'admin.admins.manage') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to sync framework groups.', 'error')
        return
    end

    local parsedTarget = tonumber(targetId)
    if parsedTarget and parsedTarget > 0 then
        sync_player_with_retries(parsedTarget, 6, 1000)
        return
    end

    for _, playerId in ipairs(GetPlayers() or {}) do
        local parsedPlayerId = tonumber(playerId)
        if parsedPlayerId and parsedPlayerId > 0 then
            sync_player_with_retries(parsedPlayerId, 5, 750)
        end
    end
end)
