local comserveState = {
    active = false,
    busy = false,
    remaining = 0,
    total = 0,
    reason = '',
    admin = '',
    assignedAt = 0,
    locations = {},
    interactionRadius = 2.0,
    actionDurationMs = 4500,
    maxDistance = 140.0,
    teleportEachTask = false,
    animationScenario = 'WORLD_HUMAN_JANITOR',
    applyClothing = false
}

local lastDistanceTeleportAt = 0
local lastTeleportLocationIndex = nil
local savedAppearance = nil
local clothingApplied = false

local function showHelpText(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function sendComserveHud()
    if not comserveState.active then
        SendNUIMessage({ action = 'closeComserveHud' })
        return
    end

    SendNUIMessage({
        action = 'setComserveHud',
        comserve = {
            active = true,
            remaining = comserveState.remaining,
            total = comserveState.total,
            reason = comserveState.reason,
            admin = comserveState.admin,
            assignedAt = comserveState.assignedAt,
            applyClothing = comserveState.applyClothing
        }
    })
end

local function isFiniteNumber(value)
    local numberValue = tonumber(value)
    return numberValue ~= nil
        and numberValue == numberValue
        and numberValue ~= math.huge
        and numberValue ~= -math.huge
end

local function normalizeLocation(location)
    if type(location) ~= 'table' then
        return nil
    end

    local x = tonumber(location.x or location[1])
    local y = tonumber(location.y or location[2])
    local z = tonumber(location.z or location[3])
    if not (isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z)) then
        return nil
    end

    local normalized = { x = x, y = y, z = z }
    local heading = tonumber(location.h or location.w or location.heading or location[4])
    if isFiniteNumber(heading) then
        normalized.h = heading
    end

    return normalized
end

local function normalizeLocations(locations)
    local normalized = {}
    if type(locations) ~= 'table' then
        return normalized
    end

    for _, location in ipairs(locations) do
        local parsed = normalizeLocation(location)
        if parsed then
            normalized[#normalized + 1] = parsed
        end
    end

    return normalized
end

local function getConfiguredReturnLocation()
    local configured = Config and Config.Comserve and Config.Comserve.ReturnLocation or nil
    return normalizeLocation(configured)
end

local function resolveReturnLocation(payload)
    if type(payload) == 'table' then
        local payloadLocation = normalizeLocation(payload.returnLocation)
        if payloadLocation then
            return payloadLocation
        end
    end

    return getConfiguredReturnLocation()
end

local function getNearestLocation(coords)
    if #comserveState.locations == 0 then
        return nil, nil, nil
    end

    local referenceCoords = coords or GetEntityCoords(PlayerPedId())
    local nearestLocation = nil
    local nearestDistance = nil
    local nearestIndex = nil

    for index, location in ipairs(comserveState.locations) do
        local dist = #(referenceCoords - vector3(location.x, location.y, location.z))
        if not nearestDistance or dist < nearestDistance then
            nearestLocation = location
            nearestDistance = dist
            nearestIndex = index
        end
    end

    return nearestLocation, nearestDistance, nearestIndex
end

local function pickRandomTeleportLocation()
    local count = #comserveState.locations
    if count == 0 then
        return nil
    end

    local nextIndex = math.random(1, count)
    if count > 1 and nextIndex == lastTeleportLocationIndex then
        nextIndex = (nextIndex % count) + 1
    end

    lastTeleportLocationIndex = nextIndex
    return comserveState.locations[nextIndex]
end

local function drawComserveMarker(location, isNearest)
    local arrowAlpha = isNearest and 220 or 150
    local ringAlpha = isNearest and 150 or 100

    DrawMarker(
        1,
        location.x, location.y, location.z - 0.92,
        0.0, 0.0, 0.0,
        0.0, 0.0, 0.0,
        1.55, 1.55, 0.18,
        24, 196, 93, ringAlpha,
        false, false, 2, false,
        nil, nil, false
    )

    DrawMarker(
        20,
        location.x, location.y, location.z + 0.95,
        0.0, 0.0, 0.0,
        0.0, 0.0, 0.0,
        0.55, 0.55, 0.8,
        24, 196, 93, arrowAlpha,
        false, true, 2, false,
        nil, nil, false
    )
end

local function teleportToLocation(location)
    if not location then return end

    local ped = PlayerPedId()
    SetEntityCoords(ped, location.x, location.y, location.z + 0.15, false, false, false, false)
    if location.h then
        SetEntityHeading(ped, location.h)
    end
end

local function teleportToNearestLocation()
    local nearestLocation = select(1, getNearestLocation())
    if nearestLocation then
        teleportToLocation(nearestLocation)
    end
end

local function capturePedAppearance(ped)
    local snapshot = {
        components = {},
        props = {}
    }

    for componentId = 0, 11 do
        snapshot.components[#snapshot.components + 1] = {
            componentId = componentId,
            drawable = GetPedDrawableVariation(ped, componentId),
            texture = GetPedTextureVariation(ped, componentId),
            palette = GetPedPaletteVariation(ped, componentId)
        }
    end

    for propId = 0, 7 do
        snapshot.props[#snapshot.props + 1] = {
            propId = propId,
            drawable = GetPedPropIndex(ped, propId),
            texture = GetPedPropTextureIndex(ped, propId)
        }
    end

    return snapshot
end

local function applyPedAppearance(ped, snapshot)
    if not snapshot then
        return
    end

    for _, component in ipairs(snapshot.components or {}) do
        SetPedComponentVariation(
            ped,
            tonumber(component.componentId) or 0,
            tonumber(component.drawable) or 0,
            tonumber(component.texture) or 0,
            tonumber(component.palette) or 0
        )
    end

    for propId = 0, 7 do
        ClearPedProp(ped, propId)
    end

    for _, prop in ipairs(snapshot.props or {}) do
        local drawable = tonumber(prop.drawable) or -1
        local propId = tonumber(prop.propId) or 0

        if drawable < 0 then
            ClearPedProp(ped, propId)
        else
            SetPedPropIndex(ped, propId, drawable, tonumber(prop.texture) or 0, true)
        end
    end
end

local function getConfiguredComserveClothing()
    local clothingConfig = Config and Config.Comserve and Config.Comserve.Clothing or {}
    local ped = PlayerPedId()
    local model = GetEntityModel(ped)

    if model == joaat('mp_f_freemode_01') then
        return clothingConfig.Female
    end

    if model == joaat('mp_m_freemode_01') then
        return clothingConfig.Male
    end

    return nil
end

local function applyComserveClothing()
    if not comserveState.applyClothing then
        return
    end

    local ped = PlayerPedId()
    if ped == 0 then
        return
    end

    local outfit = getConfiguredComserveClothing()
    if type(outfit) ~= 'table' then
        return
    end

    if not savedAppearance then
        savedAppearance = capturePedAppearance(ped)
    end

    for _, component in ipairs(outfit.Components or {}) do
        SetPedComponentVariation(
            ped,
            tonumber(component.componentId) or 0,
            tonumber(component.drawable) or 0,
            tonumber(component.texture) or 0,
            tonumber(component.palette) or 0
        )
    end

    for propId = 0, 7 do
        ClearPedProp(ped, propId)
    end

    for _, prop in ipairs(outfit.Props or {}) do
        local propId = tonumber(prop.propId) or 0
        local drawable = tonumber(prop.drawable) or -1
        if drawable < 0 then
            ClearPedProp(ped, propId)
        else
            SetPedPropIndex(ped, propId, drawable, tonumber(prop.texture) or 0, true)
        end
    end

    clothingApplied = true
end

local function restoreComserveClothing(force)
    local clothingConfig = Config and Config.Comserve and Config.Comserve.Clothing or {}
    if not force and clothingConfig.RestoreOnFinish == false then
        savedAppearance = nil
        clothingApplied = false
        return
    end

    if not clothingApplied or not savedAppearance then
        savedAppearance = nil
        clothingApplied = false
        return
    end

    local ped = PlayerPedId()
    if ped ~= 0 then
        applyPedAppearance(ped, savedAppearance)
    end

    savedAppearance = nil
    clothingApplied = false
end

local function resetComserveState(payload)
    comserveState.active = false
    comserveState.busy = false
    comserveState.remaining = 0
    comserveState.total = 0
    comserveState.reason = ''
    comserveState.admin = ''
    comserveState.assignedAt = 0
    comserveState.locations = {}
    comserveState.interactionRadius = 2.0
    comserveState.actionDurationMs = 4500
    comserveState.maxDistance = 140.0
    comserveState.teleportEachTask = false
    comserveState.animationScenario = 'WORLD_HUMAN_JANITOR'
    comserveState.applyClothing = false
    lastTeleportLocationIndex = nil

    restoreComserveClothing(false)
    sendComserveHud()
end

local function applyComservePayload(payload)
    local fallbackLocations = (Config and Config.Comserve and Config.Comserve.Locations) or {}
    local normalizedPayloadLocations = normalizeLocations(payload.locations)
    local normalizedFallbackLocations = normalizeLocations(fallbackLocations)

    comserveState.active = true
    comserveState.busy = false
    comserveState.remaining = tonumber(payload.remaining) or 0
    comserveState.total = tonumber(payload.total) or comserveState.remaining
    comserveState.reason = tostring(payload.reason or '')
    comserveState.admin = tostring(payload.admin or 'Unknown')
    comserveState.assignedAt = tonumber(payload.assignedAt) or os.time()
    comserveState.locations = (#normalizedPayloadLocations > 0 and normalizedPayloadLocations) or normalizedFallbackLocations
    comserveState.interactionRadius = math.max(0.5, tonumber(payload.interactionRadius) or 2.0)
    comserveState.actionDurationMs = math.max(1000, tonumber(payload.actionDurationMs) or tonumber(payload.cleanDurationMs) or 4500)
    comserveState.maxDistance = math.max(5.0, tonumber(payload.maxDistance) or 140.0)
    comserveState.teleportEachTask = payload.teleportEachTask == true
    comserveState.animationScenario = tostring(payload.animationScenario or 'WORLD_HUMAN_JANITOR')
    comserveState.applyClothing = payload.applyClothing == true

    if comserveState.applyClothing then
        applyComserveClothing()
    else
        restoreComserveClothing(false)
    end

    sendComserveHud()
end

local function requestComserveState()
    Callbacks.TriggerServerCallback('peleg-admin:getMyComserve', function(response)
        if not response or response.status ~= 'ok' then return end

        if response.comserve and response.comserve.active then
            applyComservePayload(response.comserve)
            if response.comserve.teleportOnAssign ~= false then
                teleportToNearestLocation()
            end
        elseif comserveState.active then
            resetComserveState({})
        end
    end)
end

RegisterNetEvent('peleg-admin:client:startComserve', function(payload)
    if type(payload) ~= 'table' then return end
    if (tonumber(payload.remaining) or 0) <= 0 then return end

    applyComservePayload(payload)

    if payload.teleportOnAssign ~= false then
        teleportToNearestLocation()
    end

    TriggerEvent('peleg-admin:client:notify',
        ('Comserve started (%d/%d remaining).'):format(comserveState.remaining, comserveState.total),
        'warning')
end)

RegisterNetEvent('peleg-admin:client:comserveTaskUpdate', function(payload)
    if not comserveState.active then return end

    if type(payload) == 'table' then
        comserveState.remaining = tonumber(payload.remaining) or comserveState.remaining
        comserveState.total = tonumber(payload.total) or comserveState.total
        sendComserveHud()

        if tonumber(payload.penaltyAdded) and tonumber(payload.penaltyAdded) > 0 then
            return
        end
    end

    if comserveState.teleportEachTask then
        teleportToLocation(pickRandomTeleportLocation())
    end

    TriggerEvent('peleg-admin:client:notify',
        ('Comserve progress: %d/%d remaining.'):format(comserveState.remaining, comserveState.total),
        'info')
end)

RegisterNetEvent('peleg-admin:client:stopComserve', function(payload)
    local returnLocation = resolveReturnLocation(payload)
    local ped = PlayerPedId()
    if ped ~= 0 then
        ClearPedTasksImmediately(ped)
    end

    resetComserveState(payload)

    if returnLocation then
        teleportToLocation(returnLocation)
    end
end)

CreateThread(function()
    while true do
        if not comserveState.active then
            Wait(700)
        else
            Wait(0)

            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local nearestLocation, nearestDistance = getNearestLocation(coords)

            if not nearestLocation then
                Wait(500)
            else
                for _, location in ipairs(comserveState.locations) do
                    drawComserveMarker(location, location == nearestLocation)
                end

                if nearestDistance and nearestDistance > comserveState.maxDistance and not comserveState.busy then
                    local now = GetGameTimer()
                    if now - lastDistanceTeleportAt > 4500 then
                        lastDistanceTeleportAt = now
                        TriggerServerEvent('peleg-admin:server:comserveDistancePenalty')
                        teleportToNearestLocation()
                        TriggerEvent('peleg-admin:client:notify', 'Stay inside the comserve area and finish your tasks.',
                            'error')
                    end
                end

                if nearestDistance and nearestDistance <= comserveState.interactionRadius and not comserveState.busy then
                    showHelpText(('Press ~INPUT_CONTEXT~ to work this checkpoint (%d/%d left)'):format(
                        comserveState.remaining,
                        comserveState.total
                    ))

                    if IsControlJustPressed(0, 38) then
                        comserveState.busy = true
                        TriggerServerEvent('peleg-admin:server:comserveBeginTask')
                        TaskStartScenarioInPlace(ped, comserveState.animationScenario, 0, true)

                        local finishAt = GetGameTimer() + comserveState.actionDurationMs
                        while GetGameTimer() < finishAt do
                            Wait(0)
                            local secs = math.max(1, math.ceil((finishAt - GetGameTimer()) / 1000))
                            showHelpText(('Working... %ss'):format(secs))
                            DisableControlAction(0, 21, true)
                            DisableControlAction(0, 22, true)
                            DisableControlAction(0, 24, true)
                            DisableControlAction(0, 25, true)
                            DisableControlAction(0, 30, true)
                            DisableControlAction(0, 31, true)
                        end

                        ClearPedTasksImmediately(ped)
                        comserveState.busy = false
                        TriggerServerEvent('peleg-admin:server:comserveCompleteTask')
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerSpawned', function()
    SetTimeout(3500, requestComserveState)
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    SetTimeout(3500, requestComserveState)
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    restoreComserveClothing(true)
    SendNUIMessage({ action = 'closeComserveHud' })
end)
