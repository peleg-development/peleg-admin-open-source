local activeFramework = Bridge and Bridge.GetActiveFrameworkName and Bridge.GetActiveFrameworkName() or (Config and Config.Framework) or ''
if activeFramework ~= 'vrp' then
    return
end

if not IsDuplicityVersion() then
    return
end

local VRP_RESOURCE = "vrp"

local initState = rawget(_G, "PelegVrpInitState")
if type(initState) ~= "table" then
    initState = {
        attempted = false,
        loadedUtils = false,
        ready = false,
        lastError = nil
    }
    _G.PelegVrpInitState = initState
end

local function vrpResourceReady()
    local state = GetResourceState(VRP_RESOURCE)
    return state == "started" or state == "starting"
end

local function loadVrpUtils()
    if initState.loadedUtils or type(module) == "function" then
        initState.loadedUtils = true
        return true
    end

    local chunk = LoadResourceFile(VRP_RESOURCE, "lib/utils.lua")
    if type(chunk) ~= "string" or chunk == "" then
        initState.lastError = "missing vrp lib/utils.lua"
        return false
    end

    local loader, loadErr = load(chunk, ("@@%s/lib/utils.lua"):format(VRP_RESOURCE))
    if not loader then
        initState.lastError = tostring(loadErr or "failed to compile vrp utils")
        return false
    end

    local ok, runtimeErr = pcall(loader)
    if not ok then
        initState.lastError = tostring(runtimeErr or "failed to execute vrp utils")
        return false
    end

    initState.loadedUtils = true
    return true
end

function PelegEnsureVrp(forceReload)
    if type(vRP) == "table" and type(vRP.getUserId) == "function" then
        initState.ready = true
        return true
    end

    if not vrpResourceReady() then
        initState.ready = false
        initState.lastError = "vrp resource not started"
        return false
    end

    if initState.attempted and not forceReload and initState.ready then
        return true
    end

    initState.attempted = true

    if not loadVrpUtils() then
        initState.ready = false
        return false
    end

    local okProxy, ProxyLib = pcall(module, VRP_RESOURCE, "lib/Proxy")
    if not okProxy or type(ProxyLib) ~= "table" or type(ProxyLib.getInterface) ~= "function" then
        initState.ready = false
        initState.lastError = "failed to load vrp proxy"
        return false
    end

    local okTunnel, TunnelLib = pcall(module, VRP_RESOURCE, "lib/Tunnel")
    if okTunnel and type(TunnelLib) == "table" then
        _G.Tunnel = TunnelLib
    end

    local okInterface, interface = pcall(ProxyLib.getInterface, "vRP")
    if not okInterface or type(interface) ~= "table" then
        initState.ready = false
        initState.lastError = "failed to get vRP interface"
        return false
    end

    _G.Proxy = ProxyLib
    _G.vRP = interface
    initState.ready = type(interface.getUserId) == "function"
    if not initState.ready then
        initState.lastError = "vRP interface missing getUserId"
    else
        initState.lastError = nil
    end

    return initState.ready
end

CreateThread(function()
    Wait(0)
    local ok = pcall(PelegEnsureVrp, false)
    if not ok then
        initState.ready = false
    end
end)
