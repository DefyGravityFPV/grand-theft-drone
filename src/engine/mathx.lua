local M = {}

function M.clamp(x, lo, hi)
    return math.max(lo, math.min(x, hi))
end

function M.approach(x, target, step)
    return x + M.clamp(target - x, -step, step)
end

function M.distance2(x, y, a, b)
    return (x - a)^2 + (y - b)^2
end

-- Relative sweep against a moving circle. Existing contacts can be exited freely.
function M.circleContact(x, y, nextX, nextY, radius, occupied)
    local dx, dy = nextX-x, nextY-y
    local speed2 = dx*dx+dy*dy
    local approach = x*dx+y*dy
    local gap = x*x+y*y-radius*radius
    if gap <= 0 then return (occupied or approach < 0) and 0 or nil end
    if approach >= 0 or speed2 < 0.0001 then return end
    local discriminant = approach*approach-speed2*gap
    if discriminant < 0 then return end
    local time = (-approach-math.sqrt(discriminant))/speed2
    if time <= 1 then return time end
end

function M.axes(x, y)
    local d = math.sqrt(x*x + y*y)
    if d > 1 then return x / d, y / d end
    return x, y
end

function M.facing(x, y)
    if math.abs(x) > math.abs(y) then return x > 0 and "e" or "w" end
    return y > 0 and "s" or "n"
end

function M.random(seed)
    return function(n)
        -- Schrage's method keeps the intermediate values in signed 32-bit range.
        seed = 48271*(seed % 44488) - 3399*math.floor(seed / 44488)
        if seed <= 0 then seed = seed + 2147483647 end
        return seed % n + 1
    end
end

return M
