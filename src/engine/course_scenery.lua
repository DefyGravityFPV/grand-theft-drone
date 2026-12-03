local Scenery = {}

local function rock(p, x, y, w, h)
    p.tri(x, y+h*0.66, x+w*0.17, y+h*0.28, x+w*0.55, y, 0x8d8c75)
    p.tri(x+w*0.17, y+h*0.28, x+w*0.55, y, x+w*0.83, y+h*0.15, 0xa8a28a)
    p.tri(x, y+h*0.66, x+w*0.17, y+h*0.28, x+w*0.51, y+h*0.47, 0x7c8070)
    p.tri(x+w*0.17, y+h*0.28, x+w*0.83, y+h*0.15, x+w*0.51, y+h*0.47, 0x959080)
    p.tri(x+w*0.51, y+h*0.47, x+w*0.83, y+h*0.15, x+w, y+h*0.63, 0x747a73)
    p.tri(x, y+h*0.66, x+w*0.51, y+h*0.47, x+w*0.63, y+h, 0x666d68)
    p.tri(x+w*0.51, y+h*0.47, x+w, y+h*0.63, x+w*0.63, y+h, 0x545f5e)
    p.tri(x, y+h*0.66, x+w*0.63, y+h, x+w*0.22, y+h*0.94, 0x575f5b)
    p.line(x+w*0.33, y+h*0.28, x+w*0.51, y+h*0.4, 0xb6ac87)
end

local function timber(p, x, y, w, h)
    local rows = 4
    local depth = h/rows
    for i = 0, rows-1 do
        local left, top = x+(i%2)*3, y+i*depth
        p.fill(left, top, w-3, depth-1, 0x765943)
        p.fill(left+3, top+2, w-12, 2, 0xa4865a)
        p.fill(left+w-13, top+1, 9, depth-3, 0xb89260)
        p.fill(left+w-10, top+4, 3, depth-8, 0x9a7352)
        p.line(left+5, top+depth-3, left+w*0.58, top+depth-4, 0x513f38)
    end
end

local function cedar(p, x, y, w, h)
    local middle = x+w/2
    p.fill(middle-3, y+h*0.72, 7, h*0.28, 0x715446)
    for i = 0, 2 do
        local half, top = (3+i)*w/10, y+i*h*0.17
        local edge = top+h*0.49
        p.tri(middle, top, middle+half, edge, middle-half, edge, 0x273f38)
        p.tri(middle, top, middle, edge-2, middle-half+2, edge-2, 0x57755d)
        p.tri(middle, top+2, middle+half*0.83, edge-5, middle, edge-2, 0x3a5948)
    end
end

local function hay(p, x, y, w, h)
    p.fill(x, y+4, w, h-4, 0x8d764a)
    local rows = math.max(1, math.floor(h/29))
    local depth = h/rows
    for row = 0, rows-1 do
        local top = y+row*depth
        p.fill(x+2, top+1, w-4, depth-5, row%2 == 0 and 0xccaa68 or 0xbd9a5d)
        p.line(x+6, top+2, x+w-5, top+2, 0xe5c27c)
        for along = 15+row%2*11, w-8, 36 do
            p.line(x+along, top+5, x+along+2, top+depth-3, 0x776746)
            p.line(x+along+6, top+depth*0.53, x+along+11, top+depth*0.46, 0xe8c884)
        end
    end
end

local function barrier(p, x, y, w, h)
    p.fill(x, y+5, w, h-5, 0x78444a)
    p.fill(x+2, y, w-4, h-6, 0xb7555d)
    for along = 6, w-11, 15 do
        p.tri(x+along, y+2, x+along+5, y+2, x+along+9, y+h-9, 0xe6ac97)
        p.tri(x+along, y+2, x+along+9, y+h-9, x+along+4, y+h-9, 0xe6ac97)
    end
end

local freightColors = { steel = { 0x536e73, 0x7c9b9d }, tan = { 0x866d51, 0xb39872 },
    red = { 0x8b5558, 0xc38b87 }, blue = { 0x526778, 0x798f9c } }

local function container(p, x, y, w, h, obstacle)
    local material = freightColors[obstacle.style] or freightColors.steel
    p.shade(x+4, y+2, w+3, h+2, 0x29303b, 58)
    p.fill(x, y+1, w, h-2, 0x3c424c)
    p.fill(x+2, y, w-4, h-5, material[1])
    p.fill(x+2, y, w-4, 2, material[2])
    for rib = 7, w-5, 6 do p.line(x+rib, y+3, x+rib, y+h-7, material[2]) end
end

local function basin(p, x, y, w, h, color)
    local corner = math.min(w, h)*0.17
    p.fill(x+corner, y, w-2*corner, h, color)
    p.fill(x, y+corner, w, h-2*corner, color)
    p.tri(x, y+corner, x+corner, y, x+corner, y+corner, color)
    p.tri(x+w, y+corner, x+w-corner, y, x+w-corner, y+corner, color)
    p.tri(x, y+h-corner, x+corner, y+h, x+corner, y+h-corner, color)
    p.tri(x+w, y+h-corner, x+w-corner, y+h, x+w-corner, y+h-corner, color)
end

local function fountain(p, x, y, w, h, object, scale)
    local stone = object.style == "tan" and 0xd5b094 or 0xa7b9b8
    basin(p, x, y+3*scale, w, h, 0x444e58)
    basin(p, x, y, w, h-3*scale, stone)
    basin(p, x+3*scale, y+3*scale, w-6*scale, h-10*scale, 0x264e67)
    local center = x+w/2
    p.line(x+w*0.19, y+h*0.55, x+w*0.40, y+h*0.55, 0x56b9be)
    p.line(x+w*0.2, y+h*0.73, x+w*0.68, y+h*0.73, 0x4d8eab)
    p.line(x+w*0.61, y+h*0.43, x+w*0.79, y+h*0.43, 0x72c7cb)
    local top, foot = y+h*0.10, y+h*0.57
    p.fill(center-2*scale, foot-3*scale, 5*scale, 4*scale, stone)
    p.line(center, foot, center, top, 0xd1efed)
    p.line(center, top, center-w*0.14, foot-1, 0x99d9dd)
    p.line(center, top, center+w*0.14, foot+1, 0x99d9dd)
end

local function sculpture(p, x, y, w, h, object, scale)
    local center, foot = x+w/2, y+h*0.58
    basin(p, x, y+h*0.14, w, h*0.78, 0x58666a)
    basin(p, x+2*scale, y+h*0.12, w-4*scale, h*0.66, 0xa2a4a0)
    p.fill(center-3*scale, foot-11*scale, 6*scale, 13*scale, 0x555a58)
    local hub = foot-object.h*scale*0.57
    p.tri(center-2*scale, hub+2*scale, x+3*scale, hub-8*scale, x+9*scale, hub-12*scale, 0xe2bb80)
    p.tri(center, hub, x+w-3*scale, hub+5*scale, x+w-9*scale, hub+10*scale, 0x916548)
    p.tri(center, hub, center+5*scale, hub-13*scale, center+9*scale, hub-12*scale, 0xb98b58)
    p.fill(center-3*scale, hub-3*scale, 6*scale, 6*scale, 0xeece94)
    p.line(center, hub+3*scale, center, foot-3*scale, 0xb1b2a5)
end

local shapes = { rock = rock, cedar = cedar, timber = timber, hay = hay, barrier = barrier,
    container = container, fountain = fountain, sculpture = sculpture }

local function fenceGap(p, c, b)
    local x, north, south = b.x+b.w/2, b.y, b.y+b.d
    local z = c.scale/100
    local postTop = b.rails[#b.rails]+5
    for _, height in ipairs(b.rails) do
        local u, v = c:raisedPoint(x, north, height)
        local s, t = c:raisedPoint(x, south, height)
        p.line(u+2*z, v+1*z, s+2*z, t+1*z, 0x352c26, 4)
        p.line(u, v, s, t, 0x604c3e, 3)
    end
    for _, y in ipairs({ north, south }) do
        local u, v = c:point(x, y)
        local s, t = c:raisedPoint(x, y, postTop)
        p.line(u, v, s, t, 0x4c4137, 5)
        p.fill(s-2*z, t-2*z, 6*z, 4*z, 0x8c7760)
    end

    local postX, postY = c:raisedPoint(x, north, postTop)
    local u, v = c:raisedPoint(x, north, postTop+b.cagePole)
    p.line(postX, postY, u, v, 0x4c4137, 2)
    p.fill(u-8*z, v-13*z, 17*z, 14*z, 0x594a39)
    p.fill(u-6*z, v-11*z, 13*z, 11*z, 0x35413b)
    for offset = -5, 6, 3 do p.fill(u+offset*z, v-11*z, 1, 11*z, 0xc0a071) end
    p.tri(u-10*z, v-12*z, u+z, v-20*z, u+11*z, v-12*z, 0x66746a)
    p.line(u-10*z, v-12*z, u+11*z, v-12*z, 0xa5a690)
end

function Scenery.draw(p, camera, obstacle)
    if obstacle.feature == "fenceGap" then fenceGap(p, camera, obstacle); return true end
    local draw = shapes[obstacle.feature]
    if not draw then return false end
    local ax, ay = camera:point(obstacle.x, obstacle.y)
    local bx, by = camera:point(obstacle.x+obstacle.w, obstacle.y+obstacle.d)
    local w, h = bx-ax, by-ay
    p.shade(ax-4, ay+3, w+8, h+5, 0x263a39, 65)
    draw(p, ax, ay-4, w, h+4, obstacle, camera.scale/100)
    return true
end

return Scenery
