local mathx = require("engine.mathx")
local Paint = require("engine.world_silhouettes")

local Activity = {}
Activity.__index = Activity

-- Staged workers and visitors occupy the edges of rooms. Mission contacts,
-- door pads and flight lines have their own space and their own actors.
local rooms = {
    shop = {
        { x = 107, y = 535, style = 25, pose = "stock", facing = "n" },
        { x = 662, y = 424, style = 17, pose = "bench", facing = "w" },
        { x = 939, y = 636, style = 4, pose = "bench", facing = "s", extra = true },
    },
    beerGoggles = {
        { x = 138, y = 224, style = 11, pose = "drink", facing = "n" },
    },
    faaHq = {
        { x = 105, y = 253, toX = 170, toY = 265, period = 9, uniform = true },
        { x = 333, y = 113, toX = 333, toY = 201, period = 12, uniform = true },
    },
    djxHq = {
        { x = 132, y = 260, style = 23, pose = "tablet", facing = "e" },
        { x = 585, y = 319, style = 20, pose = "view", facing = "n" },
        { x = 882, y = 319, style = 12, pose = "view", facing = "n", extra = true },
    },
    mavixBroker = {
        { x = 124, y = 205, style = 24, pose = "tablet", facing = "n" },
        { x = 437, y = 305, style = 21, pose = "view", facing = "n", extra = true },
    },
    stormLab = {
        { x = 690, y = 678, style = 14, pose = "bench", facing = "s" },
    },
    -- Keep the archive empty during the covert entry. A camera and a status
    -- reader make the occupied building visible without changing the heist.
    recordsDoor = {
        { x = 92, y = 412, pose = "security" },
        { x = 625, y = 411, pose = "reader" },
    },
}

local turnSeconds = 6
local cueContact = 1.25
-- The second player mirrors these shots. The final positions match the
-- mirrored starting positions, so the balls stay put through the hand-off.
local billiards = {
    { 0xffecc7, { 0, 34, 33 }, { cueContact, 34, 33 }, { 1.92, 76, 35 }, { 2.56, 101, 47 },
        { 4.45, 117, 33 } },
    { 0xe77578, { 0, 82, 35 }, { 1.92, 82, 35 }, { 2.40, 114, 17 }, { 4.38, 69, 35 } },
    { 0xfac36d, { 0, 114, 23 }, { 2.50, 114, 23 }, { 3.08, 101, 18 }, { 4.70, 37, 23 } },
    { 0xae82e2, { 0, 94, 50 }, { 2.52, 94, 50 }, { 3.01, 79, 55 }, { 4.22, 57, 50 } },
    { 0x75cbb5, { 0, 106, 35 }, { 2.66, 106, 35 }, { 3.12, 81, 40 }, { 4.35, 45, 35 } },
}

local function placePerson(collection, spec, index)
    collection[#collection+1] = { kind = spec.uniform and "faaOfficer" or "indoorActivity",
        x = spec.x, y = spec.y, style = spec.style, facing = spec.facing or "s", cue = spec.pose,
        startX = spec.x, startY = spec.y, toX = spec.toX, toY = spec.toY, period = spec.period,
        phase = index*1.93, extra = spec.extra, indoors = spec.uniform }
end

function Activity.new(map)
    local actors = {}
    for room, specs in pairs(rooms) do
        local collection = {}
        for index, spec in ipairs(specs) do placePerson(collection, spec, index) end
        actors[room] = collection
    end
    local x, y, w = table.unpack(map.beerInterior.pool)
    local bar = actors.beerGoggles
    bar[#bar+1] = { kind = "indoorActivity", cue = "pool", x = x-17, y = y+43, side = 1,
        style = 18, facing = "e", phase = 0 }
    bar[#bar+1] = { kind = "indoorActivity", cue = "pool", x = x+w+18, y = y+43, side = -1,
        style = 3, facing = "w", phase = 0 }
    return setmetatable({ rooms = actors }, Activity)
end

function Activity:collect(renderer, game)
    local actors = self.rooms[game.room.door]
    if not actors or renderer.floor.fast then return end
    for _, actor in ipairs(actors) do
        if not actor.extra or game.state.density > 0 then
            if actor.period then
                local phase = (game.elapsed+actor.phase)%actor.period/actor.period
                local toward = phase < 0.5
                local travel = mathx.clamp((math.min(phase, 1-phase)-0.05)/0.40, 0, 1)
                local dx, dy = actor.toX-actor.startX, actor.toY-actor.startY
                actor.x, actor.y = actor.startX+dx*travel, actor.startY+dy*travel
                local direction = toward and 1 or -1
                actor.facing = mathx.facing(dx*direction, dy*direction)
                actor.step = travel > 0 and travel < 1 and math.floor(game.elapsed*7)%2 or 0
            end
            renderer:collect(actor, game.camera, 28)
        end
    end
end

local function turn(elapsed)
    return elapsed%turnSeconds, math.floor(elapsed/turnSeconds)%2 == 0 and 1 or -1
end

local function ballAt(lane, phase)
    for index = 3, #lane do
        local after = lane[index]
        if phase <= after[1] then
            local before = lane[index-1]
            local portion = (phase-before[1])/(after[1]-before[1])
            return before[2]+(after[2]-before[2])*portion, before[3]+(after[3]-before[3])*portion
        end
    end
    return lane[#lane][2], lane[#lane][3]
end

function Activity.drawFloor(p, camera, room, elapsed)
    if room.door ~= "beerGoggles" then return end
    local x, y, w, h = table.unpack(room.pool)
    local z = camera.scale/100
    local left, top = camera:point(x, y)
    if left+w*z < 0 or top+h*z < 0 or left > 480 or top > 320 then return end
    local phase, side = turn(elapsed)
    for _, lane in ipairs(billiards) do
        local u, v = ballAt(lane, phase)
        if side == -1 then u = w-u end
        u, v = left+u*z, top+v*z
        p.fill(u-2*z, v-z, 5*z, 4*z, 0x244742)
        p.fill(u-2*z, v-2*z, 4*z, 4*z, lane[1])
        p.fill(u-z, v-2*z, z, z, 0xfff2d6)
    end
end

function Activity.drawActor(p, camera, entry, elapsed)
    local actor, x, y, z = entry.actor, entry.x, entry.y, camera.scale/100
    local cue = actor.cue
    if cue == "security" then
        local sweep = math.sin(elapsed*0.67)*17*z
        p.line(x+sweep, y-27*z, x-3*z, y-41*z, 0x486879)
        p.line(x+sweep+6*z, y-25*z, x-3*z, y-41*z, 0x486879)
        p.fill(x-9*z, y-47*z, 15*z, 5*z, 0xa8bcb5)
        p.fill(x-8*z, y-44*z, 8*z, 4*z, 0x2c3c4c)
        p.fill(x, y-44*z, 2*z, 2*z, elapsed%2 < 0.4 and 0xf18578 or 0x819786)
    elseif cue == "reader" then
        p.fill(x-13*z, y-10*z, 26*z, 10*z, 0x344457)
        p.fill(x-10*z, y-9*z, 17*z, 4*z, 0x738b86)
        p.fill(x+8*z, y-8*z, 2*z, 2*z, elapsed%1.9 < 0.3 and 0xe5bc75 or 0x8ceecc)
    else
        local beat = (elapsed+actor.phase)%3.8
        local reach = 0
        if cue == "pool" then
            local phase, side = turn(elapsed)
            if actor.side == side and phase < 1.88 then
                local stroke = mathx.clamp(1-math.abs(phase-cueContact)/0.24, 0, 1)
                reach = (5+3*math.sin(phase*math.pi*3)+9*stroke)*z*side
            end
            Paint.person(p, x+reach*0.55, y-20*z+math.abs(reach)*0.23, z, actor.style, actor.facing, false)
            if reach ~= 0 then
                local tip = x+side*38*z+reach
                p.line(x-10*z*side+reach, y-6*z, tip, y-13*z, 0xe6b580)
                p.fill(tip-1, y-14*z, 2, 2, 0xcce6d4)
            else
                p.line(x-8*z*actor.side, y+z, x-8*z*actor.side, y-29*z, 0xe1ac79)
            end
            return
        end
        Paint.person(p, x, y-19*z, z, actor.style, actor.facing, false)
        if cue == "drink" then
            local hand = y-(beat < 0.7 and 17 or 10)*z
            p.fill(x+3*z, hand, 4*z, 6*z, 0xfbb567)
            p.fill(x+3*z, hand, 4*z, z, 0xffe0b3)
        elseif cue == "tablet" then
            p.fill(x+3*z, y-12*z, 7*z, 5*z, 0x1c314d)
            p.fill(x+4*z, y-11*z, 5*z, 3*z, beat < 1.2 and 0xa1e5db or 0x508c9b)
        elseif cue == "bench" or cue == "stock" or cue == "arcade" then
            local hand = x+(beat < 1 and -5 or 4)*z
            p.fill(hand, y-13*z, 3*z, 3*z, 0xdca582)
            p.fill(hand, y-15*z, 2*z, 2*z, cue == "arcade" and 0xf49ab7 or 0x9ddebd)
        elseif beat < 1.0 then
            p.line(x+3*z, y-9*z, x+10*z, y-15*z, 0xd8ae91)
        end
    end
end

return Activity
