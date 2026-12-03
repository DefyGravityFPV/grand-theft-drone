local Course = require("gameplay.course")
local RC = require("gameplay.rc")
local venue = require("data.rc")
local rcJobs = venue.jobs
local hardware = require("data.hardware")
local mathx = require("engine.mathx")
local distance2 = mathx.distance2

local Activity = {}
Activity.__index = Activity
local speeds = { practiceDrone = 155, rcCar = 102, rcCrawler = 28, rcPlane = 145 }
local practiceSpeeds = { rcCar = 86, rcCrawler = 35, rcPlane = 112 }
local pilotStyles = { bash = { 10, 13, 22 }, crawl = { 25, 6, 12 }, sprint = { 3, 10, 12 }, wing = { 12, 14, 18 } }
local padColors = { rcCar = 0xba926b, rcCrawler = 0xb7a281, rcPlane = 0x96b2a4 }
local sounds = { practiceDrone = "pitRotor", cameraDrone = "pitRotor", rcCar = "pitMotor", rcCrawler = "pitMotor",
    rcPlane = "pitProp", rcHeli = "pitProp" }
local skateSounds = { grind = "skateGrind", land = "skateLand" }
local routes = setmetatable({}, { __mode = "k" })

local function coursePath(gates)
    if routes[gates] then return routes[gates] end
    local points, length = {}, 0
    local function append(x, y, z)
        local previous = points[#points]
        if previous then
            local distance = math.sqrt(distance2(x, y, previous.x, previous.y))
            if distance < 0.1 then return end
            length = length+distance
        end
        points[#points+1] = { x = x, y = y, z = z, distance = length }
    end
    for i, gate in ipairs(gates) do
        local curve = gates.curves and gates.curves[i]
        if curve then
            for sample = 0, 3 do
                local x, y = Course.curve(curve, sample/3)
                append(x, y, gate[3])
            end
        else
            append(gate[1], gate[2], gate[3])
        end
    end
    if gates.closed == false then
        for i = #points-1, 1, -1 do
            local point = points[i]
            append(point.x, point.y, point.z)
        end
    else
        local first = points[1]
        append(first.x, first.y, first.z)
    end
    local path = { points = points, length = length }
    routes[gates] = path
    return path
end

local function move(actor, path, position)
    local points = path.points
    local lo, hi = 1, #points
    while hi-lo > 1 do
        local middle = (lo+hi)//2
        if points[middle].distance <= position then lo = middle else hi = middle end
    end
    local a, b = points[lo], points[hi]
    local t = (position-a.distance)/(b.distance-a.distance)
    actor.x, actor.y = a.x+(b.x-a.x)*t, a.y+(b.y-a.y)*t
    actor.yaw = math.atan(b.y-a.y, b.x-a.x)
    return a.z+(b.z-a.z)*t
end

local function lane(path, width)
    local points = path.points
    for i = 1, #points-1 do
        local before, after = points[i-1] or points[#points-1], points[i+1]
        local dx, dy = after.x-before.x, after.y-before.y
        local normal = width/math.max(1, math.sqrt(dx*dx+dy*dy))
        points[i].nx, points[i].ny = -dy*normal, dx*normal
    end
    points[#points].nx, points[#points].ny = points[1].nx, points[1].ny
end

local function warmupPath(circuit)
    if not circuit.warmup then
        local gates = circuit.layout.practice.loop
        Course.orient(gates, gates[1], true)
        circuit.warmup = coursePath(gates)
        if circuit.kind ~= "rcPlane" then
            lane(circuit.warmup, circuit.kind == "rcCrawler" and 11 or 13)
        end
    end
    return circuit.warmup
end

function Activity.new(map)
    local self = setmetatable({ groups = {}, venues = {}, flights = {}, boats = {}, skaters = {}, visible = {} }, Activity)
    if map.rcHeliPad then
        local x, y = table.unpack(map.rcHeliPad)
        self.heliPad = { kind = "heliPad", x = x, y = y }
        self.heli = { kind = "rcHeli", x = x, y = y }
    end
    local function add(anchor, gates, count, airframe, room)
        local kind = "practiceDrone"
        local group = { x = anchor[1], y = anchor[2], gates = gates, kind = kind, count = count, room = room, craft = {} }
        group.pilot = { kind = "ped", x = anchor[1]+39, y = anchor[2]+22, style = 14,
            facing = "n", controller = hardware.radio }
        for i = 1, count do
            group.craft[i] = { kind = kind, practice = true, style = i, z = 0, airframe = airframe }
        end
        self.groups[#self.groups+1] = group
        return group
    end
    add(map.voltBison, map.teamCourse.gates, 2, "freestyle")
    for _, key in ipairs({ "meadowArena", "jbInvitational", "whoopJam", "alderQualifier", "freestyleTrail", "foxRun" }) do
        add(map[key], map.expansionCourses[key], key == "freestyleTrail" and 1 or 2,
            key == "whoopJam" and "whoop" or "freestyle")
    end
    local shop = add(map.interior.practicePilot, map.interior.gates, 3, "whoop", map.interior)
    shop.pilot.x, shop.pilot.y = table.unpack(map.interior.practicePilot)
    add(map.stormInterior.pad, map.stormInterior.gates, 1, "relay", map.stormInterior)
    for i, line in ipairs(map.skateSessions or {}) do
        local duration, headings = 0, {}
        for j, a in ipairs(line.points) do
            local b = line.points[j%#line.points+1]
            duration = duration+a[4]
            headings[j] = math.atan(b[2]-a[2], b[1]-a[1])
        end
        self.skaters[i] = { kind = "skater", style = line.style, phase = line.phase,
            points = line.points, headings = headings, duration = duration }
    end
    for _, job in ipairs(rcJobs) do
        local layout, entrance = map.rcTracks[job.place], map[job.place]
        local practice = layout.practice
        local circuit = { layout = layout, x = entrance[1], y = entrance[2], place = job.place, kind = job.kind,
            pilots = {}, craft = {}, sprint = job.sprint }
        local plane = job.kind == "rcPlane"
        local club = plane and "wing" or job.sprint and "sprint" or job.kind == "rcCrawler" and "crawl" or "bash"
        circuit.props = {}
        for _, item in ipairs({ "kit", "walker", "dog" }) do
            local spot = practice[item]
            if spot then
                circuit.props[#circuit.props+1] = { kind = "practiceProp", prop = item, x = spot[1], y = spot[2], club = club }
            end
        end
        if plane then circuit.runway = layout.runway or map.outer.runway end
        local across = practice.facing == "e" or practice.facing == "w"
        for i, style in ipairs(pilotStyles[club]) do
            local offset = (i-1)*27
            circuit.pilots[i] = { kind = "ped", x = practice.line[1]+(across and 0 or offset),
                y = practice.line[2]+(across and offset or 0), style = style, facing = practice.facing,
                club = club, practicePilot = true }
        end
        for i = 1, 2 do
            circuit.craft[i] = { kind = job.kind, style = i, practice = true, sprint = job.sprint,
                crawlerLayout = job.kind == "rcCrawler" and layout or nil }
        end
        self.venues[#self.venues+1] = circuit
    end
    local pilots = { 4, 16, 14, 23, 10, 22, 17, 20 }
    for i, flight in ipairs(map.ambientFlights or {}) do
        local camera = flight.kind == "camera"
        local climb = camera and 2.4 or 1.8
        self.flights[i] = { x = flight.home[1], y = flight.home[2], spec = flight,
            climb = climb, travel = flight.window-climb*2,
            actor = { kind = camera and "cameraDrone" or "practiceDrone", style = 1+i%2,
                airframe = i <= 3 and "whoop" or "freestyle" },
            pilot = { kind = "ped", x = flight.home[1], y = flight.home[2], style = pilots[i], facing = "n",
                controller = camera and hardware.camera or hardware.radio } }
    end
    for i, boat in ipairs(map.harborTraffic or {}) do
        local actor = { kind = "harborBoat", style = boat.style, yaw = boat.yaw or 0, docked = boat.docked ~= nil }
        if boat.docked then actor.x, actor.y = boat.docked[1], boat.docked[2] end
        self.boats[i] = { spec = boat, actor = actor }
    end
    return self
end

function Activity:drawPits(p, camera, fast)
    local scale = camera.scale/100
    for _, circuit in ipairs(self.venues) do
        if distance2(camera.x, camera.y, circuit.x, circuit.y) < 660^2 then
            local kind, paint = circuit.kind, padColors[circuit.kind]
            local line = circuit.pilots
            local a, b = camera:point(line[1].x-12, line[1].y-10)
            local u, v = camera:point(line[#line].x+12, line[#line].y+8)
            if a < 480 and u > 0 and b < 320 and v > 0 then
                p.fill(a-1, b+1, u-a+2, v-b+4, 0x425257)
                p.fill(a, b, u-a, v-b, 0x746e65)
                p.line(a+2, b+2, u-2, b+2, paint)
                for _, pilot in ipairs(line) do
                    local x, y = camera:point(pilot.x, pilot.y)
                    p.fill(x-9*scale, y-2*scale, 18*scale, 4*scale, paint)
                end
            end
            if circuit.runway and p.bitmapProfile == "firmware_safe" then
                local x, y, w, h = table.unpack(circuit.runway)
                local left, top = camera:point(x+7, y+7)
                local right, bottom = camera:point(x+w-7, y+h-7)
                if top < 320 and bottom > 0 and left < 480 and right > 0 then
                    p.line(math.max(0,left), top, math.min(479,right), top, 0xa7b5aa)
                    p.line(math.max(0,left), bottom, math.min(479,right), bottom, 0xa7b5aa)
                    local row = (top+bottom)/2
                    local start = left+20*scale
                    for mark = start+math.max(0,math.ceil((-15-start)/(42*scale)))*42*scale, math.min(right,480), 42*scale do
                        p.fill(mark, row, 17*scale, 2*scale, 0xd3d9ce)
                    end
                end
            elseif kind ~= "rcPlane" and not fast then
                local points = warmupPath(circuit).points
                local ink = circuit.sprint and 0x5c656a or kind == "rcCrawler" and 0x978b78 or 0xa47b59
                local width = (kind == "rcCrawler" and 11 or 13)*scale
                for i = 1, #points-1 do
                    local x, y = camera:point(points[i].x, points[i].y)
                    local q, r = camera:point(points[i+1].x, points[i+1].y)
                    if math.max(x,q) >= -width and math.min(x,q) <= 480+width
                        and math.max(y,r) >= -width and math.min(y,r) <= 320+width then
                        local before, after = points[i], points[i+1]
                        local nx, ny, ox, oy = before.nx*scale, before.ny*scale, after.nx*scale, after.ny*scale
                        p.tri(x+nx,y+ny,q+ox,r+oy,x-nx,y-ny,ink)
                        p.tri(q+ox,r+oy,q-ox,r-oy,x-nx,y-ny,ink)
                        if i%4 == 1 then p.line(x,y,x+(q-x)*0.4,y+(r-y)*0.4,paint) end
                    end
                end
                if kind == "rcCrawler" then
                    for _, peak in ipairs(circuit.layout.practice.loop) do
                        if peak[3] >= 9 then
                            local x, y = camera:point(peak[1], peak[2])
                            local h = peak[3]*1.25*scale
                            p.tri(x-h,y+3,x,y-h,x+h,y+3,0xa7a18c)
                            p.tri(x,y-h,x+h,y+3,x+3,y+7,0x77786e)
                        end
                    end
                end
            end
        end
    end
end

function Activity:showStreet(game, focus, count, density)
    local actors = self.visible
    if density > 0 then
        for _, flight in ipairs(self.flights) do
            local spec = flight.spec
            if distance2(focus.x, focus.y, flight.x, flight.y) < 650^2 then
                local phase = (game.elapsed+spec.phase)%spec.cycle
                if phase < spec.window then
                    local path = coursePath(spec.path)
                    if not flight.laps then
                        local speed = spec.kind == "camera" and 43 or 124
                        flight.laps = math.max(1, math.floor(flight.travel*speed/path.length+0.5))
                    end
                    local actor = flight.actor
                    local progress = mathx.clamp((phase-flight.climb)/flight.travel, 0, 1)
                    local distance = (progress*flight.laps)%1*path.length
                    local altitude = move(actor, path, distance)
                    local hover = math.min(1, phase/flight.climb, (spec.window-phase)/flight.climb)
                    local floor = game.space:floor(actor.x, actor.y, 9)
                    actor.z = floor+5+math.max(6, altitude-floor-5)*hover
                    count = count+1
                    actors[count] = actor
                    if game.space:floor(flight.x, flight.y, 6) == 0 then
                        count = count+1
                        actors[count] = flight.pilot
                    end
                end
            end
        end
    end

    local water = game.map.water
    if water and distance2(focus.x, focus.y, water[1]+water[3]*0.5, water[2]+water[4]*0.5) < 900^2 then
        for _, boat in ipairs(self.boats) do
            if boat.actor.docked or density > 0 then
                if boat.spec.path then
                    local path = coursePath(boat.spec.path)
                    move(boat.actor, path, (game.elapsed*boat.spec.speed+boat.spec.phase)%path.length)
                end
                count = count+1
                actors[count] = boat.actor
            end
        end
    end
    return count
end

function Activity:showVenues(game, focus, count, density)
    local actors, rcRun = self.visible, game.rc.run
    for _, circuit in ipairs(self.venues) do
        local layout, kind = circuit.layout, circuit.kind
        local a, b, u, v = table.unpack(layout.bounds)
        local atVenue = focus.x >= a-290 and focus.x <= u+290 and focus.y >= b-290 and focus.y <= v+290
        if atVenue then
            for _, prop in ipairs(circuit.props) do
                if distance2(focus.x, focus.y, prop.x, prop.y) <= 380^2 then
                    count = count+1
                    actors[count] = prop
                end
            end
            for i = 1, density+1 do
                local pilot = circuit.pilots[i]
                if distance2(focus.x, focus.y, pilot.x, pilot.y) <= 410^2 then
                    count = count+1
                    actors[count] = pilot
                end
            end
            -- The practice line yields the course to the player during a timed outing.
            if not rcRun or rcRun.job.place ~= circuit.place then
                local nearPits = distance2(focus.x, focus.y, circuit.x, circuit.y) <= 710^2
                for i = 1, density == 2 and 2 or 1 do
                    local actor = circuit.craft[i]
                    local warmup = nearPits and i == 1
                    local path = warmup and warmupPath(circuit) or coursePath(layout.gates)
                    local speed = warmup and practiceSpeeds[kind] or speeds[kind]
                    local distance = (game.elapsed*speed+path.length*(0.11+(i-1)*0.41))%path.length
                    local altitude = move(actor, path, distance)
                    if distance2(focus.x, focus.y, actor.x, actor.y) <= 435^2 then
                        local floor = game.space:floor(actor.x, actor.y, 4)
                        if kind == "rcPlane" then
                            actor.z = math.max(floor+9, altitude+(i-1)*8)
                        elseif kind == "rcCrawler" then
                            actor.z = warmup and altitude or RC.surface(layout, actor.x, actor.y)
                        else
                            actor.z = 0
                        end
                        if actor.z > floor or floor == 0 then
                            count = count+1
                            actors[count] = actor
                        end
                    end
                end
            end
        end
    end
    return count
end

function Activity:showSkaters(game, focus, count, density)
    local park = game.map.skatePark
    if not park or distance2(focus.x, focus.y, park[1], park[2]) > 415^2 then return count end
    for i = 1, math.min(#self.skaters, density == 0 and 1 or 2) do
        local rider = self.skaters[i]
        local remaining = (game.elapsed+rider.phase)%rider.duration
        for j, point in ipairs(rider.points) do
            if remaining < point[4] then
                local destination = rider.points[j%#rider.points+1]
                local progress = remaining/point[4]
                local pose = point[5] or "roll"
                rider.x = point[1]+(destination[1]-point[1])*progress
                rider.y = point[2]+(destination[2]-point[2])*progress
                rider.z = point[3]+(destination[3]-point[3])*progress
                -- Lift from and back to the authored surface at the ends of the trick.
                if pose == "air" then rider.z = rider.z+64*progress*(1-progress) end
                rider.yaw, rider.pose, rider.trick = rider.headings[j], pose, progress
                count = count+1
                self.visible[count] = rider
                break
            end
            remaining = remaining-point[4]
        end
    end
    return count
end

function Activity:update(game, focus)
    local actors, count, density = self.visible, 0, game.state.density
    if not game.inside then
        count = self:showStreet(game, focus, count, density)
        count = self:showVenues(game, focus, count, density)
        count = self:showSkaters(game, focus, count, density)
    end
    local pad = self.heliPad
    if pad and not game.inside and distance2(focus.x, focus.y, pad.x, pad.y) < 430^2
        and not venue.requirement(game.state, venue.byPlace.rcPlane) then
        local actor, phase = self.heli, game.elapsed%15
        local hover = density > 0 and mathx.clamp(math.min(phase, 14-phase)/2, 0, 1) or 0
        local beat = phase*4.7
        actor.x = pad.x+math.sin(phase*1.6)*17*hover
        actor.y = pad.y+math.cos(phase*1.2)*11*hover
        actor.z = 3+(25+math.cos(beat)*7)*hover
        actor.lean = math.sin(beat)*(0.94+0.37*math.cos(phase*1.25))*hover
        actor.rotor = hover > 0 and phase*37 or 0
        actors[count+1], actors[count+2] = pad, actor
        count = count+2
    end
    if density > 0 and game.state.story >= 5 then
        for _, group in ipairs(self.groups) do
            if group.room == game.room and distance2(focus.x, focus.y, group.x, group.y) < 1300^2 then
                local path = coursePath(group.gates)
                local pilot = group.pilot
                if pilot and game.space:floor(pilot.x, pilot.y, 5) == 0 then
                    count = count+1
                    actors[count] = pilot
                end
                local limit = group.room == game.map.interior and density+1 or density
                local spacing = group.count == 3 and 1/3 or 0.41
                for i = 1, math.min(limit, group.count) do
                    local actor = group.craft[i]
                    local distance = (game.elapsed*speeds[group.kind]+path.length*(0.13+i*spacing))%path.length
                    local altitude = move(actor, path, distance)
                    local floor = game.space:floor(actor.x, actor.y, 4)
                    if group.kind == "practiceDrone" then
                        actor.z = math.max(floor+9, altitude+(i-1)*7+4)
                    end
                    if actor.z > floor or floor == 0 then
                        count = count+1
                        actors[count] = actor
                    end
                end
            end
        end
    end
    for i = #actors, count+1, -1 do actors[i] = nil end
end

function Activity:soundNear(focus)
    local distance, cue = 160^2, nil
    for _, actor in ipairs(self.visible) do
        local sound = sounds[actor.kind] or (actor.kind == "skater" and skateSounds[actor.pose])
        if sound and (actor.kind ~= "rcHeli" or actor.z > 10) then
            local range = distance2(focus.x, focus.y, actor.x, actor.y)
            if range < distance then cue, distance = sound, range end
        end
    end
    return cue
end

return Activity
