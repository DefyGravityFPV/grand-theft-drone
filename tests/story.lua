local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, Camera = import("gameplay.game"), import("engine.save"), import("engine.camera")
local clips, Terminal = import("gameplay.clips"), import("ui.terminal")
local map, cfg, defs = import("data.downtown"), import("config"), import("data.missions")
local expansion = import("data.expansion")
local mall = import("data.mall")
local rc = import("data.rc")
local licensing = import("data.part107")
local clamp = import("engine.mathx").clamp
local files = {}
local storage = {
    read = function(name) return files[name] end,
    write = function(name, payload) files[name] = payload; return true end,
}
local state = Save.defaults(map)
state.story, state.whoop = 5, 1
local g = Game.new(map, Save.new(storage, map), app.p, state)
app.g = g
app:open("play")
local idle = { x = 0, y = 0, z = 0, yaw = 0 }

local function at(point)
    g.player.x, g.player.y, g.player.vx, g.player.vy = point[1], point[2], 0, 0
    g.camera = Camera.new(point[1], point[2], g.room)
    g.bubble, g.notice = nil, nil
    assert(g.space:floor(point[1], point[2], 7) == 0, "Contact or launch pad is obstructed")
    g:updateRoute()
end

local function talk()
    for _ = 1, 50 do
        if not g.dialogue then return end
        g:action()
    end
    error("Required dialogue did not finish")
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

local function shown(list, name)
    for i, item in ipairs(list) do if item[1] == name then return item, i end end
end

do
    local App = import("app")
    local adapter = {}
    for name, value in pairs(app.p) do adapter[name] = value end
    adapter.read = function() end
    adapter.write = function() return true end
    local opening = App.new(adapter, map)
    local first = Save.defaults(map)
    first.pilotIntroSeen = 1
    opening.g = Game.new(map, opening.save, adapter, first)
    local pilot = opening.g.player
    pilot.x, pilot.y = map.dumpster[1], map.dumpster[2]
    opening:open("play")
    assert(opening.g:primaryAction() == "dumpster")
    opening:frame({ action = true }, cfg.step)
    assert(opening.g.venueCard and opening.g.venueCard[1] == "alley" and not opening.g.dialogue)
    opening:frame({ action = true }, cfg.step)
    assert(not opening.g.venueCard and not opening.g.dialogue)
    opening:frame({ action = true }, cfg.step)
    assert(not opening.g.venueCard and opening.g.dialogue)
    print("PASS Bot's Alley card precedes Bot even when interaction is pressed before the first location frame")
end

at({ map.djxHq[1], map.djxHq[2]+22 })
assert(g:primaryAction() == "djxEnter")
shot("djx-headquarters")
g:action()
assert(g.room == map.djxInterior and g.state.inside == 7)
local savedLobby = Save.new(storage, map)
assert(savedLobby.state.inside == 7 and Game.new(map, savedLobby, app.p, savedLobby.state).room == map.djxInterior)
at(map.djxInterior.desk)
assert(g:primaryAction() == "djxDesk" and g:characterCue() == "djxDesk")
g:launch()
assert(not g.drone.active and g.space:floor(g.room.staff[1], g.room.staff[2], 7) > 0)
shot("djx-lobby")
g:action()
assert(g.dialogue and g.dialogue.optional and g.dialogue.lines[1][1] == "djxDesk")
shot("djx-reception")
talk()
at(map.djxInterior.demoConsole)
assert(g:primaryAction() == "djxAutopilot" and #g.djxDemo.actors == 3)
g:action()
for index, actor in ipairs(g.djxDemo.actors) do
    assert(actor.x == map.djxInterior.demoRoutes[index][1][1] and actor.phase == "travel")
end
local inspection
for _ = 1, 360 do
    g:update(cfg.step, idle)
    for _, actor in ipairs(g.djxDemo.actors) do
        if actor.inspecting then inspection = true end
    end
    if inspection then break end
end
assert(inspection)
g.camera = Camera.new(map.djxInterior.demoStatus[1], 204, g.room)
shot("djx-autopilot-theater")
local docked
for _ = 1, 900 do
    g:update(cfg.step, idle)
    local actor = g.djxDemo.actors[1]
    if actor.phase == "dock" and actor.z <= 6 then docked = true; break end
end
assert(docked, "The demonstration aircraft should descend onto its pad")
at(map.djxInterior.entry)
g:action()
assert(not g.inside and g.player.x == map.djxHq[1] and g.player.y == map.djxHq[2])
print("PASS DJX plaza, public lobby, restricted access, receptionist, autopilot theater, and indoor save reload")

app:open("missions", "main")
assert(shown(app.options, "Guerilla Whooping at Red Tag") and not shown(app.options, "Special Research"))
assert(shown(app.options, "Guerilla Whooping at Red Tag")[4]():find("Film two laps", 1, true))
assert(not shown(app.options, "The Drone Chooses the Pilot") and not shown(app.options, "First Flight"))
assert(not shown(app.options, "Off the Books") and not shown(app.options, "Inside the Workshop"))
assert(not shown(app.options, "Unauthorized Upload") and not shown(app.options, "On the Record"))
app:open("missions", "side")
assert(shown(app.options, "Last Pack Cup")[4]():find("finish the main story", 1, true))
assert(not shown(app.options, "Last Pack Cup")[4]():find("On the Record", 1, true))
local caseSponsor = import("data.campaign").sponsors[3]
assert(caseSponsor.need == "Finish the main story")
app:open("missions", "history")
assert(shown(app.options, "The Drone Chooses the Pilot")[4]() and shown(app.options, "First Flight")[4]())
assert(not g:locationKnown("recordsDoor") and not g:locationKnown("stormLab") and not g:locationKnown("stormPad"))
app:open("map")
app:menuEvent({ action = true })
assert(not shown(app.options, "Floodway Repair Co-op") and not shown(app.options, "Records annex"))
assert(not g:locationKnown("faaStaging") and not g:locationKnown("recordDesk"))
assert(not shown(app.options, "Red Tag service fence") and not shown(app.options, "Airspace review desk"))
app:open("play")
at(map.devAlley)
assert(select(3, g:interaction()) ~= "devAlley")
state.mallWins, state.mallBrief, state.track = 1, 1, defs.mallTracks[1]
assert(g:followMain(defs.mallTracks[1]) and state.track == defs.food.trackIndex)
assert(g:target() == map.beerGoggles[1])
at(map.beerGoggles)
assert(g:primaryAction() == "beerEnter")
g:action()
assert(g.room == map.beerInterior and g:target() == map.beerInterior.food[1])
assert(g.route and #g.route >= 2 and g.route[#g.route].x == map.beerInterior.food[1])
at(map.beerInterior.food)
assert(g:primaryAction() == "foodPickup")
assert(g:missionContact() == "foodPickup")
g:action()
talk()
assert(g:target() == map.beerInterior.entry[1])
at(map.beerInterior.entry)
assert(g:primaryAction() == "out")
g:action()
assert(state.foodJob == 1 and state.track == defs.food.trackIndex and g:target() == map.devAlley[1])
at(map.devAlley)
assert(g:primaryAction() == "foodDropped")
g:action()
assert(state.foodPaid == 1 and g.dialogue and g:mission() == defs.food.after)
local deck = defs.expansionByPlace.garageDeck
assert(select(3, g.missions:branch(deck)) == "Finish Leftovers in Patch Alley")
talk()
assert(state.devTalk == 1 and state.track == defs.borrowedIndex and state.cash == cfg.startingCash+65)
assert(select(2, g.missions:branch(defs.expansionByPlace.mallService)) == "AVAILABLE")
assert(select(2, g.missions:branch(defs.mallTracks[2])) == "LOCKED",
    "The main route continues to Borrowed Gear while Food Court waits for the interview.")
app:open("missions", "side")
local checkout = assert(shown(app.options, "Whoop the Food Court"))
assert(checkout[3]() == "LOCKED" and checkout[4]():find(mall.checkoutRequirement, 1, true))
assert(not checkout[4]():lower():find("interview", 1, true) and not checkout[4]():find("Unauthorized Upload", 1, true))
app:open("play")
assert(select(3, g.missions:branch(deck)) == "Finish Borrowed Gear with Spider")
g:action() -- dismiss the delivery recap
at(map.beerGoggles)
g:action()
assert(g.room == map.beerInterior and g:target() == map.beerInterior.loaners[1])
at(map.beerInterior.loaners)
assert(g:primaryAction() == "borrowedGear" and g:missionContact() == "borrowedGear")
g:action()
for _ = 1, 30 do
    if not g.dialogue then break end
    if g.intro then app:draw() end
    app:playEvent({ action = true })
end
assert(app.screen == "loaners" and #app.options == 4)
shot("120-borrowed-gear-choice")
app:menuEvent({ nav = 1, action = true })
assert(app.screen == "loaners" and state.borrowedGear == 1
    and app.notice == "Finish Bash & Break Shakedown or its short trial")
app:menuEvent({ nav = -1, action = true })
assert(app.screen == "play" and state.borrowedGear == rc.borrowedSelected)
assert(Save.new(storage, map).state.borrowedGear == state.borrowedGear)
assert(g:target() == map.beerInterior.entry[1])
at(map.beerInterior.entry)
g:action()
assert(g:target() == map.rcCar[1])
at(map.rcCar)
g:action()
talk()
g:action()
assert(g.rc.run.trial == rc.borrowedTrials[1] and g.rc.run.laps == 2)
local loanerSubs, previousClips = state.subs, state.clips
g.rc:finish(g)
assert(state.subs == loanerSubs+rc.borrowedSubs and state.clips == previousClips+1)
assert(state.track == deck and state.rcCarBest == 0 and state.cash == cfg.startingCash+65)
assert(g.rc:branch(rc.byPlace.rcCrawler) and not g.rc:branch(rc.byPlace.rcSprint))
assert(select(2, g.missions:branch(defs.borrowedIndex)) == "COMPLETE")
assert(g.reward.data.featured and g.reward.data.published)
g.vehicleCard = nil
shot("121-borrowed-gear-recap")
g:action()
print("PASS Leftovers unlocks Borrowed Gear, choosing a short loaner trial, and the parking-deck follow-up")

state.expDone = expansion.bits.deck
assert(g:followMain(deck) and state.track == defs.airspaceIndex)
assert(select(3, g.missions:branch(defs.recordsIndex)) == "Finish Unauthorized Upload")
assert(select(3, g.missions:branch(defs.examIndex)) == "Finish Unauthorized Upload")
state.faaCase = 3
assert(select(3, g.missions:branch(defs.recordsIndex)) == licensing.requirement)
local filming = defs.branches[defs.expansionByPlace.followPad].expansion
local studio = defs.branches[defs.expansionByPlace.creatorPad].expansion
assert(g.expansion:requirement(filming) == licensing.requirement and g.expansion:requirement(studio) == licensing.requirement)
assert(g:followMain(defs.airspaceIndex) and state.track == defs.examIndex)
at(map.faaHq)
app:playEvent({ action = true })
assert(g.room == map.faaInterior and g:target() == map.faaInterior.examDesk[1])
at(map.faaInterior.examDesk)
shot("116-part-107-desk")
local function openExam(firstVisit)
    app:playEvent({ action = true })
    if firstVisit then
        assert(g.intro and g.intro.portrait == "elliot" and g.dialogue.lines == licensing.intake and state.elliotSeen == 0)
        shot("152-elliot-bixley-intro")
        for _ = 1, #licensing.intake+1 do app:playEvent({ action = true }) end
        assert(not g.intro and not g.dialogue and Save.new(storage, map).state.elliotSeen == 1)
    end
    assert(app.screen == "partExam" and not app.exam.positions)
    return app.exam
end

local function attempt(wrong)
    local score = 0
    for i, question in ipairs(app.exam.questions) do
        local answer = i <= wrong and question.correct%4+1 or question.correct
        if i == 1 and wrong == 1 then shot("117-part-107-test") end
        if not app.exam.answered then app:menuEvent({ nav = answer-1, action = true }) end
        if i > wrong then score = score+1 end
        assert(app.exam.answered == answer and app.exam.score == score and app.exam.index == i)
        app:menuEvent({ action = true })
    end
    assert(app.exam.result)
    shot(wrong == 1 and "118-part-107-issued" or "119-part-107-retest")
    app:menuEvent({ action = true })
end
local firstExam = openExam(true)
local firstSeed = state.examSeed
assert(firstSeed > 0 and Save.new(storage, map).state.examSeed == firstSeed)
local wrongFirst = firstExam.questions[1].correct%4+1
app:menuEvent({ nav = wrongFirst-1 })
assert(Save.new(storage, map).state.examAnswers == 0)
app:menuEvent({ action = true })
assert(app.exam.answered == wrongFirst and Save.new(storage, map).state.examAnswers == wrongFirst)
app:menuEvent({ back = true })
assert(app.screen == "play" and openExam().answered == wrongFirst)
app:menuEvent({ back = true })
local savedExam = Save.new(storage, map)
state = savedExam.state
g = Game.new(map, savedExam, app.p, state)
app.g = g
assert(g.room == map.faaInterior and state.examSeed == firstSeed)
local resumedExam = openExam()
assert(resumedExam.index == 1 and resumedExam.answered == wrongFirst and resumedExam.score == 0)
for i, question in ipairs(firstExam.questions) do
    local resumed = resumedExam.questions[i]
    assert(resumed.prompt == question.prompt and resumed.correct == question.correct
        and table.concat(resumed.answers) == table.concat(question.answers))
end
attempt(2)
assert(state.partCert == 0 and state.examRetry > 0 and g.expansion:requirement(filming) == licensing.requirement)
app:open("career")
app:menuEvent({ action = true })
assert(app.screen == "careerStats" and not shown(app.options, "Part 107"))
app:open("play")
local retake = Save.new(storage, map).state
assert(retake.examRetry == state.examRetry and select(3, g:primaryAction()) == "examWait")
assert(retake.examSeed > 0 and retake.examSeed ~= firstSeed and retake.examAnswers == 0)
app:playEvent({ action = true })
assert(app.screen == "play")
for _ = 1, state.examRetry do g:update(cfg.step, idle) end
assert(state.examRetry == 0 and select(3, g:primaryAction()) == "exam")
assert(openExam().index == 1 and state.examSeed == retake.examSeed)
attempt(1)
local issuedSave = Save.new(storage, map)
local issued = issuedSave.state
assert(state.partCert == 1 and issued.partCert == 1 and issued.examSeed == 0 and issued.examAnswers == 0)
do
    app.g = Game.new(map, issuedSave, app.p, issued)
    app:open("pause")
    shown(app.options, "Pilot career")[2]()
    app:menuEvent({ action = true })
    local certificate = app.options[1]
    assert(app.screen == "careerStats" and certificate[1] == "Part 107" and certificate[3]() == "CERTIFICATE ISSUED")
    shot("part-107-career-overview")
    app.g = g
    app:open("play")
    print("PASS Career overview shows Part 107 only after issuance and retains it after reload")
end
assert(state.storyBreak == 2 and state.track == 0 and Save.new(storage, map).state.storyBreak == 2)
assert(select(2, g.missions:branch(defs.recordsIndex)) == "LOCKED")
do
    local paused = assert(Save.decode(Save.encode(state, 1), map))
    local files = {}
    local scratch = { read = function(name) return files[name] end,
        write = function(name, value) files[name] = value; return true end }
    local saved = Save.new(scratch, map)
    assert(saved:write(paused))
    local grounded = Game.new(map, saved, app.p, paused)
    paused.playDeciseconds = paused.storyBreakUntil-151
    grounded:checkpointWaitingTime()
    assert(saved.seq == 1)
    paused.playDeciseconds = paused.playDeciseconds+1
    grounded:checkpointWaitingTime()
    local resumed = assert(Save.new(scratch, map).state)
    assert(resumed.playDeciseconds == paused.playDeciseconds and resumed.storyBreakUntil == paused.storyBreakUntil
        and resumed.storyBreak == 2 and resumed.storyBreakActivity == 0,
        "A grounded wait after Part 107 should persist a bounded active-play checkpoint")
end
state.playDeciseconds = state.storyBreakUntil
assert(select(3, g.missions:branch(defs.recordsIndex)) == "Finish a side job or post a clean free-flight line.")
do
    local paid = assert(Save.decode(Save.encode(state, 1), map))
    local scratch = { read = function() end, write = function() return true end }
    local optional = Game.new(map, Save.new(scratch, map), app.p, paid)
    optional:transition(false)
    optional:transition(true, map.interior)
    optional:completeWorkOrder(defs.bench, 0, "Repair shipped.")
    assert(paid.storyBreakActivity == 1 and paid.cash > state.cash and optional.reward)
    assert(select(3, optional.missions:branch(defs.recordsIndex)) == "Finish your visit to /r/fpv park")
end
state.storyBreakActivity = 1
state.cine, state.equipped = 1, 2
assert(not g.expansion:requirement(filming) and g.expansion:requirement(studio) == studio.subText)
state.subs = studio.subGoal
assert(not g.expansion:requirement(studio))
state.subs = 10
state.cine, state.equipped = 0, 1
at(map.faaInterior.entry)
app:playEvent({ action = true })
assert(select(3, g.missions:branch(defs.recordsIndex)) == "Finish your visit to /r/fpv park")
assert(state.track == 0 and not g.inside)
print("PASS FAA attempt resumes after Back and reload, preserves choices, and gates retake and commercial unlocks")
at(map.redditPark)
g:action()
talk()
assert(state.parkTalk == 1 and state.subs == 310)
g.stream = nil
app:open("missions", "main")
local cashGoal, cashRow = shown(app.options, "Workshop budget")
assert(cashGoal and cashGoal[3]() == "$115 / $750" and cashGoal[4]():find("$950", 1, true))
assert(shown(app.options, "Discover Reddit Park") and shown(app.options, "Earn subs"))
for _, qualification in ipairs(defs.records.qualifications) do
    local goal = assert(shown(app.options, qualification.title))
    assert(goal[3]() == "CHOOSE ONE" and goal[4]() == qualification.text)
end
app.selected = cashRow
shot("102-cash-goal")
app:open("play")
assert(select(3, g.missions:branch(defs.recordsIndex)) == "Finish Rolling Take, Meadow Open, or Find the Line")
state.expDone, state.subs = state.expDone | expansion.bits.rolling, expansion.dockSubs-1
assert(select(3, g.missions:branch(defs.recordsIndex)) == "Reach 2,500 subs" and not g:locationKnown("recordsDoor"))
app:open("missions", "main")
assert(shown(app.options, "Flying credentials")[3]() == "COMPLETE" and not shown(app.options, "Meadow Open"))
local subsGoal, subsRow = shown(app.options, "Earn subs")
assert(subsGoal and subsGoal[3]() == "2499 / 2500 SUBS" and subsGoal[4]():find("1 to go.", 1, true))
app.selected = subsRow
shot("87-main-story-gates")
app:open("play")
state.subs = state.subs+1
state.cash = defs.records.cashGoal-1
assert(select(3, g.missions:branch(defs.recordsIndex)) == defs.records.cashText)
at(map.recordsDoor)
assert(g:primaryAction() ~= "recordsBrief" and not g:locationKnown("recordsDoor"))
app:open("missions", "main")
local recordsBudget = shown(app.options, defs.records.title)
assert(recordsBudget and recordsBudget[4]():find("$349 / $350", 1, true))
assert(not shown(app.options, "Earn subs"))
app:open("play")
state.cash = defs.records.cashGoal
assert(state.borrowedGear == rc.borrowedComplete and state.rcCarBest == 0)
assert(select(3, g.missions:branch(defs.recordsIndex)) == defs.records.driving.text and not g:locationKnown("recordsDoor"),
    "The required loaner trial is not a full RC driving clear")
state.rcCarBest = 1800
assert(select(3, g.missions:branch(defs.recordsIndex)) == defs.records.workshop.text and not g:locationKnown("recordsDoor"))
state.chargeJobs = 1
assert(g:locationKnown("recordsDoor") and not g:locationKnown("stormPad"))
do
    local legacy = Save.defaults(map)
    legacy.story, legacy.recordsJob = 5, 1
    local store = { read = function() end, write = function() return true end }
    local save = Save.new(store, map)
    local continuing = assert(Save.decode(Save.encode(legacy, 1, 32), map))
    local resumed = Game.new(map, save, app.p, continuing)
    assert(resumed.missions:branch(defs.recordsIndex) == defs.records and resumed:locationKnown("recordsDoor"))
    assert(not defs.records.driving.complete(continuing) and not defs.records.workshop.complete(continuing))
    legacy.rcCarBest, legacy.benchJobs = 1800, 1
    local earned = assert(Save.decode(Save.encode(legacy, 2, 32), map))
    assert(defs.records.driving.complete(earned) and defs.records.workshop.complete(earned))
end
at(map.recordsDoor)
assert(g:primaryAction() == "recordsBrief")
g:action()
talk()
g:action()
assert(g.room == map.recordsInterior and state.recordsJob == 1 and state.inside == 5)
assert(g.route and #g.route > 1 and g:target() == map.recordsInterior.safe[1])
assert(Save.new(storage, map).state.inside == 5)
at(map.recordsInterior.safe)
assert(g:primaryAction() == "recordsTerminal")

local raw = { x = 0, y = 0, yaw = 0, z = -1, action = true, puzzleSwitches = { -1, -1, -1, -1 } }
app:frame(raw, cfg.step)
assert(app.screen == "terminal" and app.terminal.useSwitches)
raw.action, raw.switchLaunch, raw.map = false, true, true
local puzzle = app.terminal
local function watch()
    for _ = 1, 180 do
        if puzzle.phase == "echo" then return end
        app:menuEvent(raw, cfg.step)
    end
    error("Sequence did not reach input phase")
end
shot("88-archive-memory")
watch()
local wrong = puzzle.sequence[1]%4+1
raw.puzzleSwitches[wrong] = 1
app:menuEvent(raw, cfg.step)
assert(puzzle.phase == "retry" and puzzle.entered == 0)
watch()
for round, length in ipairs({ 5, 6, 7 }) do
    assert(puzzle.round == round and puzzle:length() == length, "The archive rounds should require five, six and seven signals")
    for i = 1, length do
        local slot = puzzle.sequence[i]
        local original = raw.puzzleSwitches[slot]
        raw.puzzleSwitches[slot] = 0
        app:menuEvent(raw, cfg.step)
        assert(puzzle.entered == i-1, "Three-position center counted as a press")
        raw.puzzleSwitches[slot] = -original
        app:frame(raw, cfg.step)
        assert(not g.drone.active and app.screen == "terminal", "Switch leaked into a normal flight/map action")
    end
    if round < 3 then watch() end
end
assert(puzzle.phase == "align")
shot("89-archive-alignment")
for _ = 1, 520 do
    if app.screen ~= "terminal" then break end
    raw.x = clamp((puzzle.ringX-puzzle.x)/32, -1, 1)
    raw.y = clamp((puzzle.ringY-puzzle.y)/32, -1, 1)
    raw.yaw = puzzle.trim > -90 and -0.85 or 0
    app:menuEvent(raw, cfg.step)
end
assert(app.screen == "play" and state.recordsJob == 2 and g:target() == g.room.entry[1])
assert(Save.new(storage, map).state.recordsJob == 2)
local keyboard, random = Terminal.new(function() return 1 end, {}), function() return 1 end
for _ = 1, 150 do keyboard:update(idle, cfg.step) end
assert(keyboard.phase == "echo" and not keyboard.useSwitches)
keyboard:update({ x = -1 }, cfg.step)
keyboard:update({ x = -1 }, cfg.step)
assert(keyboard.entered == 1)
keyboard:update(idle, cfg.step)
keyboard:update({ x = -1 }, cfg.step)
assert(keyboard.entered == 2)
assert(not Terminal.new(random, { puzzleSwitches = { -1 } }).useSwitches)
at(map.recordsInterior.entry)
g:action()
assert(g.room == nil and g:primaryAction() == "recordsHandoff")
g:action()
talk()
assert(state.recordsJob == 3 and g:locationKnown("stormPad") and not g:locationKnown("stormLab"))
assert(state.track == defs.expansionByPlace.stormPad)
g:action()
print("PASS main story credential gates, annex entry, four-switch and stick input, alignment, ledger and unlock")

at(map.stormPad)
g:action()
assert(g.dialogue)
for _, line in ipairs(g.dialogue.lines) do
    assert(not line[2]:find("AirPass", 1, true) and not line[2]:find("SkyGrid", 1, true))
end
talk()
state.expDone = state.expDone | expansion.bits.research | expansion.bits.frameup
at(map.manifestPier)
g:action()
assert(g.dialogue and g.dialogue.required and not g:locationKnown("stormLab"))
local reveal, manifest
for _, line in ipairs(g.dialogue.lines) do
    assert(not line[2]:find("AirPass", 1, true))
    if line[2]:find("Skynet", 1, true) and line[2]:find("SkyGrid", 1, true)
        and line[2]:find("relay", 1, true) and line[2]:find("DJX", 1, true) then reveal = true end
    if line[2]:find("signed ledger", 1, true) and line[2]:find("DJX", 1, true)
        and line[2]:find("before you", 1, true) then manifest = true end
end
assert(reveal and manifest)
talk()
assert(g:locationKnown("stormLab") and state.track == defs.labIndex)
g:action()
at(map.stormLab)
assert(g:primaryAction() == "labEnter")
g:action()
assert(g.room == map.stormInterior and not g.dialogue and state.stormVisit == 1)
at(map.stormInterior.mina)
g:action()
talk()
assert(state.stormVisit == 2 and state.track == defs.expansionByPlace.relayDock)
at({ 212, 224 })
shot("90-workshop-sim-bank")
at(map.stormInterior.bench)
g:action()
assert(g.lab:spec().id == "cine")
g:action()
assert(g.lab:spec().id == "freestyle")
at(map.stormInterior.pad)
shot("91-workshop-test-floor")
g:action()
assert(g.drone.active and g.drone.spec.id == "freestyle" and state.freestyle == 0 and g.lab.run)
g:finishFlight()
local saved = Save.new(storage, map)
g:checkpoint()
saved = Save.new(storage, map)
assert(saved.state.inside == 4 and saved.state.stormVisit == 2 and saved.state.freestyle == 0)
local oldWorkshop = Save.encode(saved.state, 44, 22):match("^(.*\n)check=%d+\n$")
oldWorkshop = oldWorkshop:gsub("stormVisit=", "do" .. "veVisit=")
local oldCheck = 137
for i = 1, #oldWorkshop do oldCheck = (oldCheck*31 + oldWorkshop:byte(i)) % 65521 end
local imported, importedSequence = Save.decode(oldWorkshop .. "check=" .. oldCheck .. "\n", map)
assert(importedSequence == 44 and imported.inside == 4 and imported.stormVisit == 2)
assert(imported.expDone == saved.state.expDone and imported.introduced & expansion.people.mina.introBit == 0)
print("PASS sealed SkyGrid reveal, manifest evidence, conditional map, workshop arrival and three independent airframes")

g:transition(false)
at(map.skatePark)
g:update(cfg.step, idle)
local skaters = 0
for _, actor in ipairs(g.activity.visible) do if actor.kind == "skater" then skaters = skaters+1 end end
assert(skaters == 2)
shot("92-east-ridge-skate-plaza")

local savedElapsed = g.elapsed
local bowlAir, stairAir, railGrind, droneWithSkaters = false, false, false, false
local rail = map.skateFeatures.grindRail
for sample = 0, 180 do
    g.elapsed = sample*0.04
    g.activity:update(g, g.player)
    local skating, flying = 0, false
    for _, actor in ipairs(g.activity.visible) do
        if actor.kind == "skater" then
            skating = skating+1
            assert(actor == g.activity.skaters[actor.style], "A skater's draw record should be reused")
            if actor.pose == "air" and actor.z > 17 then
                if actor.style == 1 and not bowlAir then
                    bowlAir = true
                    shot("93-skate-bowl-air")
                elseif actor.style == 2 and not stairAir then
                    stairAir = true
                    shot("94-skate-stair-gap")
                end
            elseif actor.pose == "grind" and not railGrind then
                assert(actor.style == 2 and actor.x >= rail[1] and actor.x <= rail[3]
                    and actor.y == rail[2] and actor.z == 5, "The trucks need to meet the rail")
                assert(g.activity:soundNear(actor) == "skateGrind")
                railGrind = true
                shot("95-skate-rail-grind")
            end
        elseif actor.kind == "practiceDrone" and actor.x >= 3220 and actor.y < 275 then
            flying = true
        end
    end
    droneWithSkaters = droneWithSkaters or (flying and skating == 2)
end
assert(bowlAir and stairAir and railGrind and droneWithSkaters,
    "Separate bowl and street tricks should play while a drone flies over the plaza")
g.elapsed = savedElapsed
g.activity:update(g, g.player)
print("PASS East Ridge Plaza skates the bowl, clears the stairs, grinds the rail, and shares the scene with FPV")

local function makeClip(duration, fast)
    local clip = clips.new(g.drone)
    clip.freeFlight, clip.pilotedDistance = true, fast and 350 or 70
    clip.duration, clip.moving, clip.maneuvering = duration, fast and 10 or 2, fast and 4 or 0
    clip.gaps = fast and 3 or 0
    g.clip = clip
end
makeClip(12, false)
g:publishClip("landed")
assert(not g.clipShoutout)
makeClip(8, true)
g:publishClip("landed")
assert(not g.clipShoutout)
makeClip(12, true)
g:publishClip("landed")
assert(g.clipShoutout and not g.stream and not g:resultPending())
local due = g.clipShoutout.at-g.elapsed
assert(due >= 10 and due <= 30)
for _ = 1, math.ceil(due/cfg.step)+2 do g:update(cfg.step, idle) end
assert(g.stream and g.stream.shoutout and g.stream.text:find("gap") and not g:resultPending())
shot("93-spider-clip-toast")
print("PASS only eligible standout uploads schedule a specific delayed non-modal Spider shout-out")

at(map.faaCorner)
for _ = 1, 35 do
    if g.dialogue then break end
    g:update(cfg.step, idle)
end
assert(g.dialogue and g.dialogue.lines[1][1] == "officer" and g.airspace.approaching)
shot("97-faa-sidewalk-stop")
talk()
assert(state.sidewalkStop == 1 and select(2, g.missions:branch(defs.sidewalkIndex)) == "COMPLETE")
assert(g.airspace:speech(g.airspace.officers[4]))
at({ map.faaHq[1]+17, map.faaHq[2]+66 })
shot("98-faa-headquarters")
assert(g.airspace.cruiser.faaCruiser and state.mallWins >= 1)

at(map.rangerPost)
g:action()
assert(g.intro and g.intro.name == "Ranger Soot")
shot("99-ranger-soot")
talk()
assert(Save.new(storage, map).state.introduced & 67108864 ~= 0)
local premiumAds = {
    luminous = "FRANKIEFPV + LUMINOUS", wobbly = "WOBBLY'S CUSTOM", props = "YeetFan",
    receiver = "LAST PACKET", antenna = "LONGEAR", esc = "FIRESTARTER",
    nightcam = "GLINT CAM", goggles = "HOT BOX",
}
local adPlacements = {}
for _, ads in pairs(app.renderer.ads) do
    for _, ad in ipairs(ads) do adPlacements[ad.id] = ad end
end
for id, brand in pairs(premiumAds) do
    local ad = adPlacements[id]
    assert(ad and ad.panel.lines[1] == brand, id .. " needs its live billboard lettering")
    assert(ad.badge == "adbadge_" .. id and app.p.bitmap(ad.badge, 0, 0, 100), id .. " needs its brand badge")
end
local records = import("gameplay.track_records")
assert(#records.tracks == 15)
for _, definition in ipairs(records.tracks) do
    local fast = records.snapshot(state, definition.key, definition.times[1]-1)
    local slow = records.snapshot(state, definition.key, definition.times[3]*1.4)
    assert(fast.place == 1 and fast.rows[1].player)
    assert(slow.place > 3)
    if string.sub(definition.key, 1, 2) == "rc" then
        for _, row in ipairs(slow.rows) do
            assert(row.name ~= "Chase Mojo" and row.name ~= "Capt Vanny" and row.name ~= "Vega FPV")
        end
    else
        assert(slow.rows[#slow.rows].name == "Chase Mojo")
        assert(slow.rows[1].name == (definition.pilots and "Vega FPV" or "Capt Vanny"))
    end
end
app:open("trackBoards")
assert(#app.options == 16 and shown(app.options, "Last Pack Cup") and shown(app.options, "Fox Run Open"))
app.options[1][2]()
assert(app.screen == "trackBoard" and app.backTo == "trackBoards")
assert(shown(app.options, "Track this event"))
app:open("career")
app.options[1][2]()
assert(app.screen == "careerStats" and shown(app.options, "Best video") and shown(app.options, "Track records"))
app:open("thunderdome")
app.options[2][2]()
assert(app.screen == "thunderdomeRound" and app.backTo == "thunderdome")
assert(shown(app.options, "Moss Rippin") and shown(app.options, "Your best"))
assert(shown(app.options, "Track this round") or shown(app.options, "Entry requirements"))
app:open(app.backTo)
assert(app.screen == "thunderdome" and app.selected == 2)
print("PASS sidewalk stop, passing patrols, ranger and ad art, and seeded track ranks")
