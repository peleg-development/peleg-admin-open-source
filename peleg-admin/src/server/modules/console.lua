---@class Console
Console = {}

-- Store console messages in memory (last 1000 messages)
local consoleMessages = {}
local maxMessages = 1000
local explosionLogs = {}
local messageSequence = 0

---@param messageType string Type of message ('info', 'warning', 'error', 'success', 'resource', 'player', 'death', 'explosion', 'server')
---@param message string The message content
---@param source string|nil Source of the message
---@param playerId number|nil Player ID if message relates to a player
---@param playerName string|nil Player name if message relates to a player
---@param playerIdentifier string|nil Player identifier if message relates to a player
function Console.AddMessage(messageType, message, source, playerId, playerName, playerIdentifier)
    messageSequence = messageSequence + 1
    local timestamp = os.date("%H:%M:%S")
    local messageData = {
        id = messageSequence,
        timestamp = timestamp,
        type = messageType or 'info',
        message = message,
        source = source or 'server',
        playerId = playerId,
        playerName = playerName,
        playerIdentifier = playerIdentifier
    }
    
    -- Add to memory
    table.insert(consoleMessages, messageData)
    
    -- Keep only last maxMessages
    if #consoleMessages > maxMessages then
        table.remove(consoleMessages, 1)
    end
    
    -- Send to all admin clients
    Permissions.broadcast('admin.console', 'peleg-admin:client:consoleMessage', messageData)
end

-- Initialize console logging
function Console.Initialize()
    Console.AddMessage('success', 'Console system initialized', 'system')
    
    -- Hook into resource events
    AddEventHandler('onResourceStart', function(resourceName)
        Console.AddMessage('resource', string.format('Resource started: %s', resourceName), 'server')
    end)
    
    AddEventHandler('onResourceStop', function(resourceName)
        Console.AddMessage('resource', string.format('Resource stopped: %s', resourceName), 'server')
    end)
    
    -- Hook into player connection events
    AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
        local src = source
        local playerName = name or GetPlayerName(src) or "Unknown"
        local identifier = GetPlayerIdentifierByType(src, 'license')
        
        Console.AddMessage('player', string.format('%s is connecting...', playerName), 'server', src, playerName, identifier)
    end)
    
    AddEventHandler('playerJoining', function()
        local src = source
        local playerName = GetPlayerName(src) or "Unknown"
        local identifier = GetPlayerIdentifierByType(src, 'license')
        
        Console.AddMessage('player', string.format('%s joined the server', playerName), 'server', src, playerName, identifier)
    end)
    
    AddEventHandler('playerDropped', function(reason)
        local src = source
        explosionLogs[src] = nil
        local playerName = GetPlayerName(src) or "Unknown"
        local identifier = GetPlayerIdentifierByType(src, 'license')
        
        Console.AddMessage('player', string.format('%s left the server (%s)', playerName, reason or 'Unknown reason'), 'server', src, playerName, identifier)
    end)
    
    -- Hook into explosion events
    AddEventHandler('explosionEvent', function(playerId, explosion)
        if not playerId or type(explosion) ~= 'table' then return end
        local now = GetGameTimer()
        local lastLog = explosionLogs[playerId]
        if lastLog and now - lastLog < 2000 then return end
        explosionLogs[playerId] = now
        LogExplosion(playerId, explosion.posX, explosion.posY, explosion.posZ, explosion.explosionType)
    end)

end

-- Execute console command
function Console.ExecuteCommand(source, command)
    if not Permissions.has_permission(source, 'admin.console') then
        return {
            success = false,
            error = true,
            message = 'You do not have permission to execute console commands.'
        }
    end
    
    if type(command) ~= 'string' or #command > 256 or command:match('^%s*$') then
        return {
            success = false,
            error = true,
            message = 'No command provided.'
        }
    end
    
    command = command:match('^%s*(.-)%s*$')
    local verb, resource = command:match('^(%a+)%s+([%w_-]+)$')
    local resourcePermission = ({
        restart = 'server.resource.restart',
        stop = 'server.resource.stop',
        start = 'server.resource.start',
    })[verb]
    if resourcePermission and not Permissions.has_permission(source, resourcePermission) then
        return { success = false, error = true, message = 'No permission to manage this resource.' }
    end

    if resource == GetCurrentResourceName() and (verb == 'restart' or verb == 'stop') then
        return { success = false, error = true, message = 'Use the FXServer console to stop or restart Peleg Admin.' }
    end

    local adminName = GetPlayerName(source) or "Unknown"
    Console.AddMessage('command', string.format('[%s] %s', adminName, command), 'admin')
    
    -- Execute the command
    local success, result, completed = pcall(function()
        -- Handle built-in commands
        if command:lower() == 'status' then
            local playerCount = #GetPlayers()
            local maxPlayers = GetConvarInt("sv_maxclients", 32)
            return string.format('Server Status: %d/%d players online', playerCount, maxPlayers)
        elseif command:lower() == 'list' then
            local players = GetPlayers()
            local playerList = {}
            for _, playerId in ipairs(players) do
                local name = GetPlayerName(playerId) or "Unknown"
                table.insert(playerList, string.format('%s (%s)', name, playerId))
            end
            return 'Online players: ' .. table.concat(playerList, ', ')
        elseif command:lower() == 'resources' then
            local resourceCount = GetNumResources()
            local runningCount = 0
            for i = 0, resourceCount - 1 do
                local resourceName = GetResourceByFindIndex(i)
                if GetResourceState(resourceName) == 'started' then
                    runningCount = runningCount + 1
                end
            end
            return string.format('Resources: %d running, %d total', runningCount, resourceCount)
        elseif command:lower() == 'help' then
            return 'Available commands: status, list, resources, help, restart [resource], stop [resource], start [resource]'
        elseif verb == 'restart' then
            if GetResourceState(resource) ~= 'started' then
                return string.format('Resource not running: %s', resource), false
            end
            if not StopResource(resource) or not StartResource(resource) then
                return string.format('Failed to restart resource: %s', resource), false
            end
            return string.format('Restarted resource: %s', resource)
        elseif verb == 'stop' then
            if not StopResource(resource) then
                return string.format('Failed to stop resource: %s', resource), false
            end
            return string.format('Stopped resource: %s', resource)
        elseif verb == 'start' then
            if not StartResource(resource) then
                return string.format('Failed to start resource: %s', resource), false
            end
            return string.format('Started resource: %s', resource)
        end
        return "Unknown command. Type 'help' for available commands.", false
    end)
    
    if success and completed == false then
        Console.AddMessage('error', result, 'server')
        return { success = false, error = true, message = result }
    end
    if success then
        Console.AddMessage('success', result or 'Command executed successfully', 'server')
        
        -- Log command execution
        if Database then
            local adminIdentifier = Bridge.GetIdentifier(source)
            Database.LogAdminAction(adminIdentifier, adminName, 'console_command', nil, command)
        end
        
        return {
            success = true,
            message = result or 'Command executed successfully'
        }
    else
        Console.AddMessage('error', 'Command failed: ' .. tostring(result), 'server')
        return {
            success = false,
            error = true,
            message = 'Command failed: ' .. tostring(result)
        }
    end
end

-- Get console messages
function Console.GetMessages()
    return consoleMessages
end

-- Register server callbacks
function Console.RegisterCallbacks()
    Callbacks.RegisterServerCallback('peleg-admin:getConsoleMessages', function(source, cb)
        if not Permissions.has_permission(source, 'admin.console') then
            cb({ messages = {} })
            return
        end
        
        cb({ messages = consoleMessages })
    end)
    
    Callbacks.RegisterServerCallback('peleg-admin:executeConsoleCommand', function(source, cb, command)
        local result = Console.ExecuteCommand(source, command)
        cb(result)
    end)

    Callbacks.RegisterServerCallback('peleg-admin:startResource', function(source, cb, resourceName)
        local src = source
        local targetResource = tostring(resourceName or ''):gsub("^%s+", ""):gsub("%s+$", "")

        if not Permissions.has_permission(src, 'server.resource.start') then
            cb(false, 'No permission')
            return
        end

        if targetResource == '' then
            cb(false, 'No resource name provided')
            return
        end

        local state = GetResourceState(targetResource)
        if state == 'missing' or state == 'unknown' then
            cb(false, ('Resource not found: %s'):format(targetResource))
            return
        end

        if state == 'started' then
            cb(true, ('Resource already running: %s'):format(targetResource))
            return
        end

        local started = StartResource(targetResource)
        if started then
            if Database then
                Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'resource_start', targetResource,
                    ('Started resource: %s'):format(targetResource), nil, src, nil)
            end

            cb(true, ('Started resource: %s'):format(targetResource))
            return
        end

        cb(false, ('Failed to start resource: %s'):format(targetResource))
    end)

    Callbacks.RegisterServerCallback('peleg-admin:stopResource', function(source, cb, resourceName)
        local src = source
        local targetResource = tostring(resourceName or ''):gsub("^%s+", ""):gsub("%s+$", "")

        if not Permissions.has_permission(src, 'server.resource.stop') then
            cb(false, 'No permission')
            return
        end

        if targetResource == '' then
            cb(false, 'No resource name provided')
            return
        end

        if targetResource == GetCurrentResourceName() then
            cb(false, 'Cannot stop peleg-admin from itself')
            return
        end

        local state = GetResourceState(targetResource)
        if state == 'missing' or state == 'unknown' then
            cb(false, ('Resource not found: %s'):format(targetResource))
            return
        end

        if state ~= 'started' then
            cb(false, ('Resource not running: %s'):format(targetResource))
            return
        end

        local stopped = StopResource(targetResource)
        if stopped then
            if Database then
                Database.LogAdminAction(Bridge.GetIdentifier(src), GetPlayerName(src), 'resource_stop', targetResource,
                    ('Stopped resource: %s'):format(targetResource), nil, src, nil)
            end

            cb(true, ('Stopped resource: %s'):format(targetResource))
            return
        end

        cb(false, ('Failed to stop resource: %s'):format(targetResource))
    end)
end

-- Register server events
RegisterNetEvent('peleg-admin:server:getConsoleMessages', function()
    local src = source
    if not Permissions.has_permission(src, 'admin.console') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view console.', 'error')
        return
    end
    
    TriggerClientEvent('peleg-admin:client:receiveConsoleMessages', src, consoleMessages)
end)

RegisterNetEvent('peleg-admin:server:executeConsoleCommand', function(command)
    local src = source
    local result = Console.ExecuteCommand(src, command)
    TriggerClientEvent('peleg-admin:client:consoleCommandResult', src, result)
end)

