RegisterNUICallback('removeWarning', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:removeWarning', function(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Warning removed successfully', 'success')
            SendNUIMessage({
                action = 'refreshPlayerHistory',
                playerId = data.playerId
            })
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to remove warning: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.playerId, data.warningIndex)
end)


RegisterNUICallback('getPlayerHistory', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getPlayerHistory', function(response)
        if response.status == "ok" then
            SendNUIMessage({
                action = 'updatePlayerHistory',
                history = {
                    warnings = response.warnings or {},
                    bans = response.bans or {},
                    kicks = response.kicks or {},
                    adminJail = response.adminJail or { active = nil, history = {} },
                    comserve = response.comserve or { active = nil, history = {} }
                }
            })
        else
            TriggerEvent('peleg-admin:client:notify',
                'Failed to get player history: ' .. (response.message or 'Unknown error'), 'error')
        end
        cb(response)
    end, data.playerId, data.isOffline, data.identifier)
end)


RegisterNUICallback('removeBan', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:removeBan', function(response)
        if response.status == "ok" then
            TriggerEvent('peleg-admin:client:notify', 'Ban removed successfully', 'success')
            SendNUIMessage({
                action = 'refreshPlayerHistory',
                playerId = data.playerId
            })
        else
            TriggerEvent('peleg-admin:client:notify', 'Failed to remove ban: ' .. (response.message or 'Unknown error'),
                'error')
        end
        cb(response)
    end, data.playerId, data.banIndex, data.identifier)
end)


RegisterNUICallback('kickPlayer', function(data, cb)
    if not data.playerId then
        cb({ status = "error", message = "No player ID provided" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:kickPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId, data.reason)
end)

RegisterNUICallback('banPlayer', function(data, cb)
    data = data or {}

    local identifier = data.identifier
    local identifiersPayload = type(data.identifiers) == 'table' and data.identifiers or nil
    if (not identifier or identifier == '') and identifiersPayload then
        identifier = identifiersPayload.license or identifiersPayload.steam or identifiersPayload.discord
    end

    if (not identifier or identifier == '') and not data.playerId then
        cb({ status = "error", message = "Missing identifier or player id" })
        return
    end

    if not data.reason then
        cb({ status = "error", message = "Missing reason" })
        return
    end

    local duration = data.duration or 0
    local targetId = data.playerId

    Callbacks.TriggerServerCallback('peleg-admin:banPlayer', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, identifier, data.reason, duration, targetId, identifiersPayload)
end)

RegisterNUICallback('warnPlayer', function(data, cb)
    local playerId = tonumber(data.playerId)
    local reason = tostring(data.reason or '')
    local duration = tonumber(data.duration or 0) or 0
    local durationType = tostring(data.durationType or 'permanent')
    Callbacks.TriggerServerCallback('peleg-admin:warnPlayer', function(response)
        if response and response.status == "ok" then
            cb({ status = "ok" })
        else
            cb({ status = "error", message = (response and response.message) or 'Failed to warn player' })
        end
    end, playerId, reason, duration, durationType)
end)


RegisterNUICallback('sendMessage', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:sendMessage', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, data.playerId, data.message)
end)

RegisterNUICallback('adminJail', function(data, cb)
    TriggerServerEvent('peleg-admin:server:adminJail', tonumber(data.playerId), tonumber(data.hours) or 1,
        tostring(data.reason or 'No reason'))
    cb({ status = 'ok' })
end)

RegisterNUICallback('adminUnjail', function(data, cb)
    TriggerServerEvent('peleg-admin:server:adminUnjail', tonumber(data.playerId))
    cb({ status = 'ok' })
end)

RegisterNUICallback('adminJailPlayer', function(data, cb)
    local playerId = tonumber(data.playerId)
    local reason = tostring(data.reason or 'No reason')
    local durationRaw = data.duration
    local durationMinutes = 0

    if type(durationRaw) == 'number' then
        durationMinutes = durationRaw
    elseif type(durationRaw) == 'string' then
        if durationRaw == 'permanent' then
            durationMinutes = 0
        else
            local unit = durationRaw:sub(-1)
            local value = tonumber(durationRaw:sub(1, -2)) or 0
            if unit == 'm' then
                durationMinutes = value
            elseif unit == 'h' then
                durationMinutes = value * 60
            elseif unit == 'd' then
                durationMinutes = value * 24 * 60
            end
        end
    end

    local hours = durationMinutes > 0 and (durationMinutes / 60) or 0

    TriggerServerEvent('peleg-admin:server:adminJail', playerId, hours, reason)
    cb({ status = 'ok' })
end)

RegisterNUICallback('jailPlayer', function(data, cb)
    if data.action == 'jail' then
        TriggerServerEvent('peleg-admin:server:adminJail', tonumber(data.playerId), tonumber(data.duration) or 1, tostring(data.reason or 'No reason'))
    elseif data.action == 'unjail' then
        TriggerServerEvent('peleg-admin:server:adminUnjail', tonumber(data.playerId))
    end
    cb({ status = 'ok' })
end)

RegisterNUICallback('comservePlayer', function(data, cb)
    local playerId = tonumber(data.playerId)
    local reason = tostring(data.reason or 'No reason')
    local tasks = tonumber(data.tasks) or tonumber(data.duration) or 1
    local applyClothing = data.applyClothing == true

    Callbacks.TriggerServerCallback('peleg-admin:assignComserve', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, playerId, reason, tasks, applyClothing)
end)

RegisterNUICallback('removeComservePlayer', function(data, cb)
    local playerId = tonumber(data.playerId)
    local reason = tostring(data.reason or 'Removed by staff')

    Callbacks.TriggerServerCallback('peleg-admin:removeComserve', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, playerId, reason)
end)

RegisterNetEvent('peleg-admin:client:receiveWarning', function(warningData)
    local reason = warningData.reason
    local admin = warningData.admin
    local duration = warningData.duration
    local expirationTime = warningData.expirationTime
    local timestamp = warningData.timestamp
    local durationType = warningData.durationType
    local durationValue = warningData.durationValue

    local durationText = ""
    if duration == 'permanent' or durationType == 'permanent' or (not expirationTime and not durationValue) then
        durationText = "Permanent"
    elseif durationValue and durationType then
        if durationType == 'minutes' then
            durationText = durationValue .. (durationValue == 1 and " minute" or " minutes")
        elseif durationType == 'hours' then
            durationText = durationValue .. (durationValue == 1 and " hour" or " hours")
        elseif durationType == 'days' then
            durationText = durationValue .. (durationValue == 1 and " day" or " days")
        else
            durationText = "Unknown"
        end
    else
        durationText = "Unknown"
    end

    SendNUIMessage({
        action = 'showWarning',
        warning = {
            reason = reason,
            admin = admin,
            duration = durationText,
            timestamp = timestamp
        }
    })
end)

RegisterNetEvent('peleg-admin:client:receiveMessage', function(messageData)
    local message = messageData.message
    local admin = messageData.admin
    local timestamp = messageData.timestamp

    SendNUIMessage({
        action = 'showMessage',
        message = {
            content = message,
            admin = admin,
            timestamp = timestamp
        }
    })
end)
