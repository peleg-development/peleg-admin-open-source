local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'esx' then
    return
end

-- ESX Framework Vehicle Bridge
-- Only load if ESX framework is detected
if not (GetResourceState('es_extended') == 'started') then
    return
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
local function callEsxVehicleInterfaceMethod(interface, methodName, ...)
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

---@param playerId number|string
---@return table|nil
local function getVehicleXPlayer(playerId)
    local numericPlayerId = tonumber(playerId)
    local ESX = getEsxSharedObject()
    if not ESX then
        return nil
    end

    if numericPlayerId and type(ESX.GetPlayerFromId) == 'function' then
        local okPlayer, xPlayer = callEsxVehicleInterfaceMethod(ESX, 'GetPlayerFromId', numericPlayerId)
        if okPlayer and xPlayer then
            return xPlayer
        end
    end

    if type(ESX.GetPlayers) == 'function' and numericPlayerId then
        local okEntries, entries = callEsxVehicleInterfaceMethod(ESX, 'GetPlayers')
        if type(entries) == 'table' then
            local directEntry = entries[numericPlayerId]
            if type(directEntry) == 'table' then
                return directEntry
            end

            for key, entry in pairs(entries) do
                local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or entry or key)
                if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                    return entry
                end

                if entrySource and entrySource == numericPlayerId and type(entry) ~= 'table' and type(ESX.GetPlayerFromId) == 'function' then
                    local okPlayer, xPlayer = callEsxVehicleInterfaceMethod(ESX, 'GetPlayerFromId', numericPlayerId)
                    if okPlayer and xPlayer then
                        return xPlayer
                    end
                end
            end
        end
    end

    if type(ESX.GetExtendedPlayers) == 'function' then
        local okEntries, entries = callEsxVehicleInterfaceMethod(ESX, 'GetExtendedPlayers')
        if type(entries) == 'table' then
            for key, entry in pairs(entries) do
                local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or key)
                if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                    return entry
                end
            end
        end
    end

    local playerPool = ESX.Players or ESX.players
    if type(playerPool) == 'table' then
        for key, entry in pairs(playerPool) do
            local entrySource = tonumber(type(entry) == 'table' and (entry.source or entry.playerId or entry.id) or key)
            if entrySource and entrySource == numericPlayerId and type(entry) == 'table' then
                return entry
            end
        end
    end

    if numericPlayerId and numericPlayerId > 0 and GetPlayerName(numericPlayerId) then
        local runtimeIdentifiers = GetPlayerIdentifiers(numericPlayerId) or {}
        for _, runtimeIdentifier in ipairs(runtimeIdentifiers) do
            local normalizedRuntimeIdentifier = tostring(runtimeIdentifier or ''):lower()
                :gsub("^%s+", "")
                :gsub("%s+$", "")
                :gsub("^license:", "")

            if normalizedRuntimeIdentifier ~= '' then
                for _, interface in pairs({ ESX, _G.ESX }) do
                    if type(interface) == 'table' then
                        if type(interface.GetPlayerFromIdentifier) == 'function' then
                            local okPlayer, xPlayer = callEsxVehicleInterfaceMethod(interface, 'GetPlayerFromIdentifier',
                                runtimeIdentifier)
                            if okPlayer and xPlayer then
                                return xPlayer
                            end
                        end

                        local candidatePools = {}
                        if type(interface.GetExtendedPlayers) == 'function' then
                            local okEntries, entries = callEsxVehicleInterfaceMethod(interface, 'GetExtendedPlayers')
                            if okEntries and type(entries) == 'table' then
                                candidatePools[#candidatePools + 1] = entries
                            end
                        end
                        if type(interface.Players) == 'table' then
                            candidatePools[#candidatePools + 1] = interface.Players
                        end
                        if type(interface.players) == 'table' then
                            candidatePools[#candidatePools + 1] = interface.players
                        end

                        for _, pool in ipairs(candidatePools) do
                            if type(pool) == 'table' then
                                for _, entry in pairs(pool) do
                                    if type(entry) == 'table' then
                                        local identifier = ''
                                        if type(entry.identifier) == 'string' then
                                            identifier = entry.identifier
                                        elseif type(entry.getIdentifier) == 'function' then
                                            local okIdentifier, resolvedIdentifier = pcall(entry.getIdentifier, entry)
                                            if not okIdentifier then
                                                okIdentifier, resolvedIdentifier = pcall(entry.getIdentifier)
                                            end
                                            if okIdentifier and type(resolvedIdentifier) == 'string' then
                                                identifier = resolvedIdentifier
                                            end
                                        end

                                        identifier = identifier:lower()
                                            :gsub("^%s+", "")
                                            :gsub("%s+$", "")
                                            :gsub("^license:", "")
                                            :gsub("^char%d+:", "")

                                        if identifier ~= '' and identifier == normalizedRuntimeIdentifier then
                                            return entry
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return nil
end

---@return table|nil
local function getEsxVehicleConfig()
    local sharedObject = getEsxSharedObject()
    if type(sharedObject) == 'table' and type(sharedObject.GetConfig) == 'function' then
        local ok, config = callEsxVehicleInterfaceMethod(sharedObject, 'GetConfig')
        if ok and type(config) == 'table' then
            return config
        end
    end

    if type(_G.ESX) == 'table' and type(_G.ESX.GetConfig) == 'function' then
        local ok, config = callEsxVehicleInterfaceMethod(_G.ESX, 'GetConfig')
        if ok and type(config) == 'table' then
            return config
        end
    end

    return nil
end

local function getVehiclePropertiesFromEsx(vehicle)
    local sharedObject = getEsxSharedObject()
    if type(sharedObject) == 'table' and type(sharedObject.Game) == 'table' and type(sharedObject.Game.GetVehicleProperties) == 'function' then
        local ok, vehicleProps = callEsxVehicleInterfaceMethod(sharedObject.Game, 'GetVehicleProperties', vehicle)
        if ok and type(vehicleProps) == 'table' then
            return vehicleProps
        end
    end

    return nil
end

---@param xPlayer table|nil
---@return string
local function getVehiclePlayerIdentifier(xPlayer)
    if type(xPlayer) == 'table' and type(xPlayer.identifier) == 'string' and xPlayer.identifier ~= '' then
        return xPlayer.identifier
    end

    local method = xPlayer and xPlayer.getIdentifier
    if type(method) == 'function' then
        local ok, identifier = pcall(method, xPlayer)
        if ok and type(identifier) == 'string' and identifier ~= '' then
            return identifier
        end

        ok, identifier = pcall(method)
        if ok and type(identifier) == 'string' and identifier ~= '' then
            return identifier
        end
    end

    return ''
end

---@param result any
---@return boolean
local function didDatabaseWriteSucceed(result)
    if result == nil or result == false then
        return false
    end

    if type(result) == 'table' then
        return true
    end

    if result == true then
        return true
    end

    local numericResult = tonumber(result)
    if numericResult ~= nil then
        return numericResult > 0
    end

    return false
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

---@param value any
---@return string
local function trimVehicleLookupValue(value)
    if type(value) == 'string' then
        return value:gsub("^%s+", ""):gsub("%s+$", "")
    end

    if value == nil then
        return ''
    end

    return tostring(value)
end

---@param value any
---@return string
local function resolveStoredEsxIdentifier(value)
    local identifier = trimVehicleLookupValue(value)
    if identifier == '' then
        return ''
    end

    if not Database or not tableExists('users') or not columnExists('users', 'identifier') then
        return identifier
    end

    local function fetchStoredIdentifier(queryValue)
        if queryValue == '' then
            return ''
        end

        local exactRow = Database.fetchSingle("SELECT identifier FROM users WHERE identifier = ? LIMIT 1", { queryValue })
        local exactIdentifier = trimVehicleLookupValue(exactRow and exactRow.identifier)
        if exactIdentifier ~= '' then
            return exactIdentifier
        end

        local charRow = Database.fetchSingle(
            "SELECT identifier FROM users WHERE identifier LIKE ? ORDER BY identifier ASC LIMIT 1",
            { ('char%%:%s'):format(queryValue) }
        )
        return trimVehicleLookupValue(charRow and charRow.identifier)
    end

    local resolved = fetchStoredIdentifier(identifier)
    if resolved ~= '' then
        return resolved
    end

    local strippedLicense = identifier:match('^license:(.+)$')
    if strippedLicense then
        resolved = fetchStoredIdentifier(strippedLicense)
        if resolved ~= '' then
            return resolved
        end
    end

    return identifier
end

---@type fun(playerId: number|string): string
local getRuntimeVehicleLicenseIdentifier

---@param playerId number|string
---@param xPlayer table|nil
---@param explicitIdentifier string|nil
---@return string
local function resolveVehicleOwnerIdentifier(playerId, xPlayer, explicitIdentifier)
    local providedIdentifier = resolveStoredEsxIdentifier(explicitIdentifier)
    if providedIdentifier ~= '' then
        return providedIdentifier
    end

    local playerIdentifier = resolveStoredEsxIdentifier(getVehiclePlayerIdentifier(xPlayer))
    if playerIdentifier ~= '' then
        return playerIdentifier
    end

    local bridgeIdentifier = ''
    if Bridge and Bridge.GetIdentifier then
        bridgeIdentifier = resolveStoredEsxIdentifier(Bridge.GetIdentifier(tonumber(playerId) or playerId))
        if bridgeIdentifier ~= '' then
            return bridgeIdentifier
        end
    end

    return resolveStoredEsxIdentifier(getRuntimeVehicleLicenseIdentifier(playerId))
end

---@param values table
---@param seen table<string, boolean>
---@param value any
local function appendUniqueVehicleLookupValue(values, seen, value)
    local trimmedValue = trimVehicleLookupValue(value)
    if trimmedValue == '' or seen[trimmedValue] then
        return
    end

    seen[trimmedValue] = true
    values[#values + 1] = trimmedValue
end

---@param values table
---@param seen table<string, boolean>
---@param value any
local function appendEsxVehicleIdentifierVariants(values, seen, value)
    local identifier = trimVehicleLookupValue(value)
    if identifier == '' then
        return
    end

    appendUniqueVehicleLookupValue(values, seen, identifier)

    local charIdentifier = identifier:match('^char%d+:(.+)$')
    if charIdentifier then
        appendUniqueVehicleLookupValue(values, seen, charIdentifier)
        identifier = charIdentifier
    end

    local strippedLicense = identifier:match('^license:(.+)$')
    if strippedLicense then
        appendUniqueVehicleLookupValue(values, seen, strippedLicense)
        return
    end

    if not identifier:find(':', 1, true) then
        appendUniqueVehicleLookupValue(values, seen, ('license:%s'):format(identifier))
    end
end

---@param playerId number|string
---@return string
getRuntimeVehicleLicenseIdentifier = function(playerId)
    local numericPlayerId = tonumber(playerId)
    if not numericPlayerId or not GetPlayerName(numericPlayerId) then
        return ''
    end

    local identifiers = GetPlayerIdentifiers(numericPlayerId)
    for i = 1, #identifiers do
        local identifier = trimVehicleLookupValue(identifiers[i])
        if identifier:find('license:', 1, true) == 1 then
            return identifier
        end
    end

    return ''
end

---@param playerId number|string
---@param isOffline boolean
---@return table
local function getEsxVehicleOwnerCandidates(playerId, isOffline)
    local ownerCandidates = {}
    local seenOwners = {}

    if not isOffline then
        local xPlayer = getVehicleXPlayer(playerId)
        appendEsxVehicleIdentifierVariants(ownerCandidates, seenOwners, resolveVehicleOwnerIdentifier(playerId, xPlayer))
        appendEsxVehicleIdentifierVariants(ownerCandidates, seenOwners, getVehiclePlayerIdentifier(xPlayer))
        appendEsxVehicleIdentifierVariants(ownerCandidates, seenOwners, getRuntimeVehicleLicenseIdentifier(playerId))
        return ownerCandidates
    end

    local lookupIdentifier = playerId
    if type(lookupIdentifier) == 'number' then
        local rows = Database.fetchAll("SELECT identifier FROM users WHERE id = ? LIMIT 1", { lookupIdentifier }) or {}
        lookupIdentifier = rows[1] and rows[1].identifier or ''
    end

    appendEsxVehicleIdentifierVariants(ownerCandidates, seenOwners, resolveStoredEsxIdentifier(lookupIdentifier))
    appendEsxVehicleIdentifierVariants(ownerCandidates, seenOwners, lookupIdentifier)
    return ownerCandidates
end

---@param ownerCandidates table
---@return table
local function fetchEsxVehicleRows(ownerCandidates)
    local rows = {}
    local seenRows = {}

    for i = 1, #ownerCandidates do
        local result = Database.fetchAll("SELECT * FROM owned_vehicles WHERE owner = ?", { ownerCandidates[i] }) or {}
        for j = 1, #result do
            local row = result[j]
            local rowKey = row.id and ('id:%s'):format(tostring(row.id)) or ('plate:%s'):format(trimVehicleLookupValue(row.plate))
            if not seenRows[rowKey] then
                seenRows[rowKey] = true
                rows[#rows + 1] = row
            end
        end
    end

    return rows
end

---@param vehicle table
---@return table
local function mapEsxVehicleRow(vehicle)
    local vehicleData = {}
    if type(vehicle.vehicle) == 'string' and vehicle.vehicle ~= '' then
        local ok, decodedVehicleData = pcall(json.decode, vehicle.vehicle)
        if ok and type(decodedVehicleData) == 'table' then
            vehicleData = decodedVehicleData
        end
    end

    local isStored = vehicle.stored == 1 or vehicle.stored == true or vehicle.garage_name ~= nil
    local model = vehicleData.model or vehicle.model or vehicle.vehicle

    return {
        id = vehicle.id,
        model = model,
        name = model,
        plate = vehicle.plate,
        stored = isStored,
        state = isStored and "garage" or "out",
        garage = vehicle.garage_name or "Unknown",
        fuel = 100,
        engine = 100,
        body = 100,
        stats = {
            fuel = 100,
            health = 100,
            speed = 0
        }
    }
end

--- Get player vehicles (ESX Framework).
---@param playerId number|string Player ID or identifier (for offline, pass the identifier)
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerVehicles(playerId, isOffline)
    local vehicles = {}

    local ownerCandidates = getEsxVehicleOwnerCandidates(playerId, isOffline)
    if #ownerCandidates == 0 then
        return vehicles
    end

    local result = fetchEsxVehicleRows(ownerCandidates)
    for i = 1, #result do
        vehicles[#vehicles + 1] = mapEsxVehicleRow(result[i])
    end

    return vehicles
end

--- Give a vehicle to a player (ESX Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleModel string
---@param isOffline boolean Whether this is an offline operation
---@param targetIdentifier string|nil Explicit ESX identifier to assign to (for multi-character)
---@return boolean, string
function Bridge.GiveVehicle(targetId, vehicleModel, isOffline, targetIdentifier, customPlate, garageName)
    if not targetId or not vehicleModel then 
        return false, "Invalid input data"
    end
    
    if type(vehicleModel) ~= "string" or vehicleModel == "" then
        return false, "Invalid vehicle model"
    end

    if not isOffline then
        targetId = tonumber(targetId)
        if not targetId then
            return false, "Invalid player ID"
        end
    end
    
    local identifier = targetIdentifier or ""
    local requestedPlate = trimVehicleLookupValue(customPlate):upper()
    local plate = requestedPlate ~= "" and requestedPlate:sub(1, 8) or GenerateRandomPlate()
    local vehicleHash = GetHashKey(vehicleModel)
    
    if not isOffline then
        if not GetPlayerName(targetId) then
            return false, "Player not found"
        end
        
        local ESX = getEsxSharedObject()
        if not ESX then
            return false, "ESX not found"
        end
        
        local xPlayer = getVehicleXPlayer(targetId)
        if not xPlayer then
            return false, "Player data not found"
        end
        
        identifier = resolveVehicleOwnerIdentifier(targetId, xPlayer, identifier)
        if not identifier or identifier == "" then
            return false, "Player identifier not found"
        end
        
        local vehicleData = {}
        xpcall(function()
            vehicleData = {model = vehicleHash, plate = plate}
        end, function(err)
            print("^1[ERROR] Failed to create vehicle data: " .. tostring(err) .. "^7")
        end)
        
        local vehicleDataJson = "{}"
        xpcall(function()
            vehicleDataJson = json.encode(vehicleData)
        end, function(err)
            print("^1[ERROR] Failed to encode vehicle data: " .. tostring(err) .. "^7")
            vehicleDataJson = "{\"model\":" .. vehicleHash .. ",\"plate\":\"" .. plate .. "\"}"
        end)
        
        local success = false
        local result = nil
        
        xpcall(function()
            if Database and Database.execute then
                local hasGarageColumn = columnExists('owned_vehicles', 'garage_name')
                if hasGarageColumn then
                    result = Database.execute(
                        "INSERT INTO owned_vehicles (owner, plate, vehicle, stored, garage_name) VALUES (?, ?, ?, ?, ?)",
                        { identifier, plate, vehicleDataJson, 1, trimVehicleLookupValue(garageName) ~= '' and trimVehicleLookupValue(garageName) or 'Unknown' }
                    )
                else
                    result = Database.execute("INSERT INTO owned_vehicles (owner, plate, vehicle, stored) VALUES (?, ?, ?, ?)", {
                        identifier,
                        plate,
                        vehicleDataJson,
                        1
                    })
                end
                
                print("^3[DEBUG] Database.execute result (ESX): " .. tostring(result) .. " (type: " .. type(result) .. ")^7")
                if type(result) == "table" then
                    print("^3[DEBUG] Table result (ESX), contents: " .. json.encode(result) .. "^7")
                    success = true 
                else
                    success = didDatabaseWriteSucceed(result)
                end
            else
                print("^1[ERROR] Database module not available^7")
            end
        end, function(err)
            print("^1[ERROR] SQL error in GiveVehicle (ESX): " .. tostring(err) .. "^7")
        end)
        
        if success then
            if targetId and GetPlayerName(targetId) then
                TriggerClientEvent('esx:showNotification', targetId, "You received a new vehicle: " .. vehicleModel)
                TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', targetId, plate)
            end
            return true, plate
        else
            return false, "Database operation failed (ESX): " .. tostring(result)
        end
    else
        -- Offline insert by identifier
        local ident = targetIdentifier or targetId
        if type(ident) == 'number' then
            local res = Database.fetchAll("SELECT identifier FROM users WHERE id = ?", { ident })
            if res and res[1] then ident = res[1].identifier end
        end
        ident = resolveStoredEsxIdentifier(ident)
        if not ident or ident == '' then return false, "Missing identifier for offline give" end
        local vehicleDataJson = json.encode({ model = vehicleHash, plate = plate })
        local ok
        if Database and Database.execute then
            if columnExists('owned_vehicles', 'garage_name') then
                ok = Database.execute(
                    "INSERT INTO owned_vehicles (owner, plate, vehicle, stored, garage_name) VALUES (?, ?, ?, ?, ?)",
                    { ident, plate, vehicleDataJson, 1, trimVehicleLookupValue(garageName) ~= '' and trimVehicleLookupValue(garageName) or 'Unknown' }
                )
            else
                ok = Database.execute("INSERT INTO owned_vehicles (owner, plate, vehicle, stored) VALUES (?, ?, ?, ?)", { ident, plate, vehicleDataJson, 1 })
            end
        end
        if didDatabaseWriteSucceed(ok) then
            return true, plate
        end
        return false, "DB insert failed"
    end
    
    return false, "Failed to add vehicle to database"
end

--- Get all available vehicles from ESX framework shared data
---@return table
function Bridge.GetAllVehicles()
    local vehicles = {}
    
    print("^3[DEBUG] Getting vehicles for ESX framework^7")
    
    local success, result = pcall(function()
        local config = getEsxVehicleConfig()
        return config and config.Vehicles or nil
    end)
    
    if success and result then
        for model, vehicleData in pairs(result) do
            local category = vehicleData.category or 'other'
            local name = vehicleData.name or model
            
            table.insert(vehicles, {
                name = name,
                model = model,
                category = category,
                brand = vehicleData.brand or 'Unknown',
                price = vehicleData.price or 0,
                hash = vehicleData.hash or GetHashKey(model),
                icon = Bridge.GetVehicleIcon(category)
            })
        end
    else
        print("^1[ERROR] Failed to get ESX vehicles^7")
        -- Fallback vehicles for ESX
        local fallbackVehicles = {
            ['adder'] = { name = 'Adder', category = 'super', brand = 'Truffade' },
            ['zentorno'] = { name = 'Zentorno', category = 'super', brand = 'Pegassi' },
            ['sultan'] = { name = 'Sultan', category = 'sports', brand = 'Karin' },
            ['police'] = { name = 'Police Car', category = 'emergency', brand = 'Vapid' },
            ['ambulance'] = { name = 'Ambulance', category = 'emergency', brand = 'Brute' },
            ['sanchez'] = { name = 'Sanchez', category = 'motorcycles', brand = 'Maibatsu' },
            ['bmx'] = { name = 'BMX', category = 'cycles', brand = 'Unknown' }
        }
        
        for model, vehicleData in pairs(fallbackVehicles) do
            table.insert(vehicles, {
                name = vehicleData.name,
                model = model,
                category = vehicleData.category,
                brand = vehicleData.brand,
                price = 0,
                hash = GetHashKey(model),
                icon = Bridge.GetVehicleIcon(vehicleData.category)
            })
        end
    end
    
    print("^2[SUCCESS] Loaded " .. #vehicles .. " vehicles from ESX framework^7")
    return vehicles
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
    
    return icons[category] or 'fa-car-side'
end

--- Set a player as the owner of a vehicle (ESX Framework).
---@param playerId number
---@param vehicleNetId number
---@return boolean
function Bridge.SetVehicleOwner(playerId, vehicleNetId)
    if not playerId or not vehicleNetId then 
        return false
    end
    
    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    
    if not DoesEntityExist(vehicle) then
        return false
    end
    
    local vehicleProps = {}
    local plate = GetVehicleNumberPlateText(vehicle)
    local model = GetEntityModel(vehicle)
    
    -- Get ESX vehicle properties
    local success = pcall(function()
        local resolvedProps = getVehiclePropertiesFromEsx(vehicle)
        if resolvedProps then
            vehicleProps = resolvedProps
        else
            error('Vehicle properties unavailable')
        end
    end)
    
    if not success then
        vehicleProps = {model = model, plate = plate}
    end
    
    local xPlayer = getVehicleXPlayer(playerId)
    
    if xPlayer then
        local identifier = getVehiclePlayerIdentifier(xPlayer)
        
        local result = Database.execute("INSERT INTO owned_vehicles (owner, plate, vehicle, stored) VALUES (?, ?, ?, ?)", {
            identifier,
            plate,
            json.encode(vehicleProps),
            1
        })
        
        if didDatabaseWriteSucceed(result) then
            Bridge.GiveVehicleKeys(playerId, plate)
            return true
        end
    end
    
    return false
end

--- Give vehicle keys to a player (ESX Framework).
---@param playerId number
---@param plate string
function Bridge.GiveVehicleKeys(playerId, plate)
    if not playerId or not plate then return end
    
    TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', playerId, plate)
end

--- Delete a player's vehicle (ESX Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleId number|nil
---@param vehiclePlate string|nil
---@param isOffline boolean Whether this is an offline operation
---@return boolean, string
function Bridge.DeleteVehicleForPlayer(targetId, vehicleId, vehiclePlate, isOffline)
    if not targetId or (not vehicleId and not vehiclePlate) then
        return false, "Invalid input data"
    end

    local numericVehicleId = tonumber(vehicleId)
    local trimmedPlate = trimVehicleLookupValue(vehiclePlate)

    if numericVehicleId and numericVehicleId > 0 then
        local result = Database.execute("DELETE FROM owned_vehicles WHERE id = ?", { numericVehicleId })
        local succeeded = didDatabaseWriteSucceed(result)
        return succeeded, succeeded and "Vehicle deleted successfully" or "Failed to delete vehicle"
    end

    if trimmedPlate == '' then
        return false, "Invalid vehicle plate"
    end

    local vehicleRow = Database.fetchSingle(
        "SELECT id FROM owned_vehicles WHERE UPPER(TRIM(plate)) = UPPER(?) LIMIT 1",
        { trimmedPlate }
    )

    if not vehicleRow or not vehicleRow.id then
        return false, "Vehicle not found"
    end

    local result = Database.execute("DELETE FROM owned_vehicles WHERE id = ?", { vehicleRow.id })
    local succeeded = didDatabaseWriteSucceed(result)
    return succeeded, succeeded and "Vehicle deleted successfully" or "Failed to delete vehicle"
end

--- Update a player's vehicle plate (ESX Framework).
---@param targetId number|string
---@param oldPlate string
---@param newPlate string
---@return boolean, string
function Bridge.UpdateVehiclePlateForPlayer(targetId, oldPlate, newPlate)
    local trimmedOldPlate = tostring(oldPlate or ''):gsub("^%s+", ""):gsub("%s+$", "")
    local trimmedNewPlate = tostring(newPlate or ''):gsub("^%s+", ""):gsub("%s+$", "")
    if trimmedOldPlate == '' or trimmedNewPlate == '' then
        return false, 'Invalid plate data'
    end

    local ownerCandidates = getEsxVehicleOwnerCandidates(targetId, false)
    if #ownerCandidates == 0 then
        ownerCandidates = getEsxVehicleOwnerCandidates(targetId, true)
    end

    local existing = nil
    local rows = #ownerCandidates > 0 and fetchEsxVehicleRows(ownerCandidates) or {}

    for i = 1, #rows do
        local row = rows[i]
        if tostring(row.plate or ''):gsub("^%s+", ""):gsub("%s+$", "") == trimmedOldPlate then
            existing = row
            break
        end
    end

    if not existing then
        local fallbackRows = Database.fetchAll(
            "SELECT id, plate, vehicle FROM owned_vehicles WHERE plate = ? LIMIT 1",
            { trimmedOldPlate }
        ) or {}
        existing = fallbackRows[1]
    end

    if not existing then
        return false, 'Vehicle not found in database'
    end

    local vehicleData = {}
    if type(existing.vehicle) == 'string' and existing.vehicle ~= '' then
        local ok, parsed = pcall(json.decode, existing.vehicle)
        if ok and type(parsed) == 'table' then
            vehicleData = parsed
        end
    end
    vehicleData.plate = trimmedNewPlate

    local result = Database.execute(
        "UPDATE owned_vehicles SET plate = ?, vehicle = ? WHERE id = ?",
        { trimmedNewPlate, json.encode(vehicleData), existing.id }
    )

    if type(result) == 'table' then
        return true, 'Vehicle plate updated'
    end

    local succeeded = didDatabaseWriteSucceed(result)
    return succeeded, succeeded and 'Vehicle plate updated' or 'Failed to update vehicle plate'
end
