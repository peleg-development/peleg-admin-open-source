---@class CustomPagesClientApi

local function pushPagesToUi(pages)
    SendNUIMessage({
        action = "setCustomPages",
        pages = pages or {}
    })
end

local function requestCustomPages(callback)
    Callbacks.TriggerServerCallback("peleg-admin:getCustomPages", function(pages)
        local safePages = type(pages) == "table" and pages or {}
        pushPagesToUi(safePages)
        if callback then
            callback(safePages)
        end
    end)
end

RegisterNUICallback("getCustomPages", function(_, cb)
    requestCustomPages(function(pages)
        cb({
            status = "ok",
            pages = pages
        })
    end)
end)

RegisterNetEvent("peleg-admin:client:refreshCustomPages", function()
    if NUI and NUI.IsOpen and NUI.IsOpen() then
        requestCustomPages()
    end
end)
