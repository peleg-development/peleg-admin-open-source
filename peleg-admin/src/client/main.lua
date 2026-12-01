---@class AdminClient
AdminClient = {}

quickMenuOpen = false

function AdminClient.Init()
    NUI.RegisterNUICallbacks()

    return true
end

Citizen.CreateThread(function()
    AdminClient.Init()
end)

---@return nil
function CheckMenuAccess()
    TriggerServerEvent('peleg-admin:server:checkMenuAccess')
end

CreateThread(function()
    Wait(1000)
    AdminCommands.Register()

    if Config.EnableKeybinds then
        RegisterKeyMapping('adminmenu', 'Open Admin Menu', 'keyboard', Config.AdminMenuKey or 'F5')
        RegisterKeyMapping('admin', 'Open Quick Admin Menu', 'keyboard', Config.AdminMenuKey or 'F5')
        RegisterKeyMapping('pelegadmin_noclip', 'Toggle NoClip', 'keyboard', Config.NoClipKey or 'F4')
    end
    TriggerEvent('chat:addSuggestion', '/adminmenu', 'Open the admin menu')
    TriggerEvent('chat:addSuggestion', '/admin', 'Open the quick admin menu')
    TriggerEvent('chat:addSuggestion', '/noclip', 'Toggle noclip mode')
    TriggerEvent('chat:addSuggestion', '/tpm', 'Teleport to waypoint/marker')
    Wait(5000)
end)

exports('ToggleAdminMenu', function() CheckMenuAccess() end)
exports('IsInvisible', function()
    local playerPed = PlayerPedId()
    return not IsEntityVisible(playerPed)
end)
exports('IsGodModeEnabled', function() return GetPlayerInvincible(PlayerId()) end)

RegisterNetEvent('peleg-admin:client:openAdminPanel', function()
    if quickMenuOpen then
        TriggerEvent('peleg-admin:client:notify', 'Close quick menu before opening admin panel', 'error')
        return
    end
    NUI.Open()
end)

RegisterNetEvent('peleg-admin:client:openQuickMenu', function()
    if NUI.IsOpen() then
        TriggerEvent('peleg-admin:client:notify', 'Close admin panel before opening quick menu', 'error')
        return
    end

    -- Send twice to avoid rare NUI timing drops where focus is set but UI doesn't render.
    local function sendOpenQuickMenuMessage()
        if PushLocaleToUI then
            PushLocaleToUI()
        end
        SendNUIMessage({ action = 'openQuickMenu' })
    end

    sendOpenQuickMenuMessage()
    SetTimeout(120, function()
        if quickMenuOpen then
            sendOpenQuickMenuMessage()
        end
    end)

    -- Menu open (full NUI focus)
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    quickMenuOpen = true
    TriggerServerEvent('peleg-admin:server:getOnlinePlayers')
    TriggerServerEvent('peleg-admin:server:getServerStats')
end)

RegisterNetEvent('peleg-admin:client:closeQuickMenu', function()
    SendNUIMessage({ action = 'closeQuickMenu' })
    quickMenuOpen = false
    SetNuiFocusKeepInput(false)
    if NUI.IsOpen() then
        SetNuiFocus(true, true)
    else
        SetNuiFocus(false, false)
    end
end)

RegisterNetEvent('peleg-admin:client:forceCloseAdminPanels', function()
    quickMenuOpen = false
    SendNUIMessage({ action = 'closeQuickMenu' })

    if NUI and NUI.Close then
        NUI.Close()
    else
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
        SendNUIMessage({ action = 'hide', type = 'hide' })
    end
end)

RegisterNetEvent('peleg-admin:client:openBigMenu', function()
    if quickMenuOpen then
        TriggerEvent('peleg-admin:client:notify', 'Close quick menu before opening admin panel', 'error')
        return
    end
    NUI.Open()
end)

RegisterNetEvent('peleg-admin:client:checkMenuAccessResponse', function(hasAccess, adminData)
    if hasAccess then
        NUI.Open()
    else
        TriggerEvent('peleg-admin:client:notify', 'You do not have access to the admin menu', 'error')
    end
end)

RegisterNetEvent('peleg-admin:client:toggleNoClip', function(enabled)
    _G.PelegActiveSelfModes = _G.PelegActiveSelfModes or {}
    if type(enabled) == 'boolean' then
        _G.PelegActiveSelfModes.noclip = enabled
        if enabled and not NoClip.IsEnabled() then
            NoClip.Enable()
        elseif (not enabled) and NoClip.IsEnabled() then
            NoClip.Disable()
        end
    else
        NoClip.Toggle()
        _G.PelegActiveSelfModes.noclip = NoClip.IsEnabled()
    end
end)

-- existing entry point
RegisterNetEvent('peleg-admin:client:executeTpm', function()
    if type(SelfOptions) == 'table' and type(SelfOptions.TeleportToWaypoint) == 'function' then
        SelfOptions.TeleportToWaypoint()
        return
    end

    TriggerEvent('peleg-admin:client:notify', 'Teleport to waypoint is currently unavailable', 'error')
end)

-- server tells client it was denied or succeeded
RegisterNetEvent('peleg-admin:client:tpmResult', function(success, msg, type)
    TriggerEvent('peleg-admin:client:notify', msg, type or (success and 'success' or 'error'))
end)

RegisterNetEvent('peleg-admin:client:executeFix', function()
    local playerPed = PlayerPedId()
    if IsPedInAnyVehicle(playerPed, false) then
        local vehicle = GetVehiclePedIsIn(playerPed, false)
        SetVehicleEngineHealth(vehicle, 1000.0)
        SetVehicleEngineOn(vehicle, true, true, false)
        SetVehicleFixed(vehicle)
        SetVehicleDirtLevel(vehicle, 0.0)
        TriggerEvent('peleg-admin:client:notify', 'Vehicle fixed', 'success')
    else
        TriggerEvent('peleg-admin:client:notify', 'You must be in a vehicle', 'error')
    end
end)

RegisterNetEvent('peleg-admin:client:setPlayerModel', function(model)
    Player.SetPlayerModel(model)
end)

RegisterNetEvent('peleg-admin:client:setPlayerAmmo', function(amount)
    Player.SetPlayerAmmo(amount)
end)



RegisterCommand('admin', function()
    TriggerServerEvent('peleg-admin:server:checkQuickMenuAccess')
end, false)

Citizen.CreateThread(function()
    while true do
        Wait(60000)
    end
end)

-- Handle player data update events from server
RegisterNetEvent('peleg-admin:client:updatePlayerData', function(data)
    if data and data.action == 'refreshPlayerData' then
        -- Send message to NUI to refresh player data
        SendNUIMessage({
            action = 'refreshPlayerData',
            playerId = data.playerId
        })
    end
end)
