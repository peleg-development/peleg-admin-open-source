local PelegAdminSpectate = _G.PelegAdminSpectate or {
    sessions = {}
}
_G.PelegAdminSpectate = PelegAdminSpectate

local function serializeCoords(coords)
    if not coords then
        return nil
    end

    return {
        x = coords.x + 0.0,
        y = coords.y + 0.0,
        z = coords.z + 0.0
    }
end

---@param adminSrc number
---@param targetId number
---@return boolean, table|string
function PelegAdminSpectate.Start(adminSrc, targetId)
    adminSrc = tonumber(adminSrc)
    targetId = tonumber(targetId)

    if not adminSrc or adminSrc <= 0 then
        return false, 'Invalid admin'
    end

    if not targetId or targetId <= 0 or not GetPlayerName(targetId) then
        return false, 'Player not found'
    end

    if adminSrc == targetId then
        return false, 'Cannot spectate yourself'
    end

    local adminPed = GetPlayerPed(adminSrc)
    local targetPed = GetPlayerPed(targetId)
    if adminPed == 0 or not DoesEntityExist(adminPed) then
        return false, 'Admin player does not exist'
    end
    if targetPed == 0 or not DoesEntityExist(targetPed) then
        return false, 'Target player does not exist'
    end

    local session = PelegAdminSpectate.sessions[adminSrc]
    local originalBucket = session and session.originalBucket or GetPlayerRoutingBucket(adminSrc)
    local targetBucket = GetPlayerRoutingBucket(targetId)
    local payload = {
        targetId = targetId,
        targetName = GetPlayerName(targetId) or ('Player ' .. tostring(targetId)),
        targetBucket = targetBucket,
        originalBucket = originalBucket,
        targetCoords = serializeCoords(GetEntityCoords(targetPed))
    }

    PelegAdminSpectate.sessions[adminSrc] = {
        targetId = targetId,
        originalBucket = originalBucket,
        targetBucket = targetBucket,
        startedAt = os.time()
    }

    if GetPlayerRoutingBucket(adminSrc) ~= targetBucket then
        SetPlayerRoutingBucket(adminSrc, targetBucket)
    end

    return true, payload
end

---@param adminSrc number
---@return boolean
function PelegAdminSpectate.Stop(adminSrc)
    adminSrc = tonumber(adminSrc)
    if not adminSrc or adminSrc <= 0 then
        return false
    end

    local session = PelegAdminSpectate.sessions[adminSrc]
    if not session then
        return false
    end

    local originalBucket = tonumber(session.originalBucket) or 0
    if GetPlayerName(adminSrc) and GetPlayerRoutingBucket(adminSrc) ~= originalBucket then
        SetPlayerRoutingBucket(adminSrc, originalBucket)
    end

    PelegAdminSpectate.sessions[adminSrc] = nil
    return true
end

---@param targetId number
---@param reason string|nil
function PelegAdminSpectate.StopByTarget(targetId, reason)
    targetId = tonumber(targetId)
    if not targetId then
        return
    end

    local affectedAdmins = {}
    for adminSrc, session in pairs(PelegAdminSpectate.sessions) do
        if session.targetId == targetId then
            affectedAdmins[#affectedAdmins + 1] = adminSrc
        end
    end

    for i = 1, #affectedAdmins do
        local adminSrc = affectedAdmins[i]
        PelegAdminSpectate.Stop(adminSrc)
        if GetPlayerName(adminSrc) then
            TriggerClientEvent('peleg-admin:client:stopSpectate', adminSrc, reason)
        end
    end
end

AddEventHandler('playerDropped', function()
    local src = source
    PelegAdminSpectate.StopByTarget(src, 'Target disconnected.')
    PelegAdminSpectate.sessions[src] = nil
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    for adminSrc in pairs(PelegAdminSpectate.sessions) do
        PelegAdminSpectate.Stop(adminSrc)
    end
end)
