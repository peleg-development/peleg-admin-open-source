local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'qb' then
    return
end

-- QB Framework Vehicle Bridge
-- Only load if QB framework is detected
if not (GetResourceState('qb-core') == 'started') then
    return
end

local success, QBCore = pcall(function() return exports['qb-core']:GetCoreObject() end)
if not success or not QBCore then
    return
end

---@param value any
---@return string
local function trimQBVehicleLookupValue(value)
    if type(value) == 'string' then
        return value:gsub("^%s+", ""):gsub("%s+$", "")
    end

    if value == nil then
        return ''
    end

    return tostring(value)
end

---@param value any
---@return number|nil
local function toQBVehicleNumber(value)
    local parsed = tonumber(value)
    if parsed then
        return parsed
    end

    return nil
end

---@param result any
---@return boolean
local function didQBVehicleDatabaseWriteSucceed(result)
    if result == nil or result == false then
        return false
    end

    if type(result) == 'table' then
        return true
    end

    local numericResult = tonumber(result)
    return numericResult ~= nil and numericResult > 0
end

---@param values table
---@param seen table<string, boolean>
---@param value any
local function appendUniqueQBVehicleLookupValue(values, seen, value)
    local trimmedValue = trimQBVehicleLookupValue(value)
    if trimmedValue == '' or seen[trimmedValue] then
        return
    end

    seen[trimmedValue] = true
    values[#values + 1] = trimmedValue
end

---@param values table
---@param seen table<string, boolean>
---@param value any
local function appendQBVehicleLicenseVariants(values, seen, value)
    local license = trimQBVehicleLookupValue(value)
    if license == '' then
        return
    end

    appendUniqueQBVehicleLookupValue(values, seen, license)

    local strippedLicense = license:match('^license:(.+)$')
    if strippedLicense then
        appendUniqueQBVehicleLookupValue(values, seen, strippedLicense)
        return
    end

    if not license:find(':', 1, true) then
        appendUniqueQBVehicleLookupValue(values, seen, ('license:%s'):format(license))
    end
end

---@param citizenIds table
---@param citizenSeen table<string, boolean>
---@param licenses table
---@param licenseSeen table<string, boolean>
---@param row table|nil
local function appendQBVehiclePlayerRow(citizenIds, citizenSeen, licenses, licenseSeen, row)
    if type(row) ~= 'table' then
        return
    end

    appendUniqueQBVehicleLookupValue(citizenIds, citizenSeen, row.citizenid)
    appendQBVehicleLicenseVariants(licenses, licenseSeen, row.license)
end

---@param playerId number|string
---@param isOffline boolean
---@return table, table
local function getQBVehicleLookupKeys(playerId, isOffline)
    local citizenIds = {}
    local citizenSeen = {}
    local licenses = {}
    local licenseSeen = {}

    if not isOffline then
        local numericPlayerId = tonumber(playerId)
        local player = numericPlayerId and QBCore.Functions.GetPlayer(numericPlayerId) or nil
        local playerData = player and player.PlayerData or nil

        appendUniqueQBVehicleLookupValue(citizenIds, citizenSeen, playerData and playerData.citizenid)
        appendUniqueQBVehicleLookupValue(citizenIds, citizenSeen, player and player.citizenid)
        appendQBVehicleLicenseVariants(licenses, licenseSeen, playerData and playerData.license)
        appendQBVehicleLicenseVariants(licenses, licenseSeen, player and player.license)

        if numericPlayerId and Bridge.GetIdentifier then
            appendQBVehicleLicenseVariants(licenses, licenseSeen, Bridge.GetIdentifier(numericPlayerId))
        end
    elseif type(playerId) == 'number' then
        local rows = Database.fetchAll("SELECT citizenid, license FROM players WHERE id = ? LIMIT 1", { tonumber(playerId) }) or {}
        appendQBVehiclePlayerRow(citizenIds, citizenSeen, licenses, licenseSeen, rows[1])
    else
        appendUniqueQBVehicleLookupValue(citizenIds, citizenSeen, playerId)
        appendQBVehicleLicenseVariants(licenses, licenseSeen, playerId)
    end

    for i = 1, #citizenIds do
        local rows = Database.fetchAll("SELECT citizenid, license FROM players WHERE citizenid = ? LIMIT 1", { citizenIds[i] }) or {}
        appendQBVehiclePlayerRow(citizenIds, citizenSeen, licenses, licenseSeen, rows[1])
    end

    for i = 1, #licenses do
        local rows = Database.fetchAll("SELECT citizenid, license FROM players WHERE license = ? LIMIT 1", { licenses[i] }) or {}
        appendQBVehiclePlayerRow(citizenIds, citizenSeen, licenses, licenseSeen, rows[1])
    end

    return citizenIds, licenses
end

---@param citizenIds table
---@param licenses table
---@return table
local function fetchQBVehicleRows(citizenIds, licenses)
    local rows = {}
    local seenRows = {}

    for i = 1, #citizenIds do
        local result = Database.fetchAll("SELECT * FROM player_vehicles WHERE citizenid = ?", { citizenIds[i] }) or {}
        for j = 1, #result do
            local row = result[j]
            local rowKey = row.id and ('id:%s'):format(tostring(row.id)) or ('plate:%s'):format(trimQBVehicleLookupValue(row.plate))
            if not seenRows[rowKey] then
                seenRows[rowKey] = true
                rows[#rows + 1] = row
            end
        end
    end

    for i = 1, #licenses do
        local result = Database.fetchAll("SELECT * FROM player_vehicles WHERE license = ?", { licenses[i] }) or {}
        for j = 1, #result do
            local row = result[j]
            local rowKey = row.id and ('id:%s'):format(tostring(row.id)) or ('plate:%s'):format(trimQBVehicleLookupValue(row.plate))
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
local function mapQBVehicleRow(vehicle)
    local vehicleData = {}
    local ok, decodedVehicleData = pcall(json.decode, vehicle.mods or "{}")
    if ok and type(decodedVehicleData) == 'table' then
        vehicleData = decodedVehicleData
    end

    local vehicleHealth = vehicleData.engineHealth and math.floor(vehicleData.engineHealth) or 1000
    local vehicleFuel = vehicleData.fuelLevel and math.floor(vehicleData.fuelLevel) or 100
    local isStored = vehicle.state == 1 or vehicle.state == true

    return {
        id = vehicle.id,
        model = vehicle.vehicle,
        name = vehicle.vehicle,
        plate = vehicle.plate,
        stored = isStored,
        state = isStored and "garage" or "out",
        garage = vehicle.garage or "Unknown",
        fuel = vehicleFuel,
        engine = math.floor(vehicleHealth / 10),
        body = math.floor(vehicleHealth / 10),
        stats = {
            fuel = vehicleFuel,
            health = math.floor(vehicleHealth / 10),
            speed = 0
        }
    }
end

--- Get player vehicles (QB Framework).
---@param playerId number|string Player ID or identifier (for offline, pass the identifier)
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerVehicles(playerId, isOffline)
    local vehicles = {}

    local citizenIds, licenses = getQBVehicleLookupKeys(playerId, isOffline)
    local result = fetchQBVehicleRows(citizenIds, licenses)
    for i = 1, #result do
        vehicles[#vehicles + 1] = mapQBVehicleRow(result[i])
    end

    return vehicles
end

--- Give a vehicle to a player (QB Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleModel string
---@param isOffline boolean Whether this is an offline operation
---@param targetCitizenId string|nil Explicit citizenid to assign to (for multi-character)
---@return boolean, string
function Bridge.GiveVehicle(targetId, vehicleModel, isOffline, targetCitizenId)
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
    
    local identifier = ""
    local citizenid = targetCitizenId or ""
    local plate = GenerateRandomPlate()
    local vehicleHash = GetHashKey(vehicleModel)
    
    if not isOffline then
        if not GetPlayerName(targetId) then
            return false, "Player not found"
        end
        
        if not QBCore then
            return false, "QBCore not found"
        end
        
        local Player = QBCore.Functions.GetPlayer(targetId)
        if not Player then
            return false, "Player data not found"
        end
        
        citizenid = citizenid ~= "" and citizenid or Player.PlayerData.citizenid
        identifier = GetPlayerIdentifiers(targetId)[1] or ""
        
        for _, id in ipairs(GetPlayerIdentifiers(targetId)) do
            if string.find(id, "license:") then
                identifier = id
                break
            end
        end
        
        if citizenid == "" then
            return false, "CitizenID not found"
        end
        
        local vehicleData = {
            model = vehicleHash,
            plate = plate,
            fuel = 100,
            engine = 1000,
            body = 1000,
            state = 1,
            garage = Config.DefualtGarage,
            mods = {}
        }
        
        local query = "INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        local params = {
            identifier,
            citizenid,
            vehicleModel,
            vehicleHash,
            json.encode(vehicleData.mods),
            plate,
            vehicleData.garage,
            vehicleData.state
        }
        
        local success = false
        local result = nil
        
        xpcall(function()
            if Database and Database.execute then
                result = Database.execute(query, params)
                print("^3[DEBUG] Database.execute result: " .. tostring(result) .. " (type: " .. type(result) .. ")^7")
                if type(result) == "table" then
                    print("^3[DEBUG] Table result, contents: " .. json.encode(result) .. "^7")
                    success = true 
                else
                    success = didQBVehicleDatabaseWriteSucceed(result)
                end
            else
                print("^1[ERROR] Database module not available^7")
            end
        end, function(err)
            print("^1[ERROR] SQL error in GiveVehicle: " .. tostring(err) .. "^7")
        end)
        
        if success then
            if targetId and GetPlayerName(targetId) then
                xpcall(function()
                    TriggerClientEvent('QBCore:Notify', targetId, "You received a new vehicle: " .. vehicleModel, "success")
                    if GetResourceState('qb-vehiclekeys') == 'started' then
                        exports['qb-vehiclekeys']:GiveKeys(targetId, plate)
                    elseif GetResourceState('qs-vehiclekeys') == 'started' then
                        TriggerEvent('qs-vehiclekeys:server:GiveKeys', plate, targetId)
                    else
                        TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', targetId, plate)
                    end
                end, function(err)
                    print("^1[ERROR] Failed to give keys: " .. tostring(err) .. "^7")
                end)
            end
            return true, plate
        else
            return false, "Database operation failed: " .. tostring(result)
        end
    else
        -- Offline insert by citizenid
        local citizen = targetCitizenId or targetId
        if not citizen or citizen == '' then
            return false, "Missing citizenid for offline give"
        end
        if type(citizen) == 'number' then
            local res = Database.fetchAll("SELECT citizenid FROM players WHERE id = ?", { citizen })
            if res and res[1] then citizen = res[1].citizenid end
        end
        local licRow = Database.fetchAll("SELECT license FROM players WHERE citizenid = ?", { citizen })
        local lic = licRow and licRow[1] and licRow[1].license or ""
        if citizen == '' then return false, "CitizenID not found" end
        local vehicleData = {
            model = vehicleHash,
            plate = plate,
            fuel = 100,
            engine = 1000,
            body = 1000,
            state = 1,
            garage = Config.DefualtGarage,
            mods = {}
        }
        local query = "INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        local params = { lic, citizen, vehicleModel, vehicleHash, json.encode(vehicleData.mods), plate, vehicleData.garage, vehicleData.state }
        local ok = Database and Database.execute and Database.execute(query, params)
        if didQBVehicleDatabaseWriteSucceed(ok) then
            return true, plate
        end

        return false, "DB insert failed"
    end
    
    return false, "Failed to add vehicle to database"
end

--- Get all available vehicles from QB framework shared data
---@return table
function Bridge.GetAllVehicles()
    local vehicles = {}
    
    print("^3[DEBUG] Getting vehicles for QB framework^7")
    
    local success, result = pcall(function()
        return QBCore.Shared.Vehicles
    end)
    
    if success and result then
        for model, vehicleData in pairs(result) do
            local category = vehicleData.category or 'other'
            local brand = vehicleData.brand or 'Unknown'
            local name = vehicleData.name or model
            
            table.insert(vehicles, {
                name = name,
                model = model,
                category = category,
                brand = brand,
                price = vehicleData.price or 0,
                hash = vehicleData.hash or GetHashKey(model),
                icon = Bridge.GetVehicleIcon(category)
            })
        end
    else
        print("^1[ERROR] Failed to get QBCore vehicles^7")
        -- Fallback vehicles for QB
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
    
    print("^2[SUCCESS] Loaded " .. #vehicles .. " vehicles from QB framework^7")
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

--- Set a player as the owner of a vehicle (QB Framework).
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
    local modelName = GetDisplayNameFromVehicleModel(model)
    
    -- Get QB vehicle properties
    local success = pcall(function()
        vehicleProps = QBCore.Functions.GetVehicleProperties(vehicle)
    end)
    
    if not success then
        vehicleProps = {}
    end
    
    local Player = QBCore.Functions.GetPlayer(playerId)
    
    if Player then
        local citizenid = Player.PlayerData.citizenid
        local identifier = Bridge.GetIdentifier(playerId) or ""
        
        local result = Database.execute("INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, state, garage) VALUES (?, ?, ?, ?, ?, ?, ?, ?)", {
            identifier,
            citizenid,
            modelName,
            model,
            json.encode(vehicleProps or {}),
            plate,
            0,
            'pillbox'
        })
        
        if didQBVehicleDatabaseWriteSucceed(result) then
            Bridge.GiveVehicleKeys(playerId, plate)
            return true
        end
    end
    
    return false
end

--- Give vehicle keys to a player (QB Framework).
---@param playerId number
---@param plate string
function Bridge.GiveVehicleKeys(playerId, plate)
    if not playerId or not plate then return end
    
    xpcall(function()
        if GetResourceState('qb-vehiclekeys') == 'started' then
            exports['qb-vehiclekeys']:GiveKeys(playerId, plate)
        elseif GetResourceState('qs-vehiclekeys') == 'started' then
            TriggerEvent('qs-vehiclekeys:server:GiveKeys', plate, playerId)
        else
            TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', playerId, plate)
        end
    end, function(err)
        print("^1[ERROR] Failed to give keys: " .. tostring(err) .. "^7")
    end)
end

--- Delete a player's vehicle (QB Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleId number|nil
---@param vehiclePlate string|nil
---@param isOffline boolean Whether this is an offline operation
---@return boolean, string
function Bridge.DeleteVehicleForPlayer(targetId, vehicleId, vehiclePlate, isOffline)
    if not targetId or (not vehicleId and not vehiclePlate) then
        return false, "Invalid input data"
    end

    local numericVehicleId = toQBVehicleNumber(vehicleId)
    local identifier = ""
    local citizenid = ""
    local query = ""
    local params = {}
    local result

    -- Get player identifiers
    if not isOffline then
        local Player = QBCore.Functions.GetPlayer(tonumber(targetId))
        if Player then
            citizenid = Player.PlayerData.citizenid
            identifier = Bridge.GetIdentifier(tonumber(targetId) or targetId) or ""
        end
    else
        -- For offline players, assume targetId is the citizenid or identifier
        if type(targetId) == "string" then
            if string.find(targetId, "license:") then
                identifier = targetId
                -- Try to get citizenid from license
                local playerResult = Database.fetchAll("SELECT citizenid FROM players WHERE license = ?", {identifier})
                if playerResult and playerResult[1] then
                    citizenid = playerResult[1].citizenid
                end
            else
                citizenid = targetId
                -- Try to get license from citizenid
                local playerResult = Database.fetchAll("SELECT license FROM players WHERE citizenid = ?", {citizenid})
                if playerResult and playerResult[1] then
                    identifier = playerResult[1].license
                end
            end
        end
    end

    if numericVehicleId and numericVehicleId > 0 then
        query = "DELETE FROM player_vehicles WHERE id = ?"
        params = { numericVehicleId }
    else
        query = "DELETE FROM player_vehicles WHERE plate = ? AND (citizenid = ? OR license = ?)"
        params = { vehiclePlate, citizenid, identifier }
    end
    
    result = Database.execute(query, params)
    if didQBVehicleDatabaseWriteSucceed(result) then
        return true, "Vehicle deleted successfully"
    end

    if not numericVehicleId or numericVehicleId <= 0 then
        result = Database.execute("DELETE FROM player_vehicles WHERE plate = ?", { vehiclePlate })
        if didQBVehicleDatabaseWriteSucceed(result) then
            return true, "Vehicle deleted successfully"
        end
    end

    return false, "Failed to delete vehicle"
end
