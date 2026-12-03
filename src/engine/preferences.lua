local cfg = require("config")
local Locale = require("engine.locale")
local Preferences = {}
Preferences.__index = Preferences

local filename, backup = "gtd-settings.cfg", "gtd-settings.bak"
local header = "GTD SETTINGS 1\n"
local defaults = {
    dead = 12, neutral = 0, invertZ = 0, wide = 0, fx = 1, sound = 1, haptic = 1, fov = 1,
    density = 2, detail = 2, mapping = 1, launchMapping = 2, mapMapping = 3,
    language = 0, units = 1, music = 1,
}
local ranges = {
    dead = { 5, 30 }, neutral = { -85, 85 }, density = { 0, 2 }, detail = { 0, 2 },
    mapping = { 1, #cfg.radioSwitches }, launchMapping = { 1, #cfg.radioSwitches },
    mapMapping = { 1, #cfg.radioSwitches }, language = { 0, #require("data.languages")-1 },
}
local fields = {}
for name in pairs(defaults) do fields[#fields+1] = name end
table.sort(fields)
Preferences.keys = defaults

function Preferences.apply(state, values)
    values = values or defaults
    for _, name in ipairs(fields) do state[name] = values[name] end
    return state
end

local function encode(values)
    local parts = { header }
    for _, name in ipairs(fields) do
        parts[#parts+1] = name .. "=" .. values[name] .. "\n"
    end
    return table.concat(parts)
end

local function decode(contents)
    if type(contents) ~= "string" or #contents > 512 or string.sub(contents, 1, #header) ~= header then return end
    local values = {}
    for name, number in string.gmatch(string.sub(contents, #header+1), "(%a+)=(-?%d+)\n") do
        if defaults[name] == nil or values[name] ~= nil then return end
        local value, range = tonumber(number), ranges[name]
        if value < (range and range[1] or 0) or value > (range and range[2] or 1) then return end
        values[name] = value
    end
    for _, name in ipairs(fields) do if values[name] == nil then return end end
    if encode(values) == contents then return values end
end

function Preferences.new(storage, slots)
    local primary = storage.read(filename)
    local values = decode(primary)
    if not values then
        primary = nil
        values = decode(storage.read(backup))
    end
    local stored = values ~= nil
    if not stored then
        for _, slot in ipairs(slots) do
            if slot.state and slot.state.legacyPreferences then
                values = Preferences.apply({}, slot.state)
                break
            end
        end
    end
    local radio = not values and storage.radioSettings and storage.radioSettings()
    local inheritedRadio = false
    if radio then
        values = Preferences.apply({})
        local language = Locale.radioLanguage(radio.language)
        if language then values.language = language end
        if type(radio.imperial) == "number" then values.units = radio.imperial == 0 and 0 or 1 end
        inheritedRadio = language ~= nil or type(radio.imperial) == "number"
    end
    return setmetatable({ storage = storage, values = values or Preferences.apply({}),
        primary = primary, stored = stored, inheritedRadio = inheritedRadio }, Preferences)
end

local function verifiedWrite(storage, path, data)
    return storage.write(path, data) and storage.read(path) == data
end

function Preferences:save(state)
    local contents = encode(state)
    if contents == self.primary then return true end
    if self.primary and not verifiedWrite(self.storage, backup, self.primary) then return false end
    if not verifiedWrite(self.storage, filename, contents) then return false end
    Preferences.apply(self.values, state)
    self.primary, self.stored = contents, true
    return true
end

function Preferences:ensureStored()
    return self.stored or self:save(self.values)
end

return Preferences
