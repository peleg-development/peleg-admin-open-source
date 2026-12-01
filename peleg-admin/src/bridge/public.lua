Public = Public or {}

local PelegAdminMedical = _G.PelegAdminMedical or {}
_G.PelegAdminMedical = PelegAdminMedical

local MEDICAL_DEFAULTS = {
    hunger = 100,
    thirst = 100,
    stress = 0,
    txAdminEnabled = true
}

local defaultMedicalReviveAdapters = {
    { resources = { 'wasabi_ambulance' }, type = 'export', export = 'RevivePlayer' },
    { resources = { 'qb-ambulancejob', 'qbx_ambulancejob', 'qbx-ambulancejob' }, type = 'clientEvent', event = 'hospital:client:Revive' },
    { resources = { 'esx_ambulancejob' }, type = 'clientEvent', event = 'esx_ambulancejob:revive' }
}

local schemaCache = {
    tables = {},
    columns = {}
}

local function clampPercent(value, fallback)
    local numericValue = tonumber(value)
    if numericValue == nil then
        numericValue = tonumber(fallback) or 0
    end

    numericValue = math.floor(numericValue + 0.5)
    if numericValue < 0 then
        return 0
    end
    if numericValue > 100 then
        return 100
    end
    return numericValue
end

local function getMedicalConfig()
    local cfg = Config and Config.Medical or {}
    local adapters = type(cfg.ReviveAdapters) == 'table' and cfg.ReviveAdapters or defaultMedicalReviveAdapters

    return {
        hunger = MEDICAL_DEFAULTS.hunger,
        thirst = MEDICAL_DEFAULTS.thirst,
        stress = MEDICAL_DEFAULTS.stress,
        reviveAdapters = adapters,
        txAdminEnabled = MEDICAL_DEFAULTS.txAdminEnabled
    }
end

local function getStartedResource(resources)
    if type(resources) == 'string' then
        resources = { resources }
    end

    if type(resources) ~= 'table' then
        return nil
    end

    for i = 1, #resources do
        local resourceName = tostring(resources[i] or '')
        if resourceName ~= '' and GetResourceState(resourceName) == 'started' then
            return resourceName
        end
    end

    return nil
end

local function toEsxStatusValue(value)
    local normalized = clampPercent(value, 0)
    return math.floor((normalized / 100) * 1000000)
end

local function callEsxMethod(xPlayer, methodName, ...)
    local method = xPlayer and xPlayer[methodName]
    if type(method) ~= 'function' then
        return false, nil
    end

    local ok, result = pcall(function(...)
        return method(...)
    end, ...)

    if ok then
        return true, result
    end

    return pcall(function(...)
        return method(xPlayer, ...)
    end, ...)
end

local function readEsxStatusNumber(xPlayer, accessorName, needName)
    local ok, value = callEsxMethod(xPlayer, accessorName, needName)
    if not ok then
        return nil
    end

    if type(value) == 'table' then
        value = value.value or value.val or value.percent or value.status
    end

    return tonumber(value)
end

local function resolveEsxNeedWriteValue(xPlayer, needName, percentValue, accessorNames)
    if type(accessorNames) ~= 'table' then
        accessorNames = { accessorNames }
    end

    for i = 1, #accessorNames do
        local currentValue = readEsxStatusNumber(xPlayer, accessorNames[i], needName)
        if currentValue then
            if currentValue > 1000 then
                return toEsxStatusValue(percentValue)
            end

            return clampPercent(percentValue, 0)
        end
    end

    return clampPercent(percentValue, 0)
end

local function getEsxSharedObject()
    if GetResourceState('es_extended') ~= 'started' then
        return nil
    end

    local ok, ESX = pcall(function()
        return exports['es_extended']:getSharedObject()
    end)

    if not ok or not ESX then
        return nil
    end

    return ESX
end

local function tableExists(tableName)
    if not IsDuplicityVersion() or type(Database) ~= 'table' or type(Database.scalar) ~= 'function' then
        return false
    end

    if schemaCache.tables[tableName] ~= nil then
        return schemaCache.tables[tableName]
    end

    local exists = (tonumber(Database.scalar(
        [[
            SELECT COUNT(*)
            FROM INFORMATION_SCHEMA.TABLES
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
        ]],
        { tableName }
    )) or 0) > 0

    schemaCache.tables[tableName] = exists
    return exists
end

local function columnExists(tableName, columnName)
    if not IsDuplicityVersion() or type(Database) ~= 'table' or type(Database.scalar) ~= 'function' then
        return false
    end

    local cacheKey = tableName .. ':' .. columnName
    if schemaCache.columns[cacheKey] ~= nil then
        return schemaCache.columns[cacheKey]
    end

    local exists = (tonumber(Database.scalar(
        [[
            SELECT COUNT(*)
            FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
        ]],
        { tableName, columnName }
    )) or 0) > 0

    schemaCache.columns[cacheKey] = exists
    return exists
end

---@param xPlayer table
---@param needName string
---@param value number
---@return boolean
local function setEsxPlayerNeed(xPlayer, needName, value)
    local applied = false

    if type(xPlayer.set) == 'function' then
        local writeValue = resolveEsxNeedWriteValue(xPlayer, needName, value, { 'get', 'getMeta' })
        local ok = callEsxMethod(xPlayer, 'set', needName, writeValue)
        applied = applied or ok
    end

    if type(xPlayer.setMeta) == 'function' then
        local writeValue = resolveEsxNeedWriteValue(xPlayer, needName, value, { 'getMeta', 'get' })
        local ok = callEsxMethod(xPlayer, 'setMeta', needName, writeValue)
        applied = applied or ok
    end

    if type(xPlayer.triggerEvent) == 'function' then
        local ok = callEsxMethod(xPlayer, 'triggerEvent', 'esx_status:set', needName, toEsxStatusValue(value))
        applied = applied or ok
    end

    return applied
end

---@param identifier string
---@param payload table<string, number>
---@return boolean
local function syncEsxStatusStorage(identifier, payload)
    if not IsDuplicityVersion() or type(identifier) ~= 'string' or identifier == '' then
        return false
    end

    if type(Database) ~= 'table' or type(Database.execute) ~= 'function' or type(Database.fetchSingle) ~= 'function' then
        return false
    end

    if not tableExists('user_status') or not columnExists('user_status', 'identifier') then
        return false
    end

    if columnExists('user_status', 'name') and columnExists('user_status', 'value') then
        local syncedAny = false

        for needName, percent in pairs(payload) do
            local rawValue = toEsxStatusValue(percent)
            local updated = tonumber(Database.execute(
                'UPDATE user_status SET value = ? WHERE identifier = ? AND name = ?',
                { rawValue, identifier, needName }
            )) or 0

            if updated == 0 then
                Database.execute(
                    'INSERT INTO user_status (identifier, name, value) VALUES (?, ?, ?)',
                    { identifier, needName, rawValue }
                )
            end

            syncedAny = true
        end

        return syncedAny
    end

    if columnExists('user_status', 'status') then
        local row = Database.fetchSingle(
            'SELECT status FROM user_status WHERE identifier = ? LIMIT 1',
            { identifier }
        )

        local statusEntries = {}
        local entryByName = {}

        if row and type(row.status) == 'string' and row.status ~= '' then
            local ok, decoded = pcall(json.decode, row.status)
            if ok and type(decoded) == 'table' then
                statusEntries = decoded
            end
        end

        for i = 1, #statusEntries do
            local entry = statusEntries[i]
            if type(entry) == 'table' and entry.name then
                entryByName[tostring(entry.name)] = entry
            end
        end

        for needName, percent in pairs(payload) do
            local entry = entryByName[needName]
            if not entry then
                entry = { name = needName }
                statusEntries[#statusEntries + 1] = entry
                entryByName[needName] = entry
            end

            entry.percent = clampPercent(percent, 0)
            entry.value = toEsxStatusValue(percent)
            entry.val = entry.value
        end

        local encoded = json.encode(statusEntries)
        local updated = tonumber(Database.execute(
            'UPDATE user_status SET status = ? WHERE identifier = ?',
            { encoded, identifier }
        )) or 0

        if updated == 0 then
            Database.execute(
                'INSERT INTO user_status (identifier, status) VALUES (?, ?)',
                { identifier, encoded }
            )
        end

        return true
    end

    return false
end

local function runReviveAdapter(adapter, targetId, isServer)
    if type(adapter) ~= 'table' then
        return false
    end

    local resourceName = getStartedResource(adapter.resources or adapter.resource)
    if not resourceName then
        return false
    end

    local adapterType = tostring(adapter.type or 'clientEvent')
    if adapterType == 'export' then
        if not isServer or not targetId then
            return false
        end

        local exportName = tostring(adapter.export or '')
        if exportName == '' then
            return false
        end

        local ok, result = pcall(function()
            return exports[resourceName][exportName](targetId)
        end)
        return ok and result ~= false
    end

    local eventName = tostring(adapter.event or '')
    if eventName == '' then
        return false
    end

    if isServer then
        TriggerClientEvent(eventName, targetId)
    else
        TriggerEvent(eventName)
    end

    return true
end

local function buildNeedsPayload(overrides, applyDefaults)
    local medicalCfg = getMedicalConfig()
    local patch = type(overrides) == 'table' and overrides or {}
    local payload = {}

    if applyDefaults == true or patch.hunger ~= nil then
        payload.hunger = clampPercent(patch.hunger, medicalCfg.hunger)
    end

    if applyDefaults == true or patch.thirst ~= nil then
        payload.thirst = clampPercent(patch.thirst, medicalCfg.thirst)
    end

    if applyDefaults == true or patch.stress ~= nil then
        payload.stress = clampPercent(patch.stress, medicalCfg.stress)
    end

    return payload
end

function Public.RestorePlayerNeeds(targetId, overrides, applyDefaults)
    if not IsDuplicityVersion() then
        return false
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        return false
    end

    local payload = buildNeedsPayload(overrides, applyDefaults == true)
    if next(payload) == nil then
        return false
    end

    local synced = false

    if GetResourceState('qb-core') == 'started' or GetResourceState('qbx_core') == 'started' then
        local ok, QBCore = pcall(function()
            return exports['qb-core']:GetCoreObject()
        end)
        local Player = ok and QBCore and QBCore.Functions and QBCore.Functions.GetPlayer and QBCore.Functions.GetPlayer(targetId)
        if Player and Player.Functions and Player.Functions.SetMetaData then
            if payload.hunger ~= nil then
                Player.Functions.SetMetaData('hunger', payload.hunger)
            end
            if payload.thirst ~= nil then
                Player.Functions.SetMetaData('thirst', payload.thirst)
            end
            if payload.stress ~= nil then
                Player.Functions.SetMetaData('stress', payload.stress)
            end
            synced = true
        end
    end

    if GetResourceState('es_extended') == 'started' then
        local ESX = getEsxSharedObject()
        local xPlayer = ESX and ESX.GetPlayerFromId and ESX.GetPlayerFromId(targetId)

        if xPlayer then
            if payload.hunger ~= nil and setEsxPlayerNeed(xPlayer, 'hunger', payload.hunger) then
                synced = true
            end
            if payload.thirst ~= nil and setEsxPlayerNeed(xPlayer, 'thirst', payload.thirst) then
                synced = true
            end
            if payload.stress ~= nil and setEsxPlayerNeed(xPlayer, 'stress', payload.stress) then
                synced = true
            end

            local identifier = xPlayer.identifier
            if (not identifier or identifier == '') and type(xPlayer.getIdentifier) == 'function' then
                local okIdentifier, result = pcall(function()
                    return xPlayer.getIdentifier()
                end)
                if okIdentifier then
                    identifier = result
                end
            end

            if syncEsxStatusStorage(identifier, payload) then
                synced = true
            end
        end
    end

    if GetResourceState('vrp') == 'started'
        and type(_G.PelegEnsureVrp) == 'function'
        and _G.PelegEnsureVrp(false)
        and type(vRP) == 'table'
        and type(vRP.getUserId) == 'function' then
        local okUser, userId = pcall(vRP.getUserId, { targetId })
        if okUser and userId then
            if payload.hunger ~= nil and type(vRP.setHunger) == 'function' then
                pcall(vRP.setHunger, { userId, math.max(0, 100 - payload.hunger) })
                synced = true
            end
            if payload.thirst ~= nil and type(vRP.setThirst) == 'function' then
                pcall(vRP.setThirst, { userId, math.max(0, 100 - payload.thirst) })
                synced = true
            end
            if payload.stress ~= nil and type(vRP.setStress) == 'function' then
                pcall(vRP.setStress, { userId, payload.stress })
                synced = true
            end
        end
    end

    TriggerClientEvent('peleg-admin:client:modifyNeeds', targetId, payload)
    return synced or true
end

function Public.ApplyHeal(targetId)
    if not IsDuplicityVersion() then
        return false
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        return false
    end

    Public.RevivePlayer(targetId)
    TriggerClientEvent('peleg-admin:client:healPlayer', targetId)
    Public.RestorePlayerNeeds(targetId, nil, true)
    return true
end

function Public.ApplyRevive(targetId)
    return Public.ApplyHeal(targetId)
end

if IsDuplicityVersion() and not PelegAdminMedical.txAdminMedicalRegistered then
    PelegAdminMedical.txAdminMedicalRegistered = true

    local function handleTxAdminPlayerHealed(eventData)
        if (tonumber(source) or 0) > 0 or not getMedicalConfig().txAdminEnabled then
            return
        end

        local targetId = type(eventData) == 'table' and tonumber(eventData.target or eventData.id) or nil
        if targetId == -1 then
            for _, playerId in ipairs(GetPlayers()) do
                Public.ApplyHeal(tonumber(playerId))
            end
            return
        end

        if targetId and targetId > 0 and GetPlayerName(targetId) then
            Public.ApplyHeal(targetId)
        end
    end

    AddEventHandler('txAdmin:events:playerHealed', handleTxAdminPlayerHealed)
    AddEventHandler('txAdmin:events:healedPlayer', handleTxAdminPlayerHealed)
end

function Public.GiveKeys(plate)
    if Framework == 'qb' or Framework == 'qbx' then
        TriggerEvent('qb-vehiclekeys:client:SetOwner', plate)
    elseif Framework == 'esx' then
        TriggerServerEvent('esx_vehiclekeys:giveKeys', PlayerId(), plate)
    elseif Framework == 'ox' then
        TriggerServerEvent('ox_vehiclekeys:giveKeys', plate)
    else
        print('[Bridge.GiveKeys] Unsupported framework: ' .. tostring(Framework))
    end
end

function Public.Cuff(targetId, action, src)
    if action then
        return CuffPlayer(targetId, src)
    end

    return UncuffPlayer(targetId, src)
end

function Public.CuffPlayer(targetId, src)
    return CuffPlayer(targetId, src)
end

function Public.UncuffPlayer(targetId, src)
    return UncuffPlayer(targetId, src)
end

function Public.GiveVehicleKeysToPlayer(vehiclePlate, playerId)
    return GiveVehicleKeys(vehiclePlate, playerId)
end

function Public.RevivePlayer(targetId)
    if IsDuplicityVersion() and not targetId then
        print("^1[ERROR] Invalid target ID for revive^7")
        return
    end

    local medicalCfg = getMedicalConfig()
    if IsDuplicityVersion() then
        local adapterApplied = false
        for i = 1, #medicalCfg.reviveAdapters do
            if runReviveAdapter(medicalCfg.reviveAdapters[i], targetId, true) then
                adapterApplied = true
                break
            end
        end

        TriggerClientEvent('peleg-admin:client:revivePlayer', targetId)
        if adapterApplied then
            return
        end
        return
    end

    for i = 1, #medicalCfg.reviveAdapters do
        if runReviveAdapter(medicalCfg.reviveAdapters[i], targetId, false) then
            return
        end
    end

    if type(Player) == 'table' and type(Player.RevivePlayer) == 'function' then
        Player.RevivePlayer()
    end
end

---@param targetId number
---@return nil
function Public.OpenClothingMenu(targetId)
    return OpenClothingMenu(targetId)
end

---Return all available item definitions from the active framework/inventory.
---@return table
function Public.GetAllFrameworkItems()
    if not IsDuplicityVersion() then
        return {}
    end

    local items = {}
    local seen = {}

    local function addItem(name, label, weight, itemType, image)
        if not name or name == '' or seen[name] then
            return
        end

        seen[name] = true
        items[#items + 1] = {
            name = tostring(name),
            label = tostring(label or name),
            weight = tonumber(weight) or 0,
            type = tostring(itemType or 'item'),
            image = image and tostring(image) or nil
        }
    end

    local framework = (Config and Config.Framework) or 'qb'
    local inventorySystem = (Config and Config.InventorySystem) or framework

    if inventorySystem == 'ox_inv' and GetResourceState('ox_inventory') == 'started' then
        local ok, oxItems = pcall(function()
            return exports.ox_inventory:Items()
        end)
        if ok and type(oxItems) == 'table' then
            for itemName, itemData in pairs(oxItems) do
                addItem(
                    itemName,
                    itemData and itemData.label,
                    itemData and itemData.weight,
                    itemData and itemData.type,
                    itemData and (itemData.image or (itemData.client and itemData.client.image))
                )
            end
        end
    end

    if #items == 0 and (framework == 'qbx' or inventorySystem == 'qbx') and GetResourceState('qbx_core') == 'started' then
        local ok, qbxItems = pcall(function()
            return exports.qbx_core:GetItems()
        end)
        if ok and type(qbxItems) == 'table' then
            for itemName, itemData in pairs(qbxItems) do
                addItem(itemName, itemData and itemData.label, itemData and itemData.weight, itemData and itemData.type, itemData and itemData.image)
            end
        end
    end

    if #items == 0 and (framework == 'qb' or inventorySystem == 'qb') and GetResourceState('qb-core') == 'started' then
        local ok, core = pcall(function()
            return exports['qb-core']:GetCoreObject()
        end)
        local sharedItems = ok and core and core.Shared and core.Shared.Items or nil
        if type(sharedItems) == 'table' then
            for itemName, itemData in pairs(sharedItems) do
                addItem(itemName, itemData and itemData.label, itemData and itemData.weight, itemData and itemData.type, itemData and itemData.image)
            end
        end
    end

    if #items == 0 and GetResourceState('es_extended') == 'started' then
        local ok, ESX = pcall(function()
            return exports['es_extended']:getSharedObject()
        end)
        if ok and ESX and ESX.GetItems then
            local okItems, esxItems = pcall(function()
                return ESX.GetItems()
            end)
            if okItems and type(esxItems) == 'table' then
                for itemName, itemData in pairs(esxItems) do
                    addItem(itemName, itemData and itemData.label, itemData and itemData.weight, itemData and itemData.type, itemData and itemData.image)
                end
            end
        end
    end

    if #items == 0 and Database and Database.fetchAll then
        local rows = Database.fetchAll("SELECT name, label, weight FROM items") or {}
        for i = 1, #rows do
            local row = rows[i]
            addItem(row and row.name, row and row.label, row and row.weight, 'item')
        end
    end

    table.sort(items, function(a, b)
        local aLabel = (a.label or a.name or ''):lower()
        local bLabel = (b.label or b.name or ''):lower()
        return aLabel < bLabel
    end)

    return items
end

--- Give vehicle keys to a player.
---@param playerId number
---@param vehiclePlate string
function Bridge.GiveVehicleKeys(playerId, vehiclePlate)
    if not playerId or not vehiclePlate then
        return
    end

    Public.GiveVehicleKeysToPlayer(vehiclePlate, playerId)
end
