---@class PlayerCountHistory
---@field labels string[]
---@field data number[]
---@field lastSampleAt number
---@field maxSamples number
local PlayerCountHistory = { labels = {}, data = {}, lastSampleAt = 0, maxSamples = 1440 }

---@type number
local ServerStartTime = os.time()

---@param totalSeconds number
---@return string
local function formatServerUptime(totalSeconds)
    if not totalSeconds or totalSeconds < 0 then totalSeconds = 0 end
    local days = math.floor(totalSeconds / 86400)
    local hours = math.floor((totalSeconds % 86400) / 3600)
    local minutes = math.floor((totalSeconds % 3600) / 60)
    return string.format("%dd %dh %dm", days, hours, minutes)
end

---@return string
local function currentTimeLabel()
    local s = os.date('%H:%M')
    return tostring(s)
end

---@param count number
local function pushPlayerSample(count)
    local label = currentTimeLabel()
    local lastIdx = #PlayerCountHistory.labels
    if lastIdx > 0 and PlayerCountHistory.labels[lastIdx] == label then
        PlayerCountHistory.data[lastIdx] = count
        PlayerCountHistory.lastSampleAt = os.time()
        return
    end
    table.insert(PlayerCountHistory.labels, label)
    table.insert(PlayerCountHistory.data, count)
    PlayerCountHistory.lastSampleAt = os.time()
    if #PlayerCountHistory.labels > PlayerCountHistory.maxSamples then
        table.remove(PlayerCountHistory.labels, 1)
        table.remove(PlayerCountHistory.data, 1)
    end
end

CreateThread(function()
    while true do
        local count = #GetPlayers()
        pushPlayerSample(count)
        Wait(60 * 1000)
    end
end)

---@param query string
---@param params table
---@return table|nil
local function safeFetchAll(query, params)
    if not Database or not Database.fetchAll then
        return nil
    end

    local ok, result = pcall(Database.fetchAll, query, params or {})
    if not ok or type(result) ~= "table" then
        return nil
    end

    return result
end

---@return number
local function getActiveBansCount()
    local rows = safeFetchAll("SELECT COUNT(*) as count FROM peleg_bans", {})
    if rows and rows[1] and rows[1].count ~= nil then
        return tonumber(rows[1].count) or 0
    end

    return 0
end

---@return table[]
local function getRecentActivity()
    local recentActivity = {}
    local logs = safeFetchAll("SELECT * FROM peleg_admin_logs ORDER BY created DESC LIMIT 8", {})
    if not logs then
        return recentActivity
    end

    for _, log in ipairs(logs) do
        if log and log.id then
            local createdAt = tonumber(log.created) or os.time()
            table.insert(recentActivity, {
                id = log.id,
                action = log.action or "unknown",
                target = log.target or "",
                admin = log.admin_name or "System",
                reason = log.details or "",
                timestamp = createdAt * 1000
            })
        end
    end

    return recentActivity
end

---@return table
local function cloneHistoryData()
    local labels = {}
    local data = {}

    for idx, value in ipairs(PlayerCountHistory.labels) do
        labels[idx] = value
    end

    for idx, value in ipairs(PlayerCountHistory.data) do
        data[idx] = value
    end

    return {
        labels = labels,
        data = data
    }
end

---@return table
local function buildDashboardData()
    local playerCount = #GetPlayers()
    local maxClients = GetConvarInt("sv_maxclients", 32)
    local serverName = GetConvar("sv_hostname", "FiveM Server")
    local resourceCount = GetNumResources()
    local uptimeSeconds = math.max(0, os.time() - ServerStartTime)

    return {
        serverInfo = {
            players = playerCount,
            maxPlayers = maxClients,
            uptime = formatServerUptime(uptimeSeconds),
            activeBans = getActiveBansCount(),
            resourceCount = resourceCount,
            cpu = math.random(1, 15),
            memory = math.random(20, 80),
            fps = 60,
            serverName = serverName,
            framework = "Standalone",
            version = "1.0.0"
        },
        recentActivity = getRecentActivity(),
        playerCountData = cloneHistoryData(),
        performanceData = {
            labels = { "00:00", "06:00", "12:00", "18:00", "24:00" },
            cpu = { 5, 8, 12, 10, math.random(1, 15) },
            memory = { 25, 35, 50, 45, math.random(20, 80) },
            fps = { 60, 60, 58, 59, 60 }
        },
        adminStats = {}
    }
end

Callbacks.RegisterServerCallback('peleg-admin:restartServer', function(source, cb)
    local src = source
    if not Permissions.has_permission(src, 'server.restart') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to restart the server.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local adminIdentifier = Bridge.GetIdentifier(src)
    local adminName = GetPlayerName(src)

    if Database then
        Database.LogAdminAction(adminIdentifier, adminName, 'server_restart', nil, 'Server restart initiated')
    end

    TriggerClientEvent('peleg-admin:client:notify', src, 'Server restart initiated. All players will be disconnected.',
        'warning')

    SetTimeout(3000, function()
        os.exit(0)
    end)

    cb({ status = "ok" })
end)

Callbacks.RegisterServerCallback('peleg-admin:announceMessage', function(source, cb, message)
    local src = source
    if not Permissions.has_permission(src, 'server.announce') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to send announcements.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    if not message or message == "" then
        cb({ status = "error", message = "Message cannot be empty" })
        return
    end

    local adminIdentifier = Bridge.GetIdentifier(src)
    local adminName = GetPlayerName(src)

    TriggerClientEvent('peleg-admin:client:announcement', -1, {
        message = message,
        showHeader = true,
        playSoundEffect = true
    })

    if Database then
        Database.LogAdminAction(adminIdentifier, adminName, 'announce', nil, message)
    end

    TriggerClientEvent('peleg-admin:client:notify', src, 'Announcement sent successfully', 'success')

    cb({ status = "ok" })
end)

RegisterNetEvent('peleg-admin:server:getDashboardData', function()
    local src = source
    if not Permissions.has_permission(src, 'admin.menu') then return end
    local ok, payload = pcall(buildDashboardData)
    if not ok or type(payload) ~= "table" then
        payload = {
            serverInfo = {
                players = #GetPlayers(),
                maxPlayers = GetConvarInt("sv_maxclients", 32),
                uptime = "0d 0h 0m",
                activeBans = 0,
                resourceCount = GetNumResources(),
                cpu = 0,
                memory = 0,
                fps = 60,
                serverName = GetConvar("sv_hostname", "FiveM Server"),
                framework = "Standalone",
                version = "1.0.0"
            },
            recentActivity = {},
            playerCountData = { labels = {}, data = {} },
            performanceData = { labels = {}, cpu = {}, memory = {}, fps = {} },
            adminStats = {}
        }
    end

    TriggerClientEvent('peleg-admin:client:receiveDashboardData', src, payload)
end)

Callbacks.RegisterServerCallback('peleg-admin:getDashboardData', function(source, cb)
    if not Permissions.has_permission(source, 'admin.menu') then
        cb(false, nil, 'No permission')
        return
    end
    local ok, payload = pcall(buildDashboardData)
    if not ok or type(payload) ~= "table" then
        cb(false, nil, 'Failed to build dashboard data')
        return
    end

    cb(true, payload)
end)


Callbacks.RegisterServerCallback('peleg-admin:requestLocalCleanup', function(src, cb, kind)
    if not Permissions.has_permission(src, 'dev.clear_area') then return cb(false) end
    if kind ~= 'vehicles' and kind ~= 'peds' and kind ~= 'objects' and kind ~= 'all' then return cb(false) end
    -- Quick-menu cleanup covers only entities streamed to the staff member.
    TriggerClientEvent('peleg-admin:client:clearArea', src, 999999, nil, kind)
    Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'clear_area', nil,
        'Requested local cleanup: ' .. kind)
    cb(true)
end)

RegisterNetEvent('peleg-admin:server:clearArea', function(size)
    local src = source
    if not Permissions.has_permission(src, 'dev.clear_area') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to clear area.', 'error')
        return
    end

    local adminIdentifier = GetPlayerIdentifiers(src)[1]
    local adminName = GetPlayerName(src)
    local adminCoords = GetEntityCoords(GetPlayerPed(src))
    
    if size == 'all' then
        -- Delete all server-side entities across the entire map
        local allVehicles = GetAllVehicles()
        local allPeds = GetAllPeds()
        local allObjects = GetAllObjects()
        
        local deletedCount = 0
        
        -- Delete all vehicles
        for i = 1, #allVehicles do
            local vehicle = allVehicles[i]
            if DoesEntityExist(vehicle) then
                -- Don't delete player vehicles
                local driver = GetPedInVehicleSeat(vehicle, -1)
                if driver == 0 or not IsPedAPlayer(driver) then
                    DeleteEntity(vehicle)
                    deletedCount = deletedCount + 1
                end
            end
        end
        
        -- Delete all peds (except players)
        for i = 1, #allPeds do
            local ped = allPeds[i]
            if DoesEntityExist(ped) and not IsPedAPlayer(ped) then
                DeleteEntity(ped)
                deletedCount = deletedCount + 1
            end
        end
        
        -- Delete all objects
        for i = 1, #allObjects do
            local object = allObjects[i]
            if DoesEntityExist(object) then
                DeleteEntity(object)
                deletedCount = deletedCount + 1
            end
        end
        
        -- Trigger client-side cleanup for all players
        TriggerClientEvent('peleg-admin:client:clearArea', -1, 999999, adminCoords)
        Database.LogAdminAction(adminIdentifier, adminName, 'clear_area', nil, 'Cleared entire map - ' .. deletedCount .. ' entities deleted')
        TriggerClientEvent('peleg-admin:client:notify', src, 'Entire map cleared: ' .. deletedCount .. ' entities deleted', 'success')
    else
        local areaSize = tonumber(size) or 50
        local deletedCount = 0
        
        -- Get entities in area
        local allVehicles = GetAllVehicles()
        local allPeds = GetAllPeds()
        local allObjects = GetAllObjects()
        
        -- Delete vehicles in area
        for i = 1, #allVehicles do
            local vehicle = allVehicles[i]
            if DoesEntityExist(vehicle) then
                local vehicleCoords = GetEntityCoords(vehicle)
                local distance = #(adminCoords - vehicleCoords)
                if distance <= areaSize then
                    -- Don't delete player vehicles
                    local driver = GetPedInVehicleSeat(vehicle, -1)
                    if driver == 0 or not IsPedAPlayer(driver) then
                        DeleteEntity(vehicle)
                        deletedCount = deletedCount + 1
                    end
                end
            end
        end
        
        -- Delete peds in area (except players)
        for i = 1, #allPeds do
            local ped = allPeds[i]
            if DoesEntityExist(ped) and not IsPedAPlayer(ped) then
                local pedCoords = GetEntityCoords(ped)
                local distance = #(adminCoords - pedCoords)
                if distance <= areaSize then
                    DeleteEntity(ped)
                    deletedCount = deletedCount + 1
                end
            end
        end
        
        -- Delete objects in area
        for i = 1, #allObjects do
            local object = allObjects[i]
            if DoesEntityExist(object) then
                local objectCoords = GetEntityCoords(object)
                local distance = #(adminCoords - objectCoords)
                if distance <= areaSize then
                    DeleteEntity(object)
                    deletedCount = deletedCount + 1
                end
            end
        end
        
        -- Trigger client-side cleanup
        TriggerClientEvent('peleg-admin:client:clearArea', -1, areaSize, adminCoords)
        Database.LogAdminAction(adminIdentifier, adminName, 'clear_area', nil, 'Cleared area: ' .. areaSize .. 'm - ' .. deletedCount .. ' entities deleted')
        TriggerClientEvent('peleg-admin:client:notify', src, 'Area cleared: ' .. areaSize .. 'm - ' .. deletedCount .. ' entities deleted', 'success')
    end
end)

RegisterNetEvent('peleg-admin:server:setTime', function(hour, minute)
    local src = source
    if not Permissions.has_permission(src, 'server.time') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to set time.', 'error')
        return
    end

    local adminIdentifier = GetPlayerIdentifiers(src)[1]
    local adminName = GetPlayerName(src)

    TriggerClientEvent('peleg-admin:client:syncTime', -1, hour, minute)
    Database.LogAdminAction(adminIdentifier, adminName, 'Set Time', nil,
        string.format('Set time to %02d:%02d', hour, minute))
    TriggerClientEvent('peleg-admin:client:notify', src, 'Time set successfully', 'success')
end)

RegisterNetEvent('peleg-admin:server:setWeather', function(weather)
    local src = source
    if not Permissions.has_permission(src, 'server.weather') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to set weather.', 'error')
        return
    end

    local adminIdentifier = GetPlayerIdentifiers(src)[1]
    local adminName = GetPlayerName(src)

    TriggerClientEvent('peleg-admin:client:setWeather', -1, weather)
    Database.LogAdminAction(adminIdentifier, adminName, 'set_weather', nil, 'Set weather to: ' .. weather)
    TriggerClientEvent('peleg-admin:client:notify', src, 'Weather set to ' .. weather, 'success')
end)

RegisterNetEvent('peleg-admin:server:toggleGodmode', function()
    local src = source
    if not Permissions.has_permission(src, 'self.godmode') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to use godmode.', 'error')
        return
    end

    local adminIdentifier = GetPlayerIdentifiers(src)[1]
    local adminName = GetPlayerName(src)

    TriggerClientEvent('peleg-admin:client:toggleGodmode', src)
    Database.LogAdminAction(adminIdentifier, adminName, 'toggle_godmode', nil, 'Toggled godmode')
end)
