---@class Spectate
Spectate = {}

local isSpectating = false
local spectateTargetPed = nil
local spectateTargetId = nil
local lastCoords = nil
local previousInvincibleState = false
local previousFrozenState = false
local previousVisibilityState = true
local spectateInfo = {
    active = false,
    target = nil,
    targetPed = nil,
    targetCoords = nil,
    playerCoords = nil
}

---@param rawPayload number|table
---@return table
local function normalizeSpectatePayload(rawPayload)
    if type(rawPayload) == 'table' then
        local coords = rawPayload.targetCoords
        if type(coords) == 'vector3' then
            coords = {
                x = coords.x,
                y = coords.y,
                z = coords.z
            }
        end

        if type(coords) == 'table' and coords.x and coords.y and coords.z then
            coords = {
                x = tonumber(coords.x) or 0.0,
                y = tonumber(coords.y) or 0.0,
                z = tonumber(coords.z) or 0.0
            }
        else
            coords = nil
        end

        return {
            targetId = tonumber(rawPayload.targetId or rawPayload.playerId or rawPayload.id),
            targetName = type(rawPayload.targetName) == 'string' and rawPayload.targetName or nil,
            targetCoords = coords
        }
    end

    return {
        targetId = tonumber(rawPayload),
        targetName = nil,
        targetCoords = nil
    }
end

local function requestSpectateCleanup()
    TriggerServerEvent('peleg-admin:server:endSpectate')
end

---@param playerPed number
local function restorePlayerState(playerPed)
    NetworkSetInSpectatorMode(false, spectateTargetPed or playerPed)

    if lastCoords and lastCoords.x and lastCoords.y and lastCoords.z then
        SetEntityCoords(playerPed, lastCoords.x, lastCoords.y, lastCoords.z, false, false, false, false)
    end

    SetEntityVisible(playerPed, previousVisibilityState, false)
    SetEntityInvincible(playerPed, previousInvincibleState)
    FreezeEntityPosition(playerPed, previousFrozenState)
    ClearFocus()
end

---@param coords table
---@param timeoutMs number|nil
local function loadSceneAroundCoords(coords, timeoutMs)
    if not coords or not coords.x or not coords.y or not coords.z then
        return
    end

    local x, y, z = coords.x, coords.y, coords.z
    RequestCollisionAtCoord(x, y, z)
    RequestAdditionalCollisionAtCoord(x, y, z)
    SetFocusPosAndVel(x, y, z, 0.0, 0.0, 0.0)

    NewLoadSceneStart(x, y, z, x, y, z, 50.0, 0)
    local deadline = GetGameTimer() + (timeoutMs or 3000)

    while GetGameTimer() < deadline do
        if IsNewLoadSceneLoaded() then
            break
        end

        Wait(0)
        RequestCollisionAtCoord(x, y, z)
        RequestAdditionalCollisionAtCoord(x, y, z)
    end

    NewLoadSceneStop()
end

---@param targetId number
---@param targetCoords table|nil
---@return number, number
local function resolveSpectateTarget(targetId, targetCoords)
    local targetPlayerIndex = -1
    local targetPed = 0

    for _ = 1, 80 do
        targetPlayerIndex = GetPlayerFromServerId(targetId)
        if targetPlayerIndex ~= -1 then
            targetPed = GetPlayerPed(targetPlayerIndex)
            if targetPed ~= 0 and DoesEntityExist(targetPed) then
                return targetPlayerIndex, targetPed
            end
        end

        if targetCoords then
        RequestCollisionAtCoord(targetCoords.x, targetCoords.y, targetCoords.z)
        RequestAdditionalCollisionAtCoord(targetCoords.x, targetCoords.y, targetCoords.z)
        SetFocusPosAndVel(targetCoords.x, targetCoords.y, targetCoords.z, 0.0, 0.0, 0.0)
        end

        Wait(100)
    end

    return -1, 0
end

---Enables spectate mode on a target player.
---@param rawPayload number|table The target player server ID or spectate payload.
---@return boolean
function Spectate.Enable(rawPayload)
    local payload = normalizeSpectatePayload(rawPayload)
    local targetId = payload.targetId

    if isSpectating then
        return Spectate.Disable()
    end

    local selfServerId = GetPlayerServerId(PlayerId())
    if not targetId or targetId == selfServerId then
        TriggerEvent('peleg-admin:client:notify', 'Cannot spectate yourself', 'error')
        return false
    end

    local playerPed = PlayerPedId()
    lastCoords = GetEntityCoords(playerPed)
    local wasInvincible = GetPlayerInvincible(PlayerId())
    previousInvincibleState = wasInvincible == true or wasInvincible == 1
    previousFrozenState = IsEntityPositionFrozen(playerPed)
    previousVisibilityState = IsEntityVisible(playerPed)

    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Wait(0) end

    if payload.targetCoords then
        loadSceneAroundCoords(payload.targetCoords, 4000)
        SetEntityCoords(playerPed, payload.targetCoords.x, payload.targetCoords.y, payload.targetCoords.z + 15.0, false,
            false, false, false)
        loadSceneAroundCoords(payload.targetCoords, 4000)
    end

    SetEntityVisible(playerPed, false, false)
    SetEntityInvincible(playerPed, true)
    FreezeEntityPosition(playerPed, true)

    local _, targetPed = resolveSpectateTarget(targetId, payload.targetCoords)
    if targetPed == 0 or not DoesEntityExist(targetPed) then
        print("^1[PelegAdmin][Client] Target ped not available after bucket/stream sync^7")
        restorePlayerState(playerPed)
        requestSpectateCleanup()
        DoScreenFadeIn(500)
        TriggerEvent('peleg-admin:client:notify', 'Target not available to spectate', 'error')
        return false
    end

    local targetCoords = GetEntityCoords(targetPed)
    spectateInfo = {
        active = true,
        target = targetId,
        targetPed = targetPed,
        targetCoords = targetCoords,
        playerCoords = lastCoords
    }

    isSpectating = true
    spectateTargetId = targetId
    spectateTargetPed = targetPed

    SetFocusEntity(targetPed)
    NetworkSetInSpectatorMode(true, targetPed)

    local targetName = payload.targetName or GetPlayerName(GetPlayerFromServerId(targetId)) or ('Player ' .. tostring(targetId))
    TriggerEvent('peleg-admin:client:notify', 'Now spectating ' .. targetName, 'success')
    SendNUIMessage({ action = 'updateSpectateState', active = true, targetId = targetId })
    DoScreenFadeIn(500)
    Spectate.UpdateTargetInfoLoop()
    return true
end

---Disables spectate mode and restores the player state.
---@param notifyServer boolean|nil When false, skips the server-side cleanup event.
---@return boolean
function Spectate.Disable(notifyServer)
    if not isSpectating then
        return false
    end

    local playerPed = PlayerPedId()
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Wait(0) end

    restorePlayerState(playerPed)

    isSpectating = false
    spectateTargetId = nil
    spectateTargetPed = nil
    spectateInfo.active = false
    spectateInfo.target = nil
    spectateInfo.targetPed = nil
    spectateInfo.targetCoords = nil
    spectateInfo.playerCoords = nil

    if notifyServer ~= false then
        requestSpectateCleanup()
    end

    TriggerEvent('peleg-admin:client:notify', 'Stopped spectating', 'info')
    SendNUIMessage({ action = 'updateSpectateState', active = false, targetId = 0 })
    DoScreenFadeIn(500)
    return true
end

---@return boolean
function Spectate.IsSpectating()
    return isSpectating
end

---@return table
function Spectate.GetTargetInfo()
    return spectateInfo
end

function Spectate.UpdateTargetInfoLoop()
    CreateThread(function()
        while isSpectating do
            if not spectateTargetPed or not DoesEntityExist(spectateTargetPed) then
                Spectate.Disable()
                TriggerEvent('peleg-admin:client:notify', 'Target player no longer available', 'error')
                break
            end

            local coords = GetEntityCoords(spectateTargetPed)
            local health = GetEntityHealth(spectateTargetPed)
            local armor = GetPedArmour(spectateTargetPed)
            spectateInfo.targetCoords = coords
            spectateInfo.targetHealth = health
            spectateInfo.targetArmor = armor

            if IsControlJustPressed(0, 177) then
                Spectate.Disable()
                break
            end

            Wait(200)
        end
    end)
end

---@param payload number|table
local function handleSpectateToggle(payload)
    local normalizedPayload = normalizeSpectatePayload(payload)

    if isSpectating and spectateTargetId == normalizedPayload.targetId then
        Spectate.Disable()
        return
    end

    if isSpectating then
        Spectate.Disable(false)
    end

    Spectate.Enable(normalizedPayload)
end

RegisterNetEvent('peleg-admin:client:spectate', handleSpectateToggle)
RegisterNetEvent('peleg-admin:client:startSpectate', handleSpectateToggle)

RegisterNetEvent('peleg-admin:client:stopSpectate', function(reason)
    if isSpectating then
        Spectate.Disable(false)
    end

    if type(reason) == 'string' and reason ~= '' then
        TriggerEvent('peleg-admin:client:notify', reason, 'info')
    end
end)

RegisterCommand('stopspectate', function()
    if isSpectating then
        Spectate.Disable()
    end
end, false)

CreateThread(function()
    while true do
        Wait(0)
        if isSpectating then
            DisableControlAction(0, 37, true) -- TAB
            DisableControlAction(0, 24, true) -- Attack
            DisableControlAction(0, 25, true) -- Aim
            DisableControlAction(0, 23, true) -- Enter Vehicle
            DisableControlAction(0, 27, true) -- Phone
        else
            Wait(1000)
        end
    end
end)
