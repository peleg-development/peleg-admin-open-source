---@param identifierValue any
---@param identifiersPayload? any
---@return string[], string|nil
local function resolveTargetIdentifiers(identifierValue, identifiersPayload)
    local resolvedIdentifiers = {}

    if BanManager and BanManager.resolve_identifiers then
        resolvedIdentifiers = BanManager.resolve_identifiers(identifierValue, identifiersPayload)
    elseif BanManager and BanManager.normalize_identifiers then
        resolvedIdentifiers = BanManager.normalize_identifiers({ identifierValue, identifiersPayload })
    end

    return resolvedIdentifiers, resolvedIdentifiers[1]
end

Callbacks.RegisterServerCallback('peleg-admin:removeWarning', function(source, cb, playerId, warningIndex)
    if not Permissions.has_permission(source, 'player.removeWarning') and not Permissions.has_permission(source, 'admin.warn') then
        TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to remove warnings.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local targetIdentifier = Bridge.GetIdentifier(playerId)
    if not targetIdentifier then
        cb({ status = "error", message = "Player not found" })
        return
    end

    local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", { targetIdentifier })
    if not playerData or not playerData.data then
        cb({ status = "error", message = "No player data found" })
        return
    end

    local data = json.decode(playerData.data)
    if not data or not data.warnings or not data.warnings[warningIndex + 1] then
        cb({ status = "error", message = "Warning not found" })
        return
    end

    table.remove(data.warnings, warningIndex + 1)
    data.playtime = tonumber(data.playtime) or 0
    data.trust_score = Bridge.RecalculateTrustScore(data)

    local success = Database.execute("UPDATE peleg_player_data SET data = ? WHERE license = ?", {
        json.encode(data),
        targetIdentifier
    })

    if success then
        local adminName = GetPlayerName(source)
        local adminIdentifier = Bridge.GetIdentifier(source)

        Database.LogAdminAction(adminIdentifier, adminName, 'remove_warning', targetName or targetIdentifier,
            'Removed warning from player', nil, source, targetIdentifier)

        TriggerClientEvent('peleg-admin:client:notify', source, 'Warning removed successfully', 'success')

        cb({ status = "ok" })
    else
        TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to remove warning', 'error')
        cb({ status = "error", message = "Database error" })
    end
end)


Callbacks.RegisterServerCallback('peleg-admin:getPlayerHistory', function(source, cb, playerId, isOffline, identifier)
    if not Permissions.has_permission(source, 'player.info') then
        TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to view player history.',
            'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local targetIdentifiers = {}
    local targetIdentifier
    if isOffline then
        targetIdentifiers, targetIdentifier = resolveTargetIdentifiers(identifier)
    else
        targetIdentifiers, targetIdentifier = resolveTargetIdentifiers(GetPlayerIdentifiers(playerId),
            Bridge.GetIdentifier(playerId))
    end
    if not targetIdentifier or targetIdentifier == '' then
        cb({ status = "error", message = "Player not found" })
        return
    end

    local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", { targetIdentifier })
    local warnings = {}
    local adminJailHistory = {}
    local activeAdminJail = nil
    local comserveHistory = {}
    local activeComserve = nil

    if playerData and playerData.data then
        local data = json.decode(playerData.data)
        if data and data.warnings then
            warnings = data.warnings
        end
        if data and data.adminJail then
            if data.adminJail.endsAt and (os.time() < data.adminJail.endsAt) then
                activeAdminJail = {
                    reason = data.adminJail.reason or 'Admin Jail',
                    admin = data.adminJail.admin or 'Unknown',
                    date = data.adminJail.date or os.date('%Y-%m-%d %H:%M:%S'),
                    expirationTime = data.adminJail.endsAt
                }
            else
                table.insert(adminJailHistory, {
                    reason = (data.adminJail and data.adminJail.reason) or 'Admin Jail',
                    admin = (data.adminJail and data.adminJail.admin) or 'Unknown',
                    date = (data.adminJail and data.adminJail.date) or os.date('%Y-%m-%d %H:%M:%S'),
                    expirationTime = (data.adminJail and data.adminJail.endsAt) or 0
                })
            end
        end
        if data and data.adminJailHistory and type(data.adminJailHistory) == 'table' then
            for _, j in ipairs(data.adminJailHistory) do
                table.insert(adminJailHistory, j)
            end
        end
        if data and data.comserve and type(data.comserve) == 'table' then
            local comserve = data.comserve
            local remaining = tonumber(comserve.remaining) or 0
            local total = tonumber(comserve.total) or remaining
            if comserve.active and remaining > 0 then
                activeComserve = {
                    reason = comserve.reason or 'Comserve',
                    admin = comserve.admin or 'Unknown',
                    assignedAt = tonumber(comserve.assignedAt) or os.time(),
                    remaining = remaining,
                    total = total,
                    applyClothing = comserve.applyClothing == true,
                    status = 'active'
                }
            else
                table.insert(comserveHistory, {
                    reason = comserve.reason or 'Comserve',
                    admin = comserve.admin or 'Unknown',
                    assignedAt = tonumber(comserve.assignedAt) or os.time(),
                    completedAt = tonumber(comserve.updatedAt) or os.time(),
                    total = total,
                    applyClothing = comserve.applyClothing == true,
                    status = 'removed'
                })
            end
        end
        if data and data.comserveHistory and type(data.comserveHistory) == 'table' then
            for _, entry in ipairs(data.comserveHistory) do
                table.insert(comserveHistory, entry)
            end
        end
    end

    local bans = {}
    if BanManager and BanManager.get_player_bans then
        local storedBans = BanManager.get_player_bans(targetIdentifiers)
        for i = 1, #storedBans do
            local ban = storedBans[i]
            bans[#bans + 1] = {
                reason = ban.reason,
                admin = ban.admin,
                date = ban.created,
                expirationTime = ban.expires,
                admin_identifier = ban.admin
            }
        end
    end

    local kicks = Database.fetchAll([[
            SELECT
                details as reason,
                admin_name as admin,
                created as date
            FROM peleg_admin_logs
            WHERE target = ? AND action = 'kick_player'
            ORDER BY created DESC
        ]], { targetIdentifier })

    cb({
        status = "ok",
        warnings = warnings or {},
        bans = bans or {},
        kicks = kicks or {},
        adminJail = {
            active = activeAdminJail,
            history = adminJailHistory
        },
        comserve = {
            active = activeComserve,
            history = comserveHistory
        }
    })
end)


Callbacks.RegisterServerCallback('peleg-admin:removeBan', function(source, cb, playerId, banIndex, identifier)
    if not Permissions.has_permission(source, 'ban.remove') then
        TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to remove bans.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local targetIdentifiers, targetIdentifier
    local targetServerId = tonumber(playerId)
    if targetServerId and targetServerId > 0 and GetPlayerName(targetServerId) then
        targetIdentifiers, targetIdentifier = resolveTargetIdentifiers(GetPlayerIdentifiers(targetServerId),
            Bridge.GetIdentifier(targetServerId))
    else
        targetIdentifiers, targetIdentifier = resolveTargetIdentifiers(identifier)
    end

    if not targetIdentifier then
        cb({ status = "error", message = "Player not found" })
        return
    end

    print("^3[DEBUG] Attempting to remove ban for playerId: " .. tostring(playerId) .. ", banIndex: " .. tostring(banIndex) .. "^7")

    local bans = BanManager and BanManager.get_player_bans and BanManager.get_player_bans(targetIdentifiers) or {}
    if not bans or not bans[banIndex + 1] then
        print("^1[ERROR] Ban not found for playerId: " .. tostring(playerId) .. ", banIndex: " .. tostring(banIndex) .. "^7")
        cb({ status = "error", message = "Ban not found" })
        return
    end

    local banId = bans[banIndex + 1].id
    print("^3[DEBUG] Found banId: " .. tostring(banId) .. " for removal^7")

    -- Use BanManager for consistency
    if BanManager and BanManager.remove_ban then
        local success = BanManager.remove_ban(banId)
        if success then
            local adminName = GetPlayerName(source)
            local adminIdentifier = Bridge.GetIdentifier(source)

            Database.LogAdminAction(adminIdentifier, adminName, 'remove_ban', targetIdentifier,
                'Removed ban from player', nil, source, targetIdentifier)

            print("^2[SUCCESS] Successfully removed banId: " .. tostring(banId) .. "^7")
            TriggerClientEvent('peleg-admin:client:notify', source, 'Ban removed successfully', 'success')
            cb({ status = "ok" })
        else
            print("^1[ERROR] Failed to remove banId: " .. tostring(banId) .. "^7")
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to remove ban', 'error')
            cb({ status = "error", message = "Database error" })
        end
    else
        -- Fallback to direct database call
        local success = Database.execute("DELETE FROM peleg_bans WHERE id = ?", { banId })
        if success then
            local adminName = GetPlayerName(source)
            local adminIdentifier = Bridge.GetIdentifier(source)

            Database.LogAdminAction(adminIdentifier, adminName, 'remove_ban', targetIdentifier,
                'Removed ban from player', nil, source, targetIdentifier)

            print("^2[SUCCESS] Successfully removed banId: " .. tostring(banId) .. " (fallback method)^7")
            TriggerClientEvent('peleg-admin:client:notify', source, 'Ban removed successfully', 'success')
            cb({ status = "ok" })
        else
            print("^1[ERROR] Failed to remove banId: " .. tostring(banId) .. " (fallback method)^7")
            TriggerClientEvent('peleg-admin:client:notify', source, 'Failed to remove ban', 'error')
            cb({ status = "error", message = "Database error" })
        end
    end
end)


Callbacks.RegisterServerCallback('peleg-admin:kickPlayer', function(source, cb, playerId, reason)
    local src = source
    if not Permissions.has_permission(src, 'player.kick') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to kick players.', 'error')
        cb(false, 'Permission denied')
        return
    end

    playerId = tonumber(playerId)
    if not playerId or not GetPlayerName(playerId) then
        cb(false, 'Invalid player ID or player not found')
        return
    end

    local adminName = GetPlayerName(src)
    local targetIdentifier = Bridge.GetIdentifier(playerId)
    local targetName = (targetIdentifier and GetPlayerNameFromIdentifier(targetIdentifier)) or GetPlayerName(playerId) or 'Unknown'
    local success = Bridge.KickPlayer(playerId, adminName, reason)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, adminName, 'kick', targetName, reason)
    end

    cb(success, success and 'Player kicked successfully' or 'Failed to kick player')
end)


Callbacks.RegisterServerCallback('peleg-admin:banPlayer', function(source, cb, identifier, reason, duration, targetId, identifiersPayload)
    local src = source


    if not Permissions.has_permission(src, 'ban.add') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage bans.', 'error')
        cb(false, 'Permission denied')
        return
    end

    -- Allow passing identifiers table (from UI) to improve offline bans
    if type(identifier) == 'table' and not identifiersPayload then
        identifiersPayload = identifier
        identifier = identifiersPayload.license or identifiersPayload.steam or identifiersPayload.discord
    end

    if not identifier and identifiersPayload and type(identifiersPayload) == 'table' then
        identifier = identifiersPayload.license or identifiersPayload.steam or identifiersPayload.discord
    end

    if type(reason) ~= 'string' or not reason:match('%S') or #reason > 255 then
        cb(false, 'Invalid ban reason')
        return
    end

    if (not identifier or identifier == '') and not targetId then
        cb(false, 'Missing required information')
        return
    end

    if not BanManager or not BanManager.ban_player then
        cb(false, 'Ban system not available')
        return
    end

    duration = math.tointeger(tonumber(duration) or 0)
    if not duration or duration < 0 or duration > 87600 then return cb(false, 'Invalid ban duration') end
    local adminIdentifier = Bridge.GetIdentifier(src)

    local targetName = "Unknown"
    if targetId then
        targetId = math.tointeger(tonumber(targetId) or 0)
        targetName = targetId and targetId > 0 and GetPlayerName(targetId)
        if not targetName then return cb(false, 'Target player is no longer online') end
    else
        for _, playerId in ipairs(GetPlayers()) do
            for _, playerIdentifier in ipairs(GetPlayerIdentifiers(playerId)) do
                if playerIdentifier == identifier then
                    targetName = GetPlayerName(playerId)
                    targetId = playerId
                    break
                end
            end
            if targetName ~= "Unknown" then break end
        end
    end

    local allTargetIdentifiers = {}
    if targetId then
        allTargetIdentifiers = resolveTargetIdentifiers(GetPlayerIdentifiers(targetId), Bridge.GetIdentifier(targetId))
    else
        allTargetIdentifiers = resolveTargetIdentifiers(identifier)
    end

    if #allTargetIdentifiers == 0 then
        cb(false, 'Could not resolve target identifiers')
        return
    end

    local banSuccess = BanManager.ban_player(allTargetIdentifiers, adminIdentifier, reason, duration, targetName)

    if banSuccess and targetId and GetPlayerName(targetId) then
        DropPlayer(targetId, 'You have been banned. Reason: ' .. reason)
    end

    if banSuccess and Database then
        local targetIdentifier = allTargetIdentifiers[1] or identifier
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'ban', targetName,
            'Banned player ' .. targetName .. ' for: ' .. reason, nil, src, targetIdentifier)
    end

    cb(banSuccess, banSuccess and 'Player banned successfully' or 'Failed to ban player')
end)


Callbacks.RegisterServerCallback('peleg-admin:warnPlayer', function(source, cb, playerId, reason, duration, durationType)
    if not Permissions.has_permission(source, 'player.warn') then
        TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to warn players.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local targetPlayer = GetPlayerName(playerId)
    if not targetPlayer then
        cb({ status = "error", message = "Player not found" })
        return
    end

    local adminName = GetPlayerName(source)
    local adminIdentifier = Bridge.GetIdentifier(source)

    local expirationTime = nil
    if durationType ~= 'permanent' and duration > 0 then
        local currentTime = os.time()
        if durationType == 'minutes' then
            expirationTime = currentTime + (duration * 60)
        elseif durationType == 'hours' then
            expirationTime = currentTime + (duration * 3600)
        elseif durationType == 'days' then
            expirationTime = currentTime + (duration * 86400)
        end
    end

    local success = Database.execute([[
            INSERT INTO peleg_player_data (license, data)
            VALUES (?, ?)
            ON DUPLICATE KEY UPDATE data = JSON_SET(
                COALESCE(data, '{}'),
                '$.warnings',
                JSON_ARRAY_APPEND(
                    COALESCE(JSON_EXTRACT(data, '$.warnings'), '[]'),
                    '$',
                    JSON_OBJECT(
                        'reason', ?,
                        'admin', ?,
                        'adminIdentifier', ?,
                        'date', NOW(),
                        'expirationTime', ?
                    )
                )
            )
        ]], {
        Bridge.GetIdentifier(playerId),
        '{"warnings": []}',
        reason,
        adminName,
        adminIdentifier,
        expirationTime
    })

    if success then
        local targetIdentifier = Bridge.GetIdentifier(playerId)
        if targetIdentifier then
            local updated = Bridge.GetSQLPlayerData(targetIdentifier)
            updated.trust_score = Bridge.RecalculateTrustScore(updated)
            Bridge.UpdatePlayerPlayData(targetIdentifier, updated)
        end

        TriggerClientEvent('peleg-admin:client:receiveWarning', playerId, {
            reason = reason,
            admin = adminName,
            duration = durationType,
            durationValue = duration,
            durationType = durationType,
            expirationTime = expirationTime,
            timestamp = os.date('%Y-%m-%d %H:%M:%S')
        })

        Database.LogAdminAction(adminIdentifier, adminName, 'warn_player', GetPlayerName(playerId),
            'Warned player: ' .. reason, nil, source, Bridge.GetIdentifier(playerId))

        cb({ status = "ok" })
    else
        cb({ status = "error", message = "Database error" })
    end
end)


Callbacks.RegisterServerCallback('peleg-admin:sendMessage', function(source, cb, playerId, message)
    if not Permissions.has_permission(source, 'player.message') then
        TriggerClientEvent('peleg-admin:client:notify', source, 'You do not have permission to send messages.', 'error')
        cb({ status = "error", message = "No permission" })
        return
    end

    local targetPlayer = GetPlayerName(playerId)
    if not targetPlayer then
        cb({ status = "error", message = "Player not found" })
        return
    end

    local adminName = GetPlayerName(source)
    local adminIdentifier = Bridge.GetIdentifier(source)

    TriggerClientEvent('peleg-admin:client:receiveMessage', playerId, {
        message = message,
        admin = adminName,
        timestamp = os.date('%Y-%m-%d %H:%M:%S')
    })

    Database.LogAdminAction(adminIdentifier, adminName, 'send_message', targetPlayer, 'Sent message: ' .. message, nil,
        source, Bridge.GetIdentifier(playerId))

    cb({ status = "ok" })
end)
