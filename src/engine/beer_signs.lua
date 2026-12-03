-- Keep venue lettering in screen space so terrain texture quality and zoom cannot resample it.
local Signage = require("engine.signage")
local cabinets = require("data.arcade")
local Beer = {}

local violet, border, cream, pink, cyan = 0x252139, 0x50364e, 0xffe7ce, 0xf991c7, 0x91ebed

local function plate(p, left, top, w, h, accent)
    if left+w < 0 or left >= 480 or top+h < 0 or top >= 320 then return false end
    p.fill(left+2, top+3, w, h, 0x302337)
    p.fill(left, top, w, h, border)
    p.fill(left+2, top+2, w-4, h-4, violet)
    p.fill(left+4, top+2, w-8, 2, accent)
    return true
end

local function lettering(p, x, y, text, size, ink, maxWidth)
    local width = p.measure(text, size)
    if maxWidth and width > maxWidth then
        size = size == "heading" and "normal" or "tiny"
        width = p.measure(text, size)
        if width > maxWidth and size ~= "tiny" then
            size, width = "tiny", p.measure(text, "tiny")
        end
    end
    x = math.floor(x-width/2+0.5)
    Signage.clippedText(p, x, 480, y, text, size, ink, width)
end

local function goggles(p, x, y)
    p.fill(x+1, y+13, 40, 16, 0x593952)
    p.fill(x+4, y+11, 34, 20, pink)
    p.fill(x, y+16, 42, 10, pink)
    p.fill(x+5, y+14, 32, 14, violet)
    p.fill(x+4, y+17, 34, 8, violet)
    p.fill(x+7, y+16, 11, 10, cyan)
    p.fill(x+24, y+16, 11, 10, cyan)
    p.fill(x+9, y+18, 7, 6, 0x456497)
    p.fill(x+26, y+18, 7, 6, 0x456497)
    p.fill(x+9, y+17, 6, 2, 0xedffff)
    p.fill(x+26, y+17, 6, 2, 0xedffff)
    p.fill(x+3, y+3, 2, 11, cyan)
    p.fill(x, y+2, 5, 2, cyan)
    p.fill(x+37, y+3, 2, 11, cyan)
    p.fill(x+37, y+2, 5, 2, cyan)
    p.fill(x+15, y, 5, 5, 0xff679b)
    p.fill(x+23, y, 5, 5, 0xff679b)
    p.tri(x+14, y+3, x+29, y+3, x+21, y+11, 0xff679b)
end

function Beer.exteriorBounds(leftEdge, rightEdge, front)
    local w, h = 185, 56
    return math.floor((leftEdge+rightEdge-w)/2+0.5), math.floor(front-h-16+0.5), w, h
end

function Beer.exterior(p, leftEdge, rightEdge, front)
    local x, y, w, h = Beer.exteriorBounds(leftEdge, rightEdge, front)
    if not plate(p, x, y, w, h, pink) then return end
    goggles(p, x+14, y+11)
    p.fill(x+63, y+9, 2, 34, 0x784460)
    lettering(p, x+123, y+4, "BEER", "heading", pink, 112)
    lettering(p, x+123, y+26, "GOGGLES", "heading", cream, 112)
    p.fill(x+6, y+h-5, w-12, 2, cyan)
    p.fill(x+20, y+h, 3, 13, 0x574754)
    p.fill(x+w-23, y+h, 3, 13, 0x574754)
end

local function roomLabel(p, camera, x, y, w, text, accent, ink)
    local sx, sy = camera:point(x, y)
    local left, top = math.floor(sx-w/2+0.5), math.floor(sy-11+0.5)
    if plate(p, left, top, w, 22, accent) then
        local label = Signage.localized(p, text, w-8)
        if p.measure(label, "tiny") > w-8 then label = text end
        lettering(p, left+w/2, top+4, label, "normal", ink or cream, w-8)
    end
end

function Beer.interior(p, camera, room)
    local bar = room.counter
    local sx, sy = camera:point(bar[1]-113, bar[2]-116)
    local x, y = math.floor(sx-94+0.5), math.floor(sy-25+0.5)
    if plate(p, x, y, 188, 50, pink) then
        goggles(p, x+13, y+10)
        lettering(p, x+123, y+7, "BEER GOGGLES", "normal", cream, 121)
        lettering(p, x+123, y+26, "CALIFORNIA IPA", "small", pink, 121)
    end
    roomLabel(p, camera, bar[1], bar[2]-46, 94, "TAP LIST", pink)
    roomLabel(p, camera, room.meet[1], room.meet[2]-149, 150, "BACK BOOTH", pink)
    roomLabel(p, camera, room.pool[1]+room.pool[3]/2, room.pool[2]-20, 124, "POOL TABLE", 0x7bd8b9)
    roomLabel(p, camera, room.jukebox[1]+20, room.jukebox[2]-9, 100, "JUKEBOX", cyan)

    local arcadeX, arcadeY = table.unpack(room.arcade)
    roomLabel(p, camera, arcadeX+room.cabinetPitch+32, arcadeY-14, 136, "FPV ARCADE", cyan)
    for i, cabinet in ipairs(cabinets) do
        local cx, cy = camera:point(arcadeX+32+(i-1)*room.cabinetPitch, arcadeY+13)
        local left, top = math.floor(cx-36+0.5), math.floor(cy-13+0.5)
        if plate(p, left, top, 72, 27, cabinet.color) then
            lettering(p, left+36, top+3, cabinet.marquee[1], "small", cream, 66)
            lettering(p, left+36, top+14, cabinet.marquee[2], "small", cabinet.color, 66)
        end
    end
end

function Beer.patio(p, camera, bounds)
    roomLabel(p, camera, bounds[1]+26, bounds[2]+bounds[4]-15, 60, "PATIO", pink)
end

return Beer
