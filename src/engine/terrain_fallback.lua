local colors = require("config").colors
local cabinets = require("data.arcade")
local Floor = {}
Floor.__index = Floor

local function firstMark(start, offset, spacing)
    return offset+math.ceil((start-offset)/spacing)*spacing
end

function Floor.new(platform)
    return setmetatable({ p = platform }, Floor)
end

-- Clip in world space before projecting, so a missing tile never paints over a loaded neighbor.
function Floor:window(camera, x, y, width, height)
    self.z = camera.scale/100
    self.originX, self.originY = camera:point(0, 0)
    local left, top = camera.x-240/self.z, camera.y-160/self.z
    local right, bottom = camera.x+240/self.z, camera.y+160/self.z
    if width then
        left, top = math.max(left, x), math.max(top, y)
        right, bottom = math.min(right, x+width), math.min(bottom, y+(height or width))
    end
    self.left, self.top, self.right, self.bottom = left, top, right, bottom
end

function Floor:rect(x, y, w, h, ink)
    local a, b = math.max(x, self.left), math.max(y, self.top)
    local u, v = math.min(x+w, self.right), math.min(y+h, self.bottom)
    if u <= a or v <= b then return end
    local z = self.z
    self.p.fill(self.originX+a*z, self.originY+b*z, (u-a)*z, (v-b)*z, ink)
end

function Floor:frame(x, y, w, h, trim, surface)
    self:rect(x+3, y+4, w, h, 0x312536)
    self:rect(x, y, w, h, trim)
    self:rect(x+3, y+3, w-6, h-7, surface)
end

function Floor:label(x, y, value, ink, back)
    if self.fast or x < self.left or x >= self.right or y < self.top or y > self.bottom then return end
    local p, z = self.p, self.z
    local w = p.measure(value, "tiny")
    local u, v = self.originX+x*z-w/2, self.originY+y*z-5
    if u < 4 or u+w > 476 or v < 0 or v > 307 then return end
    if back then p.fill(u-4, v-1, w+8, 14, back) end
    p.text(u, v, value, ink, "tiny")
end


function Floor:beer(room)
    local l, t, r, b = room.left, room.top, room.right, room.bottom
    self:rect(l-5, t-5, r-l+10, b-t+10, 0x241e35)
    self:rect(l, t, r-l, b-t, 0x513c4b)
    for row = firstMark(self.top-13, t+6, 15), math.min(self.bottom, b-6), 15 do
        if row >= t+6 then
            local glaze = (row-t)//15 % 2 == 0 and 0x624852 or 0x59414d
            self:rect(l+4, row, r-l-8, math.min(13, b-row-3), glaze)
        end
    end
    self:rect(l+4, t+3, r-l-8, 3, 0xc17d9f)

    local barX, barY = room.counter[1], room.counter[2]
    self:rect(barX-174, barY-184, 322, 192, 0x423249)
    self:rect(barX-164, barY-173, 302, 70, 0x2b283b)
    self:rect(barX-164, barY-173, 302, 3, 0xac6292)
    self:frame(barX-155, barY-90, 272, 61, 0xb48594, 0x765462)
    self:rect(barX-148, barY-67, 258, 3, 0x4d384c)
    for dx = -128, 101, 33 do
        self:rect(barX+dx, barY-85, 5, 14, 0xe5c6ad)
        self:rect(barX+dx-4, barY-23, 13, 12, 0xa96977)
    end

    local x, y = table.unpack(room.meet)
    self:rect(x-118, y-197, 231, 222, 0x51354e)
    self:frame(x-100, y-165, 198, 31, 0xb36e9e, 0x704867)
    self:frame(x-56, y-95, 119, 53, 0xb28496, 0x7d5968)
    self:rect(x-82, y-116, 165, 6, 0x886079)

    x, y = table.unpack(room.regulars)
    self:rect(x-53, y-86, 108, 67, 0x684c60)
    self:frame(x-36, y-77, 74, 49, 0xa2778b, 0x805864)
    self:rect(x-57, y-57, 15, 21, 0x97647e)
    self:rect(x+46, y-57, 15, 21, 0x97647e)

    x, y = table.unpack(room.food)
    self:frame(x+31, y-38, 63, 47, 0xad7e8e, 0x7d5469)
    for dy = -29, -14, 7 do self:rect(x+44, y+dy, 35, 5, 0xe7b680) end

    local w, h
    x, y, w, h = table.unpack(room.pool)
    self:rect(x-11, y-8, w+22, h+17, 0x785b6a)
    self:frame(x, y, w, h, 0xb98574, 0x427d68)
    for _, pocketX in ipairs({ x+7, x+w/2-3, x+w-12 }) do
        self:rect(pocketX, y+5, 6, 6, 0x263843)
        self:rect(pocketX, y+h-12, 6, 6, 0x263843)
    end
    x, y = table.unpack(room.jukebox)
    self:frame(x, y+6, 36, 44, 0xb364a9, 0x34364c)
    self:rect(x+5, y+2, 26, 5, 0xf38fbb)
    self:rect(x+8, y+14, 20, 12, 0xa8e3d7)
    self:rect(x+13, y+34, 11, 10, 0x927995)

    x, y = table.unpack(room.arcade)
    self:rect(x-7, y-39, 295, 144, 0x49344d)
    self:rect(x-4, y-36, 289, 3, 0xae6da0)
    for i, cabinet in ipairs(cabinets) do
        local ink = cabinet.color
        local left = x+(i-1)*room.cabinetPitch
        self:frame(left, y, 64, 80, 0x2c293d, 0x403b55)
        self:rect(left+5, y+4, 54, 15, ink)
        self:rect(left+9, y+25, 46, 27, 0x28283d)
        self:rect(left+14, y+29, 36, 17, ink)
        self:rect(left+12, y+59, 39, 5, 0x66506d)
    end

    x, y = table.unpack(room.entry)
    self:rect(x-38, y+3, 76, 28, 0x323546)
    self:rect(x-35, b-11, 70, 5, 0x91d6ba)
end

function Floor:mall(room)
    local l, t, r, b = room.left, room.top, room.right, room.bottom
    for x = firstMark(math.max(l, self.left), l, 34), math.min(r-1, self.right), 34 do
        self:rect(x, t, 1, b-t, 0xa49a90)
    end
    for y = firstMark(math.max(t, self.top), t, 34), math.min(b-1, self.bottom), 34 do
        self:rect(l, y, r-l, 1, 0xa49a90)
    end
    for _, y in ipairs(room.crossAisles) do
        self:rect(l+25, y-31, r-l-50, 62, 0xa3a8a8)
        self:rect(l+25, y-31, r-l-50, 2, 0x747f88)
        self:rect(l+25, y+29, r-l-50, 2, 0xb2bcc0)
    end
    for _, crossing in ipairs(room.cartCrossings) do
        local x, y, w, h = table.unpack(crossing)
        if y+h > self.top and y < self.bottom then
            self:rect(x-2, y-2, w+4, h+4, 0x82878d)
            for stripe = x+4, x+w-5, 15 do self:rect(stripe, y+2, 8, h-4, 0xd2c2a6) end
        end
    end
    local x, y = room.pad[1], room.pad[2]
    self:rect(x-29, y-22, 58, 42, 0x304654)
    self:rect(x-25, y-18, 50, 34, 0x527d79)
end

local roomFloors = {
    j = { 0x8b7875, 0x766568, 0x695453 },
    dj = { 0xbcc8cb, 0xa4b6bc, 0x4e748b },
    ac = { 0x778894, 0x617383, 0x9b8669 },
    rx = { 0x70636c, 0x625863, 0x4f444e },
    sl = { 0x535f63, 0x4a535c, 0x39404b },
    faa_room = { 0x6b737d, 0x5b6371, 0x394354 },
}

function Floor:workshop(room)
    local x, y = table.unpack(room.talk)
    self:rect(x-75, y-60, 126, 91, 0x56475b)
    self:rect(x-75, y+29, 126, 2, 0xd2a2ee)
    x, y = table.unpack(room.solderBench)
    self:frame(x-53, y-19, 106, 38, 0xd6aa78, 0x343c44)
    for offset = -16, 17, 11 do self:rect(x+offset-2, y-11, 5, 5, 0xf5d4a1) end
end

function Floor:academy(room)
    local x, y, w, h = table.unpack(room.reception)
    self:rect(room.left, room.top, room.right-room.left, y-room.top-30, 0x253a4f)
    self:rect(room.left, y-33, room.right-room.left, 3, 0xad926b)
    self:rect(room.entry[1]-34, 157, 68, room.entry[2]-136, 0x4c6980)
    self:rect(room.entry[1]-32, 165, 2, room.entry[2]-147, 0xa8a18c)
    self:rect(room.entry[1]+30, 165, 2, room.entry[2]-147, 0xa8a18c)
    self:frame(x, y, w, h, 0xbaa27c, 0x556876)
    x, y, w, h = table.unpack(room.listingDisplay)
    self:frame(x, y, w, h, 0x9ba99c, 0x587c79)
    self:rect(x+14, y+6, 24, 18, 0xb8ae91)
    self:label(x+w/2, y-8, "LISTING", 0xf8d995, 0x253a4f)
    x, y, w, h = table.unpack(room.surveyDisplay)
    self:frame(x, y, w, h, 0x73a4a4, 0x385563)
    self:rect(x+14, y+8, w-28, h-19, 0x537f7a)
    self:label(x+w/2, y-8, "SURVEY", 0xf8d995, 0x253a4f)
    x, y, w, h = table.unpack(room.sofa)
    self:frame(x, y, w, h, 0x879ba2, 0x4d686e)
    x, y, w, h = table.unpack(room.coffeeTable)
    self:frame(x, y, w, h, 0x9c866c, 0x6b665e)
end

function Floor:lobby(room)
    local x, y = table.unpack(room.desk)
    self:rect(room.left, room.top, room.right-room.left, y-room.top-49, 0x223b53)
    self:rect(room.left, y-50, room.right-room.left, 3, 0x78c9d4)
    self:rect(x-31, y-10, 62, room.entry[2]-y+19, 0x92a9b2)
    self:rect(x-30, y-8, 2, room.entry[2]-y+10, 0xc0e5e9)
    self:rect(x+28, y-8, 2, room.entry[2]-y+10, 0xc0e5e9)
    self:rect(x+31, 269, 231, 2, 0x80adb8)
    self:frame(x-64, y-34, 128, 20, 0xa9e4ec, 0x24455b)
    self:frame(x-219, y+13, 79, 48, 0xa0e7eb, 0x24455b)
    self:frame(x+139, y+13, 79, 48, 0xa0e7eb, 0x24455b)
    self:label(x-179, y+41, "MAVIX", 0xe9f8f1)
    self:label(x+178, y+41, "AUTOFLY", 0xe9f8f1)

    x = room.demoConsole[1]-177
    self:frame(x, room.top+110, 354, 137, 0x84d5df, 0x213e58)
    self:frame(x-13, 109, 366, 25, 0x84d5df, 0x153048)
    self:rect(x-13, 314, 372, 20, 0x456781)
    self:rect(x-5, 315, 355, 2, 0x8ed3e5)
    for i, route in ipairs(room.demoRoutes) do
        local start = route[1]
        local target = route[3]
        self:rect(target[3]-11, target[4]-15, 22, 15, 0x4f869e)
        self:rect(target[3]-9, target[4]-16, 18, 4, 0xbcf8f6)
        self:rect(target[3]-1, target[4]-10, 2, 9, 0x6ebdc9)
        self:rect(start[1]-14, start[2]-12, 28, 24, 0x446e88)
        self:rect(start[1]-11, start[2]-9, 22, 2, 0xa0e7eb)
        self:rect(x+36+(i-1)*112, 321, 26, 2, 0xafceda)
    end
end

function Floor:room(room)
    local l, t, r, b = room.left, room.top, room.right, room.bottom
    local base, seam, trim = table.unpack(roomFloors[room.background] or roomFloors.faa_room)
    self:rect(l, t, r-l, b-t, base)
    for x = firstMark(math.max(l+4, self.left), l+4, 72), math.min(r-4, self.right), 72 do
        self:rect(x, t+3, 1, b-t-6, seam)
    end
    for y = firstMark(math.max(t+4, self.top), t+4, 56), math.min(b-4, self.bottom), 56 do
        self:rect(l+3, y, r-l-6, 1, seam)
    end
    self:rect(l, t, r-l, 3, trim)
    self:rect(l, b-3, r-l, 3, trim)
    self:rect(l, t+3, 3, b-t-6, trim)
    self:rect(r-3, t+3, 3, b-t-6, trim)
    if room.background == "j" then self:workshop(room)
    elseif room.background == "dj" then self:lobby(room)
    elseif room.background == "ac" then self:academy(room)
    elseif room.background == "faa_room" then
        local x, y = table.unpack(room.examDesk)
        self:rect(l, t, r-l, 20, 0x394354)
        self:label(x, y+15, "TEST COUNTER", 0xc2d9f5, 0x394354)
    end
end

function Floor:strip(vertical, edge, start, width, length, ink)
    if vertical then self:rect(edge, start, width, length, ink)
    else self:rect(start, edge, length, width, ink) end
end

local function crossesRoad(crossing, center, first, last)
    return crossing[1] >= first and crossing[1] <= last and center >= crossing[3] and center <= crossing[4]
end

function Floor:roads(map, vertical, section)
    local roads = vertical and map.roads.vertical or map.roads.horizontal
    local crossings = vertical and map.roads.horizontal or map.roads.vertical
    local acrossStart, acrossEnd = self.left, self.right
    local start, finish = self.top, self.bottom
    if not vertical then
        acrossStart, acrossEnd = self.top, self.bottom
        start, finish = self.left, self.right
    end
    local margin = section == "walks" and 34 or 0
    for _, road in ipairs(roads) do
        local center, width, first, last, sidewalkEnd = table.unpack(road)
        local left = center-width//2
        local right = left+width
        if last > start and first < finish and right+margin > acrossStart and left-margin < acrossEnd then
            if section == "walks" then
                if sidewalkEnd > first and sidewalkEnd > start then
                    for _, edge in ipairs({ left-34, right }) do
                        self:strip(vertical, edge, first, 34, sidewalkEnd-first, 0xa29688)
                        self:strip(vertical, edge, first, 2, sidewalkEnd-first, 0x756e68)
                        for along = firstMark(math.max(first, start), 8, 32), math.min(sidewalkEnd-1, finish), 32 do
                            self:strip(vertical, edge+2, along, 30, 1, 0x847a70)
                        end
                    end
                end
            elseif section == "paving" then
                local length = last-first
                self:strip(vertical, left, first, width, length, colors.road)
                self:strip(vertical, left+4, first, 2, length, 0x626265)
                self:strip(vertical, right-6, first, 2, length, 0x626265)
            else
                for along = firstMark(math.max(first, start-13), 8, 30), math.min(last-13, finish), 30 do
                    local clear = true
                    for _, crossing in ipairs(crossings) do
                        if math.abs(along-crossing[1]) < crossing[2]/2+16 and crossesRoad(crossing, center, first, last) then
                            clear = false
                            break
                        end
                    end
                    if clear then self:strip(vertical, center-1, along, 2, 13, 0xd7a972) end
                end
                for _, crossing in ipairs(crossings) do
                    local cross, half = crossing[1], crossing[2]/2
                    if cross+half+11 > start and cross-half-10 < finish and crossesRoad(crossing, center, first, last) then
                        for side = -1, 1, 2 do
                            local along = cross+side*(half+7)
                            if along-3 >= first and along+4 <= last and along+4 > start and along-3 < finish then
                                for edge = left+11, right-7, 8 do
                                    self:strip(vertical, edge, along-3, 4, 7, 0xb5b3a9)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

function Floor:park(map)
    local x, y, w, h = table.unpack(map.redditGrounds)
    if x+w <= self.left or x >= self.right or y+h <= self.top or y >= self.bottom then return end
    self:rect(x, y, w, h, 0x536c57)
    local px, py = table.unpack(map.redditPark)
    self:rect(px+12, y, 19, py-y, 0x9b927c)
    self:rect(px-12, py, 21, y+h-py, 0x9b927c)
    self:rect(x, py-5, map.parkFlightPad[1]-x-21, 18, 0x9b927c)
    local footpath, lawnEdge = 0x9b927c, 0x405c50
    local fieldX, fieldY = table.unpack(map.parkFlightPad)
    self:rect(fieldX-145, fieldY-144, 278, 123, lawnEdge)
    self:rect(fieldX-141, fieldY-140, 270, 115, 0x6a8969)
    self:rect(fieldX-141, fieldY-32, 270, 3, 0x9db68c)
    self:rect(fieldX-18, fieldY-17, 36, 34, 0x3e6b61)
    self:rect(fieldX-15, fieldY-14, 30, 28, 0x85b99d)
    self:rect(px-12, y+h-42, x+w-px+12, 16, footpath)

    local playX, playY = table.unpack(map.parkPlayground)
    if playX+77 > self.left and playX-79 < self.right and playY+61 > self.top and playY-72 < self.bottom then
        self:rect(playX-79, playY-72, 154, 119, lawnEdge)
        self:rect(playX-75, playY-68, 146, 111, 0xb69570)
        self:rect(playX-75, playY-68, 146, 4, 0x8ca38c)
        self:rect(playX-75, playY+39, 49, 4, 0x789c83)
        self:rect(playX+27, playY+39, 44, 4, 0x789c83)
        self:frame(playX-53, playY-42, 56, 34, 0x596d77, 0x7e948b)
        self:rect(playX-53, playY-42, 56, 3, 0xf4b973)
        self:rect(playX-44, playY-24, 12, 5, 0x507a9b)
        self:rect(playX-17, playY-24, 12, 5, 0x507a9b)
        self:frame(playX+19, playY-52, 33, 33, 0x6a5665, 0xba7779)
        self:rect(playX+40, playY-24, 16, 31, 0xb5dbbf)
        self:frame(playX-55, playY+6, 27, 16, 0x8a6f62, 0xd6b486)
    end
    local scene = map.parkPicnic
    x, y, w, h = table.unpack(scene.table)
    self:rect(x-6, y-10, w+12, h+28, 0x958b76)
    self:rect(x+4, y-8, w-8, 5, 0xab805f)
    self:rect(x+4, y+h+4, w-8, 5, 0xab805f)
    self:rect(x, y, w, h, 0x8d674e)
    self:rect(x+2, y+2, w-4, h-5, 0xc49b73)
    self:rect(x+23, y, 16, h, 0xce7c79)
    self:rect(x+25, y+4, 12, 11, 0xe9c797)
    self:rect(x+9, y+6, 4, 6, 0xe8dbc0)
    self:rect(x+47, y+6, 4, 6, 0xe8dbc0)
    self:rect(x+1, y-15, 15, 7, 0x567578)

    x, y, w, h = table.unpack(scene.blanket)
    self:rect(x, y, w, h, 0xd88b97)
    for row = y+3, y+h-5, 6 do self:rect(x+2, row, w-4, 2, 0xecc2af) end
    self:rect(x+8, y+8, 17, 13, 0xcfaa7f)

    x, y, w, h = table.unpack(scene.splitStation)
    self:rect(x, y, w, h, 0x4b5261)
    self:rect(x+5, y+3, 15, 8, 0x88c5ad)
    x, y, w, h = table.unpack(scene.toolCase)
    self:rect(x-4, y-4, w+8, h+9, 0x789580)
    self:rect(x, y, w, h, 0x36454e)
    self:rect(x+2, y+2, w-4, h-6, 0x596e6e)
end

function Floor:skate(map)
    local x, y, w, h = table.unpack(map.skateGrounds)
    if x+w <= self.left or x >= self.right or y+h <= self.top or y >= self.bottom then return end
    self:frame(x, y, w, h, 0xbdb5a3, 0x848591)
    local features = map.skateFeatures
    local _, top, _, height = table.unpack(features.bowlBounds)
    for row = top, top+height-1, 5 do
        local mid = row+2.5
        local left, right = math.huge, -math.huge
        for i, corner in ipairs(features.bowl) do
            local adjacent = features.bowl[i%#features.bowl+1]
            if (corner[2] <= mid and adjacent[2] > mid) or (adjacent[2] <= mid and corner[2] > mid) then
                local edge = corner[1]+(adjacent[1]-corner[1])*(mid-corner[2])/(adjacent[2]-corner[2])
                left, right = math.min(left, edge), math.max(right, edge)
            end
        end
        if left < right then
            self:rect(left, row, right-left, 5, 0xbd98b8)
            self:rect(left+3, row, right-left-6, 5, 0x626579)
            if right-left > 44 and row > top+13 and row < top+height-11 then
                self:rect(left+17, row, right-left-34, 5, 0x494f63)
            end
        end
    end
    x, y, w, h = table.unpack(features.stairs)
    self:rect(x, y, w, h, 0xa6a8ac)
    for rise = 1, 4 do self:rect(x, y+h*rise/5, w, 2, 0x53596a) end
    local u
    x, y, u = table.unpack(features.grindRail)
    self:rect(x-1, y-1, u-x+2, 3, 0x52596a)
    self:rect(x, y-4, 2, 5, 0x6d6379)
    self:rect(u-2, y-4, 2, 5, 0x6d6379)
    self:rect(x, y-5, u-x, 2, 0xe9cfe1)
end

function Floor:copperCourse(layout)
    local west, north, east, south = table.unpack(layout.bounds)
    if east <= self.left or west >= self.right or south <= self.top or north >= self.bottom then return end

    -- Follow the long axis of each leg. A shallow slope should bend the trail,
    -- without turning two neighboring checkpoints into one rectangular shelf.
    local spacing = self.fast and 32 or 24
    local last = layout.start
    for _, gate in ipairs(layout.gates) do
        local x, y, u, v = last[1], last[2], gate[1], gate[2]
        if math.max(x,u)+78 >= self.left and math.min(x,u)-78 <= self.right
            and math.max(y,v)+78 >= self.top and math.min(y,v)-78 <= self.bottom then
            local vertical = math.abs(v-y) > math.abs(u-x)
            local start, finish, a, b, low, high = x, u, y, v, self.left, self.right
            if vertical then start, finish, a, b, low, high = y, v, x, u, self.top, self.bottom end
            if finish < start then start, finish, a, b = finish, start, b, a end
            local span = math.max(1, finish-start)
            local first, final = start-14, finish+14
            for along = firstMark(math.max(first, low-spacing), first, spacing), math.min(final-1, high), spacing do
                local length = math.min(spacing, final-along)
                local t = math.max(0, math.min(1, (along+length/2-start)/span))
                local middle = a+(b-a)*t
                local index = along//spacing
                local shoulder = 58+index%3*4
                self:strip(vertical, middle-shoulder, along, shoulder*2, length, 0x89664f)
                if not self.fast then self:strip(vertical, middle-51, along, 102, length, 0xa87d5c) end
                self:strip(vertical, middle-37, along, 74, length, 0xba956d)
                if index%4 == 1 then
                    local edge = middle+(index//4%2 == 0 and -52 or 42)
                    self:strip(vertical, edge+2, along+4, 12, 7, 0x775747)
                    self:strip(vertical, edge, along+2, 11, 5, 0xb19772)
                end
            end
        end
        last = gate
    end

    for _, patch in ipairs(layout.surfaces) do
        local x, y, w, h = table.unpack(patch.area)
        if x+w >= self.left and x <= self.right and y+h+14 >= self.top and y <= self.bottom then
            local loose = patch.grip < 0.6
            local top, face = loose and 0xbea989 or 0xcfa078, loose and 0x8c6955 or 0x995e48
            local rim, seam = loose and 0xae9472 or 0xbd8b64, loose and 0xb19073 or 0xb77c5d
            self:rect(x+12, y+25, w-20, h-14, face)
            self:rect(x+27, y+h-14, w-48, 22, face)
            self:rect(x+44, y+h-4, w-70, 15, face)
            self:rect(x+30, y+h-4, w-54, 2, seam)
            self:rect(x+19, y+8, w-48, 22, rim)
            self:rect(x+6, y+24, w-16, h-42, rim)
            self:rect(x+23, y+h-29, w-43, 19, rim)
            self:rect(x+24, y+16, w-62, h-47, top)
            self:rect(x+15, y+30, w-35, h-67, top)
            self:rect(x+31, y+h-36, w-60, 17, top)
            for side = 0, 1 do
                local px, py = x+15+side*(w-48), y+19+side*(h-56)
                self:rect(px+2, py+4, 13, 6, face)
                self:rect(px, py, 12, 7, loose and 0x8d806c or 0xad7758)
                self:rect(px+2, py-2, 7, 3, loose and 0xdaccab or 0xe4b487)
            end
        end
    end
end

function Floor:copperPits(map)
    local x, y = table.unpack(map.rcCrawlerTalk)
    if x-265 >= self.right or x+56 <= self.left or y-46 >= self.bottom or y+149 <= self.top then return end
    self:rect(x-49, y-13, 98, 39, 0x39454c)
    self:rect(x-48, y-12, 96, 36, 0x8c765e)
    self:rect(x-28, y+14, 57, 6, 0x354753)
    self:rect(x-26, y+13, 53, 3, 0xf1cd83)
    self:label(x, y-29, "SCALE PITS", 0xf1cd83, 0x343949)
    self:rect(x-65, y+28, 100, 43, 0x8e7564)
    self:rect(x-65, y+28, 100, 2, 0xead196)
    self:rect(x-65, y+68, 100, 3, 0xead196)
    for stand = x-56, x+27, 23 do
        self:rect(stand, y+36, 1, 25, 0xead196)
        self:rect(stand+4, y+45, 12, 7, 0x393b40)
    end
    local left, top, width, height = table.unpack(map.rcTracks.rcCrawler.checkIn.mat)
    self:rect(left+2, top+2, width, height, 0x514a46)
    self:rect(left, top, width, height, 0xead196)
    self:rect(left+2, top+2, width-4, height-4, 0x434754)
    for col = 0, 7 do self:rect(left+3+col*4, top+7+col%2*4, 4, 4, 0xead196) end
    self:label(map.rcCrawler[1]+14, map.rcCrawler[2]+93, "COPPER CANYON", 0xf1cd83, 0x343949)
end

function Floor:cabinYard(yard)
    local west, north, width, height = table.unpack(yard.bounds)
    if west+width < self.left or west > self.right or north+height < self.top or north > self.bottom then return end
    for row = firstMark(math.max(north, self.top-32), north, 32), math.min(north+height, self.bottom), 32 do
        local middle = row+16
        local left, right = math.huge, -math.huge
        for i, point in ipairs(yard.lawn) do
            local nextPoint = yard.lawn[i%#yard.lawn+1]
            local x, y, u, v = point[1], point[2], nextPoint[1], nextPoint[2]
            if math.min(y, v) <= middle and middle < math.max(y, v) then
                local edge = x+(middle-y)*(u-x)/(v-y)
                left, right = math.min(left, edge), math.max(right, edge)
            end
        end
        if left < right then self:rect(left, row, right-left, 32, (row-north)//32%2 == 0 and 0x68835a or 0x70895f) end
    end
    for _, fence in ipairs(yard.fences) do
        for i = 2, #fence do
            local a, b = fence[i-1], fence[i]
            if math.min(a[1], b[1])-4 < self.right and math.max(a[1], b[1])+4 > self.left
                and math.min(a[2], b[2])-12 < self.bottom and math.max(a[2], b[2])+4 > self.top then
                local n = math.max(1, math.floor((math.abs(a[1]-b[1])+math.abs(a[2]-b[2]))/18))
                for step = 0, n-1 do
                    local t = step/n
                    self:rect(a[1]+(b[1]-a[1])*t-2, a[2]+(b[2]-a[2])*t-7, 5, 9, 0x3e322c)
                end
                if math.abs(a[2]-b[2]) <= 6 then
                    local x, y, span = math.min(a[1], b[1]), math.min(a[2], b[2]), math.abs(a[1]-b[1])
                    self:rect(x, y, span, 2, 0x524035)
                    self:rect(x, y-4, span, 2, 0x49392f)
                    self:rect(x, y-7, span, 2, 0x3f332b)
                end
            end
        end
    end
end

function Floor:dirtDrive(path, halfWidth)
    for i = 2, #path do
        local a, b = path[i-1], path[i]
        if math.min(a[1], b[1])-halfWidth < self.right and math.max(a[1], b[1])+halfWidth > self.left
            and math.min(a[2], b[2])-6 < self.bottom and math.max(a[2], b[2])+6 > self.top then
            local steps = math.ceil(math.max(math.abs(a[1]-b[1]), math.abs(a[2]-b[2]))/8)
            for step = 0, steps-1 do
                local t = (step+0.5)/steps
                self:rect(a[1]+(b[1]-a[1])*t-halfWidth, a[2]+(b[2]-a[2])*t-6, halfWidth*2, 12, 0x96714f)
            end
        end
    end
end

function Floor:outdoors(map)
    if map.county then
        local x, y, w, h = table.unpack(map.county.canyon)
        self:rect(x, y, w, h, 0x826951)
        -- Anchor sparse gravel to the canyon so missing tiles don't become blank blocks.
        for row = firstMark(math.max(y, self.top-49), y, 63), math.min(y+h-63, self.bottom), 63 do
            for column = firstMark(math.max(x, self.left-55), x, 74), math.min(x+w-74, self.right), 74 do
                local pattern = (column//74*17+row//63*37)%211
                self:rect(column+pattern%52, row+pattern%46, 2+pattern%5, 2,
                    pattern%3 == 0 and 0x6f6253 or 0x9a795d)
            end
        end
    end
    if map.jbYard then self:cabinYard(map.jbYard) end
    self:roads(map, true, "walks")
    self:roads(map, false, "walks")
    self:roads(map, true, "paving")
    self:roads(map, false, "paving")
    self:roads(map, true, "paint")
    self:roads(map, false, "paint")
    for _, block in ipairs(map.blocks) do self:rect(block[1], block[2], block[3], block[4], colors.concrete) end
    for _, lot in ipairs(map.lots) do
        local x, y, w, h = table.unpack(lot)
        self:rect(x, y, w, h, 0x50545c)
        if y+h > self.top and y < self.bottom then
            for mark = firstMark(math.max(x+10, self.left), x+10, 16), math.min(x+w-4, self.right), 16 do
                self:rect(mark, y+5, 1, h-10, 0xb1a482)
            end
        end
    end
    for _, walk in ipairs(map.walkways or {}) do
        local x, y, w, h = table.unpack(walk)
        self:rect(x, y, w, h, 0x777473)
        self:rect(x+2, y+2, w-4, h-4, 0xaaa18f)
    end
    if map.jbYard then
        self:dirtDrive(map.jbYard.drive, 13)
        self:dirtDrive(map.jbYard.garageTurnout, 8)
    end
    self:park(map)
    self:skate(map)
    if map.outer then
        local x, y, w, h = table.unpack(map.outer.creek)
        self:rect(x, y, w, h, 0x315265)
        for _, deck in ipairs({ map.outer.bridge, map.outer.southBridge }) do
            x, y, w, h = table.unpack(deck)
            self:rect(x, y, w, h, colors.road)
            self:rect(x, y+3, w, 3, 0xa69b83)
            self:rect(x, y+h-6, w, 3, 0xa69b83)
            for mark = x+8, x+w-14, 30 do self:rect(mark, y+h/2-1, 13, 2, 0xd7a972) end
        end
        x, y, w, h = table.unpack(map.outer.runway)
        self:rect(x, y, w, h, colors.road)
    end
    if map.county then
        for _, pond in ipairs(map.county.ponds) do self:rect(pond[1], pond[2], pond[3], pond[4], 0x315265) end
        local x, y, w, h = table.unpack(map.rcTracks.rcRidgePlane.runway)
        self:rect(x, y, w, h, colors.road)
        self:copperCourse(map.rcTracks.rcCrawler)
        self:copperPits(map)
    end
    if map.water then
        local x, y, w, h = table.unpack(map.water)
        self:rect(x, y, w, h, 0x315265)
        for _, pier in ipairs(map.piers) do self:rect(pier[1], pier[2], pier[3], pier[4], 0x88766b) end
        if map.shoreRoad then
            local start, center, finish, width = table.unpack(map.shoreRoad)
            local bank, top = y+h, center-width/2
            local wall = math.min(x+w, map.outer.creek[1])-x
            self:rect(x, bank-4, wall, top-bank+4, 0x78827c)
            self:rect(x, bank-3, wall, 6, 0xa2a394)
            self:rect(x, bank+4, wall, top-bank-4, 0x9b9481)
            for post = firstMark(math.max(x, self.left-4), x+6, 22), math.min(x+wall, self.right), 22 do
                self:rect(post, bank+2, 4, 5, 0x4f585a)
            end
            self:rect(start, top, finish-start, width, colors.road)
            self:rect(start+48, top+3, finish-start-48, 2, 0x626565)
            for mark = firstMark(math.max(start, self.left-13), start+57, 29), math.min(finish-45, self.right), 29 do
                self:rect(mark, center-1, 13, 2, 0xd7a972)
            end
        end
    end
end

return Floor
