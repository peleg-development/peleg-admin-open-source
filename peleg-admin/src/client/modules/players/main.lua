RegisterNUICallback('refreshOnlinePlayers', function(data, cb)
    print("^3[PelegAdmin] Requesting online players refresh^7")
    local searchTerm = data.search or ""
    
    Callbacks.TriggerServerCallback('getPlayerList', function(players)
        if players then
            print("^2[CALLBACKS] Received " .. #players .. " players^7")
            SendNUIMessage({ action = 'updatePlayerList', players = players })
        else
            print("^1[CALLBACKS] Failed to get online players^7")
        end
        cb({ status = "ok" })
    end, searchTerm)
end)

RegisterNetEvent('peleg-admin:client:receiveOnlinePlayers', function(players)
    if players and type(players) == 'table' then
        local validPlayers = {}
        local playerCount = #players
        
        for i=1, playerCount do
            if players[i] then
                local player = players[i]
                player.id = player.id or i
                player.name = player.name or "Unknown"
                player.identifier = player.identifier or player.license or player.citizenid or "Unknown"
                player.ping = player.ping or 0
                player.health = player.health or 100
                player.armor = player.armor or 0
                player.playtime = player.playtime or 0
                player.warns = player.warns or 0
                player.frozen = player.frozen or false
                
                player.inventory = player.inventory or {}
                player.vehicles = player.vehicles or {}
                
                if player.job then
                    if type(player.job) ~= "table" then
                        local jobName = tostring(player.job)
                        player.job = {
                            name = jobName,
                            label = jobName:gsub("^%l", string.upper),
                            grade = player.grade or 0,
                            grade_name = player.grade_name or ""
                        }
                    end
                else
                    player.job = {
                        name = "unemployed",
                        label = "Unemployed",
                        grade = 0,
                        grade_name = ""
                    }
                end
                
                table.insert(validPlayers, player)
            end
        end
        
        if #validPlayers > 0 then
            print("^3[PelegAdmin] Processed " .. #validPlayers .. " players for NUI^7")
            SendNUIMessage({ action = 'updatePlayerList', players = validPlayers })
            SendNUIMessage({ action = 'setPlayers', players = validPlayers })
        else
            print("^1[ERROR] No valid players to send to NUI^7")
            SendNUIMessage({ action = 'updatePlayerList', players = {} })
            SendNUIMessage({ action = 'setPlayers', players = {} })
        end
    else
        print("^1[ERROR] No valid player data received^7")
        SendNUIMessage({ action = 'updatePlayerList', players = {} })
        SendNUIMessage({ action = 'setPlayers', players = {} })
    end
end)

RegisterNetEvent('peleg-admin:client:receiveServerInfo', function(serverInfo)
    SendNUIMessage({ action = 'updateServerInfo', serverInfo = serverInfo })
end)
