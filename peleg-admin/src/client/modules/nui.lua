---@class NUI

NUI = {}
local isMenuOpen = false
local isCoordsOverlayEnabled = false

---Opens the NUI menu and requests initial data.
---@return void
function NUI.Open()
    if isMenuOpen then
        return
    end
    quickMenuOpen = false
    isMenuOpen = true
    SetNuiFocusKeepInput(false)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'closeQuickMenu' })
    if PushLocaleToUI then
        PushLocaleToUI()
    end

    local openState = {
        pending = 2,
        shown = false
    }

    local function tryShowPanel()
        if not isMenuOpen or openState.shown then
            return
        end

        openState.pending = openState.pending - 1
        if openState.pending <= 0 then
            openState.shown = true
            SendNUIMessage({ action = 'show', type = 'show' })
        end
    end

    -- Load server stats before opening dashboard UI
    print("^2[CALLBACKS] Requesting initial dashboard stats^7")
    Callbacks.TriggerServerCallback('getServerStats', function(serverInfo)
        if serverInfo then
            print("^2[CALLBACKS] Received initial server stats^7")
            SendNUIMessage({ action = 'updateServerInfo', serverInfo = serverInfo })
        else
            print("^1[CALLBACKS] Failed to get initial server stats^7")
        end
        tryShowPanel()
    end)

    -- Load players list before opening so players/dashboard contexts are ready
    Callbacks.TriggerServerCallback('getOnlinePlayerList', function(players)
        local safePlayers = players or {}
        SendNUIMessage({ action = 'updatePlayerList', players = safePlayers })
        SendNUIMessage({ action = 'setPlayers', players = safePlayers })
        tryShowPanel()
    end, "")

    TriggerServerEvent('peleg-admin:server:getDashboardData')

    -- Fallback to prevent stuck loading if a callback does not return
    SetTimeout(1400, function()
        if not isMenuOpen or openState.shown then
            return
        end
        openState.shown = true
        SendNUIMessage({ action = 'show', type = 'show' })
    end)
end

---Closes the NUI menu.
---@return void
function NUI.Close()
    if not isMenuOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
        return
    end
    isMenuOpen = false
    isCoordsOverlayEnabled = false
    if Spectate and Spectate.Disable then
        Spectate.Disable()
    end
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide', type = 'hide' })
end

---Toggles the NUI menu.
---@return void
function NUI.Toggle()
    if isMenuOpen then
        NUI.Close()
    else
        NUI.Open()
    end
end

---Returns whether the NUI menu is open.
---@return boolean
function NUI.IsOpen()
    return isMenuOpen
end

---Registers all NUI callbacks.
---@return void
function NUI.RegisterNUICallbacks()
    -- Admin UI & Theme callbacks
    RegisterNUICallback('close', function(data, cb)
        NUI.Close()
        quickMenuOpen = false
        cb({ status = 'ok' })
    end)

    RegisterNUICallback('closeQuickMenu', function(data, cb)
        quickMenuOpen = false
        SetNuiFocusKeepInput(false)
        if NUI.IsOpen() then
            SetNuiFocus(true, true)
        else
            SetNuiFocus(false, false)
        end
        cb({ status = 'ok' })
    end)

    RegisterNUICallback('getTheme', function(data, cb)
        cb({ status = 'ok', theme = exports['peleg-admin']:GetConfig().Theme or 'dark' })
    end)

    RegisterNUICallback('setLocale', function(data, cb)
        local localeCode = data and data.locale or ''
        if not SetAdminLocale then
            cb({ status = 'error', message = 'Locale system not initialized' })
            return
        end

        local ok, result = SetAdminLocale(localeCode)
        if not ok then
            cb({ status = 'error', message = result })
            return
        end

        cb({
            status = 'ok',
            locale = Locale and Locale.GetCurrent and Locale.GetCurrent() or 'en',
            availableLocales = Locale and Locale.GetAvailableLocales and Locale.GetAvailableLocales() or { 'en' },
            translations = Locale and Locale.GetUiTranslations and Locale.GetUiTranslations() or {}
        })
    end)

    RegisterNUICallback('copyToClipboard', function(data, cb)
        SendNUIMessage({ action = 'copyToClipboard', data = data.content })
        cb({ status = 'ok' })
    end)

    RegisterNUICallback('setNuiFocusKeepInput', function(data, cb)
        if data.enabled then
            -- Return to full quick menu focus after modal closes
            SetNuiFocus(true, true)
            SetNuiFocusKeepInput(false)
        else
            -- Menu close
            quickMenuOpen = false
            NUI.Close()
        end
        cb({ status = 'ok' })
    end)


    RegisterNUICallback('setNuiFocus', function(data, cb)
        if data.enabled then
            if data.mouse then
                -- While a modal is open (mouse allowed)
                SetNuiFocus(true, true)         -- keyboard = true, mouse = true
                SetNuiFocusKeepInput(false)
            else
                -- Return to keyboard-only menu after modal closes
                SetNuiFocus(true, false)
                SetNuiFocusKeepInput(true)
            end
        else
            -- Menu close
            quickMenuOpen = false
            NUI.Close()
        end
        cb({ status = 'ok' })
    end)


    RegisterNUICallback('refreshServerStats', function(data, cb)
        print("^3[PelegAdmin] Requesting server stats refresh^7")

        Callbacks.TriggerServerCallback('getServerStats', function(serverInfo)
            if serverInfo then
                print("^2[CALLBACKS] Received server stats^7")
                SendNUIMessage({ action = 'updateServerInfo', serverInfo = serverInfo })
            else
                print("^1[CALLBACKS] Failed to get server stats^7")
            end
            cb({ status = "ok" })
        end)
    end)


    RegisterNUICallback('setArmor', function(data, cb)
        Player.SetArmor(data.amount)
        cb({ status = "ok" })
    end)

    RegisterNUICallback('setHealth', function(data, cb)
        Player.SetHealth(data.amount)
        cb({ status = "ok" })
    end)


    RegisterNUICallback('toggleAllBlips', function(data, cb)
        Player.ToggleAllBlips()
        cb({ status = "ok" })
    end)

    RegisterNUICallback('copyCoords', function(data, cb)
        local coords = Player.GetCoordsString()
        SendNUIMessage({ action = 'copyToClipboard', data = coords })
        cb({ status = "ok", coords = coords })
    end)


    RegisterNUICallback('toggleShowCoords', function(data, cb)
        isCoordsOverlayEnabled = data and data.enabled == true
        SendNUIMessage({ action = 'toggleCoordsOverlay', enabled = isCoordsOverlayEnabled })

        if isCoordsOverlayEnabled then
            CreateThread(function()
                while isCoordsOverlayEnabled do
                    local playerPed = PlayerPedId()
                    local coords = GetEntityCoords(playerPed)
                    local heading = GetEntityHeading(playerPed)
                    SendNUIMessage({
                        action = 'updateCoordsOverlay',
                        coords = { x = coords.x, y = coords.y, z = coords.z, h = heading }
                    })
                    Wait(200)
                end
            end)
        end
        cb({ status = 'ok' })
    end)

    RegisterNUICallback('copyVector2', function(data, cb)
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local str = ('Vector2(%.2f, %.2f)'):format(coords.x, coords.y)
        SendNUIMessage({ action = 'copyToClipboard', data = str })
        cb({ status = 'ok', value = str })
    end)

    RegisterNUICallback('copyVector3', function(data, cb)
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local str = ('Vector3(%.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z)
        SendNUIMessage({ action = 'copyToClipboard', data = str })
        cb({ status = 'ok', value = str })
    end)

    RegisterNUICallback('copyVector4', function(data, cb)
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local heading = GetEntityHeading(ped)
        local str = ('Vector4(%.2f, %.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z, heading)
        SendNUIMessage({ action = 'copyToClipboard', data = str })
        cb({ status = 'ok', value = str })
    end)



    -- Server management callbacks
    RegisterNUICallback('getServerResources', function(data, cb)
        print("^3[PelegAdmin] Requesting server resources^7")

        Callbacks.TriggerServerCallback('peleg-admin:getServerResources', function(resources)
            if resources then
                SendNUIMessage({ action = 'updateResourcesList', resources = resources })
            end
            cb({ status = "ok" })
        end)
    end)

    RegisterNUICallback('stopResource', function(data, cb)
        if not data.resourceName then
            cb({ status = "error", message = "No resource name provided" })
            return
        end
        print("^3[PelegAdmin] Stopping resource: " .. data.resourceName .. "^7")

        Callbacks.TriggerServerCallback('peleg-admin:stopResource', function(success, message)
            cb({ status = success and "ok" or "error", message = message })
        end, data.resourceName)
    end)

    RegisterNUICallback('startResource', function(data, cb)
        if not data.resourceName then
            cb({ status = "error", message = "No resource name provided" })
            return
        end
        print("^3[PelegAdmin] Starting resource: " .. data.resourceName .. "^7")

        Callbacks.TriggerServerCallback('peleg-admin:startResource', function(success, message)
            cb({ status = success and "ok" or "error", message = message })
        end, data.resourceName)
    end)


    -- Ban management callbacks
    RegisterNUICallback('getBanList', function(data, cb)
        print("^3[PelegAdmin] Requesting ban list^7")

        Callbacks.TriggerServerCallback('peleg-admin:getBanList', function(banList)
            print(json.encode(banList))
            if banList then
                SendNUIMessage({ action = 'updateBanList', banList = banList })
            end
            cb({ status = "ok" })
        end)
    end)

    RegisterNUICallback('unbanPlayer', function(data, cb)
        if not data.banId then
            cb({ status = "error", message = "No ban ID provided" })
            return
        end
        print("^3[PelegAdmin] Unbanning player with ID: " .. data.banId .. "^7")

        Callbacks.TriggerServerCallback('peleg-admin:unbanPlayer', function(success, message)
            cb({ status = success and "ok" or "error", message = message })
        end, data.banId)
    end)

    RegisterNUICallback('gotoPlayer', function(data, cb)
        local targetId = data and tonumber(data.playerId) or nil
        if not targetId then
            cb({ status = "error", message = "No player ID provided" })
            return
        end
        print(("^3[PelegAdmin] Going to player: %s^7"):format(tostring(targetId)))

        Callbacks.TriggerServerCallback('peleg-admin:teleportToPlayer', function(success, message)
            cb({ status = success and "ok" or "error", message = message })
        end, targetId)
    end)

    -- Stop spectate from NUI
    RegisterNUICallback('stopSpectate', function(data, cb)
        if Spectate and Spectate.Disable then
            Spectate.Disable()
        end
        cb({ status = 'ok' })
    end)




    -- Admin group management callbacks


    -- Self Options callbacks


    RegisterNUICallback('resetAllStates', function(data, cb)
        print("^3[PelegAdmin] Resetting all player states^7")

        SelfOptions.ResetAllStates()

        cb({ status = "ok" })
    end)

    -- Quick menu compatibility callbacks
    local function pushPlayersToUi(players)
        local safePlayers = players or {}
        SendNUIMessage({ action = 'updatePlayerList', players = safePlayers })
        SendNUIMessage({ action = 'setPlayers', players = safePlayers })
        return safePlayers
    end

    local function fetchPlayersForQuickMenu(searchTerm, cb)
        Callbacks.TriggerServerCallback('getPlayerList', function(players)
            local safePlayers = pushPlayersToUi(players)
            cb({ status = "ok", players = safePlayers })
        end, searchTerm or "")
    end

    RegisterNUICallback('getPlayers', function(data, cb)
        fetchPlayersForQuickMenu(data and data.search or "", cb)
    end)

    RegisterNUICallback('getOnlinePlayers', function(data, cb)
        local searchTerm = data and data.search or ""
        Callbacks.TriggerServerCallback('getOnlinePlayerList', function(players)
            local safePlayers = pushPlayersToUi(players)
            cb({ status = "ok", players = safePlayers })
        end, searchTerm)
    end)

    RegisterNUICallback('getAllItems', function(data, cb)
        Callbacks.TriggerServerCallback('peleg-admin:getAllItems', function(response)
            if response and response.status == "ok" then
                SendNUIMessage({ action = 'updateItemList', items = response.items or {} })
                cb(response)
                return
            end
            cb(response or { status = "error", message = "Failed to load items", items = {} })
        end, data and data.search or '', data and data.limit or 40)
    end)

    RegisterNUICallback('healSelf', function(data, cb)
        Callbacks.TriggerServerCallback('peleg-admin:self:healPlayer', function(result)
            cb(result or { status = "error" })
        end)
    end)

    RegisterNUICallback('reviveSelf', function(data, cb)
        Callbacks.TriggerServerCallback('peleg-admin:self:revivePlayer', function(result)
            cb(result or { status = "error" })
        end)
    end)

    RegisterNUICallback('giveArmor', function(data, cb)
        local targetId = data and tonumber(data.playerId) or nil
        local selfId = GetPlayerServerId(PlayerId())
        if targetId and targetId > 0 and targetId ~= selfId then
            Callbacks.TriggerServerCallback('peleg-admin:setArmor', function(success, message)
                cb({ status = success and "ok" or "error", message = message })
            end, targetId, 100)
            return
        end

        Player.SetArmor(100)
        cb({ status = "ok" })
    end)

    RegisterNUICallback('suicide', function(data, cb)
        local targetId = data and tonumber(data.playerId) or nil
        local selfId = GetPlayerServerId(PlayerId())
        if targetId and targetId > 0 and targetId ~= selfId then
            Callbacks.TriggerServerCallback('peleg-admin:killPlayer', function(success, message)
                cb({ status = success and "ok" or "error", message = message })
            end, targetId)
            return
        end

        Player.KillPlayer()
        cb({ status = "ok" })
    end)

    RegisterNUICallback('fuelVehicle', function(data, cb)
        local targetId = data and tonumber(data.playerId) or nil
        local selfId = GetPlayerServerId(PlayerId())
        if targetId and targetId > 0 and targetId ~= selfId then
            Callbacks.TriggerServerCallback('peleg-admin:fuelPlayerVehicle', function(success, message)
                cb({ status = success and "ok" or "error", message = message })
            end, targetId)
            return
        end

        local ped = PlayerPedId()
        if not IsPedInAnyVehicle(ped, false) then
            cb({ status = "error", message = "You are not in a vehicle." })
            return
        end

        local vehicle = GetVehiclePedIsIn(ped, false)
        SetVehicleFuelLevel(vehicle, 100.0)
        if Entity and Entity(vehicle) and Entity(vehicle).state then
            Entity(vehicle).state:set('fuel', 100.0, true)
        end
        TriggerEvent('peleg-admin:client:notify', 'Vehicle refueled.', 'success')
        cb({ status = "ok" })
    end)

    local function applyToAllPlayers(callbackName)
        local selfServerId = GetPlayerServerId(PlayerId())
        local targets = {}

        for _, playerId in ipairs(GetActivePlayers()) do
            local targetServerId = GetPlayerServerId(playerId)
            if targetServerId and targetServerId ~= selfServerId then
                targets[#targets + 1] = targetServerId
            end
        end

        if #targets == 0 then
            TriggerEvent('peleg-admin:client:notify', 'No target players online.', 'error')
            return
        end

        for _, targetServerId in ipairs(targets) do
            Callbacks.TriggerServerCallback(callbackName, function()
            end, targetServerId)
        end
    end

    RegisterNUICallback('explodeAll', function(data, cb)
        applyToAllPlayers('peleg-admin:explodePlayer')
        cb({ status = "ok" })
    end)

    RegisterNUICallback('killAll', function(data, cb)
        applyToAllPlayers('peleg-admin:killPlayer')
        cb({ status = "ok" })
    end)

    RegisterNUICallback('freezeAll', function(data, cb)
        applyToAllPlayers('peleg-admin:freezePlayer')
        cb({ status = "ok" })
    end)

    RegisterNUICallback('setFireAll', function(data, cb)
        applyToAllPlayers('peleg-admin:burnPlayer')
        cb({ status = "ok" })
    end)

    RegisterNUICallback('ragdollAll', function(data, cb)
        applyToAllPlayers('peleg-admin:ragdollPlayer')
        cb({ status = "ok" })
    end)

    RegisterNUICallback('drunkAll', function(data, cb)
        applyToAllPlayers('peleg-admin:drunkPlayer')
        cb({ status = "ok" })
    end)

    -- ========================================
    -- PLAYER MANAGEMENT CALLBACKS
    -- ========================================

    RegisterNUICallback('giveItem', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId) or nil
        local itemName = tostring(data.itemName or ''):gsub("^%s+", ""):gsub("%s+$", "")
        local amount = tonumber(data.amount) or 1
        local metadata = data.metadata
        local idToPrint = targetId or "self"

        if itemName == '' then
            cb({ status = "error", message = "Invalid item name" })
            return
        end

        print(("^3[PelegAdmin] Giving item to player: %s^7"):format(tostring(idToPrint)))

        Callbacks.TriggerServerCallback('peleg-admin:giveItem', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Item given successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to give item: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end, targetId, itemName, amount, metadata)
    end)

    RegisterNUICallback('giveMoney', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local moneyType = tostring(data.moneyType or 'cash')
        local amount = tonumber(data.amount) or 1
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Giving money to: %s^7"):format(tostring(idToPrint)))

        Callbacks.TriggerServerCallback('peleg-admin:giveMoney', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Money given successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to give money: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end, targetId, moneyType, amount, isOffline, identifier)
    end)

    RegisterNUICallback('setMoney', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local moneyType = tostring(data.moneyType or 'cash')
        local amount = tonumber(data.amount) or 0
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Setting money for: %s^7"):format(tostring(idToPrint)))

        Callbacks.TriggerServerCallback('peleg-admin:setMoney', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Money set successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to set money: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end, targetId, moneyType, amount, isOffline, identifier)
    end)

    RegisterNUICallback('getPlayerMoney', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Getting money for: %s^7"):format(tostring(idToPrint)))

        Callbacks.TriggerServerCallback('peleg-admin:getPlayerMoney', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                SendNUIMessage({
                    action = 'updatePlayerMoney',
                    playerId = targetId,
                    money = response.money
                })
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to get player money: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end, targetId, isOffline, identifier)
    end)

    -- ========================================
    -- JOB MANAGEMENT CALLBACKS
    -- ========================================

    RegisterNUICallback('getJobs', function(data, cb)
        print("^3[PelegAdmin] Getting available jobs^7")

        Callbacks.TriggerServerCallback('peleg-admin:getJobs', function(response)
            if response.status == "ok" then
                SendNUIMessage({
                    action = 'updateJobs',
                    jobs = response.jobs
                })
            else
                TriggerEvent('peleg-admin:client:notify', 'Failed to get jobs: ' .. (response.message or 'Unknown error'),
                    'error')
            end
            cb(response)
        end)
    end)

    RegisterNUICallback('getGangs', function(data, cb)
        print("^3[PelegAdmin] Getting available gangs^7")

        Callbacks.TriggerServerCallback('peleg-admin:getGangs', function(response)
            if response.status == "ok" then
                SendNUIMessage({
                    action = 'updateGangs',
                    gangs = response.gangs
                })
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to get gangs: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end)
    end)

    RegisterNUICallback('getGroups', function(data, cb)
        print("^3[PelegAdmin] Getting available vRP groups^7")

        Callbacks.TriggerServerCallback('peleg-admin:getGroups', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                SendNUIMessage({
                    action = 'updateGroups',
                    groups = response.groups
                })
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to get groups: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end)
    end)

    RegisterNUICallback('setJob', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local jobName = data.jobName
        local grade = data.grade
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Setting job for: %s to %s (Grade: %s)^7"):format(tostring(idToPrint),
            tostring(jobName), tostring(grade)))

        Callbacks.TriggerServerCallback('peleg-admin:setJob', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Job set successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify', 'Failed to set job: ' .. (response.message or 'Unknown error'),
                    'error')
            end
            cb(response)
        end, targetId, jobName, grade, isOffline, identifier)
    end)

    RegisterNUICallback('setGang', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local gangName = data.gangName
        local grade = data.grade
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Setting gang for: %s to %s (Grade: %s)^7"):format(tostring(idToPrint),
            tostring(gangName), tostring(grade)))

        Callbacks.TriggerServerCallback('peleg-admin:setGang', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Gang set successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify', 'Failed to set gang: ' .. (response.message or 'Unknown error'),
                    'error')
            end
            cb(response)
        end, targetId, gangName, grade, isOffline, identifier)
    end)

    RegisterNUICallback('addGroup', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local groupName = data.groupName
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Adding vRP group for: %s to %s^7"):format(tostring(idToPrint), tostring(groupName)))

        Callbacks.TriggerServerCallback('peleg-admin:addGroup', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Group added successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify', 'Failed to add group: ' .. (response.message or 'Unknown error'),
                    'error')
            end
            cb(response)
        end, targetId, groupName, isOffline, identifier)
    end)

    RegisterNUICallback('removeGroup', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local groupName = data.groupName
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Removing vRP group for: %s from %s^7"):format(tostring(idToPrint), tostring(groupName)))

        Callbacks.TriggerServerCallback('peleg-admin:removeGroup', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                TriggerEvent('peleg-admin:client:notify', 'Group removed successfully', 'success')
            else
                TriggerEvent('peleg-admin:client:notify', 'Failed to remove group: ' .. (response.message or 'Unknown error'),
                    'error')
            end
            cb(response)
        end, targetId, groupName, isOffline, identifier)
    end)

    RegisterNUICallback('getPlayerJobInfo', function(data, cb)
        data = data or {}
        local targetId = tonumber(data.playerId)
        local isOffline = data.isOffline == true
        local identifier = data.identifier
        local idToPrint = targetId or identifier or "self"
        print(("^3[PelegAdmin] Getting job info for: %s^7"):format(tostring(idToPrint)))

        Callbacks.TriggerServerCallback('peleg-admin:getPlayerJobInfo', function(response)
            response = type(response) == "table" and response or { status = "error", message = "No response from server" }
            if response.status == "ok" then
                SendNUIMessage({
                    action = 'updatePlayerJobInfo',
                    playerId = targetId,
                    jobInfo = response.jobInfo
                })
            else
                TriggerEvent('peleg-admin:client:notify',
                    'Failed to get player job info: ' .. (response.message or 'Unknown error'), 'error')
            end
            cb(response)
        end, targetId, isOffline, identifier)
    end)
    
    -- Console callbacks
    RegisterNUICallback('getConsoleMessages', function(data, cb)
        TriggerServerEvent('peleg-admin:server:getConsoleMessages')
        cb('ok')
    end)

    RegisterNUICallback('executeConsoleCommand', function(data, cb)
        data = data or {}
        if data.command then
            TriggerServerEvent('peleg-admin:server:executeConsoleCommand', data.command)
        end
        cb('ok')
    end)
end

-- Console event handlers
RegisterNetEvent('peleg-admin:client:consoleMessage')
AddEventHandler('peleg-admin:client:consoleMessage', function(messageData)
    SendNUIMessage({
        type = 'consoleMessage',
        messageType = messageData.type,
        message = messageData.message,
        source = messageData.source,
        playerId = messageData.playerId,
        playerName = messageData.playerName,
        playerIdentifier = messageData.playerIdentifier
    })
end)

RegisterNetEvent('peleg-admin:client:receiveConsoleMessages')
AddEventHandler('peleg-admin:client:receiveConsoleMessages', function(messages)
    for _, message in ipairs(messages) do
        SendNUIMessage({
            type = 'consoleMessage',
            messageType = message.type,
            message = message.message,
            source = message.source,
            playerId = message.playerId,
            playerName = message.playerName,
            playerIdentifier = message.playerIdentifier
        })
    end
end)

RegisterNetEvent('peleg-admin:client:consoleCommandResult')
AddEventHandler('peleg-admin:client:consoleCommandResult', function(result)
    SendNUIMessage({
        type = 'consoleCommandResult',
        success = result.success,
        error = result.error,
        message = result.message
    })
end)
