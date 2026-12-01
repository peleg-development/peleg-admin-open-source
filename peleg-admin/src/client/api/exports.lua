---@return boolean
local function is_admin_panel_open()
    return NUI and NUI.IsOpen and NUI.IsOpen() or false
end

---@return boolean
local function close_admin_panel()
    if NUI and NUI.Close then
        NUI.Close()
        return true
    end
    return false
end

---@return boolean
local function open_admin_panel()
    TriggerServerEvent('peleg-admin:server:checkMenuAccess')
    return true
end

---@return boolean
local function open_quick_menu()
    TriggerServerEvent('peleg-admin:server:checkQuickMenuAccess')
    return true
end

---@return boolean
local function close_quick_menu()
    TriggerEvent('peleg-admin:client:closeQuickMenu')
    return true
end

exports('ApiIsAdminPanelOpen', function()
    return is_admin_panel_open()
end)

exports('ApiIsQuickMenuOpen', function()
    return quickMenuOpen == true
end)

exports('ApiOpenAdminPanel', function()
    return open_admin_panel()
end)

exports('ApiCloseAdminPanel', function()
    return close_admin_panel()
end)

exports('ApiToggleAdminPanel', function()
    if is_admin_panel_open() then
        return close_admin_panel()
    end
    return open_admin_panel()
end)

exports('ApiOpenQuickMenu', function()
    return open_quick_menu()
end)

exports('ApiCloseQuickMenu', function()
    return close_quick_menu()
end)

---@param message string
---@param notiType string|nil
---@return boolean
local function send_notification(message, notiType)
    TriggerEvent('peleg-admin:client:notify', tostring(message or ''), tostring(notiType or 'info'))
    return true
end

exports('ApiNotify', function(message, notiType)
    return send_notification(message, notiType)
end)
