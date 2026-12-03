local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, Camera = import("gameplay.game"), import("engine.save"), import("engine.camera")
local Clips, cfg = import("gameplay.clips"), import("config")
local map, missions = import("data.downtown"), import("data.missions")
local jobs = import("data.mavix_jobs")
local content = import("data.content")
local idle = { x = 0, y = 0, z = 0, yaw = 0 }
local testRoot = debug.getinfo(1, "S").source:sub(2):match("^(.*[/\\])")
local filmPilot = assert(loadfile(testRoot .. "film_pilot.lua"))()
local state = Save.defaults(map)
state.story, state.whoop, state.cash = 5, 1, 620
state.controlCardsSeen = 1
state.x, state.y = table.unpack(map.mavixBroker)
local save = Save.new(host, map, 3)
local game = Game.new(map, save, app.p, state)
app.g = game
app:labels()
app:open("play")
local function tick(input, frames)
    for _ = 1, frames do game:update(cfg.step, input) end
end

local function returnAndLand()
    game:returnDrone()
    for _ = 1, 450 do
        if not game.drone.active then return end
        tick(idle, 1)
    end
    error("Mavix could not return to the pad")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

do
    local Flight = import("gameplay.flight")
    local probe = Flight.new()
    local pad = { x = map.mavixListing[1], y = map.mavixListing[2] }
    probe:launch(pad, content.drones[4], state, jobs[1].height)
    probe.manualCamera = true
    local function difference(a, b) return math.atan(math.sin(a-b), math.cos(a-b)) end
    local start = probe.bodyYaw
    local controls = { x = 0, y = 0, z = 0, yaw = 1 }
    probe:update(cfg.step, controls, pad, game.space, game.bus)
    assert(math.abs(difference(probe.bodyYaw, start)) < 0.001 and difference(probe.yaw, probe.bodyYaw) > 0.04)
    for _ = 1, 14 do probe:update(cfg.step, controls, pad, game.space, game.bus) end
    assert(difference(probe.bodyYaw, start) > 0.7 and difference(probe.yaw, probe.bodyYaw) < math.rad(8.1),
        "A little camera yaw stays on the gimbal. Sustained yaw turns the airframe.")
end

local function finishDialogue()
    for _ = 1, 25 do
        if not game.dialogue then return end
        game:advanceDialogue(false)
    end
    error("Dialogue did not finish")
end

local function atPoint(point)
    game.player.x, game.player.y, game.player.vx, game.player.vy = point[1], point[2], 0, 0
    game.camera = Camera.new(point[1], point[2], game.room)
    game:updateRoute()
    assert(game.space:floor(point[1], point[2], 7) == 0, "Location must be reachable")
end

local function at(place)
    atPoint(map[place])
end

local academy = map.academyInterior
local function visitAcademy()
    if not game.inside then
        at("mavixBroker")
        assert(game:primaryAction() == "academyEnter")
        game:action()
    end
    assert(game.room == academy and state.inside == 8)
    atPoint(academy.academyDesk)
end

local function leaveAcademy()
    atPoint(academy.entry)
    assert(game:primaryAction() == "out")
    game:action()
    assert(not game.inside)
end

local first = missions.mavixTracks[1]
assert(not game.missions:known(missions.mavixTracks[2]))
at("mavixBroker")
assert(game:primaryAction() == "academyEnter")
shot("mavix-00-academy-storefront")
game.waypoint = map.mavixBroker
visitAcademy()
assert(not game.waypoint)
local savedAcademy = Save.new(host, map, 3)
assert(savedAcademy.state.inside == 8 and Game.new(map, savedAcademy, app.p, savedAcademy.state).room == academy)
game:launch()
assert(not game.drone.active and game.notice.text:find("Academy demo fleet", 1, true))
game.notice = nil
assert(#game.academyDemo.actors == 2)
local foundInspection
for _ = 1, 360 do
    game:update(cfg.step, idle)
    for _, actor in ipairs(game.academyDemo.actors) do
        if actor.inspecting then foundInspection = true end
    end
    if foundInspection then break end
end
assert(foundInspection)
shot("mavix-01-academy-showroom")
local action, prompt = game:primaryAction()
assert(action == "mavixBroker" and prompt == "Talk to Gaspard Reverneau")
game:action()
assert(game.intro == content.people.graham)
assert(game.intro.name == "Gaspard Reverneau")
shot("mavix-01-graham-intro")
finishDialogue()
assert(state.grahamSeen == 1 and state.mavixAccepted == 0)
local _, status, requirement = game.missions:branch(first)
assert(status == "LOCKED" and requirement:find("Part 107", 1, true) and requirement:find("Mavix", 1, true))
leaveAcademy()
assert(game:garage(4) == "Visit JB to purchase a drone.")

game:transition(true, map.interior)
game:garage(4)
local price = content.drones[4].price
assert(state.cash == 620-price and state.mavix == 1 and state.equipped == 4)
assert(game.vehicleCard == import("data.vehicles").mavix and game.stream.text:find("Weak sauce !!! Is he flying angle mode next?", 1, true))
shot("mavix-02-vehicle-card")
game:dismissVehicle()
game:garage(4)
assert(state.cash == 620-price)
game:launch()
assert(not game.drone.active, "Camera drones must stay out of the FPV shop circuit")
game:transition(false)

visitAcademy()
game:action()
finishDialogue()
assert(state.mavixAccepted == 0, "Ownership alone must not unlock paid camera work")
state.partCert = 1
leaveAcademy()
game:trackMission(first)
assert(state.track == first and game:target() == map.mavixBroker[1])

for index = 1, 3 do
    local job = jobs[index]
    visitAcademy()
    if index == 1 then assert(game:target() == academy.academyDesk[1]) end
    game:action()
    finishDialogue()
    assert(state.mavixAccepted == 1 and state.track == missions.mavixTracks[index])
    assert(game:target() == academy.entry[1])
    leaveAcademy()
    at(job.place)
    if index == 1 then
        game:garage(1)
        game:launch()
        assert(not game.drone.active and game.notice.text == "Equip your DJX Mavix")
        game:garage(4)
    end
    assert(game:primaryAction() == "flightLaunch")
    local beforeCash, beforeSubs, beforeClips = state.cash, state.subs, state.clips
    game:launch()
    local run, drone = game.mavix.run, game.drone
    assert(run and drone.active and drone.manualCamera and drone.assistHeight == job.height)
    assert(game.clip.private and not game:courseGates())
    if index == 1 then
        local checkpoint = assert(Save.new(host, map, 3).state)
        local files = {}
        local scratch = { read = function(name) return files[name] end,
            write = function(name, value) files[name] = value; return true end }
        local resumed = Game.new(map, Save.new(scratch, map), app.p, checkpoint)
        assert(resumed.state.mavixAccepted == 1 and resumed.state.mavixCompleted == 0 and not resumed.mavix.run)
        assert(resumed.player.x == map[job.place][1] and resumed.player.y == map[job.place][2])
        resumed:launch()
        assert(resumed.mavix.run and resumed.mavix.run.progress == 0 and resumed.state.cash == beforeCash)
        assert(app:controlMode() == "mavix")
        shot("mavix-04-controls")
        app:playEvent({ action = true })
        assert(not app:controlMode() and run.progress == 0 and not drone.returning)
        assert(Save.new(host, map, 3).state.controlCardsSeen == 9)
        assert(game:primaryAction() == "mavixShutter")
        game:action()
        assert(not drone.returning and run.progress == 0)
        app:open("pause")
        assert(app.options[4][1] == "Return + land")
        app.options[4][2]()
        assert(app.screen == "play" and drone.returning)
        drone.z = 1
        game:update(cfg.step, idle)
        assert(state.mavixAccepted == 1 and state.mavixCompleted == 0 and state.cash == beforeCash)
        game:launch()
        run = game.mavix.run
        assert(run and run.progress == 0)
    end

    local mark = run.markers[1]
    if mark.targetX then
        local away = math.atan(mark.y-mark.targetY, mark.x-mark.targetX)
        assert(not run:update({ x = mark.x, y = mark.y, yaw = away, active = true }, 0.1))
        assert(run.progress == 0 and not run.shutterReady and run:objective().text == "Yaw to frame the subject")
        if job.kind == "sweep" then
            local stopped = { x = mark.x, y = mark.y, yaw = away+math.pi, active = true }
            assert(not run:update(stopped, 0.1) and run.progress == 0
                and run:objective().text == "Keep sliding through the shot")
        end
    end
    local start = game.elapsed
    filmPilot.mavix(run, drone, tick, function()
        assert(job.manualShutter and game:primaryAction() == "mavixShutter")
        game:action()
    end, function(marker)
        if index == 2 and marker == 5 then shot("mavix-03-fairway-survey") end
        if index == 3 and marker == 2 then shot("mavix-03-blue-hour-sweep") end
        if index == 1 and marker == 3 then shot("mavix-03-listing-orbit") end
    end)
    assert(run.completed and state.cash == beforeCash, "Payment is released once the aircraft lands")
    returnAndLand()
    local minimum = ({ 24, 52, 23 })[index]
    assert(game.elapsed-start >= minimum, job.title .. " is too short to show its full shot plan")
    print(string.format("PASS %s flew %d marks at 5 Hz stick changes and landed in %.1fs",
        job.title, #run.markers, game.elapsed-start))
    assert(state.cash == beforeCash+job.cash and state.mavixCompleted == index and state.mavixAccepted == 0)
    assert(state.subs == beforeSubs and state.clips == beforeClips and not game.reward.data.published)
    game:action()
    local restored = Save.new(host, map, 3).state
    assert(restored.mavixCompleted == index and restored.equipped == 4 and restored.cash == state.cash)
    if index < 3 then
        local _, waiting, detail = game.missions:branch(missions.mavixTracks[index+1])
        assert(waiting == "WAITING" and detail:find("120s", 1, true) and restored.mavixReadyAt == 1200*index)
        visitAcademy()
        game:action()
        finishDialogue()
        assert(state.mavixAccepted == 0)
        state.playDeciseconds = state.mavixReadyAt
    end
end

visitAcademy()
game:action()
finishDialogue()
game:action()
finishDialogue()
assert(state.mavixAccepted == 0 and state.mavixCompleted == 3)
local watchIndex, watch = missions.mavixTracks[4], jobs[4]
local _, watchStatus, watchRequirement = game.missions:branch(watchIndex)
assert(watchStatus == "LOCKED" and watchRequirement:find("Plus Battery +2", 1, true))
leaveAcademy()
game:transition(true, map.interior)
assert(game:service(1) == "Plus Battery installed." and state.battery == 1)
assert(select(2, game.missions:branch(watchIndex)) == "LOCKED")
assert(game:service(1) == "Plus Battery installed." and state.battery == 2)
game:transition(false)
state.playDeciseconds = state.mavixReadyAt
visitAcademy()
game:action()
finishDialogue()
assert(state.mavixAccepted == 1 and state.track == watchIndex)
leaveAcademy()
at(watch.place)
game:launch()
local run, drone = game.mavix.run, game.drone
assert(run and drone.active and drone.endurance == game:spec().battery+50 and run.holdTime == 10 and #run.markers == 8)
local watchCash, watchClips = state.cash, state.clips
run.completed = true
drone.battery, drone.z = watch.landingReserve-0.01, 1
game:returnDrone()
game:update(cfg.step, idle)
assert(state.mavixCompleted == 3 and state.mavixAccepted == 1 and state.cash == watchCash)
assert(game.notice.text:find("55% charge", 1, true) and drone.battery == 1)

game:launch()
run = game.mavix.run
local watchStart = game.elapsed
filmPilot.mavix(run, drone, tick, function() error("Breakwater Watch should capture automatically") end,
    function(mark) if mark == 4 then shot("mavix-03-breakwater-watch") end end)
assert(run.completed and drone.battery > watch.landingReserve)
returnAndLand()
assert(state.mavixCompleted == 4 and state.cash == watchCash+watch.cash and state.clips == watchClips)
assert(Save.new(host, map, 3).state.mavixCompleted == 4)
game:action()
print(string.format("PASS Breakwater Watch gates Plus Battery +2, flies eight long takes in %.1fs, checks landing reserve, and saves private pay",
    game.elapsed-watchStart))

at(jobs[3].place)
state.cine = 1
game:garage(2)
game:launch()
assert(game.drone.active and game.drone.manualCamera and app:controlMode() == "cine")
shot("mavix-05-cinewhoop-controls")
app:playEvent({ action = true })
assert(not app:controlMode() and not game.drone.returning and Save.new(host, map, 3).state.controlCardsSeen == 13)

local clip = Clips.new({}, nil)
clip.cameraOnly, clip.duration, clip.gaps, clip.moving = true, 20, 3, 16
assert(clip:uploadSeconds() == 18)
assert(clip:qualifiedForUpload("landed") and not clip:qualifiedForUpload("crashed"))
clip.impacts = 1
local posted, reason = clip:qualifiedForUpload("landed")
assert(not posted and reason == "Mavix clips need a clean landing and 95 RAD.")
clip.impacts, clip.duration = 0, 17
posted, reason = clip:qualifiedForUpload("landed")
assert(not posted and reason == "Mavix clips need 18 seconds of piloted flight.")
clip.duration, clip.private = 30, true
posted, reason = clip:qualifiedForUpload("landed")
assert(not posted and not reason, "Private work stays off the public feed without displaying a clip failure.")
print("PASS Walk-in camera academy, showroom flyover, separate camera tutorials, manual listing shutter and automatic contracts")
