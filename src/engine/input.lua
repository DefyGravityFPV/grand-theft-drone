local mathx = require("engine.mathx")
local Input = {}
local groundFullTravel = 0.5

local function switchEnd(value)
    if value > 0.55 then return 1 end
    if value < -0.55 then return -1 end
end

function Input.puzzlePositions(raw)
    local levels = raw.puzzleSwitches
    if not (levels and levels[1] and levels[2] and levels[3] and levels[4]) then return end
    local positions = {}
    for i = 1, 4 do positions[i] = switchEnd(levels[i]) end
    return positions
end

function Input.puzzleEdge(raw, positions)
    local levels = raw.puzzleSwitches
    if not (levels and positions) then return end
    local changed
    for i = 1, 4 do
        local position = levels[i] and switchEnd(levels[i])
        if position and positions[i] ~= position then
            positions[i] = position
            changed = changed and 0 or i
        end
    end
    return changed
end

function Input.axis(value, center, dead)
    value = mathx.clamp(value or 0, -1, 1)
    local span = value >= center and (1 - center) or (1 + center)
    local offset = (value - center) / math.max(0.01, span)
    if math.abs(offset) <= dead then return 0 end
    local amount = (math.abs(offset) - dead) / (1 - dead)
    return offset < 0 and -amount or amount
end

function Input.read(raw, settings, out, mode, autoFlight)
    local gamepad = raw.device == "gamepad" and not raw.digital
    local ground = mode == "foot" or mode == "bike"
    local eitherStick = gamepad and (ground or mode == "drone" and autoFlight)
    -- A spring-centered gamepad uses its physical center even after calibrating a radio.
    local neutral = (raw.digital or gamepad) and 0 or settings.neutral
    local throttle = (mode == "foot" or eitherStick) and 0 or Input.axis(raw.z, neutral, settings.dead)
    local springless = mode ~= "foot" and raw.springless and not raw.digital or false
    if mode ~= out.mode or springless ~= out.springless or neutral ~= out.neutral then
        out.throttleLocked = springless
        out.lastThrottle = nil
    end
    -- A parked throttle must reach or cross neutral before commanding a new mode.
    if out.throttleLocked and (throttle == 0.0 or
        out.lastThrottle and out.lastThrottle*throttle < 0) then
        out.throttleLocked = false
    end
    out.mode, out.springless, out.neutral = mode, springless, neutral
    out.lastThrottle, out.flightSelected = throttle, raw.flightSelected
    if out.throttleLocked then throttle = 0 end
    local car = mode == "rcCar" or mode == "rcCrawler"
    local rcThrottle = car or mode == "rcPlane"
    if gamepad and rcThrottle then throttle = math.max(0, throttle) end

    local x = Input.axis(raw.x, 0, settings.dead)
    local y = Input.axis(raw.y, 0, settings.dead)
    local yaw = Input.axis(raw.yaw, 0, settings.dead)
    if eitherStick then
        local leftY = -Input.axis(raw.z, 0, settings.dead)
        -- Treat each stick as a complete direction so two inputs never add speed or fight each other.
        if yaw*yaw+leftY*leftY > x*x+y*y then x, y = yaw, leftY end
        yaw = 0
    elseif ground then
        x = x+yaw
        if mode == "bike" then y = y-throttle end
    end
    if ground and not raw.digital then
        -- Scale the combined direction after applying each axis's dead zone and calibration.
        local gain = (1-settings.dead)/(groundFullTravel-settings.dead)
        x, y = x*gain, y*gain
    end
    out.x, out.y = mathx.axes(x, y)
    local direction = not gamepad and settings.invertZ and -1 or 1
    out.z = throttle * direction
    out.yaw = yaw
    local position = (raw.z or 0)*direction
    out.throttlePosition = nil
    if gamepad and rcThrottle then
        out.throttlePosition = throttle
    elseif car then
        if raw.digital then position = -y
        elseif springless then position = (position+1)*0.5
        else position = Input.axis(position, 0, settings.dead) end
        out.throttlePosition = mathx.clamp(position, 0, 1)
    elseif mode == "rcPlane" and springless then
        out.throttlePosition = mathx.clamp((position+1)*0.5, 0, 1)
    end
    return out
end

return Input
