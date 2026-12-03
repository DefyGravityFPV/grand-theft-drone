local Signage = require("engine.signage")

local CommonGround = {}
local function rect(p, x, y, z, a, b, w, h, color)
    p.fill(x+a*z, y+b*z, w*z, h*z, color)
end

local function line(p, x, y, z, a, b, u, v, color)
    p.line(x+a*z, y+b*z, x+u*z, y+v*z, color)
end

local function triangle(p, x, y, z, a, b, u, v, k, l, color)
    p.tri(x+a*z, y+b*z, x+u*z, y+v*z, x+k*z, y+l*z, color)
end

local function octagon(p, x, y, z, a, b, w, h, color)
    rect(p, x, y, z, a+3, b, w-6, h, color)
    rect(p, x, y, z, a, b+3, w, h-6, color)
end

local function fountain(p, x, y, z)
    octagon(p, x, y, z, -23, -12, 46, 25, 0x394d55)
    octagon(p, x, y, z, -21, -12, 42, 21, 0xa0b8aa)
    octagon(p, x, y, z, -17, -9, 34, 15, 0x47828c)
    line(p, x, y, z, -12, 1, 11, 1, 0x80c4bd)
    rect(p, x, y, z, -3, -21, 6, 22, 0xb7e1db)
    line(p, x, y, z, -3, -20, -10, -6, 0x7ec9d0)
    line(p, x, y, z, 2, -20, 9, -6, 0x7ec9d0)
end

local lights = { {-11, -18}, {12, -17}, {-3, -25}, {9, -30}, {-5, -35}, {1, -15} }
local holidayLights = { 0xf7c683, 0xec8d9d, 0xaeedf2 }
local pathSeams = { 18, 57, 139, 178 }

local function present(p, x, y, z, a, b, color)
    rect(p, x, y, z, a, b, 13, 11, color)
    rect(p, x, y, z, a+5, b, 2, 11, 0xffe4b4)
    rect(p, x, y, z, a, b+3, 13, 2, 0xffe4b4)
end

local function christmas(p, x, y, z)
    rect(p, x, y, z, -3, -16, 6, 19, 0x70594f)
    triangle(p, x, y, z, 0, -36, -21, -7, 21, -7, 0x28564a)
    triangle(p, x, y, z, 0, -42, -17, -17, 17, -17, 0x3d7f61)
    triangle(p, x, y, z, 0, -49, -12, -29, 12, -29, 0x519a75)
    local gold = 0xffd895
    rect(p, x, y, z, -1, -54, 3, 8, gold)
    rect(p, x, y, z, -4, -52, 9, 3, gold)
    for i, dot in ipairs(lights) do
        rect(p, x, y, z, dot[1], dot[2], 2, 2, holidayLights[(i-1)%3+1])
    end
    present(p, x, y, z, -24, -1, 0xcf6a7a)
    present(p, x, y, z, 11, 0, 0x66a591)
end

local function starburst(p, x, y, z, a, b, color)
    line(p, x, y, z, a-7, b, a+7, b, color)
    line(p, x, y, z, a, b-7, a, b+7, color)
    line(p, x, y, z, a-4, b-4, a+4, b+4, color)
    line(p, x, y, z, a+4, b-4, a-4, b+4, color)
end

local function newYear(p, x, y, z)
    local silver = 0xaac6d1
    line(p, x, y, z, -12, 6, 0, -42, silver)
    line(p, x, y, z, 12, 6, 0, -42, silver)
    line(p, x, y, z, -8, -10, 8, -10, silver)
    line(p, x, y, z, -6, -19, 6, -19, silver)
    octagon(p, x, y, z, -9, -42, 18, 17, 0xd4ab63)
    octagon(p, x, y, z, -6, -39, 12, 11, 0xffe4a4)
    rect(p, x, y, z, -1, -39, 2, 10, 0xf5bd66)
    starburst(p, x, y, z, -24, -25, 0xdba8e9)
    starburst(p, x, y, z, 24, -35, 0xffdc9b)
end

local function pumpkin(p, x, y, z, a, b)
    octagon(p, x, y, z, a-10, b-7, 20, 16, 0xd7794b)
    octagon(p, x, y, z, a-7, b-7, 14, 14, 0xec9956)
    rect(p, x, y, z, a-1, b-11, 3, 4, 0x62845d)
    triangle(p, x, y, z, a-7, b-1, a-2, b-3, a-2, b+1, 0x5b3d49)
    triangle(p, x, y, z, a+7, b-1, a+2, b-3, a+2, b+1, 0x5b3d49)
    rect(p, x, y, z, a-5, b+3, 10, 2, 0x904744)
end

local function halloween(p, x, y, z)
    local plum = 0x624f75
    rect(p, x, y, z, -9, -36, 18, 33, plum)
    line(p, x, y, z, -9, -37, 9, -37, 0xab80ab)
    rect(p, x, y, z, -5, -32, 10, 3, 0x9b79a1)
    pumpkin(p, x, y, z, 0, -13)
    pumpkin(p, x, y, z, -17, -1)
    pumpkin(p, x, y, z, 18, 0)
end

local function easter(p, x, y, z)
    local pale, pink = 0xe4e3d1, 0xe9a9bb
    octagon(p, x, y, z, -10, -25, 20, 26, pale)
    octagon(p, x, y, z, -9, -34, 18, 16, pale)
    rect(p, x, y, z, -8, -47, 5, 18, pale)
    rect(p, x, y, z, 4, -45, 5, 17, pale)
    rect(p, x, y, z, -6, -44, 2, 10, pink)
    rect(p, x, y, z, 5, -43, 2, 10, pink)
    rect(p, x, y, z, 2, -28, 2, 2, 0x514f62)
    octagon(p, x, y, z, -25, -8, 14, 16, 0xb99adf)
    octagon(p, x, y, z, 12, -2, 14, 12, 0x90d5c0)
    line(p, x, y, z, -22, 1, -13, 1, 0xf8d9af)
    line(p, x, y, z, 14, 4, 24, 4, pink)
end

local blue, ivory, red = 0x4d6ca9, 0xf0e7d0, 0xd47079
local bunting = { red, ivory, blue, ivory, red }
local function independenceDay(p, x, y, z)
    rect(p, x, y, z, -24, -34, 3, 36, 0xa4a9ad)
    rect(p, x, y, z, 21, -34, 3, 36, 0xa4a9ad)
    line(p, x, y, z, -23, -34, 23, -34, ivory)
    for i, color in ipairs(bunting) do
        local start = -22+(i-1)*9
        triangle(p, x, y, z, start, -33, start+8, -33, start+4, -22, color)
    end
    octagon(p, x, y, z, -11, -18, 22, 23, blue)
    starburst(p, x, y, z, 0, -6, ivory)
    starburst(p, x, y, z, -17, -42, red)
    starburst(p, x, y, z, 15, -42, blue)
end

local function thanksgiving(p, x, y, z)
    local gold = 0xe8b965
    triangle(p, x, y, z, -22, -12, -8, -27, 2, -8, 0xb08257)
    octagon(p, x, y, z, -23, -11, 46, 20, 0xb08257)
    rect(p, x, y, z, -22, -2, 43, 3, 0xd29e67)
    rect(p, x, y, z, -18, 3, 35, 2, 0xd29e67)
    octagon(p, x, y, z, -4, -20, 17, 14, 0xd77f55)
    rect(p, x, y, z, 3, -23, 3, 4, 0x84945f)
    octagon(p, x, y, z, 12, -13, 10, 10, 0xb7b672)
    line(p, x, y, z, -16, -11, -5, -23, gold)
    line(p, x, y, z, -9, -11, 1, -23, gold)
    rect(p, x, y, z, 20, 11, 4, 2, gold)
    rect(p, x, y, z, -28, 8, 4, 2, 0xda9266)
end

local everyday = { lawn = 0x577661, plants = 0x71936f, accent = 0x9dceb4, display = fountain }
local seasons = {
    christmas = { lawn = 0x798e87, plants = 0xa4b9b0, accent = 0xf3c99b, display = christmas },
    new_year = { lawn = 0x636f78, plants = 0x8296a0, accent = 0xf9d790, display = newYear },
    halloween = { lawn = 0x5d5b51, plants = 0x85806b, accent = 0xf2ac77, display = halloween },
    easter = { lawn = 0x688967, plants = 0x8faf75, accent = 0xeac1dd, display = easter },
    independence_day = { lawn = 0x4f7568, plants = 0x729687, accent = 0xb6cce9, display = independenceDay },
    thanksgiving = { lawn = 0x78674c, plants = 0x9b825e, accent = 0xecb77a, display = thanksgiving },
}

local function planter(p, x, y, z, a, b, colors)
    octagon(p, x, y, z, a, b, 35, 16, 0x354d4c)
    octagon(p, x, y, z, a+2, b, 31, 13, colors.plants)
    line(p, x, y, z, a+4, b+2, a+29, b+2, colors.accent)
    rect(p, x, y, z, a+8, b+6, 6, 4, colors.lawn)
    rect(p, x, y, z, a+21, b+7, 7, 3, colors.lawn)
end

local function bench(p, x, y, z, a, b)
    rect(p, x, y, z, a+3, b+5, 37, 7, 0x3f504e)
    rect(p, x, y, z, a, b, 38, 7, 0x9c8264)
    rect(p, x, y, z, a+1, b, 36, 2, 0xc3a888)
    rect(p, x, y, z, a+4, b+2, 2, 6, 0x526068)
    rect(p, x, y, z, a+32, b+2, 2, 6, 0x526068)
end

local function sign(p, x, y, name, accent)
    if y < 32 or y > 272 or x < -65 or x > 545 then return end
    local title = p.tr(name)
    local first, second = string.match(title, "^(.*) ([^ ]+)$")
    first = first or title
    local firstWidth = p.measure(first, "small")
    local secondWidth = second and p.measure(second, "small") or 0
    local titleWidth = math.ceil(math.max(firstWidth, secondWidth))
    local height = second and 27 or 16
    local left = math.floor(x-titleWidth/2-7)
    local right = left+titleWidth+14
    p.fill(left+2, y+2, titleWidth+14, height, 0x304b4a)
    p.fill(left, y, titleWidth+14, height, 0x22373d)
    p.fill(left, y, titleWidth+14, 2, accent)
    Signage.clippedText(p, x-firstWidth/2, right, y+2, first, "small", 0xd8e6d2, firstWidth)
    if second then
        Signage.clippedText(p, x-secondWidth/2, right, y+13, second, "small", 0xd8e6d2, secondWidth)
    end
end

function CommonGround.contains(grounds, x, y)
    local a, b, w, h = table.unpack(grounds.bounds)
    return x >= a and x < a+w and y >= b and y < b+h
end

function CommonGround.draw(p, camera, grounds, theme, fast)
    local a, b, w, h = table.unpack(grounds.bounds)
    local x, y = camera:point(a, b)
    local z = camera.scale/100
    if x+w*z < 0 or x > 480 or y+h*z < 0 or y-28*z > 320 then return end
    local colors = seasons[theme] or everyday
    rect(p, x, y, z, 0, 0, w, h, 0x81928a)
    rect(p, x, y, z, 3, 3, w-6, h-6, colors.lawn)
    rect(p, x, y, z, 0, 53, w, 23, 0x989582)
    rect(p, x, y, z, 0, 55, w, 19, 0xb5ad98)
    rect(p, x, y, z, 90, 7, 28, 58, 0xa19d89)
    rect(p, x, y, z, 94, 9, 20, 57, 0xb5ad98)

    local centerX, centerY = x+104*z, y+37*z
    octagon(p, centerX, centerY, z, -33, -24, 66, 51, 0x667a76)
    octagon(p, centerX, centerY, z, -30, -22, 60, 46, 0x99a098)
    if fast then return end
    colors.display(p, centerX, centerY, z)
    for _, column in ipairs(pathSeams) do
        line(p, x, y, z, column, 56, column, 73, 0x999682)
    end
    planter(p, x, y, z, 16, 15, colors)
    planter(p, x, y, z, 154, 15, colors)
    bench(p, x, y, z, 21, 39)
    bench(p, x, y, z, 149, 39)
    sign(p, x+32*z, y+77*z, grounds.name, colors.accent)
end

return CommonGround
