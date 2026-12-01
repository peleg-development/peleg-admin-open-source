---@class Events
Events = {}

--- Returns a player identifier by type (e.g., 'license', 'steam', 'discord')
--- @param playerId number
--- @param idType string
--- @return string|nil
local function GetPlayerIdentifierByType(playerId, idType)
    if not playerId or not idType then return nil end
    local identifiers = GetPlayerIdentifiers(playerId)
    if not identifiers then return nil end
    for _, id in ipairs(identifiers) do
        if id:sub(1, #idType + 1) == (idType .. ":") then
            return id
        end
    end
    return nil
end

--- Get player name from identifier.
---@param identifier string
---@return string
function GetPlayerNameFromIdentifier(identifier)
    if not identifier or identifier == "" then
        return "Unknown Player"
    end
    
    -- Check online players first
    for _, playerId in ipairs(GetPlayers()) do
        local playerIdentifiers = GetPlayerIdentifiers(playerId)
        for _, playerIdentifier in ipairs(playerIdentifiers) do
            if playerIdentifier == identifier then
                return GetPlayerName(playerId) or "Unknown Player"
            end
        end
    end
    
    if Database then
        local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", {identifier})
        if playerData and playerData.data then
            local success, parsed = pcall(json.decode, playerData.data)
            if success and parsed and parsed.name then
                return parsed.name
            end
        end
        
        -- If not found by license, try to find by any identifier in the data
        local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"' .. identifier .. '"%'})
        if playerData and playerData.data then
            local success, parsed = pcall(json.decode, playerData.data)
            if success and parsed and parsed.name then
                return parsed.name
            end
        end
        
        -- Try to find by Steam identifier specifically
        if identifier:match("steam:") then
            local steamId = identifier:gsub("steam:", "")
            local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"steam":"' .. steamId .. '"%'})
            if playerData and playerData.data then
                local success, parsed = pcall(json.decode, playerData.data)
                if success and parsed and parsed.name then
                    return parsed.name
                end
            end
        end
    end
    
    -- If still not found, return identifier as fallback
    return "Offline Player (" .. identifier .. ")"
end

local OFFLINE_ID_CACHE_TTL_MS = 60000
local offlineIdCache = {
    qb = {},
    esx = {}
}

local function cacheNowMs()
    if GetGameTimer then
        return GetGameTimer()
    end
    return math.floor(os.clock() * 1000)
end

local function normalizeNumericId(value)
    if type(value) == "number" then
        return value
    end
    if type(value) == "string" then
        local parsed = tonumber(value)
        if parsed then
            return parsed
        end
    end
    return nil
end

local schemaTableCache = {}
local schemaColumnCache = {}

local function tableExists(tableName)
    if schemaTableCache[tableName] ~= nil then
        return schemaTableCache[tableName]
    end
    if not Database or not Database.scalar then
        schemaTableCache[tableName] = false
        return false
    end

    local count = tonumber(Database.scalar([[
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
    ]], { tableName })) or 0
    local exists = count > 0
    schemaTableCache[tableName] = exists
    return exists
end

local function columnExists(tableName, columnName)
    schemaColumnCache[tableName] = schemaColumnCache[tableName] or {}
    if schemaColumnCache[tableName][columnName] ~= nil then
        return schemaColumnCache[tableName][columnName]
    end
    if not tableExists(tableName) or not Database or not Database.scalar then
        schemaColumnCache[tableName][columnName] = false
        return false
    end

    local count = tonumber(Database.scalar([[
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
    ]], { tableName, columnName })) or 0
    local exists = count > 0
    schemaColumnCache[tableName][columnName] = exists
    return exists
end

local function resolveQbCitizenId(value)
    local numeric = normalizeNumericId(value)
    if not numeric then
        return value
    end
    if numeric <= 0 then
        return nil
    end
    if not Database then
        return nil
    end
    if not (tableExists('players') and columnExists('players', 'id') and columnExists('players', 'citizenid')) then
        return nil
    end

    local now = cacheNowMs()
    local cached = offlineIdCache.qb[numeric]
    if cached and (now - cached.ts) <= OFFLINE_ID_CACHE_TTL_MS then
        return cached.value
    end

    local row = Database.fetchSingle("SELECT citizenid FROM players WHERE id = ? LIMIT 1", {numeric})
    local citizenid = row and row.citizenid or nil
    offlineIdCache.qb[numeric] = { value = citizenid, ts = now }
    return citizenid
end

local function resolveEsxIdentifier(value)
    local numeric = normalizeNumericId(value)
    if not numeric then
        local identifier = type(value) == 'string' and value:gsub("^%s+", ""):gsub("%s+$", "") or value
        if type(identifier) ~= 'string' or identifier == '' then
            return identifier
        end

        if not Database or not tableExists('users') or not columnExists('users', 'identifier') then
            return identifier
        end

        local function fetchStoredIdentifier(queryValue)
            if type(queryValue) ~= 'string' or queryValue == '' then
                return nil
            end

            local exactRow = Database.fetchSingle("SELECT identifier FROM users WHERE identifier = ? LIMIT 1", { queryValue })
            if exactRow and exactRow.identifier then
                return exactRow.identifier
            end

            local charRow = Database.fetchSingle(
                "SELECT identifier FROM users WHERE identifier LIKE ? ORDER BY identifier ASC LIMIT 1",
                { ('char%%:%s'):format(queryValue) }
            )

            return charRow and charRow.identifier or nil
        end

        local resolved = fetchStoredIdentifier(identifier)
        if resolved then
            return resolved
        end

        local strippedLicense = identifier:match('^license:(.+)$')
        if strippedLicense then
            resolved = fetchStoredIdentifier(strippedLicense)
            if resolved then
                return resolved
            end
        end

        return identifier
    end
    if numeric <= 0 then
        return nil
    end
    if not Database then
        return nil
    end
    if not (tableExists('users') and columnExists('users', 'id') and columnExists('users', 'identifier')) then
        return nil
    end

    local now = cacheNowMs()
    local cached = offlineIdCache.esx[numeric]
    if cached and (now - cached.ts) <= OFFLINE_ID_CACHE_TTL_MS then
        return cached.value
    end

    local row = Database.fetchSingle("SELECT identifier FROM users WHERE id = ? LIMIT 1", {numeric})
    local identifier = row and row.identifier or nil
    offlineIdCache.esx[numeric] = { value = identifier, ts = now }
    return identifier
end

local function resolveOnlinePlayerContext(playerId, identifier)
    local targetSource = normalizeNumericId(playerId)
    if not targetSource then
        targetSource = normalizeNumericId(identifier)
    end

    if targetSource and targetSource > 0 and GetPlayerName(targetSource) then
        return targetSource, GetPlayerName(targetSource) or ("Player " .. tostring(targetSource)), Bridge.GetIdentifier(targetSource)
    end

    local lookupId = identifier or playerId
    if not lookupId or not Bridge or not Bridge.GetPlayerData then
        return nil, tostring(identifier or playerId or 'Unknown Player'), identifier
    end

    local okPlayerData, playerData = pcall(Bridge.GetPlayerData, lookupId, false)
    if not okPlayerData or type(playerData) ~= "table" then
        return nil, tostring(identifier or playerId or 'Unknown Player'), identifier
    end

    targetSource = normalizeNumericId(playerData.id)
    local targetName = tostring(playerData.name or playerData.characterName or identifier or playerId or "Unknown Player")
    local targetIdentifier = tostring(playerData.identifier or playerData.citizenid or playerData.license or identifier or '')

    if targetSource and targetSource > 0 then
        return targetSource, GetPlayerName(targetSource) or targetName, Bridge.GetIdentifier(targetSource) or targetIdentifier
    end

    return nil, targetName, targetIdentifier ~= '' and targetIdentifier or identifier
end

local function resolveOnlinePlayerSource(playerId, resolvedPlayerId)
    local requestedTargetId = normalizeNumericId(playerId)
    if requestedTargetId and requestedTargetId > 0 and GetPlayerName(requestedTargetId) then
        return requestedTargetId
    end

    local fallbackTargetId = normalizeNumericId(resolvedPlayerId)
    if fallbackTargetId and fallbackTargetId > 0 and GetPlayerName(fallbackTargetId) then
        return fallbackTargetId
    end

    return nil
end

---@param playerId number
---@param permissions string[]
---@return boolean
local function hasAnyCallbackPermission(playerId, permissions)
    if type(permissions) ~= 'table' then
        return false
    end

    for i = 1, #permissions do
        if Permissions.has_permission(playerId, permissions[i]) then
            return true
        end
    end

    return false
end

---@param label string
---@param fn function
---@param ... any
---@return any, any
local function invokeProtected(label, fn, ...)
    local ok, result, extra = pcall(fn, ...)
    if ok then
        return result, extra
    end

    local errorMessage = tostring(result)
    print(('^1[peleg-admin] %s failed: %s^7'):format(label, errorMessage))
    return false, errorMessage
end

---@param value any
---@return string
local function formatCallbackDebugValue(value)
    if value == nil then
        return 'nil'
    end

    local text = tostring(value):gsub('%s+', ' ')
    if #text > 64 then
        text = text:sub(1, 61) .. '...'
    end

    return text
end

---@param action string
---@param reason string
---@param playerId any
---@param identifier any
---@param resolvedPlayerId any
---@param targetLookup any
---@param isOffline boolean|nil
---@return string
local function buildCallbackDebugMessage(action, reason, playerId, identifier, resolvedPlayerId, targetLookup, isOffline)
    local requestedPlayerId = normalizeNumericId(playerId)
    local requestedOnline = requestedPlayerId and GetPlayerName(requestedPlayerId) ~= nil or false
    local frameworkName = Bridge and Bridge.Config and Bridge.Config.Framework or 'unknown'

    local message = ('%s [action=%s fw=%s req=%s ident=%s resolved=%s lookup=%s offline=%s online=%s]'):format(
        tostring(reason or 'Unknown error'),
        tostring(action or 'unknown'),
        tostring(frameworkName),
        formatCallbackDebugValue(playerId),
        formatCallbackDebugValue(identifier),
        formatCallbackDebugValue(resolvedPlayerId),
        formatCallbackDebugValue(targetLookup),
        tostring(isOffline == true),
        tostring(requestedOnline)
    )

    print(('^3[peleg-admin] %s^7'):format(message))
    return message
end

---@param adminSource number
---@param action string
---@param target string|nil
---@param details string|nil
---@param targetIdentifier string|nil
local function safeLogAdminAction(adminSource, action, target, details, targetIdentifier)
    if type(Database) ~= 'table' or type(Database.LogAdminAction) ~= 'function' then
        return
    end

    local adminIdentifier = Bridge.GetIdentifier and Bridge.GetIdentifier(adminSource) or nil
    local adminName = GetPlayerName(adminSource) or 'Unknown'
    local ok, err = pcall(Database.LogAdminAction, adminIdentifier, adminName, action, target, details, nil, adminSource,
        targetIdentifier)
    if not ok then
        print(('^1[peleg-admin] Failed to log %s: %s^7'):format(tostring(action), tostring(err)))
    end
end

function Events.RegisterAdminJail()
    local jailData = {}
    local cfg = SvConfig and SvConfig.AdminJail or { Enabled = false }
    if not cfg.Enabled then return end

    local function broadcastRefresh(playerId)
        if not playerId then return end
        TriggerClientEvent('peleg-admin:client:updatePlayerData', -1, {
            playerId = playerId,
            action = 'refreshPlayerData'
        })
    end

    local function clearAdminJail(targetId, license, data)
        if license and Database and data then
            data.adminJailHistory = data.adminJailHistory or {}
            if data.adminJail and data.adminJail.endsAt then
                table.insert(data.adminJailHistory, {
                    reason = data.adminJail.reason or 'Admin Jail',
                    admin = data.adminJail.admin or 'Unknown',
                    date = data.adminJail.date or os.date('%Y-%m-%d %H:%M:%S'),
                    expirationTime = data.adminJail.endsAt
                })
            end
            data.adminJail = nil
            Bridge.UpdatePlayerPlayData(license, data)
        end
        if targetId then
            SetPlayerRoutingBucket(targetId, 0)
            TriggerClientEvent('peleg-admin:client:unfreeze', targetId)
            broadcastRefresh(targetId)
        end
    end

    -- Create table in player data if missing will be handled when saving

    RegisterNetEvent('peleg-admin:server:adminJail', function(targetId, hours, reason)
        local src = source
        if not Permissions.has_permission(src, 'admin.jail') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to jail players.', 'error')
            return
        end
        targetId = tonumber(targetId)
        hours = tonumber(hours) or 1
        reason = tostring(reason or 'No reason')
        if not targetId or not GetPlayerName(targetId) then
            TriggerClientEvent('peleg-admin:client:notify', src, 'Invalid target.', 'error')
            return
        end

        local now = os.time()
        local endsAt
        if hours <= 0 then
            local permaSeconds = (cfg and cfg.PermanentSeconds) or (365 * 24 * 60 * 60)
            endsAt = now + permaSeconds
        else
            endsAt = now + (hours * 3600)
        end
        jailData[targetId] = {
            endsAt = endsAt,
            reason = reason,
            bucket = cfg.Bucket,
            admin = GetPlayerName(src) or 'Unknown',
            date = os.date('%Y-%m-%d %H:%M:%S')
        }

        local license = GetPlayerIdentifierByType(targetId, 'license')
        if license and Database then
            local data = Bridge.GetSQLPlayerData(license)
            data.adminJail = { endsAt = jailData[targetId].endsAt, reason = reason, admin = jailData[targetId].admin, date = jailData[targetId].date }
            Bridge.UpdatePlayerPlayData(license, data)
        end

        -- Move to bucket and teleport/freeze
        SetPlayerRoutingBucket(targetId, targetId)
        TriggerClientEvent('peleg-admin:client:teleportToCoords', targetId, cfg.Coords.x, cfg.Coords.y, cfg.Coords.z)
        -- Ensure player is actually frozen in place repeatedly by toggling if needed
        TriggerClientEvent('peleg-admin:client:freeze', targetId)

        -- Log
        local adminIdentifier = Bridge.GetIdentifier(src)
        local lengthText = (hours and hours > 0) and (tostring(hours) .. 'h') or 'Permanent'
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'AdminJail', GetPlayerName(targetId) or license, ('Admin jail %s: %s'):format(lengthText, reason), nil, src, license)
        
        broadcastRefresh(targetId)
    end)

    RegisterNetEvent('peleg-admin:server:adminUnjail', function(targetId)
        local src = source
        if not Permissions.has_permission(src, 'admin.jail.remove') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to unjail.', 'error')
            return
        end
        targetId = tonumber(targetId)
        if not targetId then return end
        jailData[targetId] = nil
        local license = GetPlayerIdentifierByType(targetId, 'license')
        if license and Database then
            local data = Bridge.GetSQLPlayerData(license)
            clearAdminJail(targetId, license, data)
        else
            clearAdminJail(targetId, license, nil)
        end
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'AdminUnjail', GetPlayerName(targetId) or license, 'Admin jail removed', nil, src, license)
    end)

    -- Re-enforce teleport every interval and tick down only while online
    CreateThread(function()
        while true do
            Wait(cfg.EnforceIntervalMs or 10000)
            local now = os.time()
            for _, pid in ipairs(GetPlayers()) do
                local id = tonumber(pid)
                local license = GetPlayerIdentifierByType(id, 'license')
                if license and Database then
                    local data = Bridge.GetSQLPlayerData(license)
                    if data and data.adminJail and data.adminJail.endsAt and now < data.adminJail.endsAt then
                        -- Ensure bucket/position
                        SetPlayerRoutingBucket(id, cfg.Bucket)
                        local ped = GetPlayerPed(id)
                        local px, py, pz = table.unpack(GetEntityCoords(ped))
                        local dx = px - cfg.Coords.x
                        local dy = py - cfg.Coords.y
                        local dz = pz - cfg.Coords.z
                        local dist2 = dx*dx + dy*dy + dz*dz
                        if dist2 > (cfg.AllowedRadius or 25.0)^2 then
                            TriggerClientEvent('peleg-admin:client:teleportToCoords', id, cfg.Coords.x, cfg.Coords.y, cfg.Coords.z)
                        end
                        -- Save to ensure persistence
                        Bridge.UpdatePlayerPlayData(license, data)
                    elseif data and data.adminJail and data.adminJail.endsAt and now >= data.adminJail.endsAt then
                        -- Time served
                        jailData[id] = nil
                        clearAdminJail(id, license, data)
                    end
                end
            end
        end
    end)

    AddEventHandler('playerJoining', function()
        local src = source
        local license = GetPlayerIdentifierByType(src, 'license')
        if not license then return end
        local data = Bridge.GetSQLPlayerData(license)
        local now = os.time()
        if data and data.adminJail and data.adminJail.endsAt and now < data.adminJail.endsAt then
            SetPlayerRoutingBucket(src, cfg.Bucket)
            TriggerClientEvent('peleg-admin:client:teleportToCoords', src, cfg.Coords.x, cfg.Coords.y, cfg.Coords.z)
            TriggerClientEvent('peleg-admin:client:freeze', src)
            broadcastRefresh(src)
        elseif data and data.adminJail and data.adminJail.endsAt and now >= data.adminJail.endsAt then
            jailData[src] = nil
            clearAdminJail(src, license, data)
        end
    end)
end

Bridge.Setup()
_G.FrameworkBridge = Bridge


function Events.RegisterServerEvents()
    local function hasPermissionGate(src, permission)
        local checkedPermission = permission or 'admin.menu'

        if Permissions.normalize_permission then
            checkedPermission = Permissions.normalize_permission(checkedPermission)
        end

        if Permissions.has_permission_gate then
            return Permissions.has_permission_gate(src, checkedPermission)
        end

        if Permissions.has_permission then
            return Permissions.has_permission(src, checkedPermission)
        end

        return false
    end

    RegisterNetEvent('peleg-admin:server:requestOpenPanel', function()
        local src = source
        if hasPermissionGate(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:openAdminPanel', src)
        else
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to open the admin panel.', 'error')
        end
    end)

    RegisterNetEvent('peleg-admin:server:checkMenuAccess', function()
        local src = source
        if hasPermissionGate(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:openAdminPanel', src)
        else
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to open the admin panel.', 'error')
        end
    end)

    RegisterNetEvent('peleg-admin:server:checkQuickMenuAccess', function()
        local src = source
        if hasPermissionGate(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:openQuickMenu', src)
        else
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to open the admin panel.', 'error')
        end
    end)

    RegisterNetEvent('peleg-admin:server:checkBigMenuAccess', function()
        local src = source
        if hasPermissionGate(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:openBigMenu', src)
        else
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to open the admin panel.', 'error')
        end
    end)

    RegisterNetEvent('peleg-admin:server:getOnlinePlayers', function()
        local src = source
        if not Permissions.has_permission(src, 'player.list') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view player data.', 'error')
            return
        end
        local players = Bridge.GetOnlinePlayers()
        TriggerClientEvent('peleg-admin:client:receiveOnlinePlayers', src, players)
    end)

    RegisterNetEvent('peleg-admin:server:getServerStats', function()
        local src = source
        if not Permissions.has_permission(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view server data.', 'error')
            return
        end
        local playerCount = #GetPlayers()
        local maxClients = GetConvarInt("sv_maxclients", 32)
        local gameTime = GetGameTimer() / 1000
        local serverUptime = math.floor(gameTime)
        local uptimeDays = math.floor(serverUptime / 86400)
        local uptimeHours = math.floor((serverUptime % 86400) / 3600)
        local uptimeMinutes = math.floor((serverUptime % 3600) / 60)
        local uptimeStr = string.format("%dd %dh %dm", uptimeDays, uptimeHours, uptimeMinutes)
        local activeBans = 0
        if BanManager and BanManager.get_all_bans then
            local bans = BanManager.get_all_bans(false, 1000)
            activeBans = #bans
        end
        local serverStats = {
            players = playerCount,
            maxPlayers = maxClients,
            uptime = uptimeStr,
            resourceCount = GetNumResources(),
            activeBans = activeBans,
            cpu = -1,
            memory = -1,
            fps = 60
        }
        TriggerClientEvent('peleg-admin:client:receiveServerInfo', src, serverStats)
    end)

    RegisterNetEvent('peleg-admin:server:executeAction', function(action, targetId, data)
        local playerId = tonumber(source)
        if not playerId or playerId <= 0 then return end
        Events.ExecuteAdminAction(playerId, action, targetId, data)
    end)

    -- Player View / Spectate Events
    RegisterNetEvent('peleg-admin:server:spectatePlayer', function(data)
        local src = source
        if not Permissions.has_permission(src, 'player.spectate') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to spectate players.', 'error')
            return
        end
        
        if type(data) ~= 'table' then return end
        local targetId = data.playerId
        local identifier = data.identifier
        
        -- Find target player by ID or identifier
        local targetPlayerId = nil
        if targetId then
            targetPlayerId = tonumber(targetId)
        elseif identifier then
            -- Find player by identifier
            for _, playerId in ipairs(GetPlayers()) do
                local playerIdentifiers = GetPlayerIdentifiers(playerId)
                for _, playerIdentifier in ipairs(playerIdentifiers) do
                    if playerIdentifier == identifier then
                        targetPlayerId = tonumber(playerId)
                        break
                    end
                end
                if targetPlayerId then break end
            end
        end
        
        if not targetPlayerId then
            TriggerClientEvent('peleg-admin:client:notify', src, 'Target player not found or offline.', 'error')
            return
        end

        local spectate = _G.PelegAdminSpectate
        if type(spectate) ~= 'table' or type(spectate.Start) ~= 'function' then
            TriggerClientEvent('peleg-admin:client:notify', src, 'Spectate system unavailable.', 'error')
            return
        end

        local success, payload = spectate.Start(src, targetPlayerId)
        if not success then
            TriggerClientEvent('peleg-admin:client:notify', src, payload or 'Failed to spectate player.', 'error')
            return
        end

        TriggerClientEvent('peleg-admin:client:startSpectate', src, payload)
        TriggerClientEvent('peleg-admin:client:notify', src,
            'Started spectating ' .. (payload.targetName or GetPlayerName(targetPlayerId) or 'player') .. '.', 'success')
        
        -- Log the action
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(src)
            local targetIdentifier = Bridge.GetIdentifier(targetPlayerId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'spectate', GetPlayerName(targetPlayerId), nil, nil, src, targetIdentifier)
        end
    end)

    RegisterNetEvent('peleg-admin:server:stopSpectate', function()
        local src = source
        if not Permissions.has_permission(src, 'player.spectate') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to use spectate features.', 'error')
            return
        end

        local spectate = _G.PelegAdminSpectate
        if type(spectate) == 'table' and type(spectate.Stop) == 'function' then
            spectate.Stop(src)
        end

        TriggerClientEvent('peleg-admin:client:stopSpectate', src)
        TriggerClientEvent('peleg-admin:client:notify', src, 'Stopped spectating.', 'info')
    end)

    RegisterNetEvent('peleg-admin:server:endSpectate', function()
        local src = source
        local spectate = _G.PelegAdminSpectate
        if type(spectate) == 'table' and type(spectate.Stop) == 'function' then
            spectate.Stop(src)
        end
    end)

    Events.RegisterPlayerInventoryEvent()
    Events.RegisterPlayerVehiclesEvent()
    Events.RegisterGetOfflinePlayersEvent()
    Events.RegisterServerCallbacks()
    Events.RegisterAdminJail()
end

function Events.RegisterServerCallbacks()
    Callbacks.RegisterServerCallback('getPlayerList', function(source, cb, searchTerm)
        local src = source
        
        if not Permissions.has_permission(src, 'player.list') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view player data.', 'error')
            cb(nil)
            return
        end
        
        local ok, allPlayers = pcall(Bridge.GetAllPlayers, searchTerm or "")
        if not ok then
            print("^1[PelegAdmin] getPlayerList failed: " .. tostring(allPlayers) .. "^7")
            cb({})
            return
        end

        cb(type(allPlayers) == "table" and allPlayers or {})
    end)

    Callbacks.RegisterServerCallback('getOnlinePlayerList', function(source, cb, searchTerm)
        local src = source

        if not Permissions.has_permission(src, 'player.list') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view player data.', 'error')
            cb({})
            return
        end

        local term = tostring(searchTerm or "")
        local ok, players = pcall(Bridge.GetOnlinePlayers)
        if not ok then
            print("^1[PelegAdmin] getOnlinePlayerList failed: " .. tostring(players) .. "^7")
            cb({})
            return
        end
        players = type(players) == "table" and players or {}
        local filtered = {}

        for _, player in ipairs(players) do
            player.isOnline = true
            if term == "" or Bridge.PlayerMatchesSearch(player, term) then
                table.insert(filtered, player)
            end
        end

        cb(filtered)
    end)

    Callbacks.RegisterServerCallback('getServerStats', function(source, cb)
        local src = source
        
        if not Permissions.has_permission(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view server data.', 'error')
            cb(nil)
            return
        end
        local playerCount = #GetPlayers()
        local maxClients = GetConvarInt("sv_maxclients", 32)
        local gameTime = GetGameTimer() / 1000
        local serverUptime = math.floor(gameTime)
        local uptimeDays = math.floor(serverUptime / 86400)
        local uptimeHours = math.floor((serverUptime % 86400) / 3600)
        local uptimeMinutes = math.floor((serverUptime % 3600) / 60)
        local uptimeStr = string.format("%dd %dh %dm", uptimeDays, uptimeHours, uptimeMinutes)
        local activeBans = 0
        if BanManager and BanManager.get_all_bans then
            local bans = BanManager.get_all_bans(false, 1000)
            activeBans = #bans
        end
        local serverStats = {
            players = playerCount,
            maxPlayers = maxClients,
            uptime = uptimeStr,
            resourceCount = GetNumResources(),
            activeBans = activeBans,
            cpu = -1,
            memory = -1,
            fps = 60
        }
        cb(serverStats)
    end)
    
    Callbacks.RegisterServerCallback('peleg-admin:getServerStats', function(source, cb)
        local src = source
        
        if not Permissions.has_permission(src, 'admin.menu') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view server data.', 'error')
            cb(nil)
            return
        end
        local playerCount = #GetPlayers()
        local maxClients = GetConvarInt("sv_maxclients", 32)
        local gameTime = GetGameTimer() / 1000
        local serverUptime = math.floor(gameTime)
        local uptimeDays = math.floor(serverUptime / 86400)
        local uptimeHours = math.floor((serverUptime % 86400) / 3600)
        local uptimeMinutes = math.floor((serverUptime % 3600) / 60)
        local uptimeStr = string.format("%dd %dh %dm", uptimeDays, uptimeHours, uptimeMinutes)
        local activeBans = 0
        if BanManager and BanManager.get_all_bans then
            local bans = BanManager.get_all_bans(false, 1000)
            activeBans = #bans
        end
        local serverStats = {
            players = playerCount,
            maxPlayers = maxClients,
            uptime = uptimeStr,
            resourceCount = GetNumResources(),
            activeBans = activeBans,
            cpu = -1,
            memory = -1,
            fps = 60
        }
        cb(serverStats)
    end)

    Callbacks.RegisterServerCallback('peleg-admin:getServerResources', function(source, cb)
        local src = source
        if not Permissions.has_permission(src, 'admin.resources') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view server resources.', 'error')
            cb(nil)
            return
        end
        
        local resources = {}
        local resourceCount = GetNumResources()
        
        for i = 0, resourceCount - 1 do
            local resourceName = GetResourceByFindIndex(i)
            local resourceState = GetResourceState(resourceName)
            
            local resourceInfo = {
                name = resourceName,
                status = (resourceState == "started" or resourceState == "starting") and "started" or "stopped",
                version = GetResourceMetadata(resourceName, "version") or nil,
                author = GetResourceMetadata(resourceName, "author") or nil,
                description = GetResourceMetadata(resourceName, "description") or nil
            }
            
            table.insert(resources, resourceInfo)
        end
        
        cb(resources)
    end)
    
    -- Ban management callbacks
    Callbacks.RegisterServerCallback('peleg-admin:getBanList', function(source, cb)
        local src = source
        if not Permissions.has_permission(src, 'ban.view') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view bans.', 'error')
            cb(nil)
            return
        end
        
        if not BanManager or not BanManager.get_all_bans then
            cb({})
            return
        end
        local bans = BanManager.get_all_bans(true, 1000) or {}
        cb(bans)
    end)
    


    Callbacks.RegisterServerCallback('peleg-admin:unbanPlayer', function(source, cb, banId)
        local src = source
        if not Permissions.has_permission(src, 'ban.remove') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to unban players.', 'error')
            cb(false, 'No permission')
            return
        end
        
        if not banId then
            cb(false, 'No ban ID provided')
            return
        end
        
        if not BanManager or not BanManager.remove_ban then
            cb(false, 'Ban manager not available')
            return
        end
        
        print("^3[DEBUG] Attempting to unban banId: " .. tostring(banId) .. "^7")
        
        -- First check if the ban exists
        local ban = BanManager.get_ban_by_id(banId)
        if not ban then
            print("^1[ERROR] Ban not found with ID: " .. tostring(banId) .. "^7")
            TriggerClientEvent('peleg-admin:client:notify', src, 'Ban not found', 'error')
            cb(false, 'Ban not found')
            return
        end
        
        print("^3[DEBUG] Found ban for identifier: " .. tostring(ban.identifier) .. "^7")
        
        local success = BanManager.remove_ban(banId)
        if success then
            print("^2[SUCCESS] Successfully unbanned banId: " .. tostring(banId) .. "^7")
            TriggerClientEvent('peleg-admin:client:notify', src, 'Player unbanned successfully', 'success')
            cb(true, 'Player unbanned successfully')
        else
            print("^1[ERROR] Failed to unban banId: " .. tostring(banId) .. "^7")
            TriggerClientEvent('peleg-admin:client:notify', src, 'Failed to unban player', 'error')
            cb(false, 'Failed to unban player')
        end
    end)

    Callbacks.RegisterServerCallback('peleg-admin:banOfflinePlayer', function(source, cb, identifier, reason, duration, playerName)
        local src = source
        if not Permissions.has_permission(src, 'ban.add') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to ban players.', 'error')
            cb(false, 'No permission')
            return
        end
        
        if not identifier then
            cb(false, 'No identifier provided')
            return
        end
        
        if not BanManager or not BanManager.ban_player then
            cb(false, 'Ban manager not available')
            return
        end
        
        local adminIdentifier = Bridge.GetIdentifier(src)
        local adminName = GetPlayerName(src)
        local resolvedIdentifiers = BanManager.resolve_identifiers(identifier)
        if #resolvedIdentifiers == 0 then
            cb(false, 'No valid identifiers found for target')
            return
        end
        
        local success = BanManager.ban_player(resolvedIdentifiers, adminIdentifier or adminName,
            reason or 'Banned by admin', duration or 0, playerName or 'Unknown')
        if success then
            TriggerClientEvent('peleg-admin:client:notify', src, 'Offline player banned successfully', 'success')
            cb(true, 'Offline player banned successfully')
        else
            TriggerClientEvent('peleg-admin:client:notify', src, 'Failed to ban offline player', 'error')
            cb(false, 'Failed to ban offline player')
        end
    end)
    

end

local actionPermissions = {
    kick = 'player.kick',
    ban = 'ban.add',
    bring = 'player.bring',
    ['goto'] = 'player.goto',
    kill = 'player.slap',
    heal = 'player.heal',
    revive = 'player.revive',
    announce = 'server.announce',
    slap = 'player.slap',
    message = 'player.message',
}

function Events.ExecuteAdminAction(adminId, action, targetId, data)
    local permission = actionPermissions[action]
    if not permission then return end
    local configured = Config.CommandPermissions and Config.CommandPermissions[action]
    if not Permissions.has_permission(adminId, permission)
        or (configured and configured ~= permission and not Permissions.has_permission(adminId, configured)) then
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'You do not have permission to perform this action.', 'error')
        return
    end

    if data ~= nil and type(data) ~= 'table' then return end
    data = data or {}
    if data.reason ~= nil and (type(data.reason) ~= 'string' or #data.reason > 255) then return end
    if data.message ~= nil and (type(data.message) ~= 'string' or #data.message > 2048) then return end
    if data.duration ~= nil then
        data.duration = math.tointeger(tonumber(data.duration) or -1)
        if not data.duration or data.duration < 0 or data.duration > 87600 then return end
    end

    targetId = math.tointeger(tonumber(targetId) or 0)
    local targetName = targetId and targetId > 0 and GetPlayerName(targetId)
    if not targetName and action ~= 'announce' then
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Invalid target player.', 'error')
        return
    end
    if action == 'kick' then
        local reason = (data and data.reason) or 'You have been kicked from the server'
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        DropPlayer(targetId, reason)
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. targetName .. ' has been kicked.', 'success')
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(adminId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'kick', targetName, reason, nil, adminId, targetIdentifier)
        end
    elseif action == 'ban' then
        local reason = (data and data.reason) or 'You have been banned from the server'
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        if targetIdentifier then
            local identifiers = GetPlayerIdentifiers(targetId)
            local saved = BanManager and BanManager.ban_player(
                identifiers, Bridge.GetIdentifier(adminId), reason, data.duration or 0, targetName
            )
            if not saved then
                TriggerClientEvent('peleg-admin:client:notify', adminId, 'Failed to save ban.', 'error')
                return
            end
            DropPlayer(targetId, 'You have been banned. Reason: ' .. reason)
            TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. targetName .. ' has been banned.', 'success')
            if Database then
                local adminIdentifier = Bridge.GetIdentifier(adminId)
                Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'ban', GetPlayerName(targetId), reason, nil, adminId, targetIdentifier)
            end
        else
            TriggerClientEvent('peleg-admin:client:notify', adminId, 'Could not find player identifier.', 'error')
        end
    elseif action == 'bring' then
        TriggerClientEvent('peleg-admin:client:bringPlayer', adminId, targetId)
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. GetPlayerName(targetId) .. ' has been teleported to you.', 'success')
        TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been teleported to an admin.', 'info')
    elseif action == 'goto' then
        TriggerClientEvent('peleg-admin:client:gotoPlayer', adminId, targetId)
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'You have been teleported to ' .. GetPlayerName(targetId) .. '.', 'success')
    elseif action == 'kill' then
        TriggerClientEvent('peleg-admin:client:killPlayer', targetId)
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. GetPlayerName(targetId) .. ' has been killed.', 'success')
    elseif action == 'heal' then
        if PelegAdminMedical and PelegAdminMedical.ApplyHeal then
            PelegAdminMedical.ApplyHeal(targetId)
        else
            if RevivePlayer then
                RevivePlayer(targetId)
            end
            TriggerClientEvent('peleg-admin:client:healPlayer', targetId)
        end
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. GetPlayerName(targetId) .. ' has been healed.', 'success')
        TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been healed by an admin.', 'info')
    elseif action == 'announce' then
        local message = (data and data.message) or ''
        TriggerClientEvent('peleg-admin:client:announcement', -1, { message = message, showHeader = true, playSoundEffect = true })
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(adminId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'announce', nil, message)
        end
    elseif action == 'slap' then
        TriggerClientEvent('peleg-admin:client:slapPlayer', targetId)
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. GetPlayerName(targetId) .. ' has been slapped.', 'success')
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(adminId)
            local targetIdentifier = Bridge.GetIdentifier(targetId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'slap', GetPlayerName(targetId), nil, nil, adminId, targetIdentifier)
        end
    elseif action == 'revive' then
        if PelegAdminMedical and PelegAdminMedical.ApplyRevive then
            PelegAdminMedical.ApplyRevive(targetId)
        else
            if RevivePlayer then
                RevivePlayer(targetId)
            else
                TriggerClientEvent('peleg-admin:client:revivePlayer', targetId)
            end
            TriggerClientEvent('peleg-admin:client:healPlayer', targetId)
        end
        TriggerClientEvent('peleg-admin:client:notify', adminId, 'Player ' .. GetPlayerName(targetId) .. ' has been revived.', 'success')
        TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been revived by an admin.', 'info')
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(adminId)
            local targetIdentifier = Bridge.GetIdentifier(targetId)
            Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'revive', GetPlayerName(targetId), nil, nil, adminId, targetIdentifier)
        end
    elseif action == 'message' then
        local message = (data and data.message) or ''
        if message and message ~= '' then
            TriggerClientEvent('peleg-admin:client:messagePlayer', targetId, message)
            TriggerClientEvent('peleg-admin:client:notify', adminId, 'Message sent to ' .. GetPlayerName(targetId) .. '.', 'success')
            if Database then
                local adminIdentifier = Bridge.GetIdentifier(adminId)
                local targetIdentifier = Bridge.GetIdentifier(targetId)
                Database.LogAdminAction(adminIdentifier, GetPlayerName(adminId), 'message', GetPlayerName(targetId), message, nil, adminId, targetIdentifier)
            end
        else
            TriggerClientEvent('peleg-admin:client:notify', adminId, 'Message cannot be empty.', 'error')
        end
    end
end

function Events.GetIdentifier(playerId)
    if not playerId then return nil end
    local identifiers = GetPlayerIdentifiers(playerId)
    for _, identifier in ipairs(identifiers) do
        if string.find(identifier, 'license:') then
            return identifier
        end
    end
    return nil
end

Events.RegisterPlayerInventoryEvent = function()
   
end

Events.RegisterPlayerVehiclesEvent = function()
  
end

Events.RegisterGetOfflinePlayersEvent = function()
 
end

RegisterNetEvent('peleg-admin:server:teleportToPlayer', function(targetId)
    local src = source
    targetId = tonumber(targetId)
    if not targetId then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Invalid player ID.', 'error')
        return
    end
    if not Permissions.has_permission(src, 'admin.teleport') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to teleport.', 'error')
        return
    end
    TriggerClientEvent('peleg-admin:client:gotoPlayer', src, targetId)
    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'teleport_to_player', GetPlayerName(targetId) or targetIdentifier, 'Admin teleported to player', nil, src, targetIdentifier)
    end
end)

RegisterNetEvent('peleg-admin:server:bringPlayer', function(targetId)
    local src = source
    targetId = tonumber(targetId)
    if not targetId then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Invalid player ID.', 'error')
        return
    end
    if not Permissions.has_permission(src, 'admin.teleport') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to teleport players.', 'error')
        return
    end
    TriggerClientEvent('peleg-admin:client:bringPlayer', targetId, src)
    TriggerClientEvent('peleg-admin:client:notify', src, 'Player ' .. GetPlayerName(targetId) .. ' has been brought to you.', 'success')
    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been teleported to an admin.', 'info')
    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'bring_player', GetPlayerName(targetId) or targetIdentifier, 'Admin brought player', nil, src, targetIdentifier)
    end
end)

RegisterNetEvent('peleg-admin:server:giveVehicleKeys')
AddEventHandler('peleg-admin:server:giveVehicleKeys', function(data)
    local src = source
    if type(data) ~= 'table' then return end
    local targetId = math.tointeger(tonumber(data.playerId) or 0)
    local vehicleNetId = math.tointeger(tonumber(data.vehicle) or 0)
    
    if not targetId or targetId <= 0 or not GetPlayerName(targetId) or not vehicleNetId or vehicleNetId <= 0 then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Invalid input data.', 'error')
        return
    end
    
    -- Check permission
    if not Permissions.has_permission(src, 'vehicle.givekeys') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to give vehicle keys.', 'error')
        return
    end
    
    -- Get the vehicle entity from network ID
    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 then
        TriggerClientEvent('peleg-admin:client:notify', src, 'Vehicle not found.', 'error')
        return
    end
    
    local vehiclePlate = GetVehicleNumberPlateText(vehicle)
    
    GiveVehicleKeys(vehiclePlate, targetId)
    TriggerClientEvent('peleg-admin:client:notify', src, 'Vehicle keys given to player', 'success')
end)

-- Initialize the Events module
function Events.Initialize()

    if Database and Database.LogAdminAction then
        Database.LogAdminAction("system", "System", "server_start", nil, "Server admin resource started")
    end

    Callbacks.RegisterServerCallback('peleg-admin:giveItem', function(source, cb, playerId, itemName, amount, metadata)
        if not Permissions.has_permission(source, 'item.give') then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to give items.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end

        local targetId = playerId == nil and source or math.tointeger(tonumber(playerId) or 0)
        local cleanItemName = type(itemName) == 'string' and itemName:match('^%s*(.-)%s*$') or ''
        local cleanAmount = Bridge.ParseItemAmount(amount == nil and 1 or amount, 1)

        if not targetId or targetId <= 0 or not GetPlayerName(targetId) or not cleanAmount
            or cleanItemName == '' or #cleanItemName > 128 then
            cb({status = "error", message = "Invalid parameters"})
            return
        end

        local success, error = Bridge.GiveItem(targetId, cleanItemName, cleanAmount, metadata)
        if success then
            local adminName = GetPlayerName(source)
            local adminIdentifier = Bridge.GetIdentifier(source)
            local targetName = GetPlayerName(targetId) or ("Player " .. tostring(targetId))
            
            -- Log the action
            local targetIdentifier = Bridge.GetIdentifier(targetId)
            Database.LogAdminAction(adminIdentifier, adminName, 'give_item', targetName, string.format('Gave %sx %s to %s', cleanAmount, cleanItemName, targetName), nil, source, targetIdentifier)
            
            -- Notify the admin
            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Gave %sx %s to %s', cleanAmount, cleanItemName, targetName), 'success')
            
            cb({status = "ok"})
        else
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to give item: ' .. (error or 'Unknown error'), 'error')
            cb({status = "error", message = error})
        end
    end)

    -- Give money to player
    Callbacks.RegisterServerCallback('peleg-admin:giveMoney', function(source, cb, playerId, moneyType, amount, isOffline, identifier)
        if not hasAnyCallbackPermission(source, { 'admin.givemoney', 'money.give' }) then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to give money.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end

        local parsedAmount = tonumber(amount)
        if not moneyType or not parsedAmount or parsedAmount <= 0 then
            cb({status = "error", message = "Invalid parameters"})
            return
        end

        local targetId, targetName, targetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
        if not isOffline and Bridge.Config.Framework == 'esx' then
            targetId = resolveOnlinePlayerSource(playerId, targetId)
        end
        local targetLookup = targetId or identifier or playerId

        if isOffline and not targetIdentifier and not targetLookup then
            cb({status = "error", message = "Invalid parameters"})
            return
        end

        local success, error
        if isOffline then
            local framework = Bridge.Config.Framework
            if framework == 'qb' or framework == 'qbx' then
                local citizenid = resolveQbCitizenId(targetIdentifier or targetId)
                if not citizenid then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end

                local row = Database.fetchSingle("SELECT money FROM players WHERE citizenid = ? LIMIT 1", {citizenid})
                local moneyJson = { cash = 0, bank = 0, crypto = 0 }
                if row and row.money then
                    local parsed = json.decode(row.money)
                    if parsed then moneyJson = parsed end
                end
                local key = moneyType == 'bank' and 'bank' or (moneyType == 'crypto' and 'crypto' or 'cash')
                moneyJson[key] = tonumber(moneyJson[key] or 0) + parsedAmount
                Database.execute("UPDATE players SET money = ? WHERE citizenid = ?", {json.encode(moneyJson), citizenid})
                success = true
            elseif framework == 'esx' then
                local ident = resolveEsxIdentifier(targetIdentifier or targetId)
                if not ident then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                if Bridge.AddOfflinePlayerMoney then
                    success, error = Bridge.AddOfflinePlayerMoney(ident, moneyType, parsedAmount)
                else
                    error = "Offline ESX money helper is unavailable"
                end
            elseif Bridge.Config.Framework == 'vrp' then
                if Bridge.AddOfflinePlayerMoney then
                    success, error = Bridge.AddOfflinePlayerMoney(targetIdentifier or targetId, moneyType, parsedAmount)
                else
                    error = "Offline vRP money helper is unavailable"
                end
            end
        else
            if not targetLookup then
                cb({
                    status = "error",
                    message = buildCallbackDebugMessage('giveMoney', 'Player lookup failed', playerId, identifier, targetId,
                        targetLookup, isOffline)
                })
                return
            end

            success, error = invokeProtected('Bridge.GiveMoney', Bridge.GiveMoney, targetLookup, parsedAmount, moneyType)
        end
        if success then
            local targetIdentifierForLog = (targetId and Bridge.GetIdentifier(targetId)) or targetIdentifier
            safeLogAdminAction(source, 'give_money', targetName,
                string.format('Gave $%s %s to %s', parsedAmount, moneyType, targetName), targetIdentifierForLog)
            
            -- Notify the admin
            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Gave $%s %s to %s', parsedAmount, moneyType, targetName), 'success')
            
            -- Send update event to refresh player data in UI
            if targetId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = targetId,
                    action = 'refreshPlayerData'
                })
            end
            
            cb({status = "ok"})
        else
            local errorMessage = buildCallbackDebugMessage('giveMoney', error or 'Unknown error', playerId, identifier,
                targetId, targetLookup, isOffline)
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to give money: ' .. errorMessage, 'error')
            cb({status = "error", message = errorMessage})
        end
    end)

    -- Set player money
    Callbacks.RegisterServerCallback('peleg-admin:setMoney', function(source, cb, playerId, moneyType, amount, isOffline, identifier)
        if not Permissions.has_permission(source, 'money.give') or not Permissions.has_permission(source, 'money.remove') then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to set money.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end
        
        if (not playerId and not identifier) or not moneyType or not amount then
            cb({status = "error", message = "Invalid parameters"})
            return
        end
        
        if isOffline then
            cb({status = "error", message = "Cannot set money for offline players"})
            return
        end
        local targetId, targetName, targetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
        if Bridge.Config.Framework == 'esx' then
            targetId = resolveOnlinePlayerSource(playerId, targetId)
        end
        local targetLookup = targetId or identifier or playerId
        if not targetLookup then
            cb({status = "error", message = "Player not found"})
            return
        end

        local success, error = invokeProtected('Bridge.SetMoney', Bridge.SetMoney, targetLookup, moneyType, amount)
        if success then
            safeLogAdminAction(source, 'set_money', targetName,
                string.format('Set %s money to $%s for %s', moneyType, amount, targetName), targetIdentifier)
            
            -- Notify the admin
            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Set %s money to $%s for %s', moneyType, amount, targetName), 'success')
            
            -- Send update event to refresh player data in UI
            if targetId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = targetId,
                    action = 'refreshPlayerData'
                })
            end
            
            cb({status = "ok"})
        else
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to set money: ' .. (error or 'Unknown error'), 'error')
            cb({status = "error", message = error})
        end
    end)

    -- Get player money
    Callbacks.RegisterServerCallback('peleg-admin:getPlayerMoney', function(source, cb, playerId, isOffline, identifier)
        if not Permissions.has_permission(source, 'player.info') then
            cb({status = "error", message = "No permission"})
            return
        end
        
        local moneyData = { cash = 0, bank = 0, crypto = 0 }
        local moneyTypes = {'cash', 'bank', 'crypto'}

        if isOffline then
            -- Read from DB for offline players when available per framework
            if Bridge.Config.Framework == 'qb' or Bridge.Config.Framework == 'qbx' then
                local citizenid = resolveQbCitizenId(identifier or playerId)
                local res = citizenid and Database.fetchSingle("SELECT money FROM players WHERE citizenid = ? LIMIT 1", {citizenid}) or nil
                if res and res.money then
                    local money = json.decode(res.money)
                    if money then
                        moneyData.cash = tonumber(money.cash) or 0
                        moneyData.bank = tonumber(money.bank) or 0
                        moneyData.crypto = tonumber(money.crypto) or 0
                    end
                end
            elseif Bridge.Config.Framework == 'esx' then
                local ident = resolveEsxIdentifier(identifier or playerId)
                if ident and Bridge.GetOfflinePlayerMoney then
                    local offlineMoney = Bridge.GetOfflinePlayerMoney(ident)
                    moneyData.cash = tonumber(offlineMoney.cash) or 0
                    moneyData.bank = tonumber(offlineMoney.bank) or 0
                    moneyData.crypto = tonumber(offlineMoney.crypto) or 0
                end
            elseif Bridge.Config.Framework == 'vrp' then
                local offlineMoney = Bridge.GetOfflinePlayerMoney and Bridge.GetOfflinePlayerMoney(identifier or playerId) or nil
                if type(offlineMoney) == 'table' then
                    moneyData.cash = tonumber(offlineMoney.cash) or 0
                    moneyData.bank = tonumber(offlineMoney.bank) or 0
                    moneyData.crypto = tonumber(offlineMoney.crypto) or 0
                end
            end
            cb({status = "ok", money = moneyData})
            return
        else
            if not playerId then
                cb({status = "error", message = "Invalid player ID"})
                return
            end
            if Bridge.GetMoney then
                for _, moneyType in ipairs(moneyTypes) do
                    local amount = Bridge.GetMoney(playerId, moneyType)
                    moneyData[moneyType] = tonumber(amount) or 0
                end
                cb({status = "ok", money = moneyData})
                return
            else
                cb({status = "error", message = "Bridge.GetMoney not implemented for this framework"})
                return
            end
        end
    end)

    Callbacks.RegisterServerCallback('peleg-admin:getAllItems', function(source, cb, search, limit)
        if not Permissions.has_permission(source, 'admin.menu') then
            cb({ status = "error", message = "No permission", items = {} })
            return
        end

        local items = Bridge.GetAllItems() or {}
        local query = tostring(search or ''):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local maxResults = tonumber(limit) or 40
        if maxResults < 1 then maxResults = 1 end
        if maxResults > 200 then maxResults = 200 end

        local filtered = {}
        for i = 1, #items do
            local item = items[i]
            local itemName = tostring(item and item.name or ''):lower()
            local itemLabel = tostring(item and item.label or ''):lower()
            if query == '' or string.find(itemName, query, 1, true) or string.find(itemLabel, query, 1, true) then
                filtered[#filtered + 1] = item
                if #filtered >= maxResults then
                    break
                end
            end
        end

        cb({ status = "ok", items = filtered })
    end)

    Callbacks.RegisterServerCallback('peleg-admin:getJobs', function(source, cb)
        local ok, jobs = pcall(Bridge.GetJobs)
        if not ok then
            print(('[peleg-admin] Failed to fetch jobs: %s'):format(tostring(jobs)))
            cb({status = "error", message = "Failed to fetch jobs", jobs = {}})
            return
        end

        cb({status = "ok", jobs = type(jobs) == "table" and jobs or {}})
    end)

    -- Get available gangs
    Callbacks.RegisterServerCallback('peleg-admin:getGangs', function(source, cb)
        local ok, gangs = pcall(Bridge.GetGangs)
        if not ok then
            print(('[peleg-admin] Failed to fetch gangs: %s'):format(tostring(gangs)))
            cb({status = "error", message = "Failed to fetch gangs", gangs = {}})
            return
        end

        cb({status = "ok", gangs = type(gangs) == "table" and gangs or {}})
    end)

    Callbacks.RegisterServerCallback('peleg-admin:getGroups', function(source, cb)
        if Bridge.Config.Framework == 'esx' then
            local configuredGroups = Permissions.get_framework_group_options and Permissions.get_framework_group_options() or {}
            local groups = {}

            for i = 1, #configuredGroups do
                local groupName = tostring(configuredGroups[i] or ''):gsub("^%s+", ""):gsub("%s+$", "")
                if groupName ~= '' then
                    groups[#groups + 1] = {
                        name = groupName,
                        label = groupName,
                        type = 'framework'
                    }
                end
            end

            cb({status = "ok", groups = groups})
            return
        end

        if Bridge.Config.Framework ~= 'vrp' or not Bridge.GetGroups then
            cb({status = "error", message = "vRP group management is unavailable", groups = {}})
            return
        end

        local ok, groups = pcall(Bridge.GetGroups)
        if not ok then
            print(('[peleg-admin] Failed to fetch vRP groups: %s'):format(tostring(groups)))
            cb({status = "error", message = "Failed to fetch vRP groups", groups = {}})
            return
        end

        cb({status = "ok", groups = type(groups) == "table" and groups or {}})
    end)

    -- Set player job
    Callbacks.RegisterServerCallback('peleg-admin:setJob', function(source, cb, playerId, jobName, grade, isOffline, identifier)
        if not hasAnyCallbackPermission(source, { 'admin.setjob', 'player.*' }) then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to set jobs.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end
        
        if (not playerId and not identifier) or not jobName then
            cb({status = "error", message = "Invalid parameters"})
            return
        end
        if isOffline then
            local framework = Bridge.Config.Framework
            if framework == 'qb' or framework == 'qbx' then
                local citizenid = resolveQbCitizenId(identifier or playerId)
                if not citizenid then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                local jobJson = { name = jobName, label = jobName, grade = { level = tonumber(grade) or 0, name = tostring(grade or 0) } }
                Database.execute("UPDATE players SET job = ? WHERE citizenid = ?", {json.encode(jobJson), citizenid})
                cb({status = "ok"})
                return
            elseif framework == 'esx' then
                local ident = resolveEsxIdentifier(identifier or playerId)
                if not ident then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                Database.execute("UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?", {jobName, tonumber(grade) or 0, ident})
                cb({status = "ok"})
                return
            else
                cb({status = "error", message = "Offline job edit not supported for this framework"})
                return
            end
        end
        local targetId, targetName, targetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
        if Bridge.Config.Framework == 'esx' then
            targetId = resolveOnlinePlayerSource(playerId, targetId)
        end
        local targetLookup = targetId or identifier or playerId
        if not targetLookup then
            cb({
                status = "error",
                message = buildCallbackDebugMessage('setJob', 'Player lookup failed', playerId, identifier, targetId,
                    targetLookup, isOffline)
            })
            return
        end

        local success, jobError = invokeProtected('Bridge.SetJob', Bridge.SetJob, targetLookup, jobName, grade or 0)
        if success then
            safeLogAdminAction(source, 'set_job', targetName,
                string.format('Set job to %s (Grade: %s)', jobName, tostring(grade or 0)), targetIdentifier)
            
            -- Notify the admin
            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Set %s job to %s (Grade: %s)', targetName, jobName, tostring(grade or 0)), 'success')
            
            -- Send update event to refresh player data in UI
            if targetId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = targetId,
                    action = 'refreshPlayerData'
                })
            end
            
            cb({status = "ok"})
        else
            local errorMessage = buildCallbackDebugMessage('setJob', jobError or 'Failed to set job', playerId, identifier,
                targetId, targetLookup, isOffline)
            TriggerClientEvent('peleg-admin:client:notify', source, errorMessage, 'error')
            cb({status = "error", message = errorMessage})
        end
    end)

    -- Set player gang
    Callbacks.RegisterServerCallback('peleg-admin:setGang', function(source, cb, playerId, gangName, grade, isOffline, identifier)
        if not hasAnyCallbackPermission(source, { 'admin.setjob', 'player.*' }) then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to set gangs.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end
        
        if (not playerId and not identifier) or not gangName then
            cb({status = "error", message = "Invalid parameters"})
            return
        end
        if isOffline then
            local framework = Bridge.Config.Framework
            if framework == 'qb' or framework == 'qbx' then
                local citizenid = resolveQbCitizenId(identifier or playerId)
                if not citizenid then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                -- For QB/QBX, gang is stored separately; if using metadata or other table, adjust here
                -- Minimal support: set job as gang fallback if your schema stores gang similarly
                local gangJson = { name = gangName, label = gangName, grade = { level = tonumber(grade) or 0, name = tostring(grade or 0) } }
                Database.execute("UPDATE players SET gang = ? WHERE citizenid = ?", {json.encode(gangJson), citizenid})
                cb({status = "ok"})
                return
            elseif framework == 'esx' then
                cb({status = "error", message = "Offline gang edit not supported for ESX"})
                return
            else
                cb({status = "error", message = "Offline gang edit not supported for this framework"})
                return
            end
        end
        local targetId, targetName, targetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
        local targetLookup = targetId or identifier or playerId
        if not targetLookup then
            cb({status = "error", message = "Player not found"})
            return
        end

        local success, gangError = invokeProtected('Bridge.SetGang', Bridge.SetGang, targetLookup, gangName, grade or 0)
        if success then
            safeLogAdminAction(source, 'set_gang', targetName,
                string.format('Set gang to %s (Grade: %s)', gangName, tostring(grade or 0)), targetIdentifier)
            
            -- Send update event to refresh player data in UI
            if targetId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = targetId,
                    action = 'refreshPlayerData'
                })
            end
            
            -- Notify the admin
            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Set %s gang to %s (Grade: %s)', targetName, gangName, tostring(grade or 0)), 'success')
            
            cb({status = "ok"})
        else
            local errorMessage = tostring(gangError or 'Failed to set gang')
            TriggerClientEvent('peleg-admin:client:notify', source, errorMessage, 'error')
            cb({status = "error", message = errorMessage})
        end
    end)

    Callbacks.RegisterServerCallback('peleg-admin:addGroup', function(source, cb, playerId, groupName, isOffline, identifier)
        if not Permissions.has_permission(source, '*') then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to manage vRP groups.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end
        if Bridge.Config.Framework == 'esx' then
            local targetGroup = Permissions.normalize_framework_group and Permissions.normalize_framework_group(groupName, 'esx')
                or tostring(groupName or ''):gsub("^%s+", ""):gsub("%s+$", "")
            if targetGroup == '' then
                cb({status = "error", message = "Invalid group"})
                return
            end

            local targetName = tostring(identifier or playerId or 'Offline Player')
            local targetIdentifier = identifier
            local refreshPlayerId = nil
            local success, error = false, nil

            if isOffline == true then
                local ident = resolveEsxIdentifier(identifier or playerId)
                if not ident then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                if not tableExists('users') or not columnExists('users', 'identifier') or not columnExists('users', 'group') then
                    cb({status = "error", message = "users.group column not found"})
                    return
                end

                Database.execute("UPDATE users SET `group` = ? WHERE identifier = ?", { targetGroup, ident })
                targetIdentifier = ident
                targetName = GetPlayerNameFromIdentifier(ident)
                success = true
            else
                local targetId, resolvedTargetName, resolvedTargetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
                targetId = resolveOnlinePlayerSource(playerId, targetId)
                if not targetId then
                    cb({status = "error", message = "Player not found"})
                    return
                end

                success, error = invokeProtected('Bridge.SetFrameworkPermissionGroup', Bridge.SetFrameworkPermissionGroup, targetId, targetGroup)
                refreshPlayerId = targetId
                targetName = resolvedTargetName
                targetIdentifier = resolvedTargetIdentifier
            end

            if not success then
                TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to set group: ' .. (error or 'Unknown error'), 'error')
                cb({status = "error", message = error or 'Failed to set group'})
                return
            end

            Database.LogAdminAction(
                Bridge.GetIdentifier(source),
                GetPlayerName(source),
                'set_group',
                targetName,
                string.format('Set ESX group %s for %s', tostring(targetGroup), targetName),
                nil,
                source,
                targetIdentifier
            )

            if refreshPlayerId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = refreshPlayerId,
                    action = 'refreshPlayerData'
                })
            end

            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Set group %s for %s', tostring(targetGroup), targetName), 'success')
            cb({status = "ok"})
            return
        end
        if Bridge.Config.Framework ~= 'vrp' or not Bridge.AddGroup then
            cb({status = "error", message = "vRP group management is unavailable"})
            return
        end

        local lookupId = isOffline and (identifier or playerId) or playerId
        if not lookupId or not groupName then
            cb({status = "error", message = "Invalid parameters"})
            return
        end

        local success, error = Bridge.AddGroup(lookupId, groupName, isOffline == true)
        if not success then
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to add group: ' .. (error or 'Unknown error'), 'error')
            cb({status = "error", message = error or 'Failed to add group'})
            return
        end

        local targetName = (not isOffline and playerId and GetPlayerName(playerId)) or tostring(identifier or playerId or 'Offline Player')
        local targetIdentifier = (not isOffline and playerId and Bridge.GetIdentifier(playerId)) or identifier
        Database.LogAdminAction(
            Bridge.GetIdentifier(source),
            GetPlayerName(source),
            'add_group',
            targetName,
            string.format('Added vRP group %s to %s', tostring(groupName), targetName),
            nil,
            source,
            targetIdentifier
        )

        if playerId then
            TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                playerId = playerId,
                action = 'refreshPlayerData'
            })
        end

        TriggerClientEvent('peleg-admin:client:notify', source, string.format('Added group %s to %s', tostring(groupName), targetName), 'success')
        cb({status = "ok"})
    end)

    Callbacks.RegisterServerCallback('peleg-admin:removeGroup', function(source, cb, playerId, groupName, isOffline, identifier)
        if not Permissions.has_permission(source, '*') then
            TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to manage vRP groups.', 'error')
            cb({status = "error", message = "No permission"})
            return
        end
        if Bridge.Config.Framework == 'esx' then
            local resetGroup = Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group('user') or 'user'
            resetGroup = Permissions.normalize_framework_group and Permissions.normalize_framework_group(resetGroup, 'esx') or resetGroup
            if resetGroup == '' then
                resetGroup = 'user'
            end

            local targetName = tostring(identifier or playerId or 'Offline Player')
            local targetIdentifier = identifier
            local refreshPlayerId = nil
            local success, error = false, nil

            if isOffline == true then
                local ident = resolveEsxIdentifier(identifier or playerId)
                if not ident then
                    cb({status = "error", message = "Offline player not found"})
                    return
                end
                if not tableExists('users') or not columnExists('users', 'identifier') or not columnExists('users', 'group') then
                    cb({status = "error", message = "users.group column not found"})
                    return
                end

                Database.execute("UPDATE users SET `group` = ? WHERE identifier = ?", { resetGroup, ident })
                targetIdentifier = ident
                targetName = GetPlayerNameFromIdentifier(ident)
                success = true
            else
                local targetId, resolvedTargetName, resolvedTargetIdentifier = resolveOnlinePlayerContext(playerId, identifier)
                targetId = resolveOnlinePlayerSource(playerId, targetId)
                if not targetId then
                    cb({status = "error", message = "Player not found"})
                    return
                end

                success, error = invokeProtected('Bridge.SetFrameworkPermissionGroup', Bridge.SetFrameworkPermissionGroup, targetId, resetGroup)
                refreshPlayerId = targetId
                targetName = resolvedTargetName
                targetIdentifier = resolvedTargetIdentifier
            end

            if not success then
                TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to reset group: ' .. (error or 'Unknown error'), 'error')
                cb({status = "error", message = error or 'Failed to reset group'})
                return
            end

            Database.LogAdminAction(
                Bridge.GetIdentifier(source),
                GetPlayerName(source),
                'remove_group',
                targetName,
                string.format('Reset ESX group to %s for %s', tostring(resetGroup), targetName),
                nil,
                source,
                targetIdentifier
            )

            if refreshPlayerId then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = refreshPlayerId,
                    action = 'refreshPlayerData'
                })
            end

            TriggerClientEvent('peleg-admin:client:notify', source, string.format('Reset group to %s for %s', tostring(resetGroup), targetName), 'success')
            cb({status = "ok"})
            return
        end
        if Bridge.Config.Framework ~= 'vrp' or not Bridge.RemoveGroup then
            cb({status = "error", message = "vRP group management is unavailable"})
            return
        end

        local lookupId = isOffline and (identifier or playerId) or playerId
        if not lookupId or not groupName then
            cb({status = "error", message = "Invalid parameters"})
            return
        end

        local success, error = Bridge.RemoveGroup(lookupId, groupName, isOffline == true)
        if not success then
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to remove group: ' .. (error or 'Unknown error'), 'error')
            cb({status = "error", message = error or 'Failed to remove group'})
            return
        end

        local targetName = (not isOffline and playerId and GetPlayerName(playerId)) or tostring(identifier or playerId or 'Offline Player')
        local targetIdentifier = (not isOffline and playerId and Bridge.GetIdentifier(playerId)) or identifier
        Database.LogAdminAction(
            Bridge.GetIdentifier(source),
            GetPlayerName(source),
            'remove_group',
            targetName,
            string.format('Removed vRP group %s from %s', tostring(groupName), targetName),
            nil,
            source,
            targetIdentifier
        )

        if playerId then
            TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                playerId = playerId,
                action = 'refreshPlayerData'
            })
        end

        TriggerClientEvent('peleg-admin:client:notify', source, string.format('Removed group %s from %s', tostring(groupName), targetName), 'success')
        cb({status = "ok"})
    end)

    -- Get player job info
    Callbacks.RegisterServerCallback('peleg-admin:getPlayerJobInfo', function(source, cb, playerId, isOffline, identifier)
        if not hasAnyCallbackPermission(source, { 'admin.view', 'player.info', 'player.*', 'admin.menu' }) then
            cb({status = "error", message = "No permission"})
            return
        end
        
        local lookupId = isOffline and (identifier or playerId) or playerId
        if not lookupId then
            cb({status = "error", message = "Invalid player reference"})
            return
        end
        
        local okPlayerData, playerData = pcall(Bridge.GetPlayerData, lookupId, isOffline)
        if not okPlayerData then
            print(('^1[peleg-admin] Bridge.GetPlayerData failed: %s^7'):format(tostring(playerData)))
            cb({status = "error", message = tostring(playerData)})
            return
        end

        if playerData then
            cb({status = "ok", jobInfo = {
                job = playerData.job,
                gang = playerData.gang,
                groups = playerData.groups or {}
            }})
        else
            cb({status = "error", message = "Player not found"})
        end
    end)

    -- Get player vehicles
    Callbacks.RegisterServerCallback('peleg-admin:getPlayerVehicles', function(source, cb, playerId, isOffline, identifier)
        if not Permissions.has_permission(source, 'player.info') then
            cb({status = "error", message = "No permission"})
            return
        end
        
        local lookupId = isOffline and (identifier or playerId) or playerId
        if not lookupId then
            cb({status = "error", message = "Invalid player reference"})
            return
        end
        
        local okVehicles, vehicles = pcall(Bridge.GetPlayerVehicles, lookupId, isOffline)
        if not okVehicles then
            print(('^1[peleg-admin] Bridge.GetPlayerVehicles failed: %s^7'):format(tostring(vehicles)))
            cb({status = "error", message = tostring(vehicles)})
            return
        end

        vehicles = vehicles or {}
        cb({status = "ok", vehicles = vehicles})
    end)

    Callbacks.RegisterServerCallback('peleg-admin:addPlayerVehicle', function(source, cb, playerId, model, plate, garage, isOffline, identifier)
        if not Permissions.has_permission(source, 'vehicle.give') then
            cb({status = "error", message = "No permission"})
            return
        end

        local vehicleModel = tostring(model or ''):gsub("^%s+", ""):gsub("%s+$", "")
        local offlineLookup = isOffline == true
        local targetId = tonumber(playerId)
        local targetLookup = offlineLookup and (identifier or playerId) or (targetId or source)

        if Bridge.Config.Framework == 'esx' and not offlineLookup then
            local resolvedTargetId = resolveOnlinePlayerSource(playerId, select(1, resolveOnlinePlayerContext(playerId, identifier)))
            targetId = resolvedTargetId or targetId
            targetLookup = targetId
        end

        if vehicleModel == '' then
            cb({status = "error", message = "Missing required parameters"})
            return
        end

        if not targetLookup then
            cb({
                status = "error",
                message = buildCallbackDebugMessage('addPlayerVehicle', 'Player lookup failed', playerId, identifier,
                    targetId, targetLookup, isOffline)
            })
            return
        end

        local success, message = invokeProtected(
            'Bridge.GiveVehicle',
            Bridge.GiveVehicle,
            targetLookup,
            vehicleModel,
            offlineLookup,
            identifier,
            plate,
            garage
        )

        if success then
            if targetId and not offlineLookup then
                TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                    playerId = targetId,
                    action = 'refreshPlayerData'
                })
            end
            cb({status = "ok", plate = message})
        else
            cb({
                status = "error",
                message = buildCallbackDebugMessage('addPlayerVehicle', message or 'Failed to add vehicle', playerId,
                    identifier, targetId, targetLookup, isOffline)
            })
        end
    end)

    -- Delete player vehicle
    Callbacks.RegisterServerCallback('peleg-admin:deletePlayerVehicle', function(source, cb, playerId, plate, isOffline, identifier)
        if not Permissions.has_permission(source, 'vehicle.remove') then
            cb({status = "error", message = "No permission"})
            return
        end
        
        if not playerId or not plate then
            cb({status = "error", message = "Missing required parameters"})
            return
        end
        
        local targetLookup = isOffline and (identifier or playerId) or playerId
        local refreshPlayerId = tonumber(playerId)
        if Bridge.Config.Framework == 'esx' and not isOffline then
            refreshPlayerId = resolveOnlinePlayerSource(playerId, select(1, resolveOnlinePlayerContext(playerId, identifier)))
            targetLookup = refreshPlayerId
        end

        if not targetLookup then
            cb({
                status = "error",
                message = buildCallbackDebugMessage('deletePlayerVehicle', 'Player lookup failed', playerId, identifier,
                    refreshPlayerId, targetLookup, isOffline)
            })
            return
        end

        local success, message = invokeProtected('Bridge.DeleteVehicleForPlayer', Bridge.DeleteVehicleForPlayer, targetLookup, nil,
            plate, isOffline == true)
        if success then
            TriggerClientEvent('peleg-admin:client:updatePlayerData', source, {
                playerId = refreshPlayerId or playerId,
                action = 'refreshPlayerData'
            })
            cb({status = "ok"})
        else
            cb({
                status = "error",
                message = buildCallbackDebugMessage('deletePlayerVehicle', message or 'Failed to delete vehicle', playerId,
                    identifier, refreshPlayerId, targetLookup, isOffline)
            })
        end
    end)
end

return Events
