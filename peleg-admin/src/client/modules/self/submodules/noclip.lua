local function getSharedPlayerState()
    local state = _G.PelegSelfState
    if type(state) ~= 'table' then
        state = {
            noclip = false,
            godmode = false,
            invisible = false,
            superJump = false,
            fastRun = false,
            infiniteAmmo = false,
            noRagdoll = false,
            nightVision = false,
            thermalVision = false,
            noClipSpeed = 1.0
        }
        _G.PelegSelfState = state
    end

    return state
end

---@param enabled boolean
function SelfOptions.ToggleNoClip(enabled)
    local state = getSharedPlayerState()
    state.noclip = enabled == true

    if type(NoClip) ~= 'table' then
        return
    end

    if enabled then
        if type(NoClip.IsEnabled) == 'function' and not NoClip.IsEnabled() and type(NoClip.Enable) == 'function' then
            NoClip.Enable()
        end
        return
    end

    if type(NoClip.IsEnabled) == 'function' and NoClip.IsEnabled() and type(NoClip.Disable) == 'function' then
        NoClip.Disable()
    end
end

---@param speed number
function SelfOptions.SetNoClipSpeed(speed)
    local normalizedSpeed = tonumber(speed) or 1.0
    if normalizedSpeed <= 0 then
        normalizedSpeed = 1.0
    end

    local state = getSharedPlayerState()
    state.noClipSpeed = normalizedSpeed

    if type(NoClip) ~= 'table' or type(NoClip.SetSpeed) ~= 'function' then
        return
    end

    NoClip.SetSpeed(math.max(1, math.min(5, math.floor(normalizedSpeed + 0.5))))
end
