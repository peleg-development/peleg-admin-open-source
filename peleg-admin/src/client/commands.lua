---@class AdminCommands
AdminCommands = {}

function AdminCommands.Register()
    Citizen.CreateThread(function()
        RegisterCommand('adminmenu', function()
            TriggerServerEvent('peleg-admin:server:checkBigMenuAccess')
        end, false)
        RegisterCommand('admin', function()
            TriggerServerEvent('peleg-admin:server:checkQuickMenuAccess')
        end, false)
        TriggerEvent('chat:addSuggestion', '/adminmenu', 'Open admin panel')
        TriggerEvent('chat:addSuggestion', '/admin', 'Open quick admin menu')

        RegisterCommand('tpm', function()
            TriggerServerEvent('peleg-admin:server:checkTpmPermission')
        end, false)
        TriggerEvent('chat:addSuggestion', '/tpm', 'Teleport to waypoint')

        RegisterCommand('pelegadmin_noclip', function()
            local enabled = true

            if type(NoClip) == 'table' and type(NoClip.IsEnabled) == 'function' then
                enabled = not NoClip.IsEnabled()
            end

            Callbacks.TriggerServerCallback('peleg-admin:toggleNoClip', function()
            end, enabled)
        end, false)

        RegisterCommand('fix', function()
            TriggerServerEvent('peleg-admin:server:checkFixPermission')
        end, false)
        TriggerEvent('chat:addSuggestion', '/fix', 'Fix current vehicle')

        RegisterCommand('adminlang', function(_, args)
            local requested = args and args[1] or nil
            if not requested or requested == '' then
                TriggerEvent('peleg-admin:client:notify', _L and _L('Usage: /adminlang <locale>') or 'Usage: /adminlang <locale>', 'error')
                return
            end

            if not SetAdminLocale then
                TriggerEvent('peleg-admin:client:notify', 'Locale system not initialized', 'error')
                return
            end

            local ok, result = SetAdminLocale(requested)
            if ok then
                TriggerEvent('peleg-admin:client:notify', _L and _L('Language changed to {language}', { language = result }) or ('Language changed to ' .. result), 'success')
            else
                TriggerEvent('peleg-admin:client:notify', result, 'error')
            end
        end, false)
        TriggerEvent('chat:addSuggestion', '/adminlang', _L and _L('/adminlang locale') or '/adminlang locale')


 
    end)
end
