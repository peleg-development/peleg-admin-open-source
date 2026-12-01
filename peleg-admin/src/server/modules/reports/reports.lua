Reports = {}

local adminPositions = {}
local activeReports = {}
local staffChatMessages = {}

local MAX_REPORT_MESSAGE_LENGTH = 400
local MAX_STAFF_CHAT_MESSAGES = 200
local MAX_REPORT_HISTORY = 100
local reportWindows = {}

local function allowReportRequest(playerId)
    local now = GetGameTimer()
    local window = reportWindows[playerId]
    if not window or now < window.start or now - window.start >= 10000 then
        window = { start = now, count = 0 }
        reportWindows[playerId] = window
    end
    if window.count >= 5 then
        if window.count == 5 then
            window.count = 6
            TriggerClientEvent('peleg-admin:client:notify', playerId, 'Please wait before sending another report message.', 'error')
        end
        return false
    end
    window.count = window.count + 1
    return true
end

local function trim(text)
    if not text then
        return ''
    end

    text = tostring(text)
    text = text:gsub('^%s+', '')
    text = text:gsub('%s+$', '')
    return text
end

local function notifySystem(playerId, message, color)
    TriggerClientEvent('chat:addMessage', playerId, {
        color = color or { 0, 255, 0 },
        multiline = true,
        args = { "SYSTEM", message }
    })
end

local function hasReportsAccess(playerId)
    return Permissions.has_permission(playerId, 'admin.reports')
        or Permissions.has_permission(playerId, 'report.respond')
        or Permissions.has_permission(playerId, 'report.view')
        or Permissions.has_permission(playerId, 'report.handle')
end

local function getAdminsWithReportAccess()
    local admins = {}
    for _, playerId in ipairs(GetPlayers()) do
        local id = tonumber(playerId) or playerId
        if hasReportsAccess(id) then
            admins[#admins + 1] = id
        end
    end
    return admins
end

local function toIsoTime(timestamp)
    return os.date('!%Y-%m-%dT%H:%M:%SZ', tonumber(timestamp) or os.time())
end

local function sanitizeTranscriptText(text)
    local value = tostring(text or "")
    value = value:gsub("\r", " ")
    value = value:gsub("```", "` ` `")
    return value
end

local function splitTranscriptText(text, maxChunkLength, maxChunks)
    local content = tostring(text or "")
    local chunks = {}
    local chunkLength = math.max(200, tonumber(maxChunkLength) or 850)
    local chunkCap = math.max(1, tonumber(maxChunks) or 10)

    while #content > 0 and #chunks < chunkCap do
        if #content <= chunkLength then
            chunks[#chunks + 1] = content
            break
        end

        local limit = content:sub(1, chunkLength)
        local splitAt = limit:match("^.*()\n")
        if not splitAt or splitAt < math.floor(chunkLength * 0.4) then
            splitAt = chunkLength
        end

        chunks[#chunks + 1] = content:sub(1, splitAt)
        content = content:sub(splitAt + 1)
    end

    return chunks, #content > 0
end

local function buildReportTranscript(reportId, report)
    local lines = {}
    local messages = report and report.messages or {}

    local omitted = (report.messageCount or #messages) - #messages
    if omitted > 0 then
        lines[#lines + 1] = ("[%d earlier messages omitted from retained history]"):format(omitted)
    end

    for index, entry in ipairs(messages) do
        local ts = tonumber(entry and entry.timestamp) or os.time()
        local stamp = os.date('%Y-%m-%d %H:%M:%S', ts)
        local senderType = tostring(entry and entry.senderType or 'system')
        local sender = tostring(entry and entry.sender or 'System')
        local message = sanitizeTranscriptText(entry and entry.message or '')
        lines[#lines + 1] = string.format("[%s] [%s] %s: %s", stamp, senderType, sender, message)
    end

    if #lines == 0 then
        lines[1] = string.format("[%s] [system] No messages were recorded in report #%s.", os.date('%Y-%m-%d %H:%M:%S'),
            tostring(reportId))
    end

    return table.concat(lines, "\n")
end

local function sendReportTranscriptToDiscord(reportId, report, closedById, closeReason)
    if not (SvConfig and SvConfig.Discord and SvConfig.Discord.Enabled) then
        return
    end
    if not (DiscordWebhook and DiscordWebhook.Send) then
        return
    end

    local reporterName = report.playerName or ("Player #" .. tostring(reportId))
    local closerSource = tonumber(closedById)
    local closerName = "System"
    if closerSource and closerSource > 0 then
        closerName = GetPlayerName(closerSource) or ("Admin #" .. tostring(closerSource))
    end

    local reportOpenedAt = os.date('%Y-%m-%d %H:%M:%S', tonumber(report.timestamp) or os.time())
    local transcriptText = buildReportTranscript(reportId, report)
    local transcriptChunks, wasTruncated = splitTranscriptText(transcriptText, 700, 36)
    local messageCount = report.messageCount or #(report.messages or {})
    local closeLabel = tostring(closeReason or 'closed')

    if #transcriptChunks == 0 then
        transcriptChunks[1] = "[No transcript content]"
    end

    local chunksPerPage = 4
    local totalPages = math.max(1, math.ceil(#transcriptChunks / chunksPerPage))

    for page = 1, totalPages do
        local additionalData = {}
        if page == 1 then
            additionalData[#additionalData + 1] = { name = "Report ID", value = tostring(reportId), inline = true }
            additionalData[#additionalData + 1] = { name = "Reporter ID", value = tostring(reportId), inline = true }
            additionalData[#additionalData + 1] = { name = "Opened At", value = reportOpenedAt, inline = true }
            additionalData[#additionalData + 1] = { name = "Closed By", value = closerName, inline = true }
            additionalData[#additionalData + 1] = { name = "Close Reason", value = closeLabel, inline = true }
            additionalData[#additionalData + 1] = { name = "Message Count", value = tostring(messageCount), inline = true }
        end

        local startIndex = ((page - 1) * chunksPerPage) + 1
        local endIndex = math.min(#transcriptChunks, startIndex + chunksPerPage - 1)
        for chunkIndex = startIndex, endIndex do
            additionalData[#additionalData + 1] = {
                name = string.format("Transcript %d/%d", chunkIndex, #transcriptChunks),
                value = "```" .. sanitizeTranscriptText(transcriptChunks[chunkIndex]) .. "```",
                inline = false
            }
        end

        if page == totalPages and wasTruncated then
            additionalData[#additionalData + 1] = {
                name = "Transcript Truncated",
                value = string.format("Transcript exceeded safety limits and was truncated after %d chunks.",
                    #transcriptChunks),
                inline = false
            }
        end

        local summary = string.format(
            "Report transcript captured (page %d/%d).\nReport: #%s\nReporter: %s\nClosed by: %s\nReason: %s\nMessages: %d"
            ,
            page,
            totalPages,
            tostring(reportId),
            reporterName,
            closerName,
            closeLabel,
            messageCount
        )

        DiscordWebhook.Send("ReportTranscript", closerName, reporterName, summary, additionalData)
    end
end

local function buildAdminReport(playerId, report, includeHistory)
    local id = tonumber(playerId) or playerId
    local latestMessage = report.reason or ''
    if report.messages and #report.messages > 0 then
        local latest = report.messages[#report.messages]
        latestMessage = latest.message or latestMessage
    end

    local claimedBy = nil
    local status = 'open'
    if report.handledBy and GetPlayerName(report.handledBy) then
        status = 'claimed'
        claimedBy = GetPlayerName(report.handledBy)
    end

    return {
        id = id,
        playerName = report.playerName or ("Player #" .. tostring(id)),
        playerId = id,
        reporterName = report.playerName or ("Player #" .. tostring(id)),
        reporterId = id,
        reason = report.reason or latestMessage,
        message = latestMessage,
        timestamp = toIsoTime(report.timestamp),
        status = status,
        claimedBy = claimedBy,
        messages = includeHistory and report.messages or nil,
        _sortTs = tonumber(report.timestamp) or 0
    }
end

local function buildAdminReportsList()
    local reports = {}
    for playerId, report in pairs(activeReports) do
        reports[#reports + 1] = buildAdminReport(playerId, report, true)
    end

    table.sort(reports, function(a, b)
        return (a._sortTs or 0) > (b._sortTs or 0)
    end)

    for _, report in ipairs(reports) do
        report._sortTs = nil
    end

    return reports
end

local function appendStaffChatMessage(senderId, senderName, message)
    local cleanMessage = trim(message)
    if cleanMessage == '' then
        return nil
    end

    if #cleanMessage > MAX_REPORT_MESSAGE_LENGTH then
        cleanMessage = cleanMessage:sub(1, MAX_REPORT_MESSAGE_LENGTH)
    end

    local entry = {
        id = (os.time() * 1000) + math.random(100, 999),
        sender = senderName,
        senderId = senderId,
        message = cleanMessage,
        timestamp = toIsoTime(os.time())
    }

    staffChatMessages[#staffChatMessages + 1] = entry
    if #staffChatMessages > MAX_STAFF_CHAT_MESSAGES then
        table.remove(staffChatMessages, 1)
    end

    for _, adminId in ipairs(getAdminsWithReportAccess()) do
        TriggerClientEvent('peleg-admin:client:staffChatMessage', adminId, entry)
    end

    return entry
end

local function buildReportState(playerId)
    local report = activeReports[playerId]
    if not report then
        return {
            active = false,
            reporterId = playerId,
            reporterName = GetPlayerName(playerId) or ("Player #" .. tostring(playerId)),
            messages = {}
        }
    end

    return {
        active = true,
        reporterId = playerId,
        reporterName = report.playerName,
        reason = report.reason,
        timestamp = report.timestamp,
        handledBy = report.handledBy,
        answered = report.answered == true,
        messages = report.messages or {}
    }
end

local function pushReportState(playerId, openWindow)
    local payload = buildReportState(playerId)
    if openWindow then
        TriggerClientEvent('peleg-admin:client:openReportChat', playerId, payload)
    else
        TriggerClientEvent('peleg-admin:client:reportChatState', playerId, payload)
    end
end

local function resolveReportTarget(targetId, fallbackSource)
    local explicitTarget = tonumber(targetId)
    if explicitTarget and explicitTarget > 0 and GetPlayerName(explicitTarget) then
        return explicitTarget
    end

    local fallbackTarget = tonumber(fallbackSource)
    if fallbackTarget and fallbackTarget > 0 and GetPlayerName(fallbackTarget) then
        return fallbackTarget
    end

    return nil
end

local function appendReportMessage(playerId, senderName, senderType, message)
    local report = activeReports[playerId]
    if not report then
        return nil
    end

    report.messageCount = (report.messageCount or 0) + 1
    local entry = {
        id = report.messageCount,
        sender = senderName,
        senderType = senderType,
        message = message:sub(1, MAX_REPORT_MESSAGE_LENGTH),
        timestamp = os.time()
    }
    report.messages[#report.messages + 1] = entry
    if #report.messages > MAX_REPORT_HISTORY then table.remove(report.messages, 1) end
    local summary = buildAdminReport(playerId, report, false)
    summary._sortTs = nil
    TriggerClientEvent('peleg-admin:client:reportChatMessage', playerId, entry)
    for _, adminId in ipairs(getAdminsWithReportAccess()) do
        TriggerClientEvent('peleg-admin:client:reportChanged', adminId, playerId, summary, entry, report.messages[1].id)
    end
    return entry
end

local function sendAdminFeedMessage(reporterId, reporterName, message)
    local admins = getAdminsWithReportAccess()
    for _, adminId in ipairs(admins) do
        if adminId ~= reporterId then
            TriggerClientEvent('chat:addMessage', adminId, {
                color = { 255, 165, 0 },
                multiline = true,
                args = { "REPORT", string.format("^3[%d] %s^0: ^3%s^0", reporterId, reporterName, message) }
            })
        end
    end
end

local function notifyAdminsNewReport(reporterId)
    for _, adminId in ipairs(getAdminsWithReportAccess()) do
        if adminId ~= reporterId then
            TriggerClientEvent('peleg-admin:client:newReportAlert', adminId, reporterId)
        end
    end
end

local function createOrUpdatePlayerReport(playerId, reason)
    if type(reason) ~= "string" then return false end
    local cleanReason = trim(reason:sub(1, MAX_REPORT_MESSAGE_LENGTH))
    if cleanReason == '' then
        notifySystem(playerId, "Please write a report message first.", { 255, 0, 0 })
        return false
    end

    local playerName = GetPlayerName(playerId) or ("Player #" .. tostring(playerId))
    local report = activeReports[playerId]
    local isNewReport = report == nil

    if not report then
        report = {
            playerName = playerName,
            reason = cleanReason,
            timestamp = os.time(),
            handledBy = nil,
            answered = false,
            messages = {}
        }
        activeReports[playerId] = report
    else
        report.playerName = playerName
        report.reason = cleanReason
        report.timestamp = os.time()
    end

    appendReportMessage(playerId, playerName, 'player', cleanReason)
    pushReportState(playerId, true)

    if isNewReport then
        notifySystem(playerId, "Your report has been sent to administrators.", { 0, 255, 0 })
        notifyAdminsNewReport(playerId)
    else
        notifySystem(playerId, "Your report message was sent.", { 0, 255, 0 })
    end

    sendAdminFeedMessage(playerId, playerName, cleanReason)

    if Database then
        local playerIdentifier = Bridge.GetIdentifier(playerId)
        Database.LogAdminAction(playerIdentifier, playerName, isNewReport and 'report_submitted' or 'report_message', nil
            ,
            cleanReason)
    end

    return true
end

local function closeReportWithTranscript(reportId, closedById, closeReason, notifyReporter)
    local targetId = tonumber(reportId)
    local report = targetId and activeReports[targetId] or nil
    if not targetId or not report then
        return false
    end

    activeReports[targetId] = nil
    if notifyReporter ~= false then
        TriggerClientEvent('peleg-admin:client:closeReportChat', targetId)
    end
    for _, adminId in ipairs(getAdminsWithReportAccess()) do
        TriggerClientEvent('peleg-admin:client:reportChanged', adminId, targetId)
    end
    sendReportTranscriptToDiscord(targetId, report, closedById, closeReason)

    if Database then
        local closerSource = tonumber(closedById)
        local closerIdentifier = closerSource and Bridge.GetIdentifier(closerSource) or "system"
        local closerName = closerSource and (GetPlayerName(closerSource) or ("Admin #" .. tostring(closerSource))) or
            "System"
        local reportIdentifier = Bridge.GetIdentifier(targetId) or tostring(targetId)
        local details = string.format(
            "Closed report #%s (%s). Messages: %d",
            tostring(targetId),
            tostring(closeReason or "closed"),
            report.messageCount or #(report.messages or {})
        )
        Database.LogAdminAction(closerIdentifier, closerName, "report_transcript", tostring(targetId), details, nil,
            closerSource, reportIdentifier)
    end

    return true
end

lib.addCommand('report', false, function(source, args, rawCommand)
    local src = source
    if not allowReportRequest(src) then return end
    local reason = trim(table.concat(args or {}, " "))

    if reason == '' then
        pushReportState(src, true)
        return
    end

    createOrUpdatePlayerReport(src, reason)
end)

-- RegisterNetEvent('peleg-admin:server:openReportChat', function(targetId)
--     local playerId = resolveReportTarget(targetId, source)
--     if not playerId then
--         return
--     end

--     pushReportState(playerId, true)
-- end)

RegisterNetEvent('peleg-admin:server:reportChatSend', function(message)
    local src = source
    if not allowReportRequest(src) then return end
    createOrUpdatePlayerReport(src, message)
end)

RegisterNetEvent('peleg-admin:server:reportChatClose', function()
    local src = source
    TriggerClientEvent('peleg-admin:client:closeReportChat', src)
end)

Callbacks.RegisterServerCallback('peleg-admin:getAdminReports', function(source, cb)
    local src = source
    if not hasReportsAccess(src) then
        cb({ status = "error", message = "Permission denied", reports = {}, staffChatMessages = {} })
        return
    end

    cb({
        status = "ok",
        reports = buildAdminReportsList(),
        staffChatMessages = staffChatMessages
    })
end)

Callbacks.RegisterServerCallback('peleg-admin:claimReport', function(source, cb, reportId)
    local src = source
    if not Permissions.has_permission(src, 'report.handle') then
        cb({ status = "error", message = "Permission denied" })
        return
    end

    local targetId = tonumber(reportId)
    if not targetId or not activeReports[targetId] then
        cb({ status = "error", message = "Report not found" })
        return
    end

    local report = activeReports[targetId]
    report.handledBy = src
    report.answered = false

    appendReportMessage(targetId, GetPlayerName(src) or "Admin", 'admin', "Report claimed. I am reviewing your case.")
    pushReportState(targetId, false)

    cb({ status = "ok" })
end)

Callbacks.RegisterServerCallback('peleg-admin:closeReport', function(source, cb, reportId)
    local src = source
    if not Permissions.has_permission(src, 'report.handle') then
        cb({ status = "error", message = "Permission denied" })
        return
    end

    local targetId = tonumber(reportId)
    if not targetId or not activeReports[targetId] then
        cb({ status = "error", message = "Report not found" })
        return
    end

    closeReportWithTranscript(targetId, src, "closed_by_admin", true)

    cb({ status = "ok" })
end)

Callbacks.RegisterServerCallback('peleg-admin:sendReportMessage', function(source, cb, reportId, message)
    local src = source
    if not Permissions.has_permission(src, 'report.respond') then
        cb({ status = "error", message = "Permission denied" })
        return
    end

    local targetId = tonumber(reportId)
    local cleanMessage = trim(message)

    if not targetId or not activeReports[targetId] then
        cb({ status = "error", message = "Report not found" })
        return
    end

    if cleanMessage == '' then
        cb({ status = "error", message = "Message cannot be empty" })
        return
    end

    if #cleanMessage > MAX_REPORT_MESSAGE_LENGTH then
        cleanMessage = cleanMessage:sub(1, MAX_REPORT_MESSAGE_LENGTH)
    end

    local entry = appendReportMessage(targetId, GetPlayerName(src) or "Admin", 'admin', cleanMessage)
    pushReportState(targetId, false)

    cb({ status = "ok", message = entry })
end)

Callbacks.RegisterServerCallback('peleg-admin:sendStaffChatMessage', function(source, cb, message)
    local src = source
    if not Permissions.has_permission(src, 'report.respond') then
        cb({ status = "error", message = "Permission denied" })
        return
    end

    local entry = appendStaffChatMessage(src, GetPlayerName(src) or "Admin", message)
    if not entry then
        cb({ status = "error", message = "Message cannot be empty" })
        return
    end

    cb({ status = "ok", message = entry, staffChatMessages = staffChatMessages })
end)

lib.addCommand('rr', false, function(source, args, rawCommand)
    local src = source

    if not Permissions.has_permission(src, 'report.respond') then
        notifySystem(src, "You don't have permission to use this command.", { 255, 0, 0 })
        return
    end

    local targetId = tonumber(args[1] or '')
    local message = trim(table.concat(args, " ", 2))

    if not targetId then
        notifySystem(src, "Usage: /rr [player_id] [message]", { 255, 0, 0 })
        return
    end

    if message == '' then
        notifySystem(src, "Usage: /rr [player_id] [message]", { 255, 0, 0 })
        return
    end

    if not activeReports[targetId] then
        notifySystem(src, "This player does not have an active report.", { 255, 0, 0 })
        return
    end

    local adminName = GetPlayerName(src) or "Admin"
    appendReportMessage(targetId, adminName, 'admin', message)
    pushReportState(targetId, false)
    notifySystem(src, string.format("Reply sent to report #%d.", targetId), { 0, 255, 0 })

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, adminName, 'report_reply', tostring(targetId), message)
    end
end)

lib.addCommand('tr', false, function(source, args, rawCommand)
    local src = source

    if not Permissions.has_permission(src, 'report.respond') then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "You don't have permission to use this command." }
        })
        return
    end

    if not args[1] then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "Usage: /tr [player_id]" }
        })
        return
    end

    local targetId = tonumber(args[1])
    if not targetId then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "Invalid player ID." }
        })
        return
    end

    if not GetPlayerName(targetId) then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "Player not found." }
        })
        return
    end

    if not activeReports[targetId] then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "This player doesn't have a report open." }
        })
        return
    end

    if activeReports[targetId].handledBy and activeReports[targetId].handledBy ~= src then
        local handlingAdmin = GetPlayerName(activeReports[targetId].handledBy)
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", string.format("Report is already being handled by %s.", handlingAdmin) }
        })
        return
    end

    if activeReports[targetId].handledBy == src and activeReports[targetId].answered then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "You have already answered this report." }
        })
        return
    end

    activeReports[targetId].handledBy = src
    activeReports[targetId].answered = true

    local adminPed = GetPlayerPed(src)
    local adminCoords = GetEntityCoords(adminPed)
    adminPositions[src] = {
        x = adminCoords.x,
        y = adminCoords.y,
        z = adminCoords.z
    }

    TriggerClientEvent('peleg-admin:client:teleportToPlayer', src, targetId)

    TriggerClientEvent('chat:addMessage', src, {
        color = { 0, 255, 0 },
        multiline = true,
        args = { "SYSTEM", string.format("Teleported to player %d. Use /back to return.", targetId) }
    })

    appendReportMessage(targetId, GetPlayerName(src) or "Admin", 'admin', "I am handling your report now.")
    pushReportState(targetId, false)

    local adminIdentifier = Bridge.GetIdentifier(src)
    if Database then
        Database.IncrementAdminReportsAnswered(adminIdentifier)
    end

    if Database then
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'report_responded', tostring(targetId),
            'Responded to report from player ' .. targetId)
    end
end)

lib.addCommand('back', false, function(source, args, rawCommand)
    local src = source

    if not Permissions.has_permission(src, 'admin.reports') then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "You don't have permission to use this command." }
        })
        return
    end

    if not adminPositions[src] then
        TriggerClientEvent('chat:addMessage', src, {
            color = { 255, 0, 0 },
            multiline = true,
            args = { "SYSTEM", "No previous position stored." }
        })
        return
    end

    TriggerClientEvent('peleg-admin:client:teleportToCoords', src, adminPositions[src].x, adminPositions[src].y,
        adminPositions[src].z)

    adminPositions[src] = nil

    local reportsToClose = {}
    for playerId, report in pairs(activeReports) do
        if report.handledBy == src and not report.answered then
            reportsToClose[#reportsToClose + 1] = tonumber(playerId) or playerId
        end
    end

    for _, reportId in ipairs(reportsToClose) do
        closeReportWithTranscript(reportId, src, "closed_by_back", true)
    end

    TriggerClientEvent('chat:addMessage', src, {
        color = { 0, 255, 0 },
        multiline = true,
        args = { "SYSTEM", "Returned to your previous position." }
    })
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    reportWindows[src] = nil

    if activeReports[src] then
        closeReportWithTranscript(src, nil, "reporter_disconnected", false)
    end

    local handledReports = {}
    for playerId, report in pairs(activeReports) do
        if report.handledBy == src then
            handledReports[#handledReports + 1] = tonumber(playerId) or playerId
        end
    end

    for _, reportId in ipairs(handledReports) do
        closeReportWithTranscript(reportId, nil, "admin_disconnected", true)
    end

    if adminPositions[src] then
        adminPositions[src] = nil
    end

end)
