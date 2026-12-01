---@param data table
RegisterNetEvent('peleg-admin:client:receiveDashboardData', function(data)
    if data then
        SendNUIMessage({ action = 'updateDashboardData', dashboardData = data })
    end
end)

--- NUI callback: uses getServerStats (same proven callback as Players page).
--- cb is called inside the callback so the fetch stays open until data arrives.
---@param _ any
---@param cb function
RegisterNUICallback('refreshDashboardData', function(_, cb)
    Callbacks.TriggerServerCallback('getServerStats', function(serverInfo)
        if type(serverInfo) == "table" then
            SendNUIMessage({ action = 'updateDashboardData', dashboardData = { serverInfo = serverInfo } })
            SendNUIMessage({ action = 'updateServerInfo', serverInfo = serverInfo })
        end
        cb({ status = "ok" })
    end)
    TriggerServerEvent('peleg-admin:server:getDashboardData')
end)

RegisterNUICallback('clearArea', function(data, cb)
    if not data.size then
        cb({ status = "error", message = "Missing area size" })
        return
    end

    TriggerServerEvent('peleg-admin:server:clearArea', data.size)
    cb({ status = "ok" })
end)

RegisterNUICallback('setTime', function(data, cb)
    if not data.hour or not data.minute then
        cb({ status = "error", message = "Missing time parameters" })
        return
    end

    TriggerServerEvent('peleg-admin:server:setTime', data.hour, data.minute)
    cb({ status = "ok" })
end)

RegisterNUICallback('setWeather', function(data, cb)
    if not data.weather then
        cb({ status = "error", message = "Missing weather parameter" })
        return
    end

    TriggerServerEvent('peleg-admin:server:setWeather', data.weather)
    cb({ status = "ok" })
end)

RegisterNUICallback('spawnVehicle', function(data, cb)
    print(json.encode(data))
    if not data.model then
        cb({ status = "error", message = "Missing vehicle model" })
        return
    end

    TriggerServerEvent('peleg-admin:server:spawnVehicle', data.model)
    cb({ status = "ok" })
end)

RegisterNUICallback('restartServer', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:restartServer', function(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Server restart initiated', 'warning')
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to restart server: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end)
end)

RegisterNUICallback('announceMessage', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:announceMessage', function(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Announcement sent successfully', 'success')
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to send announcement: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.message)
end)

--> [Events] <--
RegisterNetEvent('peleg-admin:client:announcement', function(data)
    local message = type(data) == "table" and data.message or data
    SendNUIMessage({ action = 'announcement', message = message })
    PlaySoundFrontend(-1, "CONFIRM_BEEP", "HUD_MINI_GAME_SOUNDSET", true)
end)



RegisterNetEvent('peleg-admin:client:setWeather', function(weather)
    TriggerServerEvent("qb-weathersync:server:setWeather", weather)
    ClearOverrideWeather()
    ClearWeatherTypePersist()
    SetWeatherTypePersist(weather)
    SetWeatherTypeNow(weather)
    SetWeatherTypeNowPersist(weather)
end)

function CalculateTransitionSpeed(hours, mins)
    local current_total_seconds = (GetClockHours() * 3600) + (GetClockMinutes() * 60) + GetClockSeconds()
    local target_total_seconds = (hours * 3600) + (mins * 60) + (0)
    local time_difference = math.abs(target_total_seconds - current_total_seconds)

    if time_difference <= 3600 then      --1 hour.
        return 5
    elseif time_difference <= 21600 then --6 hours.
        return 10
    elseif time_difference <= 43200 then --12 hours.
        return 15
    else                                 --12+ hours.
        return 20
    end
end

function SmoothChangeTime(data, transition_speed)
    local current_total_seconds = (GetClockHours() * 3600) + (GetClockMinutes() * 60) + GetClockSeconds()
    local target_total_seconds = (data.hours * 3600) + (data.mins * 60) + (data.seconds or 0)

    if target_total_seconds < current_total_seconds then
        target_total_seconds = target_total_seconds + 86400
    end

    local start_time = GetGameTimer()
    while GetGameTimer() - start_time < (transition_speed * 1000) do
        local progress = (GetGameTimer() - start_time) / (transition_speed * 1000)
        local total_seconds = (current_total_seconds + ((target_total_seconds - current_total_seconds) * progress)) %
        86400

        local hours = math.floor(total_seconds / 3600) % 24
        local mins = math.floor((total_seconds % 3600) / 60) % 60
        local seconds = math.floor(total_seconds % 60)

        NetworkOverrideClockTime(hours, mins, seconds)
        Wait(0)
    end
    NetworkOverrideClockTime(data.hours, data.mins, data.seconds or 0)
end

RegisterNetEvent('peleg-admin:client:syncTime', function(hour, minute)
    TriggerServerEvent("qb-weathersync:server:setTime", hour, minute)
    SmoothChangeTime({ hours = hour, mins = minute, seconds = 0 }, CalculateTransitionSpeed(hour, minute))
end)



RegisterNetEvent('peleg-admin:client:clearArea', function(areaSize, adminCoords)
    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)
    
    -- Use admin coords if provided, otherwise use player coords
    local centerCoords = adminCoords or playerCoords
    
    CreateThread(function()
        local deletedCount = 0
        
        if areaSize >= 999999 then
            -- Clear entire map on client side
            
            -- Clear all vehicles
            for vehicle in EnumerateVehicles() do
                if DoesEntityExist(vehicle) then
                    -- Don't delete the player's current vehicle
                    if vehicle ~= GetVehiclePedIsIn(playerPed, false) then
                        SetEntityAsMissionEntity(vehicle, true, true)
                        DeleteVehicle(vehicle)
                        deletedCount = deletedCount + 1
                    end
                end
                Wait(0)
            end
            
            -- Clear all peds (except players and player ped)
            for ped in EnumeratePeds() do
                if DoesEntityExist(ped) and ped ~= playerPed and not IsPedAPlayer(ped) then
                    SetEntityAsMissionEntity(ped, true, true)
                    DeletePed(ped)
                    deletedCount = deletedCount + 1
                end
                Wait(0)
            end
            
            -- Clear all objects
            for object in EnumerateObjects() do
                if DoesEntityExist(object) then
                    SetEntityAsMissionEntity(object, true, true)
                    DeleteObject(object)
                    deletedCount = deletedCount + 1
                end
                Wait(0)
            end
            
        else
            -- Clear specific area
            
            -- Clear vehicles in area
            for vehicle in EnumerateVehicles() do
                if DoesEntityExist(vehicle) then
                    local vehicleCoords = GetEntityCoords(vehicle)
                    local distance = #(centerCoords - vehicleCoords)
                    if distance <= areaSize and vehicle ~= GetVehiclePedIsIn(playerPed, false) then
                        SetEntityAsMissionEntity(vehicle, true, true)
                        DeleteVehicle(vehicle)
                        deletedCount = deletedCount + 1
                    end
                end
                Wait(0)
            end
            
            -- Clear peds in area
            for ped in EnumeratePeds() do
                if DoesEntityExist(ped) and ped ~= playerPed and not IsPedAPlayer(ped) then
                    local pedCoords = GetEntityCoords(ped)
                    local distance = #(centerCoords - pedCoords)
                    if distance <= areaSize then
                        SetEntityAsMissionEntity(ped, true, true)
                        DeletePed(ped)
                        deletedCount = deletedCount + 1
                    end
                end
                Wait(0)
            end
            
            -- Clear objects in area
            for object in EnumerateObjects() do
                if DoesEntityExist(object) then
                    local objectCoords = GetEntityCoords(object)
                    local distance = #(centerCoords - objectCoords)
                    if distance <= areaSize then
                        SetEntityAsMissionEntity(object, true, true)
                        DeleteObject(object)
                        deletedCount = deletedCount + 1
                    end
                end
                Wait(0)
            end
        end
        
        print("Client cleared " .. deletedCount .. " entities")
    end)
end)

-- Helper functions for enumeration
function EnumerateVehicles()
    return coroutine.wrap(function()
        local handle, vehicle = FindFirstVehicle()
        local success
        repeat
            coroutine.yield(vehicle)
            success, vehicle = FindNextVehicle(handle)
        until not success
        EndFindVehicle(handle)
    end)
end

function EnumeratePeds()
    return coroutine.wrap(function()
        local handle, ped = FindFirstPed()
        local success
        repeat
            coroutine.yield(ped)
            success, ped = FindNextPed(handle)
        until not success
        EndFindPed(handle)
    end)
end

function EnumerateObjects()
    return coroutine.wrap(function()
        local handle, object = FindFirstObject()
        local success
        repeat
            coroutine.yield(object)
            success, object = FindNextObject(handle)
        until not success
        EndFindObject(handle)
    end)
end
