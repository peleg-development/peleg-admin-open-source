local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'qbx' then
    return
end

-- QBX Framework Vehicle Bridge
-- Only load if QBX framework is detected
if not (GetResourceState('qbx_core') == 'started') then
    return
end

---@param value any
---@return number|nil
local function toQBXVehicleNumber(value)
    local parsed = tonumber(value)
    if parsed then
        return parsed
    end

    return nil
end

---@param result any
---@return boolean
local function didQBXVehicleDatabaseWriteSucceed(result)
    if result == nil or result == false then
        return false
    end

    if type(result) == 'table' then
        return true
    end

    local numericResult = tonumber(result)
    return numericResult ~= nil and numericResult > 0
end

--- Get player vehicles (QBX Framework).
---@param playerId number|string Player ID or identifier (for offline, pass the identifier)
---@param isOffline boolean Whether player is offline
---@return table
function Bridge.GetPlayerVehicles(playerId, isOffline)
    local vehicles = {}

    if not isOffline then
        -- Online Vehicles
        local QBXCore = exports['qb-core']:GetCoreObject()
        local player = QBXCore.Functions.GetPlayer(tonumber(playerId))
        if player then
            local citizenid = player.citizenid or (player.PlayerData and player.PlayerData.citizenid)
            local result = Database.fetchAll("SELECT * FROM player_vehicles WHERE citizenid = ?", {citizenid})
            if result and #result > 0 then
                for _, vehicle in ipairs(result) do
                    local vehicleData = json.decode(vehicle.mods or "{}")
                    local vehicleHealth = vehicleData.engineHealth and math.floor(vehicleData.engineHealth) or 1000
                    local vehicleFuel = vehicleData.fuelLevel and math.floor(vehicleData.fuelLevel) or 100
                    table.insert(vehicles, {
                        id = vehicle.id,
                        model = vehicle.vehicle,
                        name = vehicle.vehicle, -- Add name field for UI compatibility
                        plate = vehicle.plate,
                        stored = (vehicle.state == 1 or vehicle.state == true),
                        state = (vehicle.state == 1 or vehicle.state == true) and "garage" or "out", -- Add state field for UI
                        garage = vehicle.garage or "Unknown",
                        fuel = vehicleFuel, -- Direct fuel field for UI
                        engine = math.floor(vehicleHealth / 10), -- Direct engine field for UI
                        body = math.floor(vehicleHealth / 10), -- Direct body field for UI (using same as engine for now)
                        stats = {
                            fuel = vehicleFuel,
                            health = math.floor(vehicleHealth / 10),
                            speed = 0
                        }
                    })
                end
            end
        end
    else
        -- Offline Vehicles
        local identifier = playerId
        local citizenid = identifier
        if type(citizenid) == 'number' then
            local result = Database.fetchAll("SELECT citizenid FROM players WHERE id = ?", {citizenid})
            if result and result[1] then
                citizenid = result[1].citizenid
            else
                return vehicles
            end
        end
        local result = Database.fetchAll("SELECT * FROM player_vehicles WHERE citizenid = ?", {citizenid})
        if result and #result > 0 then
            for _, vehicle in ipairs(result) do
                local vehicleData = json.decode(vehicle.mods or "{}")
                local vehicleHealth = vehicleData.engineHealth and math.floor(vehicleData.engineHealth) or 1000
                local vehicleFuel = vehicleData.fuelLevel and math.floor(vehicleData.fuelLevel) or 100
                table.insert(vehicles, {
                    id = vehicle.id,
                    model = vehicle.vehicle,
                    name = vehicle.vehicle, -- Add name field for UI compatibility
                    plate = vehicle.plate,
                    stored = (vehicle.state == 1 or vehicle.state == true),
                    state = (vehicle.state == 1 or vehicle.state == true) and "garage" or "out", -- Add state field for UI
                    garage = vehicle.garage or "Unknown",
                    fuel = vehicleFuel, -- Direct fuel field for UI
                    engine = math.floor(vehicleHealth / 10), -- Direct engine field for UI
                    body = math.floor(vehicleHealth / 10), -- Direct body field for UI (using same as engine for now)
                    stats = {
                        fuel = vehicleFuel,
                        health = math.floor(vehicleHealth / 10),
                        speed = 0
                    }
                })
            end
        end
    end

    return vehicles
end

--- Give a vehicle to a player (QBX Framework).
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
        
        local QBXCore = exports['qb-core']:GetCoreObject()
        if not QBXCore then
            return false, "QBXCore not found"
        end
        
        local Player = QBXCore.Functions.GetPlayer(targetId)
        if not Player then
            return false, "Player data not found"
        end
        
        citizenid = citizenid ~= "" and citizenid or (Player.citizenid or (Player.PlayerData and Player.PlayerData.citizenid))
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
                    success = didQBXVehicleDatabaseWriteSucceed(result)
                end
            else
                print("^1[ERROR] Database module not available^7")
            end
        end, function(err)
            print("^1[ERROR] SQL error in GiveVehicle: " .. tostring(err) .. "^7")
        end)
        
        if success then
            if targetId and GetPlayerName(targetId) then
                TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', targetId, plate)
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
        local query = "INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
        local params = { lic, citizen, vehicleModel, vehicleHash, json.encode({}), plate, Config.DefualtGarage, 1 }
        local ok = Database and Database.execute and Database.execute(query, params)
        if didQBXVehicleDatabaseWriteSucceed(ok) then
            return true, plate
        end

        return false, "DB insert failed"
    end
    
    return false, "Failed to add vehicle to database"
end

--- Get all available vehicles from QBX framework shared data
---@return table
function Bridge.GetAllVehicles()
    local vehicles = {}
    
    print("^3[DEBUG] Getting vehicles for QBX framework^7")
    
    local success, result = pcall(function()
        local QBXCore = exports['qb-core']:GetCoreObject()
        return QBXCore.Shared.Vehicles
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
        print("^1[ERROR] Failed to get QBX vehicles^7")
        -- Fallback vehicles for QBX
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
    
    print("^2[SUCCESS] Loaded " .. #vehicles .. " vehicles from QBX framework^7")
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

--- Set a player as the owner of a vehicle (QBX Framework).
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
    
    -- Get QBX vehicle properties
    local success = pcall(function()
        local QBXCore = exports['qb-core']:GetCoreObject()
        vehicleProps = QBXCore.Functions.GetVehicleProperties(vehicle)
    end)
    
    if not success then
        vehicleProps = {}
    end
    
    local QBXCore = exports['qb-core']:GetCoreObject()
    local Player = QBXCore.Functions.GetPlayer(playerId)
    
    if Player then
        local citizenid = Player.citizenid or (Player.PlayerData and Player.PlayerData.citizenid)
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
        
        if didQBXVehicleDatabaseWriteSucceed(result) then
            Bridge.GiveVehicleKeys(playerId, plate)
            return true
        end
    end
    
    return false
end

--- Give vehicle keys to a player (QBX Framework).
---@param playerId number
---@param plate string
function Bridge.GiveVehicleKeys(playerId, plate)
    if not playerId or not plate then return end
    
    TriggerClientEvent('peleg-admin:client:receiveVehicleKeys', playerId, plate)
end

--- Delete a player's vehicle (QBX Framework).
---@param targetId number|string Player ID or citizenid/identifier for offline players
---@param vehicleId number|nil
---@param vehiclePlate string|nil
---@param isOffline boolean Whether this is an offline operation
---@return boolean, string
function Bridge.DeleteVehicleForPlayer(targetId, vehicleId, vehiclePlate, isOffline)
    if not targetId or (not vehicleId and not vehiclePlate) then
        return false, "Invalid input data"
    end

    local numericVehicleId = toQBXVehicleNumber(vehicleId)
    local identifier = ""
    local citizenid = ""
    local query = ""
    local params = {}
    local result

    -- Get player identifiers
    if not isOffline then
        local QBXCore = exports['qb-core']:GetCoreObject()
        local Player = QBXCore.Functions.GetPlayer(targetId)
        if Player then
            citizenid = Player.citizenid or (Player.PlayerData and Player.PlayerData.citizenid)
            identifier = Bridge.GetIdentifier(targetId) or ""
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
    local succeeded = didQBXVehicleDatabaseWriteSucceed(result)
    return succeeded, succeeded and "Vehicle deleted successfully" or "Failed to delete vehicle"
end
