local Signals = {}
local stick = { "LEFT", "UP", "DOWN", "RIGHT" }
local dpad = { "D-PAD L", "D-PAD U", "D-PAD D", "D-PAD R" }
local keys = { "J", "I", "K", "L" }
local unavailable = { "--", "--", "--", "--", downOnly = true }

local function sampleSwitches(state, levels)
    if state.switchLevels ~= levels then
        state.switchLevels, state.switchReady = levels, {}
    end
    if not levels then return end
    local armed, lane = state.switchReady, nil
    for i = 1, 4 do
        local level = levels[i]
        if type(level) ~= "number" then armed[i] = nil
        elseif level <= -0.55 then armed[i] = true
        elseif level >= 0.55 then
            if armed[i] then lane = lane == nil and i or false end
            armed[i] = false
        end
    end
    return lane or nil
end

local function radioLabels(state, names, levels)
    names = names or unavailable
    if state.switchNames ~= names then
        if state.labels then state.labels.positions = nil end
        state.switchNames = names
        state.labels = { names[1], names[2], names[3], names[4], downOnly = true }
    end
    local known = levels and type(levels[1]) == "number" and type(levels[2]) == "number"
        and type(levels[3]) == "number" and type(levels[4]) == "number"
    state.labels.positions = known and levels or nil
    return state.labels
end

local function samplePad(state, x, y)
    if x == 0 and y == 0 then state.padReady = true; return end
    local armed = state.padReady
    state.padReady = false
    if not armed or x ~= 0 and y ~= 0 then return end
    if x < 0 then return 1 end
    if x > 0 then return 4 end
    return y < 0 and 2 or 3
end

local function signalAxis(value, dead)
    if type(value) ~= "number" then return end
    if math.abs(value) <= dead then return 0 end
    return math.max(-1, math.min(1, value))
end

function Signals.sample(raw, dead, state, device, x, y, switchLevels, switchLabels)
    if state.device ~= device then
        if state.device == "radio" and state.labels then state.labels.positions = nil end
        state.device, state.labels = device, nil
        state.padReady, state.auxX, state.auxY = nil, nil, nil
        state.switchLevels, state.switchReady, state.switchNames = nil, nil, nil
    end
    if device == "radio" then
        local lane = sampleSwitches(state, switchLevels)
        return nil, nil, lane, radioLabels(state, switchLabels, switchLevels)
    end
    local lane, mode
    local key = raw.arcadeLane
    local pad = device == "gamepad" and samplePad(state, raw.dpadX or 0, raw.dpadY or 0)
    if key and key >= 1 and key <= 4 then lane, mode = key, keys
    elseif pad then lane, mode = pad, dpad end

    x, y = signalAxis(x, dead or 0), signalAxis(y, dead or 0)
    local axisX = x and math.abs(x)
    local axisY = y and math.abs(y)
    local nudgeX = state.auxX and axisX and axisX >= 0.65 and (not axisY or axisX > axisY+0.11)
    local nudgeY = state.auxY and axisY and axisY >= 0.65 and (not axisX or axisY > axisX+0.11)
    state.auxX = axisX and (axisX <= 0.26 or axisX < 0.65 and state.auxX)
    state.auxY = axisY and (axisY <= 0.26 or axisY < 0.65 and state.auxY)
    if not mode and (nudgeX or nudgeY) then mode = stick end
    state.labels = mode or state.labels
    return x, y, lane, state.labels or (device == "gamepad" and dpad or keys)
end

return Signals
