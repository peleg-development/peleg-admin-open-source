---@class CustomPagesApi

local RESOURCE_NAME = GetCurrentResourceName()
local DEFAULT_PERMISSION = "admin.menu"
local DEFAULT_ICON = "fa-solid fa-puzzle-piece"
local DEFAULT_ORDER = 1000

---@type table<string, table>
local pageRegistry = {}

---@type table<string, table<string, true>>
local pagesByOwnerResource = {}

local function trimString(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:gsub("^%s+", ""):gsub("%s+$", "")
end

---@param value string|number|nil
---@return number
local function toNumber(value)
    local parsed = tonumber(value)
    if not parsed then
        return DEFAULT_ORDER
    end
    return math.floor(parsed)
end

---@param resourceName string
---@return boolean
local function isResourceStarted(resourceName)
    local state = GetResourceState(resourceName)
    return state == "started"
end

---@param permission string
---@param src number
---@return boolean
local function hasPermissionGate(permission, src)
    local checkedPermission = trimString(permission)
    if checkedPermission == "" then
        checkedPermission = DEFAULT_PERMISSION
    end

    if Permissions and Permissions.normalize_permission then
        checkedPermission = Permissions.normalize_permission(checkedPermission)
    end

    if Permissions and Permissions.has_permission_gate then
        return Permissions.has_permission_gate(src, checkedPermission)
    end

    if Permissions and Permissions.has_permission then
        return Permissions.has_permission(src, checkedPermission)
    end

    return false
end

---@param page table
---@return table
local function clonePage(page)
    return {
        id = page.id,
        label = page.label,
        icon = page.icon,
        permission = page.permission,
        order = page.order,
        route = page.route,
        ui = page.ui,
        url = page.url,
        resource = page.resource,
        ownerResource = page.ownerResource
    }
end

---@param pages table[]
---@return table[]
local function sortPages(pages)
    table.sort(pages, function(a, b)
        if (a.order or DEFAULT_ORDER) == (b.order or DEFAULT_ORDER) then
            return tostring(a.label or ""):lower() < tostring(b.label or ""):lower()
        end
        return (a.order or DEFAULT_ORDER) < (b.order or DEFAULT_ORDER)
    end)
    return pages
end

---@param ownerResource string
---@param pageId string
local function indexPageOwner(ownerResource, pageId)
    pagesByOwnerResource[ownerResource] = pagesByOwnerResource[ownerResource] or {}
    pagesByOwnerResource[ownerResource][pageId] = true
end

---@param ownerResource string
---@param pageId string
local function deindexPageOwner(ownerResource, pageId)
    local ownerPages = pagesByOwnerResource[ownerResource]
    if not ownerPages then
        return
    end

    ownerPages[pageId] = nil
    if next(ownerPages) == nil then
        pagesByOwnerResource[ownerResource] = nil
    end
end

local function broadcastRefresh()
    TriggerClientEvent("peleg-admin:client:refreshCustomPages", -1)
end

---@param pageDef table
---@param invokingResource string|nil
---@return boolean, string|nil, table|nil
local function normalizePage(pageDef, invokingResource)
    if type(pageDef) ~= "table" then
        return false, "pageDef must be a table", nil
    end

    local id = trimString(pageDef.id):lower()
    if id == "" then
        return false, "pageDef.id is required", nil
    end

    if not id:match("^[a-z0-9][a-z0-9%-_]*$") then
        return false, "pageDef.id must be route-safe (a-z, 0-9, -, _)", nil
    end

    local label = trimString(pageDef.label)
    if label == "" then
        return false, "pageDef.label is required", nil
    end

    local ownerResource = trimString(invokingResource)
    local explicitResource = trimString(pageDef.resource)
    local resource = explicitResource ~= "" and explicitResource or ownerResource

    if resource == "" then
        return false, "Unable to detect registering resource", nil
    end
    if not resource:match("^[%w_%-]+$") then
        return false, "Invalid UI resource name", nil
    end

    if not isResourceStarted(resource) then
        return false, ("Resource '%s' is not started"):format(resource), nil
    end

    local ui = trimString(pageDef.ui)
    if ui == "" then
        return false, "pageDef.ui is required", nil
    end

    if not ui:match("^[%w_./%-]+$") or ui:sub(1, 1) == "/" or ui:sub(-1) == "/" or ui:find("//", 1, true) then
        return false, "pageDef.ui must be a relative file path", nil
    end
    for segment in ui:gmatch("[^/]+") do
        if segment == "." or segment == ".." then
            return false, "pageDef.ui must stay inside the resource", nil
        end
    end

    local fileContents = LoadResourceFile(resource, ui)
    if type(fileContents) ~= "string" then
        return false, ("UI file '%s' was not found in resource '%s'"):format(ui, resource), nil
    end

    local permission = trimString(pageDef.permission)
    if permission == "" then
        permission = DEFAULT_PERMISSION
    end

    local icon = trimString(pageDef.icon)
    if icon == "" then
        icon = DEFAULT_ICON
    end

    local order = toNumber(pageDef.order)
    local route = "/custom/" .. id
    local url = ("https://cfx-nui-%s/%s"):format(resource, ui)

    local normalized = {
        id = id,
        label = label,
        icon = icon,
        permission = permission,
        order = order,
        route = route,
        ui = ui,
        url = url,
        resource = resource,
        ownerResource = ownerResource ~= "" and ownerResource or resource
    }

    return true, nil, normalized
end

---@param pageDef table
---@param invokingResource string|nil
---@return boolean, string|nil
local function registerCustomPage(pageDef, invokingResource)
    local ok, err, normalized = normalizePage(pageDef, invokingResource)
    if not ok then
        return false, err
    end

    local existing = pageRegistry[normalized.id]
    if existing and existing.ownerResource ~= normalized.ownerResource then
        return false, ("Page id '%s' is already registered by '%s'"):format(normalized.id, existing.ownerResource)
    end

    if existing then
        deindexPageOwner(existing.ownerResource, existing.id)
    end

    pageRegistry[normalized.id] = normalized
    indexPageOwner(normalized.ownerResource, normalized.id)
    broadcastRefresh()

    return true, nil
end

---@param pageId string
---@param invokingResource string|nil
---@return boolean, string|nil
local function unregisterCustomPage(pageId, invokingResource)
    local id = trimString(pageId):lower()
    if id == "" then
        return false, "pageId is required"
    end

    local existing = pageRegistry[id]
    if not existing then
        return false, ("Page id '%s' is not registered"):format(id)
    end

    local owner = trimString(invokingResource)
    if owner ~= "" and existing.ownerResource ~= owner then
        return false, ("Page '%s' is owned by '%s'"):format(id, existing.ownerResource)
    end

    pageRegistry[id] = nil
    deindexPageOwner(existing.ownerResource, id)
    broadcastRefresh()

    return true, nil
end

---@param src number
---@return table[]
local function getCustomPagesForPlayer(src)
    local pages = {}
    for _, page in pairs(pageRegistry) do
        if hasPermissionGate(page.permission or DEFAULT_PERMISSION, src) then
            pages[#pages + 1] = clonePage(page)
        end
    end

    return sortPages(pages)
end

---@return table[]
local function listAllCustomPages()
    local pages = {}
    for _, page in pairs(pageRegistry) do
        pages[#pages + 1] = clonePage(page)
    end
    return sortPages(pages)
end

Callbacks.RegisterServerCallback("peleg-admin:getCustomPages", function(source, cb)
    cb(getCustomPagesForPlayer(source))
end)

AddEventHandler("onResourceStop", function(stoppedResource)
    if stoppedResource == RESOURCE_NAME then
        return
    end

    local ownerPages = pagesByOwnerResource[stoppedResource]
    if not ownerPages then
        return
    end

    local removedAny = false
    for pageId, _ in pairs(ownerPages) do
        local existing = pageRegistry[pageId]
        if existing and existing.ownerResource == stoppedResource then
            pageRegistry[pageId] = nil
            removedAny = true
        end
    end

    pagesByOwnerResource[stoppedResource] = nil

    if removedAny then
        broadcastRefresh()
    end
end)

exports("ApiRegisterCustomPage", function(pageDef)
    local invokingResource = GetInvokingResource()
    return registerCustomPage(pageDef, invokingResource)
end)

exports("ApiUnregisterCustomPage", function(pageId)
    local invokingResource = GetInvokingResource()
    return unregisterCustomPage(pageId, invokingResource)
end)

exports("ApiGetCustomPages", function(playerId)
    local src = tonumber(playerId)
    if not src then
        return {}
    end
    return getCustomPagesForPlayer(src)
end)

exports("ApiListCustomPages", function()
    return listAllCustomPages()
end)
