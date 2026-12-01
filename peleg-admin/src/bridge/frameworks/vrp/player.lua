local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or
    (Config and Config.Framework) or ''
if activeFramework ~= 'vrp' then
    return
end

-- Framework detection - only load if VRP framework is detected
if GetResourceState('vrp') == 'started' and not vRP and type(_G.PelegEnsureVrp) == 'function' then
    pcall(_G.PelegEnsureVrp, false)
end

if GetResourceState('vrp') ~= 'started' or not vRP then
    return
end

--- Check if a player is admin (VRP Framework).
---@param playerId number
---@return boolean
function Bridge.IsPlayerAdmin(playerId)
    if not playerId then return false end
    if not vRP or type(vRP.getUserId) ~= "function" or type(vRP.hasPermission) ~= "function" then
        return false
    end

    local okUser, userId = pcall(vRP.getUserId, { playerId })
    if not okUser or not userId then
        return false
    end

    local okPerm, hasPerm = pcall(vRP.hasPermission, { userId, "admin.tickets" })
    return okPerm and hasPerm == true
end

--- Check if a player has a specific permission (VRP Framework).
---@param playerId number
---@param permission string
---@return boolean
function Bridge.HasPermission(playerId, permission)
    if not playerId or not permission then return false end
    if not vRP or type(vRP.getUserId) ~= "function" or type(vRP.hasPermission) ~= "function" then
        return false
    end

    local okUser, userId = pcall(vRP.getUserId, { playerId })
    if not okUser or not userId then
        return false
    end

    local okPerm, hasPerm = pcall(vRP.hasPermission, { userId, permission })
    return okPerm and hasPerm == true
end

---@param playerId number
---@return string
function Bridge.GetFrameworkPermissionGroup(playerId)
    if not playerId or not vRP then return '' end
    local okUser, userId = pcall(vRP.getUserId, { playerId })
    if not okUser then
        return ''
    end
    if not userId then return '' end

    if vRP.getUserGroups then
        local okGroups, groups = pcall(vRP.getUserGroups, { userId })
        groups = okGroups and groups or {}
        local configuredOptions = (Config and Config.FrameworkGroupOptions and Config.FrameworkGroupOptions.vrp) or nil
        local knownGroups = type(configuredOptions) == 'table' and configuredOptions or { 'admin', 'moderator', 'user' }
        for _, knownGroup in ipairs(knownGroups) do
            if groups[knownGroup] then
                return tostring(knownGroup)
            end
        end
    end

    return ''
end

---@param playerId number
---@param frameworkGroup string
---@return boolean
function Bridge.SetFrameworkPermissionGroup(playerId, frameworkGroup)
    if not playerId or not vRP then return false end
    local okUser, userId = pcall(vRP.getUserId, { playerId })
    if not okUser then
        return false
    end
    if not userId then return false end

    local targetGroup = tostring(frameworkGroup or ''):gsub("^%s+", ""):gsub("%s+$", "")
    local configuredOptions = (Config and Config.FrameworkGroupOptions and Config.FrameworkGroupOptions.vrp) or nil
    local knownGroups = type(configuredOptions) == 'table' and configuredOptions or { 'admin', 'moderator', 'user' }

    if vRP.removeUserGroup then
        for _, knownGroup in ipairs(knownGroups) do
            local normalized = tostring(knownGroup or ''):gsub("^%s+", ""):gsub("%s+$", "")
            if normalized ~= '' and normalized ~= targetGroup then
                pcall(vRP.removeUserGroup, { userId, normalized })
            end
        end
    end

    if targetGroup == '' then
        return true
    end

    if vRP.addUserGroup then
        local ok = pcall(vRP.addUserGroup, { userId, targetGroup })
        return ok
    end

    return false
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

local schemaTableCache = {}
local schemaColumnCache = {}

local DEFAULT_IDENTIFIERS = {
    license = "",
    steam = "",
    discord = "",
    ip = "",
    xbox = "",
    live = "",
    fivem = ""
}

local SKIPPED_GROUPS = {
    admin = true,
    moderator = true,
    mod = true,
    superadmin = true,
    owner = true,
    god = true,
    user = true
}

local function trimValue(value)
    if value == nil then
        return ""
    end
    return tostring(value):gsub("^%s+", ""):gsub("%s+$", "")
end

---@return boolean
local function isVrpProxyInterface()
    if type(vRP) ~= "table" then
        return false
    end

    local meta = getmetatable(vRP)
    return type(meta) == "table" and meta.name == "vRP" and type(meta.__index) == "function"
end

---@param methodName string
---@param allowProxyLookup boolean|nil
---@return function|nil
local function getVrpMethod(methodName, allowProxyLookup)
    if type(vRP) ~= "table" then
        return nil
    end

    local proxyInterface = isVrpProxyInterface()
    local fn = rawget(vRP, methodName)
    if type(fn) == "function" then
        return fn
    end

    if proxyInterface and not allowProxyLookup then
        return nil
    end

    fn = vRP[methodName]
    return type(fn) == "function" and fn or nil
end

---@return table
local function getPlayerManagementConfig()
    local managementConfig = Config and Config.PlayerManagement or nil
    return type(managementConfig) == "table" and managementConfig or {}
end

---@param moneyType string|nil
---@return string
local function normalizeMoneyType(moneyType)
    local normalized = string.lower(trimValue(moneyType ~= nil and tostring(moneyType) or "cash"))
    if normalized == "dirty_money" or normalized == "black_money" then
        return "crypto"
    end
    return normalized
end

---@param moneyType string|nil
---@return string
local function getOxMoneyItemName(moneyType)
    if (Config and Config.InventorySystem) ~= "ox_inv" or GetResourceState("ox_inventory") ~= "started" then
        return ""
    end

    local configuredItems = getPlayerManagementConfig().VrpOxMoneyItems
    configuredItems = type(configuredItems) == "table" and configuredItems or {}

    local defaults = {
        cash = "money",
        crypto = "dirty_money"
    }

    local normalizedType = normalizeMoneyType(moneyType)
    local itemName = trimValue(configuredItems[normalizedType])
    if itemName ~= "" then
        return itemName
    end

    return trimValue(defaults[normalizedType])
end

---@param value number
---@return number
local function normalizeNeedValue(value)
    local numericValue = tonumber(value) or 0
    return math.max(0, math.min(100, 100 - numericValue))
end

---@return table<string, boolean>
local function getConfiguredGroupTypeMap()
    local configuredTypes = getPlayerManagementConfig().VrpGroupTypes
    if type(configuredTypes) ~= "table" then
        return {}
    end

    local allowedTypes = {}
    for i = 1, #configuredTypes do
        local normalized = string.lower(trimValue(configuredTypes[i]))
        if normalized ~= "" then
            allowedTypes[normalized] = true
        end
    end

    return allowedTypes
end

local function cloneDefaultIdentifiers()
    local identifiers = {}
    for key, value in pairs(DEFAULT_IDENTIFIERS) do
        identifiers[key] = value
    end
    return identifiers
end

local function toServerId(value)
    local serverId = tonumber(value)
    if serverId and serverId > 0 then
        return serverId
    end
    return nil
end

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

local function getPlayerIdentifiersMap(serverId)
    local identifiers = cloneDefaultIdentifiers()
    local list = serverId and GetPlayerIdentifiers(serverId) or {}

    for _, identifier in ipairs(list) do
        if string.find(identifier, "steam:", 1, true) then
            identifiers.steam = identifier
        elseif string.find(identifier, "license:", 1, true) then
            identifiers.license = identifier
        elseif string.find(identifier, "discord:", 1, true) then
            identifiers.discord = identifier
        elseif string.find(identifier, "ip:", 1, true) then
            identifiers.ip = identifier
        elseif string.find(identifier, "xbl:", 1, true) then
            identifiers.xbox = identifier
        elseif string.find(identifier, "live:", 1, true) then
            identifiers.live = identifier
        elseif string.find(identifier, "fivem:", 1, true) then
            identifiers.fivem = identifier
        end
    end

    return identifiers
end

local function getUserIdFromInput(value, isOffline)
    if not vRP then
        return nil
    end

    if not isOffline then
        local serverId = toServerId(value)
        if not serverId then
            return nil
        end
        local ok, userId = pcall(vRP.getUserId, { serverId })
        if ok and userId ~= nil then
            return tonumber(userId) or userId
        end
        return nil
    end

    local numeric = tonumber(value)
    if numeric and numeric > 0 then
        return math.floor(numeric)
    end

    return nil
end

---@param userId number|string
---@return table
local function getUserGroupsMap(userId)
    if not vRP or not userId then
        return {}
    end

    local getUserGroups = getVrpMethod("getUserGroups", true)
    if type(getUserGroups) ~= "function" then
        return {}
    end

    local ok, groups = pcall(getUserGroups, { userId })
    if ok and type(groups) == "table" then
        return groups
    end

    if not isVrpProxyInterface() then
        ok, groups = pcall(getUserGroups, userId)
        if ok and type(groups) == "table" then
            return groups
        end
    end

    return {}
end

---@param row table|nil
---@param keys string[]
---@return string
local function getFirstNonEmptyField(row, keys)
    if type(row) ~= "table" then
        return ""
    end

    for i = 1, #keys do
        local value = trimValue(row[keys[i]])
        if value ~= "" then
            return value
        end
    end

    return ""
end

---@param tableName string
---@param candidates string[]
---@return string|nil
local function getExistingColumn(tableName, candidates)
    for i = 1, #candidates do
        local columnName = candidates[i]
        if columnExists(tableName, columnName) then
            return columnName
        end
    end

    return nil
end

local function buildIdentityFromRow(row)
    if type(row) ~= "table" then
        return nil
    end

    local firstname = getFirstNonEmptyField(row, {
        "firstname",
        "first_name",
        "firstName",
        "identity_firstname"
    })
    local middlename = getFirstNonEmptyField(row, {
        "middlename",
        "middle_name",
        "middleName",
        "identity_middlename"
    })
    local lastname = getFirstNonEmptyField(row, {
        "lastname",
        "last_name",
        "lastName",
        "surname",
        "identity_lastname"
    })
    local fullname = getFirstNonEmptyField(row, {
        "fullname",
        "full_name",
        "character_name",
        "identity_fullname"
    })
    local looseName = getFirstNonEmptyField(row, {
        "name",
        "identity_name"
    })

    if lastname == "" and firstname ~= "" and looseName ~= "" then
        lastname = looseName
    elseif fullname == "" and firstname == "" and middlename == "" and lastname == "" and looseName ~= "" then
        fullname = looseName
    end

    local identity = {
        firstname = firstname,
        name = middlename,
        lastname = lastname,
        fullname = fullname
    }

    if identity.firstname == "" and identity.name == "" and identity.lastname == "" and identity.fullname == "" then
        return nil
    end

    return identity
end

---@param userId number|string
---@return table|nil
local function getRuntimeIdentity(userId)
    if not vRP then
        return nil
    end

    local getUserIdentity = getVrpMethod("getUserIdentity", true)
    if type(getUserIdentity) ~= "function" then
        return nil
    end

    local ok, runtimeIdentity = pcall(getUserIdentity, { userId })
    if ok and type(runtimeIdentity) == "table" then
        local identity = buildIdentityFromRow(runtimeIdentity)
        if identity then
            return identity
        end
    end

    if not isVrpProxyInterface() then
        ok, runtimeIdentity = pcall(getUserIdentity, userId)
        if ok and type(runtimeIdentity) == "table" then
            local identity = buildIdentityFromRow(runtimeIdentity)
            if identity then
                return identity
            end
        end
    end

    return nil
end

---@param tableName string
---@param userId number|string
---@return table|nil
local function getIdentityFromDatabaseTable(tableName, userId)
    if not Database or not tableExists(tableName) then
        return nil
    end

    local idColumn = getExistingColumn(tableName, { "user_id", "id" })
    if not idColumn then
        return nil
    end

    local selectFields = {}

    local firstnameColumn = getExistingColumn(tableName, { "firstname", "first_name", "firstName" })
    if firstnameColumn then
        selectFields[#selectFields + 1] = firstnameColumn .. " AS firstname"
    end

    local middlenameColumn = getExistingColumn(tableName, { "middlename", "middle_name", "middleName" })
    if middlenameColumn then
        selectFields[#selectFields + 1] = middlenameColumn .. " AS middlename"
    end

    local lastnameColumn = getExistingColumn(tableName, { "lastname", "last_name", "lastName", "surname" })
    if lastnameColumn then
        selectFields[#selectFields + 1] = lastnameColumn .. " AS lastname"
    end

    local fullnameColumn = getExistingColumn(tableName, { "fullname", "full_name", "character_name" })
    if fullnameColumn then
        selectFields[#selectFields + 1] = fullnameColumn .. " AS fullname"
    end

    local looseNameColumn = getExistingColumn(tableName, { "name" })
    if looseNameColumn then
        selectFields[#selectFields + 1] = looseNameColumn .. " AS name"
    end

    if #selectFields == 0 then
        return nil
    end

    local query = ("SELECT %s FROM %s WHERE %s = ? LIMIT 1"):format(table.concat(selectFields, ", "), tableName, idColumn)
    local row = Database.fetchSingle(query, { userId })

    return buildIdentityFromRow(row)
end

local function getIdentityForUser(userId, fallbackRow)
    if not userId then
        return nil
    end

    local identity = buildIdentityFromRow(fallbackRow)
    if identity then
        return identity
    end

    identity = getRuntimeIdentity(userId)
    if identity then
        return identity
    end

    identity = getIdentityFromDatabaseTable('vrp_user_identities', userId)
    if identity then
        return identity
    end

    if not Database or not tableExists('vrp_users') then
        return nil
    end

    return getIdentityFromDatabaseTable('vrp_users', userId)
end

local function buildCharacterName(identity, fallbackName, row, userId)
    local parts = {}

    if type(identity) == "table" then
        local first = trimValue(identity.firstname)
        local middle = trimValue(identity.name)
        local last = trimValue(identity.lastname)
        if first ~= "" then parts[#parts + 1] = first end
        if middle ~= "" then parts[#parts + 1] = middle end
        if last ~= "" and last ~= middle then parts[#parts + 1] = last end
    end

    if #parts == 0 and type(identity) == "table" then
        local full = trimValue(identity.fullname)
        if full ~= "" then
            return full
        end
    end

    if #parts == 0 and type(row) == "table" then
        local first = trimValue(row.firstname)
        local middle = trimValue(row.name)
        local last = trimValue(row.lastname)
        if first ~= "" then parts[#parts + 1] = first end
        if middle ~= "" then parts[#parts + 1] = middle end
        if last ~= "" and last ~= middle then parts[#parts + 1] = last end
    end

    local fullName = trimValue(table.concat(parts, " "):gsub("%s+", " "))
    if fullName ~= "" then
        return fullName
    end

    local runtimeName = trimValue(fallbackName)
    if runtimeName ~= "" then
        return runtimeName
    end

    if type(row) == "table" then
        local rowName = trimValue(row.name)
        if rowName ~= "" then
            return rowName
        end
    end

    return trimValue(userId) ~= "" and tostring(userId) or "Unknown"
end

local function fetchOfflineUserRow(userId)
    if not userId or not Database or not tableExists('vrp_users') then
        return nil
    end

    if Database.fetchSingle then
        local row = Database.fetchSingle("SELECT * FROM vrp_users WHERE id = ? LIMIT 1", { userId })
        if type(row) == "table" then
            return row
        end
    end

    local rows = Database.fetchAll("SELECT * FROM vrp_users WHERE id = ? LIMIT 1", { userId })
    if rows and rows[1] then
        return rows[1]
    end

    return nil
end

local function getUserGroupByType(userId, groupType)
    if not vRP or not userId then
        return ""
    end

    if vRP.getUserGroupByType then
        local ok, group = pcall(vRP.getUserGroupByType, { userId, groupType })
        if ok then
            group = trimValue(group)
            if group ~= "" then
                return group
            end
        end
    end

    local groups = getUserGroupsMap(userId)
    for groupName in pairs(groups) do
        local normalized = trimValue(groupName)
        if normalized ~= "" and not SKIPPED_GROUPS[string.lower(normalized)] then
            return normalized
        end
    end

    return ""
end

---@param groupName string
---@return string
local function getRuntimeGroupTitle(groupName)
    if not vRP then
        return ""
    end

    local getGroupTitle = getVrpMethod("getGroupTitle", false)
    if type(getGroupTitle) ~= "function" then
        return ""
    end

    local ok, title = pcall(getGroupTitle, { groupName })
    if ok then
        title = trimValue(title)
        if title ~= "" then
            return title
        end
    end

    if not isVrpProxyInterface() then
        ok, title = pcall(getGroupTitle, groupName)
        if ok then
            title = trimValue(title)
            if title ~= "" then
                return title
            end
        end
    end

    return ""
end

---@param groupName string
---@return string
local function formatGroupLabel(groupName)
    local label = trimValue(groupName):gsub("[_%-%s]+", " ")
    if label == "" then
        return ""
    end

    return (label:gsub("(%a)([%w']*)", function(first, rest)
        return string.upper(first) .. string.lower(rest)
    end))
end

---@param groupData table|nil
---@return string
local function getGroupDefinitionType(groupData)
    if type(groupData) ~= "table" then
        return ""
    end

    local config = type(groupData._config) == "table" and groupData._config or {}
    local groupType = trimValue(
        config.gtype
        or config.groupType
        or config.group_type
        or groupData.gtype
        or groupData.groupType
        or groupData.group_type
    )

    return string.lower(groupType)
end

---@param groupName string
---@param groupData table|nil
---@return string
local function getGroupDefinitionLabel(groupName, groupData)
    local config = type(groupData) == "table" and type(groupData._config) == "table" and groupData._config or {}
    local label = trimValue(
        config.title
        or config.name
        or config.label
        or (type(groupData) == "table" and (groupData.title or groupData.label))
    )

    if label ~= "" then
        return label
    end

    label = getRuntimeGroupTitle(groupName)
    if label ~= "" then
        return label
    end

    return formatGroupLabel(groupName)
end

---@return table
local function getVrpGroupDefinitions()
    local candidates = {}

    local function pushCandidate(candidate)
        if type(candidate) ~= "table" then
            return
        end

        if type(candidate.groups) == "table" then
            candidates[#candidates + 1] = candidate.groups
            return
        end

        candidates[#candidates + 1] = candidate
    end

    if type(module) == "function" then
        local okCfg, cfgGroups = pcall(module, "vrp", "cfg/groups")
        if okCfg then
            pushCandidate(cfgGroups)
        end
    end

    if type(vRP) == "table" then
        pushCandidate(vRP.groups)
        if type(vRP.cfg) == "table" then
            pushCandidate(vRP.cfg.groups)
        end

        if type(vRP.EXT) == "table" and type(vRP.EXT.Group) == "table" then
            pushCandidate(vRP.EXT.Group.cfg)
            pushCandidate(vRP.EXT.Group.groups)
        end
    end

    for _, candidate in ipairs(candidates) do
        for groupName, groupData in pairs(candidate) do
            if type(groupName) == "string"
                and type(groupData) == "table"
                and (type(groupData._config) == "table" or getGroupDefinitionType(groupData) ~= "") then
                return candidate
            end
        end
    end

    return {}
end

---@param groupType string
---@return table
local function getTypedGroupEntries(groupType)
    local entries = {}
    local seen = {}
    local targetType = string.lower(trimValue(groupType))
    local groupDefinitions = getVrpGroupDefinitions()

    if targetType == "" or type(groupDefinitions) ~= "table" then
        return entries
    end

    for rawGroupName, groupData in pairs(groupDefinitions) do
        local groupName = trimValue(rawGroupName)
        local normalizedName = string.lower(groupName)

        if groupName ~= ""
            and not seen[normalizedName]
            and getGroupDefinitionType(groupData) == targetType then
            seen[normalizedName] = true
            local label = getGroupDefinitionLabel(groupName, groupData)

            entries[#entries + 1] = {
                name = groupName,
                label = label ~= "" and label or groupName,
                grades = {
                    { level = 0, name = "default", label = "Default", salary = 0 }
                }
            }
        end
    end

    table.sort(entries, function(a, b)
        local aLabel = string.lower(trimValue(a.label ~= "" and a.label or a.name))
        local bLabel = string.lower(trimValue(b.label ~= "" and b.label or b.name))
        if aLabel == bLabel then
            return string.lower(a.name) < string.lower(b.name)
        end
        return aLabel < bLabel
    end)

    return entries
end

---@param rawEntries table
---@return table
local function sortGroupEntries(rawEntries)
    table.sort(rawEntries, function(a, b)
        local aLabel = string.lower(trimValue(a.label ~= "" and a.label or a.name))
        local bLabel = string.lower(trimValue(b.label ~= "" and b.label or b.name))
        if aLabel == bLabel then
            return string.lower(trimValue(a.name)) < string.lower(trimValue(b.name))
        end
        return aLabel < bLabel
    end)

    return rawEntries
end

---@return table
local function getAllGroupEntries()
    local entries = {}
    local seen = {}
    local groupDefinitions = getVrpGroupDefinitions()
    local allowedTypes = getConfiguredGroupTypeMap()
    local filterByType = next(allowedTypes) ~= nil

    if type(groupDefinitions) ~= "table" then
        return entries
    end

    for rawGroupName, groupData in pairs(groupDefinitions) do
        local groupName = trimValue(rawGroupName)
        local normalizedName = string.lower(groupName)
        local groupType = getGroupDefinitionType(groupData)

        if groupName ~= "" and not seen[normalizedName] then
            if not filterByType or (groupType ~= "" and allowedTypes[groupType]) then
                seen[normalizedName] = true
                entries[#entries + 1] = {
                    name = groupName,
                    label = getGroupDefinitionLabel(groupName, groupData),
                    type = groupType ~= "" and groupType or "other",
                    grades = {
                        { level = 0, name = "default", label = "Default" }
                    }
                }
            end
        end
    end

    return sortGroupEntries(entries)
end

---@param groupName string
---@return boolean
local function isKnownGroupName(groupName)
    local targetGroup = string.lower(trimValue(groupName))
    if targetGroup == "" then
        return false
    end

    local groupDefinitions = getVrpGroupDefinitions()
    if type(groupDefinitions) ~= "table" or next(groupDefinitions) == nil then
        return true
    end

    for rawGroupName in pairs(groupDefinitions) do
        if string.lower(trimValue(rawGroupName)) == targetGroup then
            return true
        end
    end

    return false
end

---@param userId number|string
---@return table
local function getPlayerGroupEntries(userId)
    if not userId then
        return {}
    end

    local assignedGroups = getUserGroupsMap(userId)
    local groupDefinitions = getVrpGroupDefinitions()
    local entries = {}

    for groupName, groupValue in pairs(assignedGroups) do
        local normalizedName = trimValue(groupName)
        if normalizedName ~= "" then
            local groupData = type(groupDefinitions) == "table" and groupDefinitions[normalizedName] or nil
            entries[#entries + 1] = {
                name = normalizedName,
                label = getGroupDefinitionLabel(normalizedName, groupData),
                type = getGroupDefinitionType(groupData) ~= "" and getGroupDefinitionType(groupData) or "other",
                grade = tonumber(groupValue) or 0
            }
        end
    end

    return sortGroupEntries(entries)
end

---@return table
local function getDatabaseJobs()
    local jobs = {}

    if not (Database and tableExists('jobs')) then
        return jobs
    end

    local okJobs, jobData = pcall(Database.fetchAll, "SELECT * FROM jobs ORDER BY name")
    if not okJobs or type(jobData) ~= "table" then
        return jobs
    end

    local hasJobGradesTable = tableExists('job_grades')

    for _, job in ipairs(jobData) do
        local jobGrades = {}
        if hasJobGradesTable and job and job.name then
            local okGrades, grades = pcall(Database.fetchAll,
                "SELECT * FROM job_grades WHERE job_name = ? ORDER BY grade", { job.name })
            if okGrades and type(grades) == "table" then
                for _, grade in ipairs(grades) do
                    jobGrades[#jobGrades + 1] = {
                        level = tonumber(grade.grade),
                        name = grade.name,
                        label = grade.label,
                        salary = tonumber(grade.salary) or 0
                    }
                end
            end
        end

        jobs[#jobs + 1] = {
            name = job.name,
            label = job.label or job.name,
            grades = jobGrades
        }
    end

    return jobs
end

local function safeNumericVrpCall(fn, args)
    if type(fn) ~= "function" then
        return 0
    end

    local ok, value = pcall(fn, args)
    if not ok then
        return 0
    end

    return tonumber(value) or 0
end

---@param target number|string
---@param moneyType string
---@param isOffline boolean
---@return number|nil
local function getOxMoneyAmount(target, moneyType, isOffline)
    local itemName = getOxMoneyItemName(moneyType)
    if itemName == "" or not Bridge.GetInventoryItemCount then
        return nil
    end

    return tonumber(Bridge.GetInventoryItemCount(target, itemName, isOffline)) or 0
end

---@param target number|string
---@param moneyType string
---@param amount number
---@param isOffline boolean
---@return boolean
local function addOxMoneyAmount(target, moneyType, amount, isOffline)
    local itemName = getOxMoneyItemName(moneyType)
    if itemName == "" or not Bridge.AddInventoryItem then
        return false
    end

    return Bridge.AddInventoryItem(target, itemName, amount, nil, isOffline)
end

---@param target number|string
---@param moneyType string
---@param amount number
---@param isOffline boolean
---@return boolean
local function removeOxMoneyAmount(target, moneyType, amount, isOffline)
    local itemName = getOxMoneyItemName(moneyType)
    if itemName == "" or not Bridge.RemoveInventoryItem then
        return false
    end

    return Bridge.RemoveInventoryItem(target, itemName, amount, nil, isOffline)
end

local function getMoneySnapshot(playerId, userId)
    local cash = getOxMoneyAmount(playerId, "cash", false)
    if cash == nil then
        cash = safeNumericVrpCall(vRP and vRP.getMoney, { userId })
    end

    local bank = safeNumericVrpCall(vRP and vRP.getBankMoney, { userId })
    local dirty = getOxMoneyAmount(playerId, "crypto", false)

    if dirty == nil then
        dirty = 0
    end

    if dirty == 0 and (Config and Config.InventorySystem or 'vrp') == 'vrp' and vRP and vRP.getInventoryItemAmount then
        dirty = safeNumericVrpCall(vRP.getInventoryItemAmount, { userId, "dirty_money" })
        if dirty == 0 then
            dirty = safeNumericVrpCall(vRP.getInventoryItemAmount, { userId, "black_money" })
        end
    end

    return cash, bank, dirty
end

local function getOfflineBankMoney(userId)
    local cash = 0
    local bank = 0

    if userId and Database and tableExists("vrp_user_moneys") then
        local moneyRow = Database.fetchSingle("SELECT wallet, bank FROM vrp_user_moneys WHERE user_id = ? LIMIT 1",
            { userId })
        if type(moneyRow) == "table" then
            cash = tonumber(moneyRow.wallet or moneyRow.money) or 0
            bank = tonumber(moneyRow.bank) or 0
        end
    end

    if (cash == 0 and bank == 0)
        and userId
        and Database
        and tableExists("vrp_user_data")
        and columnExists("vrp_user_data", "user_id")
        and columnExists("vrp_user_data", "dkey")
        and columnExists("vrp_user_data", "dvalue") then
        local rows = Database.fetchAll(
            "SELECT dvalue FROM vrp_user_data WHERE user_id = ? AND dkey IN (?, ?) LIMIT 2",
            { userId, "vRP:datatable", "Datatable" }
        ) or {}

        for i = 1, #rows do
            local payload = rows[i] and rows[i].dvalue or nil
            if type(payload) == "string" and payload ~= "" then
                local ok, decoded = pcall(json.decode, payload)
                if ok and type(decoded) == "table" then
                    cash = tonumber(decoded.wallet or cash) or cash
                    bank = tonumber(decoded.bank or bank) or bank
                    break
                end
            end
        end
    end

    return cash, bank
end

local function getOfflineMoneySnapshot(row, userId)
    if type(row) ~= "table" and not userId then
        return 0, 0, 0
    end

    local cash, bank = getOfflineBankMoney(userId)
    if cash == 0 then
        cash = tonumber(type(row) == "table" and (row.money or row.cash or row.wallet) or 0) or 0
    end
    if bank == 0 then
        bank = tonumber(type(row) == "table" and (row.bank or row.bank_money) or 0) or 0
    end

    local dirty = tonumber(type(row) == "table" and (row.dirty_money or row.black_money) or 0) or 0
    local cashItemAmount = getOxMoneyAmount(userId, "cash", true)
    if cashItemAmount ~= nil then
        cash = cashItemAmount
    end

    local dirtyItemAmount = getOxMoneyAmount(userId, "crypto", true)
    if dirtyItemAmount ~= nil then
        dirty = dirtyItemAmount
    end

    return cash, bank, dirty
end

local function resolvePlayDataKey(userId, identifiers, row)
    if type(identifiers) == "table" then
        for _, key in ipairs({ "license", "steam", "discord", "fivem" }) do
            local value = trimValue(identifiers[key])
            if value ~= "" then
                return value
            end
        end
    end

    if type(row) == "table" then
        for _, key in ipairs({ "license", "identifier", "steam", "steamid" }) do
            local value = trimValue(row[key])
            if value ~= "" then
                return value
            end
        end
    end

    return trimValue(userId)
end

local function buildBasePlayerData(seed, isOffline)
    local serverId = not isOffline and toServerId(seed) or nil
    return {
        id = isOffline and buildOfflineId(seed) or (serverId or seed),
        displayId = serverId and tostring(serverId) or trimValue(seed),
        name = serverId and GetPlayerName(serverId) or nil,
        identifier = nil,
        citizenid = nil,
        license = nil,
        identifiers = cloneDefaultIdentifiers(),
        ping = serverId and GetPlayerPing(serverId) or 0,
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
end

local function applyMoneyData(playerData, cash, bank, dirty)
    playerData.cash = tonumber(cash) or 0
    playerData.bank = tonumber(bank) or 0
    playerData.dirty_money = tonumber(dirty) or 0
    playerData.money.cash = playerData.cash
    playerData.money.bank = playerData.bank
    playerData.money.crypto = playerData.dirty_money
end

local function readPlayData(playDataKey)
    if playDataKey == "" then
        return {
            playtime = 0,
            last_seen = "",
            created_at = "",
            warnings = {},
            trust_score = 100,
            identifiers = {}
        }
    end

    local data = Bridge.GetSQLPlayerData(playDataKey) or {}
    data.playtime = tonumber(data.playtime) or 0
    data.last_seen = trimValue(data.last_seen)
    data.created_at = trimValue(data.created_at)
    data.name = trimValue(data.name)
    data.warnings = type(data.warnings) == "table" and data.warnings or {}
    data.identifiers = type(data.identifiers) == "table" and data.identifiers or {}
    data.trust_score = tonumber(data.trust_score) or 100
    return data
end

local function enrichWithPlayData(playerData, playData)
    if type(playData) ~= "table" then
        return
    end

    playerData.playtime = playData.playtime or 0
    playerData.last_seen = playData.last_seen ~= "" and playData.last_seen or nil
    playerData.created_at = playData.created_at ~= "" and playData.created_at or nil
    playerData.trust_score = playData.trust_score or 100
    playerData.warnings = playData.warnings or {}
    playerData.warns = #(playData.warnings or {})
    playerData.stats.warnings = playData.warnings or {}
    if playerData.created_at and Bridge.CalculateAccountAge then
        playerData.stats.accountAge = Bridge.CalculateAccountAge(playerData.created_at)
    end
    if playerData.last_seen then
        playerData.stats.lastJoined = playerData.last_seen
    end
end

local function buildOfflineListEntry(row)
    local userId = tonumber(row and row.id) or nil
    if not userId then
        return nil
    end

    local playDataKey = resolvePlayDataKey(userId, nil, row)
    local playData = readPlayData(playDataKey)
    local storedIdentifiers = type(playData.identifiers) == "table" and playData.identifiers or {}
    local identifiers = cloneDefaultIdentifiers()
    for key, value in pairs(storedIdentifiers) do
        if type(value) == "string" and identifiers[key] ~= nil then
            identifiers[key] = value
        end
    end
    if identifiers.license == "" and playDataKey ~= tostring(userId) then
        identifiers.license = playDataKey
    end

    local identity = getIdentityForUser(userId, row)
    local displayName = buildCharacterName(identity, playData.name, row, userId)
    local cash, bank, dirty = getOfflineMoneySnapshot(row, userId)
    local jobName = getUserGroupByType(userId, "job")
    if jobName == "" then
        jobName = "unemployed"
    end
    local gangName = getUserGroupByType(userId, "gang")
    if gangName == "" then
        gangName = "none"
    end

    local lastSeen = playData.last_seen
    if lastSeen == "" then
        lastSeen = trimValue(row and row.last_seen)
    end

    local createdAt = playData.created_at
    if createdAt == "" then
        createdAt = trimValue(row and row.created_at)
    end

    return {
        id = buildOfflineId(userId),
        displayId = tostring(userId),
        citizenid = tostring(userId),
        name = displayName,
        characterName = displayName,
        license = playDataKey ~= "" and playDataKey or tostring(userId),
        identifier = tostring(userId),
        identifiers = identifiers,
        online = false,
        isOnline = false,
        playtime = playData.playtime or 0,
        last_seen = lastSeen ~= "" and lastSeen or "Unknown",
        created_at = createdAt ~= "" and createdAt or "Unknown",
        ping = 0,
        health = 0,
        armor = 0,
        warnings = playData.warnings or {},
        warns = #(playData.warnings or {}),
        trust_score = playData.trust_score or 100,
        cash = cash,
        bank = bank,
        dirty_money = dirty,
        money = {
            cash = cash,
            bank = bank,
            crypto = dirty
        },
        job = {
            name = jobName,
            label = getGroupDefinitionLabel(jobName, getVrpGroupDefinitions()[jobName]),
            grade = 0,
            grade_name = ""
        },
        gang = {
            name = gangName,
            label = getGroupDefinitionLabel(gangName, getVrpGroupDefinitions()[gangName]),
            grade = 0,
            grade_name = ""
        },
        groups = getPlayerGroupEntries(userId),
        stats = {
            hunger = 100,
            thirst = 100,
            stress = 0,
            warnings = playData.warnings or {}
        }
    }
end

--- Get player data (VRP Framework).
---@param playerId number
---@param isOffline boolean Whether this is an offline lookup
---@return table
function Bridge.GetPlayerData(playerId, isOffline)
    if not playerId then
        return {}
    end

    local playerData = buildBasePlayerData(playerId, isOffline)
    local userId = getUserIdFromInput(playerId, isOffline)
    if not userId then
        return playerData
    end

    local offlineRow = nil
    if isOffline then
        offlineRow = fetchOfflineUserRow(userId)
    end

    local serverId = not isOffline and toServerId(playerId) or nil
    local identifiers = isOffline and cloneDefaultIdentifiers() or getPlayerIdentifiersMap(serverId)
    local playDataKey = resolvePlayDataKey(userId, identifiers, offlineRow)
    local playData = readPlayData(playDataKey)

    if isOffline and type(playData.identifiers) == "table" then
        for key, value in pairs(playData.identifiers) do
            if type(value) == "string" and identifiers[key] ~= nil then
                identifiers[key] = value
            end
        end
    end
    if identifiers.license == "" and playDataKey ~= tostring(userId) then
        identifiers.license = playDataKey
    end

    playerData.id = isOffline and buildOfflineId(userId) or (serverId or playerData.id)
    playerData.displayId = isOffline and tostring(userId) or tostring(serverId or playerData.id or "")
    playerData.citizenid = tostring(userId)
    playerData.identifier = tostring(userId)
    playerData.license = playDataKey ~= "" and playDataKey or tostring(userId)
    playerData.identifiers = identifiers

    local identity = getIdentityForUser(userId, offlineRow)
    local runtimeName = serverId and GetPlayerName(serverId) or nil
    local characterName = buildCharacterName(identity, runtimeName or playData.name, offlineRow, userId)
    playerData.characterName = characterName
    playerData.name = characterName

    local jobName = getUserGroupByType(userId, "job")
    if jobName == "" then
        jobName = "unemployed"
    end
    local gangName = getUserGroupByType(userId, "gang")
    if gangName == "" then
        gangName = "none"
    end
    playerData.job = {
        name = jobName,
        label = getGroupDefinitionLabel(jobName, getVrpGroupDefinitions()[jobName]),
        grade = 0,
        grade_name = ""
    }
    playerData.gang = {
        name = gangName,
        label = getGroupDefinitionLabel(gangName, getVrpGroupDefinitions()[gangName]),
        grade = 0,
        grade_name = ""
    }
    playerData.groups = getPlayerGroupEntries(userId)

    if not isOffline and serverId and DoesEntityExist(GetPlayerPed(serverId)) then
        playerData.health = GetEntityHealth(GetPlayerPed(serverId))
        playerData.armor = GetPedArmour(GetPlayerPed(serverId))
    end

    if not isOffline then
        local cash, bank, dirty = getMoneySnapshot(serverId, userId)
        applyMoneyData(playerData, cash, bank, dirty)

        if vRP.getThirst then
            playerData.stats.thirst = normalizeNeedValue(safeNumericVrpCall(vRP.getThirst, { userId }))
        end
        if vRP.getHunger then
            playerData.stats.hunger = normalizeNeedValue(safeNumericVrpCall(vRP.getHunger, { userId }))
        end
    else
        local cash, bank, dirty = getOfflineMoneySnapshot(offlineRow, userId)
        applyMoneyData(playerData, cash, bank, dirty)
    end

    enrichWithPlayData(playerData, playData)
    return playerData
end

--- Get online players (VRP Framework).
---@return table
function Bridge.GetOnlinePlayers()
    local players = {}

    for _, rawPlayerId in ipairs(GetPlayers()) do
        local serverId = tonumber(rawPlayerId)
        if serverId then
            local ok, playerData = pcall(Bridge.GetPlayerData, serverId, false)
            if ok and type(playerData) == "table" and playerData.citizenid then
                local playData = readPlayData(trimValue(playerData.license) ~= "" and tostring(playerData.license) or
                    tostring(playerData.citizenid))
                local jobName = playerData.job
                if type(jobName) == "table" then
                    jobName = jobName.name
                end
                jobName = trimValue(jobName)
                if jobName == "" then
                    jobName = "unemployed"
                end

                local displayName = trimValue(playerData.characterName)
                if displayName == "" then
                    displayName = trimValue(playerData.name)
                end
                if displayName == "" then
                    displayName = GetPlayerName(serverId) or tostring(serverId)
                end

                table.insert(players, {
                    id = serverId,
                    displayId = tostring(serverId),
                    name = displayName,
                    characterName = displayName,
                    citizenid = tostring(playerData.citizenid),
                    license = trimValue(playerData.license) ~= "" and tostring(playerData.license) or
                        tostring(playerData.citizenid),
                    identifier = tostring(playerData.citizenid),
                    identifiers = playerData.identifiers or cloneDefaultIdentifiers(),
                    job = jobName,
                    health = tonumber(playerData.health) or 100,
                    armor = tonumber(playerData.armor) or 0,
                    ping = tonumber(playerData.ping) or 0,
                    isOnline = true,
                    playtime = playData.playtime or 0,
                    last_seen = playData.last_seen ~= "" and playData.last_seen or os.date('%Y-%m-%d %H:%M:%S'),
                    created_at = playData.created_at ~= "" and playData.created_at or os.date('%Y-%m-%d %H:%M:%S'),
                    warnings = playData.warnings or {},
                    warns = #(playData.warnings or {}),
                    trust_score = playData.trust_score or 100,
                    cash = tonumber(playerData.cash) or 0,
                    bank = tonumber(playerData.bank) or 0,
                    dirty_money = tonumber(playerData.dirty_money) or 0,
                    money = playerData.money or {
                        cash = tonumber(playerData.cash) or 0,
                        bank = tonumber(playerData.bank) or 0,
                        crypto = tonumber(playerData.dirty_money) or 0
                    },
                    stats = playerData.stats or {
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

local function fetchOfflineRows(query, params)
    if not Database or not tableExists('vrp_users') then
        return {}
    end

    local rows = Database.fetchAll(query, params or {})
    return type(rows) == "table" and rows or {}
end

--- Get offline players using a search string (VRP Framework).
---@param search string
---@return table
function Bridge.GetOfflinePlayers(search)
    local searchTerm = trimValue(search)
    if searchTerm == "" then
        return {}
    end

    local conditions = {}
    local params = {}
    local likeTerm = "%" .. string.lower(searchTerm) .. "%"

    conditions[#conditions + 1] = "CAST(id AS CHAR) LIKE ?"
    params[#params + 1] = "%" .. searchTerm .. "%"

    if columnExists('vrp_users', 'name') then
        conditions[#conditions + 1] = "LOWER(name) LIKE ?"
        params[#params + 1] = likeTerm
    end
    if columnExists('vrp_users', 'firstname') then
        conditions[#conditions + 1] = "LOWER(firstname) LIKE ?"
        params[#params + 1] = likeTerm
    end
    if columnExists('vrp_users', 'lastname') then
        conditions[#conditions + 1] = "LOWER(lastname) LIKE ?"
        params[#params + 1] = likeTerm
    end
    if columnExists('vrp_users', 'firstname') or columnExists('vrp_users', 'lastname') or columnExists('vrp_users', 'name') then
        local parts = {}
        if columnExists('vrp_users', 'firstname') then parts[#parts + 1] = "COALESCE(firstname, '')" end
        if columnExists('vrp_users', 'name') then parts[#parts + 1] = "COALESCE(name, '')" end
        if columnExists('vrp_users', 'lastname') then parts[#parts + 1] = "COALESCE(lastname, '')" end
        if #parts > 0 then
            conditions[#conditions + 1] = "LOWER(CONCAT(" .. table.concat(parts, ", ' ', ") .. ")) LIKE ?"
            params[#params + 1] = likeTerm
        end
    end

    local query = "SELECT * FROM vrp_users"
    if #conditions > 0 then
        query = query .. " WHERE " .. table.concat(conditions, " OR ")
    end
    query = query .. " ORDER BY id DESC LIMIT 50"

    local players = {}
    local rows = fetchOfflineRows(query, params)
    for _, row in ipairs(rows) do
        local entry = buildOfflineListEntry(row)
        if entry then
            players[#players + 1] = entry
        end
    end

    return players
end

--- Get limited offline players (VRP Framework).
---@param limit number
---@return table
function Bridge.GetLimitedOfflinePlayers(limit)
    limit = tonumber(limit) or 10
    if limit < 1 then
        limit = 10
    end

    local players = {}
    local orderBy = columnExists('vrp_users', 'last_seen') and 'last_seen DESC' or 'id DESC'
    local rows = fetchOfflineRows("SELECT * FROM vrp_users ORDER BY " .. orderBy .. " LIMIT ?", { limit })

    for _, row in ipairs(rows) do
        local entry = buildOfflineListEntry(row)
        if entry then
            players[#players + 1] = entry
        end
    end

    return players
end

--- Give money to a player (VRP Framework).
---@param playerId number
---@param amount number
---@param moneyType string
---@return boolean, string|nil
function Bridge.GiveMoney(playerId, amount, moneyType)
    local parsedAmount = tonumber(amount) or 0
    local normalizedType = normalizeMoneyType(moneyType)
    if not playerId or parsedAmount <= 0 then
        return false, "Invalid parameters"
    end
    if not vRP then
        return false, "vRP not available"
    end

    local userId = getUserIdFromInput(playerId, false)
    if not userId then
        return false, "User not found"
    end

    if (normalizedType == "cash" or normalizedType == "crypto") and getOxMoneyItemName(normalizedType) ~= "" then
        local added = addOxMoneyAmount(playerId, normalizedType, parsedAmount, false)
        return added, added and nil or "Failed to add configured money item"
    end

    if normalizedType == "cash" and type(vRP.giveMoney) == "function" then
        local ok = pcall(vRP.giveMoney, { userId, parsedAmount })
        return ok, ok and nil or "Failed to give wallet money"
    end

    if normalizedType == "bank" and type(vRP.giveBankMoney) == "function" then
        local ok = pcall(vRP.giveBankMoney, { userId, parsedAmount })
        return ok, ok and nil or "Failed to give bank money"
    end

    return false, "Unsupported money type"
end

--- Get player's money (VRP Framework).
---@param playerId number
---@param moneyType string
---@return number
function Bridge.GetMoney(playerId, moneyType)
    local normalizedType = normalizeMoneyType(moneyType)
    if not vRP then return 0 end

    local itemMoney = getOxMoneyAmount(playerId, normalizedType, false)
    if itemMoney ~= nil then
        return itemMoney
    end

    local userId = getUserIdFromInput(playerId, false)
    if not userId then return 0 end

    if normalizedType == 'cash' then
        return tonumber(vRP.getMoney({ userId })) or 0
    elseif normalizedType == 'bank' then
        return tonumber(vRP.getBankMoney({ userId })) or 0
    end
    return 0
end

--- Set player's money (VRP Framework).
---@param playerId number
---@param moneyType string
---@param amount number
---@return boolean, string|nil
function Bridge.SetMoney(playerId, moneyType, amount)
    local normalizedType = normalizeMoneyType(moneyType)
    local targetAmount = tonumber(amount)
    if not vRP then return false, 'vRP not available' end
    local userId = getUserIdFromInput(playerId, false)
    if not userId then return false, 'User not found' end
    if not targetAmount or targetAmount < 0 then
        return false, 'Invalid amount'
    end

    local itemName = getOxMoneyItemName(normalizedType)
    if itemName ~= '' then
        local current = Bridge.GetMoney(playerId, normalizedType)
        local diff = targetAmount - current

        if diff > 0 then
            local added = addOxMoneyAmount(playerId, normalizedType, diff, false)
            return added, added and nil or 'Failed to add configured money item'
        elseif diff < 0 then
            local removed = removeOxMoneyAmount(playerId, normalizedType, math.abs(diff), false)
            return removed, removed and nil or 'Failed to remove configured money item'
        end

        return true
    end

    if normalizedType == 'cash' then
        local current = tonumber(vRP.getMoney({ userId })) or 0
        local diff = targetAmount - current
        if diff > 0 then
            vRP.giveMoney({ userId, diff })
        elseif diff < 0 then
            vRP.tryPayment({ userId, math.abs(diff) })
        end
        return true
    elseif normalizedType == 'bank' then
        local current = tonumber(vRP.getBankMoney({ userId })) or 0
        local diff = targetAmount - current
        if diff > 0 then
            vRP.giveBankMoney({ userId, diff })
        elseif diff < 0 then
            vRP.setBankMoney({ userId, current + diff })
        end
        return true
    end
    return false, 'Unsupported money type'
end

---@param userId number|string
---@param key string
---@param amount number
---@param mode string
---@return boolean
local function updateOfflineDatatableMoney(userId, key, amount, mode)
    if not Database
        or not tableExists("vrp_user_data")
        or not columnExists("vrp_user_data", "user_id")
        or not columnExists("vrp_user_data", "dkey")
        or not columnExists("vrp_user_data", "dvalue") then
        return false
    end

    local rows = Database.fetchAll(
        "SELECT dkey, dvalue FROM vrp_user_data WHERE user_id = ? AND dkey IN (?, ?)",
        { userId, "vRP:datatable", "Datatable" }
    ) or {}

    for i = 1, #rows do
        local row = rows[i]
        local ok, payload = pcall(json.decode, row and row.dvalue or nil)
        if ok and type(payload) == "table" then
            if mode == "set" then
                payload[key] = tonumber(amount) or 0
            else
                payload[key] = (tonumber(payload[key]) or 0) + (tonumber(amount) or 0)
            end

            Database.execute(
                "UPDATE vrp_user_data SET dvalue = ? WHERE user_id = ? AND dkey = ?",
                { json.encode(payload), userId, row.dkey }
            )
            return true
        end
    end

    return false
end

---@param target number|string
---@return table
function Bridge.GetOfflinePlayerMoney(target)
    local userId = getUserIdFromInput(target, true)
    if not userId then
        return { cash = 0, bank = 0, crypto = 0 }
    end

    local offlineRow = fetchOfflineUserRow(userId)
    local cash, bank, dirty = getOfflineMoneySnapshot(offlineRow, userId)
    return {
        cash = cash,
        bank = bank,
        crypto = dirty
    }
end

---@param target number|string
---@param moneyType string
---@param amount number
---@return boolean, string|nil
function Bridge.AddOfflinePlayerMoney(target, moneyType, amount)
    local userId = getUserIdFromInput(target, true)
    local parsedAmount = tonumber(amount) or 0
    local normalizedType = normalizeMoneyType(moneyType)
    if not userId or parsedAmount <= 0 then
        return false, "Invalid parameters"
    end

    if (normalizedType == "cash" or normalizedType == "crypto") and getOxMoneyItemName(normalizedType) ~= "" then
        local added = addOxMoneyAmount(tostring(userId), normalizedType, parsedAmount, true)
        return added, added and nil or "Failed to add configured money item"
    end

    if normalizedType == "bank" or normalizedType == "cash" then
        local walletDelta = normalizedType == "cash" and parsedAmount or 0
        local bankDelta = normalizedType == "bank" and parsedAmount or 0

        if Database and tableExists("vrp_user_moneys") then
            local wroteMoneyTable = Database.execute([[
                INSERT INTO vrp_user_moneys (user_id, wallet, bank)
                VALUES (?, ?, ?)
                ON DUPLICATE KEY UPDATE wallet = wallet + VALUES(wallet), bank = bank + VALUES(bank)
            ]], { userId, walletDelta, bankDelta })

            if wroteMoneyTable ~= false then
                return true
            end
        end

        local updatedDatatable = updateOfflineDatatableMoney(
            userId,
            normalizedType == "bank" and "bank" or "wallet",
            parsedAmount,
            "add"
        )
        if updatedDatatable then
            return true
        end

        return false, "Offline vRP money update is unavailable for this server schema"
    end

    return false, "Unsupported money type"
end

--- Set a player's job (VRP Framework).
---@param playerId number
---@param jobName string
---@param grade number|string
---@return boolean
function Bridge.SetJob(playerId, jobName, grade)
    if not playerId or not vRP then return false end
    local userId = getUserIdFromInput(playerId, false)
    if not userId then return false end

    local targetGroup = trimValue(jobName)
    if vRP.removeUserGroup then
        local currentGroup = getUserGroupByType(userId, "job")
        if currentGroup ~= "" and currentGroup ~= targetGroup then
            pcall(vRP.removeUserGroup, { userId, currentGroup })
        end
    end

    if targetGroup == "" then
        return true
    end

    if vRP.addUserGroup then
        local ok = pcall(vRP.addUserGroup, { userId, targetGroup })
        return ok
    end

    return false
end

--- Set a player's gang (VRP Framework).
---@param playerId number
---@param gangName string
---@param grade number|string
---@return boolean
function Bridge.SetGang(playerId, gangName, grade)
    if not playerId or not vRP then return false end
    local userId = getUserIdFromInput(playerId, false)
    if not userId then return false end

    local targetGroup = trimValue(gangName)
    if vRP.removeUserGroup then
        local currentGroup = getUserGroupByType(userId, "gang")
        if currentGroup ~= "" and currentGroup ~= targetGroup then
            pcall(vRP.removeUserGroup, { userId, currentGroup })
        end
    end

    if targetGroup == "" then
        return true
    end

    if vRP.addUserGroup then
        local ok = pcall(vRP.addUserGroup, { userId, targetGroup })
        return ok
    end

    return false
end

--- Get all available jobs (VRP Framework).
---@return table
function Bridge.GetJobs()
    local typedJobs = getTypedGroupEntries("job")
    if #typedJobs > 0 then
        return typedJobs
    end

    return getDatabaseJobs()
end

--- Get all available gangs (VRP Framework).
---@return table
function Bridge.GetGangs()
    local gangs = getTypedGroupEntries("gang")
    if #gangs > 0 then
        return gangs
    end

    gangs = {}
    local commonGangs = {
        { name = "ballas",   label = "Ballas" },
        { name = "vagos",    label = "Vagos" },
        { name = "families", label = "Families" },
        { name = "mafia",    label = "Mafia" },
        { name = "cartel",   label = "Cartel" }
    }

    for _, gang in ipairs(commonGangs) do
        table.insert(gangs, {
            name = gang.name,
            label = gang.label,
            grades = {
                { level = 0, name = "Recruit",    label = "Recruit" },
                { level = 1, name = "Member",     label = "Member" },
                { level = 2, name = "Lieutenant", label = "Lieutenant" },
                { level = 3, name = "Boss",       label = "Boss" }
            }
        })
    end
    return gangs
end

---@return table
function Bridge.GetGroups()
    return getAllGroupEntries()
end

---@param playerId number|string
---@param isOffline boolean
---@return table
function Bridge.GetPlayerGroups(playerId, isOffline)
    local userId = getUserIdFromInput(playerId, isOffline)
    if not userId then
        return {}
    end

    return getPlayerGroupEntries(userId)
end

---@param playerId number|string
---@param groupName string
---@param isOffline boolean
---@return boolean, string|nil
function Bridge.AddGroup(playerId, groupName, isOffline)
    if not vRP then
        return false, "vRP not available"
    end

    local userId = getUserIdFromInput(playerId, isOffline)
    local targetGroup = trimValue(groupName)
    if not userId or targetGroup == "" then
        return false, "Invalid parameters"
    end
    if not isKnownGroupName(targetGroup) then
        return false, "Unknown vRP group"
    end

    local assignedGroups = getUserGroupsMap(userId)
    if assignedGroups[targetGroup] then
        return true
    end
    if type(vRP.addUserGroup) ~= "function" then
        return false, "vRP.addUserGroup is unavailable"
    end

    local ok = pcall(vRP.addUserGroup, { userId, targetGroup })
    return ok, ok and nil or "Failed to add vRP group"
end

---@param playerId number|string
---@param groupName string
---@param isOffline boolean
---@return boolean, string|nil
function Bridge.RemoveGroup(playerId, groupName, isOffline)
    if not vRP then
        return false, "vRP not available"
    end

    local userId = getUserIdFromInput(playerId, isOffline)
    local targetGroup = trimValue(groupName)
    if not userId or targetGroup == "" then
        return false, "Invalid parameters"
    end

    local assignedGroups = getUserGroupsMap(userId)
    if not assignedGroups[targetGroup] then
        return true
    end
    if type(vRP.removeUserGroup) ~= "function" then
        return false, "vRP.removeUserGroup is unavailable"
    end

    local ok = pcall(vRP.removeUserGroup, { userId, targetGroup })
    return ok, ok and nil or "Failed to remove vRP group"
end
