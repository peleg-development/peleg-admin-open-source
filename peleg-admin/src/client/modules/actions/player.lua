---@class Player
Player = {}

local nearbyPlayers = {}
local targetPlayerId = nil
local playerBlips = {}
local isAllBlipsEnabled = false

--- Logs an admin action to the server.
---@param action string The action identifier.
---@param param any Additional parameter data.
local function logAdminAction(action, param)
    TriggerServerEvent('peleg-admin:server:logAdminAction', action, param)
end

--- Sends a notification to the client.
---@param message string The message to display.
---@param type string The type of notification (e.g., "success", "error").
local function notify(message, type)
    TriggerEvent('peleg-admin:client:notify', message, type or 'info')
end

---@param x number
---@param y number
---@param z number
---@param timeoutMs number
local function loadCollisionAtCoord(x, y, z, timeoutMs)
    RequestCollisionAtCoord(x, y, z)
    RequestAdditionalCollisionAtCoord(x, y, z)

    NewLoadSceneStart(x, y, z, x, y, z, 50.0, 0)
    local deadline = GetGameTimer() + (timeoutMs or 2000)

    while GetGameTimer() < deadline do
        if IsNewLoadSceneLoaded() then
            break
        end

        Wait(0)
        RequestCollisionAtCoord(x, y, z)
        RequestAdditionalCollisionAtCoord(x, y, z)
    end

    NewLoadSceneStop()
end

---@param x number
---@param y number
---@param z number
---@param allowFallbackZ boolean
---@return boolean, number|nil
local function resolveSafeTeleportZ(x, y, z, allowFallbackZ)
    local probeHeights = { 50.0, 100.0, 250.0, 500.0, 750.0, 1000.0 }
    local fallbackZ = tonumber(z) or 0.0

    for i = 1, #probeHeights do
        local probeZ = probeHeights[i]
        loadCollisionAtCoord(x, y, probeZ, 1500)

        local foundGround, groundZ = GetGroundZFor_3dCoord(x, y, probeZ, false)
        if foundGround then
            return true, groundZ + 1.0
        end
    end

    if allowFallbackZ and fallbackZ > 0.0 then
        return true, fallbackZ + 1.0
    end

    return false, nil
end

---@param x number
---@param y number
---@param z number
---@param allowFallbackZ boolean
---@return boolean
local function teleportPlayerSafely(x, y, z, allowFallbackZ)
    local playerPed = PlayerPedId()
    local foundGround, safeZ = resolveSafeTeleportZ(x, y, z, allowFallbackZ)

    if not foundGround or not safeZ then
        return false
    end

    FreezeEntityPosition(playerPed, true)
    SetEntityVelocity(playerPed, 0.0, 0.0, 0.0)
    SetPedCoordsKeepVehicle(playerPed, x, y, safeZ)
    loadCollisionAtCoord(x, y, safeZ, 2000)
    FreezeEntityPosition(playerPed, false)
    return true
end

--- Retrieves nearby players within a given distance.
---@param distance number? The maximum distance (default 50.0).
---@return table A sorted table of nearby players.
function Player.GetNearbyPlayers(distance)
    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)
    local players = GetActivePlayers()
    local nearbyTable = {}
    distance = distance or 50.0

    for _, playerId in ipairs(players) do
        if playerId ~= PlayerId() then
            local targetPed = GetPlayerPed(playerId)
            local targetCoords = GetEntityCoords(targetPed)
            local dist = #(playerCoords - targetCoords)
            if dist <= distance then
                table.insert(nearbyTable, {
                    id = playerId,
                    serverId = GetPlayerServerId(playerId),
                    name = GetPlayerName(playerId),
                    distance = math.floor(dist),
                    coords = targetCoords
                })
            end
        end
    end

    table.sort(nearbyTable, function(a, b)
        return a.distance < b.distance
    end)

    nearbyPlayers = nearbyTable
    return nearbyTable
end

--- Retrieves all active players.
---@return table A table containing data for all active players.
function Player.GetAllPlayers()
    local players = GetActivePlayers()
    local allPlayers = {}

    for _, playerId in ipairs(players) do
        local targetPed = GetPlayerPed(playerId)
        local targetCoords = GetEntityCoords(targetPed)
        table.insert(allPlayers, {
            id = playerId,
            serverId = GetPlayerServerId(playerId),
            name = GetPlayerName(playerId),
            coords = targetCoords
        })
    end

    return allPlayers
end

--- Teleports the client to the specified player's position.
---@param playerId number The target player's ID.
---@return boolean True if teleported successfully, false otherwise.
function Player.TeleportToPlayer(playerId)
    if not playerId then
        notify('Invalid player ID', 'error')
        return false
    end

    targetPlayerId = playerId
    local targetPed = GetPlayerPed(playerId)
    if not DoesEntityExist(targetPed) then
        notify('Player does not exist', 'error')
        return false
    end

    local targetCoords = GetEntityCoords(targetPed)
    if not teleportPlayerSafely(targetCoords.x, targetCoords.y, targetCoords.z, true) then
        notify('Could not find a safe position for that player', 'error')
        return false
    end

    logAdminAction('teleport_to_player', GetPlayerServerId(playerId))
    notify('Teleported to player: ' .. GetPlayerName(playerId), 'success')
    return true
end

--- Requests the server to bring a specified player to the client's location.
---@param playerId number The target player's ID.
---@return boolean True if the request was sent, false otherwise.
function Player.BringPlayer(playerId)
    if not playerId then
        notify('Invalid player ID', 'error')
        return false
    end

    local playerPed = PlayerPedId()
    local playerCoords = GetEntityCoords(playerPed)
    TriggerServerEvent('peleg-admin:server:bringPlayer', GetPlayerServerId(playerId), playerCoords)
    logAdminAction('bring_player', GetPlayerServerId(playerId))
    notify('Player brought: ' .. GetPlayerName(playerId), 'success')
    return true
end

--- Teleports the client to specified coordinates.
---@param x number The X coordinate.
---@param y number The Y coordinate.
---@param z number The Z coordinate.
---@return boolean True if teleported successfully.
function Player.GotoCoords(x, y, z)
    if not teleportPlayerSafely(x, y, z, true) then
        notify('Could not find a safe place to teleport', 'error')
        return false
    end

    logAdminAction('teleport_to_coords', string.format('%.2f, %.2f, %.2f', x, y, z))
    notify('Teleported to coordinates', 'success')
    return true
end

--- Saves the client's current coordinates.
---@return table A table containing the saved coordinates and heading.
function Player.SaveCoords()
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local heading = GetEntityHeading(playerPed)
    local savedCoords = { x = coords.x, y = coords.y, z = coords.z, h = heading }
    TriggerServerEvent('peleg-admin:server:saveCoords', savedCoords)
    notify('Coordinates saved', 'success')
    return savedCoords
end

--- Sets the ammo for the currently selected weapon.
---@param amount number The amount of ammo to set.
---@return boolean True if ammo was set, false otherwise.
function Player.SetAmmo(amount)
    local playerPed = PlayerPedId()
    local weapon = GetSelectedPedWeapon(playerPed)
    if weapon then
        SetPedAmmo(playerPed, weapon, amount)
        notify('Ammo set to ' .. amount, 'success')
        return true
    else
        notify('No weapon selected', 'error')
        return false
    end
end

--- Gives a weapon to the client.
---@param weaponName string The name of the weapon.
---@return boolean True if the weapon was given, false otherwise.
function Player.GiveWeapon(weaponName)
    local playerPed = PlayerPedId()
    local weaponHash = GetHashKey(weaponName)
    if not IsWeaponValid(weaponHash) then
        notify('Invalid weapon: ' .. weaponName, 'error')
        return false
    end
    GiveWeaponToPed(playerPed, weaponHash, 250, false, true)
    logAdminAction('give_weapon', weaponName)
    notify('Weapon given: ' .. weaponName, 'success')
    return true
end

--- Removes all weapons from the client.
---@return boolean True if weapons were removed.
function Player.RemoveAllWeapons()
    local playerPed = PlayerPedId()
    RemoveAllPedWeapons(playerPed, true)
    logAdminAction('remove_all_weapons', '')
    notify('All weapons removed', 'success')
    return true
end

--- Sets the client's health.
---@param health number The health value to set.
---@return boolean True if health was set.
function Player.SetHealth(health)
    local playerPed = PlayerPedId()
    SetEntityHealth(playerPed, health)
    logAdminAction('set_health', health)
    notify('Health set to ' .. health, 'success')
    return true
end

--- Sets the client's armor.
---@param armor number The armor value to set.
---@return boolean True if armor was set.
function Player.SetArmor(armor)
    local playerPed = PlayerPedId()
    SetPedArmour(playerPed, armor)
    logAdminAction('set_armor', armor)
    notify('Armor set to ' .. armor, 'success')
    return true
end

--- Changes the client's model.
---@param modelName string The model name to change to.
---@return boolean True if the model was changed successfully, false otherwise.
function Player.SetModel(modelName)
    local modelHash = GetHashKey(modelName)
    if not IsModelInCdimage(modelHash) then
        notify('Model not found: ' .. modelName, 'error')
        return false
    end
    RequestModel(modelHash)
    local timeout = 0
    while not HasModelLoaded(modelHash) and timeout < 5000 do
        timeout = timeout + 100
        Wait(100)
    end
    if not HasModelLoaded(modelHash) then
        notify('Failed to load model: ' .. modelName, 'error')
        return false
    end
    SetPlayerModel(PlayerId(), modelHash)
    SetModelAsNoLongerNeeded(modelHash)
    logAdminAction('set_model', modelName)
    notify('Model set to ' .. modelName, 'success')
    return true
end

--- Toggles god mode for the client.
---@param state boolean|nil The desired state; if nil, toggles the current state.
---@return boolean The new state of god mode.
function Player.GodMode(state)
    local playerPed = PlayerPedId()
    if state == nil then
        state = not GetPlayerInvincible(PlayerId())
    end
    SetPlayerInvincible(PlayerId(), state)
    logAdminAction('god_mode', state and 'enabled' or 'disabled')
    notify(state and 'God mode enabled' or 'God mode disabled', 'success')
    return state
end

--- Toggles invisibility for the client.
---@param state boolean|nil The desired state; if nil, toggles the current state.
---@return boolean The new invisibility state.
function Player.Invisible(state)
    local playerPed = PlayerPedId()
    if state == nil then
        state = not IsEntityVisible(playerPed)
    end
    SetEntityVisible(playerPed, not state, false)
    NetworkSetEntityInvisibleToNetwork(playerPed, state)
    logAdminAction('invisible', state and 'enabled' or 'disabled')
    notify(state and 'Invisibility enabled' or 'Invisibility disabled', 'success')
    return state
end

--- Creates a blip for the specified player.
---@param playerId number The target player's ID.
---@return boolean True if the blip was created successfully, false otherwise.
function Player.CreatePlayerBlip(playerId)
    if playerBlips[playerId] then
        RemoveBlip(playerBlips[playerId])
        playerBlips[playerId] = nil
    end

    local targetPed = GetPlayerPed(playerId)
    if DoesEntityExist(targetPed) then
        local blip = AddBlipForEntity(targetPed)
        SetBlipSprite(blip, 1)
        SetBlipColour(blip, 1)
        SetBlipScale(blip, 0.85)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(GetPlayerName(playerId))
        EndTextCommandSetBlipName(blip)
        playerBlips[playerId] = blip
        return true
    end

    return false
end

--- Removes the blip for the specified player.
---@param playerId number The target player's ID.
---@return boolean True if the blip was removed, false otherwise.
function Player.RemovePlayerBlip(playerId)
    if playerBlips[playerId] then
        RemoveBlip(playerBlips[playerId])
        playerBlips[playerId] = nil
        return true
    end
    return false
end

--- Toggles blips for all players.
---@return boolean The new state of all blips (enabled/disabled).
function Player.ToggleAllBlips()
    isAllBlipsEnabled = not isAllBlipsEnabled
    if isAllBlipsEnabled then
        for _, playerId in ipairs(GetActivePlayers()) do
            if playerId ~= PlayerId() then
                Player.CreatePlayerBlip(playerId)
            end
        end
        notify('All player blips enabled', 'success')
    else
        for playerId, _ in pairs(playerBlips) do
            Player.RemovePlayerBlip(playerId)
        end
        notify('All player blips disabled', 'success')
    end
    logAdminAction('toggle_all_blips', isAllBlipsEnabled and 'enabled' or 'disabled')
    return isAllBlipsEnabled
end

--- Retrieves a formatted string of the client's current coordinates.
---@return string A string representing the client's position and heading.
function Player.GetCoordsString()
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local heading = GetEntityHeading(playerPed)
    return string.format('Vector3(%.2f, %.2f, %.2f) - Heading: %.2f', coords.x, coords.y, coords.z, heading)
end

--- Copies the client's current coordinates to the clipboard (client notification).
---@return string The formatted coordinates string.
function Player.CopyCoords()
    local coordsString = Player.GetCoordsString()
    notify('Coordinates copied to clipboard', 'success')
    return coordsString
end

---@return number|nil The target player's ID.
function Player.GetTargetPlayerId()
    return targetPlayerId
end

---@return table The table of nearby players.
function Player.GetNearbyPlayersTable()
    return nearbyPlayers
end

---@return boolean True if all blips are enabled, false otherwise.
function Player.IsAllBlipsEnabled()
    return isAllBlipsEnabled
end

--- Sets the player's ped model.
---@param model string The ped model name to set.
function Player.SetPlayerModel(model)
    if not model then
        notify('Invalid model name', 'error')
        return
    end
    
    local hash = GetHashKey(model)
    RequestModel(hash)
    
    while not HasModelLoaded(hash) do
        Wait(0)
    end
    
    local playerPed = PlayerPedId()
    SetPlayerModel(PlayerId(), hash)
    SetModelAsNoLongerNeeded(hash)
    
    logAdminAction('setmodel', model)
    notify('Model changed to: ' .. model, 'success')
end

--- Sets the player's ammo for all weapons.
---@param amount number The amount of ammo to set.
function Player.SetPlayerAmmo(amount)
    if not amount or amount < 0 then
        notify('Invalid ammo amount', 'error')
        return
    end
    
    local ped = PlayerPedId()
    local w = GetSelectedPedWeapon(ped)
    if not w or w == `WEAPON_UNARMED` then
        notify('No weapon selected', 'error')
        return
    end

    SetPedAmmo(ped, w, amount)
    SetAmmoInClip(ped, w, amount) -- fill mag so HUD updates
    TriggerServerEvent('peleg-admin:server:confirmSetPlayerAmmo', w)
    
    logAdminAction('setammo', amount)
    notify('Ammo set to: ' .. amount .. ' for a weapon', 'success')
end

--- Kills the player.
function Player.KillPlayer()
    local playerPed = PlayerPedId()
    SetEntityHealth(playerPed, 0)
    notify('You have been killed by an admin', 'error')
end

--- Heals the player.
function Player.HealPlayer()
    local playerPed = PlayerPedId()
    SetEntityHealth(playerPed, GetEntityMaxHealth(playerPed))
    SetPedArmour(playerPed, 100)
    notify('You have been healed by an admin', 'success')
end

--- Slaps the player (applies force).
function Player.SlapPlayer()
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    local force = vector3(math.random(-10, 10), math.random(-10, 10), math.random(5, 15))
    ApplyForceToEntity(playerPed, 1, force.x, force.y, force.z, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
    notify('You have been slapped by an admin', 'warning')
end

--- Revives the player.
function Player.RevivePlayer()
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    
    -- Ensure player is not dead
    if IsEntityDead(playerPed) then
        NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, GetEntityHeading(playerPed), 1, 0)
    end
    
    -- Heal and restore armor
    SetEntityHealth(playerPed, GetEntityMaxHealth(playerPed))
    SetPedArmour(playerPed, 100)
    
    -- Clear any death effects
    ClearPedBloodDamage(playerPed)
    ClearPedDamageDecalByZone(playerPed, "0", 0)
    ClearPedDamageDecalByZone(playerPed, "1", 0)
    ClearPedDamageDecalByZone(playerPed, "2", 0)
    ClearPedDamageDecalByZone(playerPed, "3", 0)
    ClearPedDamageDecalByZone(playerPed, "4", 0)
    ClearPedDamageDecalByZone(playerPed, "5", 0)
    ClearPedDamageDecalByZone(playerPed, "6", 0)
    ClearPedDamageDecalByZone(playerPed, "7", 0)
    ClearPedDamageDecalByZone(playerPed, "8", 0)
    ClearPedDamageDecalByZone(playerPed, "9", 0)
    ClearPedDamageDecalByZone(playerPed, "10", 0)
    ClearPedDamageDecalByZone(playerPed, "11", 0)
    ClearPedDamageDecalByZone(playerPed, "12", 0)
    ClearPedDamageDecalByZone(playerPed, "13", 0)
    ClearPedDamageDecalByZone(playerPed, "14", 0)
    ClearPedDamageDecalByZone(playerPed, "15", 0)
    ClearPedDamageDecalByZone(playerPed, "16", 0)
    
    notify('You have been revived by an admin', 'success')
end

--- Sends a message to the player.
---@param message string The message to display.
function Player.MessagePlayer(message)
    if message and message ~= "" then
        notify('Admin Message: ' .. message, 'info')
    end
end

--- Teleports the player to specific coordinates.
---@param x number The X coordinate.
---@param y number The Y coordinate.
---@param z number The Z coordinate.
function Player.TeleportToCoords(x, y, z)
    if not teleportPlayerSafely(x, y, z, true) then
        notify('Could not find a safe place to teleport', 'error')
        return
    end

    notify('You have been teleported by an admin', 'info')
end

-- Event handlers
RegisterNetEvent('peleg-admin:client:killPlayer', function()
    Player.KillPlayer()
end)

RegisterNetEvent('peleg-admin:client:healPlayer', function()
    Player.HealPlayer()
end)

RegisterNetEvent('peleg-admin:client:slapPlayer', function()
    Player.SlapPlayer()
end)

RegisterNetEvent('peleg-admin:client:revivePlayer', function()
    local playerPed = PlayerPedId()
    local revivedExternally = false

    if type(RevivePlayer) == 'function' then
        local ok = pcall(RevivePlayer)
        if ok then
            Wait(100)
            revivedExternally = not IsEntityDead(playerPed)
        end
    end

    if not revivedExternally then
        Player.RevivePlayer()
    end
end)

RegisterNetEvent('peleg-admin:client:teleportToPlayer', function(targetId)
    local targetPlayerId = GetPlayerFromServerId(tonumber(targetId) or -1)
    if targetPlayerId == -1 then
        notify('Player not found', 'error')
        return
    end

    Player.TeleportToPlayer(targetPlayerId)
end)

RegisterNetEvent('peleg-admin:client:messagePlayer', function(message)
    Player.MessagePlayer(message)
end)

RegisterNetEvent('peleg-admin:client:teleportToCoords', function(x, y, z)
    Player.TeleportToCoords(x, y, z)
end)

RegisterNetEvent('peleg-admin:client:bringPlayer', function(adminId)
    local adminPed = GetPlayerPed(GetPlayerFromServerId(adminId))
    if DoesEntityExist(adminPed) then
        local adminCoords = GetEntityCoords(adminPed)
        Player.TeleportToCoords(adminCoords.x, adminCoords.y, adminCoords.z)
    end
end)
