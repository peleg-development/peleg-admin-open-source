
---@class AdminUI
---@field isUIOpen boolean
---@field useReactUI boolean
local AdminUI = { isUIOpen = false, useReactUI = true }

---Sends a message to the NUI. For non-React UIs, converts "action" to "type".
---@param msg table The message table to send.
local function sendUIMessage(msg)
    if not AdminUI.useReactUI and msg.action then
        msg.type = msg.action
        msg.action = nil
    end
    SendNUIMessage(msg)
end

---@return table
local function buildLocalePayload()
    if not Locale or not Locale.GetCurrent then
        return {
            locale = 'en',
            availableLocales = { 'en' },
            translations = {}
        }
    end

    if Locale.ApplyConfig then
        Locale.ApplyConfig()
    end

    return {
        locale = Locale.GetCurrent() or 'en',
        availableLocales = Locale.GetAvailableLocales and Locale.GetAvailableLocales() or { 'en' },
        translations = Locale.GetUiTranslations and Locale.GetUiTranslations() or {}
    }
end

---@param value table|any
---@return table|any
local function cloneConfigValue(value)
    if type(value) ~= 'table' then
        return value
    end

    local copy = {}
    for key, entry in pairs(value) do
        if type(entry) == 'table' then
            local nested = {}
            for nestedKey, nestedEntry in pairs(entry) do
                nested[nestedKey] = nestedEntry
            end
            copy[key] = nested
        else
            copy[key] = entry
        end
    end

    return copy
end

---@return string
local function getEffectiveFramework()
    local configured = string.lower(tostring(Config.Framework or ''))
    if configured ~= '' and configured ~= 'auto' then
        return configured
    end

    if GetResourceState('qb-core') == 'started' then
        return 'qb'
    end

    if GetResourceState('es_extended') == 'started' then
        return 'esx'
    end

    if GetResourceState('qbx_core') == 'started' then
        return 'qbx'
    end

    if GetResourceState('vrp') == 'started' then
        return 'vrp'
    end

    return 'qb'
end

---@param framework string
---@return string
local function getEffectiveInventorySystem(framework)
    local configured = string.lower(tostring(Config.InventorySystem or ''))
    if configured ~= '' and configured ~= 'auto' then
        return configured
    end

    if GetResourceState('ox_inventory') == 'started' then
        return 'ox_inv'
    end

    if framework == 'vrp' then
        return 'vrp'
    end

    if framework == 'esx' then
        return 'esx'
    end

    if framework == 'qbx' then
        return 'qbx'
    end

    return 'qb'
end

---@return table
local function buildUiConfigPayload()
    local uiConfig = cloneConfigValue(Config)
    local effectiveFramework = getEffectiveFramework()

    uiConfig.Framework = effectiveFramework
    uiConfig.InventorySystem = getEffectiveInventorySystem(effectiveFramework)

    return uiConfig
end

---@return nil
function PushLocaleToUI()
    local payload = buildLocalePayload()
    sendUIMessage({
        action = 'setLocale',
        locale = payload.locale,
        availableLocales = payload.availableLocales,
        translations = payload.translations
    })
end

---@param localeCode string
---@return boolean, string
function SetAdminLocale(localeCode)
    if not Locale or not Locale.SetCurrent then
        return false, 'Locale system not available'
    end

    local wanted = tostring(localeCode or ''):lower():gsub('%s+', '')
    if wanted == '' then
        return false, _L and _L('Usage: /adminlang <locale>') or 'Usage: /adminlang <locale>'
    end

    if not Locale.SetCurrent(wanted) then
        local available = Locale.GetAvailableLocales and table.concat(Locale.GetAvailableLocales(), ', ') or 'en'
        local message = _L and _L('Invalid language. Available: {locales}', { locales = available })
            or ('Invalid language. Available: %s'):format(available)
        return false, message
    end

    Config.Locale = Locale.GetCurrent()
    PushLocaleToUI()
    return true, Locale.GetCurrent()
end

---Toggles the UI visibility.
---@param state boolean|nil Optional state to set; if nil, the UI visibility is toggled.
---@return nil
function ToggleUI(state)
    local desiredState = state

    if desiredState == nil then
        if NUI and NUI.IsOpen then
            desiredState = not NUI.IsOpen()
        else
            desiredState = not AdminUI.isUIOpen
        end
    end

    if NUI and NUI.Open and NUI.Close then
        if desiredState then
            NUI.Open()
        else
            NUI.Close()
        end

        AdminUI.isUIOpen = NUI.IsOpen and NUI.IsOpen() or desiredState
        return
    end

    AdminUI.isUIOpen = desiredState
    if AdminUI.useReactUI then
        sendUIMessage({ action = 'setVisible', show = AdminUI.isUIOpen })
        local adminLevel = exports['peleg-admin']:GetAdminLevel()
        if adminLevel then
            sendUIMessage({ action = 'setAdminLevel', level = adminLevel })
        end
    else
        sendUIMessage({ display = AdminUI.isUIOpen })
    end
    SetNuiFocusKeepInput(false)
    SetNuiFocus(AdminUI.isUIOpen, AdminUI.isUIOpen)
    if AdminUI.isUIOpen then
        CreateThread(function()
            while AdminUI.isUIOpen do
                DisableControlAction(0, 1, true)
                DisableControlAction(0, 2, true)
                DisableControlAction(0, 24, true)
                DisableControlAction(0, 25, true)
                DisableControlAction(0, 257, true)
                DisableControlAction(0, 263, true)
                DisableControlAction(0, 45, true)
                DisableControlAction(0, 44, true)
                DisableControlAction(0, 37, true)
                Wait(0)
            end
        end)
    end
end

---Returns the current UI visibility state.
---@return boolean
function IsUIOpen()
    if NUI and NUI.IsOpen then
        return NUI.IsOpen()
    end

    return AdminUI.isUIOpen
end

RegisterNetEvent('peleg-admin:client:updateServerStats', function(stats)
    sendUIMessage({ action = 'updateServerStats', data = stats })
end)

RegisterNetEvent('peleg-admin:client:updateOnlinePlayers', function(players)
    sendUIMessage({ action = 'updatePlayers', data = players })
end)

RegisterNetEvent('peleg-admin:client:updateLogs', function(logs)
    sendUIMessage({ action = 'updateLogs', data = logs })
end)

RegisterNetEvent('peleg-admin:client:updateBanList', function(bans)
    sendUIMessage({ action = 'updateBanList', data = bans })
end)

RegisterNetEvent('peleg-admin:client:updateAdmins', function(admins)
    sendUIMessage({ action = 'updateAdmins', data = admins })
end)

RegisterNetEvent('peleg-admin:client:notify', function(message, notiType)
    if AdminUI.useReactUI then
        sendUIMessage({ action = 'notification', message = message, type = notiType or 'info' })
    else
        sendUIMessage({ type = 'notification', message = message, notifType = notiType or 'info' })
    end
end)

exports('ToggleUI', ToggleUI)
exports('IsUIOpen', IsUIOpen)

RegisterNetEvent('peleg-admin:client:openAdminMenu', function()
    ToggleUI(true)
end)

RegisterNetEvent('peleg-admin:client:syncLocaleUi', function()
    PushLocaleToUI()
end)

RegisterNetEvent('peleg-admin:client:setLocale', function(localeCode)
    local ok, result = SetAdminLocale(localeCode)
    if ok then
        TriggerEvent('peleg-admin:client:notify', _L and _L('Language changed to {language}', { language = result }) or ('Language changed to ' .. result), 'success')
    else
        TriggerEvent('peleg-admin:client:notify', result, 'error')
    end
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    local payload = buildLocalePayload()
    sendUIMessage({
        action = 'initialize',
        config = buildUiConfigPayload(),
        locale = payload.locale,
        availableLocales = payload.availableLocales,
        translations = payload.translations
    })
end)

RegisterNetEvent('peleg-admin:client:openReportMenu', function()
    sendUIMessage({ action = 'openReportMenu' })
    SetNuiFocus(true, true)
end)

exports('IsUIVisible', function()
    return IsUIOpen()
end)

exports('SetUIVisible', function(visible)
    ToggleUI(visible)
end)

exports('SetLocale', function(localeCode)
    return SetAdminLocale(localeCode)
end)
