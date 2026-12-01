local PelegAdminMedical = _G.PelegAdminMedical or {}
_G.PelegAdminMedical = PelegAdminMedical

---@param methodName string
---@return function|nil
local function getPublicMethod(methodName)
    local publicApi = rawget(_G, 'Public')
    if type(publicApi) ~= 'table' then
        return nil
    end

    local handler = publicApi[methodName]
    if type(handler) ~= 'function' then
        return nil
    end

    return handler
end

---@param methodName string
---@param ... any
---@return any
local function callPublic(methodName, ...)
    local handler = getPublicMethod(methodName)
    if handler then
        return handler(...)
    end

    print(('^1[ERROR] Public.%s is not available^7'):format(tostring(methodName)))
    return nil
end

function PelegAdminMedical.RestorePlayerNeeds(...)
    return callPublic('RestorePlayerNeeds', ...) or false
end

function PelegAdminMedical.ApplyHeal(...)
    return callPublic('ApplyHeal', ...) or false
end

function PelegAdminMedical.ApplyRevive(...)
    return callPublic('ApplyRevive', ...) or false
end

function CuffPlayer(targetId, src)
    if not targetId then
        print("^1[ERROR] Invalid target ID for cuffing^7")
        return
    end

    if GetResourceState('qb-policejob') == 'started' then
        TriggerClientEvent('police:client:GetCuffed', targetId, src, true)
        return
    end

    if GetResourceState('qbx-policejob') == 'started' then
        TriggerClientEvent('police:client:GetCuffed', targetId, src, true)
        return
    end

    if GetResourceState('esx_policejob') == 'started' then
        TriggerClientEvent('esx_policejob:handcuff', targetId)
        return
    end

    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been cuffed', 'info')
end

function UncuffPlayer(targetId, src)
    if not targetId then
        print("^1[ERROR] Invalid target ID for uncuffing^7")
        return
    end

    if GetResourceState('qb-policejob') == 'started' then
        TriggerClientEvent('police:client:GetCuffed', targetId, src, false)
        return
    end

    if GetResourceState('qbx-policejob') == 'started' then
        TriggerClientEvent('police:client:GetCuffed', targetId, src, false)
        return
    end

    if GetResourceState('esx_policejob') == 'started' then
        TriggerClientEvent('esx_policejob:handcuff', targetId)
        return
    end

    TriggerClientEvent('peleg-admin:client:notify', targetId, 'You have been uncuffed', 'success')
end

function GiveVehicleKeys(vehiclePlate, playerId)
    if not vehiclePlate or not playerId then
        print("^1[ERROR] Invalid vehicle or player ID for giving keys^7")
        return
    end

    if GetResourceState('qb-vehiclekeys') == 'started' then
        TriggerClientEvent('qb-vehiclekeys:client:AddKeys', playerId, vehiclePlate)
        return
    end

    if GetResourceState('qbx-vehiclekeys') == 'started' then
        TriggerClientEvent('qbx-vehiclekeys:client:AddKeys', playerId, vehiclePlate)
        return
    end

    if GetResourceState('esx_vehiclekeys') == 'started' then
        TriggerClientEvent('esx_vehiclekeys:givekey', playerId, vehiclePlate)
        return
    end

    if GetResourceState('cd_vehiclekeys') == 'started' then
        TriggerClientEvent('cd_vehiclekeys:givekey', playerId, vehiclePlate)
        return
    end

    TriggerClientEvent('peleg-admin:client:notify', playerId, 'Vehicle keys received', 'success')
end

function RevivePlayer(targetId)
    return callPublic('RevivePlayer', targetId)
end

---@param targetId number
---@return nil
function OpenClothingMenu(targetId)
    if not targetId then
        return
    end

    if IsDuplicityVersion() then
        if GetResourceState('qb-clothing') == 'started' then
            TriggerClientEvent('qb-clothing:client:openMenu', targetId)
            return
        end
        if GetResourceState('qbx-clothing') == 'started' then
            TriggerClientEvent('qbx-clothing:client:openMenu', targetId)
            return
        end
        if GetResourceState('illenium-appearance') == 'started' then
            TriggerClientEvent('illenium-appearance:client:openClothingShop', targetId)
            return
        end
        if GetResourceState('fivem-appearance') == 'started' then
            TriggerClientEvent('fivem-appearance:client:openClothingShop', targetId)
            return
        end
        if GetResourceState('esx_skin') == 'started' then
            TriggerClientEvent('esx_skin:openSaveableMenu', targetId)
            return
        end

        TriggerClientEvent('peleg-admin:client:notify', targetId, 'Opening clothing not supported on this server', 'error')
        return
    end

    if GetResourceState('qb-clothing') == 'started' then
        TriggerEvent('qb-clothing:client:openMenu')
        return
    end
    if GetResourceState('qbx-clothing') == 'started' then
        TriggerEvent('qbx-clothing:client:openMenu')
        return
    end
    if GetResourceState('illenium-appearance') == 'started' then
        TriggerEvent('illenium-appearance:client:openClothingShop')
        return
    end
    if GetResourceState('fivem-appearance') == 'started' then
        TriggerEvent('fivem-appearance:client:openClothingShop')
        return
    end
    if GetResourceState('esx_skin') == 'started' then
        TriggerEvent('esx_skin:openSaveableMenu')
        return
    end

    TriggerEvent('peleg-admin:client:notify', 'Opening clothing not supported on this client', 'error')
end

---Return all available item definitions from the active framework/inventory.
---@return table
function GetAllFrameworkItems()
    local items = callPublic('GetAllFrameworkItems')
    return type(items) == 'table' and items or {}
end

_G.CuffPlayer = CuffPlayer
_G.UncuffPlayer = UncuffPlayer
_G.GiveVehicleKeys = GiveVehicleKeys
_G.RevivePlayer = RevivePlayer
_G.OpenClothingMenu = OpenClothingMenu
_G.GetAllFrameworkItems = GetAllFrameworkItems
