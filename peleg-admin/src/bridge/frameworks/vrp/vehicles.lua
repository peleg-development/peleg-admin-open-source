local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'vrp' then
    return
end

-- VRP Framework Vehicle Bridge
-- Only load if VRP framework is detected
if GetResourceState('vrp') == 'started' and not vRP and type(_G.PelegEnsureVrp) == 'function' then
    pcall(_G.PelegEnsureVrp, false)
end

if not (GetResourceState('vrp') == 'started' and vRP) then
    return
end

local schemaTableCache = {}
local schemaColumnCache = {}
local vehicleStorageCache

local function trimValue(value)
    if value == nil then
        return ""
    end
    return tostring(value):gsub("^%s+", ""):gsub("%s+$", "")
end

local function resolveTableName(tableName)
    if schemaTableCache[tableName] ~= nil then
        return schemaTableCache[tableName] or nil
    end
    if not Database or not Database.fetchSingle then
        schemaTableCache[tableName] = false
        return nil
    end

    local row = Database.fetchSingle([[
        SELECT TABLE_NAME
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = DATABASE() AND LOWER(TABLE_NAME) = LOWER(?)
        LIMIT 1
    ]], { tableName })

    local resolvedName = type(row) == "table" and (row.TABLE_NAME or row.table_name or row.Table_Name) or nil
    schemaTableCache[tableName] = resolvedName or false
    return resolvedName
end

local function tableExists(tableName)
    return resolveTableName(tableName) ~= nil
end

local function columnExists(tableName, columnName)
    local resolvedTableName = resolveTableName(tableName) or tableName
    schemaColumnCache[resolvedTableName] = schemaColumnCache[resolvedTableName] or {}
    if schemaColumnCache[resolvedTableName][columnName] ~= nil then
        return schemaColumnCache[resolvedTableName][columnName]
    end
    if not tableExists(resolvedTableName) or not Database or not Database.scalar then
        schemaColumnCache[resolvedTableName][columnName] = false
        return false
    end

    local count = tonumber(Database.scalar([[
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
    ]], { resolvedTableName, columnName })) or 0

    local exists = count > 0
    schemaColumnCache[resolvedTableName][columnName] = exists
    return exists
end

local function normalizeGarageName(rawGarage)
    local configuredGarage = trimValue(Config and Config.DefualtGarage)
    local garageName = trimValue(rawGarage)

    if garageName == "" or string.lower(garageName) == "legion square" then
        if configuredGarage ~= "" then
            return configuredGarage
        end
    end

    if garageName ~= "" then
        return garageName
    end

    if configuredGarage ~= "" then
        return configuredGarage
    end

    return "garage"
end

local function normalizePlate(rawPlate)
    local plate = trimValue(rawPlate):upper():gsub("%s+", "")
    if plate == "" then
        plate = GenerateRandomPlate()
    end
    return plate:sub(1, 8)
end

local function sanitizePlate(rawPlate)
    return trimValue(rawPlate):upper():gsub("%s+", ""):sub(1, 8)
end

local function resolveVehicleType(vehicleModel)
    local modelName = trimValue(vehicleModel)
    if modelName == "" then
        return "car"
    end

    if type(GetVehicleClassFromName) == "function" then
        local ok, vehicleClass = pcall(GetVehicleClassFromName, GetHashKey(modelName))
        if ok then
            vehicleClass = tonumber(vehicleClass)
            if vehicleClass == 14 then
                return "boat"
            end
            if vehicleClass == 15 or vehicleClass == 16 then
                return "air"
            end
        end
    end

    return "car"
end

local function resolveVehicleStorage()
    if vehicleStorageCache ~= nil then
        return vehicleStorageCache or nil
    end

    local bwGarageTable = resolveTableName("BW_Garage") or resolveTableName("bw_garage")
    if bwGarageTable
        and columnExists(bwGarageTable, "user_id")
        and columnExists(bwGarageTable, "veh_model")
        and columnExists(bwGarageTable, "veh_type")
        and columnExists(bwGarageTable, "veh_plate")
        and columnExists(bwGarageTable, "garage") then
        vehicleStorageCache = {
            kind = "bw_garage",
            tableName = bwGarageTable
        }
        return vehicleStorageCache
    end

    local vrpVehicleTable = resolveTableName("vrp_user_vehicles")
    if vrpVehicleTable
        and columnExists(vrpVehicleTable, "user_id")
        and columnExists(vrpVehicleTable, "vehicle")
        and columnExists(vrpVehicleTable, "plate") then
        vehicleStorageCache = {
            kind = "vrp_user_vehicles",
            tableName = vrpVehicleTable
        }
        return vehicleStorageCache
    end

    vehicleStorageCache = false
    return nil
end

local function resolveVehicleUserId(targetId, isOffline)
    if not targetId then
        return nil
    end

    if not isOffline then
        local serverId = tonumber(targetId)
        if not serverId then
            return nil
        end
        local ok, userId = pcall(vRP.getUserId, { serverId })
        if ok and userId ~= nil then
            return tonumber(userId) or userId
        end
        return nil
    end

    local userId = tonumber(targetId)
    if userId and userId > 0 then
        return math.floor(userId)
    end

    return nil
end

local function decodeVehiclePayload(rawVehicle, fallbackPlate)
    local modelName = trimValue(rawVehicle)
    local plate = trimValue(fallbackPlate)

    if type(rawVehicle) == "string" and rawVehicle ~= "" then
        local ok, parsed = pcall(json.decode, rawVehicle)
        if ok and type(parsed) == "table" then
            modelName = trimValue(parsed.model or parsed.vehicle or parsed.name or modelName)
            plate = trimValue(parsed.plate or plate)
        end
    end

    modelName = modelName ~= "" and modelName or "unknown"
    plate = plate ~= "" and plate or "UNKNOWN"
    return modelName, plate
end

local function encodeVehiclePayload(vehicleModel, plate)
    return json.encode({
        model = vehicleModel,
        plate = plate
    })
end

local function normalizeLegacyVehicleRow(vehicle)
    local modelName, plate = decodeVehiclePayload(vehicle and vehicle.vehicle, vehicle and vehicle.plate)
    local stored = (vehicle and (vehicle.stored == 1 or vehicle.stored == true)) or false

    return {
        id = vehicle and vehicle.id or nil,
        model = modelName,
        name = modelName,
        plate = plate,
        stored = stored,
        state = stored and "garage" or "out",
        garage = vehicle and (vehicle.garage_name or vehicle.garage) or "Unknown",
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

local function normalizeBwGarageRow(vehicle)
    local modelName = trimValue(vehicle and vehicle.veh_model)
    local plate = trimValue(vehicle and vehicle.veh_plate)
    local garageName = trimValue(vehicle and vehicle.garage)
    local stored = garageName ~= ""

    if modelName == "" then
        modelName = "unknown"
    end
    if plate == "" then
        plate = "UNKNOWN"
    end

    return {
        id = vehicle and (vehicle.id or vehicle.veh_plate or vehicle.veh_model) or nil,
        model = modelName,
        name = modelName,
        plate = plate,
        stored = stored,
        state = stored and "garage" or "out",
        garage = stored and garageName or "Unknown",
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

local function insertOwnedVehicle(storage, userId, vehicleModel, plate, garageName)
    if not storage or not userId or vehicleModel == "" or plate == "" then
        return false
    end
    if not Database or not Database.execute then
        return false
    end

    if storage.kind == "bw_garage" then
        local query = ("INSERT INTO `%s` (user_id, veh_model, veh_type, veh_plate, garage) VALUES (?, ?, ?, ?, ?)"):format(storage.tableName)
        local result = Database.execute(query, {
            userId,
            vehicleModel,
            resolveVehicleType(vehicleModel),
            plate,
            garageName
        })
        return type(result) == "table" or (result and result > 0)
    end

    local result = Database.execute(
        ("INSERT INTO `%s` (user_id, vehicle, plate) VALUES (?, ?, ?)"):format(storage.tableName),
        { userId, encodeVehiclePayload(vehicleModel, plate), plate }
    )

    return type(result) == "table" or (result and result > 0)
end

--- Get player vehicles (VRP Framework).
---@param playerId number|string Player ID or identifier (for offline, pass the identifier)
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerVehicles(playerId, isOffline)
    local vehicles = {}

    local userId = resolveVehicleUserId(playerId, isOffline)
    local storage = resolveVehicleStorage()
    if not userId or not Database or not storage then
        return vehicles
    end

    local rows = Database.fetchAll(
        ("SELECT * FROM `%s` WHERE user_id = ?"):format(storage.tableName),
        { userId }
    ) or {}

    for _, vehicle in ipairs(rows) do
        if storage.kind == "bw_garage" then
            vehicles[#vehicles + 1] = normalizeBwGarageRow(vehicle)
        else
            vehicles[#vehicles + 1] = normalizeLegacyVehicleRow(vehicle)
        end
    end

    return vehicles
end

--- Give a vehicle to a player (VRP Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleModel string
---@param isOffline boolean Whether this is an offline operation
---@param targetUserId string|nil Explicit vRP user id to assign to (for multi-character servers that store by char)
---@param requestedPlate string|nil
---@param requestedGarage string|nil
---@return boolean, string
function Bridge.GiveVehicle(targetId, vehicleModel, isOffline, targetUserId, requestedPlate, requestedGarage)
    if not targetId or not vehicleModel then 
        return false, "Invalid input data"
    end
    
    vehicleModel = trimValue(vehicleModel)
    if type(vehicleModel) ~= "string" or vehicleModel == "" then
        return false, "Invalid vehicle model"
    end

    if not isOffline then
        targetId = tonumber(targetId)
        if not targetId then
            return false, "Invalid player ID"
        end
    end
    
    local storage = resolveVehicleStorage()
    if not storage then
        return false, "No supported vRP vehicle table found"
    end

    local plate = normalizePlate(requestedPlate)
    local garageName = normalizeGarageName(requestedGarage)
    local userId = targetUserId or resolveVehicleUserId(targetId, isOffline)
    if not userId then
        return false, isOffline and "Missing user id for offline give" or "User ID not found"
    end

    local success = insertOwnedVehicle(storage, userId, vehicleModel, plate, garageName)
    if not success then
        return false, "Database operation failed"
    end

    if not isOffline and tonumber(targetId) and GetPlayerName(tonumber(targetId)) then
        TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', tonumber(targetId), plate)
    end

    return true, plate
end

--- Get all available vehicles from VRP framework shared data
---@return table
function Bridge.GetAllVehicles()
    local vehicles = {}
    
    print("^3[DEBUG] Getting vehicles for VRP framework^7")
    
    local success, result = pcall(function()
        -- Try to get vehicles from vRP config
        if vRP and vRP.vehicle_groups then
            return vRP.vehicle_groups
        elseif vRP and vRP.vehicles then
            return vRP.vehicles
        else
            -- Return fallback if no vRP vehicles found
            return nil
        end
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
        print("^1[ERROR] Failed to get vRP vehicles, using fallback^7")
        -- Fallback vehicles for vRP
        local fallbackVehicles = {
            ['adder'] = { name = 'Adder', category = 'super', brand = 'Truffade' },
            ['zentorno'] = { name = 'Zentorno', category = 'super', brand = 'Pegassi' },
            ['sultan'] = { name = 'Sultan', category = 'sports', brand = 'Karin' },
            ['police'] = { name = 'Police Car', category = 'emergency', brand = 'Vapid' },
            ['ambulance'] = { name = 'Ambulance', category = 'emergency', brand = 'Brute' },
            ['sanchez'] = { name = 'Sanchez', category = 'motorcycles', brand = 'Maibatsu' },
            ['bmx'] = { name = 'BMX', category = 'cycles', brand = 'Unknown' },
            ['buzzard2'] = { name = 'Buzzard', category = 'helicopters', brand = 'Nagasaki' },
            ['luxor'] = { name = 'Luxor', category = 'planes', brand = 'Buckingham' },
            ['rhino'] = { name = 'Rhino Tank', category = 'military', brand = 'Unknown' },
            ['flatbed'] = { name = 'Flatbed', category = 'industrial', brand = 'MTL' },
            ['benson'] = { name = 'Benson', category = 'commercial', brand = 'Vapid' },
            ['faggio'] = { name = 'Faggio', category = 'motorcycles', brand = 'Pegassi' },
            ['insurgent'] = { name = 'Insurgent', category = 'military', brand = 'HVY' }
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
    
    print("^2[SUCCESS] Loaded " .. #vehicles .. " vehicles from VRP framework^7")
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

--- Set a player as the owner of a vehicle (VRP Framework).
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
    
    local plate = normalizePlate(GetVehicleNumberPlateText(vehicle))
    local model = GetEntityModel(vehicle)
    local modelName = trimValue(GetDisplayNameFromVehicleModel(model))
    local storage = resolveVehicleStorage()

    local userId = resolveVehicleUserId(playerId, false)

    if userId and storage and insertOwnedVehicle(storage, userId, modelName, plate, normalizeGarageName(nil)) then
        Bridge.GiveVehicleKeys(playerId, plate)
        return true
    end

    return false
end

--- Give vehicle keys to a player (VRP Framework).
---@param playerId number
---@param plate string
function Bridge.GiveVehicleKeys(playerId, plate)
    if not playerId or not plate then return end
    GiveVehicleKeys(plate, playerId)
    TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', playerId, plate)
end

--- Delete a player's vehicle (VRP Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleId number|nil
---@param vehiclePlate string|nil
---@param isOffline boolean Whether this is an offline operation
---@return boolean, string
function Bridge.DeleteVehicleForPlayer(targetId, vehicleId, vehiclePlate, isOffline)
    if not targetId or (not vehicleId and not vehiclePlate) then
        return false, "Invalid input data"
    end

    local userId = resolveVehicleUserId(targetId, isOffline)
    local storage = resolveVehicleStorage()
    local query = ""
    local params = {}
    local result

    if not Database or not Database.execute then
        return false, "Database module not available"
    end
    if not storage then
        return false, "No supported vRP vehicle table found"
    end

    if vehicleId and vehicleId > 0 and columnExists(storage.tableName, "id") then
        query = ("DELETE FROM `%s` WHERE id = ?"):format(storage.tableName)
        params = { vehicleId }
    else
        if not userId then
            return false, "User ID not found"
        end
        if storage.kind == "bw_garage" then
            query = ("DELETE FROM `%s` WHERE veh_plate = ? AND user_id = ?"):format(storage.tableName)
        else
            query = ("DELETE FROM `%s` WHERE plate = ? AND user_id = ?"):format(storage.tableName)
        end
        params = { sanitizePlate(vehiclePlate), userId }
    end

    result = Database.execute(query, params)

    local success = type(result) == "table" or (result and result > 0)
    return success, success and "Vehicle deleted successfully" or "Failed to delete vehicle"
end
