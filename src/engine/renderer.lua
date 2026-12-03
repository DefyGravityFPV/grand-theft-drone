local cfg = require("config")
local cabinets = require("data.arcade")
local mathx = require("engine.mathx")
local Course = require("gameplay.course")
local RC = require("gameplay.rc")
local CourseScenery = require("engine.course_scenery")
local CommonGround = require("engine.common_ground")
local TerrainFallback = require("engine.terrain_fallback")
local BeerSigns = require("engine.beer_signs")
local FAAArt = require("engine.faa_art")
local IndoorActivity = require("world.indoor_activity")
local Signage = require("engine.signage")
local Paint = require("engine.world_silhouettes")
local faaRoom = require("data.airspace").room
local cartOffsets = require("data.mall").cartOffsets
local hardware = require("data.hardware")
local content = require("data.content")
local spiderIntroBit = content.people.spider.introBit
local HUD = require("ui.hud")
local Entrances = require("world.entrances")
local colors = cfg.colors
local Renderer = {}
Renderer.__index = Renderer

-- Roof, parapet, north/south facade, east/west facade, and rooftop equipment.
local roofs = {
    brick = { 0x8c6969, 0xaf8278, 0x72525b, 0x594a55, 0x876470 },
    cyan = { 0x576b76, 0x778d91, 0x4e606e, 0x3e4e60, 0x6d7884 },
    blue = { 0x646b84, 0x878da0, 0x565e7a, 0x454965, 0x777c91 },
    djx = { 0x293f54, 0x9bbdcb, 0x37657d, 0x294659, 0x86a6b9 },
    academy = { 0x24394c, 0x7f999e, 0x264755, 0x1c303f, 0x658181 },
    red = { 0x88636b, 0xaf7972, 0x774e5d, 0x594452, 0x8e6d73 },
    shop = { 0x607977, 0x8faa97, 0x546d6b, 0x4c5660, 0x77958a },
    redtag = { 0xddd1bf, 0xf2e0c8, 0xb74254, 0x824654, 0x8c8889 },
    team = { 0x2e4566, 0x7999cc, 0x4f83c6, 0x253448, 0x56749b },
    tan = { 0x9b8175, 0xb8a08a, 0x866a68, 0x6d565c, 0x9a8a80 },
    shelf = { 0x695a66, 0xa18b78, 0x725c5b, 0x4f3d49, 0x8e6c62 },
    bench = { 0xb18468, 0xcba37d, 0x6f5155, 0x57434e, 0x987667 },
    garage = { 0x656875, 0x92929b, 0x626272, 0x4d5162, 0x767986 },
    house = { 0x775f6b, 0xa67f7c, 0x796369, 0x61525d, 0x987883 },
    cabin = { 0x3a564a, 0x6d7969, 0x86604b, 0x614738, 0x526c5a },
    yardShed = { 0x605c52, 0x847c67, 0x7d5d48, 0x574333, 0x777266 },
    warehouse = { 0x56696b, 0x778c89, 0x4c6166, 0x3e515a, 0x6b8281 },
    barn = { 0x88615d, 0xb47e72, 0x6d4e53, 0x574750, 0x9c7465 },
    steel = { 0x60616a, 0xa2a0a2, 0x685666, 0x544c5b, 0xbb8a82 },
    checkout = { 0xaf606b, 0xc18384, 0x814956, 0x694249, 0x934b59 },
    carts = { 0xa65c66, 0xc58b8b, 0x775059, 0x664453, 0xaa7880 },
}

local signs = {
    tapes = { 117, "HOUDINI RECORDS", 0xd89ebb }, slice = { 93, "SLICE JOINT" }, shop = { 75, "JB'S FPV", 0xd5aeff },
    momo = { 87, "MOJO LOFTS" }, noods = { 57, "NOODS" }, wash = { 51, "WASH" },
    post = { 73, "POST OFFICE" }, print = { 87, "PRINT SHOP" }, mall = { 69, "RED TAG", 0xffa2a7 },
    parking = { 49, "PARKING" }, jbhome = { 67, "JB'S HOUSE" }, docks = { 97, "FLOODWAY HARBOR" },
    stormlab = { 115, "FLOODWAY REPAIR CO-OP" }, records = { 97, "CUTLINE ARCHIVE" },
    rcair = { 86, "CROSSWIND", height = 13 }, rcsun = { 74, "SUNCREST", height = 13 },
    rcdirt = { 105, "BASH & BREAK", height = 13 }, rccrawl = { 70, "RC TRAIL", height = 13 },
    arena = { 80, "SKYNET ARENA", height = 13 }, cutaway = { 69, "CUTAWAY" },
    studio = { 63, "STUDIO" }, orchard = { 73, "FARM OFFICE" }, freight = { 49, "FREIGHT" },
    alder = { 61, "PROPSTOCK" }, pits = { 55, "PIT DESK" }, swap = { 61, "SWAP TENT" }, jam = { 81, "WHOOP JAM" },
    dome = { 93, "THUNDERDOME" }, finals = { 63, "FINALS" }, golf = { 79, "FOX RUN CLUB" },
    faa = { 103, "THE FAA", 0xa5d7ff, height = 17 }, ranger = { 91, "COUNTY RANGERS" },
}
local retailSigns = {
    lipo = { 101, "PUFF DADDY LIPOS", 0xf8c680 },
    djx = { 112, "DJX", 0x9feafa },
}
local hobbyStores = {
    cnc = { "CNC BROS", "CARBON FRAMES", 0x243940, 0xade8dc, tall = true },
    dollar = { "DOLLAR STORE", "EVERYDAY BINS", 0x334e46, 0xcde699, tall = true },
    pasta = { "PASTA 3D", "BY JOSEPH PASTA", 0x403545, 0xffa263, tall = true },
    pawn = { "BENCH TEST", "PAWN & REPAIR", 0x593a45, 0xffd1ae, tall = true },
    gotfpv = { "GOTFPV?", "ALWAYS ON BACKORDER", 0x202940, 0xa1b8ff },
    trackday = { "TRACK DAY", "QUADS", 0x152c32, 0x9be4d0 },
    rotorruckus = { "ROTOR RUCKUS", "PARTS & BAD IDEAS", 0x33233d, 0xf3c383, flag = true },
    shrink = { "HEAT SHRINK", "WORLD OF TUBING", 0x302038, 0xf4bdfa, tall = true },
    imports = { "MOSTLY", "IMPORT/EXPORT", 0x40302e, 0xffdb94, secondLine = "DECLARED" },
    switchyard = { "SWITCHYARD", "TIMING & TECH", 0x25354b, 0x9ae2eb, tall = true },
}
local academySignWidth, academySignHeight = 160, 36
local readyContactRange = 135^2
local jukeboxColors = { 0xed747f, 0xf9be70, 0xaad47d, 0x77d9df, 0xb88ad8 }
local awnings = { tapes = 0x6f9eb5, slice = 0xaf6359, lipo = 0xb78d58, shop = 0x9a6bb6,
    momo = 0xb36684, noods = 0xb49458, wash = 0x61a5ba, post = 0x85999d,
    print = 0xe0ae72, cutaway = 0x6ebbb0, studio = 0x579ea4, faa = 0x4c6b8d, ranger = 0x658878,
    pasta = 0xd67643, cnc = 0x649c9b, dollar = 0x61865e, imports = 0x7f713e,
    shrink = 0x9376ac, pawn = 0xad6b65, beer = 0xab6087, academy = 0xc19450,
    gotfpv = 0x6671ad, trackday = 0x4a9f85, rotorruckus = 0x9a5483 }
local roofMarks = {
    mall = { asset = "brand_redtag", width = 108, height = 77, zoom = 1.7 },
    shop = { asset = "brand_jb", width = 80, height = 64, zoom = 1.27 },
    team = { asset = "brand_beast", width = 84, height = 65, zoom = 1.36 },
    pasta = { asset = "brand_pasta", width = 60, height = 60, zoom = 1 },
    dollar = { asset = "brand_dollar", width = 60, height = 60, zoom = 0.72 },
    cnc = { asset = "brand_cnc", width = 60, height = 60, zoom = 1 },
}
local sortBackToFront = function(a, b)
    if a.depth == b.depth then return a.order < b.order end
    return a.depth > b.depth
end

local function visible(x, y, pad)
    return x >= -pad and y >= -pad and x <= 480+pad and y <= 320+pad
end

local function buildingMargin(building)
    return math.max(building.w, building.d)*0.6+55
end

local function quad(p, ax, ay, bx, by, cx, cy, dx, dy, color)
    p.tri(ax, ay, bx, by, cx, cy, color)
    p.tri(ax, ay, cx, cy, dx, dy, color)
end

function Renderer.new(platform, map)
    local self = setmetatable({ p = platform, pool = {}, visible = {}, props = {}, buildings = 0,
        adProtection = {}, adCount = 0, adEntries = {}, adEntryCount = 0, namedContacts = {}, storefrontBounds = {},
        floor = TerrainFallback.new(platform),
        tiles = { raster = {} }, scenery = { buildings = {}, props = {}, ads = {} },
        indoorActivity = IndoorActivity.new(map) }, Renderer)
    self.ads = { [map] = Signage.collect(map.ads, map.buildings),
        [map.interior] = Signage.collect(map.interior.ads, map.interior.buildings),
        [map.mallInterior] = Signage.collect(map.mallInterior.ads, map.mallInterior.buildings) }
    self.parkSigns = {
        { map.redditGrounds[1]+48, map.redditPark[2]+124, "/r/fpv PARK", 0xcbe8ac },
        { map.parkFlightPad[1]-79, map.parkFlightPad[2]+32, "PRACTICE FIELD", 0x8ce8bf },
        { map.parkPlayground[1]-95, map.parkPlayground[2]+65, "PLAYGROUND", 0xffca97 },
    }
    self.shopSigns = {
        { 105, 219, "WORKBENCH", 0xdbaaef }, { 102, 464, "PARTS", 0xf1c69c },
        { 425, 383, "WORK ORDERS", 0xffd38a },
        { 650, 379, "SOLDER STATIONS", 0xffd38a }, { 811, 390, "STREAM SET", 0xff9fd1 },
        { 365, 224, "WHOOP LOOP", 0xa1e1d9 },
        { map.interior.showcase[1], map.interior.showcase[2]-22, "WHOOP SHOWCASE", 0xe6b4f2 },
    }
    self.djxSigns = {
        { 288, 165, "RECEPTION", 0xd6fbf8 },
        { 454, 285, "AUTOPILOT DEMO >", 0xa7edf3 },
        { 716, 118, "DJX AUTOPILOT THEATER", 0xc1f0f6 },
    }
    self.academySigns = { { 288, 166, "RECEPTION", 0xffda91 } }
    self.parkingVents = {}
    for _, b in ipairs(map.buildings) do
        if b.roofVent then self.parkingVents[#self.parkingVents+1] = b end
    end
    for _, t in ipairs(map.trees) do
        self.props[#self.props+1] = { kind = "tree", x = t[1], y = t[2] }
    end
    for _, t in ipairs(map.lights) do
        self.props[#self.props+1] = { kind = "light", x = t[1], y = t[2] }
    end
    for _, truss in ipairs(map.domeTrusses) do
        self.props[#self.props+1] = { kind = "truss", x = (truss[1]+truss[3])*0.5,
            y = (truss[2]+truss[4])*0.5, beam = truss }
    end
    for _, t in ipairs(map.parked) do
        self.props[#self.props+1] = { kind = "car", x = t[1], y = t[2], vertical = t[3] == 1, style = t[4] }
    end
    for place, track in pairs(map.rcTracks) do
        if track.windsocks then
            for _, point in ipairs(track.windsocks) do
                self.props[#self.props+1] = { kind = "windsock", x = point[1], y = point[2], field = place }
            end
        end
    end
    self.bin = { kind = "bin", x = map.dumpster[1], y = map.dumpster[2] }
    self.bot = { kind = "ped", id = "bot", contact = "dumpster", x = map.dumpster[1]-13, y = map.dumpster[2]+14, style = 5, frame = 0 }
    self.spider = { kind = "ped", id = "spider", x = map.dumpster[1]+9, y = map.dumpster[2]+39, style = 6, frame = 0 }
    self.chase = { kind = "ped", contact = "chase", x = map.chase[1], y = map.chase[2]-9, style = 8, frame = 0 }
    self.mika = { kind = "ped", x = map.chase[1]+17, y = map.chase[2]-5, style = 9, frame = 0 }
    self.jb = { kind = "ped", contact = "jb", x = map.interior.jb[1], y = map.interior.jb[2], style = 7, frame = 0 }
    local blunte = map.interior.blunte
    self.blunte = { kind = "ped", contact = "blunte", x = blunte[1], y = blunte[2], style = 28, facing = "n" }
    self.homeJb = { kind = "ped", id = "jb", contact = "jbHouse", x = map.jbHouse[1]+16, y = map.jbHouse[2]-7, style = 7 }
    self.vega = { kind = "ped", contact = "vega", x = map.mallInterior.vega[1], y = map.mallInterior.vega[2], style = 10, frame = 0 }
    local djxStaff = map.djxInterior.staff
    self.djxStaff = { kind = "ped", contact = "djxDesk", x = djxStaff[1], y = djxStaff[2], style = 23, frame = 0 }
    local meetup = map.beerInterior.meet
    self.beerFlick = { kind = "ped", contact = "beerGoggles", x = meetup[1], y = meetup[2]-37, style = 22, frame = 0 }
    self.beerSpider = { kind = "ped", id = "spider", contact = "beerGoggles", x = meetup[1]-26, y = meetup[2]-22, style = 6, frame = 0 }
    self.beerBot = { kind = "ped", id = "bot", x = meetup[1]+25, y = meetup[2]-23, style = 5, frame = 0 }
    self.beerGuest = { kind = "ped", contact = "beerGoggles", x = meetup[1]+38, y = meetup[2]+2, frame = 0 }
    local bartender = map.beerInterior.bartender
    self.tess = { kind = "ped", contact = "tess", x = bartender[1], y = bartender[2], style = 26 }
    local food, loaners = map.beerInterior.food, map.beerInterior.loaners
    self.foodSpider = { kind = "ped", id = "spider", contact = "foodPickup", x = food[1]+19, y = food[2]-13, style = 6 }
    self.borrowedSpider = { kind = "ped", id = "spider", contact = "borrowedGear", x = loaners[1]+13, y = loaners[2]-12, style = 6 }
    local regulars = map.beerInterior.regulars
    self.ipaRegular = { kind = "ped", id = "ipaRegular", contact = "beerRegulars",
        x = regulars[1]-16, y = regulars[2]-26, style = 20, facing = "e" }
    self.tapRegular = { kind = "ped", id = "tapRegular", contact = "beerRegulars",
        x = regulars[1]+17, y = regulars[2]-26, style = 21, facing = "w" }
    local chuggy, headroom = map.beerInterior.chuggy, map.beerInterior.headroom
    self.beerChuggy = { kind = "ped", id = "blunte", contact = "beerChuggy",
        x = chuggy[1], y = chuggy[2], style = 28, facing = "e" }
    self.beerHeadroom = { kind = "ped", id = "headroom", contact = "beerHeadroom",
        x = headroom[1], y = headroom[2], style = 24, facing = "s" }
    local rivals, captain = map.beerInterior.arcadeRivals, map.beerInterior.arcadeCaptain
    self.arcadeBot = { kind = "ped", id = "bot", contact = "arcadeRivals",
        x = rivals[1]-12, y = rivals[2], style = 5, facing = "e" }
    self.arcadeSpider = { kind = "ped", id = "spider", contact = "arcadeRivals",
        x = rivals[1]+14, y = rivals[2]+3, style = 6, facing = "w" }
    self.arcadeVanny = { kind = "ped", id = "vanny", contact = "arcadeCaptain",
        x = captain[1], y = captain[2], style = 5, facing = "w" }
    self.backpack = { kind = "backpack", x = map.backpack[1], y = map.backpack[2] }
    return self
end

local function tileNearFirst(a, b)
    return a.rank < b.rank
end

function Renderer:visibleTiles(camera, map, prefix, left, top, right, bottom)
    local tiles, size = self.tiles, map.tile
    local cx, cy = math.floor(camera.x/size), math.floor(camera.y/size)
    if tiles.map == map and tiles.left == left and tiles.top == top and tiles.right == right
        and tiles.bottom == bottom and tiles.cx == cx and tiles.cy == cy then return tiles end
    tiles.map, tiles.left, tiles.top, tiles.right, tiles.bottom = map, left, top, right, bottom
    tiles.cx, tiles.cy = cx, cy
    local count = 0
    for yy = top, bottom do
        for xx = left, right do
            count = count+1
            local tile = tiles[count] or {}
            tile.name, tile.x, tile.y = prefix .. xx .. "_" .. yy, xx*size, yy*size
            tile.rank = mathx.distance2(xx, yy, cx, cy)*100+count
            tiles[count], tiles.raster[count] = tile, tile
        end
    end
    for i = #tiles, count+1, -1 do tiles[i], tiles.raster[i] = nil, nil end
    table.sort(tiles, tileNearFirst)
    return tiles
end

local function drawNativeTiles(p, camera, map, tiles, fallback, paint)
    -- Pin visible residents before opening replacements. This also protects a
    -- far corner when the newly exposed center asks for heap during frame setup.
    for _, tile in ipairs(tiles) do
        tile.ready = p.hasBitmap(tile.name)
        if tile.ready then p.primeBitmap(tile.name) end
    end
    local a, b, u, v = math.huge, math.huge, -math.huge, -math.huge
    for _, tile in ipairs(tiles) do
        if not tile.ready then tile.ready = p.primeBitmap(tile.name) end
        if not tile.ready then
            a, b = math.min(a, tile.x), math.min(b, tile.y)
            u, v = math.max(u, tile.x+map.tile), math.max(v, tile.y+map.tile)
        end
    end
    local complete = a == math.huge
    if not complete then
        -- A cold frame paints the procedural scene once. Its clipped fallback
        -- underlay may span multiple holes, so resident tiles are drawn over it.
        fallback:window(camera, a, b, u-a, v-b)
        paint(fallback, map)
    end
    -- Tiles have a one-pixel apron. Paint from top-left so each logical tile
    -- owns its pixels when a neighbor is present, regardless of load priority.
    for _, tile in ipairs(tiles.raster) do
        local x, y = camera:point(tile.x, tile.y)
        p.bitmap(tile.name, x, y, camera.scale, true)
    end
    return complete
end

local function drawTiles(self, p, camera, map, prefix, paint)
    local fallback = self.floor
    if p.bitmapProfile == "firmware_safe" then
        fallback:window(camera)
        paint(fallback, map)
        return false
    end
    local scale, size = camera.scale/100, map.tile
    local left = math.max(0, math.floor((camera.x-240/scale)/size))
    local top = math.max(0, math.floor((camera.y-160/scale)/size))
    local right = math.min(map.width/size-1, math.floor((camera.x+240/scale)/size))
    local bottom = math.min(map.height/size-1, math.floor((camera.y+160/scale)/size))
    if p.hasBitmap then
        return drawNativeTiles(p, camera, map, self:visibleTiles(camera, map, prefix, left, top, right, bottom), fallback, paint)
    end
    local complete = true
    for yy = top, bottom do
        for xx = left, right do
            local x, y = camera:point(xx*size, yy*size)
            if not p.bitmap(prefix .. xx .. "_" .. yy, x, y, camera.scale) then
                complete = false
                if paint then
                    fallback:window(camera, xx*size, yy*size, size)
                    paint(fallback, map)
                end
            end
        end
    end
    return complete
end

local function signOverlaps(left, top, width, x, y, w, h)
    return left < x+w and left+width > x and top < y+h and top+23 > y
end

local function parkSignClear(p, g, left, top, width)
    -- Letter the whole board, or wait until its mounting point is fully in view.
    local footer = math.min(g.hudFooterY or 267, 267)
    if left < 6 or left+width > 474 or top < 36 or top+28 > footer then return false end
    local mapLeft = HUD.minimapSize(g)
    if left+width > mapLeft-5 and top < (g.hudMapBottom or HUD.mapBottom)+5 then return false end
    local px, py = g.camera:point(g.player.x, g.player.y)
    if signOverlaps(left, top, width, px-14, py-28, 28, 38) then return false end
    if g.bubble and g.state.fx == 1 then
        local x, y, w, h = HUD.speechBounds(p, g.bubble, g)
        if x and signOverlaps(left, top, width, x-4, y-4, w+8, h+13) then return false end
    end
    return true
end

local function sceneSigns(p, camera, signs, shop, showroom, park)
    for _, sign in ipairs(signs) do
        local x, y = camera:point(sign[1], sign[2])
        if visible(x, y, 95) then
            local title, ink = Signage.localized(p, sign[3], 158), sign[4]
            if title ~= sign.title then
                local w = p.measure(title, "normal")
                sign.title, sign.size = title, w <= 158 and "normal" or "tiny"
                sign.width = w <= 158 and w or p.measure(title, "tiny")
            end
            local w = sign.width
            local left, top = math.floor(x-w/2-8+0.5), math.floor(y-19+0.5)
            if not park or parkSignClear(p, park, left, top, w+18) then
                if park then
                    p.fill(left+5, top+19, 3, 8, 0x51625a)
                    p.fill(left+w+8, top+19, 3, 8, 0x51625a)
                end
                p.fill(left+2, top+3, w+16, 20, showroom and 0x516b7c or shop and 0x402d40 or 0x30463f)
                p.fill(left, top, w+16, 20, showroom and 0x1e394e or shop and 0x2a2338 or 0x263c3b)
                p.fill(left, top, w+16, 2, ink)
                Signage.clippedText(p, left+8, left+w+8, top+4, title, sign.size, ink, w)
            end
        end
    end
end

local demoStates = { travel = "AUTO ROUTE", aim = "SENSOR ACQUIRE", inspect = "CAMERA LOCK",
    ["return"] = "RETURN TO PAD", dock = "PAD DOCKED" }

local function djxStatus(p, g)
    local status = g.room.demoStatus
    local c, z = g.camera, g.camera.scale/100
    for index, drone in ipairs(g.djxDemo.actors) do
        local x, y = c:point(status[1]+(index-2)*116, status[2])
        if visible(x, y, 0) then
            local text = demoStates[drone.phase] or demoStates.travel
            local color = drone.inspecting and 0xa4fff3 or 0x9cdbf1
            p.fill(x-54*z, y, 108*z, 16, 0x182b44)
            p.fill(x-54*z, y, 108*z, 1, color)
            p.text(x-p.measure(text, "tiny")/2, y+3, text, color, "tiny")
        end
    end
end

local function whoopShowcase(p, c, room, fast)
    local x, y = c:point(room.showcase[1], room.showcase[2])
    if not visible(x, y, 70) then return end
    local z = c.scale/100
    p.fill(x-59*z, y-14*z, 118*z, 37*z, 0x352b42)
    p.fill(x-57*z, y-19*z, 114*z, 36*z, 0xe59ef1)
    p.fill(x-55*z, y-17*z, 110*z, 30*z, 0x526477)
    if fast then return end
    p.fill(x-55*z, y+13*z, 110*z, 4*z, 0x413049)
    for slot = -1, 1 do
        local u = x+slot*35*z
        local ink = slot == 0 and 0xf5aaec or 0x8cf4e4
        p.fill(u-14*z, y-13*z, 28*z, 22*z, 0x28374c)
        p.fill(u-3*z, y-6*z, 6*z, 8*z, ink)
        for side = -1, 1, 2 do
            local rotor = u+side*6*z
            p.fill(rotor-3*z, y-10*z, 6*z, 6*z, ink)
            p.fill(rotor-z, y-8*z, 2*z, 2*z, 0x334157)
            p.fill(rotor-3*z, y, 6*z, 6*z, ink)
            p.fill(rotor-z, y+2*z, 2*z, 2*z, 0x334157)
        end
        p.fill(u-11*z, y+6*z, 22*z, 2*z, 0xad91ce)
    end
    p.line(x-49*z, y-15*z, x-30*z, y+8*z, 0x9ab8c8)
end

function Renderer:terrain(g)
    local p, c = self.p, g.camera
    self.floor.fast = p.native and (g.drone.active or g.rc:focus() ~= nil)
    if g.inside then
        local x, y = c:point(0, 0)
        p.fill(0, 0, 480, 320, 0x272934)
        local room = g.room
        local beer = room == g.map.beerInterior
        local fallback = beer and TerrainFallback.beer
            or room == g.map.mallInterior and TerrainFallback.mall or TerrainFallback.room
        if room.tile then
            local a, b = c:point(room.left, room.top)
            local d, e = c:point(room.right, room.bottom)
            p.fill(a, b, d-a, e-b, beer and 0x513c4b or 0xbcb2a6)
            if g.state.detail > 0 then
                drawTiles(self, p, c, room, room.background, fallback)
            else
                self.floor:window(c)
                fallback(self.floor, room)
            end
        else
            if not p.bitmap(room.background, x, y, c.scale) then
                self.floor:window(c)
                fallback(self.floor, room)
            end
        end
        if room == g.map.interior then
            -- The workshop boards are mounted to the room. Actors and the flight line paint over them.
            for _, ad in ipairs(self.ads[room]) do Signage.draw(p, c, ad, g.elapsed, true) end
            whoopShowcase(p, c, room, self.floor.fast)
            if not g.drone.active and not g.dialogue and not g.jbDemo.reveal then sceneSigns(p, c, self.shopSigns, true) end
        elseif room == g.map.djxInterior then
            sceneSigns(p, c, self.djxSigns, false, true)
            djxStatus(p, g)
        elseif room == g.map.academyInterior then
            sceneSigns(p, c, self.academySigns, false, true)
        end
        if room == faaRoom then
            local sealX, sealY = c:point(108, 241)
            FAAArt.seal(p, sealX, sealY, c.scale/100)
        end
        if beer then
            IndoorActivity.drawFloor(p, c, room, g.elapsed)
            BeerSigns.interior(p, c, room)
            local box = room.jukebox
            local x, y = c:point(box[1]+8, box[2]+46)
            if visible(x, y, 22) then
                local phase = math.floor(g.elapsed*4)
                for i = 0, 4 do
                    p.fill(x+i*4*c.scale/100, y, 3, 3, jukeboxColors[(i+phase)%5+1])
                end
            end
        end
        return
    end
    p.fill(0, 0, 480, 320, colors.grass)
    if g.state.detail == 0 then
        self.floor:window(c)
        self.floor:outdoors(g.map)
    else
        drawTiles(self, p, c, g.map, "g", TerrainFallback.outdoors)
    end
    CommonGround.draw(p, c, g.map.commonGround, g.publicTheme, self.floor.fast)
    g.activity:drawPits(p, c, self.floor.fast)
    if not self.floor.fast and g:focus() == g.player then sceneSigns(p, c, self.parkSigns, nil, nil, g) end
    BeerSigns.patio(p, c, g.map.beerPatio)
end

local function facade(p, ax, ay, bx, by, u, v, height, detail)
    if detail == 0 or height < 20 then return end
    if math.abs(u)+math.abs(v) < 7 then return end
    local dx, dy = bx-ax, by-ay
    local count = math.max(1, math.floor((math.abs(dx)+math.abs(dy))/21))
    for i = 1, count do
        local t = (i-0.5)/count
        local x, y = ax+dx*t, ay+dy*t
        p.line(x+u*0.34-dx*0.035, y+v*0.34-dy*0.035,
            x+u*0.72-dx*0.035, y+v*0.72-dy*0.035, 0x31374a)
        if i % 3 ~= 0 then
            p.line(x+u*0.37, y+v*0.37, x+u*0.68, y+v*0.68, 0x977d76)
        end
    end
end

local function storeFixtures(p, b, left, top, right, bottom, scale)
    if b.style == "shelf" then
        local wide = b.w > b.d
        local w, h = wide and 49 or 36, wide and 36 or 49
        local section = b.y < 120 and "drink" or b.x >= 900 and "home" or "grocery"
        local asset = "red_stock_" .. section .. (wide and "_wide" or "")
        local z = math.min(scale/100, (right-left-8)/w, (bottom-top-8)/h)
        if z <= 0 then return end
        local length = wide and right-left or bottom-top
        local stride = (wide and w or h)*z
        local rows = math.floor((length-4)/stride)
        for i = 0, rows-1 do
            local offset = (length-rows*stride)*0.5+i*stride
            local x = wide and left+offset or (left+right-w*z)*0.5
            local y = wide and (top+bottom-h*z)*0.5 or top+offset
            if visible(x, y, 52) then p.bitmap(asset, x, y, 100*z) end
        end
        p.bitmap("red_tag_24", right-27*z, bottom-23*z, 85*z)
    elseif b.style == "checkout" then
        p.fill(left+8, top+6, right-left-16, bottom-top-13, 0xe5c9b0)
        for x = left+12, right-38, 61 do
            if visible(x, top, 45) then
                p.fill(x, top+9, 33, 17, 0x505965)
                p.fill(x+3, top+10, 27, 2, 0x77838e)
                p.fill(x+27, top+5, 9, 9, 0x303b4b)
                p.fill(x+29, top+7, 5, 2, 0x9ac4b9)
            end
        end
        p.bitmap("red_tag_24", right-29, bottom-25, scale)
    elseif b.style == "carts" then
        for y = top+6, bottom-8, 9 do p.fill(left+5, y, right-left-10, 3, 0xd4b6a9) end
        p.bitmap("red_tag_24", (left+right-24)/2, top+4, scale)
    end
end

local function storefront(p, left, right, base, roofLeft, roofRight, roof, accent)
    local function panel(a, b, top, bottom, color)
        local x, u = left+(right-left)*a, left+(right-left)*b
        local sx, tx = roofLeft+(roofRight-roofLeft)*a, roofLeft+(roofRight-roofLeft)*b
        quad(p, x+(sx-x)*top, base+(roof-base)*top, u+(tx-u)*top, base+(roof-base)*top,
            u+(tx-u)*bottom, base+(roof-base)*bottom, x+(sx-x)*bottom, base+(roof-base)*bottom, color)
    end
    panel(0.08, 0.92, 0.78, 0.62, accent)
    panel(0.11, 0.38, 0.56, 0.12, 0x4d6c7e)
    panel(0.62, 0.89, 0.56, 0.12, 0x4d6c7e)
    panel(0.41, 0.59, 0.59, 0.01, 0x303744)
    panel(0.45, 0.55, 0.48, 0.12, 0x9a948a)
end

local function markBounds(b, mark, u, v, s, t)
    local top = v+(b.style == "redtag" and 24 or 3)
    local bottom = t-(b.sign and 19 or 3)
    local scale = math.min(b.style == "redtag" and 1.55 or mark.zoom,
        (s-u-8)/mark.width, (bottom-top)/mark.height)
    if scale <= 0.3 then return end
    local w, h = mark.width*scale, mark.height*scale
    return (u+s-w)*0.5, (top+bottom-h)*0.5, w, h, 100*scale
end

local signatureStrokes = {
    { 4, 11, 9, 6, 19, 4, 15, 16, 10, 22, 6, 19 },
    { 18, 22, 20, 8, 24, 5, 28, 8, 22, 13, 28, 14, 27, 18, 18, 22 },
    { 4, 27, 14, 25, 22, 26, 30, 23 },
}

local function paintRoofMark(p, b, left, top, width, height)
    local u, v = width/32, height/32
    if b.sign == "mall" then
        quad(p, left+u, top+9*v, left+20*u, top+3*v, left+25*u, top+23*v, left+5*u, top+29*v, 0xe43e55)
        p.tri(left+20*u, top+3*v, left+31*u, top+13*v, left+25*u, top+23*v, 0xe43e55)
        p.fill(left+23*u, top+10*v, 3*u, 3*v, 0xffddb6)
        p.line(left+4*u, top+10*v, left+20*u, top+5*v, 0xf6a29b)
    elseif b.sign == "shop" then
        for _, stroke in ipairs(signatureStrokes) do
            for i = 1, #stroke-3, 2 do
                local x, y = left+stroke[i]*u, top+stroke[i+1]*v
                local dx, dy = left+stroke[i+2]*u, top+stroke[i+3]*v
                p.line(x, y+1, dx, dy+1, 0x7955b2)
                p.line(x, y, dx, dy, 0xeeb5ff)
            end
        end
    end
end

local function academySignBounds(left, right, bottom)
    local scale = math.min(100, math.floor((right-left-8)*100/academySignWidth))
    if scale < 65 then return end
    local width, height = academySignWidth*scale/100, academySignHeight*scale/100
    return (left+right-width)*0.5, bottom-height-4, width, height, scale
end

local function hobbySignBounds(left, right, bottom, store)
    local width = math.floor(math.min(right-left-8, 142))
    local height = store.secondLine and 47 or store.tall and 36 or 30
    return math.floor((left+right-width)/2), math.floor(bottom-height-3), width, height
end

local function facadeSignBounds(g, building, left, top, right, bottom)
    local name = building.sign
    local retail = retailSigns[name]
    local sign = retail or signs[name]
    if not sign or name == "stormlab" and not g:locationKnown("stormLab")
         or name == "records" and not g:locationKnown("recordsDoor") then return end
    local scale = math.min(100, math.floor((right-left-8)*100/sign[1]))
    if scale < 50 then return end
    local width = sign[1]*scale/100
    local height = math.max(13, (sign.height or (retail and 21 or 15))*scale/100)
    if name == "parking" then return left+5, top+8, width, height, scale, sign end
    return (left+right-width)*0.5, bottom-(retail and height+3 or 18), width, height, scale, sign
end

local function drawHobbySign(p, store, left, right, bottom)
    local x, y, w, h = hobbySignBounds(left, right, bottom, store)
    if w < 60 or not visible(x+w/2, y+h/2, w/2+8) then return end
    p.fill(x+2, y+3, w, h, 0x272032)
    p.fill(x, y, w, h, store[3])
    p.fill(x, y, w, 2, store[4])
    p.fill(x+4, y+h-3, w-8, 1, store[4])
    local function center(line, top, size, room, color)
        local width = p.measure(line, size)
        if width > room then size, width = "adTiny", p.measure(line, "adTiny") end
        local leftEdge = x+math.floor((room-width)/2)+5
        Signage.clippedText(p, leftEdge, x+w-5, top, line, size, color, width)
    end
    local copyWidth = w-(store.flag and 28 or 10)
    local tagline = Signage.localized(p, store[2], copyWidth)
    if store.secondLine then
        local titleWidth = w-31
        local titleSize = p.measure(store.secondLine, "adBold") <= titleWidth and "adBold" or "small"
        center(store[1], y+3, titleSize, titleWidth, store[4])
        center(store.secondLine, y+17, titleSize, titleWidth, store[4])
        p.fill(x+4, y+32, w-8, 1, 0x98724e)
        center(tagline, y+33, "tiny", copyWidth, colors.paper)
        local badgeX, badgeY = x+w-22, y+10
        p.fill(badgeX, badgeY, 17, 13, 0xb98157)
        for slat = 3, 13, 4 do p.fill(badgeX+slat, badgeY+2, 1, 9, 0x64443c) end
        p.line(badgeX+9, badgeY+8, badgeX+13, badgeY+11, store[4])
        p.line(badgeX+13, badgeY+11, badgeX+19, badgeY+5, store[4])
    else
        center(store[1], y+4, "normal", w-10, store[4])
        center(tagline, y+18, store.tall and "small" or "tiny", copyWidth, colors.paper)
    end
    if store.flag then
        local flagX, flagY = x+w-20, y+h-12
        p.fill(flagX, flagY, 14, 8, 0xa7a2a0)
        for stripe = 0, 3 do p.fill(flagX, flagY+stripe*2, 14, 1, 0x815b6c) end
        p.fill(flagX, flagY, 6, 5, 0x53627f)
        p.fill(flagX+1, flagY+1, 1, 1, 0xbbbdba)
        p.fill(flagX+4, flagY+3, 1, 1, 0xbbbdba)
    end
    return x, y, w, h
end

local function cabinSiding(p, ax, ay, bx, by, u, v, s, t)
    for i = 1, 4 do
        local r = i/5
        p.line(ax+(u-ax)*r, ay+(v-ay)*r, bx+(s-bx)*r, by+(t-by)*r, 0x684e3e)
    end
end

local function cabinPorch(p, c, b, left, right, front, eave)
    local x, y = b.x, b.y+b.d
    local deckLeft, deckRear = c:point(x+29, y-2)
    local deckRight, deckFront = c:point(x+b.w-8, y+20)
    local z = c.scale/100
    p.fill(deckLeft+2, deckRear, deckRight-deckLeft, deckFront-deckRear+4*z, 0x53604a)
    p.fill(deckLeft, deckRear, deckRight-deckLeft, deckFront-deckRear, 0x987252)
    for plank = 3, 16, 4 do p.line(deckLeft, deckRear+plank*z, deckRight, deckRear+plank*z, 0xb08c66) end
    local stair = c:point(x+67, y+20)
    for i = 0, 2 do p.fill(stair-10*z, deckFront+i*2*z, 20*z, 2*z, i == 1 and 0xb79874 or 0x796249) end
    p.line(deckLeft, deckFront, stair-10*z, deckFront, 0x533f32, 2)
    p.line(stair+10*z, deckFront, deckRight, deckFront, 0x533f32, 2)
    for _, offset in ipairs({ 32, 52, 82, 104, 128, 146 }) do
        local post = c:point(x+offset, y+20)
        p.fill(post-1*z, deckFront-6*z, 2*z, 7*z, 0x5d4737)
    end
    if front-eave > 7 then
        for i = 1, 3 do
            local px = left + (right-left)*(i*0.21+0.09)
            p.fill(px-6*z, eave+2*z, 12*z, math.min(8*z, front-eave-3*z), 0x4b4943)
            p.fill(px-5*z, eave+3*z, 10*z, 2*z, 0xc6a078)
        end
    end
    local porchLeft, roofRear = c:raisedPoint(x+23, y-1, 19)
    local porchRight, roofFront = c:raisedPoint(x+b.w-5, y+16, 16)
    p.fill(porchLeft, roofRear, porchRight-porchLeft, roofFront-roofRear, 0x536759)
    p.fill(porchLeft, roofFront-2*z, porchRight-porchLeft, 3*z, 0xa68f6e)
    for _, offset in ipairs({ 32, 82, 125, 146 }) do
        local u, v = c:raisedPoint(x+offset, y+16, 15)
        local s, t = c:point(x+offset, y+16)
        p.line(u, v, s, t, 0x684b38, 2)
    end
end

local function aFrameGarage(p, c, b)
    local east, south = b.x+b.w, b.y+b.d
    local ax, ay = c:point(b.x, b.y)
    local bx, by = c:point(east, south)
    local u, v = c:raisedPoint(b.x-2, b.y, b.h)
    local s, t = c:raisedPoint(east+2, south, b.h)
    local ridgeX, ridgeY = c:raisedPoint(b.x+b.w/2, b.y, b.h+30)
    local peakX, peakY = c:raisedPoint(b.x+b.w/2, south, b.h+30)
    if c.x < b.x then quad(p, ax, ay, ax, by, u, t, u, v, 0x59483e)
    elseif c.x > east then quad(p, bx, ay, bx, by, s, t, s, v, 0x59483e) end

    quad(p, u, v, ridgeX, ridgeY, peakX, peakY, u, t, 0x9a9f9c)
    quad(p, ridgeX, ridgeY, s, v, s, t, peakX, peakY, 0x666e71)
    for i = 1, 10 do
        local f = i/11
        local y = v+(t-v)*f
        local midX, midY = ridgeX+(peakX-ridgeX)*f, ridgeY+(peakY-ridgeY)*f
        p.line(u+1, y, midX, midY, i%3 == 0 and 0x92918a or 0xb3b5ae)
        p.line(midX, midY, s-1, y, 0x858687)
    end
    p.line(ridgeX, ridgeY, peakX, peakY, 0xc0c3b9, 2)
    p.line(u, v, u, t, 0xa3a89f, 2)
    p.line(s, v, s, t, 0x929693, 2)
    if c.y > south then
        quad(p, ax, by, bx, by, s, t, u, t, 0x896a53)
        p.tri(u, t, peakX, peakY, s, t, 0x96765a)
        p.line(u, t, peakX, peakY, 0x454e50, 2)
        p.line(peakX, peakY, s, t, 0x454e50, 2)
        local z = c.scale/100
        local left, top = (ax+bx)/2-20*z, math.min(by-7*z, t+3*z)
        p.fill(left-2*z, top-2*z, 44*z, by-top+2*z, 0x473d38)
        p.fill(left, top, 40*z, by-top-1, 0x908c7c)
        for row = top+4*z, by-2, 4*z do p.line(left, row, left+40*z, row, 0x6a6b61) end
    elseif c.y < b.y then
        quad(p, ax, ay, bx, ay, s, v, u, v, 0x775c4c)
        p.tri(u, v, ridgeX, ridgeY, s, v, 0x886b55)
    end
end

local function parkingVent(p, camera, vent, roofHeight)
    local x, y = camera:point(vent.x, vent.y, vent.h)
    local u, v = camera:point(vent.x+vent.w, vent.y+vent.d, vent.h)
    local left, base = camera:point(vent.x, vent.y+vent.d, roofHeight)
    local right = camera:point(vent.x+vent.w, vent.y+vent.d, roofHeight)
    quad(p, x, v, u, v, right, base, left, base, 0x52606c)
    p.fill(x, y, u-x, v-y, 0xa1a9aa)
    p.fill(x+2, y+2, u-x-4, v-y-4, 0x374957)
    for i = 1, 4 do
        local grill = x+(u-x)*i/5
        p.line(grill, y+2, grill, v-3, 0x95a4aa)
    end
    p.line(x+1, v, u-1, v, 0xc5c6b6)
end

function Renderer:building(g, b)
    local p, c, detail = self.p, g.camera, g.state.detail
    if CourseScenery.draw(p, c, b) then return end
    if b.style == "aFrameGarage" then aFrameGarage(p, c, b); return end
    local colorset = roofs[b.style] or roofs.brick
    local mark = roofMarks[b.sign] or (b.style == "team" and roofMarks.team)
    local ax, ay = c:point(b.x, b.y)
    local bx, by = c:point(b.x+b.w, b.y+b.d)
    local project = b.style == "cabin" and c.raisedPoint or c.point
    local u, v = project(c, b.x, b.y, b.h)
    local s, t = project(c, b.x+b.w, b.y+b.d, b.h)
    if c.y > b.y+b.d then
        -- Facing walls follow both roof corners, which have distinct world offsets.
        quad(p, ax, by, bx, by, s, t, u, t, colorset[3])
        if b.style == "redtag" then
            local a, d = (ax+u)*0.5, (bx+s)*0.5
            local mid = (by+t)*0.5
            quad(p, ax, by, bx, by, d, mid, a, mid, 0x546a79)
            for i = 1, 11 do
                local f = i/12
                p.line(ax+(bx-ax)*f, by, a+(d-a)*f, mid, 0xd3c5b5)
            end
            if detail > 0 and by-t > 5 then storefront(p, ax, bx, by, u, s, t, 0xb74254) end
        elseif b.style == "djx" then
            for i = 1, 11 do
                local f = i/12
                p.line(ax+(bx-ax)*f, by, u+(s-u)*f, t, 0x7aa5b9)
            end
            for _, f in ipairs({ 0.22, 0.45, 0.67, 0.87 }) do
                p.line(ax+(u-ax)*f, by+(t-by)*f, bx+(s-bx)*f, by+(t-by)*f, 0x8cb4c6)
            end
        elseif b.style == "cabin" then
            cabinSiding(p, ax, by, bx, by, u, t, s, t)
            cabinPorch(p, c, b, ax, bx, by, t)
        elseif detail > 0 and awnings[b.sign] and bx-ax > 30 and by-t > 5 then
            storefront(p, ax, bx, by, u, s, t, awnings[b.sign])
        else
            facade(p, ax, by, bx, by, (u+s-ax-bx)/2, t-by, b.h, detail)
        end
    elseif c.y < b.y then
        quad(p, ax, ay, bx, ay, s, v, u, v, colorset[3])
        if b.style == "cabin" then cabinSiding(p, ax, ay, bx, ay, u, v, s, v)
        else facade(p, ax, ay, bx, ay, (u+s-ax-bx)/2, v-ay, b.h, detail) end
    end
    if c.x > b.x+b.w then
        quad(p, bx, ay, bx, by, s, t, s, v, colorset[4])
        if b.style == "cabin" then cabinSiding(p, bx, ay, bx, by, s, v, s, t)
        else facade(p, bx, ay, bx, by, s-bx, (v+t-ay-by)/2, b.h, detail) end
    elseif c.x < b.x then
        quad(p, ax, ay, ax, by, u, t, u, v, colorset[4])
        if b.style == "cabin" then cabinSiding(p, ax, ay, ax, by, u, v, u, t)
        else facade(p, ax, ay, ax, by, u-ax, (v+t-ay-by)/2, b.h, detail) end
    end
    p.fill(u, v, s-u, t-v, colorset[2])
    p.fill(u+3, v+3, s-u-6, t-v-5, colorset[1])
    p.fill(u+3, t-3, s-u-3, 3, colorset[3])
    if b.style == "djx" then
        p.fill(u+6, v+7, s-u-12, 2, 0x85e3ed)
        for y = v+17, t-17, 13 do
            p.line(u+8, y, s-8, y, 0x54798e)
        end
    elseif b.style == "academy" and s-u > 16 then
        p.fill(u+7, v+8, s-u-14, 2, 0xc19450)
        p.fill(u+7, t-7, s-u-14, 2, 0x517a80)
    elseif b.style == "house" or b.style == "yardShed" then
        local ridge = (v+t)*0.5
        p.fill(u+3, v+3, s-u-6, ridge-v-3, colorset[5])
        p.line(u+3, ridge, s-4, ridge, colorset[4])
    elseif b.style == "cabin" then
        local ridge = (v+t)*0.5-4*c.scale/100
        p.fill(u+3, v+3, s-u-6, ridge-v-3, colorset[5])
        p.line(u+3, ridge, s-4, ridge, 0x819185, 2)
        for seam = u+13, s-12, 14 do
            p.line(seam, v+4, seam, ridge-2, 0x53685f)
            p.line(seam, ridge+2, seam, t-4, 0x53685f)
        end
        local chimney = u+(s-u)*0.68
        p.fill(chimney+3, ridge-5, 16, 17, 0x394c48)
        p.fill(chimney, ridge-8, 16, 17, 0x7e7770)
        p.fill(chimney-1, ridge-9, 18, 3, 0x9b8d7d)
        local z = c.scale/100
        for _, offset in ipairs({ 0.31, 0.71 }) do
            local dx, dy = u + (s-u)*offset, ridge + (t-ridge)*0.44
            p.fill(dx-9*z, dy-8*z, 18*z, 19*z, 0x957552)
            p.fill(dx-5*z, dy-5*z, 10*z, 13*z, 0x4c5752)
            p.fill(dx-4*z, dy-4*z, 8*z, 3*z, 0xd1b798)
            p.tri(dx-12*z, dy-8*z, dx, dy-19*z, dx+12*z, dy-8*z, 0x324f43)
            p.line(dx-12*z, dy-8*z, dx, dy-19*z, 0xb6a38a, 2)
            p.line(dx, dy-19*z, dx+12*z, dy-8*z, 0xb6a38a, 2)
        end
    end
    if detail > 0 then
        local a, e = (u+s)*0.5, (v+t)*0.5
        if g.room == g.map.mallInterior then
            storeFixtures(p, b, u, v, s, t, c.scale)
        elseif g.inside then
            for i = 0, 2 do
                local k = u+5+i*(s-u-11)*0.34
                p.fill(k, v+5, 13, 9, 0x494452)
                p.fill(k+1, v+5, 11, 2, i == 0 and 0xefb876 or 0x789c99)
                p.fill(k+3, v+8, 7, 3, 0x646575)
            end
            if b.style == "bench" then
                p.fill(s-18, t-10, 8, 5, 0x51424a)
                p.line(s-16, t-11, s-8, t-15, 0xefba82)
            end
        elseif not mark and b.sign ~= "faa" and b.sign ~= "parking" and b.style ~= "cabin" and s-u > 27 and t-v > 28 then
            p.fill(u+8, v+8, s-u-16, 1, colorset[5])
            p.fill(u+8, t-12, s-u-16, 1, colorset[5])
            p.fill(a-14, e-11, 30, 19, colorset[4])
            p.fill(a-14, e-11, 28, 15, colorset[5])
            p.fill(a-11, e-8, 11, 9, colorset[3])
            for i = 0, 3 do p.fill(a+1+i*3, e-8, 1, 9, colorset[3]) end
            if detail == 2 and b.h > 42 then
                p.fill(s-27, v+14, 13, 10, colorset[3])
                p.fill(s-27, v+13, 11, 7, colorset[2])
                p.line(s-19, v+15, s-15, v+6, 0x333b51)
            end
        end
    end
    if b.sign == "parking" then
        for _, vent in ipairs(self.parkingVents) do parkingVent(p, c, vent, b.h) end
    end
    if mark then
        if b.style == "redtag" then
            p.fill(u+4, v+3, s-u-8, 6, 0xb74254)
            if detail > 0 then
                for i = 0, 1 do
                    local x = u+18+i*(s-u-55)
                    p.fill(x+2, v+15, 18, 11, 0xb9ab9f)
                    p.fill(x, v+13, 18, 10, 0x8c8889)
                    p.fill(x+2, v+15, 14, 2, 0xb2a9a5)
                end
            end
        end
        local left, top, width, height, zoom = markBounds(b, mark, u, v, s, t)
        if left and left+width > 0 and top+height > 0 and left < 480 and top < 320 then
            if not p.bitmap(mark.asset, left, top, zoom) then paintRoofMark(p, b, left, top, width, height) end
        end
    end
    if b.sign == "academy" then
        local left, top, width, height, scale = academySignBounds(u, s, t)
        if left then
            p.fill(left-2, top+2, width+4, height+1, 0x142833)
            Signage.wordmark(p, "s_academy", "REVERNEAU", left, top, width, height, scale, 0xffd382, "AERIAL ACADEMY")
        end
    elseif b.sign == "beer" then
        BeerSigns.exterior(p, u, s, t)
    elseif b.sign == "faa" and s-u >= 48 and t-v >= 44 then
        FAAArt.seal(p, (u+s)*0.5, (v+t)*0.5-6, c.scale/100)
    elseif hobbyStores[b.sign] then
        local left, top, width, height = drawHobbySign(p, hobbyStores[b.sign], u, s, t)
        if b.sign == "cnc" and left then
            local bounds = self.storefrontBounds
            bounds.left, bounds.top, bounds.right, bounds.bottom = left, top, left+width, top+height
            g.hudStorefront = bounds
        end
    end
    local left, top, width, height, scale, sign = facadeSignBounds(g, b, u, v, s, t)
    if left then
        Signage.wordmark(p, "s_" .. b.sign, sign[2], left, top, width, height, scale, sign[3] or colors.paper)
    end
end

function Renderer:collect(actor, camera, pad, building)
    local x, y
    if building then
        x, y = actor.x+actor.w/2, actor.y+actor.d/2
        pad = buildingMargin(actor)
    else
        x, y = actor.x, actor.y
    end
    local a, b = camera:point(x, y, actor.z)
    if not visible(a, b, pad) then return end
    if building then
        x = mathx.clamp(camera.x, actor.x, actor.x+actor.w)
        y = mathx.clamp(camera.y, actor.y, actor.y+actor.d)
        self.buildings = self.buildings+1
    elseif actor.halfWidth then
        x = mathx.clamp(camera.x, x-actor.halfWidth, x+actor.halfWidth)
    end
    local n = self.count+1
    local entry = self.pool[n] or {}
    self.pool[n], self.visible[n], self.count = entry, entry, n
    entry.actor, entry.building, entry.x, entry.y, entry.covered = actor, building, a, b, false
    entry.depth, entry.order = mathx.distance2(x, y, camera.x, camera.y), n
    if actor.kind == "advertisement" then
        self.adEntryCount = self.adEntryCount+1
        self.adEntries[self.adEntryCount] = entry
    end
    local support = actor.support
    if support then
        local nearX = mathx.clamp(camera.x, support.x, support.x+support.w)
        local nearY = mathx.clamp(camera.y, support.y, support.y+support.d)
        entry.depth = math.min(entry.depth, mathx.distance2(nearX, nearY, camera.x, camera.y))
    end
end

-- Reuse a conservative shortlist until the camera crosses into the next district slice.
-- The normal projected culling and source order still apply within the shortlist.
function Renderer:nearbyScenery(map, room, camera)
    local scene, size = self.scenery, 192
    local col, row = math.floor(camera.x/size), math.floor(camera.y/size)
    local scale = math.min(camera.scale, 85)/100
    if scene.map == map and scene.room == room and scene.col == col and scene.row == row and scene.scale == scale then
        return scene
    end
    scene.map, scene.room, scene.col, scene.row, scene.scale = map, room, col, row, scale
    local left, top = col*size-240/scale, row*size-160/scale
    local right, bottom = (col+1)*size+240/scale, (row+1)*size+160/scale
    local function inView(x, y, pad)
        local margin = pad/scale
        return x >= left-margin and x <= right+margin and y >= top-margin and y <= bottom+margin
    end
    local buildings, props, ads = scene.buildings, scene.props, scene.ads
    local n = 0
    for _, building in ipairs((room or map).buildings) do
        if inView(building.x+building.w/2, building.y+building.d/2, buildingMargin(building)) then
            n = n+1
            buildings[n] = building
        end
    end
    for i = n+1, #buildings do buildings[i] = nil end
    n = 0
    local placed = self.ads[room or map]
    if placed then
        for _, ad in ipairs(placed) do
            if inView(ad.x, ad.y, 142) then
                n = n+1
                ads[n] = ad
            end
        end
    end
    for i = n+1, #ads do ads[i] = nil end
    n = 0
    if not room then
        for _, prop in ipairs(self.props) do
            if inView(prop.x, prop.y, prop.kind == "truss" and 120 or 40) then
                n = n+1
                props[n] = prop
            end
        end
    end
    for i = n+1, #props do props[i] = nil end
    return scene
end

function Renderer:layerTrees(camera)
    local zoom = camera.scale/100
    for _, tree in ipairs(self.visible) do
        local trunk = tree.actor
        if trunk.kind == "tree" then
            local near, roofDepth = math.huge, nil
            local canopyLeft, canopyTop = tree.x-22*zoom, tree.y-42*zoom
            local canopyRight = tree.x+22*zoom
            for _, entry in ipairs(self.visible) do
                local b = entry.actor
                if entry.building and not b.feature and trunk.x >= b.x-12 and trunk.x <= b.x+b.w+12
                    and (trunk.y <= b.y or trunk.y >= b.y+b.d) then
                    local left, top = camera:point(b.x, b.y, b.h)
                    local right, bottom = camera:point(b.x+b.w, b.y+b.d, b.h)
                    if canopyLeft < right and canopyRight > left and canopyTop < bottom and tree.y > top then
                        local distance = mathx.distance2(trunk.x, trunk.y, mathx.clamp(trunk.x, b.x, b.x+b.w),
                            mathx.clamp(trunk.y, b.y, b.y+b.d))
                        if distance < near then
                            near = distance
                            -- The tree sprite rises north from its trunk. Compare the trunk to
                            -- the overlapping roof edge, even when a long facade is near the camera.
                            roofDepth = trunk.y >= b.y+b.d and math.min(tree.depth, entry.depth-1)
                                or math.max(tree.depth, entry.depth+1)
                        end
                    end
                end
            end
            if roofDepth then tree.depth = roofDepth end
        end
    end
end

function Renderer:protectAdSpace(x, y, w, h)
    if x+w < 0 or x > 480 or y+h < 0 or y > 320 then return end
    local index = self.adCount+1
    local box = self.adProtection[index] or {}
    box[1], box[2], box[3], box[4] = x, y, x+w, y+h
    self.adProtection[index], self.adCount = box, index
end

local function adInsideFrame(g, left, top, width, height)
    return top >= 24 and top+height <= (g.hudFooterY or 279)+1 and left >= -4 and left+width <= 480
end

function Renderer:adFits(g, left, top, width, height, rooftop)
    local right, bottom = left+width+4, top+height+4
    local viewTop = rooftop and 0 or 24
    local viewBottom = rooftop and 320 or (g.hudFooterY or 279)+1
    if right <= 0 or left >= 480 or bottom <= viewTop or top >= viewBottom then return false end
    for n = rooftop and self.roofGuardStart or 1, self.adCount do
        local box = self.adProtection[n]
        if left-3 < box[3] and right > box[1] and top-3 < box[4] and bottom > box[2] then return false end
    end
    return true
end

function Renderer:screenAds(g, gates, index)
    if self.adEntryCount == 0 then return end
    local camera, player = g.camera, g.player
    local focus, mode = g:focus()
    local raised = mode == "rcPlane" or mode == "rcCrawler" or mode == "drone" and g.inside
    local project = raised and camera.raisedPoint or camera.point
    local x, y = project(camera, focus.x, focus.y, focus.z or 0)
    self.adCount = 0
    local mapLeft, mapWidth = HUD.minimapSize(g)
    self:protectAdSpace(mapLeft-2, 4, mapWidth+5, (g.hudMapBottom or HUD.mapBottom)-1)
    -- The rider and HUD are composited after the roof boards.
    self.roofGuardStart = self.adCount+1
    if g.inside or g.drone.active or g.rc:focus() then
        if mode == "foot" then self:protectAdSpace(x-19, y-23, 38, 34)
        else self:protectAdSpace(x-23, y-29, 46, 49) end
    end

    if index and gates[index] then
        local gate = gates[index]
        local gx, gy = camera:point(gate[1], gate[2])
        local radius = gate[4]*camera.scale/100+12
        self:protectAdSpace(gx-radius, gy-radius-gate[7], radius*2, radius*2+gate[7])
    end
    if g.drone.active and not g.drone.returning then
        local run = g.expansion.run
        local subject = run and not run.finished and (run.subject or run.job.follow and run.objective.point)
        if subject then
            local px, py = camera:raisedPoint(subject[1], subject[2], subject[3] or 8)
            self:protectAdSpace(px-24, py-16, 48, 32)
        end
        local mark = g.mavix.run and g.mavix.run:current()
        if mark then
            local px, py = camera:point(mark.x, mark.y, g.mavix.run.spec.height)
            local radius = mark.radius*camera.scale/100+2
            self:protectAdSpace(px-radius, py-radius, radius*2, radius*2)
            if mark.targetX then
                local u, v = camera:point(mark.targetX, mark.targetY, g.space:floor(mark.targetX, mark.targetY, 0)+8)
                self:protectAdSpace(u-16, v-11, 32, 22)
            end
        end
    end
    if not g.drone.active and not g.rc:focus() then
        local exit = Entrances.exit(g)
        if exit then
            local px, py = camera:point(exit[1], exit[2])
            self:protectAdSpace(px-23, py-13, 46, 26)
        elseif not g.inside then
            for _, door in ipairs(Entrances.sites) do
                if door.available(g) then
                    local point = g.map[door.place]
                    local px, py = camera:point(point[1], point[2])
                    self:protectAdSpace(px-23, py-14, 46, 28)
                end
            end
        end
        local tx, ty = g:destination()
        if tx then
            local px, py = camera:point(tx, ty)
            self:protectAdSpace(px-22, py-26, 44, 48)
        end
    end
    for _, entry in ipairs(self.visible) do
        local b = entry.actor
        if entry.building and (signs[b.sign] or retailSigns[b.sign] or hobbyStores[b.sign]
            or b.sign == "beer" or b.sign == "academy" or b.style == "team") then
            local u, v = camera:point(b.x, b.y, b.h)
            local s, t = camera:point(b.x+b.w, b.y+b.d, b.h)
            local mark = roofMarks[b.sign] or (b.style == "team" and roofMarks.team)
            if mark then
                local l, top, w, h = markBounds(b, mark, u, v, s, t)
                if l then self:protectAdSpace(l, top, w, h) end
            end
            if b.sign == "academy" then
                local left, top, width, height = academySignBounds(u, s, t)
                if left then self:protectAdSpace(left-2, top, width+4, height+3) end
            elseif b.sign == "beer" then self:protectAdSpace(BeerSigns.exteriorBounds(u, s, t))
            elseif hobbyStores[b.sign] then self:protectAdSpace(hobbySignBounds(u, s, t, hobbyStores[b.sign]))
            else
                local left, top, width, height = facadeSignBounds(g, b, u, v, s, t)
                if left then self:protectAdSpace(left-2, top-2, width+4, height+4) end
                if b.sign == "faa" and s-u >= 48 and t-v >= 44 then
                    local z, x, y = camera.scale/100, (u+s)*0.5, (v+t)*0.5-6
                    self:protectAdSpace(x-16*z, y-13*z, 32*z, 26*z)
                end
            end
        elseif b.shopper and g.drone.active and not g.drone.returning then
            local x = b.cart and 22 or 11
            self:protectAdSpace(entry.x-x, entry.y-22, x*2, 36)
        elseif b.contact or b.job or b.id and (b.kind == "ped" or b.kind == "faaOfficer") then
            if mathx.distance2(player.x, player.y, b.x, b.y) < 136^2 then
                self:protectAdSpace(entry.x-19, entry.y-43, 38, 52)
            end
        end
    end
    -- Prefer complete boards, then use authored mount order so a camera nudge cannot swap nearby ads.
    for pass = 1, 2 do
        for i = 1, self.adEntryCount do
            local entry = self.adEntries[i]
            local ad = entry.actor
            local compact = self.p.compactAds or ad.mount.compact
            local left, top, width, height = Signage.bounds(self.p, camera, ad, compact)
            local preferred = adInsideFrame(g, left, top, width, height)
            if preferred == (pass == 1) then
                local fits = self:adFits(g, left, top, width, height, ad.support)
                entry.covered, entry.compact = not fits, compact
                if fits then self:protectAdSpace(left-3, top-3, width+7, height+7) end
            end
        end
    end
end

local function contactKey(actor)
    return actor.contact or (actor.job and actor.job.place) or actor.district or actor.id
end

local function trackedConversation(g)
    local talk = g.missions:conversation()
    if not talk then return end
    if not g.inside then return talk.place end
    if g.room.door == talk.place then return talk.roomContact or talk.place end
end

function Renderer:resolveNamedContacts(g)
    local named, hasDuplicates, prompt, tracked, critical = self.namedContacts, false
    local function rank(actor)
        local role = contactKey(actor)
        if prompt and (prompt == role or prompt == actor.id) then return 3 end
        if tracked and tracked == role then return 2 end
        if critical and critical == role then return 1 end
        return 0
    end
    for _, entry in ipairs(self.visible) do
        local actor = entry.actor
        local name = (actor.kind == "ped" or actor.kind == "faaOfficer") and actor.id
        if name then
            local prior = named[name]
            if not prior then named[name] = entry
            else
                if not hasDuplicates then
                    prompt, tracked, critical = g:characterCue(), trackedConversation(g), g:missionContact()
                    hasDuplicates = true
                end
                local p, other = g.player, prior.actor
                local thisRank, otherRank = rank(actor), rank(other)
                if thisRank > otherRank or thisRank == otherRank
                    and mathx.distance2(p.x, p.y, actor.x, actor.y) < mathx.distance2(p.x, p.y, other.x, other.y) then
                    named[name] = entry
                end
            end
        end
    end
    if hasDuplicates then
        local keep = 0
        for _, entry in ipairs(self.visible) do
            local actor = entry.actor
            if actor.kind ~= "ped" and actor.kind ~= "faaOfficer" or not actor.id or named[actor.id] == entry then
                keep = keep+1
                self.visible[keep] = entry
            end
        end
        self.count = keep
    end
    for name in pairs(named) do named[name] = nil end
end

function Renderer:actors(g, vista)
    local c, m, room = g.camera, g.map, g.room
    self.buildings, self.count, self.adEntryCount = 0, 0, 0
    local scene = self:nearbyScenery(m, room, c)
    for _, b in ipairs(scene.buildings) do
        if not b.hidden and not b.baked then self:collect(b, c, 0, true) end
    end
    if not vista and room ~= m.interior then
        for _, ad in ipairs(scene.ads) do self:collect(ad, c, 142) end
    end
    if g.inside then
        if room == m.interior then
            self:collect(self.jb, c, 26)
            local talk = g.dialogue
            local talking = talk and (talk.lines[1][1] == "blunte" or talk.lines[talk.line][1] == "blunte")
            self.blunte.soldering = not talking
            self.blunte.facing = talking and mathx.facing(g.player.x-self.blunte.x, g.player.y-self.blunte.y) or "n"
            self:collect(self.blunte, c, 32)
        elseif room == m.mallInterior then
            self:collect(self.vega, c, 26)
            for i = 1, g.mall:shopperCount() do self:collect(g.mall.shoppers[i], c, 30) end
        elseif room == m.stormInterior then
            g.lab:renderActors(self, g)
        elseif room == m.djxInterior then
            self:collect(self.djxStaff, c, 26)
            for _, drone in ipairs(g.djxDemo.actors) do self:collect(drone, c, 58) end
        elseif room == m.academyInterior then
            self:collect(g.mavix.actor, c, 26)
            for _, drone in ipairs(g.academyDemo.actors) do self:collect(drone, c, 58) end
        elseif room == m.beerInterior then
            self:collect(self.tess, c, 26)
            self:collect(self.ipaRegular, c, 26)
            self:collect(self.tapRegular, c, 26)
            self:collect(self.beerChuggy, c, 26)
            self:collect(self.beerHeadroom, c, 26)
            if g.state.story >= 5 then
                self:collect(self.beerFlick, c, 26)
                local arcadeSide = g.player.x >= room.arcade[1] and g.player.y >= room.arcade[2]+75
                local rivalsHere = arcadeSide and cabinets[2].pack
                local spider = g:leftoversReady() and self.foodSpider
                    or g.rc:loanerHost() and self.borrowedSpider or rivalsHere and self.arcadeSpider or self.beerSpider
                self:collect(spider, c, 26)
                self:collect(rivalsHere and self.arcadeBot or self.beerBot, c, 26)
                local guest = g.encounters:boothGuest(g)
                local vannyInBooth = guest and guest.guest == "vanny" and not arcadeSide
                if cabinets.crewGate and not vannyInBooth then self:collect(self.arcadeVanny, c, 26) end
                if guest and (guest.guest ~= "vanny" or vannyInBooth or not cabinets.crewGate) then
                    self.beerGuest.id, self.beerGuest.style = guest.guest, guest.style
                    self:collect(self.beerGuest, c, 26)
                end
            elseif g.state.introduced & spiderIntroBit ~= 0 then
                self:collect(self.beerSpider, c, 26)
            end
        end
        self.indoorActivity:collect(self, g)
    else
        for _, p in ipairs(scene.props) do self:collect(p, c, p.kind == "truss" and 120 or 40) end
        local pop, density = g.population, g.state.density
        if density > 0 then
            for _, person in ipairs(pop.people) do
                if density == 2 or person.lightCrowd then self:collect(person, c, 24) end
            end
        end
        for _, car in ipairs(pop.traffic.active) do self:collect(car, c, 29) end
        for _, head in ipairs(pop.traffic.heads) do self:collect(head, c, 32) end
        self:collect(self.bin, c, 26)
        local openingTalk = g.dialogue and g.dialogue.lines == content.dialogue.dumpster
        if g.state.story >= 2 or openingTalk then
            self:collect(self.bot, c, 26)
        end
        if g.state.story == 2 or openingTalk and (g.intro == content.people.spider
            or g.state.introduced & spiderIntroBit ~= 0) then
            self:collect(self.spider, c, 26)
        end
        if g.state.story == 5 then
            local place = g:chasePlace()
            local anchor = m[place]
            self.chase.x, self.chase.y, self.chase.contact = anchor[1], anchor[2]-9, place
            self.mika.x, self.mika.y = anchor[1]+17, anchor[2]-5
            self:collect(self.chase, c, 26)
            self:collect(self.mika, c, 26)
        end
        if g.state.packJob == 1 and not g.missions:packSearch() then self:collect(self.backpack, c, 22) end
        for _, actor in ipairs(g.encounters.actors) do
            if g.encounters:actorVisible(actor) then self:collect(actor, c, 24) end
        end
        for _, drone in ipairs(g.encounters.parkDrones) do self:collect(drone, c, 24) end
        for _, drone in ipairs(g.encounters.cameraDrones) do self:collect(drone, c, 38) end
        local expansion = g.expansion
        if expansion then
            local jbVisible = false
            for _, actor in ipairs(expansion.actors) do
                if expansion:actorVisible(actor) then
                    self:collect(actor, c, 24)
                    if actor.job.place == "jbHouse" then jbVisible = true end
                end
            end
            if g.state.courier == 2 and not jbVisible then self:collect(self.homeJb, c, 24) end
            local car = expansion:vehicle()
            if car then self:collect(car, c, 24) end
            if g.state.story >= 5 and density > 0 then
                for _, actor in ipairs(expansion.spectators) do self:collect(actor, c, 24) end
            end
            if expansion.run and expansion.run.rival then self:collect(expansion.run.rival, c, 28) end
        end
        for _, actor in ipairs(g.rc:actors()) do self:collect(actor, c, 24) end
        if g.records:visible(g) then self:collect(g.records.bot, c, 24) end
        local active = g.rc:focus()
        if active then self:collect(active, c, 34) end
    end
    g.airspace:renderActors(self, g)
    for _, actor in ipairs(g.activity.visible) do self:collect(actor, c, 46) end
    if not vista then self:collect(g.player, c, g.mounted and 26 or 25) end
    for i = #self.visible, self.count+1, -1 do self.visible[i] = nil end
    self:resolveNamedContacts(g)
    for i = #self.visible, self.count+1, -1 do self.visible[i] = nil end
    if not g.inside then self:layerTrees(c) end
    table.sort(self.visible, sortBackToFront)
    return self.visible
end

local function pedAsset(style, facing, frame)
    return "ped" .. style .. "_" .. facing .. (frame or 0)
end

local clubDistricts = {
    rcBashTalk = "bash", rcCrawlerTalk = "crawl", rcRaceTalk = "sprint",
    rcClubTalk = "wing", rcHangarTalk = "wing", rcHeliTalk = "wing",
}

function Renderer:sprite(g, entry, dark)
    local p, c, x, y = self.p, g.camera, entry.x, entry.y
    local a, z = entry.actor, c.scale/100
    local kind = a.kind
    if g.airspace:renderSprite(self, g, entry) then return end
    if g.lab:renderSprite(self, g, entry) then return end
    if kind == "indoorActivity" then IndoorActivity.drawActor(p, c, entry, g.elapsed); return end
    if kind == "player" and g.mounted then
        Paint.rider(p, x, y, z, a.style, a.facing or "s")
        return
    end
    if kind == "ped" and a.streetJob then
        if self.floor.fast then Paint.person(p, x, y-19*z, z, a.style, a.facing or "s", true)
        else Paint.streetWorker(p, x, y, z, a) end
        return
    end
    if kind == "ped" or kind == "player" then
        local facing = a.facing or "s"
        local club = a.club or clubDistricts[a.district]
        if a.job then
            club = a.job.kind == "rcPlane" and "wing" or a.job.kind == "rcCrawler" and "crawl"
                or a.job.kind == "rcCar" and (a.job.sprint and "sprint" or "bash") or club
        end
        if club then
            Paint.clubPilot(p, x, y, z, a.style, facing, club, self.floor.fast)
            if club ~= "wing" then Paint.pistolRadio(p, x, y-9*z, z, facing, a.style) end
            return
        end
        if a.cart then
            local offset = cartOffsets[a.facing]
            local tx, ty = x+offset[1]*z, y+offset[2]*z
            local across = a.facing == "e" or a.facing == "w"
            local cw, ch = (across and 18 or 12)*z, (across and 12 or 18)*z
            local left, top = tx-cw/2, ty-ch/2
            p.fill(left-2, top+2, cw+4, ch+1, 0x302c36)
            p.fill(left, top, cw, ch, 0xe05a60)
            p.fill(left+2, top+2, cw-4, ch-4, 0x492f47)
            p.fill(left+3, top+3, cw-6, 2, 0xffefca)
            p.fill(left+3, top+ch-4, cw-6, 2, 0xff9894)
            local handle = across and (a.facing == "w" and left+cw or left-2)
            if across then
                p.fill(handle, top+1, 2, ch-2, 0xffefca)
            else
                p.fill(left+1, a.facing == "n" and top+ch or top-2, cw-2, 2, 0xffefca)
            end
        end
        local head = y-19*z
        if not p.bitmap(pedAsset(a.style, facing, a.frame), x-8*z, head, c.scale)
            and (not self.floor.fast or kind == "player" or a.shopper or a.id or a.contact or a.job) then
            Paint.person(p, x, head, z, a.style, facing, self.floor.fast, a.frame)
        end
        if a.staff then
            p.fill(x-4*z, y-11*z, 8*z, 6*z, 0xb6334b)
            p.fill(x+z, y-10*z, 2*z, 1*z, 0xf9e6cc)
        end
        if a.contact == "blunte" then
            local board = g.room.blunteWorkpiece
            local u, v = c:raisedPoint(board[1], board[2], 17)
            local tip = u+math.sin(g.elapsed*5.1)*4*z
            p.fill(u-6*z, v-2*z, 12*z, 5*z, 0x284b4b)
            p.fill(u-4*z, v+z, 8*z, 1*z, 0xb69064)
            if a.soldering then
                p.line(x+6*z, y-12*z, tip, v+z, 0x34303e)
                p.fill(x+5*z, y-13*z, 3*z, 3*z, 0xd9a77d)
                if g.state.fx == 1 and g.elapsed%2.6 < 0.14 then
                    p.line(tip-3*z, v-3*z, tip+3*z, v+3*z, 0xf1bb79)
                    p.fill(tip-z, v, 2*z, 2*z, 0xffe3a7)
                end
            end
        end
        local controller = a.controller
        if kind == "player" and not g.mounted then
            if g.drone.active then controller = g.drone.spec.cameraOnly and hardware.camera or hardware.radio
            elseif g.rc.run then controller = g.rc.run.job.kind == "rcPlane" and hardware.radio or hardware.wheel end
        end
        if controller == hardware.wheel then
            Paint.pistolRadio(p, x, y-9*z, z, facing, a.style)
        elseif controller then
            p.bitmap(controller.asset, x-7*z, y-13*z, c.scale*0.63)
        end
    elseif kind == "skater" then
        local u, v = x, y
        if a.z > 0 then u, v = c:raisedPoint(a.x, a.y, a.z) end
        Paint.skater(p, x, y, z, a, u, v)
    elseif kind == "advertisement" then
        if not entry.covered then Signage.draw(p, c, a, g.elapsed, entry.compact) end
    elseif kind == "cameraDrone" or kind == "academyDrone" then
        local u, v = c:raisedPoint(a.x, a.y, a.z)
        p.shade(x-10*z, y-4*z, 20*z, 9*z, 0x222d38, 40)
        local demo = kind == "academyDrone"
        if demo and a.inspecting then
            local tx, ty = c:raisedPoint(a.targetX, a.targetY, 11)
            if visible(tx, ty, 15) then
                local rim = 12*z
                p.line(u, v, tx-rim, ty, 0x51cedb)
                p.line(u, v, tx+rim, ty, 0x51cedb)
                p.line(tx-rim, ty, tx, ty-6*z, 0xa3f7f3)
                p.line(tx, ty-6*z, tx+rim, ty, 0xa3f7f3)
                p.line(tx-rim, ty, tx, ty+6*z, 0xa3f7f3)
                p.line(tx, ty+6*z, tx+rim, ty, 0xa3f7f3)
                local scan = ((g.elapsed*3)%1-0.5)*10*z
                p.line(tx-rim*0.65, ty+scan, tx+rim*0.65, ty+scan, 0x83f6e4)
            end
        end
        local radius = (demo and 19 or 15)*z
        if not p.bitmap(hardware.camera.aircraft, u-radius, v-radius, demo and c.scale*1.25 or c.scale) then
            Paint.drone(p, u, v, z, 0xc8dce3, demo and 0x9ebbc6 or nil)
        end
        if demo then
            local dx, dy = math.cos(a.yaw), math.sin(a.yaw)
            p.line(u+dx*5*z, v+dy*5*z, u+dx*14*z, v+dy*14*z, 0x283248)
            p.fill(u+dx*13*z-2, v+dy*13*z-2, 5, 5, 0x182536)
            p.fill(u+dx*13*z-1, v+dy*13*z-1, 3, 3, a.inspecting and 0xa4fff3 or 0x6ed1e1)
        end
    elseif kind == "rcCrawler" then
        p.shade(x-12*z, y-5*z, 24*z, 9*z, 0x222d38, 40)
        local layout = a.crawlerLayout or g.rc.run and g.rc.run.layout
        Paint.crawler(p, c, layout, RC.surface, a)
    elseif kind == "rcCar" or kind == "rcPlane" then
        local plane = kind == "rcPlane"
        local orientation = math.floor(a.yaw/(math.pi/4)+0.5)%8
        local u, v = x, y
        if plane then
            u, v = c:raisedPoint(a.x, a.y, a.z)
            p.shade(x-8*z, y-3*z, 16*z, 6*z, 0x222d38, 40)
        end
        local radius = (plane and 20 or 16)*z
        local asset = plane and "rc_plane_" or a.sprint and "rc_sprint_" or "rc_car_"
        if not p.bitmap(asset .. (a.practice and "practice_" or "") .. orientation, u-radius, v-radius, c.scale) then
            local ink = a.practice and (a.style == 1 and colors.gold or 0x9cacdf) or colors.mint
            Paint.rc(p, u, v, z, a.yaw, plane, ink, a.sprint)
        elseif a.practice and a.style == 2 then
            p.fill(u-z, v-z, 3*z, 3*z, 0xc4a8ed)
        end
    elseif kind == "practiceProp" then
        Paint.practiceProp(p, x, y, z, a)
    elseif kind == "heliPad" then
        p.fill(x-40*z, y-21*z, 80*z, 42*z, 0x837955)
        p.fill(x-35*z, y-17*z, 70*z, 34*z, 0x525e55)
        for side = -1, 1, 2 do
            p.fill(x+(side*34-3)*z, y-15*z, 6*z, 7*z, 0xe2b671)
            p.fill(x+(side*34-3)*z, y+8*z, 6*z, 7*z, 0xe2b671)
        end
        p.fill(x-7*z, y-6*z, 2*z, 12*z, 0xd1cfb1)
        p.fill(x+5*z, y-6*z, 2*z, 12*z, 0xd1cfb1)
        p.fill(x-5*z, y-z, 10*z, 2*z, 0xd1cfb1)
    elseif kind == "rcHeli" then
        local u, v = c:raisedPoint(a.x, a.y, a.z)
        p.shade(x-11*z, y-3*z, 22*z, 7*z, 0x222d38, 36)
        Paint.helicopter(p, u, v, z, a)
    elseif kind == "parkDrone" or kind == "duelDrone" or kind == "practiceDrone" then
        local u, v = c:raisedPoint(a.x, a.y, a.z)
        p.shade(x-7*z, y-3*z, 14*z, 6*z, 0x222d38, 40)
        local rival = kind == "duelDrone"
        local frame = a.airframe or (rival and "freestyle" or "whoop")
        local ink = rival and colors.red or a.practice and (a.style == 1 and colors.gold or colors.mint)
        Paint.fpv(p, u, v, z*0.78, frame, ink)
        if rival then p.text(u-13*z, v-23*z, p.tr("RIVAL"), colors.red, "tiny") end
    elseif kind == "truss" then
        local beam = a.beam
        local u, v = c:raisedPoint(beam[1], beam[2], beam[5])
        local s, t = c:raisedPoint(beam[3], beam[4], beam[5])
        quad(p, u, v, s, t, s, t+6*z, u, v+6*z, 0x434655)
        p.line(u, v, s, t, 0xb39e98)
        for i = 1, 5 do
            local t1, t2 = (i-1)/5, i/5
            p.line(u+(s-u)*t1, v+(t-v)*t1, u+(s-u)*t2, v+(t-v)*t2+6*z, 0xbc897b)
        end
    elseif kind == "windsock" then
        local u, v = c:raisedPoint(a.x, a.y, 34)
        p.line(x, y, u, v, 0xb5b6ae)
        p.fill(x-3*z, y-1*z, 7*z, 3*z, 0x777f7b)
        local wx, wy = g.rc:windAt(a.field, g.elapsed)
        local speed = math.sqrt(wx*wx+wy*wy)
        if speed < 1 then
            p.fill(u-2*z, v, 4*z, 9*z, 0xe2976d)
            p.fill(u-2*z, v+4*z, 4*z, 2*z, 0xf6deac)
        else
            local dx, dy = wx/speed*z, wy/speed*z
            local length = math.min(40, 11+speed)
            for stripe = 0, 3 do
                local t1, t2 = stripe/4, (stripe+1)/4
                local x1, y1 = u+dx*t1*length, v+dy*t1*length
                local x2, y2 = u+dx*t2*length, v+dy*t2*length
                local w1, w2 = 4-2.5*t1, 4-2.5*t2
                quad(p, x1-dy*w1, y1+dx*w1, x2-dy*w2, y2+dx*w2,
                    x2+dy*w2, y2-dx*w2, x1+dy*w1, y1-dx*w1,
                    stripe%2 == 0 and 0xe18865 or 0xffdfab)
            end
        end
    elseif kind == "harborBoat" then
        local dx, dy = math.cos(a.yaw)*z, math.sin(a.yaw)*z
        local long = a.style == 3 and 26 or 18
        local width = a.style == 3 and 10 or 7
        local trim = a.style == 1 and 0xd6846f or a.style == 2 and 0x71beb6 or 0xddbb80
        local function point(forward, side)
            return x+dx*forward-dy*side, y+dy*forward+dx*side
        end
        if not a.docked then
            local drift = g.elapsed%1.0*7
            for side = -1, 1, 2 do
                local u, v = point(-long+3, side*(width-2))
                local wx, wy = point(-long-8-drift*0.4, side*(width+1))
                p.line(u, v, wx, wy, 0xb0cfcb)
                u, v = point(-long-14-drift, side*(width+3))
                wx, wy = point(-long-24-drift, side*(width+8))
                p.line(u, v, wx, wy, 0x749c9f)
                u, v = point(-long-31-drift, side*(width+11))
                wx, wy = point(-long-38-drift, side*(width+15))
                p.line(u, v, wx, wy, 0x527e87)
            end
            local sx, sy = point(-long-11-drift, 0)
            local tx, ty = point(-long-20-drift, 2)
            p.line(sx, sy, tx, ty, 0x90b6b6)
        end
        local ax, ay = point(-long, -width)
        local bx, by = point(long*0.57, -width)
        local cx, cy = point(long*0.57, width)
        local ex, ey = point(-long, width)
        local nx, ny = point(long, 0)
        quad(p, ax, ay, bx, by, cx, cy, ex, ey, 0xd6d6c4)
        p.tri(bx, by, nx, ny, cx, cy, 0xe5d9bc)
        p.line(ax, ay, bx, by, trim)
        p.line(bx, by, nx, ny, trim)
        p.line(ex, ey, cx, cy, 0x354e5a)
        ax, ay = point(-long*0.42, -width*0.62)
        bx, by = point(long*0.35, -width*0.62)
        cx, cy = point(long*0.35, width*0.62)
        ex, ey = point(-long*0.42, width*0.62)
        quad(p, ax, ay, bx, by, cx, cy, ex, ey, trim)
        p.line(bx, by, cx, cy, 0x334e60)
        if a.docked then
            local sx, sy = point(4, a.style == 1 and -width-9 or -width-8)
            p.line(x, y, sx, sy, 0xb8aa8a)
        end
    elseif kind == "trafficSignal" then
        local phase = a.vertical and a.signal.vertical or a.signal.horizontal
        p.shade(x-4*z, y-2*z, 13*z, 5*z, 0x212632, 45)
        p.fill(x-z, y-19*z, 3*z, 20*z, 0x505769)
        p.fill(x-5*z, y-27*z, 11*z, 20*z, 0x8f745a)
        p.fill(x-4*z, y-26*z, 9*z, 18*z, 0x1c222e)
        p.fill(x-2*z, y-24*z, 5*z, 4*z, phase == 3 and 0xff6373 or 0x573944)
        p.fill(x-2*z, y-19*z, 5*z, 4*z, phase == 2 and 0xffd06c or 0x534436)
        p.fill(x-2*z, y-14*z, 5*z, 4*z, phase == 1 and 0x6af2a5 or 0x2b4d45)
    elseif kind == "car" then
        if a.bike then
            local direction = mathx.facing(a.leg.dx, a.leg.dy)
            if not p.bitmap("bike_" .. direction, x-14*z, y-14*z, c.scale) and not self.floor.fast then
                Paint.bike(p, x, y, z, direction)
            end
            if not p.bitmap(pedAsset(a.style, direction), x-8*z, y-20*z, c.scale) and not self.floor.fast then
                Paint.person(p, x, y-20*z, z, a.style, direction, self.floor.fast)
            end
            return
        end
        local orientation = (a.reverse and 2 or 0)+(a.vertical and 1 or 0)
        local sprite = a.asset or (a.faaCruiser and "faa_cruiser" or "car" .. a.style)
        local length, width = a.asset and 28 or 19, a.asset and 12 or 11
        if not p.bitmap(sprite .. "_" .. orientation, x-(a.vertical and width or length)*z,
            y-(a.vertical and length or width)*z, c.scale) then Paint.traffic(p, x, y, z, a) end
        if a.flash then
            local redOn = math.floor(g.elapsed*6)%2 == 0
            local fx, fy = x+(a.vertical and (redOn and 4 or -4) or -9)*z,
                y+(a.vertical and -9 or (redOn and -4 or 4))*z
            local color = redOn and 0xff6173 or 0x7ccaff
            p.shade(fx-7*z, fy-7*z, 14*z, 14*z, color, 40)
            p.fill(fx-2*z, fy-2*z, 4*z, 4*z, color)
        end
        if a.braking then
            local rear = (a.reverse and 1 or -1)*(a.asset and a.halfLength-3 or 13)*z
            for side = -1, 1, 2 do
                local offset = side*5*z
                p.fill(x+(a.vertical and offset or rear)-z, y+(a.vertical and rear or offset)-z,
                    2*z, 2*z, 0xff5e73)
            end
        end
        local run = g.expansion and g.expansion.run
        if run and run.job.follow and run.objective.point and a == g.expansion.car then
            local color = run.framing and colors.mint or colors.gold
            local width, height = (a.vertical and 15 or 22)*z, (a.vertical and 22 or 15)*z
            for side = -1, 1, 2 do
                for endcap = -1, 1, 2 do
                    local edge, tip = x+side*width, y+endcap*height
                    p.line(edge, tip, edge-side*6, tip, color)
                    p.line(edge, tip, edge, tip-endcap*6, color)
                end
            end
        end
    elseif kind == "fenceInspector" then
        p.fill(x-6*z, y-8*z, 12*z, 7*z, 0xb38666)
        FAAArt.cap(p, x, y-19*z, z, "s")
        p.fill(x-6*z, y-7*z, 12*z, 3*z, colors.black)
        if g.expansion.run.heat >= 3 then
            p.fill(x+9*z, y-10*z, 10*z, 11*z, 0x725a57)
            p.fill(x+10*z, y-9*z, 8*z, 8*z, 0xdbceb4)
            p.line(x+11*z, y-6*z, x+17*z, y-6*z, 0x9e8d82)
        end
    elseif kind == "tree" then
        if not p.bitmap("tree", x-22*z, y-42*z, c.scale) and not self.floor.fast then Paint.tree(p, x, y, z) end
    elseif kind == "bin" then
        local open = g.state.story >= 2 or g.dialogue and g.dialogue.lines == content.dialogue.dumpster
        local rattle = not open and math.floor(g.elapsed*4)%10 == 2
        open = open or rattle
        if not p.bitmap(open and "bin1" or "bin0", x-17*z, y-22*z, c.scale) then
            p.fill(x-14*z, y-14*z, 28*z, 16*z, 0x365b48)
            p.fill(x-15*z, y-18*z, 30*z, 5*z, open and 0x343b3f or 0x799573)
            p.fill(x-11*z, y-10*z, 21*z, 2*z, 0x668066)
        end
        if rattle then
            p.line(x-9, y-23, x-14, y-26, colors.gold)
            p.line(x+6, y-25, x+10, y-29, colors.gold)
        end
    elseif kind == "backpack" then
        if not p.bitmap("backpack", x-9*z, y-14*z, c.scale) then
            p.fill(x-7*z, y-12*z, 14*z, 15*z, 0x3e313e)
            p.fill(x-6*z, y-10*z, 12*z, 8*z, 0xba7e52)
            p.fill(x-4*z, y-5*z, 8*z, 3*z, 0xe2b68a)
        end
    elseif kind == "light" then
        local a, b = c:point(entry.actor.x, entry.actor.y, 28)
        p.line(x, y, a, b-9, 0x35374d)
        p.fill(a-5, b-12, 11, 4, dark and colors.gold or 0xb2a7a0)
        p.fill(a-3, b-9, 7, 2, dark and 0xe8a26b or 0x756e74)
    end
end

local function mavixBody(p, d, x, y, scale, paint)
    local a, b = math.cos(d.bodyYaw)*scale, math.sin(d.bodyYaw)*scale
    for side = -1, 1, 2 do
        for front = -1, 1, 2 do
            local sx, sy = x+front*a*9-side*b*11, y+front*b*9+side*a*11
            p.line(x-b*side*3, y+a*side*3, sx, sy, 0x98b6ba)
            p.fill(sx-3, sy-3, 7, 7, 0x202d3b)
            p.fill(sx-2, sy-2, 5, 5, front == 1 and colors.mint or 0x7e989f)
            p.fill(sx-1, sy-1, 3, 3, 0x384c58)
        end
    end
    quad(p, x-a*8-b*3, y-b*8+a*3, x+a*7-b*5, y+b*7+a*5,
        x+a*7+b*5, y+b*7-a*5, x-a*8+b*3, y-b*8-a*3, paint or 0xc4d8d9)
    local headingX, headingY = math.cos(d.yaw)*scale, math.sin(d.yaw)*scale
    local lensX, lensY = x+headingX*7, y+headingY*7
    p.fill(lensX-3, lensY-3, 7, 7, 0x213048)
    p.fill(lensX-1, lensY-1, 3, 3, 0x8de8ec)
    p.line(lensX+headingX*3, lensY+headingY*3, x+headingX*17, y+headingY*17, colors.paper)
end

function Renderer:drone(g)
    local p, c, d = self.p, g.camera, g.drone
    local project = g.inside and c.raisedPoint or c.point
    local x, y = project(c, d.x, d.y, d.z)
    local scale = math.floor(c.scale*(1 + d.z/720))
    local paint = not g.jbDemo.trial and g:paint().color
    if d.bodyYaw then return mavixBody(p, d, x, y, scale/100, paint) end
    local frame = d.spec and (d.spec.glyph or d.spec.id)
    Paint.fpv(p, x, y, scale/100, frame, paint)
    local a, b = math.cos(d.yaw), math.sin(d.yaw)
    p.line(x+a*13, y+b*13, x+a*18, y+b*18, colors.paper)
end

local function activeMarker(p, g)
    local actor, mode = g:focus()
    local flying = mode == "drone" or mode == "rcPlane"
    local camera = g.camera
    local raised = mode == "rcPlane" or mode == "rcCrawler" or flying and g.inside
    local project = raised and camera.raisedPoint or camera.point
    local x, y = project(camera, actor.x, actor.y, (raised or flying) and actor.z or 0)
    local zoom = g.camera.scale/100
    local span = flying and 17 or mode == "bike" and 19 or 13
    local accent = flying and colors.mint or colors.gold
    local middle = y - (flying and 0 or 8*zoom)
    for side = -1, 1, 2 do
        local edge = x+side*span*zoom
        p.fill(edge-2, middle-6, 5, 12, colors.black)
        p.fill(edge-1, middle-5, 3, 10, accent)
    end
    if not flying then
        local bottom = y+5*zoom
        p.fill(x-7, bottom-1, 15, 4, colors.black)
        p.fill(x-6, bottom, 13, 2, accent)
    end
end

function Renderer:contactMarkers(g)
    if g.drone.active or g.rc:focus() or g.dialogue or g.jbDemo.reveal then return end
    local prompt, kind = g:characterCue()
    local critical, required = g:missionContact()
    local talkContact = trackedConversation(g)
    if critical == talkContact or not (required or g.state.story < 5 or critical == g.missions:trackedContact()) then
        critical = nil
    end
    local nearest, objective, trackedTalk
    local talkPreview
    local nearDistance, missionDistance, talkDistance, talkGap = math.huge, readyContactRange, 95^2, 112^2
    local p = self.p
    local z = g.camera.scale/100
    local function showReady(entry)
        local x, y = entry.x, entry.y-31*z
        if not visible(x, y, 0) then return end
        local amber = 0xffb35b
        local base = entry.y+4*z
        p.fill(x-13, base-2, 27, 5, colors.black)
        p.fill(x-12, base-1, 25, 3, amber)
        p.fill(x-8, y-9, 17, 16, colors.black)
        p.tri(x-6, y+4, x+6, y+4, x, y+12, colors.black)
        p.fill(x-6, y-7, 13, 12, amber)
        p.tri(x-5, y+3, x+5, y+3, x, y+9, amber)
        p.fill(x-1, y-5, 3, 6, colors.black)
        p.fill(x-1, y+2, 3, 2, colors.black)
    end
    for _, entry in ipairs(self.visible) do
        local actor = entry.actor
        if actor.kind == "ped" or actor.kind == "faaOfficer" then
            local contact = contactKey(actor)
            local distance = mathx.distance2(g.player.x, g.player.y, actor.x, actor.y)
            if prompt and (prompt == actor or prompt == contact or prompt == actor.id) and distance < nearDistance then
                nearest, nearDistance = entry, distance
            end
            if critical and (critical == contact or critical == actor.id) and distance < missionDistance then
                objective, missionDistance = entry, distance
            end
            if talkContact and (talkContact == contact or talkContact == actor.id) and distance < talkDistance then
                trackedTalk, talkDistance = entry, distance
            end
            local id = actor.id
            local represented = (prompt == actor or prompt == contact or id and prompt == id)
                or critical and (critical == contact or critical == id)
                or talkContact and (talkContact == contact or talkContact == id)
            if contact and not represented and distance <= readyContactRange then
                local preview = g.missions:contactPreview(contact, id)
                if preview == "mission" then
                    showReady(entry)
                elseif preview == "talk" and distance < talkGap then
                    talkPreview, talkGap = entry, distance
                end
            end
        end
    end
    local function show(entry, cue, tracked, preview)
        local x, y = entry.x, entry.y-30*z
        if not visible(x, y, 0) then return end
        if cue == "local" then
            p.fill(x-8, y-5, 17, 10, colors.black)
            p.fill(x-7, y-4, 15, 8, colors.mint)
            p.tri(x-2, y+3, x+4, y+3, x-1, y+7, colors.mint)
            for d = -4, 4, 4 do p.fill(x+d-1, y-1, 2, 2, colors.black) end
            return
        end
        local tint = cue == "mission" and colors.gold
            or (tracked and 0xf4d3ff or preview and 0xb891d5 or HUD.talkPurple)
        local half = math.max(10, math.floor(11*z))
        local top, bottom = entry.y-22*z, entry.y+5*z
        local edge = tracked and 2 or 1
        for _, left in ipairs({ x-half, x+half-edge }) do
            p.fill(left, top, edge, 6, tint)
            p.fill(left, bottom-6, edge, 6, tint)
        end
        for _, row in ipairs({ top, bottom-edge }) do
            p.fill(x-half, row, 6, edge, tint)
            p.fill(x+half-6, row, 6, edge, tint)
        end
        p.fill(x-6, y-6, 13, 13, colors.black)
        p.fill(x-5, y-5, 11, 11, tint)
        if cue == "mission" then
            p.fill(x-1, y-3, 2, 5, colors.black)
            p.fill(x-1, y+3, 2, 1, colors.black)
        else
            for d = -3, 3, 3 do p.fill(x+d, y, 2, 2, colors.black) end
        end
    end
    if talkPreview then show(talkPreview, "talk", false, true) end
    if objective then show(objective, "mission", true) end
    if trackedTalk and trackedTalk ~= objective then show(trackedTalk, "talk", true) end
    if nearest and nearest ~= objective and nearest ~= trackedTalk then
        if kind == "mission" then showReady(nearest) else show(nearest, kind, false) end
    end
end

local function racingStroke(p, camera, x, y, u, v, width, color)
    local px, py = camera:point(x, y)
    local qx, qy = camera:point(u, v)
    if math.min(px, qx) > 490 or math.max(px, qx) < -10
        or math.min(py, qy) > 330 or math.max(py, qy) < -10 then return end
    local dx, dy = qx-px, qy-py
    local length = math.sqrt(dx*dx+dy*dy)
    if length < 0.5 then return end
    local ax, ay = -dy*width/length, dx*width/length
    quad(p, px+ax, py+ay, qx+ax, qy+ay, qx-ax, qy-ay, px-ax, py-ay, color)
end

local function racingLine(p, camera, points, paint, base)
    if not points then return end
    local total = 0
    for i = 2, #points do
        local a, b = points[i-1], points[i]
        total = total+math.sqrt(mathx.distance2(a.x, a.y, b.x, b.y))
    end
    local stride = total/(math.min(4, math.ceil(total/185))+1)
    local used, arrow = 0, stride
    for i = 2, #points do
        local a, b = points[i-1], points[i]
        local dx, dy = b.x-a.x, b.y-a.y
        local length = math.sqrt(dx*dx+dy*dy)
        racingStroke(p, camera, a.x, a.y, b.x, b.y, 4, 0x263640)
        racingStroke(p, camera, a.x, a.y, b.x, b.y, 2.2, base)
        if length > 0.5 then
            while arrow <= used+length and arrow < total-5 do
                local t = (arrow-used)/length
                local x, y = camera:point(a.x+dx*t, a.y+dy*t)
                if visible(x, y, 12) then
                    local ux, uy = dx/length, dy/length
                    local sx, sy = -uy*6, ux*6
                    p.tri(x+ux*8, y+uy*8, x-ux*6+sx, y-uy*6+sy, x-ux*6-sx, y-uy*6-sy, paint)
                    p.tri(x+ux*2, y+uy*2, x-ux*7+sx, y-uy*7+sy, x-ux*7-sx, y-uy*7-sy, 0x263640)
                end
                arrow = arrow+stride
            end
        end
        used = used+length
    end
end

local function runwayApproach(p, camera, approach)
    local x1, x2, y = approach.startX, approach.endX, approach.y
    racingStroke(p, camera, x1, y, x2, y, 5, 0x1e363d)
    racingStroke(p, camera, x1, y, x2, y, 2, 0x8ce8bf)
    for index = 1, 3 do
        local px, py = camera:point(x1+(x2-x1)*(index/4), y)
        if visible(px, py, 12) then
            local step = 8*approach.direction
            p.tri(px+step, py, px-step, py-5, px-step, py+5, 0x8ce8bf)
        end
    end
end

function Renderer:course(g, gates, activeIndex)
    if gates.station or gates.flyby or gates.gap then return end
    local p, camera = self.p, g.camera
    local buggy = g.rc.run and g.rc.run.job.kind ~= "rcPlane"
    local crawler = buggy and g.rc.run.job.kind == "rcCrawler"
    local virtual = buggy or g.room and g.room.virtualGates
    local preview = activeIndex and (activeIndex+1 <= #gates and activeIndex+1 or gates.closed and 1)
    local following = activeIndex and not g.drone.returning
    local branded = g.room == g.map.mallInterior and 0xffa994 or gates == g.map.teamCourse.gates and 0xffd68d
        or g.expansion.run and g.expansion.run.job.duel and 0xfcb1da
    if following then
        if preview then
            local nextLine = Course.guideFor(g, gates, preview)
            racingLine(p, camera, nextLine, 0x79a6af, 0x486773)
        end
        local activeLine = Course.guideFor(g, gates, activeIndex)
        racingLine(p, camera, activeLine, branded or (buggy and 0xffbf7f or 0xa4e5ea), 0x588898)
    end
    for index, gate in ipairs(gates) do
        local x, y, half = gate[1], gate[2], gate[4]
        local dx, dy = gate[8], gate[9]
        local lit = activeIndex == index
        local natural = gates.natural or gate[11] == "fence"
        local paint = lit and (branded or (buggy and 0xffb46d or natural and colors.mint or 0x80e8ff))
            or 0x688894
        local centerX, centerY = camera:point(x, y)
        if lit and natural and visible(centerX, centerY, 70) then
            local height = (gate[6]+gate[7])*0.5
            for _, edge in ipairs({ -1, 1 }) do
                local bx, by = camera:raisedPoint(x-edge*dy*half, y+edge*dx*half, height)
                p.line(bx, by-7, bx, by+7, paint)
                p.line(bx, by-7, bx+edge*dy*5, by-7-edge*dx*5, paint)
                p.line(bx, by+7, bx+edge*dy*5, by+7-edge*dx*5, paint)
            end
        elseif not natural and (not following or lit or index == preview) and visible(centerX, centerY, 70) then
            local wx, wy = -dy*half, dx*half
            local height = crawler and gate[3] or 0
            local project = height > 0 and camera.raisedPoint or camera.point
            local lx, ly = project(camera, x-wx, y-wy, height)
            local rx, ry = project(camera, x+wx, y+wy, height)
            local fx, fy = dx*3, dy*3
            quad(p, lx-fx, ly-fy, rx-fx, ry-fy, rx+fx, ry+fy, lx+fx, ly+fy, 0x253b49)
            local finish = gates.closed and index == #gates
            for step = -half+3, half-3, 8 do
                local tx, ty = project(camera, x-dy*step, y+dx*step, height)
                local stripe = finish and (math.floor((step+half)/8)%2 == 0 and 0xe1e7dc or 0x6b8894) or paint
                quad(p, tx-fx+dy*2, ty-fy-dx*2, tx-fx-dy*2, ty-fy+dx*2,
                    tx+fx-dy*2, ty+fy+dx*2, tx+fx+dy*2, ty+fy-dx*2, stripe)
            end
            local labelX, labelY = (lx+rx)*0.5, (ly+ry)*0.5-18
            if buggy then
                p.tri(lx, ly-8, lx-4, ly+2, lx+4, ly+2, 0xd99559)
                p.tri(rx, ry-8, rx-4, ry+2, rx+4, ry+2, 0xd99559)
            elseif virtual then
                p.fill(lx-4, ly-4, 9, 9, paint)
                p.fill(rx-4, ry-4, 9, 9, paint)
            else
                local height = gate[7]
                local tx, ty = camera:raisedPoint(x-wx, y-wy, height)
                local ux, uy = camera:raisedPoint(x+wx, y+wy, height)
                quad(p, tx, ty, ux, uy, ux+3, uy-3, tx+3, ty-3, 0x456275)
                quad(p, tx, ty, ux, uy, ux, uy+3, tx, ty+3, paint)
                quad(p, tx-2, ty, tx+2, ty, lx+2, ly, lx-2, ly, paint)
                quad(p, ux-2, uy, ux+2, uy, rx+2, ry, rx-2, ry, paint)
                labelX, labelY = (tx+ux)*0.5, (ty+uy)*0.5-12
            end
            if lit and (finish or g.rc.run) then
                local label = Course.label(gates, index)
                local w = p.measure(label, "tiny")+8
                p.fill(labelX-w/2, labelY-3, w, 15, 0x1c2631)
                p.text(labelX-w/2+4, labelY-1, label, paint, "tiny")
            end
        end
    end
end

local blastOutline = { 1, 0, 0.71, 0.71, 0, 1, -0.71, 0.71, -1, 0,
    -0.71, -0.71, 0, -1, 0.71, -0.71, 1, 0 }

function Renderer:benchBurst(g)
    local burst = g.jbDemo.burst
    local p = self.p
    local x, y = g.camera:raisedPoint(burst.x, burst.y, burst.z)
    if burst.delay > 0 then
        p.fill(x-10, y-3, 20, 6, 0x55596d)
        p.fill(x-6, y-5, 12, 10, 0x7a685f)
        if math.floor(burst.delay*12)%2 == 0 then p.fill(x-2, y-4, 4, 4, colors.orange) end
        return
    end

    local age, full = burst.age, g.state.fx == 1
    local spread = age/(age+0.23)
    local fade = math.min(1, (burst.duration-age)/0.8)
    local smoke, rise = 15+39*spread, 26*age
    if full and age < 0.22 then
        p.shade(0, 48, 480, 228, 0xffa75b, 18*(1-age/0.22))
    end
    p.shade(x-smoke, y-rise-smoke*0.37, smoke*2, smoke*0.74, 0x3d3647, fade*48)
    p.shade(x-smoke*0.64, y-rise-smoke*0.62, smoke*1.16, smoke*0.96, 0x60505a, fade*48)
    p.shade(x-smoke*0.15+rise*0.35, y-rise-smoke*0.89, smoke*0.89, smoke*0.78, 0x514655, fade*35)

    if full and age < 0.49 then
        local radius = 12+99*spread
        local tint = age < 0.23 and 0xffc887 or 0xba805c
        for i = 1, #blastOutline-2, 2 do
            p.line(x+blastOutline[i]*radius, y+blastOutline[i+1]*radius*0.59,
                x+blastOutline[i+2]*radius, y+blastOutline[i+3]*radius*0.59, tint)
        end
    end
    if age < 0.43 then
        local flame = (18+64*spread)*(1-age/0.43)
        p.fill(x-flame*0.61, y-flame*0.69, flame*1.18, flame*1.27, colors.orange)
        p.fill(x-flame, y-flame*0.34, flame*2, flame*0.72, colors.orange)
        p.fill(x-flame*0.58, y-flame*0.49, flame*1.12, flame*0.83, colors.gold)
        p.fill(x-flame*0.30, y-flame*0.27, flame*0.57, flame*0.50, 0xfff2ce)
    end
    for i = 1, full and 12 or 7 do
        local angle = i*2.4
        local dx, dy = math.cos(angle), math.sin(angle)*0.72
        local distance = 3+spread*(53+12*(i%5))
        local sx, sy = x+dx*distance, y+dy*distance+age*age*(8+i%4*8)
        if age < 0.64 then
            local tail = (5+i%4*3)*(1-age)
            p.line(sx-dx*tail, sy-dy*tail, sx, sy, i%3 == 0 and colors.gold or colors.orange)
        else
            p.shade(sx, sy, 2+i%3, 2, 0x655965, 68*fade)
        end
    end
end

local revealColors = { 0x62528e, 0x9367c2, 0xe9a0f5, 0xabe9ff, 0xf5ffdd }
local revealSweepStart, revealArrival = 1.65, 3.2

local function revealTrail(p, c, demo, bench, pilot, age)
    local start, finish = math.max(revealSweepStart, age-1.22), math.min(age, revealArrival)
    if finish-start < 0.04 then return end
    local segments = age > revealArrival and 5 or 8
    local wx, wy, wz = demo:revealPose(bench, pilot, start)
    local x, y = c:raisedPoint(wx, wy, wz)
    for i = 1, segments do
        local t = i/segments
        wx, wy, wz = demo:revealPose(bench, pilot, start+(finish-start)*t)
        local u, v = c:raisedPoint(wx, wy, wz)
        p.line(x, y, u, v, revealColors[math.ceil(t*#revealColors)])
        if age < revealArrival and i >= 4 and i%2 == 0 then
            p.line(x, y+2, u, v+2, revealColors[3])
        end
        x, y = u, v
    end
end

local function revealCraft(p, x, y)
    if not p.bitmap("drone3", x-17, y-17, 142) then
        p.line(x-13, y-9, x+13, y+9, 0x22354d)
        p.line(x+13, y-9, x-13, y+9, 0x22354d)
        for dy = -7, 7, 14 do
            for dx = -10, 10, 20 do
                p.fill(x+dx-5, y+dy-5, 10, 10, 0xb5eeff)
                p.fill(x+dx-3, y+dy-3, 6, 6, 0x23334a)
            end
        end
    end
    p.fill(x-3, y-2, 6, 4, 0xfff4c1)
end

function Renderer:whoopReveal(g)
    local p, c, demo = self.p, g.camera, g.jbDemo
    local bench, pilot, reveal = g.room.bench, g.player, demo.reveal
    local age = reveal.age
    local wx, wy, height, rising, drifting = demo:revealPose(bench, pilot, age)
    local x, y = c:raisedPoint(wx, wy, height)
    local bx, by = c:raisedPoint(bench[1], bench[2], 18)
    local px, py = c:point(pilot.x, pilot.y)
    local fade = mathx.clamp((reveal.duration-age)/0.9, 0, 1)
    local darkness = mathx.clamp(age/0.55, 0, 1)*fade
    p.shade(0, 0, 480, 320, 0x121035, darkness*(67-25*rising))
    p.fill(0, 0, 480, 14*darkness, colors.black)
    p.fill(0, 320-14*darkness, 480, 14*darkness, colors.black)

    local snap = mathx.clamp((age-0.55)/0.26, 0, 1)
    local lid = 1-(1-snap)^3
    local hinge = by-4
    if fade > 0.18 then
        local rim = snap > 0 and 0xc6a0ee or 0xca9663
        p.fill(bx-18, by-3, 38, 13, 0x283446)
        p.fill(bx-18, by+1, 36, 8, 0x7b4d59)
        p.fill(bx-17, by-3, 34, 5, rim)
        quad(p, bx-18, hinge, bx+18, hinge, bx+15, hinge-7-23*lid, bx-15, hinge-7-23*lid, 0x695071)
        p.line(bx-15, hinge-7-23*lid, bx+15, hinge-7-23*lid, rim)
    end
    if rising <= 0 then return end

    local pulse = (age-revealArrival)/0.83
    if pulse >= 0 and pulse < 1 then
        local radius = 12+94*pulse
        local ink = pulse < 0.39 and 0xc4fcfa or 0x8d80bf
        p.shade(px-29, py-35, 58, 39, 0xcfb0ff, 28*(1-pulse))
        for i = 1, #blastOutline-2, 2 do
            p.line(px+blastOutline[i]*radius, py+blastOutline[i+1]*radius*0.46,
                px+blastOutline[i+2]*radius, py+blastOutline[i+3]*radius*0.46, ink)
        end
    elseif drifting == 0 then
        local spread = 13+21*rising
        p.tri(bx-11, by-4, bx+10, by-4, x, y-6, 0x7458a0)
        p.line(bx-7, by-4, x-spread*0.48, y+4, 0xe9a1fb)
        p.line(bx+7, by-4, x+spread*0.48, y+4, 0xadc9ff)
    end

    local radius, glow = 29+25*rising, rising*fade
    p.shade(x-radius*0.68, y-radius*0.56, radius*1.36, radius*0.24, 0xc28ef4, 25*glow)
    p.shade(x-radius, y-radius*0.32, radius*2, radius*0.64, 0xaa88f9, 28*glow)
    p.shade(x-radius*0.68, y+radius*0.32, radius*1.36, radius*0.22, 0x9ad9fc, 23*glow)
    if drifting > 0 then revealTrail(p, c, demo, bench, pilot, age) end
    if fade > 0.12 and (pulse < 0 or pulse >= 1) then
        for i = 1, g.state.fx == 1 and 5 or 2 do
            local angle = i*2.4-age*2.2
            local spread = (18+32*((age*1.3+i*0.23)%1))*rising*fade
            local sx, sy = x+math.cos(angle)*spread, y+math.sin(angle)*spread*0.66
            if i == 1 and g.state.fx == 1 then
                p.line(sx-3, sy, sx+3, sy, revealColors[5])
                p.line(sx, sy-3, sx, sy+3, revealColors[5])
            else
                p.fill(sx, sy, 2+i%2, 2+i%2, revealColors[3+i%3])
            end
        end
    end
    if fade > 0.04 then revealCraft(p, x, y) end
    if reveal.gasp and age < 4.04 then
        local jx, jy = c:point(g.room.jb[1], g.room.jb[2])
        p.text(jx-3, jy-39, "!", colors.paper, "heading")
        p.text(px-3, py-39, "!", colors.paper, "heading")
    end
end

local function frameCorners(p, x, y, w, h, tint)
    for side = -1, 1, 2 do
        for edge = -1, 1, 2 do
            local u, v = x+side*w, y+edge*h
            p.line(u, v, u-side*8, v, tint)
            p.line(u, v, u, v-edge*6, tint)
        end
    end
end

local circle = { 1, 0, 0.92388, 0.38268, 0.70711, 0.70711, 0.38268, 0.92388,
    0, 1, -0.38268, 0.92388, -0.70711, 0.70711, -0.92388, 0.38268,
    -1, 0, -0.92388, -0.38268, -0.70711, -0.70711, -0.38268, -0.92388,
    0, -1, 0.38268, -0.92388, 0.70711, -0.70711, 0.92388, -0.38268 }

local function targetRing(p, x, y, radius, stride, tint)
    local firstX, lastY = x+radius, y
    local lastX = firstX
    for i = 1+stride, #circle, stride do
        local nextX, nextY = x+radius*circle[i], y+radius*circle[i+1]
        p.line(lastX, lastY, nextX, nextY, tint)
        lastX, lastY = nextX, nextY
    end
    p.line(lastX, lastY, firstX, y, tint)
end

local function captureTarget(p, camera, wx, wy, height, radius, tint)
    local x, y = camera:point(wx, wy, height)
    local outer = camera:point(wx+radius, wy, height)-x
    if not visible(x, y, outer+2) then return end
    targetRing(p, x, y, outer, 2, tint)
    targetRing(p, x, y, outer*0.32, 4, tint)
    p.fill(x-1, y-1, 3, 3, tint)
end

local function mallCaution(p, g)
    local hazard = g.mall.hazard
    if not hazard.x or g.drone.returning then return end
    local x, y = g.camera:point(hazard.x, hazard.y)
    if not visible(x, y, 0) then return end
    local label = hazard.cart and "CART" or "SHOPPER"
    if p.tr then label = p.tr(label) end
    local w = p.measure(label, "tiny")+10
    local left = mathx.clamp(x-w/2, 2, 478-w)
    local top = math.max(29, y-(hazard.cart and 28 or 35))
    local amber = 0xffcd83
    frameCorners(p, x, hazard.cart and y or y-8, 13, 11, amber)
    p.fill(left, top, w, 14, 0x392939)
    p.fill(left, top, 2, 14, amber)
    p.text(left+5, top+1, label, amber, "tiny")
end

local function surveyFrame(p, camera, mark, tint)
    local halfW, halfH = mark.width/2, mark.height/2
    local ax, ay = camera:point(mark.x-halfW, mark.y-halfH)
    local bx, by = camera:point(mark.x+halfW, mark.y+halfH)
    if visible(ax, ay, 0) and visible(bx, by, 0) then
        p.line(ax, ay, bx, ay, tint)
        p.line(bx, ay, bx, by, tint)
        p.line(bx, by, ax, by, tint)
        p.line(ax, by, ax, ay, tint)
    end
end

local function flybyWindow(p, camera, gate, z, tint)
    local x, y = camera:point(gate[1], gate[2], z)
    if not visible(x, y, 50) then return end
    local dx, dy = gate[8], gate[9]
    for endSide = -1, 1, 2 do
        for edge = -1, 1, 2 do
            local wx = gate[1]+endSide*dx*gate[5]-edge*dy*gate[4]
            local wy = gate[2]+endSide*dy*gate[5]+edge*dx*gate[4]
            local a, b = camera:point(wx, wy, z)
            local c, d = camera:point(wx-endSide*dx*13, wy-endSide*dy*13, z)
            local e, f = camera:point(wx+edge*dy*13, wy-edge*dx*13, z)
            p.line(a, b, c, d, tint)
            p.line(a, b, e, f, tint)
        end
    end
end

local function stationDeck(p, camera, point, moving, tint)
    local x, y = camera:point(point[1], point[2])
    if not visible(x, y, 18) then return end
    if moving then
        p.fill(x-10, y-4, 18, 9, 0xd9d7c1)
        p.tri(x+7, y-4, x+13, y, x+7, y+5, 0xd9d7c1)
        p.fill(x-4, y-3, 9, 6, 0x416f7a)
        p.line(x+2, y+1, x+2, y-10, colors.paper)
        p.fill(x+1, y-11, 3, 3, tint)
    else
        p.fill(x-9, y-9, 18, 18, 0x1d304a)
        p.fill(x-7, y-7, 14, 14, tint)
        p.fill(x-5, y-5, 10, 10, 0x1d304a)
        p.fill(x-1, y-4, 3, 9, colors.paper)
        p.fill(x-4, y-1, 9, 3, colors.paper)
    end
end

local function watchSubject(p, camera, rockLine, label, tint)
    local x, y = camera:point((rockLine[1]+rockLine[3])/2, (rockLine[2]+rockLine[4])/2)
    if not visible(x, y, 34) then return end
    local span = (rockLine[3]-rockLine[1])*camera.scale/200
    p.line(x-span, y+3, x+span, y+3, 0x547880)
    for i = -3, 3 do
        local wx = x+i*span/3.5
        p.tri(wx-4, y+2, wx+(i%2)*3, y-5, wx+5, y+2, i%2 == 0 and 0x9fa9a0 or 0x6f8889)
    end
    frameCorners(p, x, y, span+5, 8, tint)
    local text = p.tr(label)
    local width = p.measure(text, "tiny")
    local left = math.max(5, math.min(475-width, x-width/2))
    p.fill(left-4, y+12, width+8, 14, 0x15283c)
    p.text(left, y+13, text, tint, "tiny")
end

local function shotMarkers(p, g)
    if g.drone.returning then return end
    local c = g.camera
    local station = g.expansion.run
    if station and station.objective.gate and (station.job.station or station.job.flyby or station.job.gap) then
        local gate = station.gates[station.gate]
        local tint = station.objective.inFrame and colors.mint or colors.gold
        if station.job.flyby then flybyWindow(p, c, gate, g.drone.assistHeight, tint)
        elseif station.job.station then
            local point = station.stationPoint
            stationDeck(p, c, point, gate[12] ~= nil, tint)
            captureTarget(p, c, point[1], point[2], g.drone.assistHeight, Course.stationRadius(gate), tint)
        elseif station.gapRetry then
            local point = station.gapSetup
            captureTarget(p, c, point[1], point[2], point[3], 10, colors.gold)
        else
            captureTarget(p, c, gate[1], gate[2], g.drone.assistHeight, gate[4], tint)
        end
    end
    local run = g.mavix.run
    if not run then return end
    local mark = run:current()
    if not mark then return end
    local tint = run:objective().inFrame and colors.mint or colors.gold
    if run.spec.targetLabel then
        watchSubject(p, c, g.map.breakwaterRockLine, run.spec.targetLabel, tint)
    elseif mark.targetX then
        local u, v = c:point(mark.targetX, mark.targetY, g.space:floor(mark.targetX, mark.targetY, 0)+8)
        if visible(u, v, 18) then frameCorners(p, u, v, 15, 10, tint) end
    else
        if run.progress > 0 then surveyFrame(p, c, run.markers[run.progress], 0x648e91) end
        surveyFrame(p, c, mark, tint)
    end
    captureTarget(p, c, mark.x, mark.y, mark.altitude or run.spec.height, mark.radius, tint)
end

function Renderer:world(g, vista)
    local p, c, d = self.p, g.camera, g.drone
    g.hudStorefront = nil
    if not vista and g.airspace:renderScene(g) then return 0, 0 end
    local dark = not g.inside and (g.time > 1200 or g.time < 330)
    self:terrain(g)
    if not vista and p.hasBitmap and not self.floor.fast and not g.mounted then
        local a, facing = g.player, g.player.facing or "s"
        p.primeBitmap(pedAsset(a.style, facing, a.frame))
    end
    if not vista then
        HUD.worldRoute(p, g)
        HUD.doorPads(p, g)
    end
    local gates, index
    if g.inside or g.map.teamCourse then
        if vista and g.room then
            gates = g.room.gates
        elseif not vista then
            gates, index = g.rc:gates()
            if not gates then gates, index = Course.forMission(g, g:mission()) end
        end
        if gates and (g.room ~= g.map.mallInterior or d.active) then self:course(g, gates, index) end
        local rc = g.rc.run
        if not vista and rc and rc.approach and not rc.landing then runwayApproach(p, c, rc.approach) end
        if not g.inside and not (d.active and d.spec.cameraOnly)
            and gates ~= g.map.parkCourse and not (gates and (gates.station or gates.flyby)) and g.encounters:inPark(g:focus()) then
            self:course(g, g.map.parkCourse)
        end
    end
    local active = d.active
    local dx, dy = g.player.x, g.player.y
    local shadowX, shadowY, shadowHeight
    if active then
        dx, dy = d.x, d.y
        shadowHeight = g.space:floor(dx, dy, 0)
        shadowX, shadowY = c:point(dx, dy, shadowHeight)
        if shadowHeight == 0 then p.shade(shadowX-9, shadowY-4, 18, 7, 0x1d2232, 45) end
        local assignment = g.mavix.run
        if d.manualCamera and not d.returning and (g.expansion.run or d.spec.cameraOnly)
            and not (assignment and assignment.spec.kind == "survey") then
            local x, y = c:point(dx, dy)
            local aligned = g.expansion.run and g.expansion.run.framing or assignment and assignment:objective().inFrame
            local color = aligned and colors.mint or colors.gold
            local reach = g.state.fov == 1 and 93 or 38
            for offset = -1, 1, 2 do
                local angle = d.yaw+offset*0.51
                local u, v = c:point(dx+math.cos(angle)*reach, dy+math.sin(angle)*reach)
                p.line(x, y, u, v, color)
            end
        end
    end
    self:actors(g, vista)
    if not vista then self:screenAds(g, gates, index) end
    local travel = not active and not g.rc:focus()
    local playerEntry
    for _, entry in ipairs(self.visible) do
        if entry.building then
            local b = entry.actor
            self:building(g, b)
            if shadowHeight == b.h and dx > b.x and dx < b.x+b.w and dy > b.y and dy < b.y+b.d then
                p.shade(shadowX-9, shadowY-4, 18, 7, 0x1d2232, 45)
            end
        elseif travel and entry.actor == g.player then
            if not vista then playerEntry = entry end
        elseif entry.actor.kind ~= "advertisement" or not entry.actor.support then
            self:sprite(g, entry, dark)
        end
    end
    -- A rooftop board sits above the roofs and foliage even as the camera changes sides.
    for _, entry in ipairs(self.visible) do
        local actor = entry.actor
        if actor.kind == "advertisement" and actor.support then self:sprite(g, entry, dark) end
    end
    -- Keep the controlled vehicle visible over foreground geometry.
    if active then
        if g.room == g.map.mallInterior then mallCaution(p, g) end
        if not vista then shotMarkers(p, g) end
        self:drone(g)
    end
    if playerEntry then self:sprite(g, playerEntry, dark) end
    if dark and g.state.fx == 1 then p.shade(0, 0, 480, 320, 0x111c3c, 31) end
    if vista then return #self.visible, self.buildings end
    if g.jbDemo.reveal then
        self:whoopReveal(g)
        return #self.visible, self.buildings
    end
    local run = g.expansion.run
    local subject = run and (run.subject or run.job.follow and run.objective.point)
    if active and subject and not run.finished and not d.returning then
        local x, y = c:raisedPoint(subject[1], subject[2], subject[3] or 8)
        if visible(x, y, 18) then
            local tint = run.framing and colors.mint or colors.gold
            frameCorners(p, x, y, 23, 15, tint)
        end
    end
    activeMarker(p, g)
    self:contactMarkers(g)

    if g.jbDemo.burst then self:benchBurst(g) end

    local talking = g.dialogue
    if talking and g.room == g.map.interior then
        local cue = talking.lines[talking.line][3]
        if cue then
            local x, y = c:point(g.room.bench[1], g.room.bench[2], 14)
            local age = talking.age
            for i = 1, 7 do
                local a = i*2.4+age*1.1
                local r = 8 + (i*11+age*27)%57
                local px, py = x+math.cos(a)*r, y+math.sin(a)*r*0.7
                p.fill(px, py, 2+i%3, 2+i%3, colors.paper)
            end
            p.bitmap("drone2", x-12+math.sin(age*7)*5, y-15, 100)
        end
    end
    return #self.visible, self.buildings
end

return Renderer
