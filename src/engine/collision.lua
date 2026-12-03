local clamp = require("engine.mathx").clamp
local Space = {}
Space.__index = Space

function Space.new(map)
    local size = 128
    local self = setmetatable({ map = map, cells = {}, size = size, stride = math.floor(map.right/size)+2 }, Space)
    for _, b in ipairs(map.buildings) do
        if b.rails then
            self.rails = self.rails or {}
            self.rails[#self.rails+1] = b
        end
        local x1, y1 = self:cell(b.x, b.y)
        local x2, y2 = self:cell(b.x + b.w, b.y + b.d)
        for cy = y1, y2 do
            for cx = x1, x2 do
                local index = cy*self.stride + cx
                local cell = self.cells[index] or {}
                self.cells[index] = cell
                cell[#cell+1] = b
            end
        end
    end
    return self
end

function Space:cell(x, y)
    return math.floor(x / self.size), math.floor(y / self.size)
end

function Space:floor(x, y, radius, ceiling)
    local x1, y1 = self:cell(x-radius, y-radius)
    local x2, y2 = self:cell(x+radius, y+radius)
    local highest, cover = 0, nil
    for cy = y1, y2 do
        for cx = x1, x2 do
            local cell = self.cells[cy*self.stride + cx]
            if cell then
                for i = 1, #cell do
                    local b = cell[i]
                    if b.h > highest and x+radius > b.x and x-radius < b.x+b.w
                        and y+radius > b.y and y-radius < b.y+b.d then
                        highest, cover = b.h, b
                    end
                end
            end
        end
    end
    -- The footprint lets scenery scoring distinguish structures with the same height.
    return math.min(highest, ceiling or highest), cover
end

function Space:blocked(x, y, z, radius)
    if self:floor(x, y, radius) > z then return true end
    if not self.rails then return false end
    for _, gap in ipairs(self.rails) do
        if z < gap.rails[#gap.rails]+5 and x+radius > gap.x and x-radius < gap.x+gap.w
            and y+radius > gap.y and y-radius < gap.y+gap.d then
            if z <= 0 or y-radius < gap.y+3 or y+radius > gap.y+gap.d-3 then
                return true
            end
            for _, height in ipairs(gap.rails) do
                if z < height+3 and z+4 > height then return true end
            end
        end
    end
    return false
end

function Space:flightClearance(ax, ay, bx, by, padding)
    local left, right = math.min(ax, bx)-padding, math.max(ax, bx)+padding
    local top, bottom = math.min(ay, by)-padding, math.max(ay, by)+padding
    local x1, y1 = self:cell(left, top)
    local x2, y2 = self:cell(right, bottom)
    local height = 0
    for cy = y1, y2 do
        for cx = x1, x2 do
            local cell = self.cells[cy*self.stride + cx]
            if cell then
                for _, b in ipairs(cell) do
                    if left < b.x+b.w and right > b.x and top < b.y+b.d and bottom > b.y then
                        height = math.max(height, b.h, b.rails and b.rails[#b.rails]+5 or 0)
                    end
                end
            end
        end
    end
    return height
end

function Space:move(x, y, dx, dy, z, radius)
    local m = self.map
    local nx = clamp(x + dx, m.left+radius, m.right-radius)
    local ny = clamp(y + dy, m.top+radius, m.bottom-radius)
    local hitX = self:blocked(nx, y, z, radius)
    if hitX then nx = x end
    local hitY = self:blocked(nx, ny, z, radius)
    if hitY then ny = y end
    return nx, ny, hitX, hitY
end

return Space
