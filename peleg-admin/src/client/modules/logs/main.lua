RegisterNUICallback('getServerLogs', function(data, cb)
    local logType = data.logType or "all"
    local page = data.page or 1
    local pageSize = data.pageSize or 50
    local searchTerm = data.searchTerm or ""
    Callbacks.TriggerServerCallback('peleg-admin:getServerLogs', function(result)
        print(json.encode(result))
        if result then
            SendNUIMessage({ action = 'updateServerLogs', logs = result.logs, pagination = result.pagination })
        end
        cb({ status = "ok" })
    end, logType, page, pageSize, searchTerm)
end)
