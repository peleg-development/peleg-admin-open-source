Callbacks.RegisterServerCallback('peleg-admin:cuffAction', function(source, cb, targetId, action)
    local src = source
    if not Permissions.has_permission(src, 'player.cuff') then
        cb(false, 'No permission')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Invalid target')
        return
    end
    Public.Cuff(targetId, action == 'cuff', src)
    cb(true)
end)


---@param playerId number Player server ID
---@param killerPlayerId number|nil Killer player server ID (nil for suicide/environment)
---@param weaponHash number|nil Weapon hash used for kill
function LogPlayerDeath(playerId, killerPlayerId, weaponHash)
    if not playerId then return end
    
    local playerName = GetPlayerName(playerId) or "Unknown"
    local killerName = killerPlayerId and GetPlayerName(killerPlayerId) or nil
    local weaponName = weaponHash and GetWeaponNameFromHash(weaponHash) or "Unknown"
    
    local deathMessage = ""
    if killerPlayerId and killerPlayerId ~= playerId then
        deathMessage = string.format("%s was killed by %s with %s", playerName, killerName, weaponName)
    elseif killerPlayerId == playerId then
        deathMessage = string.format("%s committed suicide", playerName)
    else
        deathMessage = string.format("%s died", playerName)
    end
    
    -- Send to console
    Permissions.broadcast('admin.console', 'peleg-admin:client:consoleMessage', {
        type = 'death',
        message = deathMessage,
        source = 'server',
        playerId = playerId,
        playerName = playerName,
        playerIdentifier = GetPlayerIdentifierByType(playerId, 'license')
    })
    
    -- Log to database
    if Database then
        Database.LogAdminAction("system", "System", "player_death", playerName, deathMessage)
    end
end

---@param playerId number Player who caused explosion
---@param x number Explosion X coordinate
---@param y number Explosion Y coordinate  
---@param z number Explosion Z coordinate
---@param explosionType number Explosion type
function LogExplosion(playerId, x, y, z, explosionType)
    if not playerId then return end
    
    local playerName = GetPlayerName(playerId) or "Unknown"
    local explosionMessage = string.format("%s caused explosion at %.1f, %.1f, %.1f (Type: %d)", 
        playerName, x, y, z, explosionType)
    
    -- Send to console
    Permissions.broadcast('admin.console', 'peleg-admin:client:consoleMessage', {
        type = 'explosion',
        message = explosionMessage,
        source = 'server',
        playerId = playerId,
        playerName = playerName,
        playerIdentifier = GetPlayerIdentifierByType(playerId, 'license')
    })
    
    -- Log to database
    if Database then
        Database.LogAdminAction("system", "System", "explosion", playerName, explosionMessage)
    end
end

Callbacks.RegisterServerCallback('peleg-admin:burnPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.burn') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to burn.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end
    TriggerClientEvent('peleg-admin:client:applyBurn', targetId)
    local coords = GetEntityCoords(GetPlayerPed(targetId))
    if LogExplosion then
        LogExplosion(targetId, coords.x or 0.0, coords.y or 0.0, coords.z or 0.0, 0)
    end
    cb(true, 'Player set on fire')
end)

Callbacks.RegisterServerCallback('peleg-admin:explodePlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.burn') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to explode.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    TriggerClientEvent('peleg-admin:client:explodeAtPlayer', targetId, targetId)

    local targetPed = GetPlayerPed(targetId)
    if targetPed ~= 0 and DoesEntityExist(targetPed) and LogExplosion then
        local coords = GetEntityCoords(targetPed)
        LogExplosion(targetId, coords.x or 0.0, coords.y or 0.0, coords.z or 0.0, 2)
    end

    cb(true, 'Explosion triggered')
end)

Callbacks.RegisterServerCallback('peleg-admin:openClothing', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.clothing') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to open clothing.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end
    OpenClothingMenu(targetId)
    cb(true, 'Opened clothing')
end)

Callbacks.RegisterServerCallback('peleg-admin:updatePlayerItem', function(source, cb, targetId, itemName, newAmount)
    local src = source
    local canGive = Permissions.has_permission(src, 'item.give')
    local canRemove = Permissions.has_permission(src, 'item.remove')
    if not canGive and not canRemove then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to edit inventory.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = math.tointeger(tonumber(targetId) or 0)
    newAmount = Bridge.ParseItemAmount(newAmount, 0)
    if not newAmount or not targetId or targetId <= 0 or not GetPlayerName(targetId)
        or type(itemName) ~= 'string' or not itemName:match('%S') or #itemName > 128 then
        cb(false, 'Invalid params')
        return
    end
    local inv = Bridge.GetPlayerInventory(targetId)
    if type(inv) ~= 'table' then return cb(false, 'Inventory unavailable') end
    local current = 0
    for _, it in ipairs(inv) do
        if (it.name or it.item) == itemName then
            local count = Bridge.ParseItemAmount(it.count or it.amount, 0)
            if not count then return cb(false, 'Invalid inventory count') end
            current = current + count
        end
    end
    local delta = newAmount - current
    if delta == 0 then
        cb(true, 'No change')
        return
    elseif delta > 0 then
        if not canGive then return cb(false, 'Permission denied') end
        local ok = Bridge.GiveItem(targetId, itemName, delta)
        cb(ok, ok and 'Quantity updated' or 'Failed to add items')
    else
        if not canRemove then return cb(false, 'Permission denied') end
        local ok, err = Bridge.RemoveItem(targetId, itemName, math.abs(delta))
        cb(ok, ok and 'Quantity updated' or (err or 'Failed to remove items'))
    end
end)

Callbacks.RegisterServerCallback('peleg-admin:removePlayerItem', function(source, cb, targetId, itemName, amount)
    local src = source
    if not Permissions.has_permission(src, 'item.remove') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to edit inventory.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = math.tointeger(tonumber(targetId) or 0)
    amount = Bridge.ParseItemAmount(amount, 1)
    if not amount or not targetId or targetId <= 0 or not GetPlayerName(targetId)
        or type(itemName) ~= 'string' or not itemName:match('%S') or #itemName > 128 then
        cb(false, 'Invalid params')
        return
    end
    local ok, err = Bridge.RemoveItem(targetId, itemName, amount)
    cb(ok, ok and 'Item removed' or (err or 'Failed'))
end)

Callbacks.RegisterServerCallback('peleg-admin:giveFood', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.feed') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to give food.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end
    if PelegAdminMedical and PelegAdminMedical.RestorePlayerNeeds then
        PelegAdminMedical.RestorePlayerNeeds(targetId, { hunger = 100 }, false)
    else
        TriggerClientEvent('peleg-admin:client:modifyNeeds', targetId, { hunger = 100 })
    end
    cb(true, 'Food given')
end)

Callbacks.RegisterServerCallback('peleg-admin:giveWater', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.feed') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to give water.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end
    if PelegAdminMedical and PelegAdminMedical.RestorePlayerNeeds then
        PelegAdminMedical.RestorePlayerNeeds(targetId, { thirst = 100 }, false)
    else
        TriggerClientEvent('peleg-admin:client:modifyNeeds', targetId, { thirst = 100 })
    end
    cb(true, 'Water given')
end)

Callbacks.RegisterServerCallback('peleg-admin:deleteCharacter', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.deletecharacter') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'No permission to delete character.', 'error')
        cb(false, 'Permission denied')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local framework = Config.Framework
    local ok = false
    if framework == 'qb' or framework == 'qbx' then
        local QBCore = exports['qb-core']:GetCoreObject()
        local Player = QBCore.Functions.GetPlayer(targetId)
        if Player then
            local citizenid = Player.PlayerData.citizenid
            if citizenid then
                ok = Database.execute("DELETE FROM players WHERE citizenid = ?", { citizenid })
            end
        end
    elseif framework == 'esx' then
        local ESX = exports['es_extended']:getSharedObject()
        local xPlayer = ESX.GetPlayerFromId(targetId)
        if xPlayer then
            ok = Database.execute("DELETE FROM users WHERE identifier = ?", { xPlayer.identifier })
        end
    end

    if ok then
        DropPlayer(targetId, 'Character deleted by admin')
        cb(true, 'Character deleted')
    else
        cb(false, 'Failed to delete character')
    end
end)
Callbacks.RegisterServerCallback('peleg-admin:killPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.slap') then
        cb(false, 'No permission')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Invalid target')
        return
    end
    TriggerClientEvent('peleg-admin:client:killPlayer', targetId)
    cb(true)
end)


Callbacks.RegisterServerCallback('peleg-admin:screenshotPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.screenshot') then
        cb({ status = 'error', message = 'No permission' })
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = 'error', message = 'Invalid target' })
        return
    end

    if GetResourceState('screenshot-basic') ~= 'started' then
        cb({ status = 'error', message = 'screenshot-basic not running' })
        return
    end

    exports['screenshot-basic']:requestClientScreenshot(targetId, {
        quality = 0.8,
        encoding = 'jpg'
    }, function(err, data)
        if err then
            cb({ status = 'error', message = tostring(err) })
            return
        end

        if type(data) == 'string' and data ~= '' then
            cb({ status = 'ok', url = data })
            return
        end

        if type(data) == 'table' then
            if type(data.url) == 'string' and data.url ~= '' then
                cb({ status = 'ok', url = data.url })
                return
            end
            if type(data.data) == 'string' and data.data ~= '' then
                cb({ status = 'ok', url = data.data })
                return
            end
        end

        cb({ status = 'error', message = 'Screenshot failed' })
    end)
end)

Callbacks.RegisterServerCallback('peleg-admin:getPlayerInventory', function(source, cb, targetId, isOffline, identifier)
    local src = source
    if not Permissions.has_permission(src, 'player.info') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view inventories.', 'error')
        cb(nil)
        return
    end

    local offlineLookup = isOffline == true
    local targetServerId = tonumber(targetId)
    local lookupTarget = offlineLookup and (identifier or targetId) or targetServerId
    if not lookupTarget then
        cb(nil)
        return
    end
    if not offlineLookup and (not targetServerId or not GetPlayerName(targetServerId)) then
        cb(nil)
        return
    end

    local items = Bridge.GetPlayerInventory(lookupTarget, offlineLookup) or {}
    
    -- Add inventory images to items
    for _, item in ipairs(items or {}) do
        if item.name then
            item.image = Utils.GetItemImagePath(item.name)
        end
    end

    local inventoryMeta = Bridge.GetPlayerInventoryMeta and Bridge.GetPlayerInventoryMeta(lookupTarget, offlineLookup) or nil
    if type(inventoryMeta) ~= 'table' then
        inventoryMeta = {}
    end
    if inventoryMeta.totalWeight == nil then
        local computedWeight = 0
        for _, item in ipairs(items) do
            computedWeight = computedWeight + (tonumber(item.stackWeight) or ((tonumber(item.weight) or 0) * (tonumber(item.count) or 0)))
        end
        inventoryMeta.totalWeight = computedWeight
    end
    
    cb({
        playerId = targetServerId or lookupTarget,
        playerName = offlineLookup and 'Offline Player' or GetPlayerName(targetServerId),
        items = items,
        inventoryMeta = inventoryMeta
    })
end)

Callbacks.RegisterServerCallback('peleg-admin:getPlayerStashes', function(source, cb, targetId, isOffline)
    local src = source
    if not Permissions.has_permission(src, 'player.info') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view stashes.', 'error')
        cb(nil)
        return
    end
    
    local stashes = Bridge.GetPlayerStashes(targetId, isOffline or false)
    
    -- Add inventory images to items
    for _, stash in ipairs(stashes) do
        for _, item in ipairs(stash.items or {}) do
            if item.name then
                item.image = Utils.GetItemImagePath(item.name)
            end
        end
    end
    
    local targetServerId = tonumber(targetId)
    local targetName = "Offline Player"
    if not isOffline and targetServerId and targetServerId > 0 then
        targetName = GetPlayerName(targetServerId) or ("Player " .. tostring(targetServerId))
    end

    cb({
        playerId = targetId,
        playerName = targetName,
        stashes = stashes
    })
end)

Callbacks.RegisterServerCallback('getPlayerData', function(source, cb, playerId, identifier)
    local src = source
    if not Permissions.has_permission(src, 'player.info') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to view player data.', 'error')
        cb(nil)
        return
    end

    local isOffline = false
    local numericPlayerId = tonumber(playerId)
    if identifier and (not numericPlayerId or numericPlayerId <= 0) then
        isOffline = true
    elseif not numericPlayerId or numericPlayerId <= 0 or not GetPlayerName(numericPlayerId) then
        isOffline = true
    end

    local lookupPlayer = isOffline and (identifier or numericPlayerId) or numericPlayerId
    local playerData = Bridge.GetCompletePlayerData(lookupPlayer, isOffline)
    if playerData and playerData.license then
        local sqlData = Bridge.GetSQLPlayerData(playerData.license)
        if sqlData then
            playerData.trust_score = sqlData.trust_score or playerData.trust_score or 100
            playerData.playtime = sqlData.playtime or playerData.playtime or 0
        end
    end

    -- Get warnings count from SQL data
    local warnsCount = 0
    if playerData.identifiers and playerData.identifiers.license then
        local sqlData = Bridge.GetSQLPlayerData(playerData.identifiers.license)
        if sqlData and sqlData.warnings then
            warnsCount = #sqlData.warnings
        end
    end

    local normalizedData = {
        id = playerData.id or 0,
        displayId = playerData.displayId or tostring(playerData.id or 0),
        name = playerData.name or "Unknown",
        identifiers = playerData.identifiers or {},
        identifier = playerData.identifier or playerData.citizenid or playerData.license or "",
        license = playerData.license or (playerData.identifiers and playerData.identifiers.license) or "",
        source = playerData.source or (not isOffline and numericPlayerId or nil),
        ping = playerData.ping or 0,
        isOnline = playerData.isOnline or false,
        health = playerData.health or 100,
        armor = playerData.armor or 0,
        citizenid = playerData.citizenid or "",
        characterName = playerData.characterName or playerData.name or "Unknown",
        cash = playerData.cash or 0,
        bank = playerData.bank or 0,
        dirty_money = playerData.dirty_money or 0,
        warns = warnsCount,
        money = {
            cash = (playerData.money and playerData.money.cash) or playerData.cash or 0,
            bank = (playerData.money and playerData.money.bank) or playerData.bank or 0,
            crypto = (playerData.money and playerData.money.crypto) or playerData.dirty_money or 0
        },

        job = playerData.job or {
            name = "unemployed",
            label = "Unemployed",
            grade = 0,
            grade_name = ""
        },
        gang = playerData.gang or {
            name = "none",
            label = "None",
            grade = 0,
            grade_name = ""
        },
        groups = playerData.groups or {},
        stats = playerData.stats or {
            hunger = 100,
            thirst = 100,
            stress = 0
        },
        inventory = playerData.inventory or {},
        vehicles = playerData.vehicles or {},
        trust_score = playerData.trust_score or 100,
        playtime = playerData.playtime or 0
    }

    if playerData.identifiers and playerData.identifiers.license then
        local sqlData = Bridge.GetSQLPlayerData(playerData.identifiers.license)
        if sqlData then
            normalizedData.playtime = sqlData.playtime or 0
            normalizedData.lastSeen = sqlData.last_seen or "Unknown"
            normalizedData.createdAt = sqlData.created_at or "Unknown"
            -- Calculate account age from created_at
            if sqlData.created_at and sqlData.created_at ~= "Unknown" then
                normalizedData.stats.accountAge = Bridge.CalculateAccountAge(sqlData.created_at)
            else
                normalizedData.stats.accountAge = 0
            end
            if sqlData.adminJail then
                normalizedData.adminJail = sqlData.adminJail
            end
            if sqlData.adminJailHistory then
                normalizedData.adminJailHistory = sqlData.adminJailHistory
            end
            if sqlData.comserve then
                normalizedData.comserve = sqlData.comserve
            end
            if sqlData.comserveHistory then
                normalizedData.comserveHistory = sqlData.comserveHistory
            end
        else
            normalizedData.playtime = 0
            normalizedData.lastSeen = "Unknown"
            normalizedData.createdAt = "Unknown"
            normalizedData.stats.accountAge = 0
        end
    else
        normalizedData.playtime = 0
        normalizedData.lastSeen = "Unknown"
        normalizedData.createdAt = "Unknown"
        normalizedData.stats.accountAge = 0
    end

    normalizedData.permissionGroup = Permissions.get_permission_group(playerId) or nil

    cb(normalizedData)
end)

Callbacks.RegisterServerCallback('peleg-admin:spectatePlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.spectate') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to spectate players.', 'error')
        cb(false, 'No permission')
        return
    end
    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Invalid target')
        return
    end
    -- Prevent spectating self
    if src == targetId then
        cb(false, 'Invalid target')
        return
    end

    local spectate = _G.PelegAdminSpectate
    if type(spectate) ~= 'table' or type(spectate.Start) ~= 'function' then
        cb(false, 'Spectate system unavailable')
        return
    end

    local success, payload = spectate.Start(src, targetId)
    if not success then
        cb(false, payload)
        return
    end

    TriggerClientEvent('peleg-admin:client:spectate', src, payload)
    cb(true)
end)

Callbacks.RegisterServerCallback('peleg-admin:teleportToPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.goto') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to teleport.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local targetPed = GetPlayerPed(targetId)
    if not DoesEntityExist(targetPed) then
        cb(false, 'Target player does not exist')
        return
    end

    local targetCoords = GetEntityCoords(targetPed)

    TriggerClientEvent('peleg-admin:client:teleportToCoords', src, targetCoords.x, targetCoords.y, targetCoords.z)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'teleport_to_player', targetName,
            'Admin teleported to player', nil, src, targetIdentifier)
    end

    cb(true, 'Teleported to player ' .. GetPlayerName(targetId))
end)

Callbacks.RegisterServerCallback('peleg-admin:teleportPlayerToMe', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.teleport.to') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to teleport players.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local adminPed = GetPlayerPed(src)
    if not DoesEntityExist(adminPed) then
        cb(false, 'Admin player does not exist')
        return
    end

    local adminCoords = GetEntityCoords(adminPed)

    TriggerClientEvent('peleg-admin:client:teleportToCoords', targetId, adminCoords.x, adminCoords.y, adminCoords.z)

    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been teleported to an admin', 'info')

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(playerId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(playerId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'teleport_to_me', targetName, nil, nil, src,
            targetIdentifier)
    end

    cb(true, 'Player teleported to you')
end)

Callbacks.RegisterServerCallback('peleg-admin:healPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.heal') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to heal players.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local targetPed = GetPlayerPed(targetId)
    if not DoesEntityExist(targetPed) then
        cb(false, 'Target player does not exist')
        return
    end

    if PelegAdminMedical and PelegAdminMedical.ApplyHeal then
        PelegAdminMedical.ApplyHeal(targetId)
    else
        if RevivePlayer then
            RevivePlayer(targetId)
        end
        TriggerClientEvent('peleg-admin:client:healPlayer', targetId)
    end

    TriggerClientEvent('peleg-admin:client:notify', src, 'Player ' .. GetPlayerName(targetId) .. ' has been healed',
        'success')
    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been healed by an admin', 'info')

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier and GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'heal', targetName, nil, nil, src, targetIdentifier)
    end

    cb(true, 'Player healed successfully')
end)

Callbacks.RegisterServerCallback('peleg-admin:setArmor', function(source, cb, targetId, amount)
    local src = source
    if not Permissions.has_permission(src, 'player.heal') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to set player armor.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local armorAmount = math.floor(tonumber(amount) or 100)
    if armorAmount < 0 then armorAmount = 0 end
    if armorAmount > 100 then armorAmount = 100 end

    TriggerClientEvent('peleg-admin:client:setArmor', targetId, armorAmount)
    TriggerClientEvent('peleg-admin:client:notify', src, ('Armor set to %s for %s'):format(armorAmount, GetPlayerName(targetId)), 'success')
    TriggerClientEvent('peleg-admin:client:notify', targetId, 'Your armor was updated by an admin', 'info')

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier and GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'set_armor', targetName, tostring(armorAmount), nil, src, targetIdentifier)
    end

    cb(true, 'Player armor updated')
end)

Callbacks.RegisterServerCallback('peleg-admin:repairPlayerVehicle', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.repair') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to repair player vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    TriggerClientEvent('peleg-admin:client:repairVehicle', targetId)
    TriggerClientEvent('peleg-admin:client:notify', src, ('Repaired vehicle for %s'):format(GetPlayerName(targetId)), 'success')
    cb(true, 'Vehicle repaired')
end)

Callbacks.RegisterServerCallback('peleg-admin:cleanPlayerVehicle', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.repair') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to clean player vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    TriggerClientEvent('peleg-admin:client:cleanVehicle', targetId)
    TriggerClientEvent('peleg-admin:client:notify', src, ('Cleaned vehicle for %s'):format(GetPlayerName(targetId)), 'success')
    cb(true, 'Vehicle cleaned')
end)

Callbacks.RegisterServerCallback('peleg-admin:fuelPlayerVehicle', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'vehicle.repair') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to refuel player vehicles.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    TriggerClientEvent('peleg-admin:client:fuelVehicle', targetId)
    TriggerClientEvent('peleg-admin:client:notify', src, ('Refueled vehicle for %s'):format(GetPlayerName(targetId)), 'success')
    cb(true, 'Vehicle refueled')
end)

Callbacks.RegisterServerCallback('peleg-admin:freezePlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.freeze') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to freeze players.', 'error')
        cb(false, 'Permission denied')
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb(false, 'Player not found')
        return
    end

    local targetPed = GetPlayerPed(targetId)
    if not DoesEntityExist(targetPed) then
        cb(false, 'Target player does not exist')
        return
    end


    TriggerClientEvent('peleg-admin:client:freeze', targetId)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(playerId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(playerId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'freeze', targetName, nil, nil, src,
            targetIdentifier)
    end

    cb(true, 'Player freeze toggled')
end)

Callbacks.RegisterServerCallback('peleg-admin:bringPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.bring') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to bring players.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    local adminPed = GetPlayerPed(src)
    if not DoesEntityExist(adminPed) then
        cb({ status = "error", message = "Admin player does not exist" })
        return
    end

    local adminCoords = GetEntityCoords(adminPed)

    TriggerClientEvent('peleg-admin:client:teleportToCoords', targetId, adminCoords.x, adminCoords.y, adminCoords.z)

    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been brought to an admin', 'info')

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'bring', targetName, nil, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Player brought successfully" })
end)

Callbacks.RegisterServerCallback('peleg-admin:slapPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.slap') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to slap players.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    TriggerClientEvent('peleg-admin:client:slapPlayer', targetId)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'slap', targetName, nil, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Player slapped successfully" })
end)

Callbacks.RegisterServerCallback('peleg-admin:ragdollPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.slap') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to ragdoll players.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    TriggerClientEvent('peleg-admin:client:forceRagdoll', targetId, 6000)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'ragdoll', targetName, nil, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Player ragdolled successfully" })
end)

Callbacks.RegisterServerCallback('peleg-admin:drunkPlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.slap') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to apply drunk effect.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    TriggerClientEvent('peleg-admin:client:applyDrunk', targetId, 30000)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'drunk', targetName, nil, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Drunk effect applied successfully" })
end)

Callbacks.RegisterServerCallback('peleg-admin:revivePlayer', function(source, cb, targetId)
    local src = source
    if not Permissions.has_permission(src, 'player.revive') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to revive players.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    if PelegAdminMedical and PelegAdminMedical.ApplyRevive then
        PelegAdminMedical.ApplyRevive(targetId)
    else
        if RevivePlayer then
            RevivePlayer(targetId)
        else
            TriggerClientEvent('peleg-admin:client:revivePlayer', targetId)
        end
        TriggerClientEvent('peleg-admin:client:healPlayer', targetId)
    end

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'revive', targetName, nil, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Player revived successfully" })
end)

Callbacks.RegisterServerCallback('peleg-admin:messagePlayer', function(source, cb, targetId, message)
    local src = source
    if not Permissions.has_permission(src, 'player.message') then
        TriggerClientEvent('peleg-admin:client:notify', src, 'You do not have permission to message players.', 'error')
        cb({ status = "error", message = "Permission denied" })
        return
    end

    targetId = tonumber(targetId)
    if not targetId or not GetPlayerName(targetId) then
        cb({ status = "error", message = "Player not found" })
        return
    end

    if not message or message == "" then
        cb({ status = "error", message = "Message cannot be empty" })
        return
    end

    TriggerClientEvent('peleg-admin:client:messagePlayer', targetId, message)

    if Database then
        local adminIdentifier = Bridge.GetIdentifier(src)
        local targetIdentifier = Bridge.GetIdentifier(targetId)
        local targetName = GetPlayerNameFromIdentifier(targetIdentifier) or GetPlayerName(targetId)
        Database.LogAdminAction(adminIdentifier, GetPlayerName(src), 'message', targetName, message, nil, src, targetIdentifier)
    end

    cb({ status = "ok", message = "Message sent successfully" })
end)
