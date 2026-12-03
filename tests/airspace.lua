local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
local Airspace, content = import("gameplay.airspace"), import("data.airspace")
local encounters = import("data.encounters")
local deckBit = import("data.expansion").bits.deck
local spanish = import("engine.locale").translator(1)
local mathx = import("engine.mathx")
local step = import("config").step
local idle = { x = 0, y = 0, z = 0, yaw = 0 }
Airspace.prepare(map)

local function setup(point, changes)
    local state, files, played, buzzed = Save.defaults(map), {}, {}, {}
    state.story, state.whoop, state.x, state.y = 5, 1, point[1], point[2]
    state.controlCardsSeen = 1
    for name, value in pairs(changes or {}) do state[name] = value end
    local platform = setmetatable({
        play = function(effect) played[effect] = (played[effect] or 0)+1 end,
        haptic = function(effect) buzzed[effect] = (buzzed[effect] or 0)+1 end,
    }, { __index = app.p })
    local disk = {
        read = function(key) return files[key] end,
        write = function(key, value) files[key] = value; return true end,
    }
    return Game.new(map, Save.new(disk, map), platform, state), disk, played, buzzed
end

local function tick(g, frames)
    for _ = 1, frames do g:update(step, idle) end
end

local function shot(g, name)
    app.g = g
    app:open("play")
    app:draw()
    host.snapshot(name .. ".png")
end

local function finishTalk(g)
    for _ = 1, 45 do
        if not g.dialogue then return end
        g:action()
    end
    error("Dialogue did not finish")
end

local park = encounters.discussions.redditPark.lines
assert(park[1][1] == "gearKev" and park[1][2]:find("Which FPV sim", 1, true))
assert(park[2][1] == "gearKev" and park[2][2]:find("Takeoff FPV", 1, true))
assert(park[3][1] == "spider" and park[3][3] == "newsBreak")
assert(spanish(park[3][2]) ~= park[3][2])
local devs = encounters.discussions.devAlley.lines
assert(devs[4][1] == "wren" and devs[5][1] == "spider" and devs[5][3] == "newsBreak")
assert(devs[6][1] == "wren" and devs[6][2]:find("in cash", 1, true) and devs[7][2]:find("wallet", 1, true))
assert(devs[8][2] == "Gotta go." and devs[9][1] == "vera")
assert(spanish(devs[5][2]) ~= devs[5][2] and spanish(devs[6][2]) ~= devs[6][2])
for _, line in ipairs(content.interview) do assert(spanish(line[2]) ~= line[2], line[2]) end
print("PASS park context, both Spider reports, and Spanish interview localization")

do
    local run, files = setup(map.mallInterior.pad, { inside = 2, mallBrief = 1 })
    run:launch()
    assert(run.mall.run)
    run.mall.run.finished, run.drone.active = true, false
    run.bus:emit("land")
    local resumed = Save.new(files, map)
    assert(resumed.state.mallWins == 1 and resumed.state.contentProgress["news.red-tag-faa"] == 1)
    local player = Game.new(map, resumed, app.p, resumed.state)
    player:tickSpiderVideoNews(17)
    assert(not player.stream)
    player:tickSpiderVideoNews(1)
    assert(player.stream.shoutout and player.stream.text:find("OSDGremlinFPV", 1, true))
    local finished = Save.new(files, map)
    assert(finished.state.contentProgress["news.red-tag-faa"] == 2)
    assert(not Game.new(map, finished, app.p, finished.state).redTagNewsRemaining)
    print("PASS delayed Red Tag FAA tip survives reload and runs once")
end

local g, disk, played, buzzed = setup(map.mallInterior.pad, { inside = 2, mallBrief = 1 })
g:launch()
assert(g.drone.active)
tick(g, 114)
local heat, status, warning = g.airspace:status(g.elapsed)
assert(heat == 1 and status == "FAA WATCHING" and g.airspace.peek.heat == 1)
assert(warning and spanish("THE FAA IS WATCHING") ~= "THE FAA IS WATCHING")
assert(played.faaRadio == 1 and not buzzed.faaRadio)
assert(g:primaryAction() == "flightReturn")
shot(g, "44-vegawatch")
tick(g, 80)
heat, status, warning = g.airspace:status(g.elapsed)
assert(heat == 1 and status == "FAA WATCHING" and not warning and played.faaRadio == 1)
shot(g, "44a-vegawatch-steady")
tick(g, 530)
assert(g.drone.active and not g.drone.returning and g.airspace:status() == 2)
assert(played.faaRadio == 2 and not played.faaSiren)
g:finishFlight()
assert(not g.airspace:status() and g.state.faaCase == 0)
print("PASS the FAA warning settles to a watch-only chip during Vega flights")

g, disk, played = setup(map.voltBison, { freestyle = 1, equipped = 3 })
assert(select(3, g:interaction()) == "shaggs")
g:action()
finishTalk(g)
g:launch()
assert(g.drone.active and g.encounters.run and g.encounters.run.gate > 0)
tick(g, 450)
heat, status = g.airspace:status()
assert(g.airspace.watch.profile == "permit")
assert(heat == nil and status == nil and not played.faaRadio and not played.faaSiren)
print("PASS permitted Blue Beast competition has no FAA HUD status or escalation")

g, disk, played, buzzed = setup({ map.faaHq[1]-61, map.faaHq[2]+49 }, { battery = 3, mallWins = 1, expDone = deckBit })
g:launch()
assert(g.drone.active)
tick(g, 626)
heat, status = g.airspace:status()
assert(heat == 3 and status == "FAA WARNING" and played.faaRadio == 2 and buzzed.faaRadio == 1)
for _ = 1, 650 do
    if g.drone.returning then break end
    g:update(step, idle)
end
assert(g.drone.active and g.drone.returning and g.airspace:status() == 4)
assert(played.faaSiren == 1 and buzzed.faaSiren == 1 and g.state.faaCase == 0)
print("PASS monitored unpermitted flight warns then orders an auto-return without detention")

g = setup(map.mallService)
local service
for _, actor in ipairs(g.expansion.actors) do
    if actor.job.place == "mallService" then service = actor; break end
end
assert(service and not g.expansion:actorVisible(service) and not g:locationKnown("mallService"))
assert(not g.missions:contactPreview("mallService", "vega"))
assert(g:interaction() ~= "expansion", "Vega's service line requires a completed Red Tag run")
g.state.mallWins = 1
assert(not g.expansion:actorVisible(service) and not g:locationKnown("mallService"),
    "The aisle clear sends players to Leftovers before Vega opens the exterior line.")
g.state.foodPaid = 1
assert(not g.expansion:actorVisible(service), "Finish the Patch Alley conversation before showing Vega.")
g.state.devTalk = 1
assert(g.expansion:actorVisible(service) and g:locationKnown("mallService") and g:interaction() == "expansion")
assert(g.missions:contactPreview("mallService", "vega") == "mission")
g.state.expDone = deckBit
local function vegaRole()
    local role
    for _, entry in ipairs(app.renderer:actors(g)) do
        local actor = entry.actor
        if actor.id == "vega" then
            assert(not role, "Only one Vega may be rendered in a loading area")
            role = actor.contact or actor.job.place
        end
    end
    return role
end
assert(vegaRole() == "mallService", "Talk to Vega on the service line")
g.player.x, g.player.y = table.unpack(map.faaStaging)
assert(vegaRole() == "faaStaging", "Moving to the service fence should show the story contact")

g = setup(map.faaStaging, { mallWins = 1, mallBrief = 1 })
assert(select(3, g.airspace:branch()) == "Finish One More Take")
g, disk, played, buzzed = setup(map.faaStaging, { mallWins = 1, mallBrief = 1, expDone = deckBit })
assert(g.airspace:branch() == content.steps.contact)
assert(g:interaction() == "faa" and select(3, g:interaction()) == "tip")
g:action()
finishTalk(g)
assert(g.state.faaCase == 1 and g:mission() == content.steps.launch)

g:action()
assert(g.drone.active and g:mission() == content.steps.shot)
g:finishFlight()
assert(g.state.faaCase == 1 and g:mission() == content.steps.launch and g.state.clips == 0)
g:action()
assert(g.drone.active)
for _ = 1, 210 do
    if g.drone.returning then break end
    local d = g.drone
    local dx, dy = mathx.axes((map.faaShot[1]-d.x)/29, (map.faaShot[2]-d.y)/29)
    g:update(step, { x = dx, y = dy, z = 0, yaw = 0 })
end
assert(g.drone.returning and g:mission() == content.steps.returnFlight)
assert(g.airspace.shutter.closed > 0 and played.faaShutter == 1)
assert(played.faaSiren == 1 and buzzed.faaSiren == 1)
shot(g, "45-faa-fence")
for _ = 1, 200 do
    if g.state.faaCase == 2 then break end
    g:update(step, idle)
end
assert(g.state.faaCase == 2 and g.room == map.faaInterior and g.state.clips == 0)
assert(g.state.subs == 0 and not g.reward, "A short evidence flight still advances the story without posting.")
assert(played.faaCustody == 1 and buzzed.faaCustody == 1)
shot(g, "46-faa-intake")

local saved = Save.new(disk, map)
assert(saved.state.faaCase == 2 and saved.state.inside == 3)
g = Game.new(map, saved, app.p, saved.state)
assert(g.room == map.faaInterior and not g.drone.active)
assert(select(2, g.airspace:examBranch()) == "LOCKED" and select(3, g.airspace:interaction(g)) == "question")
tick(g, 40)
assert(g.dialogue and g.dialogue.required and g.intro and g.intro.name == content.people.holt.name)
shot(g, "47-faa-holt")
g:action()
g:advanceDialogue(true)
assert(g.dialogue.line == 1 and g.state.faaCase == 2)
assert(content.interview[1][2]:find("ordered you to land", 1, true))
assert(content.interview[2][2]:find("remain silent", 1, true))
assert(content.interview[3][2]:find("right to a lawyer", 1, true))
assert(content.interview[4][1] == "player")
local prompts = { "spotter", "insurance", "Part 107", "250 grams" }
local nextPrompt = 1
for i = 1, #content.interview do
    assert(g.dialogue.line == i)
    local line = content.interview[i][2]
    local prompt = prompts[nextPrompt]
    if prompt and line:find(prompt, 1, true) then
        if prompt == "insurance" then shot(g, "48-faa-interview") end
        nextPrompt = nextPrompt+1
    end
    g:action()
end
assert(nextPrompt > #prompts and not g.inside)
assert(g.dialogue.optional and g.dialogue.lines[2][1] == "bot" and g.dialogue.lines[2][2]:find("Part 107", 1, true))
for _ = 1, 9 do if g.dialogue then g:action() end end
assert(not g.dialogue)
assert(g.state.faaCase == 3 and select(2, g.airspace:branch()) == "COMPLETE")
assert(g.player.x == map.faaHq[1] and g.player.y == map.faaHq[2])
assert(not g.mounted and not g.bike)
saved = Save.new(disk, map)
assert(saved.state.faaCase == 3 and saved.state.inside == 0)
assert(saved.state.introduced & content.people.holt.introBit ~= 0)
g:action()
assert(g.room == map.faaInterior and not g.dialogue)
assert(select(2, g.airspace:examBranch()) == "AVAILABLE")
g:launch()
assert(not g.drone.active and g.notice.text == "Flying is prohibited inside headquarters.")
g:action()
assert(not g.inside)
print("PASS loading-door flight, arrest, required interview, warning release, and exam availability after Holt")
