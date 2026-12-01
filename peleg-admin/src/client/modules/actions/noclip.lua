---@class NoClip
NoClip = {}

---@type boolean
local isEnabled = false
---@type vector3|nil
local lastCoords = nil
---@type number
local noClipSpeed = 3 -- 1..5
---@type any
local noClipEntity = nil -- ALWAYS the ped (fix: never set this to vehicle)
---@type integer
local noClipCam = -1

-- Save states properly
local wasPedCanBeDamagedBefore = true
local wasVehCanBeDamagedBefore = true
local wasPlayerInvincibleBefore = false

-- Also keep references so we can always restore BOTH the ped and the vehicle
local affected = { ped = nil, veh = nil }

-- Speed multipliers (base units per frame scaled by frame time)
local speedMultipliers = {
    [1] = 0.5,
    [2] = 1.0,
    [3] = 2.0,
    [4] = 5.0,
    [5] = 10.0
}

-- Control indices used
local CTRL = {
    LOOK_X = 1,
    LOOK_Y = 2,
    MOVE_W = 32,
    MOVE_S = 33,
    MOVE_A = 34,
    MOVE_D = 35,
    JUMP = 22,
    DUCK = 36,
    SPRINT = 21,
    TOGGLE = 47,      -- G
    ATTACK = 24,      -- LMB (ray-teleport)
    SPEED_UP = 96,    -- Numpad +
    SPEED_DOWN = 97   -- Numpad -
}

---@private
---@param value number
---@param lower number
---@param upper number
---@return number
local function clamp(value, lower, upper)
    if value < lower then return lower end
    if value > upper then return upper end
    return value
end

---@private
local function DisableControls()
    DisableControlAction(0, CTRL.MOVE_W, true)
    DisableControlAction(0, CTRL.MOVE_S, true)
    DisableControlAction(0, CTRL.MOVE_A, true)
    DisableControlAction(0, CTRL.MOVE_D, true)

    DisableControlAction(0, CTRL.DUCK, true)
    DisableControlAction(0, CTRL.SPRINT, true)
    DisableControlAction(0, CTRL.JUMP, true)

    DisableControlAction(0, CTRL.ATTACK, true)
    DisableControlAction(0, 30, true)
    DisableControlAction(0, 31, true)
    DisableControlAction(0, 71, true)
    DisableControlAction(0, 72, true)
    DisableControlAction(0, 75, true)
    DisableControlAction(0, 76, true)
    DisableControlAction(0, 44, true)
    DisableControlAction(0, 45, true)
    DisableControlAction(0, 140, true)
    DisableControlAction(0, 141, true)
    DisableControlAction(0, 142, true)
    DisableControlAction(0, 257, true)
    DisableControlAction(0, 263, true)
    DisableControlAction(0, 264, true)
end

---@param rotation table
---@return table
function RotationToDirection(rotation)
    local radZ = math.rad(rotation.z)
    local radX = math.rad(rotation.x)
    local cosX = math.abs(math.cos(radX))
    return { x = -math.sin(radZ) * cosX, y = math.cos(radZ) * cosX, z = math.sin(radX) }
end

---@private
---@param speed number
---@return string
local function getSpeedName(speed)
    local names = { [1] = "Very Slow", [2] = "Slow", [3] = "Normal", [4] = "Fast", [5] = "Very Fast" }
    return names[speed] or "Unknown"
end

---@param enabled boolean
---@param syncServer boolean|nil
local function syncNoClipState(enabled, syncServer)
    _G.PelegActiveSelfModes = _G.PelegActiveSelfModes or {}
    _G.PelegActiveSelfModes.noclip = enabled == true
    _G.PelegSelfState = _G.PelegSelfState or {}
    _G.PelegSelfState.noclip = enabled == true

    if syncServer ~= false then
        TriggerServerEvent('peleg-admin:server:syncNoClipState', enabled == true)
    end
end

-- FIX: split ped/vehicle setup (no ped natives on vehicles)
---@private
local function setupPedForNoClip(ped)
    if not ped or ped == 0 then return end
    SetEntityCollision(ped, false, false)
    SetEntityVisible(ped, false, false)
    SetEntityInvincible(ped, true)
    SetEntityCanBeDamaged(ped, false) -- :contentReference[oaicite:4]{index=4}
    SetEntityAlpha(ped, 0, false)
    FreezeEntityPosition(ped, true)
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)
    SetPedCanRagdoll(ped, false)
end

local function setupVehicleForNoClip(veh)
    if not veh or veh == 0 then return end
    SetEntityCollision(veh, false, false)
    SetEntityVisible(veh, false, false)
    SetEntityInvincible(veh, true)
    SetEntityCanBeDamaged(veh, false) -- :contentReference[oaicite:5]{index=5}
    SetEntityAlpha(veh, 0, false)
    FreezeEntityPosition(veh, true)
    SetEntityVelocity(veh, 0.0, 0.0, 0.0)
end

local function restorePed(ped, canBeDamaged, playerWasInvincible)
    if not ped or ped == 0 then return end
    SetEntityCollision(ped, true, true)
    SetEntityVisible(ped, true, false)
    ResetEntityAlpha(ped)
    SetEntityAlpha(ped, 255, false)
    FreezeEntityPosition(ped, false)
    SetPedCanRagdoll(ped, true)

    SetEntityCanBeDamaged(ped, canBeDamaged == true)          -- :contentReference[oaicite:6]{index=6}
    SetPlayerInvincible(PlayerId(), playerWasInvincible == true)
    SetEntityInvincible(ped, playerWasInvincible == true or not (canBeDamaged == true))
end

local function restoreVehicle(veh, canBeDamaged)
    if not veh or veh == 0 then return end
    SetEntityCollision(veh, true, true)
    SetEntityVisible(veh, true, false)
    ResetEntityAlpha(veh)
    SetEntityAlpha(veh, 255, false)
    FreezeEntityPosition(veh, false)

    SetEntityCanBeDamaged(veh, canBeDamaged == true)          -- :contentReference[oaicite:7]{index=7}
    SetEntityInvincible(veh, not (canBeDamaged == true))
end

---@private
local function GetEntityInFrontOfCam()
    local camCoords, camRot
    if noClipCam ~= -1 and DoesCamExist(noClipCam) then
        camCoords = GetCamCoord(noClipCam)
        camRot = GetCamRot(noClipCam, 2)
    else
        local gc = GetGameplayCamCoord()
        camCoords = vector3(gc.x, gc.y, gc.z)
        camRot = GetGameplayCamRot(2)
    end

    local dir = RotationToDirection(camRot)
    local dest = vector3(
        camCoords.x + dir.x * 25.0,
        camCoords.y + dir.y * 25.0,
        camCoords.z + dir.z * 25.0
    )

    -- FIX: ignore vehicle if present (so you don't ray-hit your own car)
    local ignoreEnt = (affected.veh and DoesEntityExist(affected.veh) and affected.veh) or noClipEntity or 0
    local ray = StartShapeTestRay(
        camCoords.x, camCoords.y, camCoords.z,
        dest.x, dest.y, dest.z,
        -1, ignoreEnt, 0
    )

    local _, hit, _, _, entityHit = GetShapeTestResult(ray)
    if hit == 1 and entityHit ~= 0 then
        return entityHit
    end
    return nil
end

---@return boolean
function NoClip.Enable()
    if isEnabled then return false end

    local ped = PlayerPedId()
    local playerCoords = GetEntityCoords(ped)
    lastCoords = playerCoords

    affected.ped = ped
    affected.veh = nil

    -- FIX: keep noClipEntity ALWAYS the ped
    noClipEntity = ped

    if IsPedInAnyVehicle(ped, false) then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh and veh ~= 0 and DoesEntityExist(veh) then
            affected.veh = veh
        end
    end

    wasPedCanBeDamagedBefore = GetEntityCanBeDamaged(ped) -- :contentReference[oaicite:2]{index=2}
    wasVehCanBeDamagedBefore = (affected.veh and GetEntityCanBeDamaged(affected.veh)) or true -- :contentR
    local playerInvincible = GetPlayerInvincible(PlayerId())
    wasPlayerInvincibleBefore = playerInvincible == true or playerInvincible == 1
    SetPlayerInvincible(PlayerId(), true)

    -- Prepare BOTH ped and vehicle
    setupPedForNoClip(affected.ped)
    if affected.veh then setupVehicleForNoClip(affected.veh) end

    -- Camera setup
    if noClipCam ~= -1 and DoesCamExist(noClipCam) then
        DestroyCam(noClipCam, false)
    end
    noClipCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamActive(noClipCam, true)
    RenderScriptCams(true, false, 0, true, true)
    SetCamCoord(noClipCam, playerCoords.x, playerCoords.y, playerCoords.z)

    local entRot = GetEntityRotation(noClipEntity, 2)
    SetCamRot(noClipCam, entRot.x, entRot.y, entRot.z, 2)

    isEnabled = true
    syncNoClipState(true)

    TriggerEvent('peleg-admin:client:notify', 'NoClip enabled - Speed: ' .. getSpeedName(noClipSpeed), 'success')
    TriggerServerEvent('peleg-admin:server:logAdminAction', 'noclip', 'enabled')

    CreateThread(function()
        while isEnabled do
            Wait(0)
            DisableControls()

            -- keep enforced (guard vs other scripts)
            setupPedForNoClip(affected.ped)
            if affected.veh then setupVehicleForNoClip(affected.veh) end

            -- camera look
            local camRot = GetCamRot(noClipCam, 2)
            local lookX = GetDisabledControlNormal(0, CTRL.LOOK_X)
            local lookY = GetDisabledControlNormal(0, CTRL.LOOK_Y)
            local newRot = vector3(
                clamp(camRot.x + (lookY * -10.0), -89.0, 89.0),
                camRot.y,
                camRot.z + (lookX * -10.0)
            )
            SetCamRot(noClipCam, newRot.x, newRot.y, newRot.z, 2)

            -- speed control
            if IsControlJustPressed(0, CTRL.SPEED_UP) then
                if noClipSpeed < 5 then
                    noClipSpeed = noClipSpeed + 1
                    TriggerEvent('peleg-admin:client:notify', 'NoClip speed: ' .. getSpeedName(noClipSpeed), 'info')
                end
            elseif IsControlJustPressed(0, CTRL.SPEED_DOWN) then
                if noClipSpeed > 1 then
                    noClipSpeed = noClipSpeed - 1
                    TriggerEvent('peleg-admin:client:notify', 'NoClip speed: ' .. getSpeedName(noClipSpeed), 'info')
                end
            end

            -- movement
            local dir = RotationToDirection(newRot)
            local right = { x = -dir.y, y = dir.x, z = 0.0 }
            local up = { x = 0.0, y = 0.0, z = 1.0 }

            local pos = GetCamCoord(noClipCam)
            local frame = GetFrameTime()
            local base = speedMultipliers[noClipSpeed] or 2.0
            if IsDisabledControlPressed(0, CTRL.SPRINT) then
                base = base * 3.0
            end
            local step = base * (10.0 * frame)

            if IsDisabledControlPressed(0, CTRL.MOVE_W) then
                pos = vector3(pos.x + dir.x * step, pos.y + dir.y * step, pos.z + dir.z * step)
            end
            if IsDisabledControlPressed(0, CTRL.MOVE_S) then
                pos = vector3(pos.x - dir.x * step, pos.y - dir.y * step, pos.z - dir.z * step)
            end
            if IsDisabledControlPressed(0, CTRL.MOVE_A) then
                pos = vector3(pos.x + right.x * step, pos.y + right.y * step, pos.z + right.z * step)
            end
            if IsDisabledControlPressed(0, CTRL.MOVE_D) then
                pos = vector3(pos.x - right.x * step, pos.y - right.y * step, pos.z - right.z * step)
            end
            if IsDisabledControlPressed(0, CTRL.JUMP) then
                pos = vector3(pos.x, pos.y, pos.z + up.z * step)
            end
            if IsDisabledControlPressed(0, CTRL.DUCK) then
                pos = vector3(pos.x, pos.y, pos.z - up.z * step)
            end

            SetCamCoord(noClipCam, pos.x, pos.y, pos.z)

            -- FIX: always move PED (this moves the vehicle too when inside it)
            SetPedCoordsKeepVehicle(affected.ped, pos.x, pos.y, pos.z)

            local heading = GetCamRot(noClipCam, 2).z
            SetEntityHeading(affected.ped, heading)
            if affected.veh and DoesEntityExist(affected.veh) then
                SetEntityHeading(affected.veh, heading)
            end

            -- teleport to entity in front (LMB)
            if IsDisabledControlJustPressed(0, CTRL.ATTACK) then
                local hitEnt = GetEntityInFrontOfCam()
                if hitEnt and DoesEntityExist(hitEnt) then
                    local epos = GetEntityCoords(hitEnt)
                    local tpos = vector3(epos.x, epos.y, epos.z + 2.0)
                    SetCamCoord(noClipCam, tpos.x, tpos.y, tpos.z)
                    SetPedCoordsKeepVehicle(affected.ped, tpos.x, tpos.y, tpos.z)
                    SetEntityHeading(affected.ped, heading)
                    if affected.veh and DoesEntityExist(affected.veh) then
                        SetEntityHeading(affected.veh, heading)
                    end
                end
            end

            -- toggle off (G)
            if IsControlJustPressed(0, CTRL.TOGGLE) or IsDisabledControlJustPressed(0, CTRL.TOGGLE) then
                RequestCollisionAtCoord(pos.x, pos.y, pos.z)
                NoClip.Disable()
                break
            end

            SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
        end
    end)

    return true
end

---@return boolean
function NoClip.Disable()
    if not isEnabled then return false end

    isEnabled = false
    syncNoClipState(false)

    local ped = PlayerPedId()
    local veh = affected.veh
    local entForPos = (veh and DoesEntityExist(veh) and veh) or ped

    -- source of truth: entity coords (NOT cam coords)
    local fp = GetEntityCoords(entForPos)
    lastCoords = fp

    DoScreenFadeOut(150)
    while not IsScreenFadedOut() do Wait(0) end

    -- stop scripted cam hard (prevents streaming/focus weirdness)
    if noClipCam ~= -1 and DoesCamExist(noClipCam) then
        SetCamActive(noClipCam, false)
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(noClipCam, false)
        noClipCam = -1
    else
        RenderScriptCams(false, false, 0, true, true)
    end

    ClearFocus()
    SetFocusPosAndVel(fp.x, fp.y, fp.z, 0.0, 0.0, 0.0)

    -- try to land on ground
    local x, y, z = fp.x, fp.y, fp.z
    local found, gz = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
    if found then
        z = gz + 1.0
    end

    -- keep frozen while loading collisions
    FreezeEntityPosition(ped, true)
    if veh and DoesEntityExist(veh) then FreezeEntityPosition(veh, true) end
    SetEntityVelocity(ped, 0.0, 0.0, 0.0)
    if veh and DoesEntityExist(veh) then SetEntityVelocity(veh, 0.0, 0.0, 0.0) end

    -- teleport (ped version moves vehicle too if inside)
    SetPedCoordsKeepVehicle(ped, x, y, z)

    -- force streaming/collision around landing (fixes "collision breaks when I move away")
    RequestCollisionAtCoord(x, y, z)
    RequestAdditionalCollisionAtCoord(x, y, z)

    NewLoadSceneStart(x, y, z, x, y, z, 50.0, 0)
    local start = GetGameTimer()
    while not IsNewLoadSceneLoaded() and (GetGameTimer() - start) < 5000 do
        Wait(0)
        RequestCollisionAtCoord(x, y, z)
        RequestAdditionalCollisionAtCoord(x, y, z)
    end
    NewLoadSceneStop()

    start = GetGameTimer()
    while not HasCollisionLoadedAroundEntity(ped) and (GetGameTimer() - start) < 5000 do
        Wait(0)
        RequestCollisionAtCoord(x, y, z)
    end

    restorePed(ped, wasPedCanBeDamagedBefore, wasPlayerInvincibleBefore)
    if veh and DoesEntityExist(veh) then
        restoreVehicle(veh, wasVehCanBeDamagedBefore)
    end

    FreezeEntityPosition(ped, false)
    if veh and DoesEntityExist(veh) then FreezeEntityPosition(veh, false) end

    ClearFocus()
    SetFocusEntity(ped)

    noClipEntity = nil
    affected.ped, affected.veh = nil, nil

    DoScreenFadeIn(150)

    TriggerEvent('peleg-admin:client:notify', 'NoClip disabled', 'success')
    TriggerServerEvent('peleg-admin:server:logAdminAction', 'noclip', 'disabled')

    return true
end

---@return boolean
function NoClip.Toggle()
    if isEnabled then
        return NoClip.Disable()
    else
        return NoClip.Enable()
    end
end

---@return boolean
function NoClip.IsEnabled()
    return isEnabled
end

---@return vector3|nil
function NoClip.GetLastCoords()
    return lastCoords
end

---@param speed number
---@return boolean
function NoClip.SetSpeed(speed)
    if speed >= 1 and speed <= 5 then
        noClipSpeed = speed
        _G.PelegSelfState = _G.PelegSelfState or {}
        _G.PelegSelfState.noClipSpeed = speed
        TriggerEvent('peleg-admin:client:notify', 'NoClip speed set to: ' .. getSpeedName(noClipSpeed), 'success')
        return true
    end
    return false
end
