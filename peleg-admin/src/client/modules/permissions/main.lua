RegisterNUICallback('getPermissions', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:server:getPermissions', function(permissions)
        if permissions then
            SendNUIMessage({ action = 'updatePermissions', permissions = permissions })
            cb({ status = "ok", permissions = permissions })
            return
        end
        cb({ status = "error", message = "No permissions" })
    end)
end)

RegisterNUICallback('getMyPermissions', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:server:getMyPermissions', function(perms)
        SendNUIMessage({ action = 'updateMyPermissions', permissions = perms or {} })
        cb({ status = 'ok', permissions = perms or {} })
    end)
end)

RegisterNUICallback('getAdminGroups', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getAdminGroups', function(groups)
        if groups then
            SendNUIMessage({ action = 'updateAdminGroups', groups = groups })
            cb({ status = "ok", groups = groups })
            return
        end
        cb({ status = "error", message = "No groups" })
    end)
end)

RegisterNUICallback('getFrameworkPermissionGroups', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getFrameworkPermissionGroups', function(groups)
        cb({ status = "ok", groups = groups or {} })
    end)
end)

RegisterNUICallback('getAdminList', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getAdminList', function(admins)
        if admins then
            SendNUIMessage({ action = 'updateAdminList', admins = admins })
            cb({ status = "ok", admins = admins })
            return
        end
        cb({ status = "error", message = "No admins" })
    end)
end)

RegisterNUICallback('getCurrentAdminProfile', function(data, cb)
    Callbacks.TriggerServerCallback('peleg-admin:getCurrentAdminProfile', function(success, profileOrMessage)
        if success then
            cb({ status = "ok", profile = profileOrMessage or {} })
            return
        end

        cb({ status = "error", message = profileOrMessage or "Failed to fetch admin profile" })
    end)
end)

RegisterNUICallback('createAdminGroup', function(data, cb)
    if not data.name or not data.permissions then
        cb({ status = "error", message = "Missing group name or permissions" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:createAdminGroup', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminGroups', function(groups)
                if groups then
                    SendNUIMessage({ action = 'updateAdminGroups', groups = groups })
                end
            end)
        end
        cb({ status = success and "ok" or "error", message = message })
    end, data.name, data.permissions, data.color or "primary", data.frameworkGroup)
end)

RegisterNUICallback('editAdminGroup', function(data, cb)
    if not data.groupId or not data.name or not data.permissions then
        cb({ status = "error", message = "Missing required group information" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:editAdminGroup', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminGroups', function(groups)
                if groups then
                    SendNUIMessage({ action = 'updateAdminGroups', groups = groups })
                end
            end)
        end
        cb({ status = success and "ok" or "error", message = message })
    end, data.groupId, data.name, data.permissions, data.color or "primary", data.frameworkGroup)
end)

RegisterNUICallback('deleteAdminGroup', function(data, cb)
    if not data.groupId then
        cb({ status = "error", message = "Missing group ID" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:deleteAdminGroup', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminGroups', function(groups)
                if groups then
                    SendNUIMessage({ action = 'updateAdminGroups', groups = groups })
                end
            end)
        end
        cb({ status = success and "ok" or "error", message = message })
    end, data.groupId)
end)

RegisterNUICallback('updateAdminLevel', function(data, cb)
    if not data.identifier or not data.level then
        cb({ status = "error", message = "Missing identifier or permission level" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:updateAdminLevel', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminList', function(admins)
                if admins then
                    SendNUIMessage({ action = 'updateAdminList', admins = admins })
                end
            end)
        end

        cb({ status = success and "ok" or "error", message = message })
    end, data.identifier, data.level)
end)

RegisterNUICallback('updateAdminCredentials', function(data, cb)
    if not data.identifier then
        cb({ status = "error", message = "Missing admin identifier" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:updateAdminCredentials', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminList', function(admins)
                if admins then
                    SendNUIMessage({ action = 'updateAdminList', admins = admins })
                end
            end)
        end

        cb({ status = success and "ok" or "error", message = message })
    end, data.identifier, data.username, data.password)
end)

RegisterNUICallback('updateMyAdminCredentials', function(data, cb)
    local username = data and data.username or nil
    local password = data and data.password or nil

    if (not username or tostring(username):match('^%s*$')) and (not password or tostring(password):match('^%s*$')) then
        cb({ status = "error", message = "No credential changes provided" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:updateMyCredentials', function(success, message)
        cb({ status = success and "ok" or "error", message = message })
    end, password, username)
end)

RegisterNUICallback('removeAdmin', function(data, cb)
    if not data.identifier then
        cb({ status = "error", message = "Missing admin identifier" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:removeAdmin', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminList', function(admins)
                if admins then
                    SendNUIMessage({ action = 'updateAdminList', admins = admins })
                end
            end)
        end

        cb({ status = success and "ok" or "error", message = message })
    end, data.identifier)
end)

RegisterNUICallback('addAdmin', function(data, cb)
    if not data.identifier or not data.level then
        cb({ status = "error", message = "Missing identifier or permission level" })
        return
    end

    Callbacks.TriggerServerCallback('peleg-admin:addAdmin', function(success, message)
        if success then
            Callbacks.TriggerServerCallback('peleg-admin:getAdminList', function(admins)
                if admins then
                    SendNUIMessage({ action = 'updateAdminList', admins = admins })
                end
            end)
        end

        cb({ status = success and "ok" or "error", message = message })
    end, data.identifier, data.level, data.name or "Unknown")
end)
