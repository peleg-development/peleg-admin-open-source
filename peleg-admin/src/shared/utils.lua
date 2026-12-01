Utils = {}

local _print = print
print = function(...)
    if Config.Debug then
        _print(...)
    end
end


---@return string
local function DetectFrameworkConfig()
    if GetResourceState('qb-core') == 'started' then return 'qb' end
    if GetResourceState('qbx_core') == 'started' then return 'qbx' end
    if GetResourceState('es_extended') == 'started' then return 'esx' end
    if GetResourceState('vrp') == 'started' then return 'vrp' end
    return 'qb'
end

---@return string
local function DetectInventoryConfig()
    if GetResourceState('ox_inventory') == 'started' then return 'ox_inv' end
    if GetResourceState('qs-inventory') == 'started' then return 'qs_inv' end
    if GetResourceState('es_extended') == 'started' then return 'esx' end
    if GetResourceState('qbx_core') == 'started' then return 'qbx' end
    if GetResourceState('qb-core') == 'started' then return 'qb' end
    if GetResourceState('vrp') == 'started' then return 'vrp' end
    return 'qb'
end

---@param value string|nil
---@return string
local function NormalizeFramework(value)
    local allowed = { standalone = true, esx = true, qb = true, qbx = true, vrp = true, auto = true }
    if allowed[value or ''] then return value end
    return 'qb'
end

---@param value string|nil
---@return string
local function NormalizeInventory(value)
    local allowed = { qb = true, esx = true, qbx = true, ox_inv = true, vrp = true, qs_inv = true, auto = true }
    if allowed[value or ''] then return value end
    return 'qb'
end

Config.Framework = NormalizeFramework(Config.Framework)
Config.InventorySystem = NormalizeInventory(Config.InventorySystem)

if Config.Framework == 'auto' then
    _G.Config.Framework = DetectFrameworkConfig()
end

if Config.InventorySystem == 'auto' then
    _G.Config.InventorySystem = DetectInventoryConfig()
end

---@param source string|number
---@param msg string
---@param type string
---@return nil
function Utils.Notify(source, msg, type)
    local src = tonumber(source)
    if src then
        TriggerClientEvent('peleg-admin:client:notify', src, msg, type)
    end
end

---@param data any
---@return boolean
function Utils.IsEmpty(data)
    if data == nil then return true end
    if type(data) == 'table' then return next(data) == nil end
    if type(data) == 'string' then return data == '' end
    return false
end

---@param input string
---@return string
function Utils.SanitizeInput(input)
    if type(input) ~= 'string' then return tostring(input) end
    local sanitized = input:gsub("'", "''"):gsub("%z", ""):gsub("\\", "\\\\")
    return sanitized
end

---@param tab table
---@param key any
---@return boolean
function Utils.TableContainsKey(tab, key)
    return tab[key] ~= nil
end

---@param input string
---@return string
function Utils.FirstToUpper(input)
    if type(input) ~= 'string' then return tostring(input) end
    return (input:gsub("^%l", string.upper))
end


---@param t table
---@return table
function Utils.CloneTable(t)
    if type(t) ~= 'table' then return t end
    local result = {}
    for k, v in pairs(t) do
        if type(v) == 'table' then
            result[k] = Utils.CloneTable(v)
        else
            result[k] = v
        end
    end
    return result
end

---@param identifier string
---@return string
function Utils.FormatIdentifier(identifier)
    if not identifier then return '' end
    if string.find(identifier, ':') then return identifier end
    return 'license:' .. identifier
end

---@param coords vector3
---@return table
function Utils.Vec3ToTable(coords)
    if type(coords) ~= 'vector3' then return coords end
    return {x = coords.x, y = coords.y, z = coords.z}
end

---@param tbl table
---@return table
function Utils.TableToVec3(tbl)
    if not tbl or type(tbl) ~= 'table' then return vector3(0, 0, 0) end
    if tbl.x and tbl.y and tbl.z then
        return vector3(tbl.x, tbl.y, tbl.z)
    end
    return vector3(0, 0, 0)
end

---@param str string
---@param sep string
---@return table
function Utils.SplitString(str, sep)
    if not str or type(str) ~= 'string' then return {} end
    if not sep then sep = '%s' end
    local result = {}
    for match in string.gmatch(str, '([^' .. sep .. ']+)') do
        table.insert(result, match)
    end
    return result
end

---@param tbl table
---@param callback function
---@return table
function Utils.Map(tbl, callback)
    local result = {}
    for i, v in ipairs(tbl) do
        result[i] = callback(v, i)
    end
    return result
end

--- Get the length of a table (including non-numeric keys)
---@param tbl table
---@return number
Utils.TableLength = function(tbl)
    if not tbl or type(tbl) ~= 'table' then return 0 end
    local count = 0
    for _ in pairs(tbl) do
        count = count + 1
    end
    return count
end

--- Deep copy a table
---@param original table
---@return table
Utils.DeepCopy = function(original)
    if type(original) ~= 'table' then return original end
    local copy = {}
    for key, value in next, original, nil do
        copy[Utils.DeepCopy(key)] = Utils.DeepCopy(value)
    end
    setmetatable(copy, Utils.DeepCopy(getmetatable(original)))
    return copy
end

--- Merge two tables
---@param table1 table
---@param table2 table
---@return table
Utils.MergeTables = function(table1, table2)
    local result = Utils.DeepCopy(table1)
    for key, value in pairs(table2) do
        if type(value) == 'table' and type(result[key]) == 'table' then
            result[key] = Utils.MergeTables(result[key], value)
        else
            result[key] = value
        end
    end
    return result
end

--- Get inventory system image base path
---@return string
function Utils.GetInventoryImageBasePath()
    local inventorySystem = Config.InventorySystem or 'qb'
    
    local paths = {
        qb = 'https://cfx-nui-qb-inventory/html/images/',
        esx = 'https://cfx-nui-esx_inventory/html/img/items/',
        qbx = 'https://cfx-nui-qb-inventory/html/images/',
        ox_inv = 'https://cfx-nui-ox_inventory/web/images/',
        vrp = 'https://cfx-nui-vrp_inventory/html/img/items/',
        qs_inv = 'https://cfx-nui-qs-inventory/html/images/'
    }
    
    return paths[inventorySystem] or paths.qb
end

--- Get inventory system default image path
---@return string
function Utils.GetInventoryDefaultImage()
    local inventorySystem = Config.InventorySystem or 'qb'
    
    local defaultImages = {
        qb = 'https://cfx-nui-qb-inventory/html/images/default.png',
        esx = 'https://cfx-nui-esx_inventory/html/img/items/default.png',
        qbx = 'https://cfx-nui-qb-inventory/html/images/default.png',
        ox_inv = 'https://cfx-nui-ox_inventory/web/images/default.png',
        vrp = 'https://cfx-nui-vrp_inventory/html/img/items/default.png',
        qs_inv = 'https://cfx-nui-qs-inventory/html/images/default.png'
    }
    
    return defaultImages[inventorySystem] or defaultImages.qb
end

--- Get item image path based on inventory system
---@param itemName string
---@return string
function Utils.GetItemImagePath(itemName)
    if not itemName or type(itemName) ~= 'string' then
        return Utils.GetInventoryDefaultImage()
    end
    
    local basePath = Utils.GetInventoryImageBasePath()
    return basePath .. itemName .. '.png'
end

if IsDuplicityVersion() then
    
local RESOURCE = GetCurrentResourceName()
local VERSION_URL = "https://raw.githubusercontent.com/peleg-development/versions/refs/heads/main/admin.txt"

CreateThread(function()
    Wait(3000)

    local currentVersion = GetResourceMetadata(RESOURCE, "version", 0)

    if not currentVersion then
      _print(("^1[%s]^7 Version not found in fxmanifest.lua"):format(RESOURCE))
        return
    end

    PerformHttpRequest(VERSION_URL, function(status, response)
        if status ~= 200 or not response then
            v(("^1[%s]^7 Failed to fetch version.txt"):format(RESOURCE))
            return
        end

        local lines = {}
        for line in response:gmatch("[^\r\n]+") do
            lines[#lines + 1] = line
        end

        local latestVersion = lines[1]

        if not latestVersion then
          _print(("^1[%s]^7 Invalid version.txt format"):format(RESOURCE))
            return
        end

        if latestVersion == currentVersion then
            _print(("^2[%s]^7 Up to date (v%s)"):format(RESOURCE, currentVersion))
        else
            _print(("^3[%s]^7 Outdated!"):format(RESOURCE))
            _print(("^7Current: ^1v%s^7 | Latest: ^2v%s"):format(currentVersion, latestVersion))

            for i = 2, #lines do
              _print("^7" .. lines[i])
            end
        end
    end, "GET")
end)

end
