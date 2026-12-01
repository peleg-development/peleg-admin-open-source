---@class Database
Database = {}

local function columnExists(tableName, columnName)
    return MySQL.scalar.await([[
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
    ]], { tableName, columnName }) > 0
end

local function ensureColumn(tableName, columnName, definition)
    if columnExists(tableName, columnName) then return end
    MySQL.query.await(('ALTER TABLE %s ADD COLUMN %s %s'):format(tableName, columnName, definition))
end

local function ensureIndex(tableName, indexName, unique, ...)
    local columns = table.pack(...)
    local existing = {}
    for _, row in ipairs(MySQL.query.await([[
        SELECT INDEX_NAME AS name, SEQ_IN_INDEX AS position, COLUMN_NAME AS column_name,
               SUB_PART AS sub_part, NON_UNIQUE AS non_unique
        FROM INFORMATION_SCHEMA.STATISTICS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
        ORDER BY INDEX_NAME, SEQ_IN_INDEX
    ]], { tableName })) do
        existing[row.name] = existing[row.name] or {}
        existing[row.name][tonumber(row.position)] = row.sub_part == nil and row.column_name or false
        existing[row.name].unique = tonumber(row.non_unique) == 0
    end
    for _, index in pairs(existing) do
        local matches = true
        for position = 1, columns.n do
            if index[position] ~= columns[position] then
                matches = false
                break
            end
        end
        if matches and (not unique or (index.unique and #index == columns.n)) then return end
    end
    local indexType = unique and 'UNIQUE INDEX' or 'INDEX'
    MySQL.query.await(('ALTER TABLE %s ADD %s %s (%s)'):format(tableName, indexType, indexName, table.concat(columns, ', ')))
end

function Database.CreateTables()
    local queries = {
        [[
            CREATE TABLE IF NOT EXISTS peleg_bans (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                identifier VARCHAR(100) NOT NULL,
                identifiers JSON,
                reason VARCHAR(255) NOT NULL,
                admin VARCHAR(100) NOT NULL,
                expires INTEGER,
                created INTEGER NOT NULL,
                player_name VARCHAR(255) DEFAULT 'Unknown'
            )
        ]],
        [[
            CREATE TABLE IF NOT EXISTS peleg_admin_logs (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                admin_identifier VARCHAR(100) NOT NULL,
                admin_name VARCHAR(100) NOT NULL,
                action VARCHAR(50) NOT NULL,
                target VARCHAR(100),
                admin_identifiers TEXT,
                target_identifiers TEXT,
                admin_steam_name VARCHAR(100),
                target_steam_name VARCHAR(100),
                details TEXT,
                created INTEGER NOT NULL
            )
        ]],
        [[
            CREATE TABLE IF NOT EXISTS admin_logs (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                admin_identifier VARCHAR(100) NOT NULL,
                admin_name VARCHAR(100) NOT NULL,
                action VARCHAR(50) NOT NULL,
                target_identifier VARCHAR(100),
                details TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        ]],
        [[
            CREATE TABLE IF NOT EXISTS peleg_player_data (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                license VARCHAR(100) NOT NULL UNIQUE,
                name VARCHAR(255) DEFAULT 'Unknown',
                data JSON,
                history JSON
            )
        ]],
        [[
            CREATE TABLE IF NOT EXISTS admin_groups (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                name VARCHAR(50) NOT NULL UNIQUE,
                permissions JSON NOT NULL,
                color VARCHAR(20) DEFAULT 'primary',
                framework_group VARCHAR(50) NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        ]],
        [[
            CREATE TABLE IF NOT EXISTS admin_users (
                id INTEGER PRIMARY KEY AUTO_INCREMENT,
                identifier VARCHAR(100) NOT NULL UNIQUE,
                group_id INTEGER NOT NULL,
                username VARCHAR(100) NULL,
                password VARCHAR(255) NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (group_id) REFERENCES admin_groups(id) ON DELETE CASCADE
            )
        ]]
    }
    
    for _, query in ipairs(queries) do
        MySQL.query.await(query)
    end

    ensureColumn('peleg_bans', 'identifiers', 'JSON')
    ensureColumn('peleg_bans', 'player_name', "VARCHAR(255) DEFAULT 'Unknown'")
    ensureColumn('peleg_admin_logs', 'admin_identifiers', 'TEXT')
    ensureColumn('peleg_admin_logs', 'target_identifiers', 'TEXT')
    ensureColumn('peleg_admin_logs', 'admin_steam_name', 'VARCHAR(100)')
    ensureColumn('peleg_admin_logs', 'target_steam_name', 'VARCHAR(100)')
    ensureColumn('admin_groups', 'framework_group', 'VARCHAR(50) NULL')
    ensureColumn('admin_groups', 'created_at', 'TIMESTAMP DEFAULT CURRENT_TIMESTAMP')
    ensureColumn('admin_users', 'username', 'VARCHAR(100) NULL')
    ensureColumn('admin_users', 'password', 'VARCHAR(255) NULL')
    ensureColumn('admin_users', 'created_at', 'TIMESTAMP DEFAULT CURRENT_TIMESTAMP')

    ensureIndex('peleg_bans', 'idx_peleg_ban_identifier', false, 'identifier')
    ensureIndex('peleg_bans', 'idx_peleg_ban_expires', false, 'expires')
    ensureIndex('peleg_bans', 'idx_peleg_ban_created', false, 'created')
    ensureIndex('peleg_bans', 'idx_peleg_ban_admin', false, 'admin')
    ensureIndex('peleg_admin_logs', 'idx_peleg_log_created', false, 'created')
    ensureIndex('peleg_admin_logs', 'idx_peleg_log_admin_action', false, 'admin_identifier', 'action')

    local duplicateUsername = MySQL.scalar.await([[
        SELECT 1 FROM admin_users WHERE username IS NOT NULL
        GROUP BY username HAVING COUNT(*) > 1 LIMIT 1
    ]])
    if duplicateUsername then
        ensureIndex('admin_users', 'idx_peleg_admin_username', false, 'username')
        lib.print.warn('Duplicate admin usernames exist. Resolve them to enable the unique username index.')
    else
        ensureIndex('admin_users', 'uq_peleg_admin_username', true, 'username')
    end

    for _, tableName in ipairs({ 'players', 'users' }) do
        local exists = MySQL.scalar.await([[
            SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
        ]], { tableName })
        if exists > 0 then
            ensureColumn(tableName, 'last_seen', 'TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP')
        end
    end
end

function Database.FetchScalar(query, params, callback)
    callback = callback or function() end
    params = params or {}
    if GetResourceState('oxmysql') == 'started' then
        exports.oxmysql:scalar(query, params, callback)
    elseif GetResourceState('mysql-async') == 'started' then
        exports['mysql-async']:mysql_fetch_scalar(query, params, callback)
    else
        print('^1[ERROR] No SQL resource found. Database operations will not work.^7')
        callback(nil)
    end
end

local function includePlayerIpsInLogs()
    if SvConfig and SvConfig.Logging and SvConfig.Logging.IncludePlayerIpsInLogs ~= nil then
        return SvConfig.Logging.IncludePlayerIpsInLogs == true
    end
    return true
end

local function collectLogIdentifiers(identifiers)
    local out = {}
    local seen = {}
    local allowIp = includePlayerIpsInLogs()

    if type(identifiers) ~= "table" then
        return out
    end

    local function push(value)
        if type(value) ~= "string" then
            return
        end

        value = value:gsub("^%s+", ""):gsub("%s+$", "")
        if value == "" then
            return
        end
        if not allowIp and value:match("^ip:") then
            return
        end
        if seen[value] then
            return
        end

        seen[value] = true
        out[#out + 1] = value
    end

    for key, value in pairs(identifiers) do
        if type(key) == "number" then
            push(value)
        elseif type(value) == "string" then
            push(value)
        end
    end

    return out
end

local function encodeLogIdentifiers(identifiers)
    local filtered = collectLogIdentifiers(identifiers)
    if #filtered == 0 then
        return "", {}
    end
    return json.encode(filtered), filtered
end

local function extractSteamName(identifiers)
    if type(identifiers) ~= "table" then
        return ""
    end

    for _, identifier in ipairs(identifiers) do
        if type(identifier) == "string" and identifier:match("^steam:") then
            return identifier:gsub("^steam:", "")
        end
    end

    return ""
end

function Database.LogAdminAction(admin_identifier, admin_name, action, target, details, callback, adminSource, targetIdentifier)
    callback = callback or function() end
    if not admin_identifier or not admin_name or not action then
        callback(false)
        return
    end
    target = target or ""
    details = details or ""
    targetIdentifier = targetIdentifier or target
    
    -- Import Discord webhook module
    
    local adminIdentifiers = ""
    local targetIdentifiers = ""
    local adminSteamName = ""
    local targetSteamName = ""
    
    -- Get admin identifiers from source if provided
    if adminSource and adminSource > 0 then
        local identifiers = GetPlayerIdentifiers(adminSource)
        if identifiers and #identifiers > 0 then
            adminIdentifiers, identifiers = encodeLogIdentifiers(identifiers)
            adminSteamName = extractSteamName(identifiers)
        end
    else
        -- Try to find admin by identifier if no source provided
        for _, pid in ipairs(GetPlayers()) do
            local identifiers = GetPlayerIdentifiers(pid)
            if identifiers then
                for _, identifier in ipairs(identifiers) do
                    if identifier == admin_identifier then
                        adminIdentifiers, identifiers = encodeLogIdentifiers(identifiers)
                        adminSteamName = extractSteamName(identifiers)
                        break
                    end
                end
                if adminIdentifiers ~= "" then break end
            end
        end
    end
        
    -- Get target identifiers if targetIdentifier is provided
    if targetIdentifier and targetIdentifier ~= "" then
        -- Try to get player ID from targetIdentifier (could be player ID or identifier)
        local playerId = tonumber(targetIdentifier)
        if playerId then
            local identifiers = GetPlayerIdentifiers(playerId)
            if identifiers and #identifiers > 0 then
                targetIdentifiers, identifiers = encodeLogIdentifiers(identifiers)
                targetSteamName = extractSteamName(identifiers)
            end
        else
            -- Target might be an identifier, try to find the player
            for _, pid in ipairs(GetPlayers()) do
                local identifiers = GetPlayerIdentifiers(pid)
                if identifiers then
                    -- Check if targetIdentifier matches any identifier
                    for _, identifier in ipairs(identifiers) do
                        if identifier == targetIdentifier then
                            targetIdentifiers, identifiers = encodeLogIdentifiers(identifiers)
                            targetSteamName = extractSteamName(identifiers)
                            break
                        end
                    end
                end
                if targetIdentifiers ~= "" then break end
            end
            
            -- If still no target identifiers found, try to find in database (for offline players)
            if targetIdentifiers == "" and Database then
                -- Try to find player by identifier in player data
                local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", {targetIdentifier})
                if playerData and playerData.data then
                    local success, parsed = pcall(json.decode, playerData.data)
                    if success and parsed and parsed.identifiers then
                        targetIdentifiers, parsed = encodeLogIdentifiers(parsed.identifiers)
                        targetSteamName = extractSteamName(parsed)
                    end
                end
            end
        end
    end
    
    local timestamp = os.time()
    local insertedId = Database.insert(
        "INSERT INTO peleg_admin_logs (admin_identifier, admin_name, action, target, admin_identifiers, target_identifiers, admin_steam_name, target_steam_name, details, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        {admin_identifier, admin_name, action, target, adminIdentifiers, targetIdentifiers, adminSteamName, targetSteamName, details, timestamp}
    )
    
    -- Parse identifiers for the log entry
    local parsedAdminIdentifiers = {}
    local parsedTargetIdentifiers = {}
    
    if adminIdentifiers ~= "" then
        local success, parsed = pcall(json.decode, adminIdentifiers)
        if success and parsed then
            parsedAdminIdentifiers = parsed
        end
    end
    
    if targetIdentifiers ~= "" then
        local success, parsed = pcall(json.decode, targetIdentifiers)
        if success and parsed then
            parsedTargetIdentifiers = parsed
        end
    end
    
    -- Notify connected admins about the new log entry
    local logEntry = {
        id = tonumber(insertedId) or -1,
        type = "admin", -- Default to admin type
        severity = "info", -- Default severity
        action = action,
        target = target,
        admin = admin_name,
        details = details,
        adminIdentifiers = parsedAdminIdentifiers,
        targetIdentifiers = parsedTargetIdentifiers,
        adminSteamName = adminSteamName,
        targetSteamName = targetSteamName,
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ", timestamp) -- Convert to ISO string format
    }
    
    -- Determine log type based on action for real-time notification
    if action:match("^kick") or action:match("^ban") then
        logEntry.severity = "warning"
    elseif action:match("^anticheat") then
        logEntry.type = "anticheat"
        logEntry.severity = "error"
    elseif action:match("^server") then
        logEntry.type = "server"
    elseif not admin_name or admin_name == "" then
        logEntry.type = "player"
    end
    
    -- Notify all clients with admin permission
    if Permissions then
        Permissions.broadcast('admin.logs.view', 'peleg-admin:client:updateLogs', { logEntry })
    end
    -- Send to Discord webhook
    local skipDiscordDispatch = action:match("^report_transcript") ~= nil
    if DiscordWebhook and not skipDiscordDispatch then
        -- Map action to Discord action type
        local discordActionType = action
        local additionalData = {}
        
        -- Add additional data based on action type
        if details and details ~= "" then
            additionalData["Details"] = details
        end
        
        -- Map common actions to Discord action types
        if action:match("^ban") then
            discordActionType = "Ban"
        elseif action:match("^unban") then
            discordActionType = "Unban"
        elseif action:match("^kick") then
            discordActionType = "Kick"
        elseif action:match("^warn") then
            discordActionType = "Warn"
        elseif action:match("^heal") then
            discordActionType = "Heal"
        elseif action:match("^revive") then
            discordActionType = "Revive"
        elseif action:match("^teleport") then
            discordActionType = "Teleport"
        elseif action:match("^spectate") then
            discordActionType = "Spectate"
        elseif action:match("^freeze") then
            discordActionType = "Freeze"
        elseif action:match("^slap") then
            discordActionType = "Slap"
        elseif action:match("^screenshot") then
            discordActionType = "Screenshot"
        elseif action:match("^vehicle") then
            if action:match("spawn") then
                discordActionType = "VehicleSpawn"
            elseif action:match("delete") then
                discordActionType = "VehicleDelete"
            elseif action:match("repair") then
                discordActionType = "VehicleRepair"
            elseif action:match("flip") then
                discordActionType = "VehicleFlip"
            elseif action:match("give") then
                discordActionType = "VehicleGive"
            end
        elseif action:match("^give.*item") then
            discordActionType = "GiveItem"
        elseif action:match("^remove.*item") then
            discordActionType = "RemoveItem"
        elseif action:match("^give.*money") then
            discordActionType = "GiveMoney"
        elseif action:match("^remove.*money") then
            discordActionType = "RemoveMoney"
        elseif action:match("^give.*weapon") then
            discordActionType = "GiveWeapon"
        elseif action:match("^remove.*weapon") then
            discordActionType = "RemoveWeapon"
        elseif action:match("^announce") then
            discordActionType = "Announce"
        elseif action:match("^weather") then
            discordActionType = "Weather"
        elseif action:match("^time") then
            discordActionType = "Time"
        elseif action:match("^resource") then
            if action:match("start") then
                discordActionType = "ResourceStart"
            elseif action:match("stop") then
                discordActionType = "ResourceStop"
            elseif action:match("restart") then
                discordActionType = "ResourceRestart"
            end
        elseif action:match("^admin.*add") then
            discordActionType = "AdminAdd"
        elseif action:match("^admin.*remove") then
            discordActionType = "AdminRemove"
        elseif action:match("^admin.*edit") then
            discordActionType = "AdminEdit"
        elseif action:match("^admin_duty") then
            discordActionType = "AdminDuty"
        elseif action:match("^group.*create") then
            discordActionType = "GroupCreate"
        elseif action:match("^group.*edit") then
            discordActionType = "GroupEdit"
        elseif action:match("^group.*delete") then
            discordActionType = "GroupDelete"
        elseif action:match("^report_transcript") then
            discordActionType = "ReportTranscript"
        elseif action:match("^report") then
            if action:match("handle") then
                discordActionType = "ReportHandle"
            elseif action:match("delete") then
                discordActionType = "ReportDelete"
            elseif action:match("assign") then
                discordActionType = "ReportAssign"
            else
                discordActionType = "PlayerReport"
            end
        elseif action:match("^self") then
            discordActionType = "SelfOptions"
        elseif action:match("^dev") then
            if action:match("coords") then
                discordActionType = "DevCoords"
            elseif action:match("debug") then
                discordActionType = "DevDebug"
            elseif action:match("invisible") then
                discordActionType = "DevInvisible"
            elseif action:match("godmode") then
                discordActionType = "DevGodmode"
            elseif action:match("speed") then
                discordActionType = "DevSpeed"
            elseif action:match("clear") then
                discordActionType = "DevClearArea"
            end
        end
        
        -- Add identifier information to additional data
        if #parsedAdminIdentifiers > 0 then
            local adminIdText = ""
            for _, identifier in ipairs(parsedAdminIdentifiers) do
                if identifier:match("^steam:") then
                    adminIdText = adminIdText .. "**Steam:** `" .. identifier:gsub("steam:", "") .. "`\n"
                elseif identifier:match("^license:") then
                    adminIdText = adminIdText .. "**License:** `" .. identifier:gsub("license:", "") .. "`\n"
                elseif identifier:match("^discord:") then
                    adminIdText = adminIdText .. "**Discord:** `" .. identifier:gsub("discord:", "") .. "`\n"
                elseif identifier:match("^xbl:") then
                    adminIdText = adminIdText .. "**XBL:** `" .. identifier:gsub("xbl:", "") .. "`\n"
                elseif identifier:match("^live:") then
                    adminIdText = adminIdText .. "**Live:** `" .. identifier:gsub("live:", "") .. "`\n"
                else
                    adminIdText = adminIdText .. "**Other:** `" .. identifier .. "`\n"
                end
            end
            additionalData["Admin Identifiers"] = adminIdText:gsub("\n$", "")
        end
        
        if #parsedTargetIdentifiers > 0 then
            local targetIdText = ""
            for _, identifier in ipairs(parsedTargetIdentifiers) do
                if identifier:match("^steam:") then
                    targetIdText = targetIdText .. "**Steam:** `" .. identifier:gsub("steam:", "") .. "`\n"
                elseif identifier:match("^license:") then
                    targetIdText = targetIdText .. "**License:** `" .. identifier:gsub("license:", "") .. "`\n"
                elseif identifier:match("^discord:") then
                    targetIdText = targetIdText .. "**Discord:** `" .. identifier:gsub("discord:", "") .. "`\n"
                elseif identifier:match("^xbl:") then
                    targetIdText = targetIdText .. "**XBL:** `" .. identifier:gsub("xbl:", "") .. "`\n"
                elseif identifier:match("^live:") then
                    targetIdText = targetIdText .. "**Live:** `" .. identifier:gsub("live:", "") .. "`\n"
                else
                    targetIdText = targetIdText .. "**Other:** `" .. identifier .. "`\n"
                end
            end
            additionalData["Target Identifiers"] = targetIdText:gsub("\n$", "")
        end
        -- Send to Discord (use targetIdentifier for webhook identifier lookup, but target name for display)
        DiscordWebhook.LogActionByIdentifier(discordActionType, admin_identifier, targetIdentifier, details, additionalData)
    end
    
    callback(true)
    return true
end







function Database.init()
    if GetResourceState('oxmysql') ~= 'started' then
        print("^1[ERROR] oxmysql resource is required but not started^7")
        return false
    end
    local ok, err = pcall(Database.CreateTables)
    if not ok then
        lib.print.error(('Database migration failed: %s'):format(err))
        return false
    end
    print("^2[INFO] Database connection established^7")
    return true
end

function Database.query(query, params, callback)
    if callback then
        return Database.fetchAll(query, params, callback)
    else
        return Database.fetchAll(query, params)
    end
end

local function awaitOxmysql(method, query, params)
    local p = promise.new()
    if method == "execute" then
        exports.oxmysql:execute(query, params, function(result) p:resolve(result) end)
    elseif method == "query" then
        exports.oxmysql:query(query, params, function(result) p:resolve(result) end)
    elseif method == "insert" then
        exports.oxmysql:insert(query, params, function(result) p:resolve(result) end)
    elseif method == "scalar" then
        exports.oxmysql:scalar(query, params, function(result) p:resolve(result) end)
    else
        exports.oxmysql:query(query, params, function(result)
            if result and result[1] then
                p:resolve(result[1])
            else
                p:resolve(nil)
            end
        end)
    end
    return Citizen.Await(p)
end

function Database.execute(query, params, callback)
    params = params or {}
    if callback then
        exports.oxmysql:execute(query, params, function(result)
            callback(result, type(result) == "number" and result or nil)
        end)
        return true
    end
    return awaitOxmysql("execute", query, params)
end

function Database.fetchAll(query, params, callback)
    params = params or {}
    if callback then
        exports.oxmysql:query(query, params, callback)
        return true
    end
    return awaitOxmysql("query", query, params)
end

function Database.fetchSingle(query, params, callback)
    params = params or {}
    if callback then
        exports.oxmysql:query(query, params, function(rows)
            callback(rows and rows[1] or nil)
        end)
        return true
    end
    return awaitOxmysql("single", query, params)
end

function Database.insert(query, params, callback)
    params = params or {}
    if callback then
        exports.oxmysql:insert(query, params, callback)
        return true
    end
    return awaitOxmysql("insert", query, params)
end

function Database.scalar(query, params, callback)
    params = params or {}
    if callback then
        exports.oxmysql:scalar(query, params, callback)
        return true
    end
    return awaitOxmysql("scalar", query, params)
end

-- Each framework supplies its own fixed table, plate column and owner predicate.
function Database.DeleteOwnedVehicleRow(tableName, plateColumn, ownerCondition, params, vehicleId, vehiclePlate)
    local plate = type(vehiclePlate) == 'string' and vehiclePlate:match('^%s*(.-)%s*$') or ''
    local id = vehicleId == nil and 0 or math.tointeger(tonumber(vehicleId))
    if not id or id < 0 or (id == 0 and plate == '') or #plate > 64 then
        return false, 'Invalid vehicle'
    end
    local query = ('DELETE FROM `%s` WHERE (%s)'):format(tableName, ownerCondition)
    if id > 0 then
        query = query .. ' AND id = ?'
        params[#params + 1] = id
    end
    if plate ~= '' then
        query = query .. (' AND UPPER(TRIM(`%s`)) = UPPER(?)'):format(plateColumn)
        params[#params + 1] = plate
    end
    local deleted = MySQL.update.await(query .. ' LIMIT 1', params) == 1
    return deleted, deleted and 'Vehicle deleted successfully' or 'Vehicle not found for this player'
end

function Database.close()
    print("^2[INFO] Database connection closed^7")
    return true
end

function Database.GetLogs(logType, page, pageSize, searchTerm)
    page = tonumber(page) or 1
    pageSize = tonumber(pageSize) or 50
    local offset = (page - 1) * pageSize
    
    local query
    local params = {}
    local countQuery
    local countParams = {}
    
    -- Build WHERE clause
    local whereConditions = {}
    local whereParams = {}
    
    -- Add log type filter
    if logType and logType ~= 'all' then
        table.insert(whereConditions, "action LIKE ?")
        table.insert(whereParams, logType .. '%')
    end
    
    -- Add search filter (minimum 3 characters)
    if searchTerm and string.len(searchTerm) >= 3 then
        table.insert(whereConditions, "(action LIKE ? OR target LIKE ? OR admin_name LIKE ? OR details LIKE ?)")
        local searchPattern = '%' .. searchTerm .. '%'
        table.insert(whereParams, searchPattern)
        table.insert(whereParams, searchPattern)
        table.insert(whereParams, searchPattern)
        table.insert(whereParams, searchPattern)
    end
    
    -- Build final query
    local whereClause = ""
    if #whereConditions > 0 then
        whereClause = " WHERE " .. table.concat(whereConditions, " AND ")
    end
    
    query = "SELECT * FROM peleg_admin_logs" .. whereClause .. " ORDER BY created DESC LIMIT ? OFFSET ?"
    params = {}
    for _, param in ipairs(whereParams) do
        table.insert(params, param)
    end
    table.insert(params, pageSize)
    table.insert(params, offset)
    
    countQuery = "SELECT COUNT(*) as total FROM peleg_admin_logs" .. whereClause
    countParams = {}
    for _, param in ipairs(whereParams) do
        table.insert(countParams, param)
    end

    local logsResult = Database.fetchAll(query, params)
    local logs = type(logsResult) == "table" and logsResult or {}
    local totalResult = Database.fetchSingle(countQuery, countParams)
    local totalLogs = totalResult and totalResult.total or 0
    
    -- Format logs to match frontend expectations
    local formattedLogs = {}
    for i, log in ipairs(logs) do
        -- Parse admin identifiers
        local adminIdentifiers = {}
        if log.admin_identifiers and log.admin_identifiers ~= "" then
            local success, parsed = pcall(json.decode, log.admin_identifiers)
            if success and parsed then
                adminIdentifiers = parsed
            end
        end
        
        -- Parse target identifiers
        local targetIdentifiers = {}
        if log.target_identifiers and log.target_identifiers ~= "" then
            local success, parsed = pcall(json.decode, log.target_identifiers)
            if success and parsed then
                targetIdentifiers = parsed
            end
        end
        
        local logEntry = {
            id = log.id,
            type = "admin", -- Default to admin type
            severity = "info", -- Default severity
            action = log.action,
            target = log.target,
            admin = log.admin_name,
            details = log.details,
            adminIdentifiers = adminIdentifiers,
            targetIdentifiers = targetIdentifiers,
            adminSteamName = log.admin_steam_name,
            targetSteamName = log.target_steam_name,
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ", log.created) -- Convert to ISO string format
        }
        
        -- Determine log type based on action
        if log.action:match("^kick") or log.action:match("^ban") then
            logEntry.severity = "warning"
        elseif log.action:match("^anticheat") then
            logEntry.type = "anticheat"
            logEntry.severity = "error"
        elseif log.action:match("^server") then
            logEntry.type = "server"
        elseif not log.admin_name or log.admin_name == "" then
            logEntry.type = "player"
        end
        
        table.insert(formattedLogs, logEntry)
    end
    
    return {
        logs = formattedLogs,
        pagination = {
            currentPage = page,
            pageSize = pageSize,
            totalLogs = totalLogs,
            totalPages = math.ceil(totalLogs / pageSize)
        }
    }
end

function Database.SavePlayerData(license, data)
    if not license or not data then
        print("^1[ERROR] Invalid parameters for saving player data^7")
        return false
    end
    
    -- Extract the player name if available, or use a default
    local playerName = "Unknown"
    if data.name then
        playerName = data.name
    elseif data.characterName then
        playerName = data.characterName
    elseif GetPlayerName then
        for _, playerId in ipairs(GetPlayers()) do
            for _, identifier in ipairs(GetPlayerIdentifiers(playerId)) do
                if identifier == license then
                    playerName = GetPlayerName(playerId)
                    break
                end
            end
            if playerName ~= "Unknown" then break end
        end
    end
    
    -- Convert data to JSON string
    local dataJson = json.encode(data)
    
    -- Check if player already exists in the database
    local existing = Database.fetchSingle("SELECT id FROM peleg_player_data WHERE license = ?", {license})
    
    if existing then
        -- Update the existing record
        local query = "UPDATE peleg_player_data SET name = ?, data = ? WHERE license = ?"
        local params = {playerName, dataJson, license}
        return Database.execute(query, params)
    else
        -- Create a new record
        local query = "INSERT IGNORE INTO peleg_player_data (license, name, data) VALUES (?, ?, ?)"
        local params = {license, playerName, dataJson}
        return Database.execute(query, params)
    end
end

-- Admin activity tracking functions
function Database.GetAdminStats(adminIdentifier)
    if not adminIdentifier then return { reportCount = 0, banCount = 0, warnCount = 0 } end
    
    local stats = { reportCount = 0, banCount = 0, warnCount = 0 }
    
    -- Get admin's player data to get reports answered count
    local adminData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ?", {adminIdentifier})
    if adminData and adminData.data then
        local success, parsed = pcall(json.decode, adminData.data)
        if success and parsed then
            stats.reportCount = parsed.reports_answered or 0
        end
    end
    
    -- Count bans given by this admin
    local banResult = Database.fetchSingle("SELECT COUNT(*) as count FROM peleg_bans WHERE admin = ?", {adminIdentifier})
    if banResult then
        stats.banCount = banResult.count
    end
    
    -- Count warnings given by this admin (from admin logs)
    local warnResult = Database.fetchSingle("SELECT COUNT(*) as count FROM peleg_admin_logs WHERE admin_identifier = ? AND action LIKE '%warn%'", {adminIdentifier})
    if warnResult then
        stats.warnCount = warnResult.count
    end
    
    return stats
end

function Database.IncrementAdminReportsAnswered(adminIdentifier)
    if not adminIdentifier then return false end
    
    -- Get current admin data
    local adminData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ?", {adminIdentifier})
    local data = {}
    
    if adminData and adminData.data then
        local success, parsed = pcall(json.decode, adminData.data)
        if success and parsed then
            data = parsed
        end
    end
    
    -- Initialize reports_answered if not exists
    data.reports_answered = (data.reports_answered or 0) + 1
    
    -- Save updated data
    return Database.execute("UPDATE peleg_player_data SET data = ? WHERE license = ?", {json.encode(data), adminIdentifier})
end
