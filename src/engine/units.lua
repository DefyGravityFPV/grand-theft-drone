local Units = {}
local metresPerFoot = 0.3048

function Units.distance(feet, units)
    if units == 0 then return math.floor(feet*metresPerFoot+0.5) .. " m" end
    return math.floor(feet+0.5) .. " ft"
end

function Units.altitude(feet, units)
    if units == 0 then return string.format("%.1f m", feet*metresPerFoot) end
    return math.floor(feet+0.5) .. " ft"
end

function Units.speed(feetPerSecond, units)
    return Units.distance(feetPerSecond, units) .. "/s"
end

function Units.band(low, high, units)
    if units == 0 then
        return string.format("%.1f-%.1f m", low*metresPerFoot, high*metresPerFoot)
    end
    return low .. "-" .. high .. " ft"
end

return Units
