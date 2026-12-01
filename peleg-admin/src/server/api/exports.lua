---@param playerId number
---@param permission string
---@return boolean
local function api_has_permission(playerId, permission)
    if not Permissions or not Permissions.has_permission then
        return false
    end
    return Permissions.has_permission(playerId, permission)
end

---@param groupName string
---@param permissions string[]
---@param color string|nil
---@param frameworkGroup string|nil
---@return boolean
local function api_create_group(groupName, permissions, color, frameworkGroup)
    if not Permissions or not Permissions.create_admin_group then
        return false
    end
    if type(permissions) ~= 'table' then
        permissions = {}
    end
    return Permissions.create_admin_group(groupName, permissions, color or 'primary', frameworkGroup)
end

---@param groupId number
---@param groupName string
---@param permissions string[]
---@param color string|nil
---@param frameworkGroup string|nil
---@return boolean
local function api_update_group(groupId, groupName, permissions, color, frameworkGroup)
    if not Permissions or not Permissions.update_admin_group then
        return false
    end
    if type(permissions) ~= 'table' then
        permissions = {}
    end
    return Permissions.update_admin_group(groupId, groupName, permissions, color or 'primary', frameworkGroup)
end

---@param groupId number
---@return boolean
local function api_delete_group(groupId)
    if not Permissions or not Permissions.delete_admin_group then
        return false
    end
    return Permissions.delete_admin_group(groupId)
end

---@param identifier string
---@param groupName string
---@return boolean
local function api_add_admin(identifier, groupName)
    if not Permissions or not Permissions.add_admin then
        return false
    end
    return Permissions.add_admin(identifier, groupName)
end

---@param identifier string
---@return boolean
local function api_remove_admin(identifier)
    if not Permissions or not Permissions.remove_admin then
        return false
    end
    return Permissions.remove_admin(identifier)
end

---@return table
local function api_get_admin_groups()
    if not Permissions or not Permissions.get_admin_groups then
        return {}
    end
    return Permissions.get_admin_groups()
end

---@return string[]
local function api_get_framework_groups()
    if not Permissions or not Permissions.get_framework_group_options then
        return {}
    end
    return Permissions.get_framework_group_options()
end

---@return table
local function api_get_admin_list()
    if not Bridge or not Bridge.GetAdminList then
        return {}
    end
    return Bridge.GetAdminList()
end

---@return boolean
local function api_reload_permissions()
    if not Permissions or not Permissions.reload_permissions then
        return false
    end
    Permissions.reload_permissions()
    return true
end

exports('ApiHasPermission', function(playerId, permission)
    return api_has_permission(playerId, permission)
end)

exports('ApiCreateAdminGroup', function(groupName, permissions, color, frameworkGroup)
    return api_create_group(groupName, permissions, color, frameworkGroup)
end)

exports('ApiUpdateAdminGroup', function(groupId, groupName, permissions, color, frameworkGroup)
    return api_update_group(groupId, groupName, permissions, color, frameworkGroup)
end)

exports('ApiDeleteAdminGroup', function(groupId)
    return api_delete_group(groupId)
end)

exports('ApiAddAdmin', function(identifier, groupName)
    return api_add_admin(identifier, groupName)
end)

exports('ApiRemoveAdmin', function(identifier)
    return api_remove_admin(identifier)
end)

exports('ApiGetAdminGroups', function()
    return api_get_admin_groups()
end)

exports('ApiGetFrameworkGroups', function()
    return api_get_framework_groups()
end)

exports('ApiGetAdminList', function()
    return api_get_admin_list()
end)

exports('ApiReloadPermissions', function()
    return api_reload_permissions()
end)
