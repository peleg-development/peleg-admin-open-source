local function getDiscordIdFromSource(src)
    local identifiers = GetPlayerIdentifiers(src) or {}
    for _, identifier in ipairs(identifiers) do
        local discordId = tostring(identifier):match('^discord:(%d+)$')
        if discordId then
            return discordId
        end
    end
    return nil
end

local function isNonEmptyConfigValue(value)
    return type(value) == 'string' and value ~= '' and not value:find('YOUR_', 1, true)
end

local function trimString(value)
    if type(value) ~= 'string' then
        return ''
    end
    return value:gsub('^%s+', ''):gsub('%s+$', '')
end

local function looksLikeIdentifier(value)
    local lowered = trimString(value):lower()
    if lowered == '' then
        return false
    end

    return lowered:match('^license:') ~= nil
        or lowered:match('^steam:') ~= nil
        or lowered:match('^discord:') ~= nil
        or lowered:match('^xbl:') ~= nil
        or lowered:match('^live:') ~= nil
        or lowered:match('^fivem:') ~= nil
        or lowered:match('^ip:') ~= nil
end

local function getDefaultDiscordAvatarUrl(discordId, discriminator)
    local index = 0
    local discNumber = tonumber(discriminator or '')

    if discNumber and discNumber > 0 then
        index = discNumber % 5
    else
        local numericId = tonumber(discordId or '')
        if numericId then
            index = (numericId >> 22) % 6
        end
    end

    return ("https://cdn.discordapp.com/embed/avatars/%d.png"):format(index)
end

local function fetchDiscordJson(url, token)
    local done, status, body = false, -1, nil
    PerformHttpRequest(url, function(code, data)
        status = code
        body = data or ''
        done = true
    end, "GET", "", {
        ["Authorization"] = "Bot " .. token,
        ["Content-Type"] = "application/json"
    })

    local timeoutAt = GetGameTimer() + 8000
    while not done and GetGameTimer() < timeoutAt do
        Wait(0)
    end

    if not done or status < 200 or status >= 300 then
        return nil
    end

    local ok, payload = pcall(json.decode, body)
    if not ok or type(payload) ~= 'table' then
        return nil
    end

    return payload
end

local function fetchDiscordProfile(discordId)
    if not discordId or discordId == '' then
        return nil
    end

    local fallbackAvatarUrl = getDefaultDiscordAvatarUrl(discordId)
    local botConfig = SvConfig and SvConfig.DiscordBot or nil
    local token = botConfig and botConfig.Token or nil

    if not botConfig or botConfig.Enabled == false or not isNonEmptyConfigValue(token) then
        return {
            username = nil,
            avatarUrl = fallbackAvatarUrl
        }
    end

    local payload = nil
    local memberNick = nil
    local guildId = botConfig.GuildId

    if isNonEmptyConfigValue(guildId) then
        local guildMember = fetchDiscordJson(("https://discord.com/api/v10/guilds/%s/members/%s"):format(guildId, discordId), token)
        if guildMember then
            memberNick = trimString(guildMember.nick)
            if type(guildMember.user) == 'table' then
                payload = guildMember.user
            else
                payload = guildMember
            end
        end
    end

    if type(payload) ~= 'table' then
        payload = fetchDiscordJson(("https://discord.com/api/v10/users/%s"):format(discordId), token)
    end

    if type(payload) ~= 'table' then
        return {
            username = memberNick ~= '' and memberNick or nil,
            avatarUrl = fallbackAvatarUrl
        }
    end

    local avatarHash = payload.avatar
    local avatarUrl = fallbackAvatarUrl

    if type(avatarHash) == 'string' and avatarHash ~= '' then
        local ext = avatarHash:sub(1, 2) == 'a_' and 'gif' or 'png'
        avatarUrl = ("https://cdn.discordapp.com/avatars/%s/%s.%s?size=256"):format(discordId, avatarHash, ext)
    else
        avatarUrl = getDefaultDiscordAvatarUrl(discordId, payload.discriminator)
    end

    return {
        username = trimString(payload.global_name or payload.username or memberNick),
        avatarUrl = avatarUrl
    }
end

local function getAdminRowBySource(src)
    if not Database then
        return nil
    end

    local identifiers = GetPlayerIdentifiers(src) or {}
    if #identifiers > 0 then
        local placeholders = {}
        for _ = 1, #identifiers do
            table.insert(placeholders, '?')
        end

        local rows = Database.fetchAll(([[
            SELECT au.identifier, au.username, au.password, ag.name AS group_name
            FROM admin_users au
            JOIN admin_groups ag ON au.group_id = ag.id
            WHERE au.identifier IN (%s)
            LIMIT 1
        ]]):format(table.concat(placeholders, ",")), identifiers)

        if rows and rows[1] then
            return rows[1]
        end
    end

    local primaryIdentifier = Bridge.GetIdentifier(src)
    if primaryIdentifier then
        local rows = Database.fetchAll([[
            SELECT au.identifier, au.username, au.password, ag.name AS group_name
            FROM admin_users au
            JOIN admin_groups ag ON au.group_id = ag.id
            WHERE au.identifier = ?
            LIMIT 1
        ]], { primaryIdentifier })

        if rows and rows[1] then
            return rows[1]
        end
    end

    return nil
end

local function buildCurrentAdminProfile(src, adminRow)
    local discordId = getDiscordIdFromSource(src)
    local discordProfile = fetchDiscordProfile(discordId)
    local discordUsername = trimString(discordProfile and discordProfile.username or '')
    local playerName = trimString(GetPlayerName(src) or '')
    local adminUsername = trimString(adminRow and adminRow.username or '')

    if looksLikeIdentifier(adminUsername) then
        adminUsername = ''
    end

    local displayName = (discordUsername ~= '' and discordUsername)
        or (playerName ~= '' and playerName)
        or (adminUsername ~= '' and adminUsername)
        or 'Admin'

    return {
        identifier = (adminRow and adminRow.identifier) or (Bridge.GetIdentifier(src) or ''),
        username = adminRow and adminRow.username or nil,
        group = (adminRow and adminRow.group_name) or Permissions.get_permission_group(src),
        displayName = displayName,
        discordId = discordId,
        discordUsername = discordUsername ~= '' and discordUsername or nil,
        discordAvatar = discordProfile and discordProfile.avatarUrl or nil,
        hasPassword = adminRow and adminRow.password and adminRow.password ~= '' or false
    }
end

Callbacks.RegisterServerCallback('peleg-admin:getAdminGroups', function(source, cb)
    local src = source
    if not Permissions.has_permission(src, 'admin.admins')
        and not Permissions.has_permission(src, 'admin.admins.manage') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view admin groups.', 'error')
        cb(nil)
        return
    end

    local adminGroups = Permissions.get_admin_groups()

    local formattedGroups = {}
    for id, group in pairs(adminGroups) do
        table.insert(formattedGroups, {
            id = id,
            name = group.name,
            permissions = group.permissions,
            color = group.color or "primary",
            frameworkGroup = group.frameworkGroup or group.framework_group or ''
        })
    end

    cb(formattedGroups)
end)

Callbacks.RegisterServerCallback('peleg-admin:getFrameworkPermissionGroups', function(source, cb)
    local src = source
    if not Permissions.has_permission(src, 'admin.admins.manage') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage admin groups.', 'error')
        cb({})
        return
    end

    local groups = Permissions.get_framework_group_options and Permissions.get_framework_group_options() or {}
    cb(groups)
end)

Callbacks.RegisterServerCallback('peleg-admin:getAdminList', function(source, cb)
    local src = source
    if not Permissions.has_permission(src, 'admin.admins.manage') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view admins.', 'error')
        cb(nil)
        return
    end

    local admins = Bridge.GetAdminList()
    print(json.encode(admins))
    cb(admins)
end)

Callbacks.RegisterServerCallback('peleg-admin:getCurrentAdminProfile', function(source, cb)
    local src = source
    local adminRow = getAdminRowBySource(src)
    local hasPermission = Permissions.has_permission(src, 'admin.menu')

    if not adminRow and not hasPermission then
        cb(false, 'Permission denied')
        return
    end

    cb(true, buildCurrentAdminProfile(src, adminRow))
end)

local function canSaveGroup(src, name, grants, color, frameworkGroup)
    if type(name) ~= 'string' or not name:match('%S') or #name > 50 then return false end
    if color ~= nil and (type(color) ~= 'string' or #color > 20) then return false end
    if frameworkGroup ~= nil and (type(frameworkGroup) ~= 'string' or #frameworkGroup > 50) then return false end
    local mappedGroup = Permissions.normalize_framework_group(frameworkGroup)
    if mappedGroup == '' then mappedGroup = Permissions.resolve_default_framework_group(name) end
    return Permissions.can_manage_group(src, { permissions = grants, frameworkGroup = mappedGroup })
end

local function createGroup(src, reply, name, grants, color, frameworkGroup)
    if not Permissions.has_permission(src, 'admin.admins.manage')
        or not canSaveGroup(src, name, grants, color, frameworkGroup) then
        return reply(false, 'You cannot grant these permissions or this framework group.')
    end
    local success = Permissions.create_admin_group(name, grants, color, frameworkGroup)
    if success then
        Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'create_admin_group', nil,
            'Created admin group: ' .. name)
    end
    reply(success, success and 'Admin group created successfully' or 'Failed to create admin group')
end

local function editGroup(src, reply, groupId, name, grants, color, frameworkGroup)
    if not Permissions.has_permission(src, 'admin.admins.manage') then
        return reply(false, 'Permission denied')
    end
    groupId = math.tointeger(tonumber(groupId) or 0)
    if not Permissions.can_manage_group(src, Permissions.get_admin_groups()[groupId])
        or not canSaveGroup(src, name, grants, color, frameworkGroup) then
        return reply(false, 'You cannot edit this group or grant these permissions.')
    end
    local success = Permissions.update_admin_group(groupId, name, grants, color, frameworkGroup)
    if success then
        Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'edit_admin_group', nil,
            'Edited admin group: ' .. name)
    end
    reply(success, success and 'Admin group updated successfully' or 'Failed to update admin group')
end

Callbacks.RegisterServerCallback('admin.groups.create', createGroup)
Callbacks.RegisterServerCallback('peleg-admin:createAdminGroup', createGroup)
Callbacks.RegisterServerCallback('admin.groups.edit', editGroup)
Callbacks.RegisterServerCallback('peleg-admin:editAdminGroup', editGroup)

Callbacks.RegisterServerCallback('peleg-admin:deleteAdminGroup', function(source, cb, groupId)
    local src = source
    if not Permissions.has_permission(src, 'admin.groups.delete') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage admin groups.',
            'error')
        cb(false, 'Permission denied')
        return
    end

    if not groupId then
        cb(false, 'Missing group ID')
        return
    end

    groupId = math.tointeger(tonumber(groupId) or 0)
    if not Permissions.can_manage_group(src, Permissions.get_admin_groups()[groupId]) then
        return cb(false, 'Permission denied')
    end
    local success = Permissions.delete_admin_group(groupId)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'delete_admin_group', nil,
            'Deleted admin group with ID: ' .. groupId)
    end

    cb(success, success and 'Admin group deleted successfully' or 'Failed to delete admin group')
end)

local function canAssignGroup(src, groupName)
    for _, group in pairs(Permissions.get_admin_groups()) do
        if group.name == groupName then return Permissions.can_manage_group(src, group) end
    end
    return false
end

Callbacks.RegisterServerCallback('peleg-admin:updateAdminLevel', function(source, cb, identifier, level)
    local src = source
    if not Permissions.has_permission(src, 'admin.admins.manage') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage admins.', 'error')
        cb(false, 'Permission denied')
        return
    end

    if not identifier or not level then
        cb(false, 'Missing required information')
        return
    end

    if not Permissions.can_manage_admin(src, identifier) or not canAssignGroup(src, level) then
        return cb(false, 'Insufficient permissions to change this administrator')
    end

    local success = Bridge.UpdateAdminLevel(identifier, level)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetName = GetPlayerNameFromIdentifier(identifier)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'update_admin', targetName,
            'Updated admin level to: ' .. level, nil, src, identifier)
    end

    cb(success, success and 'Admin level updated successfully' or 'Failed to update admin level')
end)

local function changeCredentials(identifier, username, password)
    if username ~= nil and type(username) ~= 'string' then return false, 'Invalid username' end
    if password ~= nil and type(password) ~= 'string' then return false, 'Invalid password' end

    username = trimString(username)
    if username ~= '' and (#username > 100 or username:find('%c')) then
        return false, 'Invalid username'
    end
    if (password or '') == '' and username == '' then return false, 'No credential changes provided' end

    local updates, params = {}, {}
    if username ~= '' then
        local duplicate = Database.scalar('SELECT 1 FROM admin_users WHERE username = ? AND identifier <> ? LIMIT 1',
            { username, identifier })
        if duplicate then return false, 'Username is already in use' end
        updates[#updates + 1] = 'username = ?'
        params[#params + 1] = username
    end

    if password and password ~= '' then
        if #password < 12 or #password > 256 then return false, 'Password must be 12 to 256 bytes' end
        local result = promise.new()
        exports[GetCurrentResourceName()]:HashWebPassword(password, function(hash)
            result:resolve(hash)
        end)
        local hash = Citizen.Await(result)
        if type(hash) ~= 'string' then return false, 'Password hashing failed' end
        updates[#updates + 1] = 'password = ?'
        params[#params + 1] = hash
    end

    params[#params + 1] = identifier
    local affected = Database.execute('UPDATE admin_users SET ' .. table.concat(updates, ', ') .. ' WHERE identifier = ?', params)
    local success = affected == true or (type(affected) == 'number' and affected > 0)
    return success, success and 'Credentials updated' or 'No credentials changed'
end

Callbacks.RegisterServerCallback('peleg-admin:updateAdminCredentials', function(src, reply, identifier, username, password)
    if not Permissions.has_permission(src, 'web.passwords') or not Permissions.can_manage_admin(src, identifier) then
        return reply(false, 'Permission denied')
    end
    local success, message = changeCredentials(identifier, username, password)
    if success then
        Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'update_admin_credentials',
            nil, 'Updated admin credentials', nil, src, identifier)
    end
    reply(success, message)
end)

Callbacks.RegisterServerCallback('peleg-admin:updateMyCredentials', function(src, reply, password, username)
    if not Permissions.has_permission(src, 'admin.menu') then return reply(false, 'Permission denied') end
    local admin = getAdminRowBySource(src)
    if not admin then return reply(false, 'Admin account not found') end
    local success, message = changeCredentials(admin.identifier, username, password)
    if success then
        Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'update_own_credentials',
            nil, 'Updated own admin credentials', nil, src, admin.identifier)
    end
    reply(success, message)
end)

Callbacks.RegisterServerCallback('peleg-admin:removeAdmin', function(source, cb, identifier)
    local src = source
    if not Permissions.has_permission(src, 'admin.remove') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage admins.', 'error')
        cb(false, 'Permission denied')
        return
    end

    if not identifier then
        cb(false, 'Missing admin identifier')
        return
    end

    if not Permissions.can_manage_admin(src, identifier) then return cb(false, 'Permission denied') end
    local success = Permissions.remove_admin(identifier)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetName = GetPlayerNameFromIdentifier(identifier)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'remove_admin', targetName,
            'Removed admin: ' .. targetName, nil, src, identifier)
    end

    cb(success, success and 'Admin removed successfully' or 'Failed to remove admin')
end)

Callbacks.RegisterServerCallback('peleg-admin:addAdmin', function(source, cb, identifier, level, name)
    local src = source
    if not Permissions.has_permission(src, 'admin.add') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to manage admins.', 'error')
        cb(false, 'Permission denied')
        return
    end

    if not identifier or not level then
        cb(false, 'Missing required information')
        return
    end

    if not Permissions.can_manage_admin(src, identifier) or not canAssignGroup(src, level) then
        return cb(false, 'Insufficient permissions to change this administrator')
    end

    local success = Permissions.add_admin(identifier, level)

    if success and Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetName = name or "Unknown Player"
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'add_admin', targetName,
            'Added admin: ' .. targetName .. ' with level: ' .. level, nil, src, identifier)
    end

    cb(success, success and 'Admin added successfully' or 'Failed to add admin')
end)
