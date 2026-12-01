function Permissions.seed_default_groups()
    local existingGroups = Database.fetchAll("SELECT COUNT(*) as count FROM admin_groups")
    if existingGroups and existingGroups[1] and existingGroups[1].count == 0 then
        local defaultGroups = {
            {
                name = "Owner",
                permissions = Config.GroupPermissions['owner'] or { "*" },
                color = "#ef4444",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("Owner") or "god"
            },
            {
                name = "Super Admin",
                permissions = Config.GroupPermissions['superadmin'] or {},
                color = "#f97316",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("Super Admin") or "admin"
            },
            {
                name = "Admin",
                permissions = Config.GroupPermissions['admin'] or {},
                color = "#3b82f6",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("Admin") or "admin"
            },
            {
                name = "Moderator",
                permissions = Config.GroupPermissions['moderator'] or {},
                color = "#22c55e",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("Moderator") or "mod"
            },
            {
                name = "Helper",
                permissions = Config.GroupPermissions['helper'] or {},
                color = "#8b5cf6",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("Helper") or "mod"
            },
            {
                name = "User",
                permissions = Config.GroupPermissions['user'] or {},
                color = "#6b7280",
                frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group("User") or "user"
            }
        }

        for _, group in ipairs(defaultGroups) do
            local permsJson = json.encode(group.permissions)
            Database.execute(
                "INSERT IGNORE INTO admin_groups (name, permissions, color, framework_group) VALUES (?, ?, ?, ?)",
                { group.name, permsJson, group.color, group.frameworkGroup ~= '' and group.frameworkGroup or nil }
            )
            print("^2[INFO] Created default admin group: " .. group.name .. "^7")
        end

    end
end

--[[
    Discord-based Admin Group Sync for PelegAdmin
    ------------------------------------------------
    - Uses SvConfig.DiscordBot, SvConfig.DiscordRoles, SvConfig.DiscordSync
    - On-join + periodic sync: assigns/removes admin groups based on Discord roles
    - DB tables used: admin_groups (id, name, permissions, color), admin_users (identifier, group_id)
    - No external deps; uses PerformHttpRequest

    Drop this file in your server resource and ensure it's loaded AFTER SvConfig.
]]

local DiscordPerms = {}

--////////////// Helpers: Config & Logging
local function cfg()
    return SvConfig or _G.SvConfig or {}
end

local function dbg(msg)
    print(("^3[DiscordPerms][DEBUG]^7 %s"):format(msg))
end

local function info(msg)
    print(("^2[DiscordPerms][INFO]^7 %s"):format(msg))
end

local function warn(msg)
    print(("^3[DiscordPerms][WARN]^7 %s"):format(msg))
end

local function err(msg)
    print(("^1[DiscordPerms][ERROR]^7 %s"):format(msg))
end

--////////////// HTTP (blocking wrapper around PerformHttpRequest)
local function http_get(url, headers, timeout_ms)
    local done, status, body = false, -1, nil
    PerformHttpRequest(url, function(code, data)
        status, body, done = code, (data or ""), true
    end, "GET", "", headers or {})

    local stop = GetGameTimer() + (timeout_ms or 10000)
    while not done and GetGameTimer() < stop do
        Wait(0)
    end

    return status, body
end

--////////////// Identifier helpers
local function get_identifier(source, wanted_prefix)
    for _, id in ipairs(GetPlayerIdentifiers(source)) do
        if id:sub(1, #wanted_prefix) == wanted_prefix then
            return id
        end
    end
    return nil
end

local function get_license_identifier(source)
    -- keep full prefix, e.g. "license:xxxx" (your DB uses this form)
    return get_identifier(source, "license:") or get_identifier(source, "steam:")
end

function DiscordPerms.GetDiscordId(source)
    local did = get_identifier(source, "discord:")
    if not did then return nil end
    return did:sub(#("discord:") + 1)
end

--////////////// Discord API: fetch guild member roles
function DiscordPerms.FetchMemberRoles(discordId)
    local c = cfg()
    if not (c.DiscordBot and c.DiscordBot.Enabled) then
        warn("Discord bot disabled; skipping role fetch")
        return nil, "disabled"
    end
    if not c.DiscordBot.Token or c.DiscordBot.Token == "" or not c.DiscordBot.GuildId or c.DiscordBot.GuildId == "" then
        err("Missing Discord bot Token or GuildId in SvConfig.DiscordBot")
        return nil, "no_config"
    end

    local url = ("https://discord.com/api/v10/guilds/%s/members/%s"):format(c.DiscordBot.GuildId, discordId)
    local headers = {
        ["Authorization"] = "Bot " .. c.DiscordBot.Token,
        ["Content-Type"] = "application/json"
    }

    local code, body = http_get(url, headers, 12000)
    if code ~= 200 then
        return nil, ("http_%d"):format(code)
    end

    local ok, data = pcall(json.decode, body)
    if not ok or type(data) ~= "table" then
        return nil, "decode_error"
    end

    local roles = {}
    if type(data.roles) == "table" then
        for _, rid in ipairs(data.roles) do
            roles[rid] = true -- set-like
        end
    end
    return roles, nil
end

--////////////// Role→Group resolution
local GROUP_DB_NAME = {
    owner      = "Owner",
    superadmin = "Super Admin",
    admin      = "Admin",
    moderator  = "Moderator",
    helper     = "Helper",
}

local function build_reverse_role_map()
    local map = {}
    local r = (cfg().DiscordRoles) or {}
    for groupKey, roleId in pairs(r) do
        if type(roleId) == "string" and roleId ~= "" then
            map[roleId] = groupKey
        end
    end
    return map
end

function DiscordPerms.ResolveGroup(memberRoles)
    if not memberRoles then return nil end
    local reverse = build_reverse_role_map()

    -- collect all matched group keys
    local candidates = {}
    for roleId in pairs(memberRoles) do
        local gk = reverse[roleId]
        if gk then
            candidates[gk] = true
        end
    end

    if next(candidates) == nil then return nil end

    local sync = (cfg().DiscordSync) or {}
    local prefer = sync.GroupOrder or { "owner", "superadmin", "admin", "moderator", "helper" }

    -- choose highest priority
    for _, key in ipairs(prefer) do
        if candidates[key] then
            return GROUP_DB_NAME[key] or key -- return DB group name
        end
    end

    -- fallback: any candidate
    for key in pairs(candidates) do
        return GROUP_DB_NAME[key] or key
    end
    return nil
end

--////////////// DB helpers
local function db_fetch_all(q, p)
    local ok, res = pcall(function() return Database.fetchAll(q, p or {}) end)
    if ok then return res end
    err("Database.fetchAll failed: " .. tostring(res))
    return nil
end

local function db_execute(q, p)
    local ok, res = pcall(function() return Database.execute(q, p or {}) end)
    if ok then return res end
    err("Database.execute failed: " .. tostring(res))
    return false
end

local function ensure_group_exists(name)
    local row = db_fetch_all("SELECT id, permissions, color, framework_group FROM admin_groups WHERE name = ?", { name })
    if row and row[1] then
        return row[1].id, json.decode(row[1].permissions or "[]") or {}, row[1].color
    end

    local defaultPerms = Permissions.configured_group_grants(name)
    local color = "purple"
    local frameworkGroup = Permissions and Permissions.resolve_default_framework_group and Permissions.resolve_default_framework_group(name) or ''
    db_execute(
        "INSERT IGNORE INTO admin_groups (name, permissions, color, framework_group) VALUES (?, ?, ?, ?)",
        { name, json.encode(defaultPerms), color, frameworkGroup ~= '' and frameworkGroup or nil }
    )

    local created = db_fetch_all("SELECT id, permissions, color, framework_group FROM admin_groups WHERE name = ?", { name })
    if created and created[1] then
        return created[1].id, json.decode(created[1].permissions or "[]") or {}, created[1].color
    end
    return nil, nil, nil
end

local function get_current_admin_group(identifier)
    local row = db_fetch_all([[SELECT ag.name FROM admin_users au JOIN admin_groups ag ON au.group_id = ag.id WHERE au.identifier = ?]], { identifier })
    if row and row[1] then return row[1].name end
    return nil
end

local function set_admin_group(identifier, targetGroupName)
    if not identifier or identifier == "" then return false end

    if not targetGroupName then
        -- revoke
        return db_execute("DELETE FROM admin_users WHERE identifier = ?", { identifier })
    end

    local gid, perms = ensure_group_exists(targetGroupName)
    if not gid then
        err("Failed to ensure group exists: " .. tostring(targetGroupName))
        return false
    end

    -- upsert behavior
    local exists = db_fetch_all("SELECT id FROM admin_users WHERE identifier = ?", { identifier })
    if exists and exists[1] then
        return db_execute("UPDATE admin_users SET group_id = ? WHERE identifier = ?", { gid, identifier })
    else
        return db_execute("INSERT IGNORE INTO admin_users (identifier, group_id) VALUES (?, ?)", { identifier, gid })
    end
end

--////////////// Reconciliation (single player)
function DiscordPerms.Reconcile(identifier, targetGroupName)
    local current = get_current_admin_group(identifier)
    if current == targetGroupName then
        dbg(("No change for %s; already in '%s'"):format(identifier, tostring(current)))
        return false
    end

    local ok = set_admin_group(identifier, targetGroupName)
    if not ok then return false end

    -- update runtime cache if present
    if permissionsCache then
        if not targetGroupName then
            permissionsCache[identifier] = nil
        else
            -- fetch perms from DB for cache
            local row = db_fetch_all("SELECT ag.name, ag.permissions, ag.framework_group FROM admin_users au JOIN admin_groups ag ON au.group_id = ag.id WHERE au.identifier = ?", { identifier })
            permissionsCache[identifier] = nil
            if row and row[1] then
                permissionsCache[identifier] = { group = row[1].name, frameworkGroup = row[1].framework_group,
                    permissions = json.decode(row[1].permissions or "[]") or {} }
            end
        end
    end

    info(("Updated %s => %s"):format(identifier, tostring(targetGroupName)))
    return true
end

--////////////// Full flow for a player src
function DiscordPerms.SyncPlayer(src)
    local c = cfg().DiscordSync or {}
    local revoke = c.RevokeIfMissing ~= false

    local discordId = DiscordPerms.GetDiscordId(src)
    local identifier = get_license_identifier(src)

    if not identifier then
        warn(("Player %s has no license/steam identifier; skipping"):format(tostring(src)))
        return false
    end

    if not discordId then
        warn(("Player %s (%s) has no Discord linked"):format(tostring(src), identifier))
        if revoke then
            return DiscordPerms.Reconcile(identifier, nil)
        end
        return false
    end

    local roles, why = DiscordPerms.FetchMemberRoles(discordId)
    if not roles then
        warn(("Could not fetch roles for %s: %s"):format(discordId, tostring(why)))
        -- never mass-revoke due to HTTP failure
        return false
    end

    local target = DiscordPerms.ResolveGroup(roles) -- DB group name (e.g., "Admin") or nil
    if not target and revoke then
        return DiscordPerms.Reconcile(identifier, nil)
    elseif target then
        return DiscordPerms.Reconcile(identifier, target)
    end
    return false
end

--////////////// Public API / Exports
exports('SyncPlayer', DiscordPerms.SyncPlayer)
exports('GetDiscordId', DiscordPerms.GetDiscordId)
exports('ResolveGroup', DiscordPerms.ResolveGroup)
exports('FetchMemberRoles', DiscordPerms.FetchMemberRoles)
exports('Reconcile', DiscordPerms.Reconcile)

--////////////// Events & Threads
-- On join: try to sync after a short delay to ensure identifiers are ready
AddEventHandler('playerConnecting', function()
    local src = source
    CreateThread(function()
        Wait(5000)
        local c = cfg()
        if c.DiscordSync and c.DiscordSync.Enabled and c.DiscordSync.OnJoin then
            DiscordPerms.SyncPlayer(src)
        end
    end)
end)

-- Manual trigger (e.g., from console or another script)
AddEventHandler('peleg-admin:server:syncDiscordRoles', function()
    local src = source
    if src ~= 0 then
        -- allow admins to sync themselves
        DiscordPerms.SyncPlayer(src)
    else
        -- console: sync all
        local syncCfg = cfg().DiscordSync or {}
        local manualDelay = tonumber(syncCfg.MinPlayerSyncDelayMs) or 350
        if manualDelay < 100 then
            manualDelay = 100
        end
        local players = GetPlayers()
        for _, p in ipairs(players) do
            DiscordPerms.SyncPlayer(tonumber(p))
            Wait(math.floor(manualDelay))
        end
        info("Console triggered full sync for all players")
    end
end)

-- Periodic resync for online players
CreateThread(function()
    Wait(2000)
    local c = cfg().DiscordSync or {}
    if not (c.Enabled and c.PollIntervalMinutes and c.PollIntervalMinutes > 0) then
        info("Periodic sync disabled")
        return
    end

    local interval = math.floor((c.PollIntervalMinutes or 10) * 60000)
    if interval < 60000 then
        interval = 60000
    end

    local minPlayerDelay = tonumber(c.MinPlayerSyncDelayMs) or 350
    if minPlayerDelay < 100 then
        minPlayerDelay = 100
    end

    local maxPlayerDelay = tonumber(c.MaxPlayerSyncDelayMs) or 5000
    if maxPlayerDelay < minPlayerDelay then
        maxPlayerDelay = minPlayerDelay
    end

    local idleDelay = tonumber(c.IdleSyncDelayMs) or 5000
    if idleDelay < 1000 then
        idleDelay = 1000
    end

    info(("Periodic sync enabled (target cycle: %d ms, player delay: %d-%d ms)"):format(
        interval,
        math.floor(minPlayerDelay),
        math.floor(maxPlayerDelay)
    ))

    local cursor = 1

    while true do
        local players = GetPlayers()
        local total = #players

        if total == 0 then
            cursor = 1
            Wait(math.floor(idleDelay))
        else
            if cursor > total then
                cursor = 1
            end

            local playerId = tonumber(players[cursor])
            cursor = cursor + 1

            if playerId then
                DiscordPerms.SyncPlayer(playerId)
            end

            local perPlayerDelay = math.floor(interval / total)
            if perPlayerDelay < minPlayerDelay then
                perPlayerDelay = minPlayerDelay
            elseif perPlayerDelay > maxPlayerDelay then
                perPlayerDelay = maxPlayerDelay
            end

            Wait(perPlayerDelay)
        end
    end
end)

return true
