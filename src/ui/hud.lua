local cfg = require("config")
local TrackRecords = require("gameplay.track_records")
local mathx = require("engine.mathx")
local Units = require("engine.units")
local Course = require("gameplay.course")
local Flight = require("gameplay.flight")
local CommonGround = require("engine.common_ground")
local campaign = require("data.campaign")
local Route = require("world.route")
local Entrances = require("world.entrances")
local content = require("data.content")
local missions = require("data.missions")
local c = cfg.colors
local HUD = { topBottom = 30, mapLeft = 332, mapWidth = 139, mapHeight = 66, mapBottom = 94,
    routeBlue = 0x55b9ff, talkPurple = 0xd4a5fa, doorColor = 0x73e6e2 }
local directions = { "E", "SE", "S", "SW", "W", "NW", "N", "NE" }

function HUD.minimapSize(g)
    if g.inside then return 360, 111, 49 end
    return HUD.mapLeft, HUD.mapWidth, HUD.mapHeight
end

local function bearing(x, y)
    return directions[1+math.floor(math.atan(y, x)/(math.pi/4)+0.5)%8]
end

local function layout(p, text, width, size, limit, rows)
    local row, count, rowWidth, widest = "", 0, 0, 0
    local function flush()
        if row == "" then return end
        count, widest = count+1, math.max(widest, rowWidth)
        rows[count] = row
        row, rowWidth = "", 0
    end
    for word in string.gmatch(text, "%S+") do
        local joined = row == "" and word or (row .. " " .. word)
        if row ~= "" and p.measure(joined, size) > width then
            flush()
            if count >= limit then return count, widest end
            joined = word
        end
        if p.measure(word, size) <= width then
            row, rowWidth = joined, p.measure(joined, size)
        else
            -- CJK prompts have few spaces. A soft break must keep UTF-8 code points intact.
            for char in string.gmatch(word, "[%z\1-\127\194-\244][\128-\191]*") do
                local nextWidth = p.measure(row .. char, size)
                if row ~= "" and nextWidth > width then
                    flush()
                    if count >= limit then return count, widest end
                    nextWidth = p.measure(char, size)
                end
                row, rowWidth = row .. char, nextWidth
            end
        end
    end
    flush()
    return count, widest
end

local rows = {}
function HUD.wrap(p, x, y, text, width, lineHeight, color, size, limit)
    local count = layout(p, text, width, size, limit or 4, rows)
    for i = 1, count do p.text(x, y+(i-1)*lineHeight, rows[i], color, size) end
    return count
end

function HUD.lineCount(p, text, width, size)
    local count = layout(p, text, width, size, math.huge, rows)
    return count
end

function HUD.drawQR(p, modules, centerX, centerY, maxSide)
    local quiet = 4
    local scale = p.pixelScale or 1
    local step = math.max(1, math.floor(maxSide*scale/(#modules+quiet*2)))/scale
    local side = (#modules+quiet*2)*step
    -- Snap the origin and each module to whole LCD pixels on letterboxed screens.
    local left = math.floor((centerX-side/2)*scale+0.5)/scale
    local top = math.floor((centerY-side/2)*scale+0.5)/scale
    p.fill(left, top, side, side, 0xffffff)
    for i, row in ipairs(modules) do
        for start, after in string.gmatch(row, "()1+()") do
            p.fill(left+(quiet+start-1)*step, top+(quiet+i-1)*step, (after-start)*step, step, 0x000000)
        end
    end
end

function HUD.box(p, x, y, w, h, accent)
    p.fill(x+2, y+3, w, h, c.black)
    p.fill(x, y, w, h, c.ink)
    p.fill(x, y, w, 1, c.line)
    if accent then p.fill(x, y, 3, h, accent) end
end

local function dot(p, x, y, color)
    p.fill(x-3, y-3, 7, 7, c.black)
    p.fill(x-2, y-2, 5, 5, color)
end

function HUD.doorPin(p, x, y, highlight)
    local color = highlight and 0xc8fff5 or HUD.doorColor
    p.fill(x-4, y-5, 9, 11, c.black)
    p.fill(x-3, y-4, 7, 1, color)
    p.fill(x-3, y-3, 1, 8, color)
    p.fill(x+3, y-3, 1, 8, color)
    p.fill(x-1, y-2, 3, 7, 0x3c8c9b)
    p.fill(x, y+1, 1, 1, color)
end

function HUD.talkPin(p, x, y, color)
    p.fill(x-5, y-4, 11, 9, c.black)
    p.fill(x-4, y-3, 9, 6, color)
    p.fill(x-3, y+3, 2, 2, color)
    for i = -2, 2, 2 do p.fill(x+i, y-1, 1, 1, c.ink) end
end

local labelOffsets = { { 1, 0 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, -1 }, { -1, 1 },
    { 0, 1 }, { 0, -1 }, { 1, 2 }, { -1, 2 }, { 0, 2 }, { 1, -2 }, { -1, -2 }, { 0, -2 },
    { 1, 3 }, { -1, 3 }, { 0, 3 }, { 1, -3 }, { -1, -3 }, { 0, -3 }, { 1, 4 }, { -1, 4 }, { 0, 4 } }

local function fitsLabel(label, view, occupied)
    local x, y, w, h = label.x, label.y, label.w, label.h
    if x < view[1]+2 or y < view[2]+2 or x+w+2 > view[3] or y+h+2 > view[4] then return false end
    for _, box in ipairs(occupied) do
        if x-2 < box.x+box.w and x+w+2 > box.x and y-2 < box.y+box.h and y+h+2 > box.y then return false end
    end
    return true
end

local function mapTalks(p, g, view, project, full, occupied, overview)
    local pins = full and {}
    local left, top, right, bottom = table.unpack(view)
    local cityDoor = g.room and g.map[g.room.door]
    local pilotX, pilotY = g.player.x, g.player.y
    if cityDoor then pilotX, pilotY = cityDoor[1], cityDoor[2] end
    for _, index in ipairs(missions.conversationIndices) do
        local branch, tracked = g.missions:mapConversation(index)
        if branch and g:locationKnown(branch.place) then
            local site = g.map[branch.place]
            local x, y = project(site[1], site[2])
            if branch.roomPoint then y = y-10 end
            if x >= left+6 and x <= right-6 and y >= top+5 and y <= bottom-6 then
                local color = branch.main and c.gold or tracked and 0xf3caff or HUD.talkPurple
                HUD.talkPin(p, x, y, color)
                if pins then
                    local nearby = mathx.distance2(pilotX, pilotY, site[1], site[2]) < 525^2
                    local pin = { x = x, y = y, index = index, branch = branch, color = color,
                        caption = not overview or tracked or branch.main or nearby }
                    if tracked then table.insert(pins, 1, pin) else pins[#pins+1] = pin end
                    occupied[#occupied+1] = { x = x-5, y = y-4, w = 11, h = 10 }
                end
            end
        end
    end
    if not pins then return end
    local labels, pinHits = {}, {}
    for _, pin in ipairs(pins) do
        local captionPlaced = false
        if pin.caption then
            local title = p.tr(pin.branch.title)
            local width = math.min(p.measure(title, "tiny"), 130)
            local lines = HUD.lineCount(p, title, width, "tiny")
            local label = { index = pin.index, pin = pin, title = title, lines = lines, w = width+14, h = lines*11+6 }
            for _, offset in ipairs(labelOffsets) do
                local dx, dy = offset[1], offset[2]
                local nearX = pin.x+(dx == 1 and 9 or dx == -1 and -label.w-9 or -label.w/2)
                label.x = mathx.clamp(nearX, left+2, right-label.w-2)
                label.y = pin.y-label.h/2+dy*(label.h+3)
                if fitsLabel(label, view, occupied) then
                    occupied[#occupied+1], labels[#labels+1] = label, label
                    captionPlaced = true
                    break
                end
            end
        end
        if not captionPlaced then
            pinHits[#pinHits+1] = { index = pin.index, x = pin.x-5, y = pin.y-5, w = 11, h = 11 }
        end
    end
    for _, label in ipairs(labels) do
        local pin = label.pin
        p.line(pin.x, pin.y, mathx.clamp(pin.x, label.x, label.x+label.w),
            mathx.clamp(pin.y, label.y, label.y+label.h), pin.color)
    end
    for _, label in ipairs(labels) do
        p.fill(label.x, label.y, label.w, label.h, 0x2f2441)
        p.fill(label.x, label.y, 2, label.h, label.pin.color)
        HUD.wrap(p, label.x+7, label.y+3, label.title, label.w-14, 11, c.paper, "tiny", label.lines)
    end
    for _, hit in ipairs(pinHits) do labels[#labels+1] = hit end
    return labels
end

local function stroke(p, a, b, u, v, half, color)
    local dx, dy = u-a, v-b
    local length = math.sqrt(dx*dx+dy*dy)
    if length < 0.5 then return end
    local ox, oy = -dy*half/length, dx*half/length
    p.tri(a+ox, b+oy, a-ox, b-oy, u-ox, v-oy, color)
    p.tri(a+ox, b+oy, u-ox, v-oy, u+ox, v+oy, color)
end

local function clipLine(a, b, u, v, view, inset)
    local dx, dy = u-a, v-b
    local lo, hi = 0, 1
    for axis = 1, 2 do
        local origin, delta = a, dx
        local left, right = view[1]+inset, view[3]-inset
        if axis == 2 then
            origin, delta = b, dy
            left, right = view[2]+inset, view[4]-inset
        end
        if math.abs(delta) < 0.001 then
            if origin < left or origin > right then return end
        else
            local first, last = (left-origin)/delta, (right-origin)/delta
            lo, hi = math.max(lo, math.min(first, last)), math.min(hi, math.max(first, last))
            if lo > hi then return end
        end
    end
    return a+lo*dx, b+lo*dy, a+hi*dx, b+hi*dy
end

local function routeLine(p, route, project, half, start, view, dashed, roadInk)
    if not route or #route < 2 then return end
    local _, nextPoint, px, py = Route.progress(route, start.x, start.y)
    local a, b = project(px, py)
    for i = nextPoint, #route do
        local u, v = project(route[i].x, route[i].y)
        local x1, y1, x2, y2 = clipLine(a, b, u, v, view, half+1)
        if x1 and dashed then
            local dx, dy = x2-x1, y2-y1
            local length = math.sqrt(dx*dx+dy*dy)
            if length > 0.5 then
                dx, dy = dx/length, dy/length
                local toEnd = math.sqrt((u-x2)^2+(v-y2)^2)
                for offset = -((length+toEnd)%14), length, 14 do
                    local lo, hi = math.max(0, offset), math.min(length, offset+7)
                    if hi > lo then
                        stroke(p, x1+dx*lo, y1+dy*lo, x1+dx*hi, y1+dy*hi, half, 0x6ca7ca)
                    end
                end
            end
        elseif x1 then
            local ink = roadInk or HUD.routeBlue
            stroke(p, x1, y1, x2, y2, half+0.65, 0x2a4964)
            stroke(p, x1, y1, x2, y2, half, ink)
            p.fill(x2-half, y2-half, 2*half, 2*half, ink)
        end
        a, b = u, v
    end
end

local viewport = { -8, -8, 488, 328 }
local curbInk = 0x9ee8e3

local function curbPin(p, x, y, radius)
    local size = radius*2+1
    p.fill(x-radius, y-radius, size, size, 0x193749)
    p.fill(x-radius, y-radius, size, 1, curbInk)
    p.fill(x-radius, y+radius, size, 1, curbInk)
    p.fill(x-1, y-1, 3, 3, curbInk)
end

function HUD.worldRoute(p, g)
    if not g.route or g.dialogue or g.drone.active or g.routeSpace ~= g.space.map or g.rc and g.rc:focus() then return end
    routeLine(p, g.route, function(x, y) return g.camera:point(x, y) end,
        g.mounted and 1.8 or 1, g.player, viewport, not g.mounted, 0x70b5d8)
    if g.mounted and g.rideApproach then
        local x, y = g.camera:point(g.rideApproach.x, g.rideApproach.y)
        if x >= 5 and x <= 475 and y >= 5 and y <= 315 then curbPin(p, x, y, 5) end
    end
end

function HUD.doorPads(p, g)
    if g.drone.active or g.rc:focus() or g.dialogue or g.jbDemo.reveal then return end
    local function pad(point, radius, exit)
        local x, y = g.camera:point(point[1], point[2])
        if x < -20 or x > 500 or y < -20 or y > 340 then return end
        local near = mathx.distance2(point[1], point[2], g.player.x, g.player.y) <= radius^2
        local color = near and HUD.doorColor or 0x579fae
        p.shade(x-18, y-10, 36, 20, 0x142f41, 65)
        for _, side in ipairs({ -1, 1 }) do
            local u = x+side*18
            p.line(u, y-10, u-side*7, y-10, color)
            p.line(u, y+10, u-side*7, y+10, color)
            p.line(u, y-10, u, y-3, color)
            p.line(u, y+10, u, y+3, color)
        end
        local direction = exit and 1 or -1
        p.tri(x, y+direction*6, x-5, y-direction*2, x+5, y-direction*2, color)
    end
    if g.inside then
        local exit, radius = Entrances.exit(g)
        if exit then pad(exit, radius, true) end
    else
        for _, site in ipairs(Entrances.sites) do
            if site.available(g) then pad(g.map[site.place], site.radius, false) end
        end
    end
end

function HUD.mapWindow(g, full, zoom, center)
    local m = full and g.map or g.room or g.map
    local focus, mode = g:focus()
    local left, top, width, height = 0, 0, m.width, m.height
    if m ~= g.map then return left, top, width, height end
    local cx, cy = focus.x, focus.y
    if full then
        local scale = 2^((zoom or 1)-1)
        width, height = width/scale, height/scale
        if center then cx, cy = center.x, center.y
        elseif g.inside then
            local door = m[g.room.door]
            cx, cy = door[1], door[2]
        end
    else
        width = mode == "bike" and 3264 or mode == "foot" and 2496 or 2112
        local goal = g.route and g.route[#g.route]
        if goal and (mode == "bike" or mode == "foot") then
            local dx, dy = goal.x-cx, goal.y-cy
            local reach = math.max(math.abs(dx), math.abs(dy)*1.5)
            local maxSpan = mode == "bike" and 6144 or 4224
            width = math.min(maxSpan, math.max(width, math.ceil(reach/384)*384+768))
            cx = cx+mathx.clamp(dx*0.35, -width*0.16, width*0.16)
            cy = cy+mathx.clamp(dy*0.35, -width*0.11, width*0.11)
        end
        width, height = math.min(width, m.width), math.min(width*0.6667, m.height)
    end
    left = mathx.clamp(cx-width/2, 0, m.width-width)
    top = mathx.clamp(cy-height/2, 0, m.height-height)
    return left, top, width, height
end

local atlasRegions = {
    { "DOWNTOWN", 870, 230 }, { "EAST RIDGE", 3320, 120 }, { "MEADOW PARK", 3070, 1460 },
    { "CROSSWIND FIELD", 4550, 254 }, { "CEDAR HEIGHTS", 6120, 520 }, { "BASH & BREAK", 4240, 1690 },
    { "SKYNET ARENA", 6020, 1940 }, { "SLATEWASH", 6990, 1470 }, { "SWITCHYARD", 8390, 1800 },
    { "FLOODWAY HARBOR", 3120, 1960 }, { "SASQUATCH MARSH", 1060, 3390 },
    { "COPPER CANYON", 4800, 3270 }, { "SUNCREST FIELD", 7940, 3590 },
}

local atlasRoofs = { academy = 0xa49279, djx = 0x647d91, redtag = 0x917381, warehouse = 0x6b7380,
    shop = 0x738c91, team = 0x657a94, house = 0x7e7a7f, cabin = 0x5b7457, aFrameGarage = 0xa6aeb0 }

local function paintYard(p, yard, project, view)
    local x, y, width, height = table.unpack(yard.bounds)
    local a, b = project(x, y)
    local u, v = project(x+width, y+height)
    if u < view[1] or a > view[3] or v < view[2] or b > view[4] then return end

    local function path(points, half, color)
        for i = 2, #points do
            local ax, ay = project(table.unpack(points[i-1]))
            local bx, by = project(table.unpack(points[i]))
            local x1, y1, x2, y2 = clipLine(ax, ay, bx, by, view, half+1)
            if x1 then stroke(p, x1, y1, x2, y2, half, color) end
        end
    end

    path(yard.drive, 1.8, 0xb2936d)
    if yard.garageTurnout then path(yard.garageTurnout, 1.2, 0xb2936d) end
    for _, fence in ipairs(yard.fences) do path(fence, 0.7, 0x3d302b) end
end

local function paintShoreRoad(map, fill, road, bank)
    if not map.shoreRoad then return end
    local start, center, finish, width = table.unpack(map.shoreRoad)
    local x, y, w, h = table.unpack(map.water)
    local top = center-width/2
    fill(x, y+h, math.min(w, map.outer.creek[1]-x), top-y-h, bank)
    fill(start, top, finish-start, width, road)
end

local function paintRoads(sections, vertical, fill, detailed)
    for _, road in ipairs(sections) do
        local center, span, start, finish = road[1], road[2], road[3], road[4]
        local edge, length = center-span//2, finish-start
        local x, y = vertical and edge or start, vertical and start or edge
        local w, h = vertical and span or length, vertical and length or span
        if detailed then
            local casing, lane = span > 85 and 0x25303b or 0x2f3740, span > 85 and 0x877f70 or 0x6d6c64
            fill(x, y, w, h, casing)
            if vertical then fill(x+10, y, w-20, h, lane) else fill(x, y+10, w, h-20, lane) end
        else
            fill(x, y, w, h, 0x535c67)
        end
    end
end

local function paintAtlas(p, m, fill, project, view, zoom)
    local left, top, right, bottom = table.unpack(view)
    local function area(bounds, color, edge)
        if not bounds then return end
        local x, y, w, h = table.unpack(bounds)
        fill(x, y, w, h, edge)
        fill(x+17, y+17, w-34, h-34, color)
    end
    local outer, county = m.outer, m.county
    area(outer.airfield, 0x3e5253, 0x445c5a)
    area(outer.cedar, 0x42594a, 0x536252)
    area(outer.quarry, 0x5a5143, 0x665948)
    area(county.marsh, 0x3e564c, 0x476156)
    area(county.breakwater, 0x4f5954, 0x5a665d)
    area(county.canyon, 0x564b41, 0x625749)
    area(county.switchyard, 0x4d4d55, 0x5a5962)
    area(county.suncrest, 0x505944, 0x60664f)
    area(m.meadowField, 0x455f46, 0x547054)
    area(m.arenaField, 0x445158, 0x56616b)
    area(m.freestyleField, 0x4c5548, 0x5d634e)
    area(m.golfGrounds, 0x4c674d, 0x5c755b)
    for _, block in ipairs(m.blocks) do
        fill(block[1], block[2], block[3], block[4], 0x454b51)
    end
    for _, park in ipairs(m.parks) do area(park, 0x54725b, 0x64806a) end
    area(m.commonGround.bounds, 0x6a9a76, 0x527e69)
    paintRoads(m.roads.vertical, true, fill, true)
    paintRoads(m.roads.horizontal, false, fill, true)
    for _, water in ipairs(county.ponds) do area(water, 0x245571, 0x46706d) end
    for _, water in ipairs({ outer.creek, m.water }) do
        local x, y, w, h = table.unpack(water)
        fill(x-7, y-7, w+14, h+14, 0x4f7779)
        fill(x, y, w, h, 0x204f6c)
    end
    paintShoreRoad(m, fill, 0x6d6c64, 0x6c8278)
    for _, deck in ipairs({ outer.bridge, outer.southBridge }) do
        fill(deck[1], deck[2], deck[3], deck[4], 0xa99981)
        fill(deck[1], deck[2]+16, deck[3], deck[4]-32, 0xc2ad85)
    end
    for _, pier in ipairs(m.piers) do fill(pier[1], pier[2], pier[3], pier[4], 0x8c8078) end
    local runway = outer.runway
    fill(runway[1], runway[2], runway[3], runway[4], 0x737b82)
    runway = m.rcTracks.rcRidgePlane.runway
    fill(runway[1], runway[2], runway[3], runway[4], 0x737b82)
    if zoom > 1 then
        for _, walk in ipairs(m.walkways) do fill(walk[1], walk[2], walk[3], walk[4], 0x9c917d) end
    end
    if zoom >= 3 and m.jbYard then paintYard(p, m.jbYard, project, view) end
    for _, b in ipairs(m.buildings) do
        if not b.hidden then
            if b.landmark then
                local x, y = project(b.x+b.w/2, b.y+b.d/2)
                if x >= left+5 and x <= right-5 and y >= top+5 and y <= bottom-5 then
                    p.fill(x-2, y-2, 4, 4, b.feature == "fountain" and 0x8cb9bf or 0xbfa684)
                end
            elseif not b.feature or zoom > 1 then
                if zoom > 1 then fill(b.x+8, b.y+8, b.w, b.d, 0x2f3941) end
                fill(b.x, b.y, b.w, b.d, atlasRoofs[b.style] or 0x717c83)
            end
        end
    end
    for _, region in ipairs(atlasRegions) do
        local x, y = project(region[2], region[3])
        local name = p.tr(region[1])
        local width = p.measure(name, "tiny")
        if x-width/2 > left+5 and x+width/2 < right-6 and y > top+5 and y < bottom-16 then
            p.text(x-width/2, y, name, 0xadc0b9, "tiny")
        end
    end
    local px, py = project(table.unpack(m.commonGround.waypoint))
    if px >= left+5 and px <= right-5 and py >= top+5 and py <= bottom-5 then
        p.fill(px-3, py-3, 6, 6, 0x243c3b)
        p.fill(px-2, py-2, 4, 4, 0x92c89a)
        if zoom >= 3 then
            local name = p.tr(m.commonGround.name)
            if px+7+p.measure(name, "tiny") < right-6 then p.text(px+7, py-5, name, 0xa8dbac, "tiny") end
        end
    end
    p.fill(right-28, top+4, 24, 29, 0x26383e)
    p.text(right-18, top+5, "N", 0xd7cfad, "tiny")
    p.tri(right-16, top+16, right-21, top+26, right-16, top+23, 0xd7cfad)
    p.tri(right-16, top+16, right-11, top+26, right-16, top+23, 0x9caa9b)
end

local function paintMinimap(m, fill)
    if m.campaignAreas then
        for _, area in pairs(m.campaignAreas) do fill(area[1], area[2], area[3], area[4], 0x48565c) end
    end
    if m.county then
        for _, site in ipairs({ m.county.marsh, m.county.breakwater, m.county.canyon,
            m.county.switchyard, m.county.suncrest }) do
            fill(site[1], site[2], site[3], site[4], 0x3a494a)
        end
    end
    paintRoads(m.roads.vertical, true, fill, false)
    paintRoads(m.roads.horizontal, false, fill, false)
    local parkX, parkY, parkWidth, parkHeight = table.unpack(m.commonGround.bounds)
    fill(parkX, parkY, parkWidth, parkHeight, 0x64866d)
    if m.outer then
        local creek = m.outer.creek
        fill(creek[1], creek[2], creek[3], creek[4], 0x254962)
        for _, deck in ipairs({ m.outer.bridge, m.outer.southBridge }) do
            fill(deck[1], deck[2], deck[3], deck[4], 0x879092)
        end
    end
    if m.county then
        for _, pond in ipairs(m.county.ponds) do fill(pond[1], pond[2], pond[3], pond[4], 0x254962) end
        local runway = m.rcTracks.rcRidgePlane.runway
        fill(runway[1], runway[2], runway[3], runway[4], 0x686a72)
    end
    for _, block in ipairs(m.blocks) do fill(block[1], block[2], block[3], block[4], 0x72636c) end
    for _, park in ipairs(m.parks) do fill(park[1], park[2], park[3], park[4], 0x45685f) end
    for _, b in ipairs(m.buildings) do
        if not b.hidden then fill(b.x, b.y, b.w, b.d, 0x404454) end
    end
    local water = m.water
    if water then fill(water[1], water[2], water[3], water[4], 0x254962) end
    paintShoreRoad(m, fill, 0x535c67, 0x657972)
end

function HUD.map(p, g, x, y, w, h, full, zoom, center)
    local m = full and g.map or g.room or g.map
    local focus, mode = g:focus()
    local left, top, width, height = HUD.mapWindow(g, full, zoom, center)
    local right, bottom = left+width, top+height
    local zx, zy = w/width, h/height
    local function project(ax, ay) return x+(ax-left)*zx, y+(ay-top)*zy end
    local function fill(ax, ay, aw, ah, color)
        if ax+aw <= left or ax >= right or ay+ah <= top or ay >= bottom then return end
        local a, b = project(ax, ay)
        local u, v = math.min(a+aw*zx, x+w), math.min(b+ah*zy, y+h)
        a, b = math.max(x, a), math.max(y, b)
        if u > a and v > b then p.fill(a, b, u-a, v-b, color) end
    end
    local function point(ax, ay, color)
        local a, b = project(ax, ay)
        if a >= x+3 and a <= x+w-3 and b >= y+3 and b <= y+h-3 then dot(p, a, b, color) end
    end
    local function active(ax, ay, color)
        local a, b = project(ax, ay)
        local inside = a >= x+7 and a <= x+w-7 and b >= y+7 and b <= y+h-7
        if inside then
            p.fill(a-5, b-5, 11, 11, c.black)
            p.line(a-5, b, a-2, b, color)
            p.line(a+2, b, a+5, b, color)
            p.line(a, b-5, a, b-2, color)
            p.line(a, b+2, a, b+5, color)
            p.fill(a-1, b-1, 3, 3, color)
        elseif not full or (zoom or 1) > 1 then
            local centerX, centerY = x+w*0.5, y+h*0.5
            local dx, dy = a-centerX, b-centerY
            local scale = math.min((w*0.5-8)/math.max(1, math.abs(dx)), (h*0.5-8)/math.max(1, math.abs(dy)), 1)
            local length = math.sqrt(dx*dx+dy*dy)
            if length < 1 then return end
            dx, dy = dx/length, dy/length
            a, b = centerX+(a-centerX)*scale, centerY+(b-centerY)*scale
            p.tri(a+dx*6, b+dy*6, a-dx*4-dy*5, b-dy*4+dx*5, a-dx*4+dy*5, b-dy*4-dx*5, c.black)
            p.tri(a+dx*4, b+dy*4, a-dx*2-dy*3, b-dy*2+dx*3, a-dx*2+dy*3, b-dy*2-dx*3, color)
        else
            dot(p, mathx.clamp(a, x+4, x+w-4), mathx.clamp(b, y+4, y+h-4), color)
        end
    end
    local view = { x, y, x+w, y+h }
    p.fill(x, y, w, h, full and 0x334542 or 0x25363e)
    if m == g.map then
        if full then paintAtlas(p, m, fill, project, view, zoom or 1)
        else paintMinimap(m, fill) end
        point(m.parkFlightPad[1], m.parkFlightPad[2], c.blue)
        if g.state.story == 5 then
            for _, key in ipairs({ "chase", "usb", "megaMall", "jbHouse", "meadowArena", "voltBison",
                "outerArena", "rcCar", "rcPlane", "rcCrawler", "rcSprint", "rcRidgePlane",
                "rcBreakwater", "faaHq", "djxHq", "freestyleTrail", "floodwayHarbor", "skatePark", "cameraPlaza", "djxDemoBlock", "rangerPost",
                "recordsDoor", "stormPad", "calderPad", "manifestPier", "stormLab", "faaStaging", "faaCorner" }) do
                local site = m[key]
                if site and g:locationKnown(key) then point(site[1], site[2], 0x84a3b7) end
            end
            for _, place in ipairs(campaign.places) do
                local site = m[place[1]]
                if g:locationKnown(place[1]) then point(site[1], site[2], 0xc2a0ae) end
            end
        end
    else
        p.fill(x+4, y+4, w-8, h-8, 0x7b6863)
        for _, b in ipairs(m.buildings) do
            fill(b.x, b.y, b.w, b.d, 0x463e4e)
        end
    end
    if m == g.routeSpace and (mode == "bike" or mode == "foot") then
        routeLine(p, g.route, project, full and 2 or 1.55, g.player, view)
    elseif m == g.space.map and focus ~= g.player and not g.drone.returning then
        local gates, index = g.rc:gates()
        if not gates then gates, index = Course.forMission(g, g:mission()) end
        if index then
            local function leg(step, color)
                local points = Course.guideFor(g, gates, step)
                if not points then return end
                local a, b = project(points[1].x, points[1].y)
                for i = 2, #points do
                    local u, v = project(points[i].x, points[i].y)
                    local sx, sy, tx, ty = clipLine(a, b, u, v, view, 2)
                    if sx then stroke(p, sx, sy, tx, ty, 1.15, color) end
                    a, b = u, v
                end
            end
            local nextIndex = index < #gates and index+1 or gates.closed and 1
            if nextIndex then leg(nextIndex, 0x577b8c) end
            leg(index, HUD.routeBlue)
        end
    end
    local px, py = g.player.x, g.player.y
    if full and g.inside then
        local door = g.map[g.room.door]
        px, py = door[1], door[2]
    end
    local mission = g:mission()
    local tx, ty = g:target(mission)
    local gx, gy, _, _, kind = g:destination(mission)
    if g.drone.returning then tx, ty, gx, gy = nil, nil, nil, nil end
    if full and g.inside then
        local dest = g.map[mission.place] or g.map[g.room.door]
        if tx then tx, ty = dest[1], dest[2] end
        if gx then
            local goal = kind == "talk" and g.map[g.missions:conversation().place]
                or kind == "waypoint" and g.waypoint or dest
            gx, gy = goal[1], goal[2]
        end
    end
    if tx and (tx ~= gx or ty ~= gy) then point(tx, ty, c.orange) end
    if gx then
        active(gx, gy, kind == "talk" and HUD.talkPurple or kind == "waypoint" and HUD.routeBlue or c.gold)
    end
    local curb = g.mounted and m == g.routeSpace and g.rideApproach
    if curb then
        local a, b = project(curb.x, curb.y)
        if a >= x+4 and a <= x+w-4 and b >= y+4 and b <= y+h-4 then
            if gx then
                local goalX, goalY = project(gx, gy)
                if math.abs(a-goalX) < 8 and math.abs(b-goalY) < 8 then
                    local offset = a <= goalX and -8 or 8
                    if a+offset < x+4 or a+offset > x+w-4 then offset = -offset end
                    a = a+offset
                end
            end
            curbPin(p, a, b, 3)
        end
    end
    point(px, py, (focus == g.player or g.drone.returning) and c.paper or 0x8da5b0)
    if focus ~= g.player and not (full and g.inside) then point(focus.x, focus.y, c.mint) end
    local function door(ax, ay)
        local a, b = project(ax, ay)
        if a >= x+4 and a < x+w-4 and b >= y+5 and b < y+h-5 then
            HUD.doorPin(p, a, b, ax == gx and ay == gy)
        end
    end
    if m == g.map then
        local occupied
        if full then
            occupied = { { x = x+w/2-8, y = y+h/2-8, w = 16, h = 16 },
                { x = x+w-28, y = y+4, w = 24, h = 29 } }
            local function protect(ax, ay, padding)
                if not ax then return end
                local a, b = project(ax, ay)
                occupied[#occupied+1] = { x = a-padding, y = b-padding, w = 2*padding, h = 2*padding }
            end
            protect(px, py, 4)
            protect(tx, ty, 5)
            protect(gx, gy, 6)
            if curb then protect(curb.x, curb.y, 9) end
            for _, site in ipairs(Entrances.sites) do
                if site.available(g) then protect(m[site.place][1], m[site.place][2], 5) end
            end
        end
        local labels = mapTalks(p, g, view, project, full, occupied, (zoom or 1) == 1)
        for _, site in ipairs(Entrances.sites) do
            local location = g.map[site.place]
            if site.available(g) then door(location[1], location[2]) end
        end
        return labels
    else
        local exit = Entrances.exit(g)
        if exit then door(exit[1], exit[2]) end
    end
end

local function worldPin(p, x, y, color)
    p.tri(x, y-7, x+7, y, x, y+7, c.black)
    p.tri(x, y-7, x-7, y, x, y+7, c.black)
    p.tri(x, y-5, x+5, y, x, y+5, color)
    p.tri(x, y-5, x-5, y, x, y+5, color)
end

local function marker(p, g, x, y, z, name, kind, arrowOnly)
    local focus = g:focus()
    local distance = math.sqrt(mathx.distance2(x, y, focus.x, focus.y))
    local camera = g.camera
    local project = z and camera.raisedPoint or camera.point
    local a, b = project(camera, x, y, z)
    -- A gate already fills its own opening. The arrow only leads to an obscured gate.
    local natural = g.expansion.run and g.expansion.run.job.freestyle
    local mapBottom = g.hudMapBottom or HUD.mapBottom
    local mapLeft = HUD.minimapSize(g)
    local belowMap = a < mapLeft or b > mapBottom
    if z and not natural and a >= 26 and a <= 450 and b >= 50 and b <= 258 and belowMap then return end
    local color = kind == "talk" and HUD.talkPurple
        or (kind == "enter" or kind == "exit") and HUD.doorColor or HUD.routeBlue
    local onscreen = a >= 17 and a <= 459 and b >= 41 and b <= 258 and belowMap
    if onscreen then
        local px, py = camera:point(focus.x, focus.y)
        if not arrowOnly or math.abs(a-px) > 17 or math.abs(b-py) > 24 then worldPin(p, a, b, color) end
        if arrowOnly then return end
    end
    local flying = g.drone.active or g.rc:focus()
    local u, v = mathx.clamp(a, 22, 456), mathx.clamp(b-9, flying and 90 or 38, 249)
    if u >= mapLeft-12 and v < mapBottom then v = mapBottom+10 end
    local dx, dy = a-u, b-9-v
    local mag = math.sqrt(dx*dx+dy*dy)
    if mag > 1 then
        dx, dy = dx/mag, dy/mag
    else
        dx, dy = 0, 1
    end
    p.tri(u-dx*3-dy*7, v-dy*3+dx*7, u+dx*9, v+dy*9, u-dx*3+dy*7, v-dy*3-dx*7, c.black)
    p.tri(u-dy*5, v+dx*5, u+dx*7, v+dy*7, u+dy*5, v-dx*5, color)
    if arrowOnly then return end
    local caption = name and p.tr(name) or Units.distance(distance, g.state.units)
    local width = math.min(158, p.measure(caption, "tiny")+12)
    local labelX = u+10
    if (v < mapBottom+9 and labelX+width > mapLeft) or labelX+width > 470 then
        labelX = math.max(8, u-width-10)
    end
    local lines = HUD.lineCount(p, caption, width-10, "tiny")
    local top, height = v-9, 5+12*lines
    if not flying then
        local px, py = camera:point(focus.x, focus.y)
        if labelX < px+20 and labelX+width > px-20 and top < py+12 and top+height > py-24 then return end
    end
    HUD.box(p, labelX, top, width, height)
    HUD.wrap(p, labelX+5, v-6, caption, width-10, 12, color, "tiny", lines)
end

local function checkpointPointer(p, g, x, y, z, footer, targetHeight)
    local camera = g.camera
    local a, b
    if targetHeight then a, b = camera:point(x, y, targetHeight)
    elseif g.room and g.room.virtualGates then a, b = camera:point(x, y)
    else a, b = camera:raisedPoint(x, y, z or 0) end
    local top, bottom = math.max(92, g.hudMapBottom+8), footer-23
    if bottom-top < 2 then return end
    if a >= 18 and a <= 462 and b >= top and b <= bottom then return end

    local centerY = mathx.clamp(160, top+1, bottom-1)
    local dx, dy = a-240, b-centerY
    local side = math.abs(dx)/222
    local vertical = dy < 0 and -dy/(centerY-top) or dy/(bottom-centerY)
    local scale = math.max(side, vertical)
    local u, v = 240+dx/scale, centerY+dy/scale
    if side >= vertical then v = math.max(top, v-12) end
    local length = math.sqrt(dx*dx+dy*dy)
    dx, dy = dx/length, dy/length

    -- Offset the chevron from the line at the sides of the display.
    local color = g.room == g.map.mallInterior and 0xffa994 or HUD.routeBlue
    local tailX, tailY, tipX, tipY = u-dx*4, v-dy*4, u+dx*5, v+dy*5
    p.tri(tailX-dy*5, tailY+dx*5, tipX+dx*2, tipY+dy*2, tailX+dy*5, tailY-dx*5, c.black)
    p.line(tailX-dy*3, tailY+dx*3, tipX, tipY, color)
    p.line(tailX+dy*3, tailY-dx*3, tipX, tipY, color)
end

local function worldLabel(p, game, x, y, label, color, below)
    local u, v = game.camera:point(x, y)
    if u < 10 or u > 470 or v < 0 or v > 320 then return false end
    local width = math.min(158, p.measure(label, "tiny")+12)
    local left = mathx.clamp(u-width/2, 8, 472-width)
    local lines = HUD.lineCount(p, label, width-10, "tiny")
    local height = 5+12*lines
    local top = below and v+18 or v-23-height
    local px, py = game.camera:point(game.player.x, game.player.y)
    if left < px+14 and left+width > px-14 and top < py+8 and top+height > py-24 then
        local offset = px < 240 and px+18 or px-width-18
        left = mathx.clamp(offset, 8, 472-width)
    end
    if top < HUD.topBottom or top+height > (game.hudFooterY or 277)
        or left+width >= HUD.minimapSize(game) and top < (game.hudMapBottom or HUD.mapBottom) then
        return false
    end
    HUD.box(p, left, top, width, height, color)
    HUD.wrap(p, left+5, top+2, label, width-10, 12, color, "tiny", lines)
    p.line(mathx.clamp(u, left, left+width), below and top or top+height, u, below and v+12 or v-12, color)
    return true
end

function HUD.actionPrompt(binding, label)
    return binding .. " - " .. label
end

function HUD.bikeTrialHint(p, controls)
    local device = controls.device
    return p.tr(device == "keyboard" and "First ride - Move with WASD."
        or device == "gamepad" and "First ride - Move with either stick."
        or "First ride - Move with the right stick.")
end

function HUD.mapControls(p, controls)
    local t, switch = p.tr, controls.map
    if not switch then return t("Open Map from Pause.") end
    if controls.momentaryMap then return HUD.actionPrompt(switch, t("Toggle city map")) end
    return HUD.actionPrompt(switch .. " DOWN", t("Open city map")),
        HUD.actionPrompt(switch .. " UP", t("Close map"))
end

function HUD.flightControls(p, controls)
    local t, action = p.tr, controls.action
    if not controls.launchSwitch then
        return t("Launch from Drone backpack."), HUD.actionPrompt(action, t("Return + land"))
    end
    return HUD.actionPrompt(controls.launchFlight, t("Launch drone")),
        HUD.actionPrompt(controls.returnFlight, t("Return + land"))
end

local function travelLabels(p, g, action, role, tx, ty)
    local shown
    if g.inside then
        local exit = Entrances.exit(g)
        if exit then
            shown = worldLabel(p, g, exit[1], exit[2], p.tr("Exit"), HUD.doorColor)
                and tx == exit[1] and ty == exit[2]
        end
    else
        for _, site in ipairs(Entrances.sites) do
            if site.available(g) then
                local point = g.map[site.place]
                local ready = action == site.action and (not site.role or role == site.role)
                local name = p.tr(site.doorName or site.name)
                local label = ready and name or string.format(p.tr("%s Door"), name)
                if worldLabel(p, g, point[1], point[2], label, HUD.doorColor, site.labelBelow)
                    and tx == point[1] and ty == point[2] then
                    shown = true
                end
            end
        end
        local playground = g.map.parkPlayground
        if tx == playground[1] and ty == playground[2] then
            local interacting = action == "encounter" and role == "parkPlayground"
            if interacting or worldLabel(p, g, tx, ty, p.tr("/r/fpv Playground"), HUD.talkPurple) then shown = true end
        end
    end
    return shown
end

function HUD.dialoguePortrait(g)
    local data = g.dialogue
    local line = data and data.lines[data.line]
    local character = line and content.people[line[1]]
    return character and ("p_" .. character.portrait .. "0")
end

function HUD.dialogue(p, g, controls, theme, retained)
    local data = g.dialogue
    local line = data.lines[data.line]
    local character = content.people[line[1]]
    local tint = theme or character.color
    local name = p.tr(character.preserveCase and character.name or string.upper(character.name))
    local speech = p.tr(line[2])
    local size, step = "normal", 16
    local count = HUD.lineCount(p, speech, 354, size)
    if count > 9 then
        size, step = "small", 13
        count = HUD.lineCount(p, speech, 354, size)
    end
    local height = math.max(76, 43+count*step, retained and retained.height or 0)
    local top = 309-height
    if line[3] == "newsBreak" and not retained then
        local live = p.tr("SPIDER / LIVE")
        HUD.box(p, 12, top-23, p.measure(live, "tiny")+16, 17, c.red)
        p.text(20, top-20, live, c.red, "tiny")
    end
    HUD.box(p, 12, top, 455, height, tint)
    local drawn = not retained and p.bitmap("p_" .. character.portrait .. "0", 20, top+8, 87)
    if retained then
        retained.height, retained.portraitY = height, top+8
    elseif not drawn then
        p.fill(20, top+8, 56, 57, 0x242b3c)
        p.fill(20, top+8, 2, 57, tint)
        p.fill(38, top+20, 19, 22, 0x52556b)
        p.tri(30, top+61, 66, top+61, 48, top+39, 0x52556b)
    end
    p.text(90, top+5, name, tint, "normal")
    if retained and line[3] == "newsBreak" then
        local live = p.tr("SPIDER / LIVE")
        p.text(450-p.measure(live, "tiny"), top+9, live, c.red, "tiny")
    end
    HUD.wrap(p, 90, top+23, speech, 354, step, c.paper, size, count)
    local action = line.action or (data.line == #data.lines and "FINISH" or "CONTINUE")
    local hint = HUD.actionPrompt(controls.action, p.tr(action))
    p.text(90, 292, hint, c.dim, "tiny")
    local tag = data.line .. "/" .. #data.lines
    p.text(454-p.measure(tag, "tiny"), 292, tag, tint, "tiny")
end

local function meter(p, x, y, w, ratio, color)
    p.fill(x, y, w, 4, c.line)
    if ratio > 0 then p.fill(x, y, math.max(1,w*ratio), 4, color) end
end

function HUD.speechBounds(p, bubble, g)
    local camera = g.camera
    local a, b = camera:point(bubble.actor.x, bubble.actor.y)
    if a <= 16 or a >= 460 or b <= 77 or b >= 262 then return end
    local speech = p.tr(bubble.text)
    if not bubble.rows or speech ~= bubble.speech then
        bubble.rows = {}
        local count, width = layout(p, speech, 176, "tiny", math.huge, bubble.rows)
        bubble.count, bubble.width, bubble.speech = count, width+14, speech
    end
    local width, height = bubble.width, 7+bubble.count*13
    local y = b-28-height
    if y < 32 then return end
    local rightEdge = y < (g.hudMapBottom or HUD.mapBottom) and HUD.minimapSize(g)-6 or 472
    local x = mathx.clamp(a-width/2, 8, rightEdge-width)
    local focus, mode = g:focus()
    local project = mode == "drone" and g.inside and camera.raisedPoint or camera.point
    local fx, fy = project(camera, focus.x, focus.y, mode == "drone" and focus.z or 0)
    local crossesPilot = y < fy+14 and y+height > fy-28
    if crossesPilot and x < fx+22 and x+width > fx-22 then
        local left, right = fx-22-width, fx+22
        if left >= 8 and (a < fx or right+width > rightEdge) then x = left
        elseif right+width <= rightEdge then x = right
        else return end
    end
    local sign = g.hudStorefront
    if sign and x < sign.right and x+width > sign.left
        and y < sign.bottom and y+height+5 > sign.top then
        local leftEdge = crossesPilot and math.min(sign.left-4, fx-22) or sign.left-4
        local nextRight = crossesPilot and math.max(sign.right+4, fx+22) or sign.right+4
        if leftEdge-width >= 8 and (a < sign.left or nextRight+width > rightEdge) then x = leftEdge-width
        elseif nextRight+width <= rightEdge then x = nextRight
        else return end
    end
    local tail = mathx.clamp(a, x+6, x+width-6)
    return x, y, width, height, tail
end

local function speechBubble(p, bubble, g)
    local x, y, width, height, tail = HUD.speechBounds(p, bubble, g)
    if not x then return end
    HUD.box(p, x, y, width, height, bubble.alarm and c.red or nil)
    p.tri(tail-4, y+height-1, tail+4, y+height-1, tail, y+height+5, c.ink)
    for i = 1, bubble.count do p.text(x+7, y+3+(i-1)*13, bubble.rows[i], c.paper, "tiny") end
end

local function pilotStatus(p, state)
    local x, y, menuWidth, height = 8, 6, 25, 23
    local economy = string.format(p.tr("$%d    %d SUBS"), state.cash, state.subs)
    local economyWidth = math.ceil(p.measure(economy, "small"))
    local level = p.radioBatteryLevel and p.radioBatteryLevel()
    local visible = type(level) == "number" and level >= 0 and level <= 1
    local labelWidth = visible and math.ceil(p.measure("TX", "tiny")) or 0
    local batteryWidth = visible and labelWidth+41 or 0
    local contentX = x+menuWidth+batteryWidth+8
    local width = menuWidth+batteryWidth+economyWidth+16
    p.fill(x, y, width, height, 0x17243a)
    p.fill(x, y, menuWidth, height, 0x25334d)
    p.fill(x+menuWidth, y+4, 1, height-8, 0x48607b)
    for i = 0, 2 do p.fill(x+7, y+6+i*4, 11, 2, c.paper) end
    if visible then
        local color = level < 0.12 and c.red or level < 0.30 and c.gold or c.mint
        local tx = x+menuWidth+8
        p.text(tx, y+5, "TX", c.muted, "tiny")
        local cell = tx+labelWidth+5
        p.fill(cell, y+7, 19, 10, color)
        p.fill(cell+1, y+8, 17, 8, 0x17243a)
        p.fill(cell+19, y+10, 2, 4, color)
        if level > 0 then p.fill(cell+2, y+9, math.max(1, math.floor(level*15+0.5)), 6, color) end
        p.fill(contentX-7, y+4, 1, height-8, 0x48607b)
    end
    HUD.wrap(p, contentX, y+4, economy, economyWidth+0.5, 14, c.mint, "small", 1)
    return x+width, y+height, x, x+menuWidth
end

local function rcStatus(p, g, craft, mode, controls)
    local run, tr = g.rc.run, p.tr
    local plane, crawler = mode == "rcPlane", mode == "rcCrawler"
    local ready = controls.device == "gamepad" and "CENTER LEFT STICK" or "THROTTLE DOWN"
    local power = run.throttleReady == false and tr(ready) or craft.braking and tr("BRAKE")
        or string.format(tr("POWER %d%%"), math.floor(craft.throttle*100))
    local speed = Units.speed(math.abs(craft.speed), g.state.units)
    if craft.stall then speed = tr("STALL") .. "  " .. speed
    elseif craft.slip then speed = tr("TIRE SLIP") .. "  " .. speed end
    local tint = craft.stall or craft.slip
    local gate = run.layout.gates[run.gate]
    local second, third
    if plane then
        local altitude = tr("ALT") .. " " .. Units.distance(craft.z, g.state.units)
        if run.approach and not run.landing then
            speed = speed .. " / " .. tr("MAX") .. " " .. Units.speed(run.approach.maxSpeed, g.state.units)
            tint = tint or craft.speed > run.approach.maxSpeed
        end
        if craft.airborne and gate then
            second = altitude .. " / " .. tr("ARCH") .. " " .. Units.distance(gate[3], g.state.units)
            tint = tint or craft.z < gate[6] or craft.z > gate[7]
        else
            second = altitude .. " / " .. power
        end
        local wx, wy = run.windX, run.windY
        local wind = math.sqrt(wx*wx+wy*wy)
        third = wind < 1 and tr("WIND CALM") or
            string.format(tr("WIND %s %s"), tr(bearing(wx, wy)), Units.speed(wind, g.state.units))
    else
        second = power
        if crawler then
            third = gate and gate[6] > 0 and tr("SLAB") .. " " .. Units.distance(gate[6], g.state.units)
                or string.format(tr("GRIP %d%%"), math.floor(craft.grip*100))
        elseif run.job.medal then
            third = tr(craft.grip >= 0.99 and "BLACKTOP" or craft.grip >= 0.67 and "GRAVEL" or "OFF TRACK")
        end
    end
    return speed, second, third, tint
end

local function flightPressure(p, g, x, statusBottom)
    local tr, expansion = p.tr, g.expansion.run
    local watchHeat, watchLabel, warning = g.airspace:status(g.elapsed)
    local heat, pressure = g.expansion:status()
    if not heat then heat, pressure = watchHeat, watchLabel end
    if warning and heat < 3 and not (expansion and expansion.alarm) then
        local label = tr("THE FAA IS WATCHING")
        local y = math.max(27, statusBottom+2)
        local limit = HUD.minimapSize(g)-x-32
        local size, textWidth = "normal", p.measure(label, "normal")
        if textWidth > limit then size, textWidth = "small", p.measure(label, "small") end
        local count = textWidth > limit and HUD.lineCount(p, label, limit, size) or 1
        local width, height = math.min(limit, textWidth)+27, 19+(count-1)*13
        p.fill(x+1, y+1, width, height, c.black)
        p.fill(x, y, width, height, 0xff626b)
        p.fill(x+1, y+1, width-2, height-2, 0x37121c)
        p.fill(x+3, y+3, 15, height-6, 0x791f31)
        local eye = y+math.floor(height/2)
        p.tri(x+5, eye, x+10, eye-4, x+16, eye, 0xffc7c6)
        p.tri(x+5, eye, x+16, eye, x+10, eye+4, 0xffc7c6)
        p.fill(x+9, eye-2, 3, 5, 0x37121c)
        if count == 1 then p.text(x+21, y+2, label, 0xffeeeb, size)
        else HUD.wrap(p, x+21, y+2, label, limit, 13, 0xffeeeb, size, count) end
    elseif heat then
        local y = math.max(30, statusBottom+5)
        local label = tr(pressure)
        if expansion and expansion.alarm and not expansion.closed then
            label = string.format(tr("ALARM %.0fs"), math.max(0, expansion.job.deadline-expansion.alarm))
        end
        local width = p.measure(label, "tiny")+15
        HUD.box(p, x, y, width, 23, heat >= 4 and c.red or c.orange)
        p.text(x+7, y+3, label, c.paper, "tiny")
        meter(p, x+7, y+16, width-14, heat/5, heat >= 4 and c.red or c.orange)
    end
end

local function runTelemetry(p, g, mission, mode, focus, controls)
    local tr, d, rc, expansion = p.tr, g.drone, g.rc.run, g.expansion.run
    local entries = {}
    if d.active then
        local battery = string.format(tr("BATT %d%%"), math.ceil(d.battery*100))
        local batteryColor = d.warning == 2 and c.red or d.warning == 1 and c.orange or c.mint
        entries[1] = { battery, batteryColor, d.battery, reserve = d.returnReserve }
        if g.jbDemo.trial then entries[#entries+1] = { tr(string.upper(d.spec.name)), c.muted } end
        local linkColor = d.signal <= Flight.linkCritical and c.red or d.signal <= Flight.linkCaution and c.orange or c.mint
        entries[#entries+1] = { tr("SIG") .. " " .. math.ceil(d.signal*100) .. "%", linkColor, d.signal }
        if d.returning then
            entries[#entries+1] = { tr("AUTO RETURN"), c.gold }
            return entries
        end
    elseif rc then
        local speed, detail, extra, trouble = rcStatus(p, g, focus, mode, controls)
        entries[1] = { speed, trouble and c.orange or c.paper }
        entries[2] = { detail, trouble and c.orange or c.paper }
        if extra then entries[3] = { extra, c.muted } end
    else return end

    local lap, laps = Course.raceStatus(g)
    if mission.total and d.active then
        local station = expansion and expansion.job.station
        local takes = expansion and (expansion.job.follow or expansion.job.flyby)
        local format = station == "relay" and "%d / %d CHECK-INS" or station == "drop" and "%d / %d DROPS"
            or takes and "%d / %d TAKES" or "%d / %d CAPTURED"
        local label = string.format(tr(format), mission.completed, mission.total)
        entries[#entries+1] = { label, (mission.inFrame or mission.completed == mission.total) and c.mint or c.gold, mission.shotMeter }
    elseif lap then
        local label = string.format(tr("LAP %d/%d"), math.min(lap, laps), laps)
        entries[#entries+1] = { label, c.gold }
        if expansion and expansion.job.qualify then
            local seconds = math.max(0, math.ceil(expansion.job.qualify-expansion.time))
            entries[#entries+1] = { string.format(tr("QUALIFY %ds"), seconds), c.gold }
        end
    elseif d.active and expansion then
        if expansion.rival then
            local score, target = g.clip:score("landed"), expansion.job.duel.score
            local line = string.format(tr("RAD %d / BEAT %d"), score, target)
            entries[#entries+1] = { line, score > target and c.mint or c.gold }
            entries[#entries+1] = { tr(expansion.framing and "ALIGNED" or "AIM"), c.muted }
        elseif expansion.job.gap and mission.gate and not expansion.gapOpened then
            local ready = not expansion.gapRetry and (mission.shotMeter or 0) >= 1
            local label = expansion.gapRetry and "RESET THE LINE" or not ready and "RUN-UP"
                or expansion.framing and "ENTRY READY" or "AIM CAMERA"
            entries[#entries+1] = { tr(label), ready and expansion.framing and c.mint or c.gold, mission.shotMeter }
        elseif d.manualCamera or mission.shotMeter then
            local onTarget = mission.inFrame or expansion.framing and not expansion.job.follow
            local label = expansion.job.station and (onTarget and "HOLD STEADY" or "CENTER AND SLOW")
                or (onTarget and "CAMERA ALIGNED" or "AIM CAMERA")
            label = tr(label)
            if expansion.job.shots then label = label .. string.format(" %d/%d", expansion.shot, expansion.job.shots) end
            entries[#entries+1] = { label, onTarget and c.mint or c.gold, mission.shotMeter }
        end
    end
    local clip = g.clip
    if d.active and clip and clip.freeFlight then
        local required = clip:uploadSeconds()
        local recorded = math.min(required, math.floor(clip:recordingSeconds()+1e-6))
        entries[#entries+1] = { string.format(tr("CLIP %d/%ds"), recorded, required), recorded == required and c.mint or c.gold }
    end
    return entries
end

local function statusPanel(p, left, top, right, entries)
    local start, available = left+6, right-left-12
    local x, y, rowHeight, width = 0, 0, 12, 0
    for _, item in ipairs(entries) do
        local w = math.ceil(math.min(p.measure(item[1], "tiny"), available))
        if x > 0 and x+w > available then x, y, rowHeight = 0, y+rowHeight+2, 12 end
        local rows = HUD.lineCount(p, item[1], w+0.5, "tiny")
        item.x, item.y, item.width, item.rows = x, y, w, rows
        width = math.max(width, x+w)
        rowHeight = math.max(rowHeight, rows*12+(item[3] and 4 or 0))
        x = x+w+11
    end
    local height = math.max(23, y+rowHeight+9)
    p.fill(left, top, width+12, height, 0x17243a)
    for _, item in ipairs(entries) do
        local px, py = start+item.x, top+4+item.y
        if item.x > 0 then p.fill(px-6, py+1, 1, 10, c.line) end
        HUD.wrap(p, px, py, item[1], item.width+0.5, 12, item[2], "tiny", item.rows)
        if item[3] then
            local meterY = py+item.rows*12
            meter(p, px, meterY, item.width, item[3], item[2])
            if item.reserve and item.reserve > 0 then
                p.fill(px+math.min(item.width-1, math.floor(item.width*item.reserve)), meterY-1, 1, 6, c.gold)
            end
        end
    end
    return top+height
end

local function minimapCaption(p, g, controls, focus, travel, mapWidth, mapHeight)
    local park = g.map.commonGround
    local place = travel and (g.room == g.map.mallInterior and "RED TAG OPEN" or g.inside and g.room.label
        or CommonGround.contains(park, focus.x, focus.y) and park.name
        or g.encounters:district(focus) or g.expansion:district(focus) or "LIPO CITY")
    local title, key = place and p.tr(place), controls.map
    local keyWidth = key and math.ceil(p.measure(key, "tiny"))+10 or 0
    local titleWidth = mapWidth-10-keyWidth-(key and 5 or 0)
    local y = 13+mapHeight
    local keyY = y
    if key and title and p.measure(title, "tiny") > titleWidth then
        titleWidth, keyY = mapWidth-10, 10
    end
    local rows = title and HUD.lineCount(p, title, titleWidth, "tiny") or 0
    g.hudMapBottom = y+math.max(rows, key and keyY == y and 1 or 0)*12+3
    return title, key, titleWidth, keyWidth, rows, y, keyY
end

local function notice(p, label, bottom, accent, detail)
    local detailWidth = detail and p.measure(detail, "tiny") or 0
    local width = math.min(detail and 428 or 319, math.max(p.measure(label, "tiny"), detailWidth)+16)
    local count = HUD.lineCount(p, label, width-16, "tiny")
    local detailRows = detail and HUD.lineCount(p, detail, width-16, "tiny") or 0
    local height = (count+detailRows)*12+7
    local top = bottom-height
    HUD.box(p, 8, top, width, height, accent)
    HUD.wrap(p, 16, top+3, label, width-16, 12, accent, "tiny", count)
    if detail then HUD.wrap(p, 16, top+3+count*12, detail, width-16, 12, c.paper, "tiny", detailRows) end
end

local function activeFooter(p, objective, hint, info, accent, hintAccent)
    local left, limit, gap = 8, 447, 11
    local hintSize = hintAccent and "small" or "tiny"
    local hintLine = hintAccent and math.max(14, math.ceil(p.adTextHeight and p.adTextHeight.small or 0)) or 12
    local hintInset = hintAccent and 6 or 0
    local objectiveWidth = math.ceil(p.measure(objective, "small"))
    local hintWidth = hint and math.ceil(p.measure(hint, hintSize))+2*hintInset or 0
    local infoWidth = info and math.ceil(p.measure(info, "tiny")) or 0
    local total = objectiveWidth+(hint and hintWidth+gap or 0)+(info and infoWidth+gap or 0)
    local goalRows, hintRows, infoRows = 1, 1, 1
    local inline = total <= limit
    if not inline then
        local side = math.min(216, math.max(hintWidth, infoWidth))
        total = limit
        objectiveWidth = limit-(side > 0 and side+gap or 0)
        hintWidth, infoWidth = math.min(hintWidth, side), math.min(infoWidth, side)
        goalRows = HUD.lineCount(p, objective, objectiveWidth+0.5, "small")
        hintRows = hint and HUD.lineCount(p, hint, hintWidth-2*hintInset+0.5, hintSize) or 0
        infoRows = info and HUD.lineCount(p, info, infoWidth+0.5, "tiny") or 0
    end
    local hintHeight = hint and hintRows*hintLine+hintInset or 0
    local rightHeight = inline and math.max(12, hintHeight) or hintHeight+infoRows*12
    local height = 10+math.max(goalRows*14, rightHeight)
    local top, x = 312-height, left+8
    p.fill(left, top, total+16, height, 0x17243a)
    p.fill(left, top, 2, height, accent)
    HUD.wrap(p, x, top+4, objective, objectiveWidth+0.5, 14, c.paper, "small", goalRows)
    local right = x+objectiveWidth+gap
    if hint then
        if hintAccent then p.fill(right, top+3, hintWidth, hintHeight, hintAccent) end
        HUD.wrap(p, right+hintInset, top+(hintAccent and 6 or 5), hint, hintWidth-2*hintInset+0.5,
            hintLine, hintAccent and c.ink or c.mint, hintSize, hintRows)
    end
    if info then
        local ix = hint and inline and right+hintWidth+gap or right
        local iy = hint and not inline and top+5+hintHeight or top+5
        HUD.wrap(p, ix, iy, info, infoWidth+0.5, 12, c.muted, "tiny", infoRows)
    end
    return top
end

local function goalDistance(p, focus, x, y, units, label)
    if x then
        local gap = math.sqrt(mathx.distance2(focus.x, focus.y, x, y))
        return p.tr(label or "Goal") .. " " .. Units.distance(gap, units)
    end
end

function HUD.travelDistances(p, g, mission)
    local curb = g.mounted and g.rideApproach
    if curb then return goalDistance(p, g.player, curb.x, curb.y, g.state.units, "Curb") end
    local x, y = g:destination(mission)
    return goalDistance(p, g.player, x, y, g.state.units)
end

function HUD.render(p, g, controls)
    local tr = p.tr
    if g.jbDemo.reveal then
        if g.jbDemo.reveal.title then
            local title = tr(g.jbDemo.reveal.title)
            local width = math.min(440, p.measure(title, "heading")+22)
            local rows = HUD.lineCount(p, title, width-22, "heading")
            local top = 301-rows*24
            HUD.box(p, 240-width/2, top, width, rows*24+9, c.gold)
            HUD.wrap(p, 251-width/2, top+4, title, width-22, 24, c.gold, "heading", rows)
        elseif g.jbDemo.reveal.gasp then
            local caption = tr("Both gasp.")
            local w = p.measure(caption, "normal")
            HUD.box(p, 230-w/2, 276, w+20, 23)
            p.text(240-w/2, 279, caption, c.paper, "normal")
        end
        return
    end
    if g.dialogue then
        HUD.dialogue(p, g, controls)
        return
    end
    local mission = g:mission()
    if g.state.faaCase == 2 and g.room == g.map.faaInterior then return end
    if g:resultPending() then HUD.reward(p, g, controls); return end

    local focus, mode = g:focus()
    local d, state = g.drone, g.state
    local tx, ty, tz, destination, kind = g:destination(mission)
    if d.returning then tx, ty = g.player.x, g.player.y end
    local action, interaction, role = g:primaryAction()
    local travel = mode == "foot" or mode == "bike"
    local routed = travel and (kind == "talk" or kind == "waypoint")
    local mapLeft, mapWidth, mapHeight = HUD.minimapSize(g)
    local mapTitle, mapKey, mapTitleWidth, mapKeyWidth, mapRows, mapCaptionY, mapKeyY =
        minimapCaption(p, g, controls, focus, travel, mapWidth, mapHeight)
    local curb = mode == "bike" and g.rideApproach
    local rc = g.rc.run
    local photo = d.active and mission.signal == "mavixShot" and g.mavix.run
    local follow = d.active and mission.signal == "followShot"
    local checkpoint = d.active and (mission.gate or photo or follow) or rc and not rc.landing
    if travel and not tx then
        local exit = Entrances.exit(g)
        if exit then tx, ty, destination = exit[1], exit[2], "Exit" end
    end
    if tx and kind ~= "mission" then
        local ox, oy = g:target(mission)
        if ox and (ox ~= tx or oy ~= ty) then
            local x, y = g.camera:point(ox, oy)
            if x >= 17 and x <= 459 and y >= 38 and y <= 258 then worldPin(p, x, y, c.orange) end
        end
    end
    local marked = travel and travelLabels(p, g, action, role, tx, ty)
    if tx and not d.returning and not checkpoint and not marked and (tx ~= g.player.x or ty ~= g.player.y or d.active) then
        if curb then
            if mathx.distance2(curb.x, curb.y, tx, ty) > 5^2 then
                local goalX, goalY = g.camera:point(tx, ty)
                if goalX >= 17 and goalX <= 459 and goalY >= 50 and goalY <= 257
                    and (goalX < mapLeft or goalY > g.hudMapBottom) then worldPin(p, goalX, goalY, c.gold) end
            end
        else
            local near = travel and mathx.distance2(focus.x, focus.y, tx, ty) <= 88^2
            marker(p, g, tx, ty, tz, destination, travel and Entrances.match(g, tx, ty) or kind, routed or near)
        end
    end
    if curb then
        local label = tr("Dismount here")
        if not worldLabel(p, g, curb.x, curb.y, label, curbInk) then
            worldLabel(p, g, curb.x, curb.y, label, curbInk, true)
        end
    end
    local statusLeft, statusBottom, menuLeft, menuRight = pilotStatus(p, state)
    g.hudPauseLeft, g.hudPauseRight = menuLeft, menuRight
    local telemetry = runTelemetry(p, g, mission, mode, focus, controls)
    if not telemetry and action ~= "flightLaunch" and controls.launchSwitch and g:canFreeLaunch() then
        telemetry = { { HUD.actionPrompt(controls.launchFlight, g:launchPrompt()), c.mint } }
    end
    if telemetry then
        if action == "mavixShutter" and controls.launchSwitch then
            telemetry[#telemetry+1] = { HUD.actionPrompt(controls.returnFlight, tr("Return + land")), c.mint }
        end
        local width = 12
        for i, item in ipairs(telemetry) do width = width+p.measure(item[1], "tiny")+(i > 1 and 11 or 0) end
        local right = mapLeft-4
        local below = statusLeft+width > right
        statusBottom = statusPanel(p, below and 8 or statusLeft, below and statusBottom+2 or 6, right, telemetry)
        if not below then p.fill(statusLeft, 10, 1, 15, 0x48607b) end
    end

    p.fill(mapLeft, 6, mapWidth, g.hudMapBottom-6, c.ink)
    HUD.map(p, g, mapLeft+4, 10, mapWidth-8, mapHeight, false)
    if mapTitle then HUD.wrap(p, mapLeft+5, mapCaptionY, mapTitle, mapTitleWidth, 12, c.muted, "tiny", mapRows) end
    if mapKey then
        local x = mapLeft+mapWidth-mapKeyWidth-4
        p.fill(x, mapKeyY, mapKeyWidth, 12, 0x263a4d)
        p.text(x+5, mapKeyY, mapKey, HUD.doorColor, "tiny")
    end

    flightPressure(p, g, 8, statusBottom)

    if g.bubble and ((state.fx == 1 and not d.active and not g.rc.run) or
        (g.bubble.mallAlert and d.active and not d.returning)) then speechBubble(p, g.bubble, g) end

    local binding = controls.action
    if controls.launchSwitch then
        if action == "flightReturn" then binding = controls.returnFlight
        elseif action == "flightLaunch" and interaction ~= "Equip your DJX Mavix" then binding = controls.launchFlight end
    end
    local takeoff = mode == "rcPlane" and not focus.airborne and not rc.landing
    local takeoffHelp = controls.device == "gamepad" and "Left stick up for power. Right stick back to take off."
        or (p.native or controls.device == "usb") and "Left throttle up. Pull back to take off."
        or "Hold R for power. Press S to take off."
    local objectiveText = d.returning and "Pilot" or routed and destination or takeoff and takeoffHelp or mission.text
    local objective, hint = tr(objectiveText)
    local playAccent = action == "beerJukebox" and HUD.doorColor
        or action == "beerArcade" and role.pack and role.color
    local launchStep = action == "flightLaunch" and interaction ~= "Equip your DJX Mavix"
        and (mission.signal == "launch" or string.sub(mission.text, 1, 7) == "Launch ")
    local landingStep = mission.signal == "dock" or mission.signal == "loanerReturn"
        or string.sub(mission.signal or "", -4) == "Land"
    if g.bikeTrialRemaining ~= nil then
        hint = HUD.bikeTrialHint(p, controls)
    elseif playAccent then
        hint = HUD.actionPrompt(binding, tr(interaction))
    elseif not d.returning and interaction then
        if curb and action == "bike" and mathx.distance2(focus.x, focus.y, curb.x, curb.y) <= 44^2 then
            hint = HUD.actionPrompt(binding, tr("Dismount here"))
        elseif interaction == objectiveText or not routed and (launchStep or landingStep and action == "flightReturn") then
            objective = HUD.actionPrompt(binding, objective)
        else
            hint = HUD.actionPrompt(binding, tr(interaction))
        end
    end
    if not hint and mission.lead and not routed and not d.active then
        local key = controls.missions
        hint = key and HUD.actionPrompt(key .. (controls.maintainedMenus and " DOWN" or ""), tr("Missions"))
            or tr("Open Missions from Pause.")
    end
    local info
    if travel then info = HUD.travelDistances(p, g, mission)
    else info = goalDistance(p, focus, tx, ty, state.units) end
    if mission.courierTimer then
        local left = g.missions:courierSeconds()
        local timer = left > 0 and string.format(tr("BONUS %.1fs"), left) or tr("BASE PAY")
        info = info and info .. " / " .. timer or timer
    end
    local accent = routed and (kind == "talk" and HUD.talkPurple or HUD.routeBlue) or mission.lead and c.muted or c.gold
    local top = activeFooter(p, objective, hint, info, accent, playAccent)
    g.hudFooterY = top
    if checkpoint and tx and not d.returning then
        local mark = photo and photo:current()
        local targetHeight = mark and (mark.altitude or photo.spec.height)
            or follow and 8 or mission.gate and g.expansion.run
                and (g.expansion.run.job.station or g.expansion.run.job.flyby) and d.assistHeight
        checkpointPointer(p, g, tx, ty, tz, top, targetHeight)
    end
    if g.notice then
        notice(p, tr(g.notice.text), top-4, c.gold, g.notice.detail and tr(g.notice.detail))
    elseif g.reward and not g.reward.modal then
        local data = g.reward.data
        local heading = tr(data.flightSpot or "VIDEO PUBLISHED")
        notice(p, heading .. "  " .. string.format(tr("%d VIEWS / +%d SUBS"), data.views, data.subscribers),
            top-4, c.mint, data.audienceHint and tr(data.audienceHint))
    elseif g.stream then
        notice(p, tr(g.stream.shoutout and "SPIDER" or "LIVE") .. " / " .. tr(g.stream.text), top-4, c.red)
    end
end

local skyline = { { 0, 29, 39 }, { 32, 35, 56 }, { 70, 29, 28 }, { 102, 46, 43 },
    { 153, 23, 67 }, { 180, 49, 32 }, { 233, 41, 50 }, { 279, 36, 41 },
    { 319, 33, 59 }, { 357, 42, 82 }, { 405, 29, 43 }, { 438, 42, 68 } }

local receiptTextWidth = 216

local function resultHeading(data)
    return data.featured and "FEATURED VIDEO" or data.champion and "THUNDERDOME CHAMPION"
        or data.duel and not data.duel.won and "RETRY" or data.record and "TRACK FINISH" or "JOB COMPLETE"
end

local function resultHeader(p, title, label, width)
    local size = p.measure(title, "heading") <= width and "heading" or "normal"
    local titleRows = HUD.lineCount(p, title, width, size)
    local labelY = 21+titleRows*24
    local labelRows = HUD.lineCount(p, label, width, "normal")
    return size, titleRows, labelY, labelRows, math.max(98, labelY+labelRows*17+9)
end

local function resultGains(p, data)
    local cash, subs = data.cash or 0, data.bonusSubs or (not data.published and data.subscribers) or 0
    if cash > 0 and subs > 0 then return string.format(p.tr("+$%d   +%d SUBS"), cash, subs) end
    if cash > 0 then return string.format("+$%d", cash) end
    if subs > 0 then return string.format(p.tr("+%d SUBS"), subs) end
end

local function resultViews(p, data)
    if data.published then return string.format(p.tr("%d VIEWS / +%d SUBS"), data.views, data.subscribers) end
end

local function receiptGainsStyle(p, text)
    if p.measure(text, "heading") <= receiptTextWidth then return "heading", 25 end
    return "normal", 18
end

function HUD.rewardArt(p, data)
    if data.record or data.radness or data.duel then return "result_banner", 0, 0 end
    local _, titleRows, _, labelRows, top = resultHeader(p, p.tr(resultHeading(data)), p.tr(data.label), 232)
    if titleRows > 2 or labelRows > 2 then return "result_banner", 0, 0 end
    local height = 13
    local function fit(text, size, step)
        if text then height = height+HUD.lineCount(p, text, receiptTextWidth, size)*step+4 end
    end
    local gains = resultGains(p, data)
    if gains then fit(gains, receiptGainsStyle(p, gains)) end
    fit(data.report and p.tr(data.report), "normal", 18)
    fit(resultViews(p, data), "normal", 18)
    fit(data.comments and data.comments[1] and p.tr(data.comments[1]), "small", 14)
    if top+height <= 269 then return "result_receipt", 280, 6 end
    return "result_banner", 0, 0
end

function HUD.rewardFrame(p)
    p.fill(0, 0, 480, 320, 0x17192e)
end

local function resultBackdrop(p, accent, artwork, receipt, x, y, streamed)
    if not streamed then HUD.rewardFrame(p) end
    local painted = streamed or artwork and p.bitmap(artwork, x, y, 100)
    if not painted then
        p.tri(219, 0, 479, 0, 479, 143, 0x3a2848)
        p.tri(261, 0, 479, 0, 479, 105, 0x60334f)
        p.tri(324, 0, 479, 0, 479, 73, 0x964568)
        for i = 0, 2 do p.fill(397+i*12, 65+i*4, 75-i*12, 2, 0xaf6282) end
        for _, tower in ipairs(skyline) do
            local x, width, height = tower[1], tower[2], tower[3]
            p.fill(x, 275-height, width, height, 0x222337)
            p.fill(x+5, 283-height, 4, 2, 0x95617f)
            p.fill(x+14, 283-height, 4, 2, 0x5b6686)
        end
    else
        p.tri(0, 170, 0, 276, receipt and 279 or 479, 276, 0x23233a)
        p.tri(0, 234, 0, 276, 144, 276, 0x2f2840)
        p.line(0, 249, 126, 275, 0x454058)
        p.line(0, 260, 70, 275, 0x454058)
        if receipt then p.fill(279, 6, 1, 270, 0x5f4965) end
    end
    p.fill(0, 0, 480, 4, accent)
    p.fill(0, 89, receipt and 265 or 480, 2, 0x44425c)
end

function HUD.reward(p, g, controls, artwork, streamed)
    local tr, data = p.tr, g.reward.data
    local asset, x, y = HUD.rewardArt(p, data)
    local receipt = asset == "result_receipt"
    local heading = resultHeading(data)
    local title, result = tr(heading), tr(data.label)
    local accent = heading == "RETRY" and 0xff8586 or heading == "TRACK FINISH" and 0xf5a2cf or c.mint
    local entries = {}
    local gains = resultGains(p, data)
    if gains and receipt then
        local size, step = receiptGainsStyle(p, gains)
        entries[#entries+1] = { gains, c.gold, size, step }
    end
    if data.report then entries[#entries+1] = { tr(data.report), c.paper, receipt and "normal" or "small", receipt and 18 or 14 } end
    if gains and not receipt then entries[#entries+1] = { gains, c.gold, "small", 14 } end
    if data.radness then
        entries[#entries+1] = { string.format(tr("RAD %d/100"), data.radness), c.gold, "small", 15 }
        entries[#entries+1] = { string.format(tr("Line +%d   Control +%d"), data.line, data.control)
            .. "   " .. string.format(tr("Landing +%d"), data.landing), c.paper, "tiny", 12 }
        if data.penalty > 0 then
            entries[#entries+1] = { string.format(tr("Penalty -%d"), data.penalty), c.red, "tiny", 12 }
        end
    end
    local views = resultViews(p, data)
    if views then
        entries[#entries+1] = { views, c.mint, receipt and "normal" or "tiny", receipt and 18 or 12 }
    elseif data.event and data.radness then
        entries[#entries+1] = { tr("Under 10 seconds. Clip skipped."), c.muted, "tiny", 12 }
    end
    if data.duel then
        local outcome = tr(data.duel.won and "WIN" or "RETRY")
        entries[#entries+1] = { outcome .. " / " .. data.duel.name .. " " .. data.duel.score,
            data.duel.won and c.mint or c.red, "small", 14 }
    end
    if data.record then
        local board = data.record
        for place = 1, 3 do
            local entry = board.rows[place]
            local row = string.format("%d. %s   %s", place, tr(entry.name), TrackRecords.time(entry.time))
            entries[#entries+1] = { row, entry.player and c.mint or c.paper, "small", 14, true }
        end
        if board.place and board.place > 3 then
            local row = string.format("%d. %s   %s", board.place, tr("You"), TrackRecords.time(board.time))
            entries[#entries+1] = { row, c.mint, "small", 14, true }
        end
    end
    if data.comments and data.comments[1] then
        entries[#entries+1] = { tr(data.comments[1]), c.muted, "small", 14, false, true }
    end

    local headerWidth = receipt and 232 or 428
    local textWidth = receipt and receiptTextWidth or 402
    local panelWidth = receipt and 244 or 432
    resultBackdrop(p, accent, p.native and artwork or not p.native and asset, receipt, x, y, streamed)
    local titleSize, titleRows, labelY, labelRows, top = resultHeader(p, title, result, headerWidth)
    HUD.wrap(p, 26, 19, title, headerWidth, 24, accent, titleSize, titleRows)
    HUD.wrap(p, 27, labelY, result, headerWidth, 17, c.paper, "normal", labelRows)
    local available = 269-top
    local height, gap = 13, 4
    for _, entry in ipairs(entries) do
        entry.rows = HUD.lineCount(p, entry[1], textWidth, entry[3])
        height = height+entry.rows*entry[4]+gap
    end
    if height > available then
        gap, height = 2, 13
        for _, entry in ipairs(entries) do
            entry[3], entry[4] = "tiny", 12
            entry.rows = HUD.lineCount(p, entry[1], textWidth, entry[3])
            height = height+entry.rows*12+gap
        end
    end
    local last = entries[#entries]
    if height > available and last and last[6] then
        height = height-last.rows*last[4]-gap
        entries[#entries] = nil
    end
    if #entries > 0 then
        p.fill(27, top+4, panelWidth, height, 0x111a2b)
        p.fill(24, top, panelWidth, height, 0x1a263d)
        p.fill(24, top, panelWidth, 2, accent)
        local y = top+7
        for _, entry in ipairs(entries) do
            local rows, step = entry.rows, entry[4]
            if entry[5] then
                p.fill(30, y-1, 420, rows*step+2, entry[2] == c.mint and 0x254655 or 0x25334d)
            end
            HUD.wrap(p, 38, y, entry[1], textWidth, step, entry[2], entry[3], rows)
            y = y+rows*step+gap
        end
    end

    p.fill(0, 276, 480, 44, 0x131c30)
    p.fill(24, 276, 432, 1, 0x54607c)
    local nextStep = HUD.actionPrompt(controls.action, tr("CONTINUE"))
    local buttonWidth = math.min(420, math.ceil(p.measure(nextStep, "small"))+30)
    p.fill(25, 283, buttonWidth, 28, 0x2a3853)
    p.fill(25, 283, 2, 28, accent)
    HUD.wrap(p, 36, 290, nextStep, buttonWidth-22, 13, accent, "small", 2)
end

return HUD
