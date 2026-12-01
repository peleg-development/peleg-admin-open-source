-- Persist only grants this resource has made. A matching pre-existing grant belongs to its provider.
local prefix = 'peleg:framework-grant:'
local receipts = {}
local handle = StartFindKvp(prefix)
if handle and handle ~= -1 then
    while true do
        local key = FindKvp(handle)
        if not key then break end
        local ok, record = pcall(json.decode, GetResourceKvpString(key) or '')
        if ok and type(record) == 'table' and record.group and record.account and record.identity and record.license then
            receipts[key] = record
        end
    end
    EndFindKvp(handle)
end

local function save(key, record)
    if record then
        SetResourceKvp(key, json.encode(record))
    else
        DeleteResourceKvp(key)
    end
    receipts[key] = record
end

local function desiredGroup(entry)
    if not entry then return nil end
    local group = Permissions.normalize_framework_group(entry.frameworkGroup)
    if group == '' then group = Permissions.resolve_default_framework_group(entry.group) end
    return group ~= '' and group or nil
end

-- ESX stores a single group per character. QB and vRP support individual membership changes.
local function getRoleAccess(framework, src, license)
    if framework == 'esx' then
        local character = Bridge.GetFrameworkRoleIdentity and Bridge.GetFrameworkRoleIdentity(src)
        if not character or character == '' then return end
        local group = Bridge.GetFrameworkPermissionGroup(src)
        if not group or group == '' then return end
        return character, group, function(target)
            return Bridge.GetFrameworkRoleIdentity(src) == character and Bridge.SetFrameworkPermissionGroup(src, target)
        end
    end
    if framework == 'vrp' then
        if not vRP or not vRP.getUserId or not vRP.getUserGroups then return end
        local userId = vRP.getUserId({ src })
        if not userId then return end
        local groups = vRP.getUserGroups({ userId })
        if type(groups) ~= 'table' then return end
        return tostring(userId), function(target) return groups[target] == true end, function(target, add)
            if tostring(vRP.getUserId({ src })) ~= tostring(userId) then return false end
            if add and not Bridge.CanAddFrameworkRole(target, groups) then return false end
            local change = add and vRP.addUserGroup or vRP.removeUserGroup
            if type(change) ~= 'function' then return false end
            return change({ userId, target }) ~= false
        end
    end
    if framework == 'qb' or framework == 'qbx' then
        local core = exports['qb-core']:GetCoreObject().Functions
        if not core.GetPlayer(src) or not core.HasPermission or not core.AddPermission or not core.RemovePermission then return end
        return license, function(target)
            return core.HasPermission(src, target) == true
        end, function(target, add)
            if GetPlayerIdentifierByType(src, 'license') ~= license then return false end
            if add then return core.AddPermission(src, target) ~= false end
            return core.RemovePermission(src, target) ~= false
        end
    end
end

local function restoreStoredEsxGroup(record)
    local affected = MySQL.update.await('UPDATE users SET `group` = ? WHERE identifier = ? AND `group` = ?',
        { record.previous, record.identity, record.group })
    return type(affected) == 'number'
end

local function reconcilePlayer(framework, src, snapshot, online, tracked)
    local license = GetPlayerIdentifierByType(src, 'license')
    if not license then return end
    local account, group
    for _, identifier in ipairs(GetPlayerIdentifiers(src) or {}) do
        if identifier:sub(1, 3) ~= 'ip:' and snapshot[identifier] then
            account, group = identifier, desiredGroup(snapshot[identifier])
            break
        end
    end
    if not group and not tracked[license] then return end
    local identity, current, change = getRoleAccess(framework, src, license)
    if not identity or GetPlayerIdentifierByType(src, 'license') ~= license then return end
    local key = prefix .. framework .. ':' .. identity
    online[key] = true
    local record = receipts[key]
    local single = framework == 'esx'
    if not single and group == 'user' then group = nil end
    if record and record.group ~= group then
        if not record.suppressed then
            if single and not restoreStoredEsxGroup(record) then return end
            if single and current == record.group then
                if not change(record.previous) then return end
                current = record.previous
            elseif not single and current(record.group) then
                if not change(record.group, false) then return end
            end
        end
        save(key, nil)
        record = nil
    end
    if not group then return end
    if record and record.account ~= account then
        record.account = account
        save(key, record)
    end
    if record and record.suppressed then return end
    local present = single and current == group or (not single and current(group))
    if present then return end
    if record and single and current ~= record.previous then
        -- Another provider explicitly changed this character's role. Preserve that decision.
        record.suppressed = true
        save(key, record)
        return
    end
    if not record and single and current ~= 'user' then return end
    local creating = not record
    if creating then
        record = { framework = framework, license = license, identity = identity, account = account,
            group = group, previous = single and current or nil }
        -- Journal before granting so a resource restart between the two operations can be retried.
        save(key, record)
    end
    if record.offlineRestored then
        record.offlineRestored = nil
        save(key, record)
    end
    if not change(group, true) and creating then save(key, nil) end
end

local function reconcileSnapshot(snapshot)
    local framework = Bridge.GetActiveFrameworkName()
    local online, tracked = {}, {}
    for _, record in pairs(receipts) do tracked[record.license] = true end
    for _, player in ipairs(GetPlayers()) do
        local ok, err = pcall(reconcilePlayer, framework, tonumber(player), snapshot, online, tracked)
        if not ok then lib.print.error('Framework grant reconciliation failed: ' .. tostring(err)) end
    end
    if framework ~= 'esx' then return end
    for key, record in pairs(receipts) do
        if record.framework == 'esx' and not online[key] and not record.offlineRestored and not record.suppressed
            and desiredGroup(snapshot[record.account]) ~= record.group then
            -- Compare-and-set protects external changes. Keep the receipt until the character loads, since
            -- another resource may have loaded the previous group into memory while this query was pending.
            if restoreStoredEsxGroup(record) then
                record.offlineRestored = true
                save(key, record)
            end
        end
    end
end

local pendingSnapshot
local running = false

function Permissions.reconcile_framework_roles(snapshot)
    pendingSnapshot = snapshot
    if running then return end
    running = true
    CreateThread(function()
        while pendingSnapshot do
            local current = pendingSnapshot
            pendingSnapshot = nil
            local ok, err = pcall(reconcileSnapshot, current)
            if not ok then lib.print.error('Framework role reconciliation failed: ' .. tostring(err)) end
        end
        running = false
    end)
end

local lastManualRefresh

-- Scheduled refreshes, including the first one after restart, cover joining and disconnected players.
RegisterNetEvent('peleg-admin:server:syncFrameworkGroups', function()
    local src = tonumber(source) or 0
    if src ~= 0 and not Permissions.has_permission(src, 'admin.admins.manage') then return end
    local now = GetGameTimer()
    if running or (lastManualRefresh and now >= lastManualRefresh and now - lastManualRefresh < 5000) then return end
    lastManualRefresh = now
    Permissions.refresh_admin_assignments()
end)
