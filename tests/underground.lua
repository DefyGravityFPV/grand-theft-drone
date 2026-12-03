local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
local defs = import("data.missions")
local mall = import("data.mall")
local cfg = import("config")
local clamp = import("engine.mathx").clamp
local Route = import("world.route")
local idle = { x = 0, y = 0, z = 0, yaw = 0 }

local block = { x = 60, y = 46, w = 40, d = 77, h = 25 }
local room = { left = 0, right = 180, top = 0, bottom = 180, buildings = { block } }
local detour = assert(Route.find(room, 30, 80, 145, 80, 6))
assert(#detour >= 4 and detour[#detour].x == 145, "An indoor route must find the aisle around the wall.")
local approach = assert(Route.find(room, 54, 80, 70, 80, 6))
assert(approach[#approach].x < block.x, "A blocked waypoint needs a reachable approach even when touching a wall.")
local walk = assert(Route.find(room, 30, 34, 145, 80, 6, true))
assert(#walk == 3 and walk[2].x == 145 and walk[2].y == 34, "Walking uses a clear right-angle approach.")

local files = {
    ["gtd-b.sav"] = Save.encode({ story = 5, x = 714, y = 596, cash = 42, subs = 31, clips = 2, parkTalk = 1 }, 19, 3),
}
local storage = {
    read = function(name) return files[name] end,
    write = function(name, body) files[name] = body; return true end,
}
local save = Save.new(storage, map)
local g = Game.new(map, save, app.p, assert(save.state))
app.g = g

local function at(point)
    g.player.x, g.player.y = point[1], point[2]
    g.player.vx, g.player.vy = 0, 0
    g.camera = import("engine.camera").new(point[1], point[2], g.room)
end

local function talk()
    for _ = 1, 20 do
        if not g.dialogue then return end
        g:action()
    end
    error("Dialogue failed to finish")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

do
    local finishedPark = g
    local state = Save.defaults(map)
    state.story, state.whoop = 5, 1
    state.x, state.y = table.unpack(map.megaMall)
    g = Game.new(map, Save.new(storage, map, 2), app.p, state)
    local parkRequirement = import("data.mall").parkRequirement
    local objective, status, requirement = g.missions:branch(defs.mallTracks[1])
    assert(not objective and status == "LOCKED" and requirement == parkRequirement)
    assert(not g.missions:setTrack(defs.mallTracks[1]))
    assert(g:primaryAction() == "mall")
    g:action()
    assert(g.room == map.mallInterior, "Red Tag still permits shopping before the park visit.")
    at(g.room.vega)
    assert(g:primaryAction() == "vega")
    g:action()
    assert(g.dialogue.lines[1][2] == parkRequirement)
    talk()
    assert(state.mallBrief == 0)
    at(g.room.pad)
    g:launch()
    assert(not g.drone.active and not g.mall.run and g.notice.text == parkRequirement)

    state.parkTalk = 1
    g:launch()
    assert(not g.drone.active and not g.mall.run and state.mallBrief == 0
        and g.notice.text == "Talk to Vega before launching.")
    at(g.room.vega)
    g:action()
    talk()
    at(g.room.pad)
    g:launch()
    assert(g.drone.active and g.mall.run and state.mallBrief == 1, "Red Tag needs only the park visit and Vega's briefing.")

    local legacy = Save.encode({ story = 5, inside = 2, mallBrief = 1,
        x = g.room.pad[1], y = g.room.pad[2] }, 3, 29)
    g = Game.new(map, Save.new(storage, map, 3), app.p, assert(Save.decode(legacy, map)))
    g:launch()
    assert(g.drone.active and g.mall.run and g.state.parkTalk == 0,
        "An older already-accepted race still launches.")
    g = finishedPark
    print("PASS Red Tag walk-up briefing and launch honor the park gate, with old briefings preserved")
end

local gateShots = {}
local function gateShot(side, gate)
    if gateShots[side] then return end
    local p, renderer = app.p, app.renderer
    local camera = g.camera
    local cameraX, cameraY = camera.x, camera.y
    local offset = 27000/camera.scale
    camera.x, camera.y = gate[1]+(side == "left" and offset or -offset), gate[2]
    local drawText, drawLine = p.text, p.line
    local drawBuilding, drawDrone = renderer.building, renderer.drone
    local hints, arrowLines, drawCount, lastBuilding, drone = 0, 0, 0, 0, 0
    p.text = function(x, y, label, ...)
        if label:sub(1, 11) == "Fly through" then
            assert(label == "Fly through the next gate" and x < 30 and y > 253,
                "The checkpoint direction belongs in the fixed lower-left hint.")
            hints = hints+1
        end
        return drawText(x, y, label, ...)
    end
    p.line = function(x, y, u, v, color)
        if color == 0xffa994 then
            local left = side == "left" and x < 28 and u < x
            local right = side == "right" and x > 452 and u > x
            if left or right then arrowLines = arrowLines+1 end
        end
        return drawLine(x, y, u, v, color)
    end
    renderer.building = function(self, ...)
        drawCount = drawCount+1
        lastBuilding = drawCount
        return drawBuilding(self, ...)
    end
    renderer.drone = function(self, ...)
        drawCount = drawCount+1
        drone = drawCount
        return drawDrone(self, ...)
    end
    shot("red-tag-gate-guide-" .. side)
    camera.x, camera.y = cameraX, cameraY
    p.text, p.line = drawText, drawLine
    renderer.building, renderer.drone = drawBuilding, drawDrone
    assert(hints == 1 and arrowLines == 2, "Red Tag needs one fixed hint and an edge chevron pointing " .. side)
    assert(lastBuilding > 0 and drone > lastBuilding, "The controlled drone must draw in front of scenery.")

    if not next(gateShots) then
        local bitmap, fill, ductCenters = p.bitmap, p.fill, 0
        p.bitmap = function() return false end
        p.fill = function(x, y, w, h, color)
            if color == 0x344453 then ductCenters = ductCenters+1 end
            return fill(x, y, w, h, color)
        end
        renderer:drone(g)
        p.bitmap, p.fill = bitmap, fill
        assert(ductCenters == 4, "The Tiny Whoop fallback needs four visible ducts.")
    end
    gateShots[side] = true
end

local function land()
    g:returnDrone()
    for _ = 1, 300 do
        if not g.drone.active then return end
        g:update(cfg.step, idle)
    end
    error("Drone did not return and land")
end

local function flyCourse(gates, laps)
    g:launch()
    assert(g.drone.active and g.drone.assistHeight)
    if app:controlMode() then app:playEvent({ action = true }) end
    local run = g.mall.run
    local spec = g:spec()
    assert(g.drone.endurance == spec.battery+g.state.battery*import("gameplay.loadout").bonus(spec, "battery"),
        "Track launches must respect the selected frame's installed Battery level.")
    assert(run.laps == (gates == g.room.gates and 2 or 3) and gates.closed)
    local guide = import("gameplay.course").guideFor(g, gates, 1)
    assert(math.abs(guide[1].x-g.player.x) < 2 and math.abs(guide[1].y-g.player.y) < 2,
        "The first leg should lead from the launch pad. Later laps guide from the previous finish.")
    for lap = 1, laps or run.laps do
        for i, gate in ipairs(gates) do
            if lap == 1 and gates == g.room.gates and i < #gates then
                local dx, dy = gate[1]-g.drone.x, gate[2]-g.drone.y
                if math.abs(dx) > math.max(80, 2*math.abs(dy)) and math.abs(dx) < 430 then
                    gateShot(dx < 0 and "left" or "right", gate)
                end
            end
            local tx, ty = gate[1]+gate[8]*12, gate[2]+gate[9]*12
            for _ = 1, 240 do
                if run.lap > lap or run.gate > i then break end
                local d = g.drone
                local dx, dy = tx-d.x, ty-d.y
                local distance = math.max(44, math.sqrt(dx*dx+dy*dy))
                g:update(cfg.step, { x = dx/distance, y = dy/distance })
            end
            assert(run.lap > lap or run.gate > i, "Red Tag L" .. lap .. " checkpoint " .. i .. " could not be flown")
            assert(not g.drone.linkWarned and not g.drone.returning, "The Red Tag line needs flight-link headroom.")
            if lap == 1 and gates == g.room.gates and i == 4 then shot("34-red-tag-aisles") end
            if lap == 1 and gates == g.room.foodGates and i == 9 and g.state.mallWins == 1 then shot("37-red-tag-checkout") end
        end
        assert((run.finished == true) == (lap == run.laps), "The run cleared before the full lap count.")
    end
    if gates == g.room.gates then assert(gateShots.left and gateShots.right) end
    if run.finished then
        print(string.format("PACK %d laps in %.1fs, %d%% remaining before landing",
            run.laps, run.time, math.floor(100*g.drone.battery)))
    end
    land()
end

assert(g.state.track == 0 and g.state.cash == 42 and g.state.clips == 2)
assert(g.missions:branch(1) == defs.job.contact and g.missions:branch(2) == defs.backpack.contact)
assert(g.missions:branch(3) and not g.missions:branch(5) and not g.missions:branch(4))
app:open("play")
app:open("pause")
assert(#app.options == 10 and app.options[3][1] == "Missions" and app.options[7][1] == "About"
    and app.options[10][1] == "Exit")
app:menuEvent({ nav = 2, action = true })
assert(app.screen == "missions" and app.missionGroup == "main")
assert(app.options[app.selected].branchIndex == 3 and app.options[app.selected][1] == "Guerilla Whooping at Red Tag")
app:menuEvent({ action = true })
assert(g.state.track == 3 and app.options[app.selected][3]() == "TRACKING")
local x, y = g:target()
assert(x == map.megaMall[1] and y == map.megaMall[2])
assert(defs.places.megaMall == "Red Tag Superstore" and select(4, g:destination()) == "Red Tag Superstore")
shot("20-branching-missions")
app:menuEvent({ action = true })
assert(g.state.track == 0 and g:target() == nil)
app:open("missions")
local startRow = app.selected
app:menuEvent({ y = 0, nav = 0 }, 0.03)
app:menuEvent({ y = 1, nav = 0 }, 0.03)
assert(app.selected == startRow+1, "Right stick must scroll the board even if the host reports zero wheel steps")
app:menuEvent({ y = 1, nav = 0 }, 0.03)
assert(app.selected == startRow+1, "Held stick should wait before repeating")
for _, option in ipairs(app.options) do
    assert(option[1] ~= "Reddit Park /r/fpv" and option[1] ~= "Patch Alley")
end
app:open("missions", "history")
local debateListed = false
for _, option in ipairs(app.options) do
    if option[1] == "Discover Reddit Park" then debateListed = true end
end
assert(debateListed)
app:open("missions", "main")
app:menuEvent({ x = 0 }, 0.03)
app:menuEvent({ x = 1 }, 0.03)
assert(app.missionGroup == "side" and app.options[1][1] == "Cable Management")
shot("126-missions-side-jobs")
app:menuEvent({ tapX = 40, tapY = 76 }, 0.03)
assert(app.missionGroup == "main")
assert(g.missions:setTrack(1))
app:open("conversations")
assert(app.options[1][1] == "Patch Alley" and app.options[2][1] == "/r/fpv Playground")
local conversations = {}
for _, option in ipairs(app.options) do conversations[option[1]] = true end
assert(conversations["Sidewalk Stop"] and conversations["What Counts as Flow?"] and conversations["The Runaway Buggy"])
assert(conversations["Joss's Mustang"] and conversations["Motion Controller Demo"] and conversations["First Build"])
assert(conversations["FrankieFPV at the West Concourse"] and conversations["Capt Vanny in the East Pits"])
assert(app.options[2][3]() == "NEW")
app:menuEvent({ nav = 1, action = true })
assert(g.state.track == app.options[2].branchIndex and g:mission().title == "/r/fpv Playground")
assert(select(5, g:destination()) == "talk" and app.options[2][3]() == "TRACKING")
assert(Save.new(storage, map).state.track == g.state.track)
shot("35-conversations")
app:menuEvent({ action = true })
assert(g.state.track == 0 and select(5, g:destination()) ~= "talk")
g.state.track = 0
app:open("play")

at({ map.megaMall[1], map.megaMall[2]-16 })
assert(g:interaction() == "mall")
shot("38-red-tag-storefront")
g:action()
assert(g.room == map.mallInterior and g.state.inside == 2 and g.state.job == 0)
for _, shopper in ipairs(g.room.shoppers) do
    for i, stop in ipairs(shopper.route) do
        local other = shopper.route[i % #shopper.route+1]
        for t = 0, 1, 0.1 do
            assert(g.space:floor(stop[1]+(other[1]-stop[1])*t, stop[2]+(other[2]-stop[2])*t, 7) == 0,
                "A shopper route leads into a shelf or checkout")
        end
    end
end
local cart = g.mall.shoppers[1]
assert(cart.cart and g.mall:shopperCount() >= 12)
local oldCartX = cart.x
for _ = 1, 12 do g:update(cfg.step, idle) end
assert(cart.x ~= oldCartX, "Shoppers should move during opening hours.")
local diagonal = 0
for _, gate in ipairs(g.room.gates) do
    if math.abs(math.abs(gate[8])-math.sqrt(0.5)) < 0.001 and
        math.abs(math.abs(gate[9])-math.sqrt(0.5)) < 0.001 then diagonal = diagonal+1 end
end
assert(diagonal >= 2, "Red Tag must include 45-degree checkpoints.")
shot("21-red-tag-entry")
at(g.room.vega)
g:action()
assert(g.intro and g.intro.name == "Vega FPV")
assert(string.find(g.dialogue.lines[1][2], "We do not have permission.", 1, true))
shot("22-vega-intro")
talk()
assert(g.state.mallBrief == 1)
g:launch()
assert(not g.drone.active and g.notice.text == "Stand on the launch mat.")
at(g.room.pad)
local subsBeforeAisles = g.state.subs
flyCourse(g.room.gates, 1)
assert(g.state.mallWins == 0 and g.state.cash == 42 and g.state.clips == 3)
assert(g.state.subs == subsBeforeAisles and g.state.qualifyingClips == 2)
assert(g.notice.text == "Course incomplete. Relaunch from the mat." and g.drone.battery == 1)
flyCourse(g.room.gates)
assert(g.state.mallWins == 1 and g.state.cash == 42 and g.state.clips == 4)
assert(g.state.job == 0 and g.reward.data.label == "Guerilla Whooping at Red Tag" and g.reward.data.bonusSubs == 120)
assert(g.state.faaCard == 1 and g:resultPending() and not g:faaIntro())

do
    local p = app.p
    local bitmap, fill, text = p.bitmap, p.fill, p.text
    local resultFiles = {}
    local resultSave = Save.new({
        read = function(name) return resultFiles[name] end,
        write = function(name, body) resultFiles[name] = body; return true end,
    }, map)
    local state = assert(Save.decode(Save.encode(g.state, 1), map))
    local landed = Game.new(map, resultSave, p, state)
    landed.reward = g.reward
    app.g = landed
    local worldReads, rooms, relief, resumed = 0, 0, 0, 0
    local aisle, scoreboard = false, false
    p.native = true
    p.prepareArt = function(primary) return true, primary end
    p.prepareRoom = function(room) assert(room == map.mallInterior); rooms = rooms+1 end
    p.resumeWorld = function() resumed = resumed+1 end
    p.beforeCheckpoint = function(airborne) assert(not airborne); relief = relief+1 end
    p.bitmap = function(name)
        if name:match("^m%d+_%d+$") then worldReads = worldReads+1 end
        return false
    end
    p.fill = function(x, y, w, h, color)
        if color == 0xa3a8a8 then aisle = true end
        fill(x, y, w, h, color)
    end
    p.text = function(x, y, value, color, size)
        if value == "TRACK FINISH" then scoreboard = true end
        text(x, y, value, color, size)
    end
    for _ = 1, 30 do app:draw() end
    assert(scoreboard and worldReads == 0 and rooms == 0 and resumed == 0,
        "The native scoreboard does not reopen Red Tag textures")
    landed:action()
    assert(landed.state.faaCard == 1 and not landed:resultPending() and landed:faaIntro().name == "The FAA")
    app:draw()
    assert(worldReads == 0 and rooms == 0, "The FAA reveal follows the scoreboard and holds the store")
    landed:action()
    assert(resultSave.state.faaCard == 0 and resultSave.state.mallWins == 1 and relief == 1)
    app:draw()
    assert(worldReads > 0 and rooms == 1 and resumed == 1 and aisle,
        "Continue brings the store back even while textures are unavailable")
    p.native, p.prepareArt, p.prepareRoom, p.beforeCheckpoint = false, nil, nil, nil
    p.resumeWorld = nil
    p.bitmap, p.fill, p.text = bitmap, fill, text
    app.g = g
    print("PASS native Red Tag acknowledgment, isolated scoreboard, and return with aisle markings before tiles")
end

save = Save.new(storage, map)
g = Game.new(map, save, app.p, assert(save.state))
app.g = g
assert(g.room == map.mallInterior and g.state.mallWins == 1 and g.state.job == 0)
assert(g.state.faaCard == 1)
shot("94-faa-fence-card")
g:action()
assert(g.state.faaCard == 0)
local oldRoomSave = assert(Save.decode(Save.encode(save.state, 1, 6), map))
assert(oldRoomSave.x == g.room.entry[1] and oldRoomSave.y == g.room.entry[2] and oldRoomSave.mallWins == 1)
local oldBoard = assert(Save.decode(Save.encode({ story = 5, mallBrief = 2, mallWins = 2, cash = 542,
    redTagBest = 1254, foodCourtBest = 2042 }, 1, 20), map))
assert(oldBoard.mallWins == 2 and oldBoard.cash == 542 and oldBoard.redTagBest == 0 and oldBoard.foodCourtBest == 2042)
local _, checkoutStatus, checkoutRequirement = g.missions:branch(defs.mallTracks[2])
assert(checkoutStatus == "LOCKED" and checkoutRequirement == mall.checkoutRequirement)
assert(g:mission() == defs.food.contact)
at(g.room.vega)
g:action()
assert(not g.intro)
talk()
assert(g.state.mallBrief == 1 and g.state.track == defs.food.trackIndex,
    "Talking to Vega before the FAA interview should not open the checkout course or replace Leftovers.")
g.state.foodPaid = 1
g:action()
assert(g.dialogue and g.dialogue.lines == mall.checkoutWait
    and not g.dialogue.lines[1][2]:lower():find("interview", 1, true))
talk()
at(g.room.pad)
g:launch()
assert(not g.drone.active and g.notice.text == checkoutRequirement)
local oldBrief = assert(Save.decode(Save.encode({ story = 5, mallBrief = 2, mallWins = 1, track = 4 }, 1, 20), map))
local oldCourse = Game.new(map, save, app.p, oldBrief)
local requirement = mall.batteryRequirement
local _, oldStatus, oldRequirement = oldCourse.missions:branch(defs.mallTracks[2])
assert(oldStatus == "LOCKED" and oldRequirement == requirement)
g.state.faaCase, g.state.foodPaid, g.state.devTalk = 3, 1, 1
assert(select(2, g.missions:branch(defs.mallTracks[2])) == "LOCKED")
g:launch()
assert(not g.drone.active and g.notice.text == requirement)
g:transition(true, map.interior)
g.state.cash = g.state.cash+135
assert(g:service(1) == "Battery installed." and g:service(1) == "Battery installed." and g.state.cash == 42)
g:transition(true, map.mallInterior)
assert(select(2, g.missions:branch(defs.mallTracks[2])) == "AVAILABLE")
at(g.room.vega)
g:action()
assert(g.dialogue.lines == mall.courses[2].briefing
    and g.dialogue.lines[1][2]:lower():find("interview", 1, true))
talk()
assert(g.state.mallBrief == 2 and g.state.track == defs.mallTracks[2])
at(g.room.pad)
flyCourse(g.room.foodGates)
assert(g.state.mallWins == 2 and g.state.cash == 42 and g.state.clips == 5)
assert(g.state.faaCard == 0)
assert(g.reward.data.label == "Whoop the Food Court" and g.reward.data.bonusSubs == 210)
assert(g.state.track == 0, "Finishing Food Court must not auto-track another Vega event.")
assert(g:primaryAction() == "flightLaunch" and g.drone.battery == 1)
local subsBeforeReplay, clipsBeforeReplay = g.state.subs, g.state.qualifyingClips
flyCourse(g.room.foodGates)
assert(g.state.mallWins == 2 and g.state.cash == 42 and g.state.clips == 6)
assert(g.state.subs == subsBeforeReplay and g.state.qualifyingClips == clipsBeforeReplay)
assert(g.reward.data.published and g.reward.data.subscribers == 0)
assert(g.state.redTagBest > 0 and g.state.foodCourtBest > 0 and g.reward.data.record.place)
local boards = import("gameplay.track_records")
assert(boards.snapshot(g.state, "redTagBest").place <= 3 and boards.snapshot(g.state, "foodCourtBest").place <= 3,
    "A clean route on the track's specified Tiny Whoop loadout should place on either board.")
for _, key in ipairs({ "redTagBest", "foodCourtBest", "teamCircuitBest" }) do
    local entrants = {}
    for _, row in ipairs(boards.snapshot(g.state, key).rows) do entrants[row.name] = true end
    if key == "teamCircuitBest" then
        assert(entrants.FrankieFPV and entrants["Capt Vanny"])
    else
        assert(entrants["Spider Streamer"] and entrants.Botshredder and not entrants.FrankieFPV and not entrants["Capt Vanny"])
    end
end
assert(g.missions:setTrack(defs.mallTracks[1]))
assert(g.mall:gates() == g.room.gates)
g.state.track = 0
at(g.room.entry)
assert(g:resultPending())
g:action()
g:action()
assert(not g.inside and g.player.x == map.megaMall[1] and g.player.y == map.megaMall[2])
print("PASS open Red Tag with moving carts, 45-degree gates, two-lap aisles and three-lap checkout")

local crowdState = Save.defaults(map)
crowdState.story, crowdState.whoop, crowdState.inside, crowdState.mallBrief = 5, 1, 2, 1
crowdState.controlCardsSeen = 1
crowdState.x, crowdState.y = map.mallInterior.pad[1], map.mallInterior.pad[2]
local crowdRun = Game.new(map, save, app.p, crowdState)
crowdRun:launch()
assert(crowdRun.mall.run and crowdRun.drone.active and crowdRun.drone.speed == 116)
local Mall = import("gameplay.mall")
crowdRun.mall.shoppers[1] = Mall.new(crowdState,
    { shoppers = { { style = 1, cart = true, route = { { 1100, 703, 60 }, { 1100, 704, 1 } } } } }).shoppers[1]
local d = crowdRun.drone
d.x, d.y, d.lastX, d.lastY, d.z, d.vx = 1008, 715, 1008, 715, 23, 106
crowdRun.mall:updateShoppers(crowdRun, cfg.step)
assert(crowdRun.mall.hazard.cart and crowdRun.mall.hazard.x == 1100 and not crowdRun.bubble,
    "The cart warning should be visible beyond the near-pass speech range")
app.g = crowdRun
crowdRun.camera = import("engine.camera").new(d.x, d.y, crowdRun.room)
shot("153-red-tag-cart-ahead")
app.g = g
d.x, d.y, d.lastX, d.lastY, d.z = 1078, 703, 1078, 703, 23
crowdRun.mall:updateShoppers(crowdRun, cfg.step)
assert(crowdRun.bubble.text == "Is that a drone?" and crowdRun.mall.run.warnings == nil)
d.x, d.y, d.lastX, d.lastY, d.vx, d.vy = 1120, 703, 1078, 703, 125, 12
crowdRun.mall:updateShoppers(crowdRun, cfg.step)
assert(d.x < 1100 and d.vx == 0 and d.vy == 0 and d.lastX == d.x)
assert(crowdRun.bubble.text == "Security! Help!" and crowdRun.mall.run.warnings == 1)
assert(crowdRun.state.wear == 0 and d.active and not d.returning)
app.g = crowdRun
crowdRun.camera = import("engine.camera").new(d.x, d.y, crowdRun.room)
shot("128-red-tag-shopper-alarm")
app.g = g
assert(crowdRun.mall.run.gate == 1)
d.lastX, d.x, d.z, d.vx = 1078, 1120, 40, 90
crowdRun.mall:updateShoppers(crowdRun, cfg.step)
assert(d.x == 1120 and d.vx == 90, "Clearance above the shoppers should be safe")
d.lastX, d.x, d.y, d.lastY, d.z, d.vx = 1078, 1120, 717, 717, 23, 125
crowdRun.mall:updateShoppers(crowdRun, cfg.step)
assert(d.x < 1100 and d.vx == 0, "The cart has its own visible collision footprint")
print("PASS near-pass dialogue, swept shopper and cart contact, braking, and safe clearance")
for _ = 1, 360 do
    local shopper = crowdRun.mall.shoppers[1]
    local d = crowdRun.drone
    d.x, d.y, d.z = shopper.x, shopper.y, 23
    d.lastX, d.lastY = d.x, d.y
    crowdRun.elapsed = crowdRun.elapsed+cfg.step
    crowdRun.mall:updateShoppers(crowdRun, cfg.step)
    if d.returning then break end
end
assert(crowdRun.drone.returning and crowdRun.mall.run.warnings == 3 and crowdState.mallWins == 0)
print("PASS sustained close flight around shoppers triggers store warnings and an early return")

at(map.chase)
g:action()
talk()
assert(g.state.job == 1 and g.state.packJob == 0)
g:updateRoute()
assert(g.state.track == 1 and not g.bikeRoute, "Chase's acceptance tracks the Print Shop directly.")
x, y = g:target()
assert(x == map.usb[1] and y == map.usb[2])
at(map.dumpster)
g:action()
talk()
assert(g.state.job == 1 and g.state.packJob == 1)
at(map.backpack)
assert(g:interaction() ~= "packFound")
at(map.slicePickup)
assert(g:interaction() == "packClue")
g:action()
talk()
assert(not g.missions:packSearch())
assert(import("engine.content_progress").complete(Save.new(storage, map).state, defs.backpack.clue.id))
at(map.backpack)
assert(g:interaction() == "packFound")
g:action()
assert(g.state.packJob == 2)
at(map.dumpster)
g:action()
talk()
assert(g.state.packPaid == 1 and g.state.cash == 122 and g.state.job == 1)
g:objective("packReturned")
local after = assert(Save.new(storage, map).state)
assert(g.state.cash == 122 and after.packPaid == 1 and after.job == 1 and after.mallWins == 2)
print("PASS optional job tracking, parallel Chase and Bot errands, and single payout")

local legacy = {}
for key, value in pairs(after) do legacy[key] = value end
legacy.track = 0
local resumed = assert(Save.decode(Save.encode(legacy, 1, 4), map))
assert(resumed.track == 1 and resumed.job == 1, "Existing untracked Chase errands need their pickup recovered")

local function followRoute(tolerance)
    local route = assert(g.route, "Tracked errand needs a navigable route")
    for i = 2, #route do
        local point = route[i]
        local reached = false
        for _ = 1, 960 do
            local dx, dy = point.x-g.player.x, point.y-g.player.y
            local distance = math.sqrt(dx*dx+dy*dy)
            if distance < (tolerance or 8) then reached = true; break end
            local scale = math.max(26, distance)
            g:update(cfg.step, { x = dx/scale, y = dy/scale, z = 0, yaw = 0 })
        end
        assert(reached, string.format("Route stopped at %.0f,%.0f before %.0f,%.0f",
            g.player.x, g.player.y, point.x, point.y))
    end
end

at({ map.chase[1]-120, map.chase[2] })
g.reward = nil
g:update(cfg.step, idle)
assert(select(4, g:destination()) == "Print Shop" and not g.bike and not g.bikeRoute)
assert(g.route[#g.route].x == map.usb[1] and g.route[#g.route].y == map.usb[2])
shot("36-print-shop-walking-route")
assert(g:primaryAction() == "bike" and g:canFreeLaunch())
g:action()
g:update(1/30, { x = 0, y = 0, z = 0, yaw = 0 })
assert(select(4, g:destination()) == "Print Shop")
assert(g.mounted and g.rideApproach)
local printCurb = { g.rideApproach.x, g.rideApproach.y }
if g.vehicleCard then app:playEvent({ action = true }) end
shot("29-print-shop-route")
followRoute()
assert(g.mounted and g:primaryAction() == "bike")
g:action()
followRoute()
assert(g:primaryAction() == "cable", "Route should end in range of the Print Shop cable")
g:action()
assert(g.state.job == 2 and g.state.track == 1)
g:setWaypoint(printCurb, "Street")
followRoute(3)
g:setWaypoint()
assert(g:primaryAction() == "bike")
g:action()
assert(g.mounted)
g:update(1/30, { x = 0, y = 0, z = 0, yaw = 0 })
assert(g:destination() == map.chase[1])
followRoute()
assert(g.mounted and g:primaryAction() == "bike")
g:action()
if g:primaryAction() ~= "delivered" then followRoute() end
assert(g:primaryAction() == "delivered")
g.state.parkTalk = 0 -- Legacy players may have a Red Tag clear before the required park visit.
g:action()
talk()
assert(g.state.jobPaid == 1 and g.state.cash == 222 and g.state.track == 0)
local _, rushStatus, rushGate = g.missions:branch(defs.courier.trackIndex)
assert(rushStatus == "LOCKED" and rushGate == "Finish your visit to /r/fpv park")
assert(g.state.courier == 0 and g:chasePlace() == "chase")
g:objective("courierAccepted")
assert(g.state.courier == 0, "Rush Delivery must wait for the sim debate.")
print("PASS early Chase cash, Print Shop navigation, and a separate gate for Rush Delivery")

assert(not g.mounted)
assert(g:resultPending())
g:action()
g.state.parkTalk = 1
assert(g:chasePlace() == "cncBros" and g:primaryAction() ~= "courier")
local dispatch, available = g.missions:branch(defs.courier.trackIndex)
assert(available == "AVAILABLE" and dispatch.place == "cncBros")
at(map.cncBros)
assert(g:primaryAction() == "courier" and g:characterCue() == "cncBros")
g:action()
talk()
assert(g.state.courier == 1 and g.state.track == defs.courier.trackIndex and g.state.courierTicks == 0)
assert(not g:canRideHere() and g:chasePlace() == "courierPickup", "Mika and Chase wait at the curb after dispatch.")
app:open("map")
shot("31-rush-dispatch-map")
app:menuEvent({ action = true })
assert(app.screen == "mapPlaces")
for _, option in ipairs(app.options) do assert(option[1] ~= "Parked e-bike") end
assert(g:destination() == map.courierPickup[1] and not g.waypoint)
app:open("play")
g:update(cfg.step, idle)
followRoute(3)
assert(g:primaryAction() == "bike")
g:action()
assert(g.mounted and g.waypoint == nil and g:primaryAction() == "courierPicked")
g:action()
assert(g.state.courier == 2 and g.state.courierTicks == 0)
for _ = 1, 20 do g:update(cfg.step, idle) end
g.player.x, g.player.y = table.unpack(map.jbHouse)
g.mounted = false
g:checkpoint()
save = Save.new(storage, map)
g = Game.new(map, save, app.p, assert(save.state))
app.g = g
assert(g.state.courier == 1 and g.state.courierTicks == 0 and g.state.track == defs.courier.trackIndex and g.mounted,
    "Reload must preserve the accepted delivery and reset its attempt")
assert(g.player.x == map.courierPickup[1] and g.player.y == map.courierPickup[2])
assert(g:primaryAction() == "courierPicked" and g.state.cash == 222)
g:action()
assert(g.state.courier == 2 and g.state.courierTicks == 0)
assert(not g.bike and not g.state.bikeX and not g.state.bikeY)
g:update(cfg.step, idle)
assert(g.route and g.route[#g.route].x == map.jbHouse[1])
shot("32-rush-delivery")
followRoute()
assert(g.mounted and g:primaryAction() == "bike")
g:action()
if g:primaryAction() ~= "courierDropped" then followRoute() end
assert(g:primaryAction() == "courierDropped" and g.missions:courierSeconds() > 0,
    "The express deadline must leave room to ride across the expanded city")
g:action()
talk()
assert(g.state.courierPaid == 1 and g.state.cash == 462 and g.reward.data.cash == 240)
g:objective("courierDropped")
assert(g.state.cash == 462 and g.state.track == 0)

local beforeReplay, subsBefore = g.state.cash, g.state.subs
assert(g.missions:setTrack(defs.courier.trackIndex))
g:objective("courierAccepted")
g:objective("courierPicked")
g:objective("courierDropped")
g:objective("courierDropped")
assert(g.state.cash == beforeReplay+240 and g.state.subs == subsBefore and g.state.track == 0)

local later = Save.defaults(map)
later.story, later.jobPaid, later.courier = 5, 1, 2
later.x, later.y = map.jbHouse[1], map.jbHouse[2]
local reserve = Game.new(map, save, app.p, later)
assert(later.courier == 1 and reserve.missions:courierReady(), "An older delivery resumes at its pickup without the debate gate.")
assert(reserve.player.x == map.jbHouse[1] and reserve.player.y == map.jbHouse[2],
    "An untracked delivery must not relocate the pilot")
reserve:objective("courierPicked")
for _ = 1, math.ceil(defs.courier.bonusSeconds/cfg.step)+2 do reserve:update(cfg.step, idle) end
reserve:action()
assert(later.courierPaid == 1 and reserve.reward.data.cash == 120)
print("PASS enlarged city e-bike courier, checkpoint restart at pickup, bonus and base payout")
