---@class AdminCommands
---@param identifier string|number
---@return number|nil
local function GetPlayerByIdentifier(identifier)
    local rawIdentifier = tostring(identifier or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if rawIdentifier == "" then
        return nil
    end

    local numericId = tonumber(rawIdentifier)
    if numericId and numericId > 0 and GetPlayerName(numericId) then
        return numericId
    end

    local loweredIdentifier = rawIdentifier:lower()
    local partialMatch = nil

    for _, playerId in ipairs(GetPlayers()) do
        local serverId = tonumber(playerId)
        if serverId and GetPlayerName(serverId) then
            local playerName = tostring(GetPlayerName(serverId) or "")
            local loweredName = playerName:lower()

            if loweredName == loweredIdentifier then
                return serverId
            end

            if loweredName:find(loweredIdentifier, 1, true) then
                partialMatch = partialMatch or serverId
            end

            local playerIdentifier = Bridge and Bridge.GetIdentifier and tostring(Bridge.GetIdentifier(serverId) or "") or ""
            if playerIdentifier ~= "" and playerIdentifier:lower() == loweredIdentifier then
                return serverId
            end

            local identifiers = GetPlayerIdentifiers(serverId)
            for i = 1, #identifiers do
                if tostring(identifiers[i]):lower() == loweredIdentifier then
                    return serverId
                end
            end
        end
    end

    return partialMatch
end

local commandPermissionFallbacks = {
    givemoney = { 'money.give', 'money.*', 'admin.givemoney', 'admin.edit' },
    setjob = { 'admin.setjob', 'player.*', 'admin.edit' },
    setammo = { 'player.setammo', 'player.*' },
    dv = { 'vehicle.delete', 'vehicle.*' }
}

---@param playerId number
---@param permissions string[]
---@return boolean
local function HasAnyPermission(playerId, permissions)
    if type(permissions) ~= 'table' then
        return false
    end

    for i = 1, #permissions do
        if Permissions.has_permission(playerId, permissions[i]) then
            return true
        end
    end

    return false
end

local pendingAmmoUpdates = {}

---@param source number
---@param command string
---@param args table
---@return boolean
local function HandleAdminCommand(source, command, args)
    local src = tonumber(source)

    if not src or src <= 0 then return false end
    local requiredPermission = Config.CommandPermissions and Config.CommandPermissions[command]
    local fallbackPermissions = commandPermissionFallbacks[command]
    
    if requiredPermission then
        -- Handle multiple permissions separated by commas
        local permissions = {}
        for permission in string.gmatch(requiredPermission, '([^,]+)') do
            permission = permission:match('^%s*(.-)%s*$') -- trim whitespace
            table.insert(permissions, permission)
        end
        
        -- Check if user has at least one of the required permissions
        local hasPermission = HasAnyPermission(src, permissions)
        if not hasPermission and fallbackPermissions then
            hasPermission = HasAnyPermission(src, fallbackPermissions)
        end
        
        if not hasPermission then
            Utils.Notify(src, 'You do not have permission to use this command.', 'error')
            return false
        end
    elseif fallbackPermissions and not HasAnyPermission(src, fallbackPermissions) then
        Utils.Notify(src, 'You do not have permission to use this command.', 'error')
        return false
    end
    
    return true
end

RegisterNetEvent('peleg-admin:server:confirmSetPlayerAmmo', function(weaponHash)
    local src = source
    local pending = pendingAmmoUpdates[src]
    if not pending then
        return
    end

    pendingAmmoUpdates[src] = nil

    if pending.expiresAt < os.time() then
        return
    end

    if not Bridge or type(Bridge.PersistSelectedWeaponAmmo) ~= 'function' then
        return
    end

    local success, error = Bridge.PersistSelectedWeaponAmmo(src, tonumber(weaponHash), pending.amount)
    if success or not pending.adminId or not GetPlayerName(pending.adminId) then
        return
    end

    Utils.Notify(pending.adminId, 'Ammo changed locally, but weapon ammo was not saved: ' .. tostring(error or 'Unknown error'), 'warning')
end)

Citizen.CreateThread(function()

    -- Suggestions (broadcast once)
    TriggerClientEvent('chat:addSuggestion', -1, '/ban', 'Ban a player', {{name='id/name', help='Target'}, {name='hours', help='0 for permanent'}, {name='reason', help='Reason'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/kick', 'Kick a player', {{name='id/name', help='Target'}, {name='reason', help='Reason'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/bring', 'Bring a player', {{name='id/name', help='Target'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/goto', 'Teleport to a player', {{name='id/name', help='Target'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/spec', 'Spectate a player', {{name='id/name', help='Target'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/car', 'Spawn a vehicle', {{name='model', help='Vehicle model'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/dv', 'Delete current/nearest vehicle', {})
    TriggerClientEvent('chat:addSuggestion', -1, '/setmodel', 'Set player ped model', {{name='id/name', help='Target'}, {name='model', help='Ped model name'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/setammo', 'Set player ammo', {{name='id/name', help='Target'}, {name='amount', help='Ammo amount'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/setjob', 'Set player job', {{name='id/name', help='Target'}, {name='job', help='Job name'}, {name='grade', help='Grade (optional)'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/announce', 'Announce a message', {{name='message', help='Text'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/kill', 'Kill a player', {{name='id/name', help='Target'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/revive', 'Revive a player', {{name='id/name', help='Target (optional, defaults to self)'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/report', 'Open the report chat (or send /report [message])', {{name='message', help='Optional first message'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/tr', 'Teleport to report', {{name='player_id', help='Reported player id'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/rr', 'Reply to a report chat', {{name='player_id', help='Reported player id'}, {name='message', help='Reply text'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/adminjail', 'Admin jail a player', {{name='id/name', help='Target'}, {name='hours', help='0 for permanent'}, {name='reason', help='Reason'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/removeadminjail', 'Remove admin jail from a player', {{name='id/name', help='Target'}})
    TriggerClientEvent('chat:addSuggestion', -1, '/noclip', 'Toggle noclip mode', {})
    if Config and Config.AdminDuty and Config.AdminDuty.Enabled == true then
        TriggerClientEvent('chat:addSuggestion', -1, '/adminduty', 'Toggle admin duty on/off', {})
    end
    
    lib.addCommand('ban', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'ban', args) then return end
        local src = tonumber(source)
        if #args < 2 then
            Utils.Notify(src, 'Usage: /ban [id/name] [duration in hours, 0 for permanent] [reason]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        local duration = tonumber(args[2]) or 0
        table.remove(args, 1)
        table.remove(args, 1)
        local reason = table.concat(args, ' ')
        if reason == '' then reason = 'No reason specified' end
        Events.ExecuteAdminAction(src, 'ban', targetId, {
            reason = reason,
            duration = duration
        })
    end)
    
    lib.addCommand('kick', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'kick', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /kick [id/name] [reason]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        table.remove(args, 1)
        local reason = table.concat(args, ' ')
        if reason == '' then reason = 'No reason specified' end
        Events.ExecuteAdminAction(src, 'kick', targetId, {
            reason = reason
        })
    end)
    
    lib.addCommand('bring', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'bring', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /bring [id/name]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end

        local adminPed = GetPlayerPed(src)
        if not DoesEntityExist(adminPed) then
            Utils.Notify(src, 'Admin player does not exist.', 'error')
            return
        end
    
        local adminCoords = GetEntityCoords(adminPed)
    
    
        TriggerClientEvent('peleg-admin:client:teleportToCoords', targetId, adminCoords.x, adminCoords.y, adminCoords.z)
    end)
    
    lib.addCommand('goto', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'goto', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /goto [id/name]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end

        local targetPed = GetPlayerPed(targetId)
        if not DoesEntityExist(targetPed) then
            Utils.Notify(src, 'Target player does not exist.', 'error')
            return
        end
    
        local targetCoords = GetEntityCoords(targetPed)
    
        TriggerClientEvent('peleg-admin:client:teleportToCoords', src, targetCoords.x, targetCoords.y, targetCoords.z)
    end)
    
    lib.addCommand('spec', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'spec', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /spec [id/name]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end

        local spectate = _G.PelegAdminSpectate
        if type(spectate) ~= 'table' or type(spectate.Start) ~= 'function' then
            Utils.Notify(src, 'Spectate system unavailable.', 'error')
            return
        end

        local success, payload = spectate.Start(src, targetId)
        if not success then
            Utils.Notify(src, tostring(payload or 'Failed to spectate player.'), 'error')
            return
        end

        TriggerClientEvent('peleg-admin:client:spectate', src, payload)
    end)
    
    lib.addCommand('heal', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'heal', args) then return end
        local src = tonumber(source)
        local targetId = src
        if #args > 0 then
            targetId = GetPlayerByIdentifier(args[1])
            if not targetId then
                Utils.Notify(src, 'Player not found.', 'error')
                return
            end
        end
        Events.ExecuteAdminAction(src, 'heal', targetId, {})
    end)
    
    lib.addCommand('revive', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'revive', args) then return end
        local src = tonumber(source)
        local targetId = src
        if #args > 0 then
            targetId = GetPlayerByIdentifier(args[1])
            if not targetId then
                Utils.Notify(src, 'Player not found.', 'error')
                return
            end
        end
        Events.ExecuteAdminAction(src, 'revive', targetId, {})
    end)
    
    lib.addCommand('announce', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'announce', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /announce [message]', 'error')
            return
        end
        local message = table.concat(args, ' ')
        Events.ExecuteAdminAction(src, 'announce', nil, { message = message })
    end)

    lib.addCommand('kill', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'kill', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /kill [id/name]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        Events.ExecuteAdminAction(src, 'kill', targetId, {})
    end)
    
    lib.addCommand('car', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'car', args) then return end
        local src = tonumber(source)
        if #args < 1 then
            Utils.Notify(src, 'Usage: /car [model]', 'error')
            return
        end
        AdminVehicles.RequestSpawn(src, src, args[1])
    end)

    lib.addCommand('setmodel', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'setmodel', args) then return end
        local src = tonumber(source)
        if #args < 2 then
            Utils.Notify(src, 'Usage: /setmodel [id/name] [model]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        local model = args[2]
        TriggerClientEvent('peleg-admin:client:setPlayerModel', targetId, model)
        Utils.Notify(src, 'Player model set to: ' .. model, 'success')
    end)

    lib.addCommand('setammo', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'setammo', args) then return end
        local src = tonumber(source)
        if #args < 2 then
            Utils.Notify(src, 'Usage: /setammo [id/name] [amount]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        local amount = tonumber(args[2])
        if not amount or amount < 0 then
            Utils.Notify(src, 'Invalid ammo amount.', 'error')
            return
        end
        pendingAmmoUpdates[targetId] = {
            amount = math.floor(amount),
            adminId = src,
            expiresAt = os.time() + 15
        }
        TriggerClientEvent('peleg-admin:client:setPlayerAmmo', targetId, amount)
        Utils.Notify(src, 'Player ammo set to: ' .. amount, 'success')
    end)

    lib.addCommand('dv', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'dv', args) then return end
        local src = tonumber(source)
        TriggerClientEvent('peleg-admin:client:deleteNearestVehicle', src)
    end)

    lib.addCommand('setjob', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'setjob', args) then return end
        local src = tonumber(source)
        if #args < 2 then
            Utils.Notify(src, 'Usage: /setjob [id/name] [job] [grade]', 'error')
            return
        end

        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end

        local jobName = tostring(args[2] or ''):gsub("^%s+", ""):gsub("%s+$", "")
        local grade = tonumber(args[3]) or 0
        if jobName == '' then
            Utils.Notify(src, 'Invalid job name.', 'error')
            return
        end

        local success = Bridge.SetJob and Bridge.SetJob(targetId, jobName, grade) or false
        if not success then
            Utils.Notify(src, 'Failed to set job.', 'error')
            return
        end

        if Database and Database.LogAdminAction then
            Database.LogAdminAction(
                Bridge.GetIdentifier(src),
                GetPlayerName(src),
                'set_job',
                GetPlayerName(targetId),
                string.format('Set job to %s (Grade: %s)', jobName, tostring(grade)),
                nil,
                src,
                Bridge.GetIdentifier(targetId)
            )
        end

        Utils.Notify(src, ('Set %s job to %s (Grade: %s)'):format(GetPlayerName(targetId) or tostring(targetId), jobName, tostring(grade)), 'success')
    end)
    
        lib.addCommand('reloadpermissions', false, function(source, args, rawCommand)
        local src = source
        if src > 0 and not Permissions.has_permission(src, 'admin.permissions') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'No permission', 'error')
            return
        end
        local success = Permissions.reload_permissions()
        if src > 0 then
            if success then
                TriggerClientEvent('peleg-admin:client:notify', src, 'Permissions reloaded successfully', 'success')
            else
                TriggerClientEvent('peleg-admin:client:notify', src, 'Failed to reload permissions', 'error')
            end
        end
    end)
    lib.addCommand('addadmin', false, function(source, args, rawCommand)
        local src = source
        if src > 0 and not Permissions.has_permission(src, 'admin.permissions') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'No permission', 'error')
            return
        end
        if #args < 2 then
            if src > 0 then
                TriggerClientEvent('peleg-admin:client:notify', src, 'Usage: /addadmin [identifier] [group]', 'error')
            end
            return
        end
        local identifier = args[1]
        local group = args[2]
        local allowed = src == 0
        if not allowed and Permissions.can_manage_admin(src, identifier) then
            for _, entry in pairs(Permissions.get_admin_groups()) do
                if entry.name == group then
                    allowed = Permissions.can_manage_group(src, entry)
                    break
                end
            end
        end
        local success = allowed and Permissions.add_admin(identifier, group)
        if src > 0 then
            if success then
                TriggerClientEvent('peleg-admin:client:notify', src, 'Admin added successfully', 'success')
            else
                TriggerClientEvent('peleg-admin:client:notify', src, 'Failed to add admin', 'error')
            end
        end
    end)
    lib.addCommand('removeadmin', false, function(source, args, rawCommand)
        local src = source
        if src > 0 and not Permissions.has_permission(src, 'admin.permissions') then
            TriggerClientEvent('peleg-admin:client:notify', src, 'No permission', 'error')
            return
        end
        if #args < 1 then
            if src > 0 then
                TriggerClientEvent('peleg-admin:client:notify', src, 'Usage: /removeadmin [identifier]', 'error')
            end
            return
        end
        local identifier = args[1]
        local success = (src == 0 or Permissions.can_manage_admin(src, identifier)) and Permissions.remove_admin(identifier)
        if src > 0 then
            if success then
                TriggerClientEvent('peleg-admin:client:notify', src, 'Admin removed successfully', 'success')
            else
                TriggerClientEvent('peleg-admin:client:notify', src, 'Failed to remove admin', 'error')
            end
        end
    end)
    
    lib.addCommand('adminjail', false, function(source, args, rawCommand)
        local src = tonumber(source)
        if src <= 0 then return end
        if not Permissions.has_permission(src, 'admin.jail') then
            Utils.Notify(src, 'No permission', 'error')
            return
        end
        if #args < 2 then
            Utils.Notify(src, 'Usage: /adminjail [id/name] [hours] [reason]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        local hours = tonumber(args[2]) or 1
        table.remove(args, 1)
        table.remove(args, 1)
        local reason = table.concat(args, ' ')
        if reason == '' then reason = 'No reason specified' end
        TriggerEvent('peleg-admin:server:adminJail', targetId, hours, reason)
    end)

    lib.addCommand('removeadminjail', false, function(source, args, rawCommand)
        local src = tonumber(source)
        if src <= 0 then return end
        if not Permissions.has_permission(src, 'admin.jail.remove') then
            Utils.Notify(src, 'No permission', 'error')
            return
        end
        if #args < 1 then
            Utils.Notify(src, 'Usage: /removeadminjail [id/name]', 'error')
            return
        end
        local targetId = GetPlayerByIdentifier(args[1])
        if not targetId then
            Utils.Notify(src, 'Player not found.', 'error')
            return
        end
        TriggerEvent('peleg-admin:server:adminUnjail', targetId)
    end)
    
    lib.addCommand('noclip', false, function(source, args, rawCommand)
        if not HandleAdminCommand(source, 'noclip', args) then return end
        local src = tonumber(source)
        -- Route through server state so UI stays in sync
        if SelfOptions then
            local enabled = true
            -- Try to flip from current state if we have it cached
            enabled = not ((SelfOptions.GetPlayerState and SelfOptions.GetPlayerState(src).noclip) or false)
            SelfOptions.ToggleNoClip(src, enabled)
        else
            TriggerClientEvent('peleg-admin:client:toggleNoClip', src)
        end
    end)

    lib.addCommand('adminduty', false, function(source, args, rawCommand)
        local src = tonumber(source)
        if not src or src <= 0 then
            return
        end

        local hasAdminAccess = false
        if Permissions.has_permission_raw then
            hasAdminAccess = Permissions.has_permission_raw(src, 'admin.menu')
        else
            hasAdminAccess = Permissions.has_permission(src, 'admin.menu')
        end

        if not hasAdminAccess then
            Utils.Notify(src, 'You do not have permission to use this command.', 'error')
            return
        end

        if not (Config and Config.AdminDuty and Config.AdminDuty.Enabled == true) then
            if Permissions.set_player_duty then
                Permissions.set_player_duty(src, true)
            end
            Utils.Notify(src, 'Admin duty system is disabled in config. You are always on duty.', 'info')
            return
        end

        local onDuty = true
        if Permissions.toggle_player_duty then
            onDuty = Permissions.toggle_player_duty(src)
        end

        if not onDuty then
            TriggerClientEvent('peleg-admin:client:forceCloseAdminPanels', src)
        end

        Utils.Notify(src, onDuty and 'Admin duty enabled.' or 'Admin duty disabled.', onDuty and 'success' or 'warning')

        if Database and Database.LogAdminAction then
            local adminIdentifier = Bridge.GetIdentifier(src) or ('src:' .. tostring(src))
            local adminName = GetPlayerName(src) or ('Admin #' .. tostring(src))
            local action = onDuty and 'admin_duty_on' or 'admin_duty_off'
            local details = onDuty and 'Admin duty toggled ON' or 'Admin duty toggled OFF'
            Database.LogAdminAction(adminIdentifier, adminName, action, adminName, details, nil, src, adminIdentifier)
        end
    end)

    --- Command to sync admin users from config
    lib.addCommand('syncadmins', false, function(source, args, rawCommand)
        if source ~= 0 then
            if not Permissions.has_permission(source, 'admin.admins.manage') then
                TriggerClientEvent('chat:addMessage', source, {
                    color = {255, 0, 0},
                    multiline = true,
                    args = {"System", "You don't have permission to use this command."}
                })
                return
            end
        end
        
        local success = Permissions.syncAdminUsersFromConfig()
        if success then
            local message = "Admin users synced successfully from config."
            if source == 0 then
                print("^2[INFO] " .. message .. "^7")
            else
                TriggerClientEvent('chat:addMessage', source, {
                    color = {0, 255, 0},
                    multiline = true,
                    args = {"System", message}
                })
            end
        else
            local message = "Failed to sync admin users from config."
            if source == 0 then
                print("^1[ERROR] " .. message .. "^7")
            else
                TriggerClientEvent('chat:addMessage', source, {
                    color = {255, 0, 0},
                    multiline = true,
                    args = {"System", message}
                })
            end
        end
    end)
end)

AddEventHandler('peleg-admin:server:serverCommand', function(src, command, targetId, data)
    if command == 'weather' and data and data.type then
        TriggerClientEvent('peleg-admin:client:setWeather', -1, data.type)
        Utils.Notify(src, 'Weather changed to ' .. data.type, 'success')
    elseif command == 'time' and data and data.hour then
        local hour = data.hour
        local minute = data.minute or 0
        TriggerClientEvent('peleg-admin:client:setTime', -1, hour, minute)
        Utils.Notify(src, 'Time changed to ' .. hour .. ':' .. minute, 'success')
    end
end)

RegisterNetEvent('peleg-admin:server:checkNoClipAccess', function()
    local src = source
    if not Permissions.has_permission(src, 'self.noclip') then
        Utils.Notify(src, 'You do not have permission to use noclip', 'error')
        return
    end

    if SelfOptions then
        local enabled = not ((SelfOptions.GetPlayerState and SelfOptions.GetPlayerState(src).noclip) or false)
        SelfOptions.ToggleNoClip(src, enabled)
        return
    end

    TriggerClientEvent('peleg-admin:client:toggleNoClip', src)
end)
RegisterNetEvent('peleg-admin:server:checkTpmPermission', function()
    local src = source
    if not Permissions.has_permission(src, 'player.teleport.marker') then
        Utils.Notify(src, 'You do not have permission to teleport to marker', 'error')
        return
    end
    TriggerClientEvent('peleg-admin:client:executeTpm', src)
end)

RegisterNetEvent('peleg-admin:server:checkFixPermission', function()
    local src = source
    if not Permissions.has_permission(src, 'vehicle.repair') then
        Utils.Notify(src, 'You do not have permission to repair vehicles', 'error')
        return
    end
    TriggerClientEvent('peleg-admin:client:executeFix', src)
end)
