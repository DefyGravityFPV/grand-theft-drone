local app, import = assert(loadfile(gtd_bundle))()
local Save = import("engine.save")
local Input = import("engine.input")
local Space = import("engine.collision")
local Camera = import("engine.camera")
local Clock = import("engine.clock")
local Flight = import("gameplay.flight")
local Course = import("gameplay.course")
local Route = import("world.route")
local Events = import("engine.events")
local Game = import("gameplay.game")
local HUD = import("ui.hud")
local Units = import("engine.units")
local content = import("data.content")
local definitions = import("data.missions")
local vehicles = import("data.vehicles")
local map = import("data.downtown")
local cfg = import("config")
local mathx = import("engine.mathx")

local total = 0
local function test(name, run)
    local ok, error = xpcall(run, debug.traceback)
    assert(ok, name .. "\n" .. tostring(error))
    total = total+1
    print("PASS " .. name)
end
local idle = { x = 0, y = 0, z = 0, yaw = 0 }
local silent = { play = function() end, haptic = function() end }
local function memory()
    local files = {}
    return {
        read = function(name) return files[name] end,
        write = function(name, value) files[name] = value; return true end,
    }, files
end
local function game(state)
    return Game.new(map, Save.new(memory(), map), silent, state or Save.defaults(map))
end
local function frame(command)
    command = command or {}
    command.x, command.y, command.z, command.yaw =
        command.x or 0, command.y or 0, command.z or 0, command.yaw or 0
    assert(app:frame(command, cfg.step) == 0)
end
local function shot(name, ticks)
    for _ = 1, ticks or 4 do frame() end
    host.snapshot(name .. ".png")
end
local function control(delta, speed)
    if math.abs(delta) < 2.5 then return 0 end
    local amount = math.min(1, math.abs(delta)/speed+0.12)
    return delta > 0 and amount or -amount
end
local function travel(x, y, altitude)
    local g = app.g
    for _ = 1, 600 do
        if g.venueCard then frame({ action = true }) end
        local f = g:focus()
        if math.abs(f.x-x) < 5 and math.abs(f.y-y) < 5
            and (not altitude or math.abs(f.z-altitude) < 4) then
            for _ = 1, 12 do frame() end
            return
        end
        frame({ x = control(x-f.x, 40), y = control(y-f.y, 40),
            z = altitude and control(altitude-f.z, 27) or 0 })
    end
    local f = g:focus()
    error(string.format("Could not reach %.1f %.1f from %.1f %.1f", x, y, f.x, f.y))
end
local function dialogue()
    while app.g.dialogue do frame({ action = true }) end
end

test("the workshop reveal moves from the box to the pilot and respects audio settings", function()
    local calls = 0
    local function count() calls = calls+1 end
    local uncached = { p = { shade = count, fill = count, line = count, tri = count, text = count,
        bitmap = function() return false end } }
    for _, cue in ipairs({ { 1, 1, "revealMix" }, { 1, 0, "revealMusic" }, { 0, 1, "glow,gasp" }, { 0, 0, "" } }) do
        local state = Save.defaults(map)
        state.story, state.inside, state.jbDemo = 3, 1, 4
        state.x, state.y = table.unpack(map.interior.talk)
        state.music, state.sound, state.haptic = cue[1], cue[2], 1
        local sounds, tactile = {}, 0
        local g = Game.new(map, Save.new(memory(), map), {
            play = function(name) sounds[#sounds+1] = name end,
            haptic = function() tactile = tactile+1 end,
        }, state)
        local bench, pilot = g.room.bench, g.player
        local reveal = { age = 0, duration = 6.3, x = g.camera.x, y = g.camera.y, zoom = g.camera.zoom }
        g.jbDemo.reveal = reveal
        local x, y = g.jbDemo:revealPose(bench, pilot, 0)
        assert(x == bench[1] and y == bench[2])
        local _, _, height = g.jbDemo:revealPose(bench, pilot, 1.9)
        assert(height > 55)
        x, y = g.jbDemo:revealPose(bench, pilot, 3.2)
        assert(mathx.distance2(x, y, pilot.x, pilot.y) < 14^2)
        for _ = 1, 150 do
            g.jbDemo:updateScene(g, cfg.step)
            calls = 0
            app.renderer.whoopReveal(uncached, g)
            assert(calls <= 40, "The reveal must fit its draw budget with uncached artwork")
        end
        assert(reveal.gasp and reveal.title and not g:hasDrone() and tactile == 1)
        assert(table.concat(sounds, ",") == cue[3])
    end
end)

test("on-demand e-bike preserves the route and suggests riding after a sustained walk", function()
    local state = Save.defaults(map)
    state.story, state.whoop, state.density = 5, 1, 0
    state.x, state.y = 400, 990
    local g = game(state)
    local hint = "Long walk? Press Action to ride your e-bike."
    local east, west = { x = 1, y = 0, z = 0, yaw = 0 }, { x = -1, y = 0, z = 0, yaw = 0 }
    local function advance(seconds, command)
        for _ = 1, math.floor(seconds/cfg.step) do g:update(cfg.step, command or idle) end
    end
    local function verifyRoute()
        assert(g:destination() == 2500)
        assert(g.route and g.route[#g.route].x == 2500 and g.route[#g.route].y == 990)
        assert(not g.bike and not g.bikeRoute)
    end
    g:setWaypoint({ 2500, 990 }, "Waypoint")
    verifyRoute()
    advance(20)
    assert(g.walkRideHint == 0 and not g.notice)
    advance(8, east)
    advance(8, west)
    assert(g.walkRideHint > 15 and g.walkRideHint < 18 and not g.notice)
    advance(3, east)
    assert(g.notice and g.notice.text == hint and g.walkRideHint == nil)
    advance(4)
    advance(10, east)
    advance(10, west)
    assert(not g.notice and g.walkRideHint == nil, "A sustained walk should suggest riding once.")
    assert(g:primaryAction() == "bike" and g:canFreeLaunch())
    g:action()
    assert(g.mounted and g.walkRideHint == 0)
    verifyRoute()
    assert(g.vehicleCard and g.vehicleCard.id == "ebike")
    g:dismissVehicle()
    assert(g.bikeTrialRemaining and state.bikeLesson == 0 and state.vehicleSeen & vehicles.ebike.bit == 0)
    g:action()
    advance(2)
    assert(g.mounted and g.bikeTrialRemaining, "Idle and Action must leave the first ride active.")
    advance(1, east)
    assert(not g.bikeTrialRemaining and state.bikeLesson == 1 and state.vehicleSeen & vehicles.ebike.bit ~= 0)
    verifyRoute()
    g:launch()
    assert(g.mounted and not g.drone.active and g.notice.text == "Dismount your e-bike to launch.")
    g:action()
    assert(not g.mounted and g.walkRideHint == 0 and g:canFreeLaunch())
    verifyRoute()
    advance(9, east)
    advance(10, west)
    assert(g.notice and g.notice.text == hint, "Dismounting should reset the long-walk suggestion.")
    g:launch()
    assert(g.drone.active and not g.mounted)
end)

test("the e-bike brakes and steers around cars and pedestrians", function()
    local state = Save.defaults(map)
    state.story, state.whoop, state.bikeLesson = 5, 1, 1
    state.x, state.y = 400, 990
    state.vehicleSeen = vehicles.ebike.bit
    local g = game(state)
    local p, traffic = g.player, g.population.traffic
    local east, north = { x = 1, y = 0, z = 0, yaw = 0 }, { x = 0, y = -1, z = 0, yaw = 0 }
    traffic.vehicles, traffic.active, traffic.parked = {}, {}, { { 450, 990, 0, 0 } }
    g.population.map = { pedestrians = { { 450, 990, 450, 990, 1 } } }
    g.population.people = {}
    local bumps, rumbles, grumbles = 0, 0, 0
    g.platform = {
        play = function(cue)
            if cue == "impact" then bumps = bumps+1 end
            if cue == "pedGrumble" then grumbles = grumbles+1 end
        end,
        haptic = function(cue) if cue == "impact" then rumbles = rumbles+1 end end,
    }
    state.sound, state.haptic = 1, 1
    p.x = 450
    g:action()
    assert(not g.mounted and g.notice.text == "Move into the open to ride.")
    traffic.parked = {}
    g.population.people = { { x = 450, y = 990, kind = "ped", lightCrowd = true, speakAt = math.huge } }
    p.x = 400
    g:action()
    assert(g.mounted)
    for _ = 1, 70 do g:update(cfg.step, east) end
    assert(p.x > 430 and p.x <= 437 and p.vx < 1 and bumps == 1 and rumbles == 1)
    for _ = 1, 13 do g:update(cfg.step, north) end
    assert(p.y < 970, "The rider can steer clear of a contact.")
    for _ = 1, 20 do g:update(cfg.step, east) end
    assert(p.x > 470)
    g:action()
    g.population.map.pedestrians[1] = { 450, 994, 450, 994, 1 }
    p.x, p.y, p.vx, p.vy = 400, 990, 0, 0
    for _ = 1, 55 do g:update(cfg.step, east) end
    assert(p.x > 438 and p.x <= 444 and p.y == 990 and bumps == 1 and grumbles == 1 and rumbles == 1,
        "Pedestrian feet slow walking without steering, grumbling only once while held in contact.")
    for _ = 1, 8 do g:update(cfg.step, north) end
    assert(p.y < 981)
    for _ = 1, 18 do g:update(cfg.step, east) end
    assert(p.x > 475 and grumbles == 1, "Walk past the sprite whenever the feet are clear.")

    state.density = 0
    traffic.parked = { { 450, 990, 0, 0 } }
    p.x, p.y, p.vx, p.vy = 400, 990, 0, 0
    g:action()
    for _ = 1, 60 do g:update(cfg.step, east) end
    assert(g.mounted and p.x > 423 and p.x <= 427 and bumps == 2 and rumbles == 2)
    traffic.parked = {}
    traffic.active = { { x = 455, y = 990, previousX = 405, previousY = 990, halfLength = 16 } }
    local time = g.population:bikeImpact(430, 990, 430, 990, state.density, true)
    assert(time and time > 0 and time < 1, "A moving car should not tunnel through the rider.")
    assert(not g.population:bikeImpact(430, 990, 430, 990, state.density, false))
end)

test("drivers yield to pedestrians and react to a closer e-bike", function()
    local function trial(mounted, gap)
        local state = Save.defaults(map)
        state.story, state.bikeLesson, state.sound, state.haptic = 5, 1, 1, 1
        local g = game(state)
        local p, traffic = g.player, g.population.traffic
        local car, street
        for _, candidate in ipairs(traffic.active) do
            for _, leg in ipairs(candidate.route.legs) do
                if leg.dx == 1 and leg.x < 385 and leg.x+leg.length > 560 and math.abs(leg.y-990) <= 22 then
                    car, street = candidate, leg
                    break
                end
            end
            if car then break end
        end
        assert(car and street)
        traffic.vehicles, traffic.active, traffic.parked, traffic.signals = { car }, { car }, {}, {}
        street.stops = {}
        car.leg, car.distance = street, street.start+400-street.x
        car.x, car.y, car.laneDistance, car.speed, car.cruise = 400, street.y, 400, 106, 106
        car.bike, car.asset, car.halfLength, car.vertical = false, nil, 16, false
        g.population.people = {}
        p.x, p.y, g.mounted = car.x+gap, car.y, mounted
        g.sceneSoundAt = math.huge
        local horns, feedback = {}, 0
        g.platform = {
            play = function(cue) if cue:find("trafficHorn", 1, true) then horns[#horns+1] = cue end end,
            haptic = function(cue) if cue == "impact" then feedback = feedback+1 end end,
        }
        return g, car, horns, function() return feedback end
    end
    local idle = { x = 0, y = 0, z = 0, yaw = 0 }
    local walker, driver, horns, feedback = trial(false, 76)
    for _ = 1, 45 do walker:update(cfg.step, idle) end
    assert(driver.speed == 0 and walker.player.x-driver.x > 26 and feedback() == 0)
    assert(#horns == 1 and horns[1] == "trafficHorn", "A yield gets a single alert")
    for _ = 1, 26 do walker:update(cfg.step, { x = 0, y = -1, z = 0, yaw = 0 }) end
    assert(driver.speed > 0 and #horns == 1, "A driver resumes as the walker clears the lane")

    walker, driver, horns, feedback = trial(false, 23)
    walker:update(cfg.step, idle)
    assert(driver.speed == 0 and feedback() == 1 and horns[1] == "trafficHorn")

    local cyclist
    cyclist, driver, horns, feedback = trial(true, 76)
    cyclist:update(cfg.step, idle)
    assert(driver.speed == 106 and #horns == 0, "The driver still cruises with an e-bike farther ahead")
    for _ = 1, 34 do cyclist:update(cfg.step, idle) end
    assert(driver.speed == 0 and feedback() == 1 and cyclist.mounted)
    assert(#horns == 1 and horns[1] == "trafficHornDouble", "The close e-bike gets the impatient horn")
    cyclist.elapsed = 7
    assert(cyclist:trafficHorn(driver) and horns[2] == "trafficHornLong")
    assert(not cyclist:trafficHorn(driver) and #horns == 2)
end)

test("the e-bike stays on paving and hands an off-road objective back to foot navigation", function()
    local state = Save.defaults(map)
    state.x, state.y, state.mounted, state.bikeLesson = 1500, 760, 1, 1
    state.density, state.vehicleSeen = 0, vehicles.ebike.bit
    local g = game(state)
    local p, surface = g.player, g.rideSurface
    local warnings = 0
    g.platform = { play = function(cue) if cue == "bikeBlocked" then warnings = warnings+1 end end,
        haptic = function() end }
    state.sound = 1
    assert(not g.mounted and p.x == 1500 and p.y == 760 and not g:canRideHere())
    assert(g.notice.text == "Walk to a street or sidewalk to ride.")
    g:action()
    assert(not g.mounted and warnings == 1)
    g:action()
    assert(warnings == 1, "Repeated attempts must not stack warning sounds.")
    local west = { x = -1, y = 0, z = 0, yaw = 0 }
    for _ = 1, 40 do g:update(cfg.step, west) end
    assert(g.player.x < 1430, "Older off-road saves should resume free to walk.")

    p.x, p.y, p.vx, p.vy = 400, 990, 0, 0
    g:action()
    assert(g.mounted and g:canRideHere())
    local north = { x = 0, y = -1, z = 0, yaw = 0 }
    for _ = 1, 60 do g:update(cfg.step, north) end
    assert(surface:contains(p.x, p.y) and not surface:contains(p.x, p.y-1), "The bike should stop at the curb.")
    assert(g.notice.text == "E-bikes stay on streets and sidewalks." and warnings == 2,
        "Holding into an off-road boundary should show one warning and play one cue.")
    assert(surface:contains(table.unpack(map.outer.crossing)) and surface:contains(table.unpack(map.southBridge)))
    assert(not surface:contains(map.outer.crossingX, 339) and not surface:contains(2856, 2030))
    assert(surface:contains(3000, map.shoreRoad[2]))

    p.x, p.y, p.vx, p.vy = 741, 990, 0, 0
    g:setWaypoint(map.redditPark, "/r/fpv Park")
    local curb = assert(g.rideApproach)
    assert(curb == g.route[#g.route] and surface:contains(curb.x, curb.y))
    assert(curb.x < map.redditPark[1] and g:destination() == map.redditPark[1])
    p.x, p.y = curb.x, curb.y
    g:update(cfg.step, idle)
    assert(g.notice and g.notice.text == "Dismount here and continue on foot.")
    g:action()
    assert(not g.mounted and not g.rideApproach and g:destination() == map.redditPark[1])
    assert(g.route[#g.route].x == map.redditPark[1] and g.route[#g.route].y == map.redditPark[2])
end)

test("paved mission destinations show a dismount handoff without interrupting drive-up pickups", function()
    local state = Save.defaults(map)
    state.story, state.whoop, state.mounted, state.bikeLesson = 5, 1, 1, 1
    state.x, state.y, state.job = 741, 990, 2
    local g = game(state)
    g:trackMission(definitions.job.trackIndex)
    local curb = assert(g.rideApproach, "Chase's paved contact needs a dismount cue")
    assert(curb.x == map.chase[1] and curb.y == map.chase[2])
    g.player.x, g.player.y = curb.x, curb.y
    g.routeCheck = nil
    g:updateRoute()
    assert(g.rideApproach and #g.route == 1 and Route.progress(g.route, curb.x, curb.y) == 0)
    assert(g.notice and g.notice.text == "Dismount here and continue on foot.")
    g:setWaypoint(map.chase)
    assert(not g.rideApproach, "A manual waypoint on paving does not require dismounting")
    g:setWaypoint()
    assert(g.rideApproach)
    g:action()
    assert(not g.mounted and not g.rideApproach and g:primaryAction() == "delivered")

    local courier = Save.defaults(map)
    courier.story, courier.whoop, courier.mounted, courier.bikeLesson = 5, 1, 1, 1
    courier.jobPaid, courier.parkTalk, courier.courier = 1, 1, 1
    courier.x, courier.y = table.unpack(map.courierPickup)
    local pickup = game(courier)
    pickup:trackMission(definitions.courier.trackIndex)
    assert(pickup.mounted and not pickup.rideApproach and pickup:primaryAction() == "courierPicked")
end)

test("the Bench Special keeps its warning countdown after an early Return", function()
    local state = Save.defaults(map)
    state.story, state.inside, state.jbDemo = 3, 1, 3
    state.x, state.y = table.unpack(map.interior.talk)
    local g = game(state)
    g:launch()
    g:dismissVehicle()
    local steer = { x = 0.3, y = 0, z = 0, yaw = 0 }
    for _ = 1, 12 do
        if g:mission().signal == "loanerFault" then break end
        g:update(cfg.step, steer)
    end
    assert(g:mission().signal == "loanerFault")
    local warningAt = g.elapsed
    g:returnDrone()
    while g.drone.active and g.elapsed-warningAt < 1.3 do g:update(cfg.step, idle) end
    assert(not g.drone.active and g.jbDemo.burst and g.jbDemo.burst.delay > 0 and state.jbDemo == 3)
    assert(g:mission().signal == "loanerFault")
    g:action()
    g:launch()
    assert(not g.dialogue and not g.drone.active)
    while state.jbDemo == 3 and g.elapsed-warningAt < 1.8 do g:update(cfg.step, idle) end
    assert(state.jbDemo == 4 and g:mission().signal == "loanerBurst")
    assert(g.elapsed-warningAt >= 1.5 and g.elapsed-warningAt < 1.65)
end)

test("assisted drone gates accept close passes at diagonal posts", function()
    local diagonal = math.sqrt(0.5)
    local gate = { 100, 100, 20, 24, 24, 12, 36, diagonal, diagonal }
    local function pass(offset, forward)
        local x, y = 100-offset*diagonal, 100+offset*diagonal
        local advance = forward and 16*diagonal or -16*diagonal
        return {lastX = x-advance, lastY = y-advance, x = x+advance, y = y+advance}
    end
    assert(Course.crossed(gate, pass(34, true), true))
    assert(not Course.crossed(gate, pass(34, true)))
    local crossed, near = Course.crossed(gate, pass(38, true), true)
    assert(not crossed and near)
    assert(not Course.crossed(gate, pass(0, false), true))
    local game = { drone = pass(38, true), note = function(self, text) self.notice = { text = text } end,
        sound = function() end }
    assert(not Course.raceCrossed(game, gate) and game.notice)
    game.drone = pass(0, true)
    assert(Course.raceCrossed(game, gate) and not game.notice, "A recovered checkpoint clears its miss cue")
end)

test("flight guides curve between checkpoints and detour around tall obstacles", function()
    local layout = { left = 0, top = 0, right = 320, bottom = 220,
        buildings = { { x = 124, y = 69, w = 56, d = 62, h = 38 } } }
    local gates = { { 60, 100, 24, 24, 14, 8, 60 }, { 242, 100, 24, 24, 14, 8, 60 } }
    Course.orient(gates, { 24, 100 })
    local detour = assert(Course.guide(gates, 2, layout, 0))
    assert(#detour > 3 and detour[1].x == 60 and detour[#detour].x == 242)
    for i = 2, #detour do assert(Route.segmentClear(layout, detour[i-1], detour[i], 10, 0)) end
    assert(Course.guide(gates, 2, layout, 0) == detour)
    local high = Course.guide(gates, 2, layout, 50)
    assert(#high == 2 and high[1].x == 60 and high[2].x == 242)

    Course.prepare(map)
    local venues = { { map.interior, map.interior.gates, 0 }, { map, map.teamCourse.gates, 0 },
        { map, map.parkCourse, 0 } }
    for _, id in ipairs({ "meadowArena", "jbInvitational", "foxRun", "alderQualifier", "alderFinal",
        "whoopJam", "parkAfterglow" }) do
        venues[#venues+1] = { map, map.expansionCourses[id], 0 }
    end
    for _, venue in ipairs(venues) do
        local space, track, z = table.unpack(venue)
        for i, gate in ipairs(track) do
            local hint = assert(Course.guide(track, i, space, z))
            assert(#hint >= 2 and hint[#hint].x == gate[1] and hint[#hint].y == gate[2])
            local previous = i > 1 and track[i-1] or track.closed and track[#track] or track.origin
            assert(hint[1].x == previous[1] and hint[1].y == previous[2],
                string.format("Checkpoint %d at %.0f, %.0f needs an unbroken guide", i, gate[1], gate[2]))
            for j = 2, #hint do assert(Route.segmentClear(space, hint[j-1], hint[j], 10, z)) end
        end
    end
    assert(Space.new(map.interior):floor(map.interior.talk[1], map.interior.talk[2], 6) == 0)
end)

test("asymmetric throttle calibration, dead zone and diagonal normalization", function()
    assert(Input.axis(0.38, 0.4, 0.10) == 0)
    assert(Input.axis(1, 0.4, 0.10) == 1)
    assert(Input.axis(-1, 0.4, 0.10) == -1)
    assert(Input.axis(6, 0, 0.10) == 1)
    local out = Input.read({ x = 1, y = 1, z = 1, digital = true },
        { neutral = 0.5, dead = 0.1, invertZ = true }, {})
    assert(math.abs(out.x - math.sqrt(0.5)) < 0.00001 and out.z == -1 and out.yaw == 0)
end)

test("right stick walks, left yaw strafes, and walking ignores throttle", function()
    local settings = { neutral = 0, dead = 0.12, invertZ = true }
    local right = Input.read({ x = 1, y = -1 }, settings, {}, "foot")
    local left = Input.read({ yaw = 1, z = 1 }, settings, {}, "foot")
    assert(left.x == 1 and left.y == 0 and left.z == 0 and right.y < 0)
    local split = Input.read({ x = 1, z = 1 }, settings, {}, "bike")
    assert(split.x == right.x and split.y == right.y)
    local flight = Input.read({ yaw = 1, z = 1 }, settings, {}, "drone")
    assert(flight.x == 0 and flight.y == 0 and flight.yaw == 1 and flight.z == -1)
end)

test("walking and riding reach full movement at half analog travel", function()
    local function near(actual, expected)
        assert(math.abs(actual-expected) < 0.00001)
    end
    for _, mode in ipairs({ "foot", "bike" }) do
        for _, dead in ipairs({ 0.08, 0.12, 0.28 }) do
            local settings = { neutral = 0.25, dead = dead }
            local halfway = (dead+0.5)*0.5
            local function read(x, y, yaw, digital)
                return Input.read({ x = x, y = y, yaw = yaw, z = digital and 0 or settings.neutral, digital = digital },
                    settings, {}, mode)
            end
            near(read(dead, 0).x, 0)
            near(read(dead+0.001, 0).x, 0.001/(0.5-dead))
            near(read(halfway, 0).x, 0.5)
            near(read(0.5, 0).x, 1)
            near(read(1, 0).x, 1)
            near(read(0, -0.5).y, -1)
            near(read(0, 0, -0.5).x, -1)
            local diagonal = read(0.5, 0.5)
            near(diagonal.x, math.sqrt(0.5))
            near(diagonal.y, math.sqrt(0.5))
            local keyboard = read(1, 1, 0, true)
            near(keyboard.x, math.sqrt(0.5))
            near(keyboard.y, math.sqrt(0.5))
        end
    end
    local settings, output = { neutral = 0.25, dead = 0.12 }, {}
    Input.read({ z = 0.625, springless = true }, settings, output, "bike")
    assert(output.throttleLocked and output.y == 0)
    Input.read({ z = 0.25, springless = true }, settings, output, "bike")
    Input.read({ z = 0.625, springless = true }, settings, output, "bike")
    near(output.y, -1)
    Input.read({ z = -0.375, springless = true }, settings, output, "bike")
    near(output.y, 1)
end)

test("parked throttle only waits for neutral in flight and on the e-bike", function()
    local settings, out = { neutral = 0.25, dead = 0.12 }, {}
    Input.read({ z = 0.65, springless = true }, settings, out, "foot")
    assert(out.y == 0 and out.z == 0 and not out.throttleLocked)
    Input.read({ yaw = 1, z = -1, springless = true }, settings, out, "bike")
    assert(out.x == 1 and out.y == 0 and out.z == 0 and out.throttleLocked)
    Input.read({ z = 0.5, springless = true }, settings, out, "bike")
    assert(out.y < 0 and not out.throttleLocked)
    Input.read({ z = 0.5, springless = true }, settings, out, "drone")
    assert(out.y == 0 and out.z == 0 and out.throttleLocked)
    Input.read({ z = 0.25, springless = true }, settings, out, "drone")
    assert(out.z == 0 and not out.throttleLocked)
    Input.read({ z = 0.65, springless = true }, settings, out, "drone")
    assert(out.z > 0 and out.y == 0)
    Input.read({ z = 0.65, springless = true }, settings, out, "foot")
    assert(out.y == 0 and not out.throttleLocked)
end)

test("Xbox sticks move equally on foot, on the e-bike, and in automatic flight", function()
    local settings = { neutral = 0.7, dead = 0.12, invertZ = true }
    for _, mode in ipairs({ "foot", "bike", "drone" }) do
        for _, direction in ipairs({ { 1, 0 }, { 0, -0.56 }, { 0, 0.56 }, { -1, -1 } }) do
            local x, y = table.unpack(direction)
            local left = Input.read({ device = "gamepad", yaw = x, z = -y }, settings, {}, mode, true)
            local right = Input.read({ device = "gamepad", x = x, y = y }, settings, {}, mode, true)
            local both = Input.read({ device = "gamepad", x = x, y = y, yaw = x, z = -y },
                settings, {}, mode, true)
            assert(left.x == right.x and left.y == right.y and left.z == 0 and left.yaw == 0, mode)
            assert(both.x == right.x and both.y == right.y and not left.throttleLocked, mode)
        end
        local strongerLeft = Input.read({ device = "gamepad", x = 0.28, z = -0.56 }, settings, {}, mode, true)
        local expectedSpeed = mode == "drone" and 0.5 or 1
        assert(strongerLeft.x == 0 and math.abs(strongerLeft.y-expectedSpeed) < 0.00001, mode)
    end
end)

test("Xbox camera and RC power stay on distinct axes", function()
    local settings = { neutral = 0.7, dead = 0.12, invertZ = true }
    local pad = { device = "gamepad", x = 0.75, y = -0.56, yaw = -1, z = -1 }
    local output = {}
    for _, mode in ipairs({ "rcCar", "rcCrawler", "rcPlane" }) do
        for _, position in ipairs({ -1, -0.5, 0, 0.08 }) do
            pad.z = position
            Input.read(pad, settings, output, mode)
            assert(output.throttlePosition == 0 and output.x > 0 and output.y < 0 and not output.throttleLocked, mode)
        end
        pad.z = 0.56
        Input.read(pad, settings, output, mode)
        assert(math.abs(output.throttlePosition-0.5) < 0.00001, mode)
        pad.z = 1
        Input.read(pad, settings, output, mode)
        assert(output.throttlePosition == 1, mode)
    end
    pad.z, pad.yaw = -0.56, 0.75
    Input.read(pad, settings, output, "drone")
    assert(math.abs(output.z+0.5) < 0.00001 and output.x > 0 and output.y < 0
        and output.yaw > 0 and output.throttlePosition == nil)
    pad.z = 0.56
    Input.read(pad, settings, output, "drone")
    assert(math.abs(output.z-0.5) < 0.00001)
    pad.z = 0
    Input.read(pad, settings, output, "drone")
    assert(output.z == 0)
end)

test("live Xbox flight switches from either stick to independent camera and travel controls", function()
    local adapter, storage = {}, memory()
    for key, value in pairs(app.p) do adapter[key] = value end
    adapter.read, adapter.write = storage.read, storage.write
    local environment = setmetatable({ host = adapter }, { __index = _G })
    local profile = assert(loadfile(gtd_bundle, "t", environment))()
    local state = Save.defaults(map)
    state.story, state.whoop, state.controlCardsSeen = 5, 1, 15
    state.x, state.y = 400, 990
    profile.bootState = state
    profile:start(false)
    assert(profile:frame({ device = "gamepad", launch = true, z = 0.56 }, cfg.step) == 0)
    local g, output = profile.g, profile.input
    assert(g.drone.active and g.drone.assistHeight and not g.drone.manualCamera)
    assert(math.abs(output.y+0.5) < 0.00001 and output.z == 0 and output.yaw == 0)
    assert(profile.p.axisLabels == "Either stick")
    assert(HUD.bikeTrialHint(profile.p, profile.controls) == "First ride - Move with either stick.")

    state.cine, state.equipped = 1, 2
    g.drone.active = false
    assert(profile:frame({ device = "gamepad", launch = true, z = 0.56, yaw = -1, x = 0.56 }, cfg.step) == 0)
    assert(g.drone.active and g.drone.assistHeight and g.drone.manualCamera)
    assert(math.abs(output.x-0.5) < 0.00001 and output.y == 0 and output.yaw == -1)
end)

test("legacy locale and unit preferences decode without touching physics", function()
    local settings = Save.defaults(map)
    settings.language, settings.units, settings.music = 1, 0, 1
    local reloaded = assert(Save.decode(Save.encode(settings, 1, 25), map))
    assert(reloaded.language == 1 and reloaded.units == 0 and reloaded.music == 1)
    assert(Units.altitude(30, 0) == "9.1 m" and Units.altitude(30, 1) == "30 ft")
    assert(Units.band(24, 42, 0) == "7.3-12.8 m")
    assert(import("engine.locale").translator(reloaded.language)("Launch the Tiny Whoop") == "Despega con el Tiny Whoop")
end)

test("global settings migrate once and persist independently of campaign slots", function()
    local App = import("app")
    local disk, files = memory()
    local adapter = {}
    for key, value in pairs(app.p) do adapter[key] = value end
    local blockSettings = false
    adapter.read, adapter.saveEntropy = disk.read, function() return string.rep("35", 32) end
    adapter.write = function(name, contents)
        if blockSettings and name == "gtd-settings.cfg" then
            return disk.write(name, string.sub(contents, 1, 24))
        end
        return disk.write(name, contents)
    end
    local function activate(profile, name)
        for index, option in ipairs(profile.options) do
            if option[1] == name then
                profile.selected = index
                profile:menuEvent({ action = true })
                return
            end
        end
        error("Missing menu option " .. name)
    end

    local fresh = App.new(adapter, map)
    fresh:open("title")
    activate(fresh, "Settings")
    activate(fresh, "Music")
    assert(fresh:state().music == 0 and files["gtd-settings.cfg"])
    assert(not Save.new(adapter, map).state and not files["gtd-save.key"],
        "Changing title settings must not create a campaign or signing key.")
    assert(App.new(adapter, map):state().music == 0)

    files["gtd-settings.cfg"], files["gtd-settings.bak"] = nil, nil
    local first, second = Save.defaults(map), Save.defaults(map)
    first.story, first.cash, first.language, first.units, first.music = 5, 321, 1, 0, 0
    second.story, second.cash, second.language, second.units, second.music = 5, 654, 0, 1, 1
    local legacy1, legacy2 = Save.encode(first, 9, 25), Save.encode(second, 17, 25)
    files["gtd-a.sav"], files["gtd-2-a.sav"] = legacy1, legacy2
    local profile = App.new(adapter, map)
    assert(profile:state().music == 0 and profile:state().units == 0 and profile:state().language == 1)
    profile:open("title")
    activate(profile, "Settings")
    activate(profile, "Music")
    assert(profile:state().music == 1 and files["gtd-settings.cfg"])
    assert(files["gtd-a.sav"] == legacy1 and files["gtd-2-a.sav"] == legacy2 and not files["gtd-save.key"])
    profile:loadSlot(2, false)
    assert(profile:state().cash == 654 and profile:state().units == 0 and profile:state().language == 1)
    profile:open("settings")
    activate(profile, "Music")
    assert(profile:state().music == 0)
    blockSettings = true
    activate(profile, "Music")
    assert(profile:state().music == 0, "A failed settings write must leave the prior preference active.")
    blockSettings = false
    profile:mainMenu()
    profile:loadSlot(1, false)
    assert(profile:state().cash == 321 and profile:state().music == 0 and profile:state().language == 1)

    local restarted = App.new(adapter, map)
    assert(restarted:state().music == 0 and restarted:state().units == 0)
    restarted:loadSlot(2, false)
    assert(restarted:state().cash == 654 and restarted:state().music == 0 and restarted:state().language == 1)
    assert(not Save.new(adapter, map, 2).state.legacyPreferences,
        "A campaign checkpoint must leave the legacy preference fields empty once shared settings are stored.")
end)

test("speech wraps cleanly at the configured width", function()
    local said = "This sidewalk is private property!"
    local lines = {}
    local display = {
        measure = function(text) return #text*7 end,
        text = function(_, y, text)
            assert(#text*7 <= 166 and y == 3+#lines*13)
            lines[#lines+1] = text
        end,
    }
    assert(HUD.wrap(display, 0, 3, said, 166, 13, 0, "tiny") == 2)
    assert(table.concat(lines, " ") == said)
end)

test("city walls, rooftop clearance and interior obstacles", function()
    local space = Space.new(map)
    local wall = map.buildings[2]
    local startX, startY = wall.x-8, wall.y+25
    local x, y, hit = space:move(startX, startY, 12, 0, 0, 5)
    assert(hit and x == startX and y == startY)
    x, _, hit = space:move(startX, startY, 12, 0, wall.h+2, 5)
    assert(not hit and x == startX+12)
    local room = Space.new(map.interior)
    assert(room:floor(100, 100, 5) == 18)
    assert(room:move(47, 160, -100, 0, 0, 5) == 31)
end)

test("world-relative flight, yaw independence, ceiling and braking", function()
    local a, b = Flight.new(), Flight.new()
    local room = Space.new(map.interior)
    local state, pilot, bus = Save.defaults(map), { x = 270, y = 216 }, Events.new()
    a:launch(pilot, content.drones[1], state)
    b:launch(pilot, content.drones[1], state)
    for _ = 1, 50 do
        a:update(cfg.step, { x = 0, y = -1, z = 1, yaw = 1 }, pilot, room, bus)
        b:update(cfg.step, { x = 0, y = -1, z = 1, yaw = 0 }, pilot, room, bus)
    end
    local spent = 50*cfg.step*(0.70+0.36+0.14)/content.drones[1].battery
    assert(a.active and b.active and math.abs(a.battery-(1-spent)) < 0.00001 and a.battery == b.battery)
    assert(a.y < 140 and a.y == b.y and a.x == b.x and a.yaw ~= b.yaw)
    assert(a.z == map.interior.ceiling)
    for _ = 1, 16 do a:update(cfg.step, idle, pilot, room, bus) end
    assert(a.vx == 0 and a.vy == 0 and a.vz == 0)
    assert(pilot.x == 270 and pilot.y == 216)
end)

test("only an empty flight battery triggers a recovery charge", function()
    local state = Save.defaults(map)
    state.story, state.whoop, state.inside = 4, 1, 1
    state.x, state.y = map.interior.entry[1], map.interior.entry[2]
    local g = game(state)
    g:launch()
    g:update(cfg.step, idle)
    assert(g.drone.active and g.drone.battery > 0.99 and g.drone.battery < 1)
    assert(g.state.cash == cfg.startingCash)
    g.drone.battery = 0.00001
    g:update(cfg.step, idle)
    assert(not g.drone.active and g.state.cash == cfg.startingCash - g:spec().repair)
end)

test("FPV packs vary by airframe and return earlier from farther away", function()
    local specs = import("data.content").drones
    assert(specs[1].battery < specs[2].battery and specs[2].battery < specs[3].battery
        and specs[3].battery < specs[4].battery)
    local pilot, upgrades = { x = 0, y = 0 }, { speed = 0, range = 0, battery = 0, wear = 0 }
    local space = { map = { ceiling = 128 }, floor = function() return 0 end,
        move = function(_, x, y, dx, dy) return x+dx, y+dy end }
    local events = {}
    local bus = { emit = function(_, name, value) events[name] = value or true end }
    local near, far = Flight.new(), Flight.new()
    near:launch(pilot, specs[1], upgrades, 20)
    far:launch(pilot, specs[1], upgrades, 20)
    near.battery, far.battery, far.x = 0.18, 0.18, 280
    near:update(cfg.step, idle, pilot, space, bus)
    assert(not near.returning and near.warning == 1)
    far:update(cfg.step, idle, pilot, space, bus)
    assert(far.returning and far.returnReserve > near.returnReserve and events.battery == 2)
    for _ = 1, 540 do
        if not far.active then break end
        far:update(cfg.step, idle, pilot, space, bus)
    end
    assert(events.land and not events.crash and far.battery > 0)
end)

test("pilot-commanded free-flight return takes a shorter route and clears rail fences", function()
    local pilot, upgrades = { x = 0, y = 0 }, { speed = 0, range = 0, battery = 0, wear = 0 }
    local fence = { x = 49, y = -20, w = 12, d = 40, h = 0, rails = { 27, 42 } }
    local function returnTime(buildings, fast)
        local space = Space.new({ left = -100, right = 400, top = -100, bottom = 100, buildings = buildings })
        local drone, events = Flight.new(), {}
        local bus = { emit = function(_, name) events[name] = true end }
        drone:launch(pilot, content.drones[1], upgrades, 35)
        drone.x, drone.z, drone.vx = 122, 35, 70
        drone.returning, drone.fastReturn = true, fast
        local highest = drone.z
        for step = 1, 240 do
            drone:update(cfg.step, idle, pilot, space, bus)
            highest = math.max(highest, drone.z)
            if not drone.active then
                assert(events.land and not events.impact and math.abs(drone.x) < 12)
                return step*cfg.step, highest
            end
        end
        error("Return did not land within eight seconds")
    end
    local legacy = returnTime({}, false)
    local open, openHeight = returnTime({}, true)
    local fenced, fenceHeight = returnTime({fence}, true)
    assert(open < legacy*0.5 and openHeight < 40)
    assert(fenced < legacy*0.75 and fenceHeight > fence.rails[#fence.rails]+5)
end)

test("camera interpolation and bounded fixed-step catch-up", function()
    local camera = Camera.new(0, 0)
    local target = { x = 100, y = 100, vx = 120, vy = 0, z = 68 }
    camera:follow(target, "drone", false, cfg.step, true)
    assert(camera.x > 0 and camera.x < 100 and camera.zoom < 1)
    local clock, ticks = Clock.new(), 0
    clock:advance(7, { update = function() ticks = ticks+1 end }, idle)
    assert(ticks == cfg.maxSteps and clock.dropped > 0 and clock.debt < cfg.step)
end)

test("alternating checksummed slots, fallback and version migration", function()
    local disk, files = memory()
    assert(Save.new(disk, map).state == nil)
    local save = Save.new(disk, map)
    local state = Save.defaults(map)
    assert(save:write(state))
    state.cash = 71
    assert(save:write(state))
    assert(Save.new(disk, map).state.cash == 71)
    files["gtd-b.sav"] = files["gtd-b.sav"]:sub(1, 29)
    assert(Save.new(disk, map).state.cash == 50)
    local v1 = Save.encode({ cash = 27, story = 4, subs = 6 }, 42, 1)
    local migrated, seq = Save.decode(v1, map)
    assert(seq == 42 and migrated.cash == 27 and migrated.whoop == 1 and migrated.dead == 12)
    local v2 = Save.encode({ cash = 14, story = 4, x = 123, y = 146, inside = 1 }, 43, 2)
    local legacy, legacySeq = Save.decode(v2, map)
    assert(legacySeq == 43 and legacy.cash == 14 and legacy.x == 123 and legacy.y == 146 and legacy.units == 1)
    local previousDoor = map.interior.legacyEntry
    local movedDoor = Save.decode(Save.encode({ story = 5, inside = 1, x = previousDoor[1], y = previousDoor[2] }, 43, 10), map)
    assert(movedDoor.x == map.interior.entry[1] and movedDoor.y == map.interior.entry[2])
    local seen = content.people.bot.introBit | content.people.spider.introBit
    local olderCards = Save.decode(Save.encode({ introduced = seen }, 43, 4), map)
    assert(olderCards.introduced == 0)
    local currentCards = Save.decode(Save.encode({ introduced = seen }, 43), map)
    assert(currentCards.introduced == seen)
    local olderDiscussion = Save.decode(Save.encode({ story = 5, track = 6, parkTalk = 1 }, 43, 6), map)
    assert(olderDiscussion.track == 0 and olderDiscussion.parkTalk == 1)
    assert(olderDiscussion.parkPaid == 0)
    local pendingDiscussion = Save.decode(Save.encode({ story = 5, talkTrack = 6 }, 44, 12), map)
    assert(pendingDiscussion.track == 6 and pendingDiscussion.parkTalk == 0)
    local widerCity = Save.decode(Save.encode({ story = 5, x = 714, y = 596,
        expDone = 2, jobPaid = 1 }, 44, 5), map)
    assert(widerCity.x == map.shop[1] and widerCity.y == map.shop[2])
    assert(widerCity.bikeX == nil and widerCity.bikeY == nil)
    assert(widerCity.expDone == 2 and widerCity.jobPaid == 1 and widerCity.courier == 0)
    files["gtd-b.sav"] = Save.encode(state, 43, 99)
    local older = Save.new(disk, map)
    assert(older.newer and not older:write(state))
end)

test("save authentication migrates once, rejects changes and falls back to the last verified copy", function()
    local Auth = import("engine.save_auth")
    local known = Auth.hmac(string.rep(string.char(11), 20), "Hi There")
    assert(Auth.hex(known) == "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7")
    local disk, files = memory()
    disk.saveEntropy = function() return string.rep("35", 32) end
    local state = Save.defaults(map)
    state.cash = 120
    local legacy = Save.encode(state, 42, 22)
    files["gtd-a.sav"] = legacy
    local save = Save.new(disk, map)
    assert(save.seq == 42 and save.state.cash == 120 and save:write(save.state))
    assert(files["gtd-a.sav"] == legacy and files["gtd-b.sealed"] and files["gtd-high.auth"])

    state.cash = 165
    assert(save:write(state) and Save.new(disk, map).state.cash == 165)
    local newest = files["gtd-a.sealed"]
    state.cash = 9999
    files["gtd-a.sealed"] = string.gsub(newest, "\n[0-9a-f]+\n",
        "\n" .. Auth.hex(Save.encode(state, 44)) .. "\n", 1)
    local recovered = Save.new(disk, map)
    assert(recovered.integrityIssue and not recovered.integrityLocked and recovered.state.cash == 120)
    assert(recovered.seq == 44 and recovered:write(recovered.state) and recovered.seq == 45)
    assert(not Save.new(disk, map).integrityIssue)

    files["gtd-a.sealed"], files["gtd-b.sealed"] = nil, nil
    files["gtd-a.sav"] = Save.encode(state, 99, 22)
    local locked = Save.new(disk, map)
    assert(locked.integrityIssue and locked.integrityLocked and not locked.state and not locked:write(state))
end)

test("sealed saves preserve mounted pilots and job progress across bike position migration", function()
    local disk, files = memory()
    disk.saveEntropy = function() return string.rep("73", 32) end
    local Auth = import("engine.save_auth")
    local key = assert(Auth.newKey(disk))
    local legacy = "P" .. string.char(
        25, 17,                       -- schema and sequence
        151, 1, 61, 11,              -- cash, subs, story
        203, 11, 189, 15, 1,         -- pilot x/y, outside
        151, 12, 129, 14, 3,         -- legacy bike x/y, mounted
        209, 15, 3, 1, 3, 3)         -- time, job, jobPaid, equipped, whoop
    files["gtd-a.sealed"] = assert(Auth.seal(key, "gtd-a.sealed", legacy))
    files["gtd-high.auth"] = assert(Auth.seal(key, "gtd-high.auth", "17"))
    local save = Save.new(disk, map)
    local state = assert(save.state)
    assert(save.seq == 17 and not save.integrityIssue)
    assert(state.pinwheelSeen == 0 and state.pinwheelTalk == 0)
    assert(state.x == 741 and state.y == 990 and state.mounted == 1 and not state.bikeX and not state.bikeY)
    assert(state.cash == 75 and state.subs == 30 and state.job == 1 and state.whoop == 1)
    assert(save:write(state))
    local resumed = assert(Save.new(disk, map).state)
    assert(resumed.mounted == 1 and resumed.job == 1 and not resumed.bikeX and not resumed.bikeY)
end)

test("additive campaign progress survives a sealed upgrade, absent content and a full ID budget", function()
    local disk, files = memory()
    disk.saveEntropy = function() return string.rep("61", 32) end
    local Auth = import("engine.save_auth")
    local Progress = import("engine.content_progress")
    local History = import("gameplay.mission_history")
    local Venues = import("data.venues")
    local key = assert(Auth.newKey(disk))
    assert(not History.valid("fdfefdfF", 29))
    local legacy = "P" .. string.char(29, 17, 8) .. "fdfefdff" .. string.char(101, 1, 11)
    files["gtd-a.sealed"] = assert(Auth.seal(key, "gtd-a.sealed", legacy))
    local save = Save.new(disk, map)
    local state = assert(save.state)
    assert(save.seq == 17 and state.missionHistory == "fd,fe,ff" and state.cash == 50)
    assert(Progress.accept(state, "mission.harbor.next-job"))
    assert(Progress.finish(state, "mission.harbor.old-job"))
    state.missionHistory = state.missionHistory .. ",@harbor.old-job"

    local person = { name = "Test Pilot", introId = "harbor.test-pilot" }
    content.people.test_pilot = person
    local g = Game.new(map, save, silent, state)
    local lines = { { "test_pilot", "Testing the new district." } }
    g:talk(lines)
    assert(g.intro == person)
    g:advanceDialogue()
    assert(not g.intro and Progress.complete(state, "intro.harbor.test-pilot"))
    assert(Venues.acknowledge(state, { progressKey = "venue.harbor-test" }))

    local count = 0
    for i = 1, 100 do
        local id = string.format("mission.oldcity.season_%03d", i)
        if not Progress.finish(state, id) then break end
        count = count+1
    end
    assert(count > 32 and not Progress.accept(state, "mission.extra-room-for-an-entire-new-arc"))
    assert(save:write(state))
    local resumed = assert(Save.new(disk, map).state)
    assert(resumed.cash == 50 and resumed.story == 5)
    assert(Progress.accepted(resumed, "mission.harbor.next-job"))
    assert(Progress.complete(resumed, "mission.harbor.old-job") and History.list(resumed)[1] == 255)
    assert(resumed.missionHistory == "fd,fe,ff,@harbor.old-job")
    assert(Progress.complete(resumed, "venue.harbor-test"))
    assert(Progress.encode(state.contentProgress) == Progress.encode(resumed.contentProgress))
    g = Game.new(map, save, silent, resumed)
    g:talk(lines)
    assert(not g.intro)
    content.people.test_pilot = nil
end)

test("authenticated saves reject transfers between installs, slots and bound Windows devices", function()
    local disk, files = memory()
    disk.saveEntropy = function() return string.rep("80", 32) end
    local state = Save.defaults(map)
    assert(Save.new(disk, map):write(state))
    local copied, destination = memory()
    copied.saveEntropy = function() return string.rep("d7", 32) end
    destination["gtd-a.sealed"] = files["gtd-a.sealed"]
    destination["gtd-high.auth"] = files["gtd-high.auth"]
    local report = Save.new(copied, map)
    assert(report.integrityIssue and report.integrityLocked and not destination["gtd-save.key"])
    files["gtd-2-a.sealed"] = files["gtd-a.sealed"]
    assert(Save.new(disk, map, 2).integrityLocked)

    local machine, bound = memory()
    local digest = string.rep("fb", 32)
    machine.saveEntropy, machine.saveDeviceBinding = disk.saveEntropy, function() return digest end
    assert(Save.new(machine, map):write(state) and Save.new(machine, map).state)
    assert(not string.find(bound["gtd-save.key"], digest, 1, true))
    digest = string.rep("62", 32)
    assert(Save.new(machine, map).integrityLocked)
    digest = nil
    assert(Save.new(machine, map).integrityLocked)
end)

test("Xbox D-pad and sticks navigate menus with repeat and active-device prompts", function()
    local adapter, drawn = {}, {}
    local storage = memory()
    local time, previousDpadY = 0, 0
    for key, value in pairs(app.p) do adapter[key] = value end
    adapter.read, adapter.write = storage.read, storage.write
    adapter.text = function(_, _, value) drawn[#drawn+1] = value end
    adapter.now = function() return time end
    local entry = setmetatable({ host = adapter }, { __index = _G })
    local profile = assert(loadfile(gtd_bundle, "t", entry))()
    local function tick(raw, dt)
        raw = raw or {}
        local device = raw.device or "gamepad"
        local dpadX, dpadY = raw.dpadX or 0, raw.dpadY or 0
        local nav = raw.nav or (dpadY ~= previousDpadY and dpadY or 0)
        previousDpadY = dpadY
        time = time+(dt or cfg.step)
        drawn = {}
        assert(entry.gtd_tick(raw.x or 0, raw.y or 0, 0, 0, device == "keyboard", false,
            raw.action, false, raw.map, raw.back, false, nav, nil, nil, device, "0,0,0,0",
            raw.menuX or dpadX, raw.menuY or dpadY, dpadX, dpadY) == 0)
    end
    local function shows(value)
        return string.find(table.concat(drawn, " "), value, 1, true) ~= nil
    end

    tick()
    tick({ action = true })
    assert(profile.screen == "splash", "The first controller press dismisses the montage.")
    tick()
    tick({ action = true })
    assert(profile.screen == "title" and profile.selected == 1)
    assert(shows("D-pad / either stick") and shows("RT - Select"))
    tick()
    tick({ dpadY = 1 })
    assert(profile.selected == 3, "D-pad Down should stay in the first column of the title.")
    tick({ dpadY = 1 }, 0.30)
    assert(profile.selected == 3)
    tick({ dpadY = 1 }, 0.07)
    assert(profile.selected == 5)
    tick({ dpadY = 1 }, 0.10)
    assert(profile.selected == 5)
    tick({ dpadY = 1 }, 0.07)
    assert(profile.selected == 1, "Holding Down should wrap to the first row of its own column.")
    tick({ dpadX = 1 })
    assert(profile.selected == 2)
    tick({ dpadY = 1 })
    assert(profile.selected == 4)
    tick({ dpadX = -1 })
    assert(profile.selected == 3)
    tick({ dpadY = -1 })
    assert(profile.selected == 1)
    tick({ dpadX = 1 })
    tick({ dpadY = 1, action = true })
    assert(profile.screen == "settings" and profile.selected == 1)
    tick({ dpadY = 1 }, 0.55)
    assert(profile.selected == 1, "A held direction must not carry into the new screen.")
    tick({ dpadY = -1 })
    assert(profile.selected == #profile.options, "A reversed D-pad direction should work without a neutral frame.")
    tick({ dpadX = 1 })
    assert(profile.selected == 1, "D-pad Right should advance through one-column menus.")
    tick({ dpadX = -1 })
    assert(profile.selected == #profile.options, "D-pad Left should move to the previous menu item.")
    tick({ dpadY = 1 })
    assert(profile.selected == 1)
    tick()
    tick({ y = 0.85, menuY = 0.85 })
    assert(profile.selected == 2)
    tick({ y = 0.85, menuY = 0.85 }, 0.36)
    assert(profile.selected == 3 and shows("RT - Select"))
    tick({ device = "keyboard", nav = -1 })
    assert(profile.selected == 2)
    assert(shows("Arrow keys") and shows("E - Select") and not shows("RT - Select"))
    tick({ back = true, dpadX = -1 })
    assert(profile.screen == "title" and shows("D-pad / either stick") and shows("RT - Select"))
    tick({ dpadX = -1 }, 0.5)
    assert(profile.selected == 1)
    tick({ dpadX = 1, action = true })
    assert(profile.screen == "slots" and profile.newSlot)
    tick({ dpadX = 1 }, 0.5)
    assert(profile.selected == 1)
    tick({ dpadY = 1 })
    assert(profile.selected == 2, "D-pad Down should advance through the save slots.")
    tick({ dpadY = -1 })
    assert(profile.selected == 1)
    tick({ dpadX = -1 })
    assert(profile.selected == 3)
    tick({ dpadX = 1 })
    assert(profile.selected == 1)
    tick({ action = true })
    assert(profile.screen == "play" and profile.g.pilotIntro)
    tick()
    assert(profile.g.pilotIntro, "Selecting a slot must leave the opening card up for its own action.")

    local state = Save.defaults(map)
    state.story, state.whoop, state.x, state.y = 5, 1, 400, 990
    profile.bootState = state
    profile:start(false)
    tick({ dpadX = 1, dpadY = -1 }, 0.1)
    assert(profile.g.player.x == 400 and profile.g.player.y == 990)
    tick({ map = true })
    assert(profile.screen == "map" and shows("Zoom in to pan")
        and shows("Left stick L/R / D-pad U/D - Zoom") and shows("View / LT - Close map"))
    tick({ dpadY = 1 })
    assert(profile.mapZoom == 2 and shows("Right stick / D-pad L/R - Pan"))
    tick({ dpadY = 1 }, 0.5)
    assert(profile.mapZoom == 2, "The full map uses an edge for each zoom step.")
    local startX = profile:mapWindow()
    tick({ dpadX = 1 }, 0.1)
    local east = profile:mapWindow()
    assert(east > startX)
    tick({ dpadX = -1 }, 0.1)
    assert(profile:mapWindow() < east)
    tick({ dpadY = -1 })
    assert(profile.mapZoom == 1)
    tick({ action = true })
    assert(profile.screen == "mapPlaces")
    tick({ dpadX = 1 })
    assert(profile.selected == 2)
    tick({ back = true })
    assert(profile.screen == "map")
    tick({ map = true })
    assert(profile.screen == "play")
    tick({ back = true })
    assert(profile.screen == "pause" and shows("LT - Resume") and shows("Y - Launch / auto return"))
    tick({ dpadY = 1, action = true })
    assert(profile.screen == "missions" and profile.missionGroup == "main")
    tick({ dpadX = 1 })
    assert(profile.missionGroup == "side")
    tick({ dpadX = -1 })
    assert(profile.missionGroup == "main")
    tick({ back = true })
    assert(profile.screen == "pause")
    tick({ back = true })
    assert(profile.screen == "play")
end)

test("slot picker keeps three independent campaigns and confirms replacement", function()
    local adapter, disk = {}, {}
    for key, value in pairs(app.p) do adapter[key] = value end
    adapter.read = function(name) return disk[name] end
    adapter.write = function(name, contents) disk[name] = contents; return true end
    disk["gtd-a.sav"] = Save.encode({ story = 5, whoop = 1, cash = 841 }, 9)
    local profile = import("app").new(adapter, map)
    profile:open("title")
    profile:menuEvent({ nav = 1, action = true })
    assert(profile.screen == "slots")
    profile:menuEvent({ nav = 1, action = true })
    assert(profile.saveIndex == 2 and profile.g.state.cash == cfg.startingCash)
    profile.g.state.cash = 211
    profile:open("pause")
    profile:draw()
    host.snapshot("110-neon-pause.png")
    for i, option in ipairs(profile.options) do if option[1] == "Main menu" then profile.selected = i end end
    profile:menuEvent({ action = true })
    assert(profile.screen == "title" and not profile.g)
    profile:menuEvent({ nav = 1, action = true })
    profile:menuEvent({ action = true })
    assert(profile.screen == "confirm" and not profile.g and Save.new(adapter, map, 2).state.cash == 211)
    profile:menuEvent({ nav = 1, action = true })
    assert(profile.saveIndex == 2 and profile.g.state.cash == cfg.startingCash)
    assert(Save.new(adapter, map).state.cash == 841 and not Save.new(adapter, map, 3).state)
    assert(Save.new(adapter, map, 2).state.cash == cfg.startingCash)
end)

test("slot playtime counts gameplay and minigames across sessions", function()
    local disk, files = memory()
    local adapter, drawn = {}, {}
    for key, value in pairs(app.p) do adapter[key] = value end
    adapter.read, adapter.write = disk.read, disk.write
    adapter.saveEntropy = function() return string.rep("35", 32) end
    adapter.text = function(x, y, text, color, size)
        drawn[text] = (drawn[text] or 0)+1
        app.p.text(x, y, text, color, size)
    end
    files["gtd-a.sav"] = Save.encode({ story = 5, cash = 349, subs = 1782 }, 9, 23)
    local second = Save.defaults(map)
    second.playDeciseconds = 37230
    assert(Save.new(adapter, map, 2):write(second))

    local profile = import("app").new(adapter, map)
    profile:open("title")
    profile:frame(idle, 3)
    profile:openSlots(false)
    drawn = {}
    profile:draw()
    assert(drawn["00:00:00"] and drawn["01:02:03"] and drawn["Playtime"] == 2)
    assert(drawn["Empty slot"])
    host.snapshot("107-save-slots-playtime.png")

    profile:loadSlot(1, false)
    profile:frame(idle, 1.25)
    profile:frame({ x = 0, y = 0, z = 0, yaw = 0, pause = true }, 1.25)
    assert(profile.screen == "pause" and Save.new(adapter, map).state.playDeciseconds == 25)
    profile:frame(idle, 4)
    profile:open("charger")
    profile:frame(idle, 1.5)
    profile:open("play")
    profile:frame(idle, 60)
    profile:close()
    assert(Save.new(adapter, map).state.playDeciseconds == 40)

    profile = import("app").new(adapter, map)
    profile:loadSlot(1, false)
    profile:frame(idle, 1.2)
    profile:mainMenu()
    assert(Save.new(adapter, map).state.playDeciseconds == 52)
    assert(Save.new(adapter, map, 2).state.playDeciseconds == 37230)
    profile:loadSlot(1, true)
    assert(Save.new(adapter, map).state.playDeciseconds == 0)
end)

test("complete playable opening through automatic publish and reload", function()
    app.save = Save.new(host, map)
    app.slots[1] = app.save
    app.bootState = Save.defaults(map)
    app:open("splash")
    shot("00-boot-splash")
    app:open("title")
    shot("01-title")
    frame({ action = true })
    assert(app.screen == "slots" and #app.options == 3)
    shot("107-save-slot-picker")
    frame({ action = true })
    assert(app.screen == "play" and not app.g:hasDrone() and app.g.state.subs == 0 and app.g.state.cash == 50)
    assert(app.g.pilotIntro == content.pilotIntro and app.g.state.pilotIntroSeen == 0)
    shot("127-pilot-intro")
    frame({ action = true })
    assert(not app.g.pilotIntro and Save.new(host, map).state.pilotIntroSeen == 1)
    shot("02-downtown", 24)
    app.g.ambientTimer = 6.1
    app.g.bubble = { actor = assert(app.g.population:nearby(app.g.player.x, app.g.player.y, 130, 2)),
        text = "This sidewalk is private property!" }
    shot("10-wrapped-street-dialogue")
    travel(map.dumpster[1], map.spawn[2])
    travel(map.dumpster[1], map.dumpster[2]+24)
    frame({ action = true })
    frame({ action = true })
    assert(app.g.intro == content.people.bot and app.g.dialogue.line == 2)
    shot("16-bot-intro")
    frame({ tapX = 40, tapY = 283 })
    assert(app.g.intro == content.people.bot)
    frame({ action = true })
    assert(not app.g.intro and app.g.dialogue.line == 2)
    frame({ action = true })
    assert(app.g.dialogue.lines[app.g.dialogue.line][1] == "spider")
    assert(app.g.intro == content.people.spider)
    assert(app.g.intro.quote == "Streaming live from the heart of LiPo City.")
    shot("03-spider-streamer-intro")
    frame({ back = true })
    assert(app.g.intro == content.people.spider, "Spider should hold his own intro until confirmation")
    for _ = 1, 3 do frame({ action = true }) end
    local opening = app.g.dialogue
    assert(opening.lines[opening.line].action == "SUBSCRIBE" and app.g.state.story == 1)
    frame({ back = true })
    assert(opening.lines[opening.line].action == "SUBSCRIBE" and app.g.state.story == 1)
    shot("bot-subscribe")
    frame({ action = true })
    assert(app.g.dialogue == opening and opening.line == opening.lines.resumeAt and app.g.state.story == 2)
    assert(Save.new(app.p, map, app.saveIndex).state.story == 2, "Save the subscription before the shop referral")
    dialogue()
    assert(app.g.state.story == 3 and app.g.state.subs == 0)
    assert(app:shortcutLesson().key == "map")
    frame({ map = true })
    assert(app.screen == "map" and app.g.route and app.g.state.shortcutLessons == 1)
    frame({ back = true })
    travel(map.dumpster[1], map.spawn[2])
    -- Cross the traffic lane before summoning the bike on the open sidewalk.
    travel(map.spawn[1]+53, map.spawn[2]+43)
    travel(map.spawn[1]+160, map.spawn[2]+43)
    travel(map.spawn[1]+160, map.spawn[2])
    frame({ action = true })
    assert(app.g.mounted and not app.g.bike)
    assert(app.g.vehicleCard and app.g.vehicleCard.id == "ebike")
    frame({ action = true })
    assert(app.g.bikeTrialRemaining and app.g.state.bikeLesson == 0)
    app:loadSlot(app.saveIndex, false)
    assert(app.g.mounted and app.g.vehicleCard and app.g.vehicleCard.id == "ebike")
    frame({ action = true })
    local approach = assert(app.g.rideApproach or (app.g.route and app.g.route[#app.g.route]))
    travel(approach.x, approach.y)
    frame({ action = true })
    travel(map.shop[1], map.shop[2])
    assert(not app.g.inside and not app.g.mounted and app.g:primaryAction() == "shop")
    frame({ action = true })
    assert(app.g.inside and not app.g.mounted and app.g.state.vehicleSeen & vehicles.ebike.bit ~= 0)
    assert(app.g.venueCard and app.g.venueCard[1] == "jb")
    shot("venue-jb-shop")
    frame({ action = true })
    shot("18-jb-course-entry")
    assert(app.g:interaction() == "out")
    local tx, ty = app.g:target()
    assert(tx == map.interior.talk[1] and ty == map.interior.talk[2]
        and mathx.distance2(tx, ty, map.interior.jb[1], map.interior.jb[2]) < 45^2)
    travel(264, 133)
    travel(tx, ty)
    assert(app.g:interaction() == "jb")
    shot("130-jb-visitor-pad")
    frame({ action = true })
    assert(app.g.intro == content.people.jb)
    shot("17-jb-intro")
    dialogue()
    local g = app.g
    assert(g.state.story == 3 and g.state.jbDemo == 1 and not g:hasDrone())
    assert(g:mission().signal == "loanerLaunch" and g:mission().title == "JB's Bench Test")
    frame({ action = true })
    assert(g.drone.active and g.drone.spec.name == "Low Expectations", "Primary action should launch a ready loaner.")
    assert(g.vehicleCard and g.vehicleCard.id == "expectations")
    shot("83-first-loaner-card")
    frame({ action = true })
    assert(not g.vehicleCard and not g.drone.returning)
    assert(app:controlMode() == "drone" and g.state.controlCardsSeen == 0)
    local x, y, elapsed = g.drone.x, g.drone.y, g.elapsed
    frame({ x = 0.8, y = 0.7 })
    shot("151-drone-control-card")
    frame({ action = true, x = 0.8, y = 0.7 })
    assert(not app:controlMode() and not g.drone.returning
        and g.drone.x == x and g.drone.y == y and g.elapsed == elapsed)
    assert(Save.new(host, map).state.controlCardsSeen == 1)
    frame({ action = true })
    assert(g.drone.returning, "Primary action should return an active loaner.")
    for _ = 1, 240 do
        if not g.drone.active then break end
        frame()
    end
    assert(not g.drone.active and g.state.jbDemo == 1, "Returning without steering must leave the first loaner available.")

    frame({ launch = true })
    for _ = 1, 12 do frame({ x = 0.72 }) end
    assert(g.drone.x > g.player.x and g.drone.y < g.player.y and g:mission().signal == "loanerReturn")
    shot("20-jb-drifting-loaner")
    frame({ launch = true })
    for _ = 1, 300 do
        if not g.drone.active then break end
        frame()
    end
    assert(g.dialogue and g.state.jbDemo == 2 and not g.drone.active)
    dialogue()
    assert(g.state.blunteSeen == 0, "The second audition should leave Chuggy-FPV's intro for his own bench.")
    assert(Save.new(host, map).state.jbDemo == 3, "The second trial should survive a save and reload.")

    frame({ launch = true })
    assert(g.drone.active and g.drone.spec.name == "Bench Special")
    assert(g.vehicleCard and g.vehicleCard.id == "bench")
    frame({ action = true })
    for _ = 1, 12 do frame({ x = 0.72 }) end
    assert(g:mission().signal == "loanerFault")
    local warningAt = g.elapsed
    for _ = 1, 30 do frame() end
    assert(g:mission().signal == "loanerFault" and g.drone.active and not g.jbDemo.burst)
    local warningX = g.drone.x
    for _ = 1, 8 do frame({ x = -0.72 }) end
    assert(g.drone.active and g.drone.x < warningX, "The Bench Special should steer during its warning.")
    for _ = 1, 70 do
        if g.jbDemo.burst then break end
        frame()
    end
    assert(g.jbDemo.burst and not g.drone.active and g.state.jbDemo == 4)
    assert(g.elapsed-warningAt >= 1.4 and g.elapsed-warningAt <= 1.6)
    assert(g.state.cash == 50 and g.state.clips == 0 and not g:hasDrone())
    local previousFx = g.state.fx
    local function burstDraws(fx)
        g.state.fx = fx
        local before = app.p.drawCount()
        app.renderer:benchBurst(g)
        return app.p.drawCount()-before
    end
    local fullDraws, reducedDraws = burstDraws(1), burstDraws(0)
    g.state.fx = previousFx
    assert(fullDraws <= 28 and reducedDraws <= 14 and fullDraws > reducedDraws)
    shot("21-jb-bench-special", 5)
    for _ = 1, 55 do
        if g.dialogue then break end
        frame()
    end
    assert(g.dialogue and g.dialogue.lines == content.dialogue.shopBeforeReveal)
    app:open("missions", "main")
    assert(app.options[1][1] == "JB's Bench Test" and app.options[1][4]() and app.options[2][1] == "Where's Bot?")
    app:open("play")
    local resumed = game(assert(Save.new(host, map).state))
    resumed:action()
    assert(resumed.dialogue and resumed.dialogue.lines == content.dialogue.shopBeforeReveal)
    dialogue()
    assert(g.jbDemo.reveal and not g.dialogue and not g:hasDrone())
    local pilotX, pilotY = g.player.x, g.player.y
    frame({ action = true, x = 1 })
    frame({ launch = true })
    assert(g.jbDemo.reveal and not g.drone.active and g.player.x == pilotX and g.player.y == pilotY)
    shot("04-jbs-shop", 56)
    for _ = 1, 65 do
        if g.jbDemo.reveal.gasp then break end
        frame()
    end
    assert(g.jbDemo.reveal.gasp and not g.jbDemo.reveal.title)
    shot("30-jb-gasp", 1)
    for _ = 1, 50 do
        if g.jbDemo.reveal.title then break end
        frame()
    end
    assert(g.jbDemo.reveal.title == "The Drone Chooses the Pilot")
    for _ = 1, 150 do
        if g.dialogue then break end
        frame()
    end
    assert(g.dialogue and not g.jbDemo.reveal and not g:hasDrone())
    assert(g.dialogue.lines[g.dialogue.line][2] == "I've fixed a lot of these. I've never had one do that.")
    assert(g.dialogue.lines[3][2]:find("BetaWing diff file", 1, true))
    dialogue()
    assert(g.state.story == 4 and g:hasDrone() and g.state.cash == 50)
    assert(g.vehicleCard and g.vehicleCard.id == "whoop")
    shot("84-tiny-whoop-card")
    frame({ action = true })
    assert(app:shortcutLesson().key == "backpack")
    frame({ backpack = true })
    assert(app.screen == "garage" and g.state.shortcutLessons == 3)
    frame({ back = true })
    local savedX, savedY = g.player.x, g.player.y
    g.player.x, g.player.y = 169, 240
    assert(g:primaryAction() ~= "garage", "The old workshop carpet never intercepts the action button.")
    g.player.x, g.player.y = savedX, savedY
    assert(select(2, g:primaryAction()) == "Launch Tiny Whoop")
    shot("11-jb-launch-prompt")
    frame({ action = true })
    local px, py = g.player.x, g.player.y
    assert(g.drone.active and g.drone.assistHeight and g:mission().gate == 1)
    for _ = 1, 32 do frame({ z = -1, yaw = 1, springless = true }) end
    assert(g.drone.z >= 24 and g.drone.z <= 42 and g.drone.yawRate == 0)
    shot("05-first-flight")
    for i, gate in ipairs(map.interior.gates) do
        travel(gate[1]+gate[8]*12, gate[2]+gate[9]*12)
        assert(g.missions.tutorial == i+2 and not g.drone.linkWarned)
        if i == 2 then shot("38-jb-back-bay") end
    end
    frame({ launch = true })
    for _ = 1, 480 do
        if not g.drone.active then break end
        frame()
    end
    assert(not g.drone.active and g.drone.battery == 1 and g.state.story == 5)
    assert(g.state.track == definitions.parkIndex and g.state.mallBrief == 0,
        "First landing should point to the FPV debate without starting a briefing.")
    assert(g.player.x == px and g.player.y == py)
    local firstSubs = g.state.subs
    assert(firstSubs > 0 and g.state.clips == 1 and g.reward.data.radness > 45)
    assert(g.state.story == 5 and g.state.subs == firstSubs and g.drone.battery == 1)
    shot("06-first-upload", 28)
    g:objective("lessonLanded")
    assert(g.state.subs == firstSubs and g.state.clips == 1)
    local copy = Save.new(host, map).state
    assert(copy.story == 5 and copy.subs == firstSubs and copy.inside == 1 and copy.whoop == 1 and copy.introduced == 7)
    assert(g:resultPending())
    local frozen = g.elapsed
    for _ = 1, 40 do frame({ x = 1 }) end
    assert(g.elapsed == frozen and g.player.x == px)
    frame({ action = true })
    assert(not g:resultPending())
    assert(app:shortcutLesson().key == "missions")
    frame({ missions = true })
    assert(app.screen == "missions" and app.missionGroup == "main" and g.state.shortcutLessons == 7)
    frame({ back = true })
    frame({ map = true })
    shot("07-downtown-map")
    frame({ action = true })
    assert(app.screen == "mapPlaces")
    local shopOption
    for i, option in ipairs(app.options) do
        assert(option[1] ~= "Parked e-bike")
        if option[1] == definitions.places.megaMall then shopOption = i end
    end
    app.selected = assert(shopOption)
    frame({ action = true })
    frame({ back = true })
    assert(app.screen == "play" and g.waypoint[1] == map.megaMall[1] and g.waypoint[2] == map.megaMall[2])
    app:open("garage")
    shot("08-garage")
    frame({ back = true })
    assert(app.screen == "play")
    app:open("settings")
    frame({ action = true })
    frame({ nav = 1, action = true })
    frame({ nav = 1, action = true })
    assert(g.state.language == 1 and g.state.units == 0 and app.p.tr("Units") == "Unidades")
    shot("19-spanish-and-metric-settings")
    frame({ action = true })
    frame({ nav = -1, action = true })
    frame({ action = true })
    assert(g.state.language == 0 and g.state.units == 1)
    app:open("play")
end)

test("controls replay is optional and the first RC car acknowledgement pauses and saves independently", function()
    local profile = import("app").new(app.p, map)
    local disk = memory()
    local state = Save.defaults(map)
    state.story, state.rcBrief, state.vehicleSeen = 5, 1, import("data.vehicles").mask
    state.x, state.y = map.rcCar[1], map.rcCar[2]
    profile.save, profile.bootState = Save.new(disk, map), state
    profile:open("title")
    profile.options[3][2]()
    assert(profile.screen == "controls" and profile.options[1][1] == "Drone controls")
    profile.options[1][2]()
    assert(profile.controlPreview == "drone")
    profile:frame({ action = true, x = 0, y = 0, z = 0, yaw = 0 }, cfg.step)
    assert(profile.screen == "controls" and not profile.controlPreview and state.controlCardsSeen == 0)

    profile:start(false)
    local g = profile.g
    profile:frame({ action = true, device = "gamepad", x = 0, y = 0, z = 0.95, yaw = 0 }, cfg.step)
    assert(profile:controlMode() == "car" and g.rc.run and not g.rc.run.throttleReady)
    host.snapshot("152-rc-car-control-card.png")
    profile:frame({ action = true, device = "gamepad", x = 0.8, y = 0, z = 0.95, yaw = 0 }, cfg.step)
    assert(g.rc.run and g.rc.run.time == 0 and not g.rc.run.throttleReady)
    assert(not profile:controlMode() and Save.new(disk, map).state.controlCardsSeen == 2)
    profile:frame({ device = "gamepad", x = 0, y = 0, z = 0.95, yaw = 0 }, cfg.step)
    assert(not g.rc.run.throttleReady)
    profile:frame({ device = "gamepad", x = 0, y = 0, z = -0.5, yaw = 0 }, cfg.step)
    local vehicle = g.rc.run.vehicle
    assert(g.rc.run.throttleReady and vehicle.throttle == 0 and vehicle.braking)
    profile:frame({ device = "gamepad", x = 0.8, y = 0, z = 0.56, yaw = 0 }, cfg.step)
    assert(math.abs(vehicle.throttle-0.5) < 0.00001 and vehicle.speed > 0)
    profile:frame({ action = true, device = "gamepad", x = 0, y = 0, z = 0, yaw = 0 }, cfg.step)
    assert(not g.rc.run)
end)

test("Chuggy-FPV works the same separate shop bench throughout the story", function()
    local room = map.interior
    local x, y = table.unpack(room.blunte)
    local function worker(g)
        for _, entry in ipairs(app.renderer:actors(g)) do
            if entry.actor.contact == "blunte" then return entry.actor end
        end
    end
    for story = 3, 5 do
        local state = Save.defaults(map)
        state.story, state.inside, state.x, state.y = story, 1, x, y+14
        local g = game(state)
        local expectedTalk = story >= 4 and content.dialogue.blunteAfter or content.dialogue.blunteBench
        assert(g.room == room and g:characterCue() == "blunte")
        local action, prompt = g:primaryAction()
        assert(action == "blunte" and prompt == "Talk to Chuggy-FPV")
        local idleActor = assert(worker(g))
        assert(idleActor.soldering and idleActor.facing == "n")
        local route = assert(Route.find(room, room.entry[1], room.entry[2], state.x, state.y, 6, true))
        assert(route[#route].x == state.x and route[#route].y == state.y)
        g:action()
        assert(g.intro == content.people.blunte and g.intro.name == "Chuggy-FPV")
        assert(g.dialogue.optional and g.dialogue.lines == expectedTalk)
        local chattingActor = assert(worker(g))
        assert(not chattingActor.soldering and chattingActor.facing == "s")
        g:action()
        while g.dialogue do g:action() end
        local restored = assert(Save.new(g.save.io, map).state)
        assert(restored.blunteSeen == 1 and restored.story == story and restored.introduced == 0)
        g = game(restored)
        g:action()
        assert(g.dialogue and g.dialogue.lines == expectedTalk and not g.intro and g.state.cash == cfg.startingCash)
    end
    local prior = assert(Save.decode(Save.encode({ inside = 1, story = 5 }, 1, 25), map))
    assert(prior.blunteSeen == 0)
    for _, line in ipairs(content.dialogue.blunteBench) do
        assert(not line[2]:find("Trust the meter", 1, true) and not line[2]:find("Blame the gremlins later", 1, true))
    end
end)

test("Chase and Mika are introduced together and Chase always mentions her", function()
    local state = Save.defaults(map)
    state.story, state.whoop = 5, 1
    state.introduced = content.people.spider.introBit
    state.x, state.y = map.chase[1], map.chase[2]
    local g = game(state)
    assert(g:characterCue() == "chase" and g:missionContact() == nil)
    assert(g.missions:setTrack(1) and g:missionContact() == "chase")
    g:action()
    assert(g.intro == content.people.chase)
    g:action()
    g:action()
    assert(g.intro == content.people.mika)
    while g.dialogue do g:action() end
    assert(state.job == 1 and state.introduced == (8 | 4096 | content.people.spider.introBit))
    for _, key in ipairs({ "chase", "chaseWaiting", "chaseDelivered", "chaseAfter", "courier" }) do
        for _, line in ipairs(content.dialogue[key]) do
            assert(line[1] ~= "chase" or string.find(line[2], "Mika", 1, true))
        end
    end
end)

test("Cable handoff accounts for whether the pilot has met the park group", function()
    for _, parkTalk in ipairs({ 0, 1 }) do
        local state = Save.defaults(map)
        state.story, state.whoop, state.job, state.parkTalk = 5, 1, 2, parkTalk
        state.x, state.y = table.unpack(map.chase)
        local g = game(state)
        assert(g:primaryAction() == "delivered")
        g:action()
        local expected = parkTalk == 1 and content.dialogue.chaseDeliveredAfterPark or content.dialogue.chaseDelivered
        assert(g.dialogue.lines == expected and g:chasePlace() == "chase")
        while g.dialogue do g:action() end
        assert(g:chasePlace() == (parkTalk == 1 and "cncBros" or "chase"))
    end
end)

test("job progression, duplicate payout prevention and shop transactions", function()
    local state = Save.defaults(map)
    state.story, state.whoop = 5, 1
    local g = game(state)
    g:objective("jobAccepted")
    g:objective("delivered")
    assert(state.job == 1 and state.cash == 50)
    g:objective("cable")
    g:objective("delivered")
    g:objective("delivered")
    g:objective("jobAccepted")
    assert(state.jobPaid == 1 and state.job == 0 and state.cash == 150 and state.subs == 1)
    g:transition(true)
    assert(g:garage(2) == "You need $750.")
    state.cash = 900
    local write = g.save.io.write
    g.save.io.write = function() return false end
    assert(g:garage(2) == "SAVE WRITE FAILED" and state.cash == 900 and state.cine == 0
        and state.equipped == 1 and not g.vehicleCard)
    g.save.io.write = write
    assert(g:garage(2) == "Cinewhoop equipped.")
    assert(g:garage(2) == "Cinewhoop equipped.")
    assert(state.cash == 150 and state.cine == 1)
    assert(g:service(1) == "Battery installed." and state.cash == 105 and state.battery == 1)
    assert(g:changePaint() == "Orange paint applied." and state.cineColor == 1 and state.whoopColor == 0)
end)

test("shop estimates match endurance, top speed, link range and paid wear repair", function()
    local state = Save.defaults(map)
    state.story, state.whoop, state.cine, state.equipped = 5, 1, 1, 2
    state.cash, state.wear = 300, 40
    local g = game(state)
    g:transition(true)
    assert(g:servicePrice(1) == 45 and g:servicePrice(2) == 55 and g:servicePrice(3) == 55)
    assert(g:servicePrice(0) == 12 and g:service(1) == "Battery installed.")
    assert(g:service(2) == "Motors installed." and g:service(3) == "VTX installed.")
    local flight = Flight.new()
    local spec = g:spec()
    flight:launch(g.player, spec, state, 36)
    assert(flight.endurance == spec.battery+22 and flight.speed == spec.speed+14 and flight.range == spec.range+50)
    assert(flight.wear == 40 and g:servicePrice(1) == 90)
    assert(g:service(0) == "Drone repaired." and state.wear == 0 and state.cash == 133)
    flight:launch(g.player, spec, state, 36)
    assert(flight.wear == 0 and flight.endurance == spec.battery+22 and g:servicePrice(0) == nil)
end)

test("signal recovery, battery warnings, crash fees and story recovery", function()
    local state = Save.defaults(map)
    state.story, state.whoop = 5, 1
    local g = game(state)
    g:launch()
    assert(g.drone.range == 420 and g.drone.endurance == 52 and g.drone.signal == 1)
    g.drone.x = g.player.x+g.drone.range*0.61
    g:update(cfg.step, idle)
    assert(not g.drone.returning and math.abs(g.drone.signal-0.39) < 0.001)
    assert(g.notice.text == "Weak flight signal. Fly back toward your pilot.")
    g.notice = nil
    g.drone.x = g.player.x
    g:update(cfg.step, idle)
    g.drone.x = g.player.x+g.drone.range*0.61
    g:update(cfg.step, idle)
    assert(not g.notice, "Drifting back past the warning threshold should not repeat the cue.")
    g.drone.x = g.player.x+g.drone.range
    g:update(cfg.step, idle)
    assert(g.drone.returning and g.notice.text == "Flight signal lost. Auto-return engaged.")
    g.drone.battery = math.max(0.18, g.drone.returnReserve+0.03)
    g:update(cfg.step, idle)
    assert(g.drone.warning == 1)
    g.drone.battery = 0.000001
    g:update(cfg.step, idle)
    assert(not g.drone.active and g.state.cash == 38 and g.stream and g.drone.battery == 1)
    assert(g.player.x == map.spawn[1])
end)

test("day transition and paused clock", function()
    local g = game()
    g.time = 1439.95
    for _ = 1, 3 do g:update(cfg.step, idle) end
    assert(g.time < 1)
    local time = g.time
    g:talk(content.dialogue.dumpster)
    g:update(cfg.step, idle)
    assert(g.time == time)
end)

test("desktop renderer and extended session", function()
    local scenes = import("ui.benchmarks").scenes
    local samples = {}
    for index, scene in ipairs(scenes) do
        app.benchmark = scene
        app:benchStart()
        local sequence = app.save.seq
        assert(app.benchGame:checkpoint() and app.save.seq == sequence, "A benchmark must never overwrite a play slot")
        for _ = 1, 20 do frame() end
        local maxCalls = 0
        for i = 1, 180 do
            local start = host.now()
            frame()
            samples[i] = (host.now()-start)*1000
            maxCalls = math.max(maxCalls, app.stats.draws)
        end
        table.sort(samples)
        assert(app.benchSample.frames == 200 and app.benchSample.duration > 0)
        print(string.format("BENCH %-22s p50 %5.2f ms p95 %5.2f ms, %3d draws max",
            scene.name, samples[90], samples[171], maxCalls))
        if scene.night then shot("09-downtown-at-night") end
    end
    app:open("play")
    app.g:transition(false)
    for _ = 1, 180 do frame() end
    local player = app.g.player
    local x, y = player.x, player.y
    local function walkSoak()
        for i = 1, 7200 do
            local dir = math.floor(i/105)%4
            frame({ x = dir == 0 and 1 or dir == 2 and -1 or 0,
                y = dir == 1 and -1 or dir == 3 and 1 or 0 })
        end
    end
    -- Fill the viewport and Lua string pools along the measured route before sampling retention.
    walkSoak()
    player.x, player.y, player.vx, player.vy = x, y, 0, 0
    app.g.camera = Camera.new(x, y)
    collectgarbage("collect")
    local before = collectgarbage("count")
    walkSoak()
    collectgarbage("collect")
    local after = collectgarbage("count")
    assert(after-before < 45, string.format("Lua heap grew by %.1f KB", after-before))
    print(string.format("SOAK 7200 frames / 240 simulated seconds, Lua heap %.1f -> %.1f KB after collection", before, after))
end)

print(string.format("%d deterministic test groups passed", total))
