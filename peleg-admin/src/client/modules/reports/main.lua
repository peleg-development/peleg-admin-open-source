Reports = {}

local function restoreFocusAfterReportChatClose()
    if NUI and NUI.IsOpen and NUI.IsOpen() then
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(false)
        return
    end

    if quickMenuOpen then
        SetNuiFocus(true, true)
        SetNuiFocusKeepInput(false)
        return
    end

    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
end

RegisterNetEvent('peleg-admin:client:openReportChat', function(reportState)
    SendNUIMessage({
        action = 'openReportChat',
        report = reportState or { active = false, messages = {} }
    })
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
end)

RegisterNetEvent('peleg-admin:client:reportChatState', function(reportState)
    SendNUIMessage({
        action = 'reportChatState',
        report = reportState or { active = false, messages = {} }
    })
end)

RegisterNetEvent('peleg-admin:client:reportChatMessage', function(messageData)
    SendNUIMessage({
        action = 'reportChatMessage',
        message = messageData or {}
    })
end)

RegisterNetEvent('peleg-admin:client:closeReportChat', function()
    SendNUIMessage({ action = 'closeReportChat' })
    restoreFocusAfterReportChatClose()
end)

RegisterNetEvent('peleg-admin:client:updateReports', function(reports)
    SendNUIMessage({
        action = 'updateReports',
        reports = reports or {}
    })
end)

RegisterNetEvent('peleg-admin:client:newReportAlert', function()
    SendNUIMessage({
        action = 'playReportSound'
    })
end)

RegisterNetEvent('peleg-admin:client:staffChatMessage', function(messageData)
    SendNUIMessage({
        action = 'staffChatMessage',
        sender = messageData and messageData.sender or 'Staff',
        senderId = messageData and messageData.senderId or 0,
        message = messageData and messageData.message or '',
        timestamp = messageData and messageData.timestamp or os.date('!%Y-%m-%dT%H:%M:%SZ')
    })
end)

RegisterNetEvent('peleg-admin:client:adminReportMessage', function(reportId, messageData)
    local senderType = messageData and messageData.senderType or 'player'
    local messageType = senderType == 'admin' and 'staff' or senderType
    SendNUIMessage({
        action = 'reportMessage',
        reportId = tonumber(reportId) or 0,
        sender = messageData and messageData.sender or 'System',
        senderId = 0,
        message = messageData and messageData.message or '',
        timestamp = messageData and messageData.timestamp or os.date('!%Y-%m-%dT%H:%M:%SZ'),
        type = messageType
    })
end)

RegisterNUICallback('reportChatSend', function(data, cb)
    local message = data and data.message or ''
    TriggerServerEvent('peleg-admin:server:reportChatSend', message)
    cb({ status = 'ok' })
end)

RegisterNUICallback('reportChatClose', function(data, cb)
    TriggerServerEvent('peleg-admin:server:reportChatClose')
    SendNUIMessage({ action = 'closeReportChat' })
    restoreFocusAfterReportChatClose()
    cb({ status = 'ok' })
end)

RegisterNUICallback('getAdminReports', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getAdminReports', function(response)
        if response and response.status == 'ok' then
            SendNUIMessage({ action = 'updateReports', reports = response.reports or {} })
            SendNUIMessage({ action = 'staffChatHistory', messages = response.staffChatMessages or {} })
        end
        cb(response or { status = 'error', message = 'No response from server' })
    end)
end)

RegisterNUICallback('claimReport', function(data, cb)
    local reportId = tonumber(data and data.reportId)
    if not reportId then
        cb({ status = 'error', message = 'Invalid report id' })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:claimReport', function(response)
        if response and response.status == 'ok' and response.reports then
            SendNUIMessage({ action = 'updateReports', reports = response.reports })
        end
        cb(response or { status = 'error', message = 'No response from server' })
    end, reportId)
end)

RegisterNUICallback('closeReport', function(data, cb)
    local reportId = tonumber(data and data.reportId)
    if not reportId then
        cb({ status = 'error', message = 'Invalid report id' })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:closeReport', function(response)
        if response and response.status == 'ok' and response.reports then
            SendNUIMessage({ action = 'updateReports', reports = response.reports })
        end
        cb(response or { status = 'error', message = 'No response from server' })
    end, reportId)
end)

RegisterNUICallback('sendReportMessage', function(data, cb)
    local reportId = tonumber(data and data.reportId)
    local message = data and data.message or ''
    if not reportId then
        cb({ status = 'error', message = 'Invalid report id' })
        return
    end

    TriggerServerEvent("reportsound")

    Callbacks.TriggerServerCallback('peleg-admin:sendReportMessage', function(response)
        if response and response.status == 'ok' and response.reports then
            SendNUIMessage({ action = 'updateReports', reports = response.reports })
        end
        cb(response or { status = 'error', message = 'No response from server' })
    end, reportId, message)
end)

RegisterNUICallback('sendStaffChatMessage', function(data, cb)
    local message = data and data.message or ''
    Callbacks.TriggerServerCallback('peleg-admin:sendStaffChatMessage', function(response)
        if response and response.status == 'ok' and response.staffChatMessages then
            SendNUIMessage({ action = 'staffChatHistory', messages = response.staffChatMessages })
        end
        cb(response or { status = 'error', message = 'No response from server' })
    end, message)
end)
