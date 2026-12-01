---@class BanManager
BanManager = {}

local active_bans = {}
BanManager.active_bans = active_bans

---@param value any
---@return string
local function trimIdentifier(value)
    local identifier = tostring(value or "")
    identifier = identifier:gsub("^%s+", "")
    identifier = identifier:gsub("%s+$", "")
    return identifier
end

---@param value any
---@param primaryIdentifier string|nil
---@return table
local function normalizeIdentifiers(value, primaryIdentifier)
    ---@type string[]
    local flattened = {}
    ---@type table<string, boolean>
    local seen = {}

    ---@param identifier string
    local function appendIdentifier(identifier)
        local cleanIdentifier = trimIdentifier(identifier)
        if cleanIdentifier == "" or seen[cleanIdentifier] then
            return
        end

        seen[cleanIdentifier] = true
        flattened[#flattened + 1] = cleanIdentifier
    end

    ---@param identifiers any
    local function collectIdentifiers(identifiers)
        if type(identifiers) == "table" then
            for i = 1, #identifiers do
                collectIdentifiers(identifiers[i])
            end

            for key, nestedValue in pairs(identifiers) do
                if type(key) ~= "number" then
                    collectIdentifiers(nestedValue)
                end
            end

            return
        end

        if type(identifiers) ~= "string" then
            return
        end

        local cleanIdentifiers = trimIdentifier(identifiers)
        if cleanIdentifiers == "" then
            return
        end

        local firstCharacter = cleanIdentifiers:sub(1, 1)
        if firstCharacter == "[" or firstCharacter == "{" then
            local ok, decoded = pcall(json.decode, cleanIdentifiers)
            if ok and type(decoded) == "table" then
                collectIdentifiers(decoded)
                return
            end
        end

        appendIdentifier(cleanIdentifiers)
    end

    collectIdentifiers(value)
    collectIdentifiers(primaryIdentifier)

    if #flattened <= 1 then
        return flattened
    end

    local ordered = {}
    local added = {}

    local function appendByPattern(pattern)
        for i = 1, #flattened do
            local identifier = flattened[i]
            if not added[identifier] and identifier:match(pattern) then
                added[identifier] = true
                ordered[#ordered + 1] = identifier
            end
        end
    end

    appendByPattern("^license:")
    appendByPattern("^steam:")
    appendByPattern("^discord:")
    appendByPattern("^fivem:")

    for i = 1, #flattened do
        local identifier = flattened[i]
        if not added[identifier] then
            added[identifier] = true
            ordered[#ordered + 1] = identifier
        end
    end

    return ordered
end

BanManager.normalize_identifiers = normalizeIdentifiers

---@param identifier string
---@return table|nil
local function fetchStoredPlayerData(identifier)
    local cleanIdentifier = trimIdentifier(identifier)
    if cleanIdentifier == "" or not Database then
        return nil
    end

    if not cleanIdentifier:match("^license:") and Bridge and Bridge.Config then
        local framework = Bridge.Config.Framework
        if framework == "qb" or framework == "qbx" then
            local playerRow = Database.fetchSingle("SELECT license FROM players WHERE citizenid = ? LIMIT 1",
                { cleanIdentifier })
            if playerRow and type(playerRow.license) == "string" and playerRow.license ~= "" then
                cleanIdentifier = playerRow.license
            end
        end
    end

    return Database.fetchSingle([[
        SELECT license, data
        FROM peleg_player_data
        WHERE license = ?
        OR JSON_SEARCH(JSON_EXTRACT(data, '$.identifiers'), 'one', ?) IS NOT NULL
        LIMIT 1
    ]], { cleanIdentifier, cleanIdentifier })
end

---@param identifierValue any
---@param identifiersPayload? any
---@return string[]
function BanManager.resolve_identifiers(identifierValue, identifiersPayload)
    local identifiers = normalizeIdentifiers({ identifierValue, identifiersPayload })
    if #identifiers == 0 then
        return {}
    end

    for i = 1, #identifiers do
        local playerData = fetchStoredPlayerData(identifiers[i])
        if playerData then
            local mergedIdentifiers = normalizeIdentifiers({ identifiers, playerData.license })
            if type(playerData.data) == "string" and playerData.data ~= "" then
                local ok, decoded = pcall(json.decode, playerData.data)
                if ok and type(decoded) == "table" then
                    mergedIdentifiers = normalizeIdentifiers({ mergedIdentifiers, decoded.identifiers })
                end
            end

            return mergedIdentifiers
        end
    end

    return identifiers
end

---@param banData table|nil
---@return boolean
local function isBanExpired(banData)
    local expires = tonumber(banData and (banData.expires or banData.expiry)) or 0
    return expires > 0 and expires <= os.time()
end

---@param banData table|string|nil
local function clearActiveBanEntries(banData)
    if type(banData) == "string" then
        active_bans[banData] = nil
        return
    end

    if type(banData) ~= "table" then
        return
    end

    local identifiers = normalizeIdentifiers(banData.identifiers, banData.identifier)
    for i = 1, #identifiers do
        active_bans[identifiers[i]] = nil
    end

    local banId = tonumber(banData.id)
    if banId then
        for identifier, cachedBan in pairs(active_bans) do
            if tonumber(cachedBan and cachedBan.id) == banId then
                active_bans[identifier] = nil
            end
        end
    end
end

local function purgeExpiredBans()
    for identifier, banData in pairs(active_bans) do
        if isBanExpired(banData) then
            active_bans[identifier] = nil
        end
    end

    if Database then
        Database.execute([[
            DELETE FROM peleg_bans
            WHERE expires > 0
            AND expires <= ?
        ]], { os.time() })
    end
end

---@return boolean
function BanManager.init()
    if not Database then
        return false
    end
    
    local bans = Database.fetchAll([[
        SELECT * FROM peleg_bans 
        WHERE (expires > ? OR expires = 0) 
        AND id > 0
    ]], {os.time()})
    if bans then
        for _, ban in ipairs(bans) do
            local storedIdentifiers = normalizeIdentifiers(ban.identifiers, ban.identifier)
            local identifiers = BanManager.resolve_identifiers(storedIdentifiers)
            if #identifiers == 0 then
                identifiers = storedIdentifiers
            end

            local primaryIdentifier = identifiers[1] or ban.identifier
            local identifiersJson = json.encode(identifiers)
            local storedIdentifiersJson = json.encode(storedIdentifiers)
            if ban.id and primaryIdentifier and
                (primaryIdentifier ~= ban.identifier or identifiersJson ~= storedIdentifiersJson) then
                Database.execute(
                    "UPDATE peleg_bans SET identifier = ?, identifiers = ? WHERE id = ?",
                    { primaryIdentifier, identifiersJson, ban.id }
                )
            end

            local banData = {
                id = ban.id,
                identifier = primaryIdentifier,
                identifiers = identifiers,
                reason = ban.reason,
                admin = ban.admin,
                date = ban.created,
                expires = ban.expires,
                expiry = ban.expires,
                name = ban.player_name or "Unknown"
            }

            for i = 1, #identifiers do
                active_bans[identifiers[i]] = banData
            end
        end
    end

    purgeExpiredBans()
    
    return true
end

---@param identifiers table
---@return boolean, table|nil
function BanManager.is_player_banned(identifiers)
    local allIdentifiers = normalizeIdentifiers(identifiers)
    if #allIdentifiers == 0 then
        return false, nil
    end

    purgeExpiredBans()

    -- Try to get HWID
    for _, playerId in ipairs(GetPlayers()) do
        local playerIdentifiers = GetPlayerIdentifiers(playerId)
        for _, playerIdentifier in ipairs(playerIdentifiers) do
            for _, checkIdentifier in ipairs(allIdentifiers) do
                if playerIdentifier == checkIdentifier then
                    -- Found matching player, get their HWID
                    for _, id in ipairs(playerIdentifiers) do
                        if id:match("^hwid:") then
                            allIdentifiers = normalizeIdentifiers({ allIdentifiers, id })
                            break
                        end
                    end
                    break
                end
            end
        end
    end
    
    -- Check active bans first
    for _, identifier in ipairs(allIdentifiers) do
        local cachedBan = active_bans[identifier]
        if cachedBan then
            if isBanExpired(cachedBan) then
                clearActiveBanEntries(cachedBan)
            else
                return true, cachedBan
            end
        end
    end
    
    if Database then
        -- Check both direct identifier matches and stored JSON identifiers.
        local placeholders = {}
        local jsonClauses = {}
        for i = 1, #allIdentifiers do
            table.insert(placeholders, "?")
            table.insert(jsonClauses, "JSON_SEARCH(identifiers, 'one', ?) IS NOT NULL")
        end
        
        local query = string.format([[
            SELECT * FROM peleg_bans 
            WHERE (identifier IN (%s) OR %s)
            AND (expires > ? OR expires = 0)
            LIMIT 1
        ]], table.concat(placeholders, ","), table.concat(jsonClauses, " OR "))
        
        local params = {}
        for _, v in ipairs(allIdentifiers) do
            table.insert(params, v)
        end
        for _, v in ipairs(allIdentifiers) do
            table.insert(params, v)
        end
        table.insert(params, os.time())
        
        local result = Database.fetchAll(query, params)
        if result and result[1] then
            local matchedBan = result[1]
            local normalizedIdentifiers = normalizeIdentifiers(matchedBan.identifiers, matchedBan.identifier)
            local banData = {
                id = matchedBan.id,
                identifier = matchedBan.identifier,
                identifiers = normalizedIdentifiers,
                reason = matchedBan.reason,
                admin = matchedBan.admin,
                date = matchedBan.created,
                expires = matchedBan.expires,
                expiry = matchedBan.expires,
                name = matchedBan.player_name or "Unknown"
            }
            
            for i = 1, #normalizedIdentifiers do
                active_bans[normalizedIdentifiers[i]] = banData
            end
            
            return true, banData
        end
    end
    return false, nil
end

---@param identifier string
---@return string|nil
function BanManager.get_player_by_identifier(identifier)
    for _, playerId in ipairs(GetPlayers()) do
        for _, playerIdentifier in ipairs(GetPlayerIdentifiers(playerId)) do
            if playerIdentifier == identifier then
                return playerId
            end
        end
    end
    return nil
end

---@param identifier string
---@param admin string
---@param reason string
---@param duration number
---@param playerName? string
---@return boolean
function BanManager.ban_player(identifiers, admin, reason, duration, playerName)
    local allIdentifiers = BanManager.resolve_identifiers(identifiers)
    if #allIdentifiers == 0 then
        return false
    end

    playerName = playerName or "Unknown"
    local primaryIdentifier = allIdentifiers[1]
    duration = tonumber(duration) or 0
    
    -- Check if already banned
    if BanManager.is_player_banned(allIdentifiers) then
        return false
    end

    local durationSeconds = duration * 3600
    local expires = durationSeconds > 0 and (os.time() + durationSeconds) or 0
    
    -- Store all identifiers as JSON
    local identifiersJson = json.encode(allIdentifiers)
    
    Database.execute(
        "INSERT INTO peleg_bans (identifier, identifiers, reason, admin, expires, created, player_name) VALUES (?, ?, ?, ?, ?, ?, ?)",
        {
            primaryIdentifier,
            identifiersJson,
            reason,
            admin,
            expires,
            os.time(),
            playerName
        },
        function(result, rowsChanged)
            if rowsChanged and rowsChanged > 0 then
                -- Store in active bans for all identifiers
                for _, identifier in ipairs(allIdentifiers) do
                    BanManager.active_bans[identifier] = {
                        identifier = primaryIdentifier,
                        identifiers = allIdentifiers,
                        admin = admin,
                        reason = reason,
                        expires = expires,
                        name = playerName
                    }
                end
                
                local formattedDuration = (durationSeconds > 0) and BanManager.format_duration(durationSeconds) or "Permanent"
                
                -- Find and kick the player if online
                local playerId = nil
                for _, identifier in ipairs(allIdentifiers) do
                    playerId = BanManager.get_player_by_identifier(identifier)
                    if playerId then break end
                end
                
                if playerId then
                    local kickMessage = string.format("You have been banned from this server.\n\nReason: %s\nExpires: %s\nBanned by: %s\n\nIf you believe this ban is incorrect, please contact the server administrators.", 
                        reason, formattedDuration, admin)
                    DropPlayer(playerId, kickMessage)
                end
            end
        end
    )
    
    return true
end

---@param identifier string
---@return boolean, string?
function BanManager.unban_player(identifier)
    if not identifier then
        return false, "No identifier provided"
    end

    if Database then
        local matchingBans = BanManager.get_player_bans(identifier)
        if #matchingBans == 0 then
            return false, "Ban not found"
        end

        for i = 1, #matchingBans do
            clearActiveBanEntries(matchingBans[i])
        end

        local placeholders = {}
        local params = {}
        for i = 1, #matchingBans do
            placeholders[#placeholders + 1] = "?"
            params[#params + 1] = matchingBans[i].id
        end

        local query = string.format("DELETE FROM peleg_bans WHERE id IN (%s)", table.concat(placeholders, ","))
        local result = Database.execute(query, params)
        if result then
            return true
        else
            return false, "Database error"
        end
    else
        return false, "Database not available"
    end
end

---@param banId number
---@return boolean
function BanManager.remove_ban(banId)
    if not banId then
        return false
    end
    
    if not Database then
        return false
    end
    
    local ban = BanManager.get_ban_by_id(banId)
    if not ban then
        return false
    end
    
    clearActiveBanEntries(ban)
    
    local query = "DELETE FROM peleg_bans WHERE id = ?"
    local result = Database.execute(query, {banId})
    
    if result then
        return true
    else
        return false
    end
end

---@param banId number
---@param reason string
---@param duration number
---@return boolean, string?
function BanManager.update_ban(banId, reason, duration)
    if not banId then
        return false, "No ban ID provided"
    end
    local expires = 0
    if type(duration) == "number" and duration > 0 then
        expires = os.time() + (duration * 3600)
    end
    if Database then
        local query = "UPDATE peleg_bans SET reason = ?, expires = ? WHERE id = ?"
        local result = Database.execute(query, {reason, expires, banId})
        if result then
            for identifier, ban in pairs(active_bans) do
                if ban.id == banId then
                    ban.reason = reason
                    ban.expires = expires
                    ban.expiry = expires
                    break
                end
            end
            return true
        else
            return false, "Database error"
        end
    else
        return false, "Database not available"
    end
end

---@param includeExpired? boolean
---@param limit? number
---@return table
function BanManager.get_all_bans(includeExpired, limit)
    includeExpired = includeExpired or false
    limit = limit or 100
    purgeExpiredBans()
    if Database then
        local query, params
        if includeExpired then
            query = "SELECT * FROM peleg_bans ORDER BY created DESC LIMIT ?"
            params = {limit}
        else
            query = "SELECT * FROM peleg_bans WHERE expires = 0 OR expires > ? ORDER BY created DESC LIMIT ?"
            params = {os.time(), limit}
        end
        return Database.fetchAll(query, params) or {}
    else
        return {}
    end
end

---@param identifier string
---@return table
function BanManager.get_player_bans(identifier)
    local identifiers = BanManager.resolve_identifiers(identifier)
    if #identifiers == 0 then
        return {}
    end

    if Database then
        local directClauses = {}
        local jsonClauses = {}
        local params = {}

        for i = 1, #identifiers do
            directClauses[#directClauses + 1] = "?"
            params[#params + 1] = identifiers[i]
        end

        for i = 1, #identifiers do
            jsonClauses[#jsonClauses + 1] = "JSON_SEARCH(identifiers, 'one', ?) IS NOT NULL"
            params[#params + 1] = identifiers[i]
        end

        local query = string.format([[
            SELECT *
            FROM peleg_bans
            WHERE identifier IN (%s)
            OR %s
            ORDER BY created DESC
        ]], table.concat(directClauses, ","), table.concat(jsonClauses, " OR "))

        return Database.fetchAll(query, params) or {}
    else
        return {}
    end
end

---@param banId number
---@return table|nil
function BanManager.get_ban_by_id(banId)
    if not banId then
        return nil
    end
    if Database then
        local query = "SELECT * FROM peleg_bans WHERE id = ? LIMIT 1"
        local result = Database.fetchAll(query, {banId})
        if result and result[1] then
            return result[1]
        end
    end
    return nil
end

---@param identifier string
---@return boolean
function BanManager.is_banned(identifier)
    if not identifier then
        return false
    end

    purgeExpiredBans()
    local banData = active_bans[identifier]
    if banData and isBanExpired(banData) then
        clearActiveBanEntries(banData)
        return false
    end

    return banData ~= nil
end

---@param seconds number
---@return string
function BanManager.format_duration(seconds)
    if not seconds or seconds <= 0 then
        return "Permanent"
    end
    
    local days = math.floor(seconds / 86400)
    seconds = seconds % 86400
    local hours = math.floor(seconds / 3600)
    seconds = seconds % 3600
    local minutes = math.floor(seconds / 60)
    seconds = seconds % 60
    
    local parts = {}
    if days > 0 then table.insert(parts, days .. " day" .. (days > 1 and "s" or "")) end
    if hours > 0 then table.insert(parts, hours .. " hour" .. (hours > 1 and "s" or "")) end
    if minutes > 0 then table.insert(parts, minutes .. " minute" .. (minutes > 1 and "s" or "")) end
    if seconds > 0 then table.insert(parts, seconds .. " second" .. (seconds > 1 and "s" or "")) end
    
    return table.concat(parts, ", ")
end
