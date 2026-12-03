local cfg = require("config")
local clamp = require("engine.mathx").clamp
local Camera = {}
Camera.__index = Camera

local shopFootZoom = 0.91
local function shopCameraY(y) return y - clamp((y-192)*0.9, 0, 78) end

local function shopView(room, x, y, zoom)
    local halfWidth = 240/zoom-22
    local top = room.top+160/zoom-19
    return clamp(x, room.left+halfWidth, room.right-halfWidth), math.max(top, shopCameraY(y))
end

local function frameRoomX(room, x)
    local halfWidth = math.min(240/shopFootZoom, (room.right-room.left)/2)
    return clamp(x, room.left+halfWidth, room.right-halfWidth)
end

local function loungeView(room, x, y)
    return frameRoomX(room, x), clamp(y, room.top+90, room.entry[2]-68)
end

local function showroomView(room, x, y)
    return frameRoomX(room, x), math.min(y, room.bottom-118)
end

function Camera.new(x, y, room)
    if room then
        local shop = room.door == "shop" and room
        local lounge = room.door == "beerGoggles" and room
        local showroom = (room.door == "djxHq" or room.door == "mavixBroker") and room
        if shop then x, y = shopView(shop, x, y, shopFootZoom) end
        if lounge then x, y = loungeView(lounge, x, y) end
        if showroom then x, y = showroomView(showroom, x, y) end
        return setmetatable({ x = x, y = y, zoom = shopFootZoom, scale = 91,
            shop = shop, lounge = lounge, showroom = showroom }, Camera)
    end
    return setmetatable({ x = x, y = y, zoom = 1, scale = 100 }, Camera)
end

function Camera:follow(entity, mode, inside, dt, wide)
    local velocity = math.sqrt(entity.vx*entity.vx + entity.vy*entity.vy)
    local goal = cfg.zoom[mode]
    if mode == "drone" or mode == "rcPlane" then
        goal = (inside and cfg.zoom.indoor or goal)
            - math.min(0.11, velocity/1500 + entity.z/2100)
    elseif inside then
        goal = shopFootZoom
    end
    if wide then goal = goal - 0.12 end
    local t = math.min(1, dt*5.2)
    local lead = inside and 0.08 or 0.16
    local x, y = entity.x+entity.vx*lead, entity.y+entity.vy*lead
    if self.shop and mode ~= "drone" then x, y = shopView(self.shop, x, y, shopFootZoom) end
    if self.lounge then x, y = loungeView(self.lounge, x, y) end
    if self.showroom then x, y = showroomView(self.showroom, x, y) end
    self.x = self.x + (x-self.x)*t
    self.y = self.y + (y - self.y)*t
    -- Keep wide and high-speed views within the radio's floor tile cache.
    local nextZoom = mode == "foot" and goal or self.zoom+(goal-self.zoom)*t
    self.zoom = clamp(nextZoom, 0.85, 1.12)
    self.scale = math.floor(self.zoom*100 + 0.5)
end

function Camera:point(x, y, h)
    local f = (self.scale/100) * (1 + (h or 0)*0.0018)
    return 240 + (x-self.x)*f, 160 + (y-self.y)*f
end

function Camera:raisedPoint(x, y, z)
    local sx, sy = self:point(x, y, z)
    return sx, sy - z*0.0075*self.scale
end

return Camera
