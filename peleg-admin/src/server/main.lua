--- Main server initialization thread
CreateThread(function()
    if not Database.init() then return end
    Permissions.seed_default_groups()
    if not Permissions.reload_permissions() then return end
    Permissions.syncAdminUsersFromConfig()
    if not BanManager.init() then return end
    
    Events.Initialize()
    Events.RegisterServerEvents()

    local function hasPermissionGate(source, permission)
        local checkedPermission = permission or 'admin.menu'

        if Permissions.normalize_permission then
            checkedPermission = Permissions.normalize_permission(checkedPermission)
        end

        if Permissions.has_permission_gate then
            return Permissions.has_permission_gate(source, checkedPermission)
        end

        if Permissions.has_permission then
            return Permissions.has_permission(source, checkedPermission)
        end

        return false
    end

    --- Checks if a player has a specific permission
    --- @param source number The player source ID
    --- @param cb function Callback to return permission status
    --- @param permission string The permission to check
    Callbacks.RegisterServerCallback('peleg-admin:server:hasPermission', function(source, cb, permission)
        cb(hasPermissionGate(source, permission))
    end)

    --- @param source number The player source ID
    --- @param cb function Callback to return all available permissions
    Callbacks.RegisterServerCallback('peleg-admin:server:getPermissions', function(source, cb)
        if not Permissions.has_permission(source, 'admin.permissions.view') then
            cb({})
            return
        end
        
        local permissions = {}
        for category, perms in pairs(Config.Permissions) do
            for _, permId in ipairs(perms) do
                table.insert(permissions, {
                    id = permId,
                    name = permId:gsub('%.', ' '):gsub('^%l', string.upper):gsub(' %l', string.upper),
                    category = category
                })
            end
        end
        
        cb(permissions)
    end)

    --- Returns the caller's effective permissions list
    --- @param source number The player source ID
    --- @param cb fun(perms: table)
    Callbacks.RegisterServerCallback('peleg-admin:server:getMyPermissions', function(source, cb)
        local src = source
        local identifiers = Permissions.account_identifiers(src)
        local set = {}
        for _, ident in ipairs(identifiers) do
            local cached = permissionsCache and permissionsCache[ident]
            if cached and type(cached.permissions) == 'table' then
                for _, p in ipairs(cached.permissions) do set[p] = true end
            end
        end
        local list = {}
        for p, _ in pairs(set) do table.insert(list, p) end
        cb(list)
    end)

    --- Handles player connection and ban checks
    --- @param name string Player name
    --- @param setKickReason function Function to set kick reason
    --- @param deferrals table Deferral object for connection handling
    AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
        local src = source
        local identifiers = GetPlayerIdentifiers(src)
        deferrals.defer()
        deferrals.update('Checking ban status...')
        
        local banned, banData = BanManager.is_player_banned(identifiers)
        if not banned then
            deferrals.done()
            return
        end

        local formattedExpiry = banData.expiry and banData.expiry ~= 0 
            and os.date('%Y-%m-%d %H:%M:%S', banData.expiry) 
            or 'Permanent'

        local adaptiveCard = {
            ["$schema"] = "http://adaptivecards.io/schemas/adaptive-card.json",
            ["type"] = "AdaptiveCard",
            ["version"] = "1.4",
            ["body"] = {
                {
                    ["type"] = "Container",
                    ["style"] = "attention",
                    ["items"] = {
                        {
                            ["type"] = "ColumnSet",
                            ["columns"] = {
                                {
                                    ["type"] = "Column",
                                    ["width"] = "auto",
                                    ["items"] = {
                                        {
                                            ["type"] = "Image",
                                            ["url"] = "data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iNDgiIGhlaWdodD0iNDgiIHZpZXdCb3g9IjAgMCA0OCA0OCIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHBhdGggZD0iTTI0IDQ0QzM1LjA0NTcgNDQgNDQgMzUuMDQ1NyA0NCAyNEM0NCAxMi45NTQzIDM1LjA0NTcgNCAyNCA0QzEyLjk1NDMgNCA0IDEyLjk1NDMgNCAyNEM0IDM1LjA0NTcgMTIuOTU0MyA0NCAyNCA0NFoiIGZpbGw9IiNEQzI2MjYiLz4KPHBhdGggZD0iTTMwIDI0SDE4IiBzdHJva2U9IndoaXRlIiBzdHJva2Utd2lkdGg9IjMiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPgo8L3N2Zz4K",
                                            ["size"] = "Medium",
                                            ["horizontalAlignment"] = "Center"
                                        }
                                    }
                                },
                                {
                                    ["type"] = "Column",
                                    ["width"] = "stretch",
                                    ["items"] = {
                                        {
                                            ["type"] = "TextBlock",
                                            ["text"] = "ACCESS DENIED",
                                            ["size"] = "Large",
                                            ["weight"] = "Bolder",
                                            ["color"] = "Attention",
                                            ["horizontalAlignment"] = "Center"
                                        },
                                        {
                                            ["type"] = "TextBlock",
                                            ["text"] = "You are banned from this server",
                                            ["size"] = "Medium",
                                            ["horizontalAlignment"] = "Center",
                                            ["spacing"] = "Small"
                                        }
                                    }
                                }
                            }
                        }
                    }
                },
                {
                    ["type"] = "Container",
                    ["style"] = "default",
                    ["spacing"] = "Medium",
                    ["items"] = {
                        {
                            ["type"] = "TextBlock",
                            ["text"] = "Ban Details",
                            ["size"] = "Medium",
                            ["weight"] = "Bolder",
                            ["color"] = "Default"
                        },
                        {
                            ["type"] = "FactSet",
                            ["facts"] = {
                                {
                                    ["title"] = "Reason:",
                                    ["value"] = banData.reason or "No reason provided"
                                },
                                {
                                    ["title"] = "Expires:",
                                    ["value"] = formattedExpiry
                                },
                                {
                                    ["title"] = "Banned by:",
                                    ["value"] = banData.admin or "System"
                                },
                                {
                                    ["title"] = "Ban Date:",
                                    ["value"] = banData.date and os.date('%Y-%m-%d %H:%M:%S', banData.date) or "Unknown"
                                }
                            }
                        }
                    }
                },
                {
                    ["type"] = "Container",
                    ["style"] = "emphasis",
                    ["spacing"] = "Medium",
                    ["items"] = {
                        {
                            ["type"] = "TextBlock",
                            ["text"] = "ℹ️ If you believe this ban is incorrect, please contact the server administrators.",
                            ["size"] = "Small",
                            ["wrap"] = true,
                            ["horizontalAlignment"] = "Center"
                        }
                    }
                }
            }
        }

        while true do
            deferrals.presentCard(json.encode(adaptiveCard))
            Wait(0)
        end
    end)

    --- Handles player disconnection logging
    --- @param reason string Reason for player disconnection
    AddEventHandler('playerDropped', function(reason)
        local src = source
        local name = GetPlayerName(src)
        local playerIdentifier = GetPlayerIdentifier(src, 0)
        
        if name and playerIdentifier and Database then
            Database.LogAdminAction("system", "System", "player_disconnect", name, "Player disconnected: " .. reason, nil, nil, playerIdentifier)
        end
    end)

    CreateThread(function()
        while true do
            Wait(5000)
            local ok = pcall(Permissions.refresh_admin_assignments)
            if not ok then
                permissionsCache = {}
            end
        end
    end)

    -- Initialize console system
    Console.RegisterCallbacks()
    Console.Initialize()

    exports('HasPermission', function(source, permission) return Permissions.has_permission(source, permission or 'admin.menu') end)
    exports('HasPermissionGate', function(source, permission)
        local playerId = math.tointeger(tonumber(source) or 0)
        if not playerId or playerId <= 0 then return false end
        return Permissions.has_permission_gate(playerId, permission or 'admin.menu')
    end)
    exports('CanAccessAdminUi', function(playerId)
        local id = math.tointeger(tonumber(playerId) or -1)
        return id ~= nil and id > 0 and Permissions.has_permission_gate(id, 'admin.menu')
    end)
    exports('GetPlayerPermission', function(source) return Permissions.get_permission_group(source) end)
    exports('GetFrameworkName', function() return Bridge.GetActiveFrameworkName() end)
    exports('GetConsoleModule', function() return Console end)
    exports('SyncAdminUsersFromConfig', function() return Permissions.syncAdminUsersFromConfig() end)
end)

--- Handles resource stop event
--- @param resourceName string Name of the resource
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    Database.close()
end)

--- Server-side exports for duplicity
if IsDuplicityVersion() then
    exports('GetUtils', function() return Utils end)
    exports('GetDatabaseModule', function() return Database end)
    exports('GetPermissionsModule', function() return Permissions end)
end


RegisterNetEvent('peleg-admin:server:teleportToWaypoint', function(coords, inVehicle)
    local playerId = tonumber(source)
    if not playerId or playerId <= 0 or not Permissions.has_permission(playerId, 'player.teleport.marker') then return end
    local kind = type(coords)
    if kind ~= 'table' and kind ~= 'vector3' then return end
    local x, y, z = coords.x, coords.y, coords.z
    if type(x) ~= 'number' or not (math.abs(x) <= 20000)
        or type(y) ~= 'number' or not (math.abs(y) <= 20000)
        or type(z) ~= 'number' or not (math.abs(z) <= 5000) then return end

    local ped = GetPlayerPed(playerId)
    if ped == 0 then return end
    local entity = ped
    if inVehicle == true then
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle == 0 or GetPedInVehicleSeat(vehicle, -1) ~= ped then return end
        entity = vehicle
    end
    SetEntityCoords(entity, x, y, z, false, false, false, false)
    SetEntityVelocity(entity, 0.0, 0.0, 0.0)

    TriggerClientEvent('peleg-admin:client:tpmResult', playerId, true, 'Teleported to waypoint', 'success')
    Database.LogAdminAction(Bridge.GetIdentifier(playerId), GetPlayerName(playerId), 'tpm', nil,
        ('Teleported to %.2f, %.2f, %.2f'):format(x, y, z), nil, playerId)
end)
