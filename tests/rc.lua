local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
local definitions = import("data.missions")
local jobs = import("data.rc").jobs
local Camera, cfg = import("engine.camera"), import("config")
local mathx = import("engine.mathx")
local HUD, Input = import("ui.hud"), import("engine.input")
local clamp = mathx.clamp
local idle = { x = 0, y = 0, z = 0, yaw = 0 }

local files = {}
local disk = {
    read = function(name) return files[name] end,
    write = function(name, value) files[name] = value; return true end,
}
local save, state = Save.new(disk, map), Save.defaults(map)
state.story, state.whoop = 5, 1
local g = Game.new(map, save, app.p, state)
app.g = g
app:open("play")

local function at(job, point)
    point = point or map[job.place]
    g.player.x, g.player.y = point[1], point[2]
    g.player.vx, g.player.vy = 0, 0
    g.camera = Camera.new(point[1], point[2])
    assert(g.space:floor(point[1], point[2], 9) == 0, job.title .. " contact is blocked")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

local function brief(job)
    if g:resultPending() then g:action() end
    local checkIn = map.rcTracks[job.place].checkIn
    at(job, checkIn and checkIn.host)
    g:action()
    assert(g.dialogue and g.dialogue.optional == not job.requiredBrief, job.title .. " briefing did not open")
    if job.requiredBrief then
        local aliens, buddyBox, phone, chair
        for _, line in ipairs(g.dialogue.lines) do
            if line[2]:find("I think it was aliens.", 1, true) then aliens = line end
            if line[2]:find("Twenty hours of supervised flight on a buddy box", 1, true) then buddyBox = line end
            if line[2]:find("When the FAA calls, I pick up on the first ring.", 1, true) then phone = line end
            if line[2]:find("the orange lawn chair", 1, true) then chair = line end
        end
        assert(buddyBox and buddyBox[1] == "joss")
        assert(aliens and aliens[1] == "dale" and chair and phone)
        g:advanceDialogue(true)
        assert(g.dialogue.required and g.state.rcBrief & job.bit == 0)
    end
    for _ = 1, 30 do
        if not g.dialogue then break end
        if g.intro and g.intro.portrait == "dale" then shot("111-crosswind-club-intro") end
        if g.intro and g.intro.portrait == "ollie" then shot("166-ollie-lowgear-intro") end
        if not g.intro and g.dialogue.lines[g.dialogue.line][2]:find("supervised flight on a buddy box", 1, true) then
            shot("115-crosswind-buddy-box")
        end
        g:action()
    end
    assert(not g.dialogue and (state.rcBrief & job.bit) ~= 0)
    assert(g:mission().title == job.title)
end

local function walkToCrawlerMat(crawler, label)
    assert(g:primaryAction() ~= "rc", "The crawler launch must stay off the briefing contact")
    assert(g:mission().text == label, "The tracked crawler objective should say what the mat does")
    for _, actor in ipairs(g.rc:actors()) do
        assert(actor.job ~= crawler, "Ollie should leave the check-in spot after the briefing")
    end
    for _ = 1, 36 do
        g:update(cfg.step, { x = 0.85, y = -0.45, z = 0, yaw = 0 })
        local action, prompt = g:primaryAction()
        if action == "rc" then
            assert(prompt == label, "The crawler launch should be on the marked mat")
            return
        end
    end
    error("Could not walk from Ollie to the crawler start mat")
end

local function start(job)
    if g:resultPending() then g:action() end
    g:action()
    assert(g.rc.run and g.rc.run.job == job and g.rc.run.gate == 1)
    local vehicle, mode = g:focus()
    assert(vehicle == g.rc.run.vehicle and mode == job.kind and not g.drone.active)
    if g.vehicleCard then
        if mode == "rcCrawler" then shot("85-scale-crawler-card") end
        app:playEvent({ action = true })
        assert(not g.vehicleCard and g.rc.run)
    end
    if app:controlMode() then app:playEvent({ action = true }) end
    assert(not app:controlMode(), "A course screenshot must show the race after its control lesson")
end

local function steer(x, y, vehicle)
    local angle = math.atan(y-vehicle.y, x-vehicle.x)
    return (angle-vehicle.yaw+math.pi)%(2*math.pi)-math.pi
end

local function driveTrack(job, capture, power)
    local run = assert(g.rc.run)
    local high, peak = 0, 0
    local crawler = job.kind == "rcCrawler"
    for _ = 1, 5700 do
        if run.finished then break end
        assert(g.rc.run, job.title .. " ran off the course before lap " .. run.lap .. " gate " .. run.gate)
        local gate, v = run.layout.gates[run.gate], run.vehicle
        local tx, ty = gate[1]+gate[8]*16, gate[2]+gate[9]*16
        local delta = steer(tx, ty, v)
        local x = clamp(delta*2.8, -1, 1)
        local throttle = power or (crawler and 0.46 or 0.91)
        if not crawler then throttle = clamp(throttle-math.abs(delta)*0.43, 0.27, throttle) end
        if not run.throttleReady then throttle = 0 end
        if capture and run.lap == 1 and run.gate == 3 then shot(capture); capture = nil end
        g:update(cfg.step, { x = x, y = 0, z = 0, yaw = 0, throttlePosition = throttle })
        high, peak = math.max(high, v.z), math.max(peak, v.speed)
    end
    assert(run.finished and run.lap == run.laps and run.split > 4,
        job.title .. " stalled at lap " .. run.lap .. " gate " .. run.gate)
    return high, peak, run
end

local function flyTrack(job, capture)
    local run = g.rc.run
    local v = run.vehicle
    local peak = 0
    local approachCapture = capture and capture .. "-approach"
    for _ = 1, 8200 do
        if not g.rc.run then break end
        local x, y, throttle = 0, 0.64, 0.79
        if v.airborne then
            local gate = run.gates[run.gate]
            local tx, ty, z, speed
            if gate then
                tx, ty, z = gate[1]+gate[8]*29, gate[2]+gate[9]*29, gate[3]
                speed = 119
            else
                local left, top, width, height = table.unpack(run.runway)
                tx, ty = left+width-80, top+height/2
                z, speed = math.abs(v.y-ty) < 30 and -20 or 15, 100
            end
            local range = math.sqrt((tx-v.x)^2+(ty-v.y)^2)
            local lookahead = math.min(1.5, range/math.max(v.speed, 60))
            local delta = steer(tx-run.windX*lookahead, ty-run.windY*lookahead, v)
            local rate = clamp(delta*2.1, -1.9, 1.9)
            local bank = math.atan(rate*math.max(v.speed, 60)/142)
            local vertical = clamp((z-v.z)*0.72, -21, 40)
            x = clamp(bank/1.02, -1, 1)
            y = clamp((vertical-(v.speed-120)*0.055+math.abs(v.bank)*5)/(math.max(v.speed, 60)*0.43), -0.8, 0.88)
            throttle = clamp((speed-52+y*0.43*33+math.abs(v.bank)*13)/150, 0, 1)
        end
        g:update(cfg.step, { x = x, y = y, throttlePosition = throttle })
        peak = math.max(peak, v.z)
        if capture and run.lap == 1 and run.gate == 3 then shot(capture); capture = nil end
        if approachCapture and run.approach and not run.landing then
            assert(g:mission().point[1] == run.approach.endX and g:mission().point[2] == run.approach.y)
            assert((run.approach.endX-run.approach.startX)*run.approach.direction > 0)
            shot(approachCapture)
            approachCapture = nil
        end
    end
    assert(run.finished and run.lap == run.laps and run.landing and not g.rc.run,
        string.format("%s lap %d gate %d, pos %.1f %.1f %.1f heading %.2f speed %.1f, %s",
            job.title, run.lap, run.gate, v.x, v.y, v.z, v.yaw, v.speed, g.notice and g.notice.text or "no notice"))
    return peak
end

local car, plane, sprint, crawler, ridge, breakwater = table.unpack(jobs)
for _, locked in ipairs({ crawler, sprint, plane, ridge, breakwater }) do
    assert(select(2, g.rc:branch(locked)) == "LOCKED")
    at(locked)
    assert(g:primaryAction() ~= "rc", locked.title .. " is playable too early")
end
assert(g.rc:branch(car) == car)
do
    local legacy = Save.defaults(map)
    legacy.story, legacy.rcBrief = 5, plane.bit | sprint.bit
    legacy.foodPaid, legacy.devTalk, legacy.borrowedGear = 1, 1, 3
    legacy.x, legacy.y = table.unpack(map.rcCrawler)
    local older = Game.new(map, Save.new(disk, map, 2), app.p, legacy)
    assert(older.rc:branch(plane) and older.rc:branch(sprint) and not older.rc:branch(crawler))
    assert(older.rc:loanerTrial(crawler) and not older.rc:loanerRequirement(2))
    assert(older:primaryAction() == "rc", "An already-selected legacy crawler trial must remain playable")
end
assert(math.abs(map.jbHouse[1]-map.shop[1]) > 4000)
assert(map.outer.crossing[2] == map.horizontal[2][1] and g.space:floor(map.outer.crossing[1], 990, 9) == 0)
assert(g.space:floor(map.outer.crossing[1], 880, 9) > 0)
assert(definitions.rcIndex and definitions.rcIndex[car] and definitions.rcIndex[plane], "RC missions must be on the board")
local border, bridgeY = table.unpack(map.outer.crossing)
g.player.x, g.player.y = map.outer.creek[1]-23, bridgeY
g:setWaypoint(map.rcCar, "Bash & Break RC Track")
assert(not g.mounted and g:destination() == map.rcCar[1])
assert(not g.bike and not g.bikeRoute and g.route[#g.route].x == map.rcCar[1])
g:setWaypoint()
g.player.x, g.player.y = border-15, bridgeY
local east = { x = 1, y = 0, z = 0, yaw = 0 }
for _ = 1, 24 do g:update(cfg.step, east) end
assert(g.player.x == border-15, "A legacy pilot on the footway can only retreat to the same shore.")
g:action()
assert(g.mounted and not g.bike)
if g.vehicleCard then g:dismissVehicle() end
for _ = 1, 24 do g:update(cfg.step, east) end
assert(g.player.x > border+30 and g.mounted and not g.bikeTrialRemaining)
g:action()
assert(not g.mounted)

assert(map.width == 9216 and map.height == 4032)
g.player.x, g.player.y = 3500, map.southBridge[2]
g:action()
g:setWaypoint(map.rcCrawler, "Copper Canyon")
local approach = assert(g.rideApproach, "Copper Canyon needs a curb handoff")
assert(g.mounted and g.route[#g.route] == approach and g.rideSurface:contains(approach.x, approach.y))
assert(math.abs(approach.x-map.rcCrawler[1])+math.abs(approach.y-map.rcCrawler[2]) < 120)
local crossesSouth = false
for i = 2, #g.route do
    local a, b = g.route[i-1], g.route[i]
    if a.x < border and b.x >= border then
        local portion = (border-a.x)/(b.x-a.x)
        crossesSouth = math.abs(a.y+(b.y-a.y)*portion-map.southBridge[2]) < 53
    end
end
assert(crossesSouth, "The e-bike should route across the new south bridge")
local drawn = 0
local function noop() end
local drawing = { fill = noop, line = noop, tri = function(_, _, _, _, _, _, color)
    if color == HUD.routeBlue then drawn = drawn+1 end
end }
HUD.map(drawing, g, 364, 13, 102, 68, false)
assert(drawn >= 2, "The zoomed-out minimap must draw the route coming from the player")
g:action()
g:setWaypoint()
print("PASS bike-only bridge crossings, southern route selection and blue minimap navigation")

at(car)
if g.vehicleCard then app:playEvent({ action = true }) end
g.notice = nil
shot("108-bash-and-break-pits")
brief(car)
local cash = state.cash
start(car)
g:action()
assert(not g.rc.run and state.cash == cash and state.rcCarBest == 0, "Returning the buggy early must not pay")
start(car)
local driveInput, driveSettings = {}, { neutral = 0.25, dead = 0.12, invertZ = false }
local function radioDrive(throttle, steerX)
    Input.read({ z = throttle, x = steerX, y = -1, yaw = 0, springless = true }, driveSettings, driveInput, "rcCar")
    g:update(cfg.step, driveInput)
end
local buggy = g.rc.run.vehicle
radioDrive(1, 0)
assert(buggy.speed == 0 and not g.rc.run.throttleReady, "Start with the throttle down.")
radioDrive(-1, 0)
assert(driveInput.throttlePosition == 0 and buggy.braking and g.rc.run.throttleReady)
local angle = buggy.yaw
for _ = 1, 16 do radioDrive(0.25, 0.4) end
assert(buggy.speed > 0 and buggy.yaw ~= angle)
for _ = 1, 24 do radioDrive(-1, 0) end
assert(buggy.speed == 0 and buggy.braking, "Zero throttle must brake to a stop without reversing.")
g:action()
start(car)
local _, peak = driveTrack(car, "39-silt-ridge-buggy")
assert(not g.rc.run and state.rcCarBest > 0 and state.cash == cash+car.cash)
assert(peak > 190)
assert(state.clips == 0, "Loaner trials must not change the player's drone publications")
assert(g.player.x == map.rcCar[1] and g.player.y == map.rcCar[2])
assert(g.reward.data.label == car.title)
assert(g.rc:branch(crawler) == crawler and select(2, g.rc:branch(sprint)) == "LOCKED")
assert(state.track == definitions.rcIndex[crawler], "Follow the unlock into the next district when the current RC event was tracked")
g:action()
assert(g.notice.text == "Now open: Copper Canyon Crawl")
start(car)
driveTrack(car)
assert(state.cash == cash+car.cash+car.practiceCash and g.reward.data.subscribers == 0)
print("PASS RC buggy contact, driving and steering, full three laps, payout and early loaner return")

assert(select(2, g.rc:branch(breakwater)) == "LOCKED")
brief(crawler)
walkToCrawlerMat(crawler, crawler.start)
shot("167-crawler-start-mat")
start(crawler)
local high, crawlPeak = driveTrack(crawler, "46-copper-canyon-crawler")
assert(state.rcCrawlerBest > 0 and high > 20 and crawlPeak < 35)
assert(g.rc:branch(sprint) == sprint and select(2, g.rc:branch(plane)) == "LOCKED")
g:action()
assert(g.notice.text == "Now open: Switchyard Flat Out")

brief(sprint)
cash = state.cash
start(sprint)
assert(g.rc.run.vehicle.sprint)
for _ = 1, math.ceil(59/cfg.step) do g:update(cfg.step, idle) end
local _, _, bronze = driveTrack(sprint, nil, 0.92)
assert(state.rcSprintBest > 0 and state.rcSprintMedal == 1 and state.cash == cash)
assert(g.rc:branch(plane) == plane and select(2, g.rc:branch(ridge)) == "LOCKED")
g:action()
assert(g.notice.text == "Now open: Crosswind Checkout")
start(sprint)
local _, _, silver = driveTrack(sprint, nil, 0.70)
assert(state.rcSprintMedal == 2 and state.cash == cash,
    string.format("Silver lap set %.1fs, %.2fs off track, clean %s", silver.time, silver.offTrack, tostring(silver.clean)))
start(sprint)
local _, sprintPeak, gold = driveTrack(sprint, "45-switchyard-sprint", 0.97)
assert(state.rcSprintMedal == 3 and state.cash == cash and sprintPeak > peak,
    string.format("Gold lap set %.1fs, %.2fs off track, clean %s", gold.time, gold.offTrack, tostring(gold.clean)))
assert(g.reward.data.cash == 0 and g.reward.data.subscribers == 35)
start(sprint)
driveTrack(sprint, nil, 0.97)
assert(state.cash == cash and select(2, g.rc:branch(sprint)) == "GOLD")
start(sprint)
local scrape = g.rc.run
g:update(cfg.step, idle)
scrape.vehicle.x, scrape.vehicle.y, scrape.vehicle.speed, scrape.vehicle.vx = 8192, 1760, 110, 110
g:update(cfg.step, { x = 0, y = 0, throttlePosition = 0.8 })
assert(not scrape.clean and g.rc.run == scrape, "Contact with a freight shed should invalidate a clean medal.")
g:action()
print(string.format("PASS Switchyard medal progression, gravel handling and first-time bonuses (%.1fs, %.1fs, %.1fs)",
    bronze.time, silver.time, gold.time))

brief(breakwater)
start(breakwater)
high = driveTrack(breakwater, "48-breakwater-crawler", 0.32)
assert(state.rcBreakwaterBest > 0 and high >= 40)
start(breakwater)
local ledge = g.rc.run
g:update(cfg.step, idle)
ledge.gate = 2
local slab, model = ledge.gates[2], ledge.vehicle
local nx, ny = slab[8], slab[9]
model.x, model.y = slab[1]+ny*29.7-nx*0.11, slab[2]-nx*29.7-ny*0.11
model.yaw, model.speed, model.grip = math.atan(ny, nx), 14, 0.64
g:update(cfg.step, { x = 0, y = 0, throttlePosition = 0.28 })
assert(ledge.gate == 2 and g.notice.text == "Climb onto the marked slab before crossing.")
g:action()
print("PASS Copper Canyon and Breakwater crawler courses, including the raised checkpoint requirement")

assert(select(2, g.rc:branch(ridge)) == "LOCKED")
for _, actor in ipairs(g.rc:actors()) do assert(actor.contact ~= ridge.place) end
local hangar
for _, index in ipairs(definitions.conversationIndices) do
    if definitions.branches[index].place == "rcHangarTalk" then hangar = index end
end
assert(hangar)
if g:resultPending() then g:action() end
local eventGame = g
local hangarState = Save.defaults(map)
hangarState.story, hangarState.whoop = 5, 1
hangarState.rcSprintBest = state.rcSprintBest
g = Game.new(map, Save.new(disk, map, 3), app.p, hangarState)
app.g = g
at(definitions.branches[hangar])
assert(not g.missions:setTrack(hangar) and select(3, g.missions:branch(hangar)) == "Hear the Crosswind Model Club rules")
at({ place = "rcClubTalk", title = "Crosswind Model Club" })
g:action()
while g.dialogue do g:action() end
assert(hangarState.clubTalk == 1)
at(definitions.branches[hangar])
assert(g.missions:setTrack(hangar))
local hangarActors = 0
for _, entry in ipairs(app.renderer:actors(g)) do
    if entry.actor.id == "joss" then
        assert(entry.actor.district == "rcHangarTalk")
        hangarActors = hangarActors+1
    end
end
assert(hangarActors == 1)
g:action()
assert(g.dialogue.optional and g.dialogue.lines[1][2]:find("two Messerschmitts", 1, true))
shot("119-crosswind-mustang")
while g.dialogue do g:action() end
assert(hangarState.hangarTalk == 1 and hangarState.clubTalk == 1 and hangarState.track == 0)
assert(Save.new(disk, map, 3).state.hangarTalk == 1)
g, app.g = eventGame, eventGame
print("PASS Joss's Mustang is a separate, tracked, saved hangar conversation")

do
    local newState = Save.defaults(map)
    newState.story, newState.whoop = 5, 1
    newState.x, newState.y = map.rcHeliTalk[1]-21, map.rcHeliTalk[2]+3
    local theatre = Game.new(map, Save.new(disk, map, 3), app.p, newState)
    assert(theatre.space:floor(newState.x, newState.y, 9) == 0
        and theatre.space:floor(map.rcHeliPad[1], map.rcHeliPad[2], 4) == 0)
    local conversation
    for _, index in ipairs(definitions.conversationIndices) do
        if definitions.branches[index].place == "rcHeliTalk" then conversation = index; break end
    end
    assert(conversation and select(2, theatre.missions:branch(conversation)) == "LOCKED")
    theatre.activity:update(theatre, theatre.player)
    for _, actor in ipairs(theatre.activity.visible) do assert(actor.kind ~= "rcHeli") end
    newState.rcSprintBest = 50
    assert(theatre.missions:setTrack(conversation))
    theatre.elapsed = 6.3
    theatre.activity:update(theatre, theatre.player)
    local heli = theatre.activity.heli
    assert(heli.z > 20 and heli.rotor > 0 and math.abs(heli.x-map.rcHeliPad[1]) < 18
        and math.abs(heli.y-map.rcHeliPad[2]) < 12)
    assert(not theatre.rc.run)
    theatre:action()
    assert(theatre.dialogue.optional and theatre.intro.name == "Len Maddox")
    local previous = app.g
    app.g = theatre
    shot("165-pinwheel-intro")
    while theatre.dialogue do theatre:action() end
    assert(newState.pinwheelSeen == 1 and newState.pinwheelTalk == 1 and newState.track == 0
        and newState.rcPlaneBest == 0 and not theatre.rc.run)
    local loaded = Save.new(disk, map, 3).state
    assert(loaded.pinwheelSeen == 1 and loaded.pinwheelTalk == 1)
    assert(theatre.missions:conversation() == nil)
    assert(select(2, theatre.missions:branch(conversation)) == "VISITED")
    shot("166-pinwheel-hover")
    theatre:action()
    assert(not theatre.intro and theatre.dialogue.lines == import("data.rc").heliAfter)
    while theatre.dialogue do theatre:action() end
    app.g = previous
end
print("PASS Pinwheel is a gated, optional and saved contact with an independent 3D heli display")

brief(plane)
cash = state.cash
start(plane)
local input, settings = {}, { neutral = 0, dead = 0.12, invertZ = false }
Input.read({ z = -1, springless = true }, settings, input, "rcPlane")
assert(input.throttlePosition == 0)
Input.read({ z = 1, springless = true }, settings, input, "rcPlane")
assert(input.throttlePosition == 1)
for _ = 1, 10 do g:update(cfg.step, idle) end
assert(not g.rc.run.vehicle.airborne and g.rc.run.vehicle.speed == 0)
assert(flyTrack(plane, "40-crosswind-airplane") > 55)
assert(not g.rc.run and state.rcPlaneBest > 0 and state.cash == cash)
assert(g.player.x == map.rcPlane[1] and g.player.y == map.rcPlane[2])
brief(ridge)
start(ridge)
local weather = g.rc.run
local windX, windY = weather.windX, weather.windY
for _ = 1, 120 do g:update(cfg.step, idle) end
assert(math.abs(weather.windX-windX)+math.abs(weather.windY-windY) > 2)
shot("51-suncrest-windsock")
assert(flyTrack(ridge, "47-suncrest-airplane") > 99)
assert(state.rcRidgeBest > 0)
local resumed = assert(Save.new(disk, map).state)
for _, job in ipairs(jobs) do assert(resumed[job.best] == state[job.best] and resumed[job.best] > 0) end
assert(resumed.rcBrief == 63 and resumed.rcSprintMedal == 3)
assert(resumed.introduced & 1048576 ~= 0 and resumed.introduced & 2097152 ~= 0)
assert(g.rc:branch(car) == car and select(2, g.rc:branch(plane)) == "REPLAY")
print("PASS both RC airplane courses, manual takeoff, altitude-band gates, crosswind and manual touchdown after three laps")

at(plane)
start(plane)
local run, baseline = g.rc.run, state.cash
local v, gate = run.vehicle, run.gates[1]
v.x, v.y, v.z, v.airborne, v.speed = gate[1]-2, gate[2], 8, true, 110
g:update(cfg.step, { x = 0, y = 0, throttlePosition = 0.39 })
assert(run.gate == 1 and g.notice.text == "Missed the arch height. Circle back for it.")
v.x, v.y, v.z, v.speed = 4500, 478, 91, 77
for _ = 1, 22 do g:update(cfg.step, { x = 0, y = 0.76, throttlePosition = 0 }) end
assert(v.stall and v.vz < -31 and v.z < 91 and g.rc.run == run)
for _ = 1, 20 do g:update(cfg.step, { x = 0, y = -0.32, throttlePosition = 0.88 }) end
assert(not v.stall and v.speed > 80 and v.z > 0 and g.rc.run == run)
run.finished, run.gate = true, #run.gates+1
v.x, v.y, v.z, v.yaw, v.speed, v.vz = 4600, 478, 0.5, math.pi/2, 102, -12
for _ = 1, 5 do g:update(cfg.step, { x = 0, y = -0.30, throttlePosition = 0.35 }) end
assert(not g.rc.run and not run.landing and state.cash == baseline)
print("PASS incorrect arch height, stall and recovery, and rejected crosswise runway touchdown")

local loaners = import("data.rc")
state.mallWins, state.foodPaid, state.devTalk, state.borrowedGear = 1, 1, 1, 1
local trialJobs = { car, crawler, plane }
for i, trial in ipairs(loaners.borrowedTrials) do
    local job = trialJobs[i]
    local record, briefings, beforeCash, beforeSubs = state[job.best], state.rcBrief, state.cash, state.subs
    g.rc:chooseLoaner(g, i)
    local checkIn = map.rcTracks[job.place].checkIn
    at(job, checkIn and checkIn.host)
    assert(g:mission().title == definitions.borrowed.title and g:target() == map[job.place][1])
    g:action()
    while g.dialogue do g:action() end
    if job == crawler then walkToCrawlerMat(crawler, trial.launch) end
    g:action()
    local run = assert(g.rc.run)
    assert(run.trial == trial and run.laps == (trial.laps or 1))
    if g.vehicleCard then app:playEvent({ action = true }) end
    if job.kind == "rcPlane" then
        assert(flyTrack(job) > 55)
    else
        assert(#run.gates == (trial.gateCount or #map.rcTracks[job.place].gates))
        driveTrack(job)
    end
    assert(not g.rc.run and state.borrowedGear == loaners.borrowedComplete+i-1)
    assert(state.cash == beforeCash and state.subs == beforeSubs+loaners.borrowedSubs)
    assert(state[job.best] == record and state.rcBrief == briefings)
    assert(g.reward.data.featured and g.reward.data.published and state.track == definitions.expansionByPlace.garageDeck)
    assert(Save.new(disk, map).state.borrowedGear == state.borrowedGear)
    g:action()
    state.borrowedGear = 1 -- isolate the mutually exclusive choices for the next trial.
end
print("PASS Borrowed Gear: two buggy laps, shortened crawler course, and trainer circuit with runway landing preserve normal records")

local checkInState = Save.defaults(map)
checkInState.story, checkInState.rcSprintBest = 5, state.rcSprintBest
checkInState.x, checkInState.y = table.unpack(map.rcClubTalk)
local checkedIn = Game.new(map, Save.new(disk, map), app.p, checkInState)
checkedIn:action()
assert(checkedIn.dialogue.optional and checkedIn.dialogue.lines == loaners.clubTalk)
while checkedIn.dialogue do checkedIn:action() end
assert(checkInState.clubTalk == 1)
checkedIn.player.x, checkedIn.player.y = table.unpack(map.rcPlane)
checkedIn:action()
assert(checkedIn.dialogue.required and checkedIn.dialogue.lines == plane.briefing)
print("PASS Crosswind Checkout goes straight to trainer instructions after the club gate")

do
    local state = Save.defaults(map)
    state.story, state.rcCarBest, state.rcCrawlerBest = 5, 1, 1
    local visits = Game.new(map, Save.new(disk, map), app.p, state)
    local function standAt(point)
        visits.player.x, visits.player.y = table.unpack(point)
        assert(visits.space:floor(point[1], point[2], 7) == 0)
    end
    for _, pairing in ipairs({ { "rcCar", "rcBashTalk" }, { "rcCrawler", "rcCrawlerTalk" }, { "rcSprint", "rcRaceTalk" } }) do
        local checkIn, discussion = table.unpack(pairing)
        standAt(map[checkIn])
        assert(visits:primaryAction() == "rc" and visits:characterCue() == checkIn)
        standAt(map[discussion])
        assert(visits:primaryAction() == "encounter" and visits:characterCue() == discussion)
        for _, actor in ipairs(visits.encounters.actors) do
            if actor.district == discussion then
                local x, y = table.unpack(map[checkIn])
                assert(mathx.distance2(x, y, actor.x, actor.y) >= 130^2,
                    discussion .. " still shares space with the race check-in")
                standAt({ actor.x, actor.y })
                assert(visits:characterCue() == discussion)
            end
        end
    end

    local guests = import("data.encounters").arenaGuests
    local arenaIndices = {}
    for _, index in ipairs(definitions.conversationIndices) do
        local branch = definitions.branches[index]
        if branch.place == guests.frankie or branch.place == guests.vanny then arenaIndices[branch.place] = index end
    end
    standAt(map.voltBison)
    assert(visits:characterCue() == "shaggs")
    local labels = HUD.map(app.p, visits, 24, 64, 432, 189, true, 3, { x = 5874, y = 1240 })
    local pinned = {}
    for _, label in ipairs(labels) do pinned[label.index] = true end
    for id, place in pairs(guests) do
        local index = assert(arenaIndices[place])
        assert(pinned[index], place .. " has no labeled map pin")
        assert(visits.missions:mapConversation(index))
        visits:trackMission(index)
        local x, y, _, _, kind = visits:destination()
        assert(x == map[place][1] and y == map[place][2] and kind == "talk")
        standAt(map[place])
        assert(visits:characterCue() == id)
        visits:action()
        assert(visits.dialogue.optional and visits.intro and state.track == index)
        visits:action()
        assert(not visits.intro and visits.dialogue and state.track == index)
        visits:action()
        assert(not visits.dialogue and state.track == 0)
    end
    print("PASS Blue Beast guest pins and RC chats keep their own reachable stops apart from race check-in")
end
