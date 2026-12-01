---@class Bridge
Bridge = {}

if IsDuplicityVersion() and Database then
    Database.execute([[
        CREATE TABLE IF NOT EXISTS peleg_player_data (
            id INT AUTO_INCREMENT PRIMARY KEY,
            license VARCHAR(100) NOT NULL,
            data LONGTEXT NOT NULL,
            UNIQUE KEY (license)
        )
    ]])
    
    print("^2[INFO] Database tables initialized^7")
end

--- Check whether a table contains a given value.
---@param tbl table
---@param value any
---@return boolean
Utils.TableContainsValue = function(tbl, value)
    if not tbl or type(tbl) ~= 'table' then return false end
    for _, v in pairs(tbl) do
        if v == value then return true end
    end
    return false
end

-- Load framework bridge

local frameworks = {
    qb = true,
    esx = true,
    qbx = true,
    vrp = true
}

local function ensureVrpInterface(forceReload)
    if type(vRP) == "table" and type(vRP.getUserId) == "function" then
        return true
    end

    if type(_G.PelegEnsureVrp) == "function" then
        local ok, ready = pcall(_G.PelegEnsureVrp, forceReload == true)
        if ok and ready then
            return true
        end
    end

    return type(vRP) == "table" and type(vRP.getUserId) == "function"
end

local cachedEsxObject = nil

---@param forceReload boolean|nil
---@return table|nil
local function ensureEsxInterface(forceReload)
    if forceReload ~= true and type(cachedEsxObject) == "table" then
        return cachedEsxObject
    end

    if GetResourceState('es_extended') ~= 'started' then
        cachedEsxObject = nil
        return nil
    end

    local okExport, exportObject = pcall(function()
        return exports['es_extended']:getSharedObject()
    end)

    if okExport and type(exportObject) == "table" then
        cachedEsxObject = exportObject
        return cachedEsxObject
    end

    local eventObject = nil
    local okEvent = pcall(function()
        TriggerEvent('esx:getSharedObject', function(sharedObject)
            eventObject = sharedObject
        end)
    end)

    if okEvent and type(eventObject) == "table" then
        cachedEsxObject = eventObject
        return cachedEsxObject
    end

    cachedEsxObject = nil
    return nil
end

Bridge.GetEsxSharedObject = ensureEsxInterface

--- Detect which framework is running.
---@return string
local function DetectFramework()
    print("^3[DEBUG] Detecting framework...^7")
    local hasEsx = GetResourceState('es_extended') == 'started'
    local hasQbx = GetResourceState('qbx_core') == 'started'
    local hasQb = GetResourceState('qb-core') == 'started'

    if hasEsx and (hasQb or hasQbx) then
        print("^3[DEBUG] Multiple frameworks detected; preferring ESX over QB/QBX for bridge load^7")
    end

    if hasEsx then
        local result = ensureEsxInterface(false)
        if result then
            AddEventHandler('esx:playerLoaded', function(playerId, _)
                if playerId then
                    Bridge.SavePlayerIdentifiers(playerId)
                end
            end)
            return "esx"
        end
    end

    if hasQbx then
        return "qbx"
    end

    if hasQb then
        local success, result = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if success and result then
            AddEventHandler('QBCore:Server:PlayerLoaded', function(_)
                local src = source
                if src then
                    Bridge.SavePlayerIdentifiers(src)
                end
            end)
            return "qb"
        end
    end

    if GetResourceState('vrp') == 'started' and ensureVrpInterface(false) then
        return "vrp"
    end
    return "qb" -- Default to QB if no framework is detected
end

Bridge.DetectFramework = DetectFramework

---@return string
local function resolveFrameworkForBridgeLoad()
    if type(Config) == 'table' and frameworks[Config.Framework] then
        return Config.Framework
    end

    local detectedFramework = DetectFramework()
    if type(Config) == 'table' then
        Config.Framework = detectedFramework
    end

    return detectedFramework
end

Bridge.GetActiveFrameworkName = resolveFrameworkForBridgeLoad

if type(Config) == 'table' and not frameworks[Config.Framework] then
    local preloadFramework = resolveFrameworkForBridgeLoad()
    print('^2[INFO] Preloaded framework for bridge files: ' .. tostring(preloadFramework) .. '^7')
end

--- Setup the Bridge configuration.
---@return Bridge
function Bridge.Setup()
    if not Config.Framework or not frameworks[Config.Framework] then
        local detected = Bridge.DetectFramework()
        print('^2[INFO] Detected framework: ' .. detected .. '^7')
        Config.Framework = detected
    else
        print('^2[INFO] Using configured framework: ' .. Config.Framework .. '^7')
    end
    if not frameworks[Config.Framework] then
        print('^1[ERROR] Invalid framework specified in config.^7')
        Config.Framework = 'qb'
    end
    print('^2[INFO] Framework bridge initialized: ' .. Config.Framework .. '^7')
    Bridge.Config = Config
    return Bridge
end

local PLAYER_DATA_CACHE_TTL_MS = 45000
local playerDataCache = {}

local function nowMs()
    if GetGameTimer then
        return GetGameTimer()
    end
    return math.floor(os.clock() * 1000)
end

local function deepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for k, v in pairs(value) do
        copy[deepCopy(k, seen)] = deepCopy(v, seen)
    end
    return copy
end

local function setPlayerDataCache(license, data)
    if not license or type(data) ~= "table" then return end
    playerDataCache[license] = {
        data = deepCopy(data),
        updatedAt = nowMs()
    }
end

local function getPlayerDataCache(license)
    local entry = playerDataCache[license]
    if not entry then return nil end
    if (nowMs() - (entry.updatedAt or 0)) > PLAYER_DATA_CACHE_TTL_MS then
        playerDataCache[license] = nil
        return nil
    end
    return deepCopy(entry.data)
end

local function tablesEqualShallow(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if b[k] ~= v then
            return false
        end
    end
    for k, v in pairs(b) do
        if a[k] ~= v then
            return false
        end
    end
    return true
end

function Bridge.GetSQLPlayerData(license)
    if not license or not Database then return {} end

    local cached = getPlayerDataCache(license)
    if cached then
        return cached
    end

    local result = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", {license})
    local currentTime = os.date('%Y-%m-%d %H:%M:%S')
    
    if result and result.data then
        local data = json.decode(result.data or "{}") or {}
        local shouldUpdate = false

        if data.playtime == nil then
            data.playtime = 0
            shouldUpdate = true
        else
            data.playtime = tonumber(data.playtime) or 0
        end

        if data.last_seen == nil then
            data.last_seen = currentTime
            shouldUpdate = true
        end

        if data.created_at == nil then
            data.created_at = data.last_seen or currentTime
            shouldUpdate = true
        end

        if data.warnings == nil then
            data.warnings = {}
            shouldUpdate = true
        end

        if data.identifiers == nil then
            data.identifiers = {}
            shouldUpdate = true
        end

        local computedScore = Bridge.RecalculateTrustScore(data)
        local storedScore = tonumber(data.trust_score)
        if storedScore == nil or storedScore ~= computedScore then
            data.trust_score = computedScore
            shouldUpdate = true
        else
            data.trust_score = storedScore
        end

        if shouldUpdate then
            Bridge.UpdatePlayerPlayData(license, data)
        else
            setPlayerDataCache(license, data)
        end

        return deepCopy(data)
    else
        local newData = {
            playtime = 0,
            last_seen = currentTime,
            created_at = currentTime,
            warnings = {},
            identifiers = {},
            trust_score = 100
        }
        Database.execute("INSERT IGNORE INTO peleg_player_data (license, data) VALUES (?, ?)", {license, json.encode(newData)})
        setPlayerDataCache(license, newData)
        return deepCopy(newData)
    end
end

function Bridge.UpdatePlayerPlayData(license, data)
    if not license or type(data) ~= "table" or not Database then return false end
    local encoded = json.encode(data)
    local ok = Database.execute("UPDATE peleg_player_data SET data = ? WHERE license = ?", {encoded, license})
    if ok then
        setPlayerDataCache(license, data)
    end
    return ok
end

function Bridge.SavePlayerIdentifiers(playerId)
    if not playerId then return end
    
    local license = GetPlayerIdentifierByType(playerId, "license")
    if not license then return end
    
    local identifiers = {}
    local playerIdentifiers = GetPlayerIdentifiers(playerId)
    if not playerIdentifiers or #playerIdentifiers == 0 then return end
    
    for _, id in ipairs(playerIdentifiers) do
        if string.find(id, "steam:") then
            identifiers.steam = id
        elseif string.find(id, "license:") then
            identifiers.license = id
        elseif string.find(id, "discord:") then
            identifiers.discord = id
        elseif string.find(id, "ip:") then
            identifiers.ip = id
        elseif string.find(id, "xbox:") then
            identifiers.xbox = id
        elseif string.find(id, "live:") then
            identifiers.live = id
        elseif string.find(id, "fivem:") then
            identifiers.fivem = id
        end
    end
    
    -- Get or create player data
    local data = Bridge.GetSQLPlayerData(license)
    local playerName = GetPlayerName(playerId) or "Unknown"
    local currentIdentifiers = (data and type(data.identifiers) == "table") and data.identifiers or {}
    local changed = not tablesEqualShallow(currentIdentifiers, identifiers) or (data.name or "") ~= playerName
    if not changed then
        return
    end

    data.identifiers = identifiers
    data.name = playerName
    if Config and Config.Framework == 'vrp' and ensureVrpInterface(false) and vRP and vRP.getUserId then
        local ok, vrpUserId = pcall(vRP.getUserId, { playerId })
        if ok and vrpUserId ~= nil then
            data.vrp_user_id = tonumber(vrpUserId) or vrpUserId
        end
    end
    
    -- Update player data with identifiers
    Bridge.UpdatePlayerPlayData(license, data)
end 

function Bridge.AddPlayerPlayTime(license, additionalTime)
    if not license then return end
    local data = Bridge.GetSQLPlayerData(license)
    data.playtime = (tonumber(data.playtime) or 0) + (tonumber(additionalTime) or 0)
    data.last_seen = os.date('%Y-%m-%d %H:%M:%S')
    data.trust_score = Bridge.RecalculateTrustScore(data)
    Bridge.UpdatePlayerPlayData(license, data)
end

function Bridge.AddWarningToPlayer(license, warning)
    if not license then return {} end
    local data = Bridge.GetSQLPlayerData(license)
    
    -- Initialize warnings array if it doesn't exist
    data.warnings = data.warnings or {}
    
    -- Add new warning
    table.insert(data.warnings, {
        reason = warning.reason,
        admin = warning.admin,
        date = os.date('%Y-%m-%d %H:%M:%S')
    })
    data.trust_score = Bridge.RecalculateTrustScore(data)
    
    -- Update player data
    Bridge.UpdatePlayerPlayData(license, data)
    
    return data.warnings
end

---@param data table
---@return number
function Bridge.RecalculateTrustScore(data)
    local playtime = tonumber(data.playtime or 0) or 0
    local warnings = data.warnings or {}
    local warnsCount = 0
    local now = os.time()
    for _, warning in ipairs(warnings) do
        local isActive = true
        if type(warning) == "table" then
            local revokedAt = warning.revoked_at or warning.revokedAt or warning.revoked
            if revokedAt and revokedAt ~= "" then
                isActive = false
            end
            local expiration = warning.expirationTime or warning.expires or warning.expires_at
            if isActive and expiration ~= nil then
                local expNum = tonumber(expiration)
                if expNum and expNum > 0 and expNum <= now then
                    isActive = false
                end
            end
        end
        if isActive then
            warnsCount = warnsCount + 1
        end
    end

    local score = 50 + math.min(50, math.floor(playtime / 60))
    score = score - (warnsCount * 10)
    if score < 0 then score = 0 end
    if score > 100 then score = 100 end
    return score
end

function Bridge.GetPlayerWarnings(license)
    if not license then return {} end
    local data = Bridge.GetSQLPlayerData(license)
    return data.warnings or {}
end

function Bridge.CalculateAccountAge(createdAt)
    if not createdAt then return 0 end
    
    local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
    local year, month, day, hour, min, sec = createdAt:match(pattern)
    
    if not year then return 0 end
    
    local createdTimestamp = os.time({
        year = tonumber(year),
        month = tonumber(month),
        day = tonumber(day),
        hour = tonumber(hour),
        min = tonumber(min),
        sec = tonumber(sec)
    })
    
    local currentTime = os.time()
    local diffSeconds = currentTime - createdTimestamp
    local diffDays = math.floor(diffSeconds / (24 * 60 * 60))
    
    return diffDays
end

if IsDuplicityVersion() then
    local lastPlayTimeUpdate = {}

    AddEventHandler('playerJoining', function()
        local playerId = tonumber(source)
        if not playerId then return end
        lastPlayTimeUpdate[playerId] = os.time()
        if Database then Bridge.SavePlayerIdentifiers(playerId) end
    end)

    AddEventHandler('playerDropped', function()
        local playerId = tonumber(source)
        if playerId then lastPlayTimeUpdate[playerId] = nil end
    end)

    CreateThread(function()
        while true do
            Wait(15000)
            for _, id in ipairs(GetPlayers()) do
                local playerId = tonumber(id)
                if playerId then
                    local now = os.time()
                    local lastUpdate = lastPlayTimeUpdate[playerId] or now
                    lastPlayTimeUpdate[playerId] = lastUpdate
                    Bridge.SavePlayerIdentifiers(playerId)
                    if now - lastUpdate >= 300 then
                        local license = GetPlayerIdentifierByType(playerId, 'license')
                        if license then
                            lastPlayTimeUpdate[playerId] = now
                            Bridge.AddPlayerPlayTime(license, 5)
                        end
                    end
                end
            end
        end
    end)
end

--- Get complete player data including inventory and vehicles
---@param playerIdentifier string|number Player ID or identifier
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetCompletePlayerData(playerIdentifier, isOffline)
    local playerData = Bridge.GetPlayerData(playerIdentifier, isOffline)
    
    if playerData then
        if not playerData.inventory or #playerData.inventory == 0 then
            playerData.inventory = Bridge.GetPlayerInventory(playerIdentifier, isOffline) or {}
        end
        
        if not playerData.vehicles or #playerData.vehicles == 0 then
            playerData.vehicles = Bridge.GetPlayerVehicles(playerIdentifier, isOffline) or {}
        end
    end
    
    return playerData
end



--@param search string optional search term
--@return table allPlayers all players table 
function Bridge.GetAllPlayers(search)
    search = search or ""
    local onlinePlayers = Bridge.GetOnlinePlayers() or {}
    local offlinePlayers = {}
    
    -- Set online flag for online players
    for i, player in ipairs(onlinePlayers) do
        onlinePlayers[i].isOnline = true
    end
    
    -- Get offline players with search functionality
    if Database and Database.query and Bridge.GetOfflinePlayers then
        offlinePlayers = Bridge.GetOfflinePlayers(search) or {}
        
        for i, player in ipairs(offlinePlayers) do
            offlinePlayers[i].isOnline = false
        end
    end
    
    local allPlayers = {}
    ---@type table<string, boolean>
    local addedCitizenIds = {}
    ---@type table<string, boolean>
    local addedLicenses = {}
    
    -- Always add all online players first (regardless of search)
    for _, player in ipairs(onlinePlayers) do
        -- Apply search filter only if searching with 3+ characters
        if search == "" or string.len(search) < 3 or Bridge.PlayerMatchesSearch(player, search) then
            table.insert(allPlayers, player)
            if player.citizenid and player.citizenid ~= "" then
                addedCitizenIds[tostring(player.citizenid)] = true
            end
            if player.identifiers then
                for _, identifier in pairs(player.identifiers) do
                    if identifier and string.find(identifier, "license:") then
                        addedLicenses[identifier] = true
                    end
                end
            end
        end
    end
    
    -- Add offline players only if they're not already online
    for _, player in ipairs(offlinePlayers) do
        local shouldAdd = true
        
        if player.citizenid and addedCitizenIds[tostring(player.citizenid)] then
            shouldAdd = false
        else
            if (not player.citizenid or player.citizenid == "") and player.identifiers then
                for _, identifier in pairs(player.identifiers) do
                    if identifier and string.find(identifier, "license:") and addedLicenses[identifier] then
                        shouldAdd = false
                        break
                    end
                end
            end
        end
        
        if shouldAdd then
            table.insert(allPlayers, player)
        end
    end
    
    return allPlayers
end

-- Helper function to check if player matches search
function Bridge.PlayerMatchesSearch(player, search)
    if not search or search == "" then return true end
    
    local searchLower = string.lower(search)
    
    -- Search in name
    if player.name and string.find(string.lower(player.name), searchLower, 1, true) then
        return true
    end
    
    -- Search in identifier
    if player.identifier and string.find(string.lower(player.identifier), searchLower, 1, true) then
        return true
    end
    
    -- Search in citizen ID
    if player.citizenid and string.find(string.lower(player.citizenid), searchLower, 1, true) then
        return true
    end
    
    -- Search in identifiers array
    if player.identifiers then
        for _, id in pairs(player.identifiers) do
            if id and string.find(string.lower(id), searchLower, 1, true) then
                return true
            end
        end
    end
    
    return false
end



--- Delete a player's vehicle.
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleId number|nil
---@param vehiclePlate string|nil
---@param isOffline boolean Whether this is an offline operation
---@return boolean, string
function Bridge.DeleteVehicleForPlayer(targetId, vehicleId, vehiclePlate, isOffline)
    -- Framework-specific implementations are in framework vehicle files
    return false, "Framework-specific implementation required"
end

function Bridge.DeleteQbOwnedVehicle(targetId, vehicleId, vehiclePlate, isOffline, getPlayer)
    local citizenId, license = '', ''
    if isOffline then
        if type(targetId) == 'number' then
            local row = Database.fetchSingle('SELECT citizenid, license FROM players WHERE id = ?', { targetId })
            if row then citizenId, license = row.citizenid or '', row.license or '' end
        elseif type(targetId) == 'string' and targetId:sub(1, 8) == 'license:' then
            return Database.DeleteOwnedVehicleRow('player_vehicles', 'plate',
                'license = ? OR citizenid IN (SELECT citizenid FROM players WHERE license = ?)',
                { targetId, targetId }, vehicleId, vehiclePlate)
        elseif type(targetId) == 'string' then
            citizenId = targetId
            license = Database.scalar('SELECT license FROM players WHERE citizenid = ?', { citizenId }) or ''
        end
    else
        local player = getPlayer(tonumber(targetId))
        if not player then return false, 'Player not found' end
        local data = player.PlayerData or player
        citizenId = data.citizenid or ''
        license = data.license or Bridge.GetIdentifier(tonumber(targetId)) or ''
    end
    if citizenId == '' and license == '' then return false, 'Vehicle owner not found' end
    return Database.DeleteOwnedVehicleRow('player_vehicles', 'plate',
        "citizenid = NULLIF(?, '') OR (NULLIF(citizenid, '') IS NULL AND license = NULLIF(?, ''))",
        { citizenId, license }, vehicleId, vehiclePlate)
end

--- Update a player's owned vehicle plate.
---@param targetId number|string
---@param oldPlate string
---@param newPlate string
---@return boolean, string
function Bridge.UpdateVehiclePlateForPlayer(targetId, oldPlate, newPlate)
    return false, "Framework-specific implementation required"
end

--- Generate a random vehicle plate.
---@return string
function GenerateRandomPlate()
    local charset = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local length = 8
    local plate = ""
    for i = 1, length do
        local rand = math.random(1, #charset)
        plate = plate .. string.sub(charset, rand, rand)
    end
    return plate
end

Bridge.GetConfig = function() return Config end

_G.Bridge = Bridge

exports('GetBridge', function()
    return Bridge
end)

--- Update an admin's level/group by group name.
---@param identifier string
---@param level string
---@return boolean
function Bridge.UpdateAdminLevel(identifier, level)
    if not Database or not identifier or not level then return false end
    local group = Database.fetchAll("SELECT id FROM admin_groups WHERE name = ?", { level })
    if not group or not group[1] then return false end
    local existing = Database.fetchAll("SELECT id FROM admin_users WHERE identifier = ?", { identifier })
    if existing and existing[1] then
        Database.execute("UPDATE admin_users SET group_id = ? WHERE identifier = ?", { group[1].id, identifier })
    else
        -- Verify the group exists before inserting
        local groupExists = Database.fetchSingle("SELECT id FROM admin_groups WHERE id = ?", {group[1].id})
        if groupExists then
            local success = Database.execute("INSERT IGNORE INTO admin_users (identifier, group_id) VALUES (?, ?)", { identifier, group[1].id })
            if not success then
                print("^1[ERROR] Failed to add admin user: " .. identifier .. " to group: " .. level .. "^7")
                return false
            end
        else
            print("^1[ERROR] Group ID " .. group[1].id .. " does not exist in admin_groups table^7")
            return false
        end
    end
    if Permissions and Permissions.reload_permissions then
        Permissions.reload_permissions()
    end
    return true
end

--- Ban a player
---@param targetId number The ID of the player to ban
---@param adminName string Name of the admin who issued the ban
---@param reason string Reason for the ban
---@param duration number Duration of the ban in hours (0 for permanent)
---@return boolean, string
function Bridge.BanPlayer(targetId, adminName, reason, duration)
    if not targetId then return false, "Invalid player ID" end
    
    local identifiers = GetPlayerIdentifiers(targetId)
    if not identifiers or #identifiers == 0 then
        return false, "Could not retrieve player identifiers"
    end
    
    local license = GetPlayerIdentifierByType(targetId, "license")
    if not license then 
        return false, "Could not retrieve player license"
    end
    
    local targetName = GetPlayerName(targetId)
    local currentTime = os.date('%Y-%m-%d %H:%M:%S')
    
    -- Use the BanManager to ban the player
    if BanManager then
        -- The fifth parameter is the player name
        local success = BanManager.ban_player(license, adminName, reason, duration, targetName)
        
        -- Log the ban in player data for history
        local playerData = Bridge.GetSQLPlayerData(license)
        playerData.ban_history = playerData.ban_history or {}
        table.insert(playerData.ban_history, {
            reason = reason,
            admin = adminName,
            date = currentTime,
            duration = duration
        })
        Bridge.UpdatePlayerPlayData(license, playerData)
        
        return success, success and "Player banned successfully" or "Failed to ban player"
    else
        return false, "Ban Manager not initialized"
    end
end

--- Kick a player
---@param targetId number The ID of the player to kick
---@param adminName string Name of the admin who issued the kick
---@param reason string Reason for the kick
---@return boolean
function Bridge.KickPlayer(targetId, adminName, reason)
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        return false
    end

    reason = tostring(reason or 'No reason specified')
    local license = GetPlayerIdentifierByType(targetId, "license")
    local currentTime = os.date('%Y-%m-%d %H:%M:%S')
    
    -- Log the kick in player data when identity data is available, but do not block the kick.
    if license then
        local playerData = Bridge.GetSQLPlayerData(license)
        playerData.kick_history = playerData.kick_history or {}
        table.insert(playerData.kick_history, {
            reason = reason,
            admin = adminName,
            date = currentTime
        })
        Bridge.UpdatePlayerPlayData(license, playerData)
    end
    
    -- Kick the player
    DropPlayer(targetId, "You have been kicked. Reason: " .. reason)
    
    return true
end

if IsDuplicityVersion() then
RegisterNetEvent("peleg-admin:server:addWarning", function(targetId, reason)
    local src = source
    if not Permissions.has_permission(src, 'player.warn') then return end
    
    local license = GetPlayerIdentifierByType(targetId, "license")
    if not license then return end
    
    local admin = GetPlayerName(src)
    local warning = {
        reason = reason,
        admin = admin
    }
    
    local warnings = Bridge.AddWarningToPlayer(license, warning)
    
    -- Notify the target player
    TriggerClientEvent("peleg-admin:client:notifyWarning", targetId, {
        admin = admin,
        reason = reason
    })
    
    -- Return updated warnings to the UI
    TriggerClientEvent("peleg-admin:client:updateWarnings", src, warnings)
end)

RegisterNetEvent("peleg-admin:server:getPlayerWarnings", function(targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.info') then return end
    
    local license = GetPlayerIdentifierByType(targetId, "license")
    if not license then return end
    
    local warnings = Bridge.GetPlayerWarnings(license)
    TriggerClientEvent("peleg-admin:client:updateWarnings", src, warnings)
end)

RegisterNetEvent("peleg-admin:server:banPlayer", function(targetId, reason, duration)
    local src = source
    if not Permissions.has_permission(src, 'ban.add') then return end
    
    local admin = GetPlayerName(src)
    local success, message = Bridge.BanPlayer(targetId, admin, reason, duration)
    
    TriggerClientEvent("peleg-admin:client:banResult", src, success, message)
end)

RegisterNetEvent("peleg-admin:server:kickPlayer", function(targetId, reason)
    local src = source
    if not Permissions.has_permission(src, 'player.kick') then return end
    
    local admin = GetPlayerName(src)
    local success = Bridge.KickPlayer(targetId, admin, reason)
    
    TriggerClientEvent("peleg-admin:client:kickResult", src, success)
end)

RegisterNetEvent("peleg-admin:server:refreshPlayerData", function(targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.info') then return end
    
    local playerData = Bridge.GetPlayerData(targetId, false)
    
    -- Make sure warnings are properly included
    if playerData and playerData.stats then
        local license = GetPlayerIdentifierByType(targetId, "license")
        if license then
            local sqlData = Bridge.GetSQLPlayerData(license)
            if sqlData and sqlData.warnings then
                playerData.stats.warnings = sqlData.warnings
                playerData.warnings = sqlData.warnings
                playerData.warns = sqlData.warnings
            end
        end
    end
    
    TriggerClientEvent("peleg-admin:client:refreshPlayerData", src, playerData)
end)
end

--- Get all bans
---@return table
function Bridge.GetAllBans()
    if BanManager then
        return BanManager.get_all_bans(true, 1000) -- Include expired bans, limit to 1000
    end
    return {}
end

--- Check if a player is banned
---@param license string
---@return boolean, string
function Bridge.IsPlayerBanned(license)
    if not license then return false, "" end
    
    if BanManager then
        local isBanned, banInfo = BanManager.is_player_banned({license})
        if isBanned and banInfo then
            return true, banInfo.reason or "You are banned from this server"
        end
    end
    
    return false, ""
end

--- Parse a date string into a timestamp
---@param dateString string
---@return number|nil
function ParseDate(dateString)
    if not dateString then return nil end
    
    local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
    local year, month, day, hour, min, sec = dateString:match(pattern)
    
    if not year then return nil end
    
    return os.time({
        year = tonumber(year),
        month = tonumber(month),
        day = tonumber(day),
        hour = tonumber(hour),
        min = tonumber(min),
        sec = tonumber(sec)
    })
end

--- Get player identifier based on the configured framework
---@param playerId number
---@return string|nil
function Bridge.GetIdentifier(playerId)
    if not playerId then return nil end
    
    local identifiers = GetPlayerIdentifiers(playerId)
    if not identifiers then return nil end
    
    -- Try to get the most reliable identifier based on framework
    for _, identifier in ipairs(identifiers) do
        if identifier:match("license:") then
            return identifier
        end
    end
    
    -- Fallback to steam if license not found
    for _, identifier in ipairs(identifiers) do
        if identifier:match("steam:") then
            return identifier
        end
    end
    
    -- Last resort - return first identifier
    return identifiers[1]
end

--- Get all player identifiers
---@param playerId number
---@return table
function Bridge.GetAllIdentifiers(playerId)
    if not playerId then return {} end
    return GetPlayerIdentifiers(playerId) or {}
end

--- Get list of admins for admin management UI (Enhanced)
---@return table
function Bridge.GetAdminList()
    local adminsList = {}
    
    -- Get admin users from the database
    if Database then
        local admins = Database.fetchAll([[
            SELECT au.id, au.identifier, au.username, au.password, ag.name as group_name, ag.color, ag.permissions, au.created_at
            FROM admin_users au
            JOIN admin_groups ag ON au.group_id = ag.id
            ORDER BY au.created_at DESC
        ]])
        
        if admins then
            for _, admin in ipairs(admins) do
                -- Try to find the player name for online players
                local playerName = "Unknown"
                local isOnline = false
                local identifiers = admin.identifier and {admin.identifier} or {}
                
                -- Check if player is online
                for _, playerId in ipairs(GetPlayers()) do
                    local playerIdentifiers = Permissions.account_identifiers(playerId)
                    if playerIdentifiers then
                        for _, playerIdent in ipairs(playerIdentifiers) do
                            if playerIdent == admin.identifier then
                                playerName = GetPlayerName(playerId)
                                isOnline = true
                                identifiers = playerIdentifiers
                                break
                            end
                        end
                    end
                    if isOnline then break end
                end
                
                -- Parse created date
                local addedDate = admin.created_at or os.date('%Y-%m-%d %H:%M:%S')
                
                table.insert(adminsList, {
                    id = admin.id,
                    identifier = admin.identifier,
                    username = admin.username,
                    hasPassword = admin.password and admin.password ~= '' or false,
                    identifiers = {
                        license = admin.identifier:match("license:") and admin.identifier or nil,
                        steam = identifiers and table.concat(identifiers, ","):match("steam:([%w]+)") or nil,
                        discord = identifiers and table.concat(identifiers, ","):match("discord:([%w]+)") or nil
                    },
                    name = playerName,
                    level = admin.group_name,
                    group = {
                        name = admin.group_name,
                        color = admin.color or "primary",
                        permissions = json.decode(admin.permissions) or {}
                    },
                    isOnline = isOnline,
                    addedBy = "System", -- Could be enhanced to track who added
                    addedDate = addedDate,
                    lastActive = isOnline and os.date('%Y-%m-%d %H:%M:%S') or addedDate,
                    reportCount = Database.GetAdminStats(admin.identifier).reportCount,
                    banCount = Database.GetAdminStats(admin.identifier).banCount,
                    warnCount = Database.GetAdminStats(admin.identifier).warnCount
                })
            end
        end
    end
    
    return adminsList
end

--- Get all available vehicles from framework shared data
---@return table
function Bridge.GetAllVehicles()
    -- Framework-specific implementations are in framework vehicle files
    return {}
end

---Get all available items from framework/inventory data.
---@return table
function Bridge.GetAllItems()
    if type(GetAllFrameworkItems) == 'function' then
        local ok, result = pcall(GetAllFrameworkItems)
        if ok and type(result) == 'table' then
            return result
        end
    end
    return {}
end

--- Get vehicle icon based on category
---@param category string
---@return string
function Bridge.GetVehicleIcon(category)
    local icons = {
        super = 'fa-car-side',
        sports = 'fa-car-side',
        emergency = 'fa-car-side',
        motorcycles = 'fa-motorcycle',
        cycles = 'fa-bicycle',
        helicopters = 'fa-helicopter',
        planes = 'fa-plane',
        military = 'fa-tank',
        industrial = 'fa-truck',
        commercial = 'fa-truck-moving',
        other = 'fa-car-side'
    }
    
    -- Return car icon for any custom categories
    return icons[category] or 'fa-car-side'
end

--- Get vehicle categories for filtering
---@return table
function Bridge.GetVehicleCategories()
    local vehicles = Bridge.GetAllVehicles()
    local categoryMap = {}
    local categories = {
        { id = 'all', name = 'All Vehicles' }
    }
    
    -- Collect all unique categories from vehicles
    for _, vehicle in ipairs(vehicles) do
        if vehicle.category and not categoryMap[vehicle.category] then
            categoryMap[vehicle.category] = true
            
            -- Format category name (capitalize and replace underscores)
            local categoryName = vehicle.category:gsub("_", " "):gsub("^%l", string.upper)
            categoryName = categoryName:gsub(" %l", string.upper)
            
            table.insert(categories, {
                id = vehicle.category,
                name = categoryName
            })
        end
    end
    
    -- Sort categories alphabetically (except "All Vehicles" which stays first)
    table.sort(categories, function(a, b)
        if a.id == 'all' then return true end
        if b.id == 'all' then return false end
        return a.name < b.name
    end)
    
    return categories
end

-- Framework inventory counts must fit a signed 32-bit quantity.
function Bridge.ParseItemAmount(amount, minimum)
    local value = math.tointeger(tonumber(amount) or -1)
    if value and value >= minimum and value <= 2147483647 then return value end
end

--- Remove item from player
---@param playerId number
---@param itemName string
---@param amount number
---@return boolean success
---@return string? error
function Bridge.RemoveItem(playerId, itemName, amount)
    amount = Bridge.ParseItemAmount(amount, 1)
    if not playerId or type(itemName) ~= 'string' or itemName == '' or not amount then
        return false, "Invalid parameters"
    end
    
    local framework = Config.Framework
    local inventorySystem = Config.InventorySystem or framework
    
    if inventorySystem == 'qb' or inventorySystem == 'qbx' then
        local QBCore = exports['qb-core']:GetCoreObject()
        local Player = QBCore.Functions.GetPlayer(playerId)
        if Player then
            local success = Player.Functions.RemoveItem(itemName, amount)
            if success then
                TriggerClientEvent('inventory:client:ItemBox', playerId, QBCore.Shared.Items[itemName], "remove")
                return true
            else
                return false, "Failed to remove item"
            end
        else
            return false, "Player not found"
        end
    elseif inventorySystem == 'esx' then
        local xPlayer = ESX.GetPlayerFromId(playerId)
        if xPlayer then
            xPlayer.removeInventoryItem(itemName, amount)
            return true
        else
            return false, "Player not found"
        end
    elseif inventorySystem == 'ox_inv' then
        local success = exports.ox_inventory:RemoveItem(playerId, itemName, amount)
        if success then
            return true
        else
            return false, "Failed to remove item"
        end
    elseif inventorySystem == 'vrp' then
        if vRP then
            local user_id = vRP.getUserId({playerId})
            if user_id then
                vRP.tryGetInventoryItem({user_id, itemName, amount})
                return true
            else
                return false, "Player not found"
            end
        else
            return false, "vRP not available"
        end
    elseif inventorySystem == 'qs_inv' then
        local success = exports['qs-inventory']:RemoveItem(playerId, itemName, amount)
        if success then
            return true
        else
            return false, "Failed to remove item"
        end
    else
        return false, "Unsupported inventory system"
    end
end

--- Get player stashes (storage containers)
---@param playerId number|string Player ID or identifier
---@param isOffline boolean Whether player is offline
---@return table stashes
function Bridge.GetPlayerStashes(playerId, isOffline)
    local stashes = {}
    
    if not playerId then return stashes end
    
    local framework = Config.Framework
    local inventorySystem = Config.InventorySystem or framework
    
    if inventorySystem == 'qb' or inventorySystem == 'qbx' then
        -- QB-Core stashes
        local citizenid = nil
        
        if isOffline then
            citizenid = playerId -- Assume playerId is citizenid for offline
        else
            local QBCore = exports['qb-core']:GetCoreObject()
            local Player = QBCore.Functions.GetPlayer(playerId)
            if Player then
                citizenid = Player.PlayerData.citizenid
            end
        end
        
        if citizenid then
            -- Common QB stashes
            local commonStashes = {
                { name = 'Player Inventory', type = 'inventory', id = 'player_' .. citizenid, items = {} },
                { name = 'Glovebox', type = 'glovebox', id = 'glovebox_' .. citizenid, items = {} },
                { name = 'Trunk', type = 'trunk', id = 'trunk_' .. citizenid, items = {} },
                { name = 'Stash', type = 'stash', id = 'stash_' .. citizenid, items = {} },
                { name = 'House Storage', type = 'house', id = 'house_' .. citizenid, items = {} }
            }
            
            -- Try to get actual stash data from database
            for _, stash in ipairs(commonStashes) do
                local stashData = Database and Database.fetchSingle("SELECT items FROM stashitems WHERE stash = ?", {stash.id})
                if stashData and stashData.items then
                    stash.items = json.decode(stashData.items) or {}
                end
                table.insert(stashes, stash)
            end
        end
        
    elseif inventorySystem == 'esx' then
        -- ESX stashes
        local identifier = nil
        
        if isOffline then
            identifier = playerId -- Assume playerId is identifier for offline
        else
            local xPlayer = ESX.GetPlayerFromId(playerId)
            if xPlayer then
                identifier = xPlayer.identifier
            end
        end
        
        if identifier then
            local commonStashes = {
                { name = 'Player Inventory', type = 'inventory', id = 'player_' .. identifier, items = {} },
                { name = 'Glovebox', type = 'glovebox', id = 'glovebox_' .. identifier, items = {} },
                { name = 'Trunk', type = 'trunk', id = 'trunk_' .. identifier, items = {} },
                { name = 'Stash', type = 'stash', id = 'stash_' .. identifier, items = {} }
            }
            
            -- Try to get actual stash data from database
            for _, stash in ipairs(commonStashes) do
                local stashData = Database and Database.fetchSingle("SELECT data FROM addon_inventory_items WHERE inventory_name = ? AND owner = ?", {stash.type, identifier})
                if stashData and stashData.data then
                    stash.items = json.decode(stashData.data) or {}
                end
                table.insert(stashes, stash)
            end
        end
        
    elseif inventorySystem == 'ox_inv' then
        -- OX Inventory stashes
        local citizenid = nil
        
        if isOffline then
            citizenid = playerId
        else
            local Player = exports.ox_core:GetPlayer(playerId)
            if Player then
                citizenid = Player.charId
            end
        end
        
        if citizenid then
            local commonStashes = {
                { name = 'Player Inventory', type = 'inventory', id = 'player_' .. citizenid, items = {} },
                { name = 'Glovebox', type = 'glovebox', id = 'glovebox_' .. citizenid, items = {} },
                { name = 'Trunk', type = 'trunk', id = 'trunk_' .. citizenid, items = {} },
                { name = 'Stash', type = 'stash', id = 'stash_' .. citizenid, items = {} }
            }
            
            -- Try to get actual stash data
            for _, stash in ipairs(commonStashes) do
                local stashData = Database and Database.fetchSingle("SELECT items FROM ox_inventory WHERE owner = ? AND name = ?", {citizenid, stash.type})
                if stashData and stashData.items then
                    stash.items = json.decode(stashData.items) or {}
                end
                table.insert(stashes, stash)
            end
        end
    end
    
    return stashes
end

--- Get inventory image path for an item
---@param itemName string
---@param inventorySystem string
---@return string imagePath
function Bridge.GetInventoryImagePath(itemName, inventorySystem)
    if not itemName then return Config.InventoryImages.defaultImage end
    
    local system = inventorySystem or Config.InventorySystem or Config.Framework
    local imageConfig = Config.InventoryImages[system] or Config.InventoryImages
    
    if imageConfig and imageConfig.basePath then
        return imageConfig.basePath .. itemName .. '.png'
    end
    
    return Config.InventoryImages.defaultImage
end
