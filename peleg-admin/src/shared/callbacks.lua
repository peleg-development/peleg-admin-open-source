Callbacks = {}

local eventPrefix = GetCurrentResourceName() .. ':callbacks:'
local timeoutMs = 30000

if IsDuplicityVersion() then
    local handlers = {}
    local requestWindows = {}

    function Callbacks.RegisterServerCallback(name, handler)
        if handlers[name] then
            lib.print.warn(('Replacing duplicate callback %s'):format(name))
        end
        handlers[name] = handler
    end

    local function allowRequest(playerId)
        local now = GetGameTimer()
        local window = requestWindows[playerId]
        if not window or now - window.started >= 5000 then
            window = { started = now, count = 0 }
            requestWindows[playerId] = window
        end
        if window.count >= 60 then return nil end
        window.count = window.count + 1
        return window
    end

    local function validArguments(values, depth, budget)
        if depth > 7 then return false end
        for key, value in pairs(values) do
            budget.remaining = budget.remaining - 1
            if budget.remaining < 0 or (type(key) == 'string' and #key > 256) then
                return false
            end
            local kind = type(value)
            if kind == 'table' and not validArguments(value, depth + 1, budget) then return false end
            if kind == 'string' and #value > 16384 then return false end
            if kind == 'number' and (value ~= value or math.abs(value) == math.huge) then return false end
            if kind == 'function' or kind == 'userdata' or kind == 'thread' then return false end
        end
        return true
    end

    local sessions = {}

    AddEventHandler('playerDropped', function()
        local playerId = tonumber(source)
        if not playerId then return end
        requestWindows[playerId] = nil
        sessions[playerId] = nil
    end)

    RegisterNetEvent(eventPrefix .. 'triggerServerCallback', function(name, requestId, ...)
        local playerId = tonumber(source)
        if not playerId or playerId <= 0 or not GetPlayerName(playerId) then return end
        if type(name) ~= 'string' or #name > 100 then return end
        if type(requestId) ~= 'string' or #requestId > 64 then return end
        local handler = handlers[name]
        if not handler or not allowRequest(playerId) then return end

        local session = sessions[playerId] or {}
        sessions[playerId] = session
        local answered = false
        local function reply(...)
            if answered or sessions[playerId] ~= session then return end
            answered = true
            TriggerClientEvent(eventPrefix .. 'serverCallbackResponse', playerId, requestId, ...)
        end

        if not validArguments(table.pack(...), 0, { remaining = 512 }) then
            reply(nil)
            return
        end
        local ok, err = pcall(handler, playerId, reply, ...)
        if not ok then
            lib.print.error(('Callback %s failed: %s'):format(name, err))
            reply(nil)
        end
    end)
else
    local pending = {}
    local sequence = 0

    local function resolve(requestId, ...)
        local callback = pending[requestId]
        if not callback then return end
        pending[requestId] = nil
        local ok, err = pcall(callback, ...)
        if not ok then lib.print.error(err) end
    end

    function Callbacks.TriggerServerCallback(name, callback, ...)
        sequence = sequence + 1
        local requestId = ('%s:%s'):format(GetGameTimer(), sequence)
        pending[requestId] = callback
        TriggerServerEvent(eventPrefix .. 'triggerServerCallback', name, requestId, ...)
        SetTimeout(timeoutMs, function()
            resolve(requestId, nil)
        end)
    end

    RegisterNetEvent(eventPrefix .. 'serverCallbackResponse', function(requestId, ...)
        if source ~= 65535 then return end
        resolve(requestId, ...)
    end)
end
