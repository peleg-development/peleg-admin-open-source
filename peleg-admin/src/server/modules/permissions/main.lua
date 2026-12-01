---@class Permissions
Permissions = {}
permissionsCache = {}
adminGroups = {}
local function permission_matches(grant, permission)
    if type(grant) ~= 'string' then return false end
    if grant == '*' or grant == permission then return true end
    if grant:sub(-2) ~= '.*' then return false end
    return permission:sub(1, #grant - 1) == grant:sub(1, -2)
end

local function trim_string(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:gsub("^%s+", ""):gsub("%s+$", "")
end

local function normalize_permission(permission)
    local checkedPermission = trim_string(permission)
    if checkedPermission == "" then
        return "admin.menu"
    end

    return checkedPermission
end

local function normalize_group_key(value)
    local raw = tostring(value or ""):lower()
    return raw:gsub("[%s%-%_]", "")
end

local fallbackDefaultFrameworkGroups = {
    owner = "god",
    superadmin = "admin",
    admin = "admin",
    moderator = "mod",
    helper = "mod",
    user = "user"
}

local fallbackFrameworkGroupOptions = {
    qb = { "god", "admin", "mod", "user" },
    qbx = { "god", "admin", "mod", "user" },
    esx = { "superadmin", "admin", "mod", "user" },
    vrp = { "admin", "moderator", "user" },
    standalone = { "owner", "admin", "mod", "user" },
    auto = { "god", "admin", "mod", "user" }
}

local frameworkDefaultGroupMaps = {
    qb = {
        owner = "god",
        superadmin = "god",
        admin = "admin",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    qbx = {
        owner = "god",
        superadmin = "god",
        admin = "admin",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    esx = {
        owner = "superadmin",
        superadmin = "superadmin",
        admin = "admin",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    vrp = {
        owner = "admin",
        superadmin = "admin",
        admin = "admin",
        moderator = "moderator",
        helper = "moderator",
        user = "user"
    },
    standalone = fallbackDefaultFrameworkGroups,
    auto = fallbackDefaultFrameworkGroups
}

local frameworkGroupAliases = {
    qb = {
        owner = "god",
        god = "god",
        superadmin = "god",
        ["super admin"] = "god",
        admin = "admin",
        administrator = "admin",
        mod = "mod",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    qbx = {
        owner = "god",
        god = "god",
        superadmin = "god",
        ["super admin"] = "god",
        admin = "admin",
        administrator = "admin",
        mod = "mod",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    esx = {
        owner = "superadmin",
        god = "superadmin",
        superadmin = "superadmin",
        ["super admin"] = "superadmin",
        admin = "admin",
        administrator = "admin",
        mod = "mod",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    vrp = {
        owner = "admin",
        god = "admin",
        superadmin = "admin",
        ["super admin"] = "admin",
        admin = "admin",
        administrator = "admin",
        mod = "moderator",
        moderator = "moderator",
        helper = "moderator",
        user = "user"
    },
    standalone = {
        owner = "owner",
        god = "owner",
        superadmin = "owner",
        ["super admin"] = "owner",
        admin = "admin",
        administrator = "admin",
        mod = "mod",
        moderator = "mod",
        helper = "mod",
        user = "user"
    },
    auto = {
        owner = "god",
        god = "god",
        superadmin = "god",
        ["super admin"] = "god",
        admin = "admin",
        administrator = "admin",
        mod = "mod",
        moderator = "mod",
        helper = "mod",
        user = "user"
    }
}

local function resolve_framework_group_from_map(groupName, mapping)
    if type(mapping) ~= "table" then
        return ""
    end

    local direct = trim_string(mapping[groupName])
    if direct ~= "" then
        return direct
    end

    local normalized = normalize_group_key(groupName)
    for key, value in pairs(mapping) do
        if normalize_group_key(key) == normalized then
            local resolved = trim_string(value)
            if resolved ~= "" then
                return resolved
            end
        end
    end

    return ""
end

---@param frameworkName string|nil
---@return string
local function get_active_framework_name(frameworkName)
    local framework = trim_string(frameworkName)
    if framework == "" then
        framework = trim_string(Config and Config.Framework or "")
    end
    if framework == "" and Bridge and Bridge.Config then
        framework = trim_string(Bridge.Config.Framework or "")
    end

    framework = framework:lower()
    if framework == "" then
        return "auto"
    end

    return framework
end

---@param frameworkName string
---@return table
local function get_framework_group_option_source(frameworkName)
    local configured = Config and Config.FrameworkGroupOptions or nil

    if type(configured) == "table" and type(configured[1]) == "string" then
        return configured
    end

    if type(configured) == "table" and type(configured[frameworkName]) == "table" then
        return configured[frameworkName]
    end

    if type(configured) == "table" and type(configured.default) == "table" then
        return configured.default
    end

    return fallbackFrameworkGroupOptions[frameworkName] or fallbackFrameworkGroupOptions.auto or {}
end

---@param value string
---@param frameworkName string
---@return string|nil
local function match_framework_group_option(value, frameworkName)
    local rawValue = trim_string(value)
    if rawValue == "" then
        return nil
    end

    local normalizedValue = normalize_group_key(rawValue)
    local options = get_framework_group_option_source(frameworkName)

    for _, option in ipairs(options) do
        local trimmedOption = trim_string(option)
        if trimmedOption ~= "" and normalize_group_key(trimmedOption) == normalizedValue then
            return trimmedOption
        end
    end

    return nil
end

function Permissions.normalize_framework_group(value, frameworkName)
    local rawValue = trim_string(value)
    if rawValue == "" then
        return ""
    end

    local activeFramework = get_active_framework_name(frameworkName)
    local matchedOption = match_framework_group_option(rawValue, activeFramework)
    if matchedOption then
        return matchedOption
    end

    local aliases = frameworkGroupAliases[activeFramework] or frameworkGroupAliases.auto or {}
    local aliasedValue = resolve_framework_group_from_map(rawValue, aliases)
    if aliasedValue ~= "" then
        return match_framework_group_option(aliasedValue, activeFramework) or trim_string(aliasedValue)
    end

    return rawValue
end

function Permissions.resolve_default_framework_group(groupName)
    local activeFramework = get_active_framework_name(nil)
    local configured = (Config and Config.DefaultGroupFrameworkMap) or {}
    local resolved = resolve_framework_group_from_map(groupName, configured)
    if resolved ~= "" then
        return Permissions.normalize_framework_group(resolved, activeFramework)
    end

    local defaults = frameworkDefaultGroupMaps[activeFramework] or frameworkDefaultGroupMaps.auto or fallbackDefaultFrameworkGroups
    local defaultGroup = resolve_framework_group_from_map(groupName, defaults)
    if defaultGroup == "" then
        defaultGroup = resolve_framework_group_from_map(groupName, fallbackDefaultFrameworkGroups)
    end

    return Permissions.normalize_framework_group(defaultGroup, activeFramework)
end

function Permissions.get_framework_group_options()
    local options = {}
    local seen = {}
    local framework = get_active_framework_name(nil)
    local source = get_framework_group_option_source(framework)

    for _, value in ipairs(source) do
        local group = Permissions.normalize_framework_group(value, framework)
        if group ~= "" and not seen[group] then
            seen[group] = true
            options[#options + 1] = group
        end
    end

    return options
end

local adminDutyState = {}

local function is_admin_duty_enabled()
    return Config and Config.AdminDuty and Config.AdminDuty.Enabled == true
end

local function get_default_duty_state()
    if not is_admin_duty_enabled() then
        return true
    end
    return Config.AdminDuty.DefaultOnDuty == true
end

local function is_duty_exempt_permission(permission)
    if permission == "admin.duty" then
        return true
    end
    return false
end

local function hasCachedPermission(playerId, permission)
    for _, identifier in ipairs(GetPlayerIdentifiers(playerId)) do
        local entry = permissionsCache[identifier]
        for _, grant in ipairs(entry and entry.permissions or {}) do
            if permission_matches(grant, permission) then return true end
        end
    end
    return false
end

local function has_permission_raw(playerId, permission)
    if playerId == 0 then return true end
    local id = math.tointeger(tonumber(playerId) or -1)
    return id ~= nil and id > 0 and hasCachedPermission(id, permission)
end

function Permissions.has_permission_raw(playerId, permission)
    return has_permission_raw(playerId, permission)
end

function Permissions.is_player_on_duty(playerId)
    if not playerId then
        return false
    end
    if playerId == 0 then
        return true
    end
    if not is_admin_duty_enabled() then
        return true
    end

    if adminDutyState[playerId] == nil then
        adminDutyState[playerId] = get_default_duty_state()
    end

    return adminDutyState[playerId] == true
end

function Permissions.set_player_duty(playerId, onDuty)
    if not playerId or playerId == 0 then
        return false
    end

    if not is_admin_duty_enabled() then
        adminDutyState[playerId] = true
        return true
    end

    adminDutyState[playerId] = onDuty == true
    return adminDutyState[playerId]
end

function Permissions.toggle_player_duty(playerId)
    if not playerId or playerId == 0 then
        return false
    end

    if not is_admin_duty_enabled() then
        adminDutyState[playerId] = true
        return true
    end

    local nextState = not Permissions.is_player_on_duty(playerId)
    adminDutyState[playerId] = nextState
    return nextState
end

function Permissions.can_use_permission_by_duty(playerId, permission)
    local checkedPermission = normalize_permission(permission)

    if not playerId then
        return false
    end
    if playerId == 0 then
        return true
    end
    if not is_admin_duty_enabled() then
        return true
    end
    if is_duty_exempt_permission(checkedPermission) then
        return true
    end

    -- Only enforce duty for staff/admin users
    if not has_permission_raw(playerId, "admin.menu") then
        return true
    end

    return Permissions.is_player_on_duty(playerId)
end

function Permissions.has_permission_gate(playerId, permission)
    local checkedPermission = normalize_permission(permission)

    if not has_permission_raw(playerId, checkedPermission) then
        return false
    end

    return Permissions.can_use_permission_by_duty(playerId, checkedPermission)
end

function Permissions.has_permission(playerId, permission)
    local checkedPermission = normalize_permission(permission)

    if not has_permission_raw(playerId, checkedPermission) then
        return false
    end

    if not Permissions.can_use_permission_by_duty(playerId, checkedPermission) then
        return false
    end

    return true
end

function Permissions.broadcast(permission, eventName, ...)
    for _, player in ipairs(GetPlayers()) do
        local playerId = tonumber(player)
        if hasCachedPermission(playerId, permission) and Permissions.can_use_permission_by_duty(playerId, permission) then
            TriggerClientEvent(eventName, playerId, ...)
        end
    end
end

function Permissions.can_delegate(playerId, grants)
    if type(grants) ~= 'table' or #grants > 256 then return false end
    for key, grant in pairs(grants) do
        if type(key) ~= 'number' or math.type(key) ~= 'integer' or key < 1 or key > #grants
            or type(grant) ~= 'string' or #grant > 100
            or (grant ~= '*' and not grant:match('^[%w_]+[%w_.]*%*?$'))
            or (grant:find('*', 1, true) and grant ~= '*' and grant:sub(-2) ~= '.*') then
            return false
        end
    end
    if playerId == 0 then return true end

    local callerGrants = {}
    for _, identifier in ipairs(GetPlayerIdentifiers(playerId)) do
        local entry = permissionsCache[identifier]
        for _, grant in ipairs(entry and entry.permissions or {}) do
            callerGrants[grant] = true
        end
    end

    if callerGrants['*'] then return true end
    for _, grant in ipairs(grants) do
        local covered = callerGrants[grant]
        local scope = grant
        while not covered do
            scope = scope:match('^(.*)%.[^.]+$')
            if not scope then break end
            covered = callerGrants[scope .. '.*']
        end
        if not covered then return false end
    end
    return true
end

function Permissions.can_manage_group(playerId, group)
    if not group or not Permissions.can_delegate(playerId, group.permissions) then return false end
    if Permissions.can_delegate(playerId, { '*' }) then return true end
    local frameworkGroup = group.frameworkGroup or ''
    local callerGroup = Permissions.get_player_framework_group(playerId)
    return frameworkGroup == '' or frameworkGroup == 'user' or frameworkGroup == callerGroup
end

function Permissions.can_manage_admin(playerId, identifier)
    if type(identifier) ~= 'string' or identifier == '' or #identifier > 100 then return false end
    local row = Database.fetchSingle('SELECT group_id FROM admin_users WHERE identifier = ?', { identifier })
    return not row or Permissions.can_manage_group(playerId, adminGroups[tonumber(row.group_id)])
end

function Permissions.normalize_permission(permission)
    return normalize_permission(permission)
end

AddEventHandler('playerDropped', function()
    local src = source
    adminDutyState[src] = nil
end)

function Permissions.get_permission_group(playerId)
    if not playerId then return nil end
    if playerId == 0 then return "admin" end
    local identifiers = GetPlayerIdentifiers(playerId)
    if not identifiers or #identifiers == 0 then return nil end
    for _, identifier in ipairs(identifiers) do
        local adminData = permissionsCache[identifier]
        if adminData then
            return adminData.group
        end
    end
    if Database then
        for _, identifier in ipairs(identifiers) do
            local result = Database.fetchAll([[
                SELECT ag.name as group_name, ag.permissions
                FROM admin_users au
                JOIN admin_groups ag ON au.group_id = ag.id
                WHERE au.identifier = ?
            ]], { identifier })
            if result and result[1] then
                permissionsCache[identifier] = {
                    group = result[1].group_name,
                    permissions = json.decode(result[1].permissions) or {}
                }
                return result[1].group_name
            end
        end
    end
    return nil
end

---@param groupName string
---@return table|nil
local function find_admin_group_by_name(groupName)
    if type(groupName) ~= "string" or groupName == "" then
        return nil
    end

    local normalized = normalize_group_key(groupName)
    for _, group in pairs(adminGroups) do
        if type(group) == "table" and normalize_group_key(group.name) == normalized then
            return group
        end
    end

    return nil
end

---@param groupName string
---@return string
function Permissions.get_group_framework_group(groupName)
    local normalizedGroupName = trim_string(groupName)
    if normalizedGroupName == "" then
        return ""
    end

    local cachedGroup = find_admin_group_by_name(normalizedGroupName)
    if cachedGroup then
        local cachedFrameworkGroup = Permissions.normalize_framework_group(cachedGroup.frameworkGroup or cachedGroup.framework_group)
        if cachedFrameworkGroup ~= "" then
            return cachedFrameworkGroup
        end
    end

    if Database then
        local result = Database.fetchAll("SELECT framework_group FROM admin_groups WHERE name = ? LIMIT 1", { normalizedGroupName })
        if type(result) == "table" and result[1] then
            local dbFrameworkGroup = Permissions.normalize_framework_group(result[1].framework_group)
            if dbFrameworkGroup ~= "" then
                return dbFrameworkGroup
            end
        end
    end

    return Permissions.resolve_default_framework_group(normalizedGroupName)
end

---@param playerId number
---@return string|nil, string|nil
function Permissions.get_player_framework_group(playerId)
    local groupName = Permissions.get_permission_group(playerId)
    if not groupName then
        return nil, nil
    end

    local frameworkGroup = Permissions.get_group_framework_group(groupName)
    if frameworkGroup == "" then
        return nil, groupName
    end

    return frameworkGroup, groupName
end

function Permissions.reload_permissions()
    permissionsCache = {}
    adminGroups = {}
    if Database then
        local groups = Database.fetchAll("SELECT * FROM admin_groups")
        if type(groups) == "table" then
            for _, group in ipairs(groups) do
                local rawFrameworkGroup = trim_string(group.framework_group)
                local normalizedFrameworkGroup = Permissions.normalize_framework_group(rawFrameworkGroup)
                adminGroups[group.id] = {
                    name = group.name,
                    permissions = json.decode(group.permissions) or {},
                    color = group.color,
                    frameworkGroup = normalizedFrameworkGroup
                }
                if adminGroups[group.id].frameworkGroup == "" then
                    adminGroups[group.id].frameworkGroup = Permissions.resolve_default_framework_group(group.name)
                    if adminGroups[group.id].frameworkGroup ~= "" then
                        Database.execute(
                            "UPDATE admin_groups SET framework_group = ? WHERE id = ? AND (framework_group IS NULL OR framework_group = '')",
                            { adminGroups[group.id].frameworkGroup, group.id }
                        )
                    end
                elseif normalize_group_key(rawFrameworkGroup) ~= normalize_group_key(adminGroups[group.id].frameworkGroup) then
                    Database.execute(
                        "UPDATE admin_groups SET framework_group = ? WHERE id = ?",
                        { adminGroups[group.id].frameworkGroup, group.id }
                    )
                end
            end
        end
        Permissions.refresh_admin_assignments()

        print("^2[INFO] Permissions reloaded successfully^7")
        return true
    else
        print("^1[ERROR] Database module not available to reload permissions^7")
        return false
    end
end

-- The web panel shares these tables and can change a role without restarting FiveM.
function Permissions.refresh_admin_assignments()
    local admins = MySQL.query.await([[
        SELECT au.identifier, ag.name AS group_name, ag.permissions
        FROM admin_users au
        JOIN admin_groups ag ON au.group_id = ag.id
    ]])
    local current = {}
    for _, admin in ipairs(admins) do
        local ok, grants = pcall(json.decode, admin.permissions or '[]')
        current[admin.identifier] = {
            group = admin.group_name,
            permissions = ok and type(grants) == 'table' and grants or {}
        }
    end
    permissionsCache = current
end

function Permissions.add_admin(identifier, groupName)
    if not identifier or not groupName then return false end
    if Database then
        local group = Database.fetchAll("SELECT id FROM admin_groups WHERE name = ?", { groupName })
        if not group or not group[1] then
            print("^1[ERROR] Admin group does not exist: " .. groupName .. "^7")
            return false
        end

        local existing = Database.fetchAll("SELECT id, group_id FROM admin_users WHERE identifier = ?", { identifier })
        if existing and existing[1] then
            if existing[1].group_id ~= group[1].id then
                Database.execute("UPDATE admin_users SET group_id = ? WHERE identifier = ?", { group[1].id, identifier })
                print("^2[INFO] Admin group updated: " .. identifier .. " to group " .. groupName .. "^7")
            else
                print("^3[INFO] Admin already exists in group: " .. identifier .. " in group " .. groupName .. "^7")
            end
        else
            Database.execute("INSERT INTO admin_users (identifier, group_id) VALUES (?, ?)", { identifier, group[1].id })
            print("^2[INFO] Admin added successfully: " .. identifier .. " to group " .. groupName .. "^7")
        end

        Permissions.reload_permissions()
        return true
    else
        print("^1[ERROR] Database module not available to add admin^7")
        return false
    end
end

function Permissions.remove_admin(identifier)
    if not identifier then return false end
    if Database then
        Database.execute("DELETE FROM admin_users WHERE identifier = ?", { identifier })
        permissionsCache[identifier] = nil
        print("^2[INFO] Admin removed successfully: " .. identifier .. "^7")
        return true
    else
        print("^1[ERROR] Database module not available to remove admin^7")
        return false
    end
end

function Permissions.get_admin_groups()
    return adminGroups
end

function Permissions.create_admin_group(name, permissions, color, frameworkGroup)
    if not name or not permissions then return false end
    if Database then
        local permsJson = json.encode(permissions)
        color = color or "primary"
        local normalizedFrameworkGroup = Permissions.normalize_framework_group(frameworkGroup)
        if normalizedFrameworkGroup == "" then
            normalizedFrameworkGroup = Permissions.resolve_default_framework_group(name)
        end

        Database.execute(
            "INSERT IGNORE INTO admin_groups (name, permissions, color, framework_group) VALUES (?, ?, ?, ?)",
            { name, permsJson, color, normalizedFrameworkGroup ~= "" and normalizedFrameworkGroup or nil }
        )
        local result = Database.fetchAll("SELECT id, framework_group FROM admin_groups WHERE name = ?", { name })
        if result and result[1] then
            local storedFrameworkGroup = Permissions.normalize_framework_group(result[1].framework_group)
            if storedFrameworkGroup == "" then
                storedFrameworkGroup = normalizedFrameworkGroup
            end
            adminGroups[result[1].id] = {
                name = name,
                permissions = permissions,
                color = color,
                frameworkGroup = storedFrameworkGroup
            }
        end
        print("^2[INFO] Admin group created: " .. name .. "^7")
        return true
    else
        print("^1[ERROR] Database module not available to create admin group^7")
        return false
    end
end

function Permissions.update_admin_group(groupId, name, permissions, color, frameworkGroup)
    if not groupId or not name or not permissions then return false end
    if Database then
        local permsJson = json.encode(permissions)
        color = color or "primary"
        local normalizedFrameworkGroup = Permissions.normalize_framework_group(frameworkGroup)
        if normalizedFrameworkGroup == "" then
            normalizedFrameworkGroup = Permissions.resolve_default_framework_group(name)
        end

        Database.execute(
            "UPDATE admin_groups SET name = ?, permissions = ?, color = ?, framework_group = ? WHERE id = ?",
            { name, permsJson, color, normalizedFrameworkGroup ~= "" and normalizedFrameworkGroup or nil, groupId }
        )

        adminGroups[groupId] = {
            name = name,
            permissions = permissions,
            color = color,
            frameworkGroup = normalizedFrameworkGroup
        }

        Permissions.reload_permissions()

        print("^2[INFO] Admin group updated: " .. name .. "^7")
        return true
    else
        print("^1[ERROR] Database module not available to update admin group^7")
        return false
    end
end

function Permissions.delete_admin_group(groupId)
    if not groupId then return false end
    if Database then
        local adminsInGroup = Database.fetchAll("SELECT COUNT(*) as count FROM admin_users WHERE group_id = ?", { groupId })
        if adminsInGroup and adminsInGroup[1] and adminsInGroup[1].count > 0 then
            print("^1[ERROR] Cannot delete admin group: Group has " .. adminsInGroup[1].count .. " admin(s) assigned^7")
            return false
        end

        Database.execute("DELETE FROM admin_groups WHERE id = ?", { groupId })
        adminGroups[groupId] = nil

        print("^2[INFO] Admin group deleted with ID: " .. groupId .. "^7")
        return true
    else
        print("^1[ERROR] Database module not available to delete admin group^7")
        return false
    end
end

--- Syncs admin users from config to database
--- @return boolean success Whether the sync was successful
function Permissions.syncAdminUsersFromConfig()
    if not SvConfig.AdminUsers then
        print("^1[WARNING] SvConfig.AdminUsers is not defined. No admin users will be synced.^7")
        return false
    end

    -- Check if database is ready
    if not Database then
        print("^1[ERROR] Database module not available^7")
        return false
    end

    -- Verify admin_groups table exists and has data
    local groups = Database.fetchAll("SELECT COUNT(*) as count FROM admin_groups")
    if not groups or not groups[1] or groups[1].count == 0 then
        print("^1[ERROR] Admin groups table is empty or not ready^7")
        return false
    end

    print("^3[DEBUG] Manually syncing admin users from config to database^7")

    local function findOrCreateGroup(groupName)
        local normalizedGroupName = normalize_group_key(groupName)

        for id, group in pairs(adminGroups) do
            if type(group) == "table" and normalize_group_key(group.name) == normalizedGroupName then
                return id, group
            end
        end

        local existingGroup = Database.fetchSingle([[
            SELECT id, name, permissions, color, framework_group
            FROM admin_groups
            WHERE LOWER(REPLACE(REPLACE(REPLACE(name, ' ', ''), '-', ''), '_', '')) = ?
            LIMIT 1
        ]], { normalizedGroupName })

        if existingGroup then
            local groupData = {
                name = existingGroup.name,
                permissions = json.decode(existingGroup.permissions or "[]") or {},
                color = existingGroup.color,
                frameworkGroup = Permissions.normalize_framework_group(existingGroup.framework_group)
            }
            adminGroups[existingGroup.id] = groupData
            return existingGroup.id, groupData
        end

        print("^3[DEBUG] Creating missing group: " .. tostring(groupName) .. "^7")
        local permissions = (Config.GroupPermissions and Config.GroupPermissions[groupName]) or { "*" }
        local defaultPerms = json.encode(permissions)
        local groupColor = "purple"
        local frameworkGroup = Permissions.resolve_default_framework_group(groupName)

        Database.execute([[
            INSERT IGNORE INTO admin_groups (name, permissions, color, framework_group)
            VALUES (?, ?, ?, ?)
        ]], { groupName, defaultPerms, groupColor, frameworkGroup ~= "" and frameworkGroup or nil })

        local createdGroup = Database.fetchSingle([[
            SELECT id, name, permissions, color, framework_group
            FROM admin_groups
            WHERE LOWER(REPLACE(REPLACE(REPLACE(name, ' ', ''), '-', ''), '_', '')) = ?
            LIMIT 1
        ]], { normalizedGroupName })

        if not createdGroup then
            return nil, nil
        end

        local groupData = {
            name = createdGroup.name,
            permissions = json.decode(createdGroup.permissions or "[]") or permissions,
            color = createdGroup.color or groupColor,
            frameworkGroup = Permissions.normalize_framework_group(createdGroup.framework_group)
        }
        if groupData.frameworkGroup == "" then
            groupData.frameworkGroup = frameworkGroup
        end

        adminGroups[createdGroup.id] = groupData
        print("^2[INFO] Created missing admin group: " .. createdGroup.name .. " (ID: " .. createdGroup.id .. ")^7")
        return createdGroup.id, groupData
    end

    for identifier, groupName in pairs(SvConfig.AdminUsers) do
        print("^3[DEBUG] Processing admin: " .. identifier .. " -> " .. groupName .. "^7")

        local existingAdmin = Database.fetchSingle("SELECT id FROM admin_users WHERE identifier = ? LIMIT 1", { identifier })

        if not existingAdmin then
            local groupId, groupData = findOrCreateGroup(groupName)
            if not groupId then
                print("^1[ERROR] Could not find or create group: " .. tostring(groupName) .. " for admin: " .. identifier .. "^7")
            else
                local success = Database.execute([[
                    INSERT IGNORE INTO admin_users (identifier, group_id)
                    VALUES (?, ?)
                ]], { identifier, groupId })

                if success then
                    print("^2[INFO] Added admin user: " .. identifier .. " to group: " .. groupData.name .. "^7")
                    permissionsCache[identifier] = {
                        group = groupData.name,
                        permissions = groupData.permissions or {}
                    }
                else
                    print("^1[ERROR] Failed to add admin user: " .. identifier .. " to group: " .. tostring(groupName) .. "^7")
                end
            end
        else
            print("^3[DEBUG] Admin user already exists: " .. identifier .. "^7")
        end
    end
    
    print("^2[INFO] Admin users sync completed^7")
    return true
end
