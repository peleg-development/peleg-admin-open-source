local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or
    (Config and Config.Framework) or ''
if activeFramework ~= 'esx' then
    return
end

-- Framework detection - only load if ESX framework is detected
if GetResourceState('es_extended') ~= 'started' then
    return
end

local function trimValue(value)
    if type(value) ~= 'string' then
        return ''
    end

    return value:gsub("^%s+", ""):gsub("%s+$", "")
end

local function normalizeGroupKey(value)
    return trimValue(value):lower():gsub("[%s%-%_]", "")
end

local function getEsxSharedObject()
    if Bridge and Bridge.GetEsxSharedObject then
        local sharedObject = Bridge.GetEsxSharedObject()
        if sharedObject then
            return sharedObject
        end
    end

    local okExport, exportObject = pcall(function()
        return exports['es_extended']:getSharedObject()
    end)

    if okExport and exportObject then
        return exportObject
    end

    local eventObject = nil
    local okEvent = pcall(function()
        TriggerEvent('esx:getSharedObject', function(sharedObject)
            eventObject = sharedObject
        end)
    end)

    if okEvent and eventObject then
        return eventObject
    end

    if type(_G.ESX) == 'table' then
        return _G.ESX
    end

    return nil
end

---@param interface table
---@param methodName string
---@param ... any
---@return boolean, any
local function callEsxInterfaceMethod(interface, methodName, ...)
    local method = type(interface) == 'table' and interface[methodName] or nil
    if type(method) ~= 'function' then
        return false, nil
    end

    local ok, result = pcall(method, ...)
    if ok then
        return true, result
    end

    return pcall(method, interface, ...)
end

---@return table[]
local function getEsxInterfaces()
    local interfaces = {}
    local seen = {}

    local function addInterface(candidate)
        if type(candidate) ~= 'table' or seen[candidate] then
            return
        end

        seen[candidate] = true
        interfaces[#interfaces + 1] = candidate
    end

    addInterface(getEsxSharedObject())
    addInterface(rawget(_G, 'ESX'))

    return interfaces
end

---@param interface table
---@param numericPlayerId number
---@return table|nil
local function resolveXPlayerFromInterface(interface, numericPlayerId)
    if type(interface) ~= 'table' or not numericPlayerId then
        return nil
    end

    if type(interface.GetPlayerFromId) == 'function' then
        local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromId', numericPlayerId)
        if okPlayer and xPlayer then
            return xPlayer
        end
    end

    if type(interface.GetPlayers) == 'function' then
        local okEntries, entries = callEsxInterfaceMethod(interface, 'GetPlayers')
        if okEntries and type(entries) == 'table' then
            local directEntry = entries[numericPlayerId]
            if type(directEntry) == 'table' then
                return directEntry
            end

            if directEntry ~= nil and type(interface.GetPlayerFromId) == 'function' then
                local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromId', numericPlayerId)
                if okPlayer and xPlayer then
                    return xPlayer
                end
            end

            for key, entry in pairs(entries) do
                local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or
                    key)
                if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                    return entry
                end

                if entrySource and entrySource == numericPlayerId and type(entry) ~= 'table' and type(interface.GetPlayerFromId) == 'function' then
                    local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromId', numericPlayerId)
                    if okPlayer and xPlayer then
                        return xPlayer
                    end
                end
            end
        end
    end

    if type(interface.GetExtendedPlayers) == 'function' then
        local okEntries, entries = callEsxInterfaceMethod(interface, 'GetExtendedPlayers')
        if okEntries and type(entries) == 'table' then
            for key, entry in pairs(entries) do
                local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or
                    key)
                if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                    return entry
                end

                if entrySource and entrySource == numericPlayerId and type(entry) ~= 'table' and type(interface.GetPlayerFromId) == 'function' then
                    local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromId', numericPlayerId)
                    if okPlayer and xPlayer then
                        return xPlayer
                    end
                end
            end
        end
    end

    local playerPool = interface.Players or interface.players
    if type(playerPool) == 'table' then
        for key, entry in pairs(playerPool) do
            local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or key)
            if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                return entry
            end

            if entrySource and entrySource == numericPlayerId and type(entry) ~= 'table' and type(interface.GetPlayerFromId) == 'function' then
                local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromId', numericPlayerId)
                if okPlayer and xPlayer then
                    return xPlayer
                end
            end
        end
    end

    return nil
end

local function getXPlayer(playerId)
    if type(playerId) == 'table' then
        return playerId
    end

    local numericPlayerId = tonumber(playerId)
    if numericPlayerId then
        local sharedObject = getEsxSharedObject()
        if type(sharedObject) == 'table' and type(sharedObject.GetPlayerFromId) == 'function' then
            local okPlayer, xPlayer = callEsxInterfaceMethod(sharedObject, 'GetPlayerFromId', numericPlayerId)
            if okPlayer and xPlayer then
                return xPlayer
            end
        end

        local globalEsx = rawget(_G, 'ESX')
        if globalEsx ~= sharedObject and type(globalEsx) == 'table' and type(globalEsx.GetPlayerFromId) == 'function' then
            local okPlayer, xPlayer = callEsxInterfaceMethod(globalEsx, 'GetPlayerFromId', numericPlayerId)
            if okPlayer and xPlayer then
                return xPlayer
            end
        end

        for _, interface in ipairs(getEsxInterfaces()) do
            local xPlayer = resolveXPlayerFromInterface(interface, numericPlayerId)
            if xPlayer then
                return xPlayer
            end
        end
    end

    return nil
end

---@param players table
---@param seen table<number, boolean>
---@param value string|number|nil
---@return nil
local function appendEsxPlayerId(players, seen, value)
    local playerId = tonumber(value)
    if not playerId or playerId <= 0 or seen[playerId] then
        return
    end

    seen[playerId] = true
    players[#players + 1] = playerId
end

---@return table
local function getEsxPlayers()
    local players = {}
    local seen = {}

    for _, interface in ipairs(getEsxInterfaces()) do
        if type(interface.GetPlayers) == 'function' then
            local okPlayers, rawPlayers = callEsxInterfaceMethod(interface, 'GetPlayers')
            if okPlayers and type(rawPlayers) == 'table' then
                for key, entry in pairs(rawPlayers) do
                    if type(entry) == 'table' then
                        appendEsxPlayerId(players, seen, entry.source or entry.playerId or entry.id or key)
                    else
                        appendEsxPlayerId(players, seen, entry)
                    end
                end
            end
        end

        if type(interface.GetExtendedPlayers) == 'function' then
            local okPlayers, extendedPlayers = callEsxInterfaceMethod(interface, 'GetExtendedPlayers')
            if okPlayers and type(extendedPlayers) == 'table' then
                for key, entry in pairs(extendedPlayers) do
                    if type(entry) == 'table' then
                        appendEsxPlayerId(players, seen, entry.source or entry.playerId or entry.id or key)
                    else
                        appendEsxPlayerId(players, seen, key)
                    end
                end
            end
        end

        local playerPool = interface.Players or interface.players
        if type(playerPool) == 'table' then
            for key, entry in pairs(playerPool) do
                if type(entry) == 'table' then
                    appendEsxPlayerId(players, seen, entry.source or entry.playerId or entry.id or key)
                else
                    appendEsxPlayerId(players, seen, key)
                end
            end
        end
    end

    for _, serverId in ipairs(GetPlayers()) do
        appendEsxPlayerId(players, seen, serverId)
    end

    return players
end

local function callXPlayerMethod(xPlayer, methodName, ...)
    local method = xPlayer and xPlayer[methodName]
    if type(method) ~= 'function' then
        return false, nil
    end

    local ok, result = pcall(method, ...)
    if ok then
        return true, result
    end

    return pcall(method, xPlayer, ...)
end

local function readXPlayerJob(xPlayer)
    local tableJob = type(xPlayer) == 'table' and xPlayer.job or nil
    if type(tableJob) == 'table' then
        return tableJob
    end

    local okJob, job = callXPlayerMethod(xPlayer, 'getJob')
    if okJob and type(job) == 'table' then
        return job
    end

    return nil
end

local function readXPlayerName(xPlayer, fallbackName)
    local firstName = trimValue(type(xPlayer) == 'table' and (xPlayer.firstName or xPlayer.firstname) or '')
    local lastName = trimValue(type(xPlayer) == 'table' and (xPlayer.lastName or xPlayer.lastname) or '')

    if firstName == '' then
        local okFirstName, resolvedFirstName = callXPlayerMethod(xPlayer, 'get', 'firstName')
        if okFirstName then
            firstName = trimValue(resolvedFirstName)
        end
    end

    if lastName == '' then
        local okLastName, resolvedLastName = callXPlayerMethod(xPlayer, 'get', 'lastName')
        if okLastName then
            lastName = trimValue(resolvedLastName)
        end
    end

    local fullName = trimValue((firstName .. ' ' .. lastName):gsub("%s+", " "))
    if fullName ~= '' then
        return fullName
    end

    local okName, resolvedName = callXPlayerMethod(xPlayer, 'getName')
    if okName then
        fullName = trimValue(resolvedName)
        if fullName ~= '' then
            return fullName
        end
    end

    return trimValue(fallbackName)
end

local function getXPlayerAccount(xPlayer, accountName)
    local okAccount, account = callXPlayerMethod(xPlayer, 'getAccount', accountName)
    if okAccount and type(account) == 'table' then
        return account
    end

    local accounts = type(xPlayer) == 'table' and xPlayer.accounts or nil
    if type(accounts) == 'table' then
        local directAccount = accounts[accountName]
        if type(directAccount) == 'table' then
            return directAccount
        end

        for _, entry in pairs(accounts) do
            if type(entry) == 'table' and tostring(entry.name or entry.account or '') == accountName then
                return entry
            end
        end
    end

    return nil
end

local function getXPlayerAccountMoney(xPlayer, accountName)
    if accountName == 'cash' then
        local okMoney, money = callXPlayerMethod(xPlayer, 'getMoney')
        if okMoney then
            return tonumber(money) or 0
        end

        local cashAccount = getXPlayerAccount(xPlayer, 'money') or getXPlayerAccount(xPlayer, 'cash')
        if type(cashAccount) == 'table' then
            return tonumber(cashAccount.money or cashAccount.amount or cashAccount.balance or cashAccount.value) or 0
        end

        return tonumber(type(xPlayer) == 'table' and xPlayer.money or 0) or 0
    end

    local account = getXPlayerAccount(xPlayer, accountName)
    if not account and accountName == 'black_money' then
        account = getXPlayerAccount(xPlayer, 'dirty_money')
    end
    if type(account) == 'table' then
        return tonumber(account.money or account.amount or account.balance or account.value) or 0
    end

    return 0
end

local function giveXPlayerMoney(xPlayer, moneyType, amount)
    local parsedAmount = tonumber(amount)
    if not parsedAmount then
        return false, 'Invalid amount'
    end

    if moneyType == 'cash' then
        local currentMoney = getXPlayerAccountMoney(xPlayer, 'cash')
        local okSetMoney, setResult = callXPlayerMethod(xPlayer, 'setMoney', currentMoney + parsedAmount)
        if okSetMoney and setResult ~= false then
            return true
        end

        local okAddMoney, result = callXPlayerMethod(xPlayer, 'addMoney', parsedAmount)
        if okAddMoney and result ~= false then
            return true
        end

        return false, 'Cash update is not supported by this ESX version'
    end

    local currentAmount = getXPlayerAccountMoney(xPlayer, moneyType)
    local okSetAccount, setResult = callXPlayerMethod(xPlayer, 'setAccountMoney', moneyType, currentAmount + parsedAmount)
    if okSetAccount and setResult ~= false then
        return true
    end

    local okAddAccount, result = callXPlayerMethod(xPlayer, 'addAccountMoney', moneyType, parsedAmount)
    if okAddAccount and result ~= false then
        return true
    end

    return false, ('Account %s update is not supported by this ESX version'):format(moneyType)
end

local function removeXPlayerMoney(xPlayer, moneyType, amount)
    local parsedAmount = tonumber(amount)
    if not parsedAmount then
        return false, 'Invalid amount'
    end

    if moneyType == 'cash' then
        local okRemoveMoney, result = callXPlayerMethod(xPlayer, 'removeMoney', parsedAmount)
        if okRemoveMoney and result ~= false then
            return true
        end

        local currentMoney = getXPlayerAccountMoney(xPlayer, 'cash')
        local okSetMoney, setResult = callXPlayerMethod(xPlayer, 'setMoney', currentMoney - parsedAmount)
        if okSetMoney and setResult ~= false then
            return true
        end

        return false, 'Cash update is not supported by this ESX version'
    end

    local okRemoveAccount, result = callXPlayerMethod(xPlayer, 'removeAccountMoney', moneyType, parsedAmount)
    if okRemoveAccount and result ~= false then
        return true
    end

    local currentAmount = getXPlayerAccountMoney(xPlayer, moneyType)
    local okSetAccount, setResult = callXPlayerMethod(xPlayer, 'setAccountMoney', moneyType, currentAmount - parsedAmount)
    if okSetAccount and setResult ~= false then
        return true
    end

    return false, ('Account %s update is not supported by this ESX version'):format(moneyType)
end

local function getEsxGroupOptions()
    local configuredOptions = Config and Config.FrameworkGroupOptions and Config.FrameworkGroupOptions.esx or nil
    if type(configuredOptions) == 'table' and #configuredOptions > 0 then
        return configuredOptions
    end

    return { 'superadmin', 'admin', 'mod', 'user' }
end

local function matchEsxGroupOption(value)
    local rawValue = trimValue(value)
    if rawValue == '' then
        return nil
    end

    local normalizedValue = normalizeGroupKey(rawValue)
    for _, option in ipairs(getEsxGroupOptions()) do
        local trimmedOption = trimValue(option)
        if trimmedOption ~= '' and normalizeGroupKey(trimmedOption) == normalizedValue then
            return trimmedOption
        end
    end

    return nil
end

local function normalizeEsxGroup(value)
    local rawValue = trimValue(value)
    if rawValue == '' then
        return ''
    end

    local matchingOption = matchEsxGroupOption(rawValue)
    if matchingOption then
        return matchingOption
    end

    local aliases = {
        owner = 'superadmin',
        god = 'superadmin',
        superadmin = 'superadmin',
        admin = 'admin',
        administrator = 'admin',
        mod = 'mod',
        moderator = 'mod',
        helper = 'mod',
        user = 'user'
    }

    local alias = aliases[normalizeGroupKey(rawValue)]
    if alias then
        return matchEsxGroupOption(alias) or alias
    end

    return rawValue
end

local function getXPlayerIdentifier(xPlayer)
    local identifier = trimValue(type(xPlayer) == 'table' and xPlayer.identifier or '')
    if identifier ~= '' then
        return identifier
    end

    local okIdentifier, resolvedIdentifier = callXPlayerMethod(xPlayer, 'getIdentifier')
    if okIdentifier then
        identifier = trimValue(resolvedIdentifier)
        if identifier ~= '' then
            return identifier
        end
    end

    return ''
end

---@param value any
---@return string
local function normalizeEsxPlayerLookup(value)
    local normalizedValue = trimValue(tostring(value or '')):lower()
    if normalizedValue == '' then
        return ''
    end

    normalizedValue = normalizedValue:gsub("^license:", "")
    normalizedValue = normalizedValue:gsub("^char%d+:", "")
    return normalizedValue
end

---@param left any
---@param right any
---@return boolean
local function matchesEsxPlayerLookup(left, right)
    local leftLookup = normalizeEsxPlayerLookup(left)
    local rightLookup = normalizeEsxPlayerLookup(right)
    return leftLookup ~= '' and leftLookup == rightLookup
end

---@param xPlayer table
---@return number|nil
local function getXPlayerSource(xPlayer)
    local sourceValue = tonumber(type(xPlayer) == 'table' and (xPlayer.source or xPlayer.playerId or xPlayer.id) or nil)
    if sourceValue and sourceValue > 0 then
        return sourceValue
    end

    local okSource, resolvedSource = callXPlayerMethod(xPlayer, 'get', 'source')
    sourceValue = tonumber(resolvedSource)
    if okSource and sourceValue and sourceValue > 0 then
        return sourceValue
    end

    return nil
end

---@param identifier string
---@return table|nil
local function resolveXPlayerFromIdentifier(identifier)
    local trimmedIdentifier = trimValue(identifier)
    local normalizedLookup = normalizeEsxPlayerLookup(trimmedIdentifier)
    if normalizedLookup == '' then
        return nil
    end

    for _, interface in ipairs(getEsxInterfaces()) do
        if type(interface.GetPlayerFromIdentifier) == 'function' then
            local okPlayer, xPlayer = callEsxInterfaceMethod(interface, 'GetPlayerFromIdentifier', trimmedIdentifier)
            if okPlayer and xPlayer then
                return xPlayer
            end
        end

        if type(interface.GetExtendedPlayers) == 'function' then
            local okEntries, entries = callEsxInterfaceMethod(interface, 'GetExtendedPlayers')
            if okEntries and type(entries) == 'table' then
                for _, entry in pairs(entries) do
                    if type(entry) == 'table' and matchesEsxPlayerLookup(getXPlayerIdentifier(entry), normalizedLookup) then
                        return entry
                    end
                end
            end
        end

        local playerPool = interface.Players or interface.players
        if type(playerPool) == 'table' then
            for _, entry in pairs(playerPool) do
                if type(entry) == 'table' and matchesEsxPlayerLookup(getXPlayerIdentifier(entry), normalizedLookup) then
                    return entry
                end
            end
        end
    end

    return nil
end

---@param numericPlayerId number|nil
---@return table|nil
local function resolveXPlayerFromRuntimeIdentifiers(numericPlayerId)
    if not numericPlayerId or numericPlayerId <= 0 or not GetPlayerName(numericPlayerId) then
        return nil
    end

    local identifiers = GetPlayerIdentifiers(numericPlayerId) or {}
    for _, identifier in ipairs(identifiers) do
        local xPlayer = resolveXPlayerFromIdentifier(identifier)
        if xPlayer then
            return xPlayer
        end
    end

    return nil
end

do
    local resolveXPlayerBySource = getXPlayer

    getXPlayer = function(playerId)
        local xPlayer = resolveXPlayerBySource(playerId)
        if xPlayer then
            return xPlayer
        end

        local numericPlayerId = tonumber(playerId)
        if numericPlayerId then
            xPlayer = resolveXPlayerFromRuntimeIdentifiers(numericPlayerId)
            if xPlayer then
                return xPlayer
            end
        end

        if type(playerId) == 'string' then
            return resolveXPlayerFromIdentifier(playerId)
        end

        return nil
    end
end

local function readXPlayerGroup(xPlayer)
    local okGroup, group = callXPlayerMethod(xPlayer, 'getGroup')
    if okGroup then
        local normalizedGroup = normalizeEsxGroup(group)
        if normalizedGroup ~= '' then
            return normalizedGroup
        end
    end

    local fieldGroup = normalizeEsxGroup(type(xPlayer) == 'table' and xPlayer.group or '')
    if fieldGroup ~= '' then
        return fieldGroup
    end

    local okStateGroup, stateGroup = callXPlayerMethod(xPlayer, 'get', 'group')
    if okStateGroup then
        local normalizedStateGroup = normalizeEsxGroup(stateGroup)
        if normalizedStateGroup ~= '' then
            return normalizedStateGroup
        end
    end

    return ''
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

local function persistEsxGroup(xPlayer, targetGroup)
    local identifier = getXPlayerIdentifier(xPlayer)
    if identifier == '' then
        return false
    end

    if not tableExists('users') or not columnExists('users', 'identifier') or not columnExists('users', 'group') then
        return false
    end

    Database.execute("UPDATE users SET `group` = ? WHERE identifier = ?", { targetGroup, identifier })
    return true
end

local function getStoredEsxGroup(identifier)
    local trimmedIdentifier = trimValue(identifier)
    if trimmedIdentifier == '' then
        return ''
    end

    if not tableExists('users') or not columnExists('users', 'identifier') or not columnExists('users', 'group') then
        return ''
    end

    local row = Database.fetchSingle("SELECT `group` as framework_group FROM users WHERE identifier = ? LIMIT 1",
        { trimmedIdentifier })
    return normalizeEsxGroup(row and row.framework_group or '')
end

local function buildEsxFrameworkGroups(groupName)
    local normalizedGroup = normalizeEsxGroup(groupName)
    if normalizedGroup == '' then
        return {}
    end

    return {
        {
            name = normalizedGroup,
            label = normalizedGroup,
            type = 'framework'
        }
    }
end

local function updateEsxStateBag(playerId, targetGroup)
    if type(Player) ~= 'function' then
        return false
    end

    local playerHandle = Player(playerId)
    if not playerHandle or not playerHandle.state or type(playerHandle.state.set) ~= 'function' then
        return false
    end

    local ok = pcall(playerHandle.state.set, playerHandle.state, 'group', targetGroup, true)
    return ok
end

--- Check if a player is admin (ESX Framework).
---@param playerId number
---@return boolean
function Bridge.IsPlayerAdmin(playerId)
    if not playerId then return false end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return false end
    local playerGroup = readXPlayerGroup(xPlayer)
    local adminGroups = { 'superadmin', 'admin', 'mod', 'owner', 'god' }
    return Utils.TableContainsValue(adminGroups, playerGroup)
end

--- Check if a player has a specific permission (ESX Framework).
---@param playerId number
---@param permission string
---@return boolean
function Bridge.HasPermission(playerId, permission)
    if not playerId or not permission then return false end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return false end
    local playerGroup = readXPlayerGroup(xPlayer)
    if playerGroup == 'superadmin' or playerGroup == 'owner' or playerGroup == 'god' then return true end
    local permGroup = Config.PermissionGroups[playerGroup]
    if not permGroup then return false end
    if Utils.TableContainsValue(permGroup.permissions, '*') then return true end
    return Utils.TableContainsValue(permGroup.permissions, permission)
end

---@param playerId number
---@return string
function Bridge.GetFrameworkRoleIdentity(playerId)
    local xPlayer = getXPlayer(playerId)
    return xPlayer and getXPlayerIdentifier(xPlayer) or nil
end

function Bridge.GetFrameworkPermissionGroup(playerId)
    if not playerId then return '' end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return '' end

    return readXPlayerGroup(xPlayer)
end

---@param playerId number
---@param frameworkGroup string
---@return boolean
function Bridge.SetFrameworkPermissionGroup(playerId, frameworkGroup)
    if not playerId then return false end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return false end

    local targetGroup = normalizeEsxGroup(frameworkGroup)
    if targetGroup == '' then
        return true
    end

    if readXPlayerGroup(xPlayer) == targetGroup then
        updateEsxStateBag(playerId, targetGroup)
        persistEsxGroup(xPlayer, targetGroup)
        return true
    end

    local runtimeUpdated = false

    local okSetGroup, setGroupResult = callXPlayerMethod(xPlayer, 'setGroup', targetGroup)
    if okSetGroup and setGroupResult ~= false then
        runtimeUpdated = true
    end

    if not runtimeUpdated then
        local okSetValue, setValueResult = callXPlayerMethod(xPlayer, 'set', 'group', targetGroup)
        if okSetValue and setValueResult ~= false then
            runtimeUpdated = true
        end
    end

    if type(xPlayer) == 'table' then
        xPlayer.group = targetGroup
    end

    local stateUpdated = updateEsxStateBag(playerId, targetGroup)
    local persisted = persistEsxGroup(xPlayer, targetGroup)
    local appliedGroup = readXPlayerGroup(xPlayer)

    return appliedGroup == targetGroup or runtimeUpdated or stateUpdated or persisted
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

local function getAccountsOwnerColumn()
    if columnExists('user_accounts', 'identifier') then
        return 'identifier'
    end
    if columnExists('user_accounts', 'owner') then
        return 'owner'
    end
    return nil
end

local function getAccountsAmountColumn()
    if columnExists('user_accounts', 'money') then
        return 'money'
    end
    if columnExists('user_accounts', 'balance') then
        return 'balance'
    end
    return nil
end

local function decodeJsonObject(raw)
    if type(raw) == 'table' then
        return raw
    end
    if type(raw) ~= 'string' or raw == '' then
        return nil
    end
    local ok, parsed = pcall(json.decode, raw)
    if ok and type(parsed) == 'table' then
        return parsed
    end
    return nil
end

local function readAccountValue(accounts, aliases)
    if type(accounts) ~= 'table' then
        return 0
    end

    for _, key in ipairs(aliases) do
        local raw = accounts[key]
        if type(raw) == 'table' then
            raw = raw.money or raw.amount or raw.balance or raw.value
        end
        local amount = tonumber(raw)
        if amount then
            return amount
        end
    end

    for _, entry in pairs(accounts) do
        if type(entry) == 'table' then
            local entryName = tostring(entry.name or entry.account or entry.type or '')
            for _, alias in ipairs(aliases) do
                if entryName == alias then
                    local amount = tonumber(entry.money or entry.amount or entry.balance or entry.value)
                    if amount then
                        return amount
                    end
                end
            end
        end
    end

    return 0
end

local function writeAccountValue(accounts, key, value)
    local current = accounts[key]
    if type(current) == 'table' then
        if current.money ~= nil then
            current.money = value
        elseif current.amount ~= nil then
            current.amount = value
        elseif current.balance ~= nil then
            current.balance = value
        else
            current.value = value
        end
        return
    end
    accounts[key] = value
end

local function resolveOfflineIdentifier(value)
    local identifier = value
    if type(identifier) == 'number' then
        if identifier <= 0 then
            return nil
        end
        if not tableExists('users') or not columnExists('users', 'id') or not columnExists('users', 'identifier') then
            return nil
        end
        local row = Database.fetchSingle("SELECT identifier FROM users WHERE id = ? LIMIT 1", { identifier })
        identifier = row and row.identifier or nil
    end

    if type(identifier) ~= 'string' then
        return nil
    end

    identifier = identifier:gsub("^%s+", ""):gsub("%s+$", "")
    if identifier == '' then
        return nil
    end
    return identifier
end

local function normalizeStatusValue(rawValue)
    local numberValue = tonumber(rawValue)
    if not numberValue then
        return nil
    end
    if numberValue > 1000 then
        numberValue = numberValue / 10000
    end
    if numberValue < 0 then
        numberValue = 0
    elseif numberValue > 100 then
        numberValue = 100
    end
    return math.floor(numberValue + 0.5)
end

function Bridge.GetOfflinePlayerMoney(identifier)
    local ident = resolveOfflineIdentifier(identifier)
    local moneyData = { cash = 0, bank = 0, crypto = 0 }
    if not ident then
        return moneyData
    end

    local usersHasIdentifier = tableExists('users') and columnExists('users', 'identifier')
    local usersHasMoney = tableExists('users') and columnExists('users', 'money')
    local usersHasAccounts = tableExists('users') and columnExists('users', 'accounts')

    if usersHasIdentifier and (usersHasMoney or usersHasAccounts) then
        local fields = {}
        if usersHasMoney then
            fields[#fields + 1] = 'money'
        end
        if usersHasAccounts then
            fields[#fields + 1] = 'accounts'
        end
        local query = ("SELECT %s FROM users WHERE identifier = ? LIMIT 1"):format(table.concat(fields, ", "))
        local row = Database.fetchSingle(query, { ident })
        if row then
            if usersHasMoney then
                moneyData.cash = tonumber(row.money) or moneyData.cash
            end
            if usersHasAccounts then
                local accounts = decodeJsonObject(row.accounts)
                if accounts then
                    local accountsCash = readAccountValue(accounts, { 'money', 'cash' })
                    if accountsCash > 0 or not usersHasMoney then
                        moneyData.cash = accountsCash
                    end
                    moneyData.bank = readAccountValue(accounts, { 'bank' })
                    moneyData.crypto = readAccountValue(accounts, { 'black_money', 'dirty_money', 'crypto' })
                end
            end
        end
    end

    local ownerColumn = getAccountsOwnerColumn()
    local amountColumn = getAccountsAmountColumn()
    if tableExists('user_accounts') and ownerColumn and amountColumn and columnExists('user_accounts', 'name') then
        local rows = Database.fetchAll(
            ("SELECT name, %s as amount FROM user_accounts WHERE %s = ? AND name IN ('bank', 'black_money', 'money', 'cash')")
            :format(amountColumn, ownerColumn),
            { ident }
        ) or {}
        for _, account in ipairs(rows) do
            local amount = tonumber(account.amount) or 0
            if account.name == 'bank' then
                moneyData.bank = amount
            elseif account.name == 'black_money' then
                moneyData.crypto = amount
            elseif account.name == 'money' or account.name == 'cash' then
                moneyData.cash = amount
            end
        end
    end

    return moneyData
end

function Bridge.AddOfflinePlayerMoney(identifier, moneyType, amount)
    local ident = resolveOfflineIdentifier(identifier)
    local delta = tonumber(amount)
    if not ident then
        return false, 'Offline player not found'
    end
    if not delta then
        return false, 'Invalid amount'
    end

    local normalizedType = tostring(moneyType or 'cash')
    if normalizedType == 'dirty_money' then
        normalizedType = 'black_money'
    elseif normalizedType == 'crypto' then
        normalizedType = 'black_money'
    end

    local usersHasIdentifier = tableExists('users') and columnExists('users', 'identifier')
    local usersHasMoney = tableExists('users') and columnExists('users', 'money')
    local usersHasAccounts = tableExists('users') and columnExists('users', 'accounts')
    local ownerColumn = getAccountsOwnerColumn()
    local amountColumn = getAccountsAmountColumn()

    -- Prefer legacy users.money for cash when available.
    if normalizedType == 'cash' and usersHasIdentifier and usersHasMoney then
        Database.execute("UPDATE users SET money = COALESCE(money, 0) + ? WHERE identifier = ?", { delta, ident })
        return true
    end

    -- Prefer user_accounts rows for bank/black_money and fallback for cash if needed.
    if tableExists('user_accounts') and ownerColumn and amountColumn and columnExists('user_accounts', 'name') then
        local accountName = normalizedType == 'cash' and 'money' or normalizedType
        local existing = Database.fetchSingle(
            ("SELECT %s as amount FROM user_accounts WHERE %s = ? AND name = ? LIMIT 1"):format(amountColumn, ownerColumn),
            { ident, accountName }
        )
        if existing then
            Database.execute(
                ("UPDATE user_accounts SET %s = COALESCE(%s, 0) + ? WHERE %s = ? AND name = ?"):format(amountColumn,
                    amountColumn, ownerColumn),
                { delta, ident, accountName }
            )
        else
            Database.execute(
                ("INSERT INTO user_accounts (%s, name, %s) VALUES (?, ?, ?)"):format(ownerColumn, amountColumn),
                { ident, accountName, delta }
            )
        end
        return true
    end

    -- Final fallback for modern ESX schemas storing money in users.accounts JSON.
    if usersHasIdentifier and usersHasAccounts then
        local row = Database.fetchSingle("SELECT accounts FROM users WHERE identifier = ? LIMIT 1", { ident })
        local accounts = decodeJsonObject(row and row.accounts) or {}

        local accountKey = normalizedType
        if accountKey == 'cash' then
            accountKey = accounts.money ~= nil and 'money' or 'cash'
        end

        local currentAmount = readAccountValue(accounts, { accountKey })
        writeAccountValue(accounts, accountKey, currentAmount + delta)
        Database.execute("UPDATE users SET accounts = ? WHERE identifier = ?", { json.encode(accounts), ident })
        return true
    end

    return false, 'No compatible ESX money schema detected'
end

--- Get player data (ESX Framework).
---@param playerId number
---@param isOffline boolean Whether this is an offline lookup
---@return table
function Bridge.GetPlayerData(playerId, isOffline)
    if not playerId then return {} end
    local serverId = toServerId(playerId)
    local runtimeName = (serverId and GetPlayerName(serverId)) or ""
    local onlineXPlayer = not isOffline and getXPlayer(serverId or playerId) or nil
    local resolvedServerId = serverId or getXPlayerSource(onlineXPlayer)

    if resolvedServerId then
        runtimeName = GetPlayerName(resolvedServerId) or runtimeName
    end

    local playerData = {
        id = isOffline and buildOfflineId(playerId) or (resolvedServerId or serverId or playerId),
        name = isOffline and nil or runtimeName,
        identifiers = {},
        ping = (isOffline or not resolvedServerId) and 0 or GetPlayerPing(resolvedServerId),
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
        local identifiersList = resolvedServerId and GetPlayerIdentifiers(resolvedServerId) or {}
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

        if resolvedServerId and DoesEntityExist(GetPlayerPed(resolvedServerId)) then
            playerData.health = GetEntityHealth(GetPlayerPed(resolvedServerId))
            playerData.armor = GetPedArmour(GetPlayerPed(resolvedServerId))
        end
    end

    if not isOffline then
        -- Handle online player
        local xPlayer = onlineXPlayer or getXPlayer(resolvedServerId or serverId or playerId)
        if xPlayer then
            local identifier = getXPlayerIdentifier(xPlayer)
            playerData.citizenid = identifier
            playerData.license = playerData.identifiers.license ~= '' and playerData.identifiers.license or identifier
            playerData.groups = buildEsxFrameworkGroups(readXPlayerGroup(xPlayer))

            playerData.characterName = readXPlayerName(xPlayer, runtimeName)

            if playerData.characterName and tostring(playerData.characterName):gsub('^%s+', ''):gsub('%s+$', '') ~= '' then
                playerData.name = playerData.characterName
            end

            -- Job data
            local job = readXPlayerJob(xPlayer)
            if job then
                playerData.job = {
                    name = job.name,
                    label = job.label,
                    grade = job.grade,
                    grade_name = job.grade_name
                }
            end

            -- Handle money in both formats
            local cashAmount = getXPlayerAccountMoney(xPlayer, 'cash')
            local bankAmount = getXPlayerAccountMoney(xPlayer, 'bank')
            local dirtyAmount = getXPlayerAccountMoney(xPlayer, 'black_money')

            playerData.cash = cashAmount
            playerData.bank = bankAmount
            playerData.dirty_money = dirtyAmount

            playerData.money.cash = cashAmount
            playerData.money.bank = bankAmount
            playerData.money.crypto = dirtyAmount

            -- Handle stats if available
            local okHunger, hunger = callXPlayerMethod(xPlayer, 'get', 'hunger')
            local okThirst, thirst = callXPlayerMethod(xPlayer, 'get', 'thirst')
            local okStress, stress = callXPlayerMethod(xPlayer, 'get', 'stress')

            if okHunger or okThirst or okStress then
                playerData.stats.hunger = normalizeStatusValue(hunger) or 100
                playerData.stats.thirst = normalizeStatusValue(thirst) or 100
                playerData.stats.stress = normalizeStatusValue(stress) or 0
            end
        else
            playerData.citizenid = playerData.identifiers.license ~= '' and playerData.identifiers.license or
                tostring(resolvedServerId or serverId or playerId)
            playerData.license = playerData.identifiers.license ~= '' and playerData.identifiers.license or
                playerData.citizenid
        end
    else
        -- Handle offline player
        local identifier = resolveOfflineIdentifier(playerId)
        if not identifier then
            return playerData
        end

        playerData.id = buildOfflineId(identifier)
        playerData.citizenid = identifier
        playerData.license = identifier
        playerData.identifiers.license = identifier
        playerData.groups = buildEsxFrameworkGroups(getStoredEsxGroup(identifier))

        local player = nil
        if tableExists('users') and columnExists('users', 'identifier') then
            local result = Database.fetchAll("SELECT * FROM users WHERE identifier = ? LIMIT 1", { identifier })
            if result and result[1] then
                player = result[1]
            end
        end

        if player then
            local firstName = tostring(player.firstname or "")
            local lastName = tostring(player.lastname or "")
            local combinedName = (firstName .. " " .. lastName):gsub("^%s+", ""):gsub("%s+$", "")

            if combinedName ~= "" then
                playerData.name = combinedName
                playerData.characterName = combinedName
            elseif player.name and tostring(player.name):gsub("^%s+", ""):gsub("%s+$", "") ~= "" then
                playerData.name = tostring(player.name)
                playerData.characterName = tostring(player.name)
            else
                playerData.name = "Unknown Player"
                playerData.characterName = "Unknown Player"
            end

            if player.job and player.job_grade then
                local jobLabel = "Unemployed"
                local gradeLabel = ""

                local jobInfo = Database.fetchAll("SELECT * FROM jobs WHERE name = ?", { player.job })
                if jobInfo and jobInfo[1] and jobInfo[1].label then
                    jobLabel = jobInfo[1].label
                end

                local gradeInfo = Database.fetchAll("SELECT * FROM job_grades WHERE job_name = ? AND grade = ?",
                    { player.job, player.job_grade })
                if gradeInfo and gradeInfo[1] and gradeInfo[1].label then
                    gradeLabel = gradeInfo[1].label
                end

                playerData.job = {
                    name = player.job,
                    label = jobLabel,
                    grade = player.job_grade,
                    grade_name = gradeLabel
                }
            end
        else
            playerData.name = "Unknown Player"
            playerData.characterName = "Unknown Player"
        end

        local offlineMoney = Bridge.GetOfflinePlayerMoney(identifier)
        playerData.cash = tonumber(offlineMoney.cash) or 0
        playerData.bank = tonumber(offlineMoney.bank) or 0
        playerData.dirty_money = tonumber(offlineMoney.crypto) or 0
        playerData.money.cash = playerData.cash
        playerData.money.bank = playerData.bank
        playerData.money.crypto = playerData.dirty_money

        if tableExists('user_status') and columnExists('user_status', 'identifier') then
            if columnExists('user_status', 'name') and columnExists('user_status', 'value') then
                local statusRows = Database.fetchAll(
                    "SELECT name, value FROM user_status WHERE identifier = ?",
                    { identifier }
                ) or {}
                for _, statusRow in ipairs(statusRows) do
                    local statusName = tostring(statusRow.name or "")
                    local statusValue = normalizeStatusValue(statusRow.value)
                    if statusName == 'hunger' and statusValue then
                        playerData.stats.hunger = statusValue
                    elseif statusName == 'thirst' and statusValue then
                        playerData.stats.thirst = statusValue
                    elseif statusName == 'stress' and statusValue then
                        playerData.stats.stress = statusValue
                    end
                end
            elseif columnExists('user_status', 'status') then
                local statusRow = Database.fetchSingle(
                    "SELECT status FROM user_status WHERE identifier = ? LIMIT 1",
                    { identifier }
                )
                local parsedStatus = decodeJsonObject(statusRow and statusRow.status)
                if type(parsedStatus) == 'table' then
                    for _, statusEntry in ipairs(parsedStatus) do
                        if type(statusEntry) == 'table' then
                            local statusName = tostring(statusEntry.name or "")
                            local statusValue = normalizeStatusValue(statusEntry.percent or statusEntry.value or
                                statusEntry.val)
                            if statusName == 'hunger' and statusValue then
                                playerData.stats.hunger = statusValue
                            elseif statusName == 'thirst' and statusValue then
                                playerData.stats.thirst = statusValue
                            elseif statusName == 'stress' and statusValue then
                                playerData.stats.stress = statusValue
                            end
                        end
                    end
                end
            end
        end
    end

    return playerData
end

--- Get online players (ESX Framework).
---@return table
function Bridge.GetOnlinePlayers()
    local players = {}
    local addedPlayers = {} -- Track added players to avoid duplicates

    for _, playerId in pairs(getEsxPlayers()) do
        local xPlayer = getXPlayer(playerId)
        local runtimeIdentifiers = GetPlayerIdentifiers(playerId)
        local license = xPlayer and getXPlayerIdentifier(xPlayer) or ''
        local sqlLicense = ''

        for _, identifier in ipairs(runtimeIdentifiers) do
            if string.find(identifier, "license:", 1, true) then
                sqlLicense = identifier
                break
            end
        end

        if sqlLicense == '' then
            sqlLicense = license
        end

        local playData = sqlLicense ~= '' and
            (Bridge.GetSQLPlayerData(sqlLicense) or { playtime = 0, last_seen = "", created_at = "", trust_score = 100 }) or
            { playtime = 0, last_seen = "", created_at = "", trust_score = 100 }
        local ped = GetPlayerPed(playerId)
        local health = DoesEntityExist(ped) and GetEntityHealth(ped) or 100
        local armour = DoesEntityExist(ped) and GetPedArmour(ped) or 0
        local ping = GetPlayerPing(playerId)

        local runtimeName = GetPlayerName(playerId) or ""
        local characterName = xPlayer and readXPlayerName(xPlayer, runtimeName ~= "" and runtimeName or "Unknown") or
            (runtimeName ~= "" and runtimeName or "Unknown")
        local job = xPlayer and (readXPlayerJob(xPlayer) or {}) or {}
        local playerIdentifier = license ~= '' and license or sqlLicense

        -- Convert runtime identifiers array to keyed object for UI consumption
        local identifiersObject = {
            license = "",
            steam = "",
            discord = "",
            ip = "",
            xbox = "",
            live = "",
            fivem = ""
        }
        for _, ident in ipairs(runtimeIdentifiers) do
            if string.find(ident, "steam:", 1, true) then
                identifiersObject.steam = ident
            elseif string.find(ident, "license:", 1, true) then
                identifiersObject.license = ident
            elseif string.find(ident, "discord:", 1, true) then
                identifiersObject.discord = ident
            elseif string.find(ident, "ip:", 1, true) then
                identifiersObject.ip = ident
            elseif string.find(ident, "xbl:", 1, true) then
                identifiersObject.xbox = ident
            elseif string.find(ident, "live:", 1, true) then
                identifiersObject.live = ident
            elseif string.find(ident, "fivem:", 1, true) then
                identifiersObject.fivem = ident
            end
        end

        -- Show each FiveM instance separately (don't deduplicate by license)
        local uniqueKey = playerId .. "_" .. playerIdentifier
        if not addedPlayers[uniqueKey] then
            addedPlayers[uniqueKey] = true

            -- Prefer in-game character name; fallback to runtime player name.
            local displayName = characterName
            if not displayName or displayName == "" then
                displayName = runtimeName
            end

            table.insert(players, {
                id = playerId,
                source = playerId,
                name = displayName,
                characterName = characterName, -- Store character name separately
                citizenid = playerIdentifier,
                identifier = playerIdentifier,
                license = identifiersObject.license ~= '' and identifiersObject.license or playerIdentifier,
                identifiers = identifiersObject,
                job = tostring(job.name or "unemployed"),
                grade = tostring(job.grade_name or job.grade_label or job.grade or 0),
                health = health,
                armor = armour,
                ping = ping,
                isOnline = true,
                playtime = playData.playtime,
                last_seen = playData.last_seen,
                created_at = playData.created_at,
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
    return players
end

--- Get offline players using a search string (ESX Framework).
---@param search string
---@return table
function Bridge.GetOfflinePlayers(search)
    local players = {}
    if not tableExists('users') then
        return players
    end
    local query =
    "SELECT identifier, firstname, lastname FROM users WHERE LOWER(CONCAT(COALESCE(firstname, ''), ' ', COALESCE(lastname, ''))) LIKE LOWER(?) OR LOWER(identifier) LIKE LOWER(?)"
    local params = { "%" .. search .. "%", "%" .. search .. "%" }
    local result = Database.fetchAll(query, params)

    if result then
        for _, player in pairs(result) do
            local name = (player.firstname or "Unknown") .. ' ' .. (player.lastname or "Player")

            -- Safe access to player data
            local playerLicense = player.identifier or ""
            local offlineMoney = Bridge.GetOfflinePlayerMoney(playerLicense)
            local sqlData = {
                playtime = 0,
                last_seen = "Unknown",
                created_at = "Unknown",
                identifiers = {},
                warnings = {},
                trust_score = 100
            }

            if playerLicense ~= "" then
                local playerData = Bridge.GetSQLPlayerData(playerLicense)
                if playerData then
                    sqlData.playtime = playerData.playtime or 0
                    sqlData.last_seen = playerData.last_seen or "Unknown"
                    sqlData.created_at = playerData.created_at or "Unknown"
                    sqlData.identifiers = playerData.identifiers or {}
                    sqlData.warnings = playerData.warnings or {}
                end
            end

            table.insert(players, {
                id = buildOfflineId(playerLicense),
                citizenid = playerLicense,
                name = name,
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
                cash = tonumber(offlineMoney.cash) or 0,
                bank = tonumber(offlineMoney.bank) or 0,
                dirty_money = tonumber(offlineMoney.crypto) or 0,
                money = {
                    cash = tonumber(offlineMoney.cash) or 0,
                    bank = tonumber(offlineMoney.bank) or 0,
                    crypto = tonumber(offlineMoney.crypto) or 0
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

    return players
end

--- Get limited offline players (ESX Framework).
---@param limit number
---@return table
function Bridge.GetLimitedOfflinePlayers(limit)
    limit = limit or 10
    local players = {}
    if not tableExists('users') then
        return players
    end
    local query = "SELECT identifier, firstname, lastname FROM users ORDER BY last_seen DESC LIMIT ?"
    local params = { limit }
    local result = Database.fetchAll(query, params)

    if result then
        for _, player in pairs(result) do
            local name = (player.firstname or "Unknown") .. ' ' .. (player.lastname or "Player")

            local playerLicense = player.identifier or ""
            local offlineMoney = Bridge.GetOfflinePlayerMoney(playerLicense)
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
                id = buildOfflineId(playerLicense),
                citizenid = playerLicense,
                name = name,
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
                cash = tonumber(offlineMoney.cash) or 0,
                bank = tonumber(offlineMoney.bank) or 0,
                dirty_money = tonumber(offlineMoney.crypto) or 0,
                money = {
                    cash = tonumber(offlineMoney.cash) or 0,
                    bank = tonumber(offlineMoney.bank) or 0,
                    crypto = tonumber(offlineMoney.crypto) or 0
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

    return players
end

--- Give money to a player (ESX Framework).
---@param playerId number
---@param amount number
---@param moneyType string
---@return boolean
function Bridge.GiveMoney(playerId, amount, moneyType)
    if not playerId or not amount then return false, 'Invalid amount' end
    moneyType = moneyType or 'cash'
    if moneyType == 'crypto' or moneyType == 'dirty_money' then
        moneyType = 'black_money'
    end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then
        return false, 'Player not found'
    end

    return giveXPlayerMoney(xPlayer, moneyType, amount)
end

--- Get player's money (ESX Framework).
---@param playerId number
---@param moneyType string
---@return number
function Bridge.GetMoney(playerId, moneyType)
    moneyType = moneyType or 'cash'
    if moneyType == 'crypto' or moneyType == 'dirty_money' then
        moneyType = 'black_money'
    end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return 0 end

    return getXPlayerAccountMoney(xPlayer, moneyType)
end

--- Set player's money (ESX Framework).
---@param playerId number
---@param moneyType string
---@param amount number
---@return boolean, string|nil
function Bridge.SetMoney(playerId, moneyType, amount)
    moneyType = moneyType or 'cash'
    if moneyType == 'crypto' or moneyType == 'dirty_money' then
        moneyType = 'black_money'
    end
    local xPlayer = getXPlayer(playerId)
    if not xPlayer then return false, 'Player not found' end
    local targetAmount = tonumber(amount)
    if not targetAmount then
        return false, 'Invalid amount'
    end

    local current = getXPlayerAccountMoney(xPlayer, moneyType)
    local diff = targetAmount - current
    if diff == 0 then return true end
    if diff > 0 then
        return giveXPlayerMoney(xPlayer, moneyType, diff)
    else
        return removeXPlayerMoney(xPlayer, moneyType, math.abs(diff))
    end
end

local resolveEsxJob
local resolveEsxJobGrade
local buildEsxJobState
local persistEsxJobData
local applyEsxRuntimeJob

---@param jobName string
---@param grade string|number
---@return boolean
local function doesEsxLegacyJobExist(jobName, grade)
    local gradeKey = tostring(tonumber(grade) or grade or 0)

    for _, interface in ipairs(getEsxInterfaces()) do
        if type(interface.DoesJobExist) == 'function' then
            local okExists, exists = callEsxInterfaceMethod(interface, 'DoesJobExist', jobName, gradeKey)
            if okExists then
                return exists == true
            end
        end

        if type(interface.Jobs) == 'table' then
            local jobData = interface.Jobs[jobName]
            if type(jobData) == 'table' and type(jobData.grades) == 'table' and jobData.grades[gradeKey] then
                return true
            end
        end
    end

    return false
end

---@param xPlayer table
---@param jobName string
---@param grade string|number
---@return boolean, string|nil
local function applyLegacyEsxSetJob(xPlayer, jobName, grade)
    local gradeKey = tostring(tonumber(grade) or grade or 0)
    local okSetJob, result = callXPlayerMethod(xPlayer, 'setJob', jobName, gradeKey)
    if not okSetJob then
        return false, 'ESX xPlayer.setJob is unavailable'
    end

    if result == false then
        return false, 'ESX rejected the job change'
    end

    return true
end

--- Set a player's job (ESX Framework).
---@param playerId number
---@param jobName string
---@param grade number|string
---@return boolean, string|nil
function Bridge.SetJob(playerId, jobName, grade)
    if not playerId or not jobName then
        return false, 'Invalid job input'
    end

    local xPlayer = getXPlayer(playerId)
    if not xPlayer then
        return false, 'Player not found'
    end

    local requestedJobName = trimValue(tostring(jobName or ''))
    local requestedGrade = tonumber(grade) or grade or 0
    if requestedJobName == '' then
        return false, 'Invalid job input'
    end

    local directApplied, directError = applyLegacyEsxSetJob(xPlayer, requestedJobName, requestedGrade)
    if directApplied then
        local persisted = persistEsxJobData(xPlayer, requestedJobName, tonumber(requestedGrade) or 0)
        local currentJob = readXPlayerJob(xPlayer)
        local targetId = getXPlayerSource(xPlayer) or tonumber(playerId)

        if targetId and type(currentJob) == 'table' then
            updateEsxJobStateBag(targetId, currentJob)
        end

        if type(currentJob) ~= 'table' or tostring(currentJob.name or '') == requestedJobName then
            return true
        end

        if persisted then
            return true
        end
    end

    local resolvedJobName, jobData = resolveEsxJob(requestedJobName)
    if not jobData then
        return false, directError or ('Unknown ESX job: %s'):format(tostring(requestedJobName))
    end

    local resolvedGrade = resolveEsxJobGrade(jobData, requestedGrade)
    if not doesEsxLegacyJobExist(resolvedJobName, resolvedGrade) then
        return false, directError or ('Invalid ESX job/grade: %s (%s)'):format(resolvedJobName, tostring(resolvedGrade))
    end

    local legacyApplied, legacyError = applyLegacyEsxSetJob(xPlayer, resolvedJobName, resolvedGrade)
    if legacyApplied then
        persistEsxJobData(xPlayer, resolvedJobName, resolvedGrade)

        local currentJob = readXPlayerJob(xPlayer)
        if type(currentJob) == 'table' and tostring(currentJob.name or '') == resolvedJobName and tonumber(currentJob.grade or 0) == tonumber(resolvedGrade) then
            return true
        end
    end

    local resolvedJob = buildEsxJobState(resolvedJobName, jobData, resolvedGrade)
    local runtimeUpdated = applyEsxRuntimeJob(xPlayer, playerId, resolvedJob)
    local persisted = persistEsxJobData(xPlayer, resolvedJobName, resolvedGrade)
    local currentJob = readXPlayerJob(xPlayer)

    if type(currentJob) == 'table' and tostring(currentJob.name or '') == resolvedJobName and tonumber(currentJob.grade or 0) == resolvedGrade then
        return true
    end

    if runtimeUpdated or persisted then
        return true
    end

    return false, legacyError or directError or 'ESX rejected the job change'
end

--- Set a player's gang (ESX Framework).
---@param playerId number
---@param gangName string
---@param grade number|string
---@return boolean, string|nil
function Bridge.SetGang(playerId, gangName, grade)
    if not playerId or not gangName then
        return false, 'Invalid gang input'
    end

    -- ESX has no native gang object in this resource, so gang edits reuse the job pipeline.
    return Bridge.SetJob(playerId, gangName, grade)
end

local function updateLoadoutAmmoEntry(loadout, weaponHash, amount)
    if type(loadout) ~= 'table' then
        return false, ''
    end

    for _, entry in pairs(loadout) do
        if type(entry) == 'table' then
            local weaponName = tostring(entry.name or entry.weaponName or entry.weapon or '')
            if weaponName ~= '' and GetHashKey(weaponName) == weaponHash then
                entry.ammo = amount
                return true, weaponName
            end
        end
    end

    return false, ''
end

--- Persist selected weapon ammo for ESX loadouts.
---@param playerId number
---@param weaponHash number
---@param amount number
---@return boolean, string|nil
function Bridge.PersistSelectedWeaponAmmo(playerId, weaponHash, amount)
    local parsedHash = tonumber(weaponHash)
    local parsedAmount = tonumber(amount)
    if not playerId or not parsedHash or parsedHash <= 0 or parsedAmount == nil then
        return false, 'Invalid ammo sync payload'
    end

    local xPlayer = getXPlayer(playerId)
    if not xPlayer then
        return false, 'Player not found'
    end

    local updatedRuntimeLoadout, weaponName = updateLoadoutAmmoEntry(type(xPlayer) == 'table' and xPlayer.loadout or nil,
        parsedHash, parsedAmount)
    if not updatedRuntimeLoadout then
        local okLoadout, loadout = callXPlayerMethod(xPlayer, 'getLoadout')
        if okLoadout then
            updatedRuntimeLoadout, weaponName = updateLoadoutAmmoEntry(loadout, parsedHash, parsedAmount)
        end
    end

    if weaponName ~= '' then
        local okUpdateWeaponAmmo, result = callXPlayerMethod(xPlayer, 'updateWeaponAmmo', weaponName, parsedAmount)
        if okUpdateWeaponAmmo and result ~= false then
            updatedRuntimeLoadout = true
        end
    end

    local identifier = getXPlayerIdentifier(xPlayer)
    local persisted = false

    if identifier ~= '' and tableExists('users') and columnExists('users', 'identifier') and columnExists('users', 'loadout') then
        local row = Database.fetchSingle("SELECT loadout FROM users WHERE identifier = ? LIMIT 1", { identifier })
        local loadout = decodeJsonObject(row and row.loadout)
        local updatedDatabaseLoadout = false
        updatedDatabaseLoadout, weaponName = updateLoadoutAmmoEntry(loadout, parsedHash, parsedAmount)
        if updatedDatabaseLoadout then
            Database.execute("UPDATE users SET loadout = ? WHERE identifier = ?", { json.encode(loadout), identifier })
            persisted = true
        end
    end

    if persisted or updatedRuntimeLoadout then
        return true
    end

    return false, 'Selected weapon was not found in ESX loadout'
end

---@param gradeLevel string|number
---@param gradeData table|nil
---@return number
local function getEsxGradeLevel(gradeLevel, gradeData)
    if type(gradeData) == 'table' then
        return tonumber(gradeData.grade or gradeData.id or gradeData.level or gradeLevel) or 0
    end

    return tonumber(gradeLevel) or 0
end

local function normalizeEsxJobLookup(value)
    return trimValue(tostring(value or '')):lower():gsub("[%s%-%_]", "")
end

---@return table<string, table>
local function getEsxJobs()
    for _, interface in ipairs(getEsxInterfaces()) do
        if type(interface.Jobs) == 'table' and next(interface.Jobs) ~= nil then
            return interface.Jobs
        end

        if type(interface.GetJobs) == 'function' then
            local ok, jobs = callEsxInterfaceMethod(interface, 'GetJobs')
            if ok and type(jobs) == 'table' and next(jobs) ~= nil then
                return jobs
            end
        end
    end

    if Database and Database.fetchAll and tableExists('jobs') then
        local jobs = {}
        local jobRows = Database.fetchAll("SELECT name, label FROM jobs") or {}

        for _, row in ipairs(jobRows) do
            local rowName = trimValue(row.name)
            if rowName ~= '' then
                jobs[rowName] = {
                    name = rowName,
                    label = trimValue(row.label) ~= '' and trimValue(row.label) or rowName,
                    grades = {}
                }
            end
        end

        if next(jobs) ~= nil and tableExists('job_grades') then
            local gradeRows = Database.fetchAll(
                "SELECT job_name, grade, name, label, salary FROM job_grades ORDER BY grade ASC") or {}
            for _, row in ipairs(gradeRows) do
                local rowJobName = trimValue(row.job_name)
                local job = jobs[rowJobName]
                if job then
                    local gradeLevel = tonumber(row.grade) or 0
                    local gradeKey = tostring(gradeLevel)
                    job.grades[gradeKey] = {
                        grade = gradeLevel,
                        id = gradeLevel,
                        level = gradeLevel,
                        name = trimValue(row.name) ~= '' and trimValue(row.name) or tostring(gradeLevel),
                        label = trimValue(row.label) ~= '' and trimValue(row.label) or
                            trimValue(row.name) ~= '' and trimValue(row.name) or tostring(gradeLevel),
                        salary = tonumber(row.salary) or 0
                    }
                end
            end
        end

        if next(jobs) ~= nil then
            return jobs
        end
    end

    return {}
end

---@param requestedName string
---@return string, table|nil
resolveEsxJob = function(requestedName)
    local rawRequestedName = trimValue(tostring(requestedName or ''))
    local normalizedRequestedName = normalizeEsxJobLookup(rawRequestedName)
    local jobs = getEsxJobs()

    if rawRequestedName == '' then
        return '', nil
    end

    local exactMatch = jobs[rawRequestedName]
    if type(exactMatch) == 'table' then
        return rawRequestedName, exactMatch
    end

    for jobKey, jobData in pairs(jobs) do
        local candidateName = trimValue(jobData.name or jobKey)
        local candidateLabel = trimValue(jobData.label or candidateName)
        if normalizeEsxJobLookup(candidateName) == normalizedRequestedName or normalizeEsxJobLookup(candidateLabel) == normalizedRequestedName then
            return candidateName ~= '' and candidateName or tostring(jobKey), jobData
        end
    end

    return rawRequestedName, nil
end

---@param jobData table|nil
---@param requestedGrade string|number|nil
---@return number
resolveEsxJobGrade = function(jobData, requestedGrade)
    local numericGrade = tonumber(requestedGrade) or 0
    if type(jobData) ~= 'table' or type(jobData.grades) ~= 'table' or next(jobData.grades) == nil then
        return numericGrade
    end

    local directGrade = jobData.grades[numericGrade] or jobData.grades[tostring(numericGrade)]
    if type(directGrade) == 'table' then
        return getEsxGradeLevel(numericGrade, directGrade)
    end

    local rawRequestedGrade = trimValue(tostring(requestedGrade or ''))
    local normalizedRequestedGrade = normalizeEsxJobLookup(rawRequestedGrade)
    local lowestGrade = nil

    for gradeKey, gradeData in pairs(jobData.grades) do
        local gradeLevel = getEsxGradeLevel(gradeKey, gradeData)
        if lowestGrade == nil or gradeLevel < lowestGrade then
            lowestGrade = gradeLevel
        end

        local gradeName = trimValue(gradeData.name or gradeKey)
        local gradeLabel = trimValue(gradeData.label or gradeName)
        if rawRequestedGrade ~= '' and (
                normalizeEsxJobLookup(gradeName) == normalizedRequestedGrade or
                normalizeEsxJobLookup(gradeLabel) == normalizedRequestedGrade
            ) then
            return gradeLevel
        end
    end

    return lowestGrade or numericGrade
end

---@param value any
---@return table
local function decodeEsxJobSkin(value)
    if type(value) == 'table' then
        return value
    end

    local parsed = decodeJsonObject(value)
    return type(parsed) == 'table' and parsed or {}
end

---@param jobName string
---@param jobData table
---@param grade number
---@return table
buildEsxJobState = function(jobName, jobData, grade)
    local grades = type(jobData.grades) == 'table' and jobData.grades or {}
    local gradeData = grades[grade] or grades[tostring(grade)] or {}

    return {
        id = jobData.id,
        name = jobName,
        label = tostring(jobData.label or jobName),
        grade = grade,
        grade_name = tostring(gradeData.name or gradeData.label or grade),
        grade_label = tostring(gradeData.label or gradeData.name or grade),
        grade_salary = tonumber(gradeData.salary or gradeData.payment or 0) or 0,
        skin_male = decodeEsxJobSkin(gradeData.skin_male),
        skin_female = decodeEsxJobSkin(gradeData.skin_female)
    }
end

---@param xPlayer table
---@param jobName string
---@param grade number
---@return boolean
persistEsxJobData = function(xPlayer, jobName, grade)
    local identifier = getXPlayerIdentifier(xPlayer)
    if identifier == '' then
        return false
    end

    if not tableExists('users') or not columnExists('users', 'identifier') or not columnExists('users', 'job') or not columnExists('users', 'job_grade') then
        return false
    end

    Database.execute("UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?", { jobName, grade, identifier })
    return true
end

---@param playerId number
---@param jobData table
---@return boolean
local function updateEsxJobStateBag(playerId, jobData)
    if type(Player) ~= 'function' then
        return false
    end

    local playerHandle = Player(playerId)
    if not playerHandle or not playerHandle.state or type(playerHandle.state.set) ~= 'function' then
        return false
    end

    return pcall(playerHandle.state.set, playerHandle.state, 'job', jobData, true)
end

---@param xPlayer table
---@param playerId number
---@param resolvedJob table
---@return boolean
applyEsxRuntimeJob = function(xPlayer, playerId, resolvedJob)
    local lastJob = readXPlayerJob(xPlayer)
    local runtimeUpdated = false

    local okSetValue, setValueResult = callXPlayerMethod(xPlayer, 'set', 'job', resolvedJob)
    if okSetValue and setValueResult ~= false then
        runtimeUpdated = true
    end

    if type(xPlayer) == 'table' then
        xPlayer.job = resolvedJob
        runtimeUpdated = true
    end

    local targetId = getXPlayerSource(xPlayer) or tonumber(playerId)
    if targetId then
        TriggerEvent('esx:setJob', targetId, resolvedJob, lastJob or {})
        updateEsxJobStateBag(targetId, resolvedJob)
    end

    local okTriggerEvent, triggerEventResult = callXPlayerMethod(xPlayer, 'triggerEvent', 'esx:setJob', resolvedJob,
        lastJob or {})
    if okTriggerEvent and triggerEventResult ~= false then
        runtimeUpdated = true
    end

    return runtimeUpdated
end

--- Get all available jobs (ESX Framework).
---@return table
function Bridge.GetJobs()
    local jobs = {}
    for jobName, jobData in pairs(getEsxJobs()) do
        local jobGrades = {}
        for gradeLevel, gradeData in pairs(jobData.grades or {}) do
            table.insert(jobGrades, {
                level = getEsxGradeLevel(gradeLevel, gradeData),
                name = tostring(gradeData.name or gradeData.label or gradeLevel),
                label = tostring(gradeData.label or gradeData.name or gradeLevel),
                salary = gradeData.salary or gradeData.payment or 0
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

--- Get all available gangs (ESX Framework).
---@return table
function Bridge.GetGangs()
    -- ESX doesn't have built-in gang support, return empty
    return {}
end
