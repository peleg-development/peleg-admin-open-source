local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'qb' then
    return
end

-- Framework detection - only load if QB framework is detected
if not (GetResourceState('qb-core') == 'started' or GetResourceState('qbx_core') == 'started') then
    return
end

local success, QBCore = pcall(function() return exports['qb-core']:GetCoreObject() end)
if not success or not QBCore then
    return
end

---@return table<string, table>
local function getQBSharedJobs()
    if type(QBCore) == 'table' and type(QBCore.Shared) == 'table' and type(QBCore.Shared.Jobs) == 'table' then
        return QBCore.Shared.Jobs
    end

    local ok, jobs = pcall(function()
        return exports['qb-core']:GetSharedJobs()
    end)

    if ok and type(jobs) == 'table' then
        return jobs
    end

    if type(QBShared) == 'table' and type(QBShared.Jobs) == 'table' then
        return QBShared.Jobs
    end

    return {}
end

---@return table<string, table>
local function getQBSharedGangs()
    if type(QBCore) == 'table' and type(QBCore.Shared) == 'table' and type(QBCore.Shared.Gangs) == 'table' then
        return QBCore.Shared.Gangs
    end

    local ok, gangs = pcall(function()
        return exports['qb-core']:GetSharedGangs()
    end)

    if ok and type(gangs) == 'table' then
        return gangs
    end

    if type(QBShared) == 'table' and type(QBShared.Gangs) == 'table' then
        return QBShared.Gangs
    end

    return {}
end

---@param gradeData any
---@return number
local function getQBGradeLevel(gradeData)
    if type(gradeData) == 'table' then
        return tonumber(gradeData.level or gradeData.grade or gradeData.id or 0) or 0
    end

    return tonumber(gradeData) or 0
end

---@param roleData table|nil
---@param fallbackName string
---@param fallbackLabel string
---@return table|nil
local function normalizeQBRole(roleData, fallbackName, fallbackLabel)
    if type(roleData) ~= 'table' then
        return nil
    end

    local roleName = tostring(roleData.name or fallbackName or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if roleName == '' then
        return nil
    end

    local roleGrade = roleData.grade
    local gradeName = roleGrade
    if type(roleGrade) == 'table' then
        gradeName = roleGrade.name or roleGrade.label
    end

    local roleLabel = tostring(roleData.label or fallbackLabel or roleName)

    return {
        name = roleName,
        label = roleLabel,
        grade = getQBGradeLevel(roleGrade),
        grade_name = tostring(gradeName or getQBGradeLevel(roleGrade))
    }
end

--- Check if a player is admin (QB Framework).
---@param playerId number
---@return boolean
function Bridge.IsPlayerAdmin(playerId)
    if not playerId then return false end
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return false end
    local adminGroups = {'god', 'admin', 'mod'}
    return Utils.TableContainsValue(adminGroups, Player.PlayerData.permission)
end

--- Check if a player has a specific permission (QB Framework).
---@param playerId number
---@param permission string
---@return boolean
function Bridge.HasPermission(playerId, permission)
    if not playerId or not permission then return false end
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return false end
    if Player.PlayerData.permission == 'god' then return true end
    local permGroup = Config.PermissionGroups[Player.PlayerData.permission]
    if not permGroup then return false end
    if Utils.TableContainsValue(permGroup.permissions, '*') then return true end
    return Utils.TableContainsValue(permGroup.permissions, permission)
end

---@param playerId number
---@return string
function Bridge.GetFrameworkPermissionGroup(playerId)
    if not playerId then return '' end
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player or not Player.PlayerData then return '' end
    return tostring(Player.PlayerData.permission or '')
end

---@param playerId number
---@param frameworkGroup string
---@return boolean
function Bridge.SetFrameworkPermissionGroup(playerId, frameworkGroup)
    if not playerId then return false end
    local targetGroup = tostring(frameworkGroup or ''):gsub("^%s+", ""):gsub("%s+$", "")
    local configuredOptions = (Config and Config.FrameworkGroupOptions and Config.FrameworkGroupOptions.qb) or nil
    local knownGroups = type(configuredOptions) == 'table' and configuredOptions or { 'god', 'admin', 'mod', 'user' }

    if QBCore.Functions and QBCore.Functions.RemovePermission then
        for _, knownGroup in ipairs(knownGroups) do
            local normalized = tostring(knownGroup or ''):gsub("^%s+", ""):gsub("%s+$", "")
            if normalized ~= '' and normalized ~= targetGroup then
                pcall(QBCore.Functions.RemovePermission, playerId, normalized)
            end
        end
    end

    if targetGroup == '' then
        return true
    end

    if QBCore.Functions and QBCore.Functions.AddPermission then
        local ok = pcall(QBCore.Functions.AddPermission, playerId, targetGroup)
        if ok then
            return true
        end
    end

    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player or not Player.Functions then
        return false
    end

    if Player.Functions.AddPermission then
        local ok = pcall(Player.Functions.AddPermission, targetGroup)
        if ok then
            return true
        end
    end

    return false
end

local function toServerId(value)
    local id = tonumber(value)
    if id and id > 0 then
        return id
    end
    return nil
end

local function buildOfflineId(seed)
    local text = tostring(seed or "")
    local hash = 0
    for i = 1, #text do
        hash = ((hash * 33) + text:byte(i)) % 2147483000
    end
    if hash == 0 then
        hash = 1
    end
    return -hash
end

--- Get player data (QB Framework).
---@param playerId number
---@param isOffline boolean Whether this is an offline lookup
---@return table
function Bridge.GetPlayerData(playerId, isOffline)
    if not playerId then return {} end
    local serverId = toServerId(playerId)
    local runtimeName = (serverId and GetPlayerName(serverId)) or ""
    
    local playerData = {
        id = isOffline and buildOfflineId(playerId) or (serverId or playerId),
        name = isOffline and nil or runtimeName,
        identifiers = {},
        ping = (isOffline or not serverId) and 0 or GetPlayerPing(serverId),
        isOnline = not isOffline,
        health = 100,
        armor = 0,
        cash = 0,
        bank = 0,
        dirty_money = 0,
        money = {
            cash = 0, 
            bank = 0,
            crypto = 0
        },
        inventory = {},
        vehicles = {},
        stats = {
            hunger = 100,
            thirst = 100,
            stress = 0,
            accountAge = 0,
            lastJoined = os.date('%Y-%m-%d %H:%M:%S'),
            warnings = {}
        }
    }

    -- Initialize identifiers to avoid "null" values in UI
    playerData.identifiers = {
        license = "",
        steam = "",
        discord = "",
        ip = "",
        xbox = "",
        live = "",
        fivem = ""
    }

    if not isOffline then
        local identifiersList = serverId and GetPlayerIdentifiers(serverId) or {}
        for _, identifier in ipairs(identifiersList) do
            if string.find(identifier, "steam:") then
                playerData.identifiers.steam = identifier
            elseif string.find(identifier, "license:") then
                playerData.identifiers.license = identifier
            elseif string.find(identifier, "discord:") then
                playerData.identifiers.discord = identifier
            elseif string.find(identifier, "ip:") then
                playerData.identifiers.ip = identifier
            elseif string.find(identifier, "xbl:") then
                playerData.identifiers.xbox = identifier
            elseif string.find(identifier, "live:") then
                playerData.identifiers.live = identifier
            elseif string.find(identifier, "fivem:") then
                playerData.identifiers.fivem = identifier
            end
        end
        
        if serverId and DoesEntityExist(GetPlayerPed(serverId)) then
            playerData.health = GetEntityHealth(GetPlayerPed(serverId))
            playerData.armor = GetPedArmour(GetPlayerPed(serverId))
        end
    end

    if not isOffline then
        -- Handle online player
        local Player = QBCore.Functions.GetPlayer(serverId or playerId)
        if Player then
            playerData.citizenid = Player.PlayerData.citizenid
            playerData.license = Player.PlayerData.license
            local charinfo = Player.PlayerData.charinfo or {}
            local firstName = charinfo.firstname or ""
            local lastName = charinfo.lastname or ""
            local characterName = (firstName .. ' ' .. lastName):gsub('^%s+', ''):gsub('%s+$', '')

            if characterName ~= "" then
                playerData.characterName = characterName
                playerData.name = characterName
            else
                playerData.characterName = runtimeName ~= "" and runtimeName or "Unknown"
            end

            playerData.job = {
                name = Player.PlayerData.job.name,
                label = Player.PlayerData.job.label,
                grade = Player.PlayerData.job.grade.level,
                grade_name = Player.PlayerData.job.grade.name
            }

            playerData.gang = normalizeQBRole(Player.PlayerData.gang, 'none', 'No Gang')
            
            if Player.PlayerData.money then
                -- Set both individual properties and money object for compatibility
                playerData.cash = tonumber(Player.PlayerData.money.cash) or 0
                playerData.bank = tonumber(Player.PlayerData.money.bank) or 0
                playerData.dirty_money = tonumber(Player.PlayerData.money.crypto) or 0
                
                -- Also set on the money object for UI that expects this structure
                playerData.money.cash = tonumber(Player.PlayerData.money.cash) or 0
                playerData.money.bank = tonumber(Player.PlayerData.money.bank) or 0
                playerData.money.crypto = tonumber(Player.PlayerData.money.crypto) or 0
            end
            
            if Player.PlayerData.metadata then
                local meta = Player.PlayerData.metadata
                playerData.stats.hunger = tonumber(meta.hunger) or 100
                playerData.stats.thirst = tonumber(meta.thirst) or 100
                playerData.stats.stress = tonumber(meta.stress) or 0
            end
            
        end
    else
        -- Handle offline player
        local citizenid = playerId
        if type(citizenid) == 'number' then
            -- If it's a number, we need to convert to citizenid
            local result = Database.fetchAll("SELECT citizenid FROM players WHERE id = ?", {citizenid})
            if result and result[1] then
                citizenid = result[1].citizenid
            else
                return playerData -- Return default if not found
            end
        end
        
        local result = Database.fetchAll("SELECT * FROM players WHERE citizenid = ?", {citizenid})
        if result and result[1] then
            local player = result[1]
            playerData.id = buildOfflineId(citizenid)
            playerData.citizenid = citizenid
            playerData.license = player.license
            if player.license and player.license ~= '' then
                playerData.identifiers.license = player.license
            end
            
            -- Handle charinfo
            local charinfo = json.decode(player.charinfo)
            if charinfo then
                playerData.name = charinfo.firstname .. ' ' .. charinfo.lastname
                playerData.characterName = charinfo.firstname .. ' ' .. charinfo.lastname
            end
            
            -- Handle money
            local money = json.decode(player.money)
            if money then
                playerData.cash = tonumber(money.cash) or 0
                playerData.bank = tonumber(money.bank) or 0
                playerData.dirty_money = tonumber(money.crypto) or 0
                
                playerData.money.cash = tonumber(money.cash) or 0
                playerData.money.bank = tonumber(money.bank) or 0
                playerData.money.crypto = tonumber(money.crypto) or 0
            end
            
            -- Handle metadata
            local metadata = json.decode(player.metadata)
            if metadata then
                playerData.stats.hunger = tonumber(metadata.hunger) or 100
                playerData.stats.thirst = tonumber(metadata.thirst) or 100
                playerData.stats.stress = tonumber(metadata.stress) or 0
            end
            
            -- Handle job
            local job = json.decode(player.job)
            if job then
                playerData.job = {
                    name = job.name,
                    label = job.label,
                    grade = job.grade.level,
                    grade_name = job.grade.name
                }
            end

            local gang = player.gang and json.decode(player.gang)
            local normalizedGang = normalizeQBRole(gang, 'none', 'No Gang')
            if normalizedGang then
                playerData.gang = normalizedGang
            end
        end
    end
    
    return playerData
end

--- Get online players (QB Framework).
---@return table
function Bridge.GetOnlinePlayers()
    local players = {}
    local addedPlayers = {} -- Track added players to avoid duplicates
    
    for _, player in pairs(QBCore.Functions.GetPlayers()) do
        local Player = QBCore.Functions.GetPlayer(player)
        if Player then
            -- Get license and play data from the database.
            local license = GetPlayerIdentifierByType(player, "license")
            local playData = Bridge.GetSQLPlayerData(license) or {playtime = 0, last_seen = "", created_at = "", warnings = {}, trust_score = 100}
            -- Get runtime in-game data.
            local ped = GetPlayerPed(player)
            local health = GetEntityHealth(ped)
            local armour = GetPedArmour(ped)
            local ping = GetPlayerPing(player)
            
            -- Calculate account age
            local accountAge = Bridge.CalculateAccountAge(playData.created_at)
            
            local runtimeName = GetPlayerName(player) or ""
            local charinfo = Player.PlayerData.charinfo or {}
            local firstName = charinfo.firstname or ""
            local lastName = charinfo.lastname or ""
            local characterName = (firstName .. ' ' .. lastName):gsub('^%s+', ''):gsub('%s+$', '')
            local displayName = characterName ~= "" and characterName or runtimeName
            
            -- Show each FiveM instance separately (don't deduplicate by license)
            local uniqueKey = player .. "_" .. license
            if not addedPlayers[uniqueKey] then
                addedPlayers[uniqueKey] = true
                
                table.insert(players, {
                    id = player,
                    name = displayName ~= "" and displayName or "Unknown",
                    characterName = characterName ~= "" and characterName or (runtimeName ~= "" and runtimeName or "Unknown"),
                    citizenid = Player.PlayerData.citizenid,
                    identifier = Player.PlayerData.citizenid,
                    identifiers = GetPlayerIdentifiers(player),
                    job = Player.PlayerData.job.name,
                    grade = Player.PlayerData.job.grade.name,
                    health = health,
                    armor = armour,
                    ping = ping,
                    isOnline = true,
                    playtime = playData.playtime,
                    last_seen = playData.last_seen,
                    created_at = playData.created_at,
                    accountAge = accountAge,
                    warnings = playData.warnings or {},
                    warns = #(playData.warnings or {}),
                    trust_score = playData.trust_score or 100,
                    cash = 0,
                    bank = 0,
                    dirty_money = 0,
                    money = {
                        cash = 0,
                        bank = 0,
                        crypto = 0
                    },
                    stats = {
                        hunger = 100,
                        thirst = 100,
                        stress = 0,
                        warnings = playData.warnings or {}
                    }
                })
            end
        end
    end
    return players
end

--- Get offline players using a search string (QB Framework).
---@param search string
---@return table
function Bridge.GetOfflinePlayers(search)
    local players = {}
    local query = "SELECT citizenid, charinfo, license FROM players WHERE LOWER(CONCAT(JSON_EXTRACT(charinfo, '$.firstname'), ' ', JSON_EXTRACT(charinfo, '$.lastname'))) LIKE LOWER(?) OR LOWER(citizenid) LIKE LOWER(?) OR LOWER(license) LIKE LOWER(?)"
    local params = {"%" .. search .. "%", "%" .. search .. "%", "%" .. search .. "%"}
    local result = Database.fetchAll(query, params)
    
    if result then
        for _, player in pairs(result) do
            local charinfo = json.decode(player.charinfo)
            if charinfo then
                -- Safe access to player data
                local playerLicense = player.license or ""
                local sqlData = {
                    playtime = 0,
                    last_seen = "Unknown",
                    created_at = "Unknown",
                    warnings = {},
                    trust_score = 100
                }
                
                if playerLicense ~= "" then
                    local playerData = Bridge.GetSQLPlayerData(playerLicense)
                    if playerData then
                        sqlData.playtime = playerData.playtime or 0
                        sqlData.last_seen = playerData.last_seen or "Unknown"
                        sqlData.created_at = playerData.created_at or "Unknown"
                        sqlData.warnings = playerData.warnings or {}
                    end
                end
                
                table.insert(players, {
                    id = buildOfflineId(player.citizenid),
                    citizenid = player.citizenid,
                    name = (charinfo.firstname or "Unknown") .. ' ' .. (charinfo.lastname or "Player"),
                    license = playerLicense,
                    identifier = playerLicense,
                    online = false,
                    isOnline = false,
                    playtime = sqlData.playtime,
                    last_seen = sqlData.last_seen,
                    created_at = sqlData.created_at,
                    ping = 0,
                    health = 0,
                    armor = 0,
                    warns = #(sqlData.warnings or {}),
                    trust_score = sqlData.trust_score or 100,
                    cash = 0,
                    bank = 0,
                    dirty_money = 0,
                    money = {
                        cash = 0,
                        bank = 0,
                        crypto = 0
                    },
                    job = "unemployed",
                    stats = {
                        hunger = 100,
                        thirst = 100,
                        stress = 0
                    },
                    identifiers = sqlData.identifiers or {
                        steam = "",
                        discord = "",
                        license = playerLicense,
                        ip = "",
                        xbox = "",
                        live = "",
                        fivem = ""
                    }
                })
            end
        end
    end
    
    return players
end

--- Get limited offline players (QB Framework).
---@param limit number
---@return table
function Bridge.GetLimitedOfflinePlayers(limit)
    limit = limit or 10
    local players = {}
    local query = "SELECT citizenid, charinfo, license FROM players ORDER BY last_seen DESC LIMIT ?"
    local params = {limit}
    local result = Database.fetchAll(query, params)
    
    if result then
        for _, player in pairs(result) do
            local charinfo = json.decode(player.charinfo)
            if charinfo then
                local playerLicense = player.license or ""
                local sqlData = {
                    playtime = 0,
                    last_seen = "Unknown",
                    created_at = "Unknown",
                    identifiers = {},
                    trust_score = 100
                }
                
                if playerLicense ~= "" then
                    local playerData = Bridge.GetSQLPlayerData(playerLicense)
                    if playerData then
                        sqlData.playtime = playerData.playtime or 0
                        sqlData.last_seen = playerData.last_seen or "Unknown"
                        sqlData.created_at = playerData.created_at or "Unknown"
                        sqlData.identifiers = playerData.identifiers or {}
                    end
                end
                
                table.insert(players, {
                    id = buildOfflineId(player.citizenid),
                    citizenid = player.citizenid,
                    name = (charinfo.firstname or "Unknown") .. ' ' .. (charinfo.lastname or "Player"),
                    license = playerLicense,
                    identifier = playerLicense,
                    online = false,
                    isOnline = false,
                    playtime = sqlData.playtime,
                    last_seen = sqlData.last_seen,
                    created_at = sqlData.created_at,
                    ping = 0,
                    health = 0,
                    armor = 0,
                    warns = 0,
                    trust_score = sqlData.trust_score or 100,
                    cash = 0,
                    bank = 0,
                    dirty_money = 0,
                    money = {
                        cash = 0,
                        bank = 0,
                        crypto = 0
                    },
                    job = "unemployed",
                    stats = {
                        hunger = 100,
                        thirst = 100,
                        stress = 0
                    },
                    identifiers = sqlData.identifiers or {
                        steam = "",
                        discord = "",
                        license = playerLicense,
                        ip = "",
                        xbox = "",
                        live = "",
                        fivem = ""
                    }
                })
            end
        end
    end
    
    return players
end

--- Give money to a player (QB Framework).
---@param playerId number
---@param amount number
---@param moneyType string
---@return boolean
function Bridge.GiveMoney(playerId, amount, moneyType)
    if not playerId or not amount then return false end
    moneyType = moneyType or 'cash'
    local Player = QBCore.Functions.GetPlayer(playerId)
    if Player then
        Player.Functions.AddMoney(moneyType, amount)
        return true
    end
    return false
end

--- Get player's money (QB Framework).
---@param playerId number
---@param moneyType string
---@return number
function Bridge.GetMoney(playerId, moneyType)
    moneyType = moneyType or 'cash'
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player or not Player.PlayerData or not Player.PlayerData.money then return 0 end
    local money = Player.PlayerData.money[moneyType]
    return tonumber(money) or 0
end

--- Set player's money (QB Framework).
---@param playerId number
---@param moneyType string
---@param amount number
---@return boolean, string|nil
function Bridge.SetMoney(playerId, moneyType, amount)
    moneyType = moneyType or 'cash'
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return false, 'Player not found' end
    -- QBCore uses functions for add/remove, emulate set by diffing
    local current = Bridge.GetMoney(playerId, moneyType)
    local diff = tonumber(amount) - current
    if diff == 0 then return true end
    if diff > 0 then
        Player.Functions.AddMoney(moneyType, diff)
    else
        Player.Functions.RemoveMoney(moneyType, math.abs(diff))
    end
    return true
end

--- Set a player's job (QB Framework).
---@param playerId number
---@param jobName string
---@param grade number|string
---@return boolean
function Bridge.SetJob(playerId, jobName, grade)
    if not playerId or not jobName then return false end
    grade = grade or 0
    local Player = QBCore.Functions.GetPlayer(playerId)
    if Player then
        Player.Functions.SetJob(jobName, grade)
        return true
    end
    return false
end

--- Set a player's gang (QB Framework).
---@param playerId number
---@param gangName string
---@param grade number|string
---@return boolean
function Bridge.SetGang(playerId, gangName, grade)
    if not playerId or not gangName then return false end
    grade = grade or 0
    local Player = QBCore.Functions.GetPlayer(playerId)
    if Player then
        Player.Functions.SetGang(gangName, grade)
        return true
    end
    return false
end

--- Get all available jobs (QB Framework).
---@return table
function Bridge.GetJobs()
    local jobs = {}
    local QBJobs = getQBSharedJobs()
    for jobName, jobData in pairs(QBJobs) do
        local jobGrades = {}
        for gradeLevel, gradeData in pairs(jobData.grades or {}) do
            table.insert(jobGrades, {
                level = tonumber(gradeLevel) or getQBGradeLevel(gradeData),
                name = tostring(gradeData.name or gradeData.label or gradeLevel),
                label = tostring(gradeData.label or gradeData.name or gradeLevel),
                salary = gradeData.payment or 0
            })
        end
        table.sort(jobGrades, function(a, b) return a.level < b.level end)
        
        table.insert(jobs, {
            name = jobName,
            label = tostring(jobData.label or jobName),
            grades = jobGrades
        })
    end
    table.sort(jobs, function(a, b) return a.label < b.label end)
    return jobs
end

--- Get all available gangs (QB Framework).
---@return table
function Bridge.GetGangs()
    local gangs = {}
    local QBGangs = getQBSharedGangs()
    for gangName, gangData in pairs(QBGangs) do
        local gangGrades = {}
        for gradeLevel, gradeData in pairs(gangData.grades or {}) do
            table.insert(gangGrades, {
                level = tonumber(gradeLevel) or getQBGradeLevel(gradeData),
                name = tostring(gradeData.name or gradeData.label or gradeLevel),
                label = tostring(gradeData.label or gradeData.name or gradeLevel)
            })
        end
        table.sort(gangGrades, function(a, b) return a.level < b.level end)
        
        table.insert(gangs, {
            name = gangName,
            label = tostring(gangData.label or gangName),
            grades = gangGrades
        })
    end
    table.sort(gangs, function(a, b) return a.label < b.label end)
    return gangs
end
