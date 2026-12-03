local Surface = {}
Surface.__index = Surface

local min, max = math.min, math.max

function Surface.new(map)
    local self = setmetatable({ strips = {} }, Surface)
    local function add(left, top, right, bottom)
        if left < right and top < bottom then
            self.strips[#self.strips+1] = { left, top, right, bottom, vertical = bottom-top > right-left }
        end
    end
    for _, road in ipairs(map.roads.vertical) do
        local x, width, top, bottom, walkEnd = table.unpack(road)
        local left = x-width//2
        local right = left+width
        add(left-35, top, right+35, walkEnd)
        add(left, walkEnd, right, bottom)
    end
    for _, road in ipairs(map.roads.horizontal) do
        local y, width, left, right, walkEnd = table.unpack(road)
        local top = y-width//2
        local bottom = top+width
        add(left, top-35, walkEnd, bottom+35)
        add(walkEnd, top, right, bottom)
    end
    for _, deck in ipairs({ map.outer.bridge, map.outer.southBridge }) do
        local x, y, w, h = table.unpack(deck)
        add(x-24, y+14, x+w+24, y+h-14)
    end
    if map.shoreRoad then
        local start, center, finish, width = table.unpack(map.shoreRoad)
        add(start, center-width/2, finish, center+width/2)
    end
    for _, walk in ipairs(map.walkways or {}) do
        add(walk[1], walk[2], walk[1]+walk[3], walk[2]+walk[4])
    end
    return self
end

function Surface.on(strip, x, y)
    return strip[1] <= x and x <= strip[3] and strip[2] <= y and y <= strip[4]
end

function Surface:contains(x, y)
    for _, strip in ipairs(self.strips) do
        if Surface.on(strip, x, y) then return true end
    end
    return false
end

local function limit(strips, primary, cross, start, fixed, goal)
    local direction = goal > start and 1 or -1
    while start ~= goal do
        local endOfPaving = start
        for _, strip in ipairs(strips) do
            if strip[cross] <= fixed and fixed <= strip[cross+2] and strip[primary] <= start and start <= strip[primary+2] then
                if direction == 1 then
                    if goal <= strip[primary+2] then return goal end
                    endOfPaving = max(endOfPaving, strip[primary+2])
                else
                    if goal >= strip[primary] then return goal end
                    endOfPaving = min(endOfPaving, strip[primary])
                end
            end
        end
        if (goal-endOfPaving)*direction <= 0 then return goal end
        if endOfPaving == start then return start end
        start = endOfPaving
    end
    return goal
end

function Surface:move(x, y, nx, ny)
    nx = limit(self.strips, 1, 2, x, y, nx)
    ny = limit(self.strips, 2, 1, y, nx, ny)
    return nx, ny
end

return Surface
