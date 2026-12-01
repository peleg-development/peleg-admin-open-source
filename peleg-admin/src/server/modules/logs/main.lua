Callbacks.RegisterServerCallback('peleg-admin:getServerLogs', function(source, cb, logType, page, pageSize, searchTerm)
    local src = source
    if not Permissions.has_permission(src, 'admin.logs.view') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view logs.', 'error')
        cb(nil)
        return
    end
    
    page = math.max(1, math.min(10000, math.tointeger(tonumber(page) or 1) or 1))
    pageSize = math.max(1, math.min(100, math.tointeger(tonumber(pageSize) or 50) or 50))
    searchTerm = type(searchTerm) == "string" and searchTerm:sub(1, 120) or ""
    logType = type(logType) == "string" and logType:sub(1, 50) or "all"
    
    if not Database or not Database.GetLogs then
        cb({logs = {}, pagination = {currentPage = 1, pageSize = pageSize, totalLogs = 0, totalPages = 0}})
        return
    end
    
    local result = Database.GetLogs(logType, page, pageSize, searchTerm)
    cb(result)
end)