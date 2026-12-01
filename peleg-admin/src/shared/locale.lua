Locale = Locale or {}

Locale._default = 'en'
Locale._current = Locale._current or Locale._default
Locale._isConfigured = false
Locale._languages = Locale._languages or {}

---@param value string
---@return string
local function normalizeCode(value)
    local code = tostring(value or ''):lower()
    code = code:gsub('%s+', '')
    return code
end

---@param translations table
---@return table
local function shallowCopy(translations)
    local copy = {}
    for key, value in pairs(translations or {}) do
        copy[key] = value
    end
    return copy
end

---@param input string
---@param vars table|nil
---@return string
local function interpolate(input, vars)
    if type(input) ~= 'string' or type(vars) ~= 'table' then
        return input
    end

    return (input:gsub('{(.-)}', function(name)
        local value = vars[name]
        if value == nil then
            return '{' .. name .. '}'
        end
        return tostring(value)
    end))
end

---@param language string
---@param translations table
---@return boolean
function Locale.Register(language, translations)
    local code = normalizeCode(language)
    if code == '' or type(translations) ~= 'table' then
        return false
    end

    Locale._languages[code] = shallowCopy(translations)
    return true
end

---@return string[]
function Locale.GetAvailableLocales()
    local available = {}
    for code in pairs(Locale._languages) do
        available[#available + 1] = code
    end
    table.sort(available)
    return available
end

---@return string
function Locale.GetCurrent()
    return Locale._current
end

---@param language string
---@return boolean
function Locale.SetCurrent(language)
    local code = normalizeCode(language)
    if code == '' or not Locale._languages[code] then
        return false
    end

    Locale._current = code
    return true
end

---@return boolean
function Locale.ApplyConfig()
    if type(Config) ~= 'table' then
        Locale._isConfigured = true
        return Locale.SetCurrent(Locale._default)
    end

    local requested = normalizeCode(Config.Locale or Locale._default)
    if requested == '' then
        requested = Locale._default
    end

    if not Locale.SetCurrent(requested) then
        Locale.SetCurrent(Locale._default)
    end

    Config.Locale = Locale._current
    Locale._isConfigured = true
    return true
end

---@param key string
---@param vars table|nil
---@param language string|nil
---@return string
function Locale.Translate(key, vars, language)
    local lookupKey = tostring(key or '')
    if lookupKey == '' then
        return ''
    end

    local selectedLanguage = normalizeCode(language or Locale._current)
    if selectedLanguage == '' then
        selectedLanguage = Locale._default
    end

    local selectedTable = Locale._languages[selectedLanguage] or {}
    local defaultTable = Locale._languages[Locale._default] or {}
    local resolved = selectedTable[lookupKey] or defaultTable[lookupKey] or lookupKey

    return interpolate(resolved, vars)
end

---@param language string|nil
---@return table
function Locale.GetUiTranslations(language)
    local selectedLanguage = normalizeCode(language or Locale._current)
    if selectedLanguage == '' then
        selectedLanguage = Locale._default
    end

    local merged = {}
    local defaultTable = Locale._languages[Locale._default] or {}
    local selectedTable = Locale._languages[selectedLanguage] or {}

    for key, value in pairs(defaultTable) do
        merged[key] = value
    end

    for key, value in pairs(selectedTable) do
        merged[key] = value
    end

    return merged
end

function _L(key, vars, language)
    return Locale.Translate(key, vars, language)
end
