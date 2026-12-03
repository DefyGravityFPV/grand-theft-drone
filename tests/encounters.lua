local app, import = assert(loadfile(gtd_bundle))()
local Game, Save, map = import("gameplay.game"), import("engine.save"), import("data.downtown")
local data = import("data.encounters")
local missions = import("data.missions")
local cfg = import("config")
local clamp = import("engine.mathx").clamp
local idle = { x = 0, y = 0, z = 0, yaw = 0 }
local spanish = import("engine.locale").translator(1)

local function gameAt(point, story)
    local state, files = Save.defaults(map), {}
    state.x, state.y, state.story = point[1], point[2], story
    state.whoop = story >= 4 and 1 or 0
    local store = {
        read = function(name) return files[name] end,
        write = function(name, contents) files[name] = contents; return true end,
    }
    return Game.new(map, Save.new(store, map), app.p, state), store
end

local function finishTalk(g)
    for _ = 1, 30 do
        if not g.dialogue then return end
        g:action()
    end
    error("Encounter dialogue did not finish")
end

local function shot(g, name)
    app.g = g
    app:open("play")
    app:draw()
    host.snapshot(name .. ".png")
end

do
    local cast, sources, visited = {}, {}, {}
    for _, name in ipairs({ "content", "encounters", "mall", "expansion", "campaign", "airspace", "rc", "part107" }) do
        local source = import("data." .. name)
        sources[#sources+1] = source
        for id, person in pairs(source.people or {}) do cast[id] = person end
    end
    local function normalize(text)
        return " " .. string.gsub(string.lower(text), "[^%w']+", " "):match("^%s*(.-)%s*$") .. " "
    end
    local function check(node)
        if type(node) ~= "table" or visited[node] then return end
        visited[node] = true
        local character = cast[node[1]]
        if character and character.quote and type(node[2]) == "string" then
            local dialogue = normalize(node[2])
            assert(not dialogue:find(normalize(character.quote), 1, true), node[1] .. " repeats their intro quote")
            for clause in character.quote:gmatch("[^.!?]+") do
                local short = normalize(clause)
                local _, spaces = short:gsub(" ", "")
                assert(spaces < 5 or not dialogue:find(short, 1, true), node[1] .. " repeats an intro line")
            end
        end
        for _, value in pairs(node) do check(value) end
    end
    for _, source in ipairs(sources) do check(source) end
end
print("PASS intro catchphrases stay out of scripted character dialogue")

do
    local Progress = import("engine.content_progress")
    local g, store = gameAt(map.beerGoggles, 5)
    g:transition(true, map.beerInterior)
    g.player.x, g.player.y = table.unpack(map.beerInterior.meet)
    g:action()
    finishTalk(g)
    assert(g.state.beerTalk == 1 and not g.encounters:boothGuest(g))
    g:action()
    assert(not g.dialogue, "Booth replay must wait between clips")
    for _, clip in ipairs(data.beerClips) do
        g.elapsed = g.elapsed+45
        assert(g.encounters:boothGuest(g).guest == clip.guest)
        g:action()
        assert(g.dialogue and g.dialogue.optional)
        finishTalk(g)
        assert(Progress.complete(Save.new(store, map).state, clip.id))
    end
    assert(not g.encounters:boothGuest(g) and not g.encounters:beerClip(g))
    print("PASS Beer Goggles clips introduce their pilots, wait between releases, and stay watched after reload")
end

do
    local Progress = import("engine.content_progress")
    local g = gameAt(map.beerGoggles, 5)
    local room = map.beerInterior
    g:transition(true, room)
    local function at(point) g.player.x, g.player.y = table.unpack(point) end
    local function hearBotHost(expected)
        at(room.meet)
        assert(select(2, g:primaryAction()) == expected)
        g:action()
        local lines = assert(g.dialogue).lines
        for _, line in ipairs(lines) do
            assert(line[1] ~= "spider", "The booth must not speak for Spider while he is at another station")
        end
        finishTalk(g)
        return lines
    end

    g.state.mallWins = 1
    at(room.food)
    assert(g:primaryAction() == "foodPickup")
    assert(hearBotHost("Join the back-booth meetup")[1][1] == "bot" and g.state.beerTalk == 1)

    for index, clip in ipairs(data.beerClips) do
        if index == 2 then
            g.state.foodJob, g.state.foodPaid, g.state.devTalk = 0, 1, 1
            at(room.loaners)
            assert(g:primaryAction() == "borrowedGear")
        end
        g.elapsed = g.elapsed+45
        assert(g.encounters:boothGuest(g) == clip)
        local lines = hearBotHost(clip.title)
        if clip.id == "beer.formula" then assert(string.find(lines[1][2], "Spider's chat", 1, true)) end
        assert(Progress.complete(g.state, clip.id))
    end
    print("PASS the booth meetup and replays stay available with Bot hosting while Spider handles pizza or loaners")
end

local g, store = gameAt(map.redditPark, 5)
g:trackMission(missions.parkIndex)
g:checkpoint()
local beforePark = Save.new(store, map)
g = Game.new(map, beforePark, app.p, assert(beforePark.state))
assert(g.state.parkTalk == 0 and select(2, g.missions:branch(missions.mallTracks[1])) == "LOCKED")
assert(g.state.track == missions.parkIndex and g:mission().title == "Discover Reddit Park")
assert(g:mission().text == "Discover Reddit Park")
assert(data.people.defy.name == "DefyGravityFPV" and data.people.defy.quote == "FPV all the things"
    and data.people.defy.tagline == "absolute nobody")
for _, line in ipairs(data.discussions.redditPark.lines) do
    assert(not line[2]:find("AirPass", 1, true))
    assert(not spanish(line[2]):find("AirPass", 1, true))
    assert(not line[2]:find("SkyGrid", 1, true) and not spanish(line[2]):find("SkyGrid", 1, true))
end
shot(g, "12-reddit-park")
assert(select(3, g:interaction()) == "redditPark")
g:action()
assert(g.intro and g.intro.name == data.people.gearKev.name)
g:action()
g:advanceDialogue(true)
assert(g.dialogue and g.dialogue.required and g.state.parkTalk == 0)
for _ = 1, 24 do
    if g.intro == data.people.defy then break end
    g:action()
end
assert(g.intro == data.people.defy and g.intro.portrait == "defy_avatar")
shot(g, "127-defy-gravity-intro")
g:action()
assert(g.dialogue.lines[g.dialogue.line][2] == "Stick time is stick time - they all make you a better pilot. Play the one that's fun for you.")
assert(g.dialogue.line == #g.dialogue.lines and g.dialogue.lines[g.dialogue.line][1] == "defy")
shot(g, "130-defy-gravity-park-finale")
g:action()
assert(g.state.parkTalk == 1 and g.state.story == 5 and g.state.subs == data.discussions.redditPark.reward.subscribers)
local aisleRace = missions.mallTracks[1]
assert(g.state.track == aisleRace and g.state.storyBreak == 0
    and g.stream.shoutout and not g:resultPending(), "The picnic group's last line should track Red Tag immediately")
assert(g.state.mallBrief == 0 and g.state.jobPaid == 0 and g.state.qualifyingClips == 0)
assert(select(2, g.missions:branch(aisleRace)) == "AVAILABLE" and g:destination() == map.megaMall[1])
assert(g.notice.text == "+1 Reddit Karma. 1 total. Mod material. Someday.")
local debateShoutout = g.stream
g:update(cfg.step, idle)
assert(g.stream == debateShoutout and g.stream.left == 5.5, "The karma toast should let Spider's full shoutout follow it.")
local loaded = Save.new(store, map).state
assert(loaded.parkTalk == 1 and loaded.parkPaid == 1 and loaded.introduced & data.people.defy.introBit ~= 0)
assert(loaded.track == aisleRace and loaded.storyBreak == 0 and loaded.storyBreakUntil == 0)
do
    local other = missions.benchIndex
    for _, case in ipairs({
        { track = 0, expected = aisleRace, wins = 0 },
        { track = missions.parkIndex, expected = aisleRace, wins = 0 },
        { track = other, expected = other, wins = 0 },
        { track = 0, expected = 0, wins = 1 },
    }) do
        local parked = assert(Save.decode(Save.encode(loaded, 1), map))
        parked.track, parked.mallBrief, parked.mallWins = case.track, case.wins, case.wins
        parked.storyBreak, parked.storyBreakUntil, parked.storyBreakActivity = 1, parked.playDeciseconds+300, 0
        local _, scratch = gameAt(map.redditPark, 5)
        local disk = Save.new(scratch, map)
        assert(disk:write(parked))
        disk = Save.new(scratch, map)
        local resumed = Game.new(map, disk, app.p, assert(disk.state))
        local state = resumed.state
        assert(state.parkTalk == 1 and state.track == case.expected and state.mallWins == case.wins)
        assert(state.storyBreak == 0 and state.storyBreakUntil == 0 and state.storyBreakActivity == 0)
        assert(select(2, resumed.missions:branch(aisleRace)) == (case.wins == 0 and "AVAILABLE" or "REPLAY"))
        resumed:checkpoint()
        assert(Save.new(scratch, map).state.track == case.expected)
    end

    for _, useWaypoint in ipairs({ false, true }) do
        local visiting = gameAt(map.redditPark, 5)
        if useWaypoint then visiting:setWaypoint(map.dollarStore, "Dollar Store")
        else visiting:trackMission(other) end
        visiting:action()
        finishTalk(visiting)
        assert(visiting.state.parkTalk == 1 and select(2, visiting.missions:branch(aisleRace)) == "AVAILABLE")
        if useWaypoint then assert(select(4, visiting:destination()) == "Dollar Store")
        else assert(visiting.state.track == other) end
    end
    print("PASS Red Tag opens immediately after the picnic group, recovers older breaks, and preserves independent routes")
end
do
    local chase, rush = missions.job.trackIndex, missions.courier.trackIndex
    local redTag, other = missions.mallTracks[1], missions.benchIndex
    for _, case in ipairs({
        { track = chase, expected = redTag, park = 1 },
        { track = 0, expected = redTag, park = 1 },
        { track = other, expected = other, park = 1 },
        { track = chase, expected = 0, park = 1, waypoint = true },
        { track = chase, expected = 0, park = 0 },
        { track = chase, expected = rush, park = 1, wins = 1 },
    }) do
        local errand, scratch = gameAt(map.chase, 5)
        local state = errand.state
        state.parkTalk, state.mallBrief, state.mallWins = case.park, case.wins or 0, case.wins or 0
        errand:action()
        finishTalk(errand)
        assert(state.job == 1 and state.track == chase)
        errand.player.x, errand.player.y = table.unpack(map.usb)
        errand:action()
        assert(state.job == 2)
        errand.player.x, errand.player.y = table.unpack(map.chase)
        if case.track == other then errand:trackMission(other) else state.track = case.track end
        if case.waypoint then errand:setWaypoint(map.dollarStore, "Dollar Store") end
        assert(errand:interaction() == "delivered")
        local cash = state.cash
        errand:action()
        finishTalk(errand)
        local resumed = assert(Save.new(scratch, map).state)
        assert(resumed.track == case.expected and resumed.mallBrief == (case.wins or 0) and resumed.courier == 0,
            string.format("Chase handoff tracked %d instead of %d (previous track %d, park %d, waypoint %s)",
                resumed.track, case.expected, case.track, case.park, tostring(case.waypoint)))
        assert(resumed.jobPaid == 1 and resumed.cash == cash+missions.job.reward.cash)
        if case.waypoint then assert(select(4, errand:destination()) == "Dollar Store") end
    end
    print("PASS Cable Management directs a ready player to Red Tag while preserving independent routes")
end
g.player.x, g.player.y = table.unpack(map.parkPlayground)
g:action()
assert(g.dialogue and g.dialogue.optional and g.dialogue.lines == data.discussions.parkPlayground.lines)
g:advanceDialogue(true)
g.player.x, g.player.y = table.unpack(map.redditPark)
g:action()
assert(not g.intro, "Revisiting the park should retain the introduction state")
finishTalk(g)
assert(g.state.subs == loaded.subs)
g.state.parkPaid = 0 -- A save that heard the park debate before it paid subs.
g:action()
finishTalk(g)
assert(g.state.subs == loaded.subs * 2 and Save.new(store, map).state.parkPaid == 1)
print("PASS required FPV sim debate, DefyGravityFPV closing, immediate playground access, and one-time Spider reward")

g, store = gameAt(map.parkPlayground, 1)
assert(g.encounters:district(g.player) == "/r/fpv PARK")
local _, playgroundPrompt, playground = g:interaction()
assert(playground == "parkPlayground" and not playgroundPrompt:find("$20", 1, true))
shot(g, "22-reddit-park-playground")
g:action()
assert(g.dialogue and g.dialogue.optional and not g.intro)
assert(g.dialogue.lines[1][2]:find("$20", 1, true) and g.dialogue.lines[2][2] == "Did you do any research at all?")
assert(g.dialogue.lines[7][2] == "Sure. Does JB have a link?" and #g.dialogue.lines == 7)
finishTalk(g)
assert(g.state.parkTalk == 0 and g.state.playgroundTalk == 1 and g.state.story == 1)
assert(g.notice.text == "+1 Reddit Karma. 1 total. Mod material. Someday.")
assert(select(3, g:interaction()) == "parkPlayground")
print("PASS standalone /r/fpv playground conversation and separate sim debate progress")

do
    local motion, build
    for _, index in ipairs(missions.conversationIndices) do
        local place = missions.branches[index].place
        if place == "parkMotionDemo" then motion = index elseif place == "parkBuildBench" then build = index end
    end
    assert(motion and build and motion ~= build)
    assert(g.missions:mapConversation(motion) and not g.missions:mapConversation(build))
    assert(missions.branches[motion].title == "Motion Controller Demo")
    assert(select(3, g.missions:branch(build)) == "Visit the Motion Controller demo")
    assert(g.missions:contactPreview("parkMotionDemo") == "talk" and not g.missions:contactPreview("parkBuildBench"))
    local legacy = Save.decode(Save.encode({ playgroundTalk = 1 }, 7, 24), map)
    assert(legacy.playgroundTalk == 1 and legacy.parkMotionTalk == 0 and legacy.parkBuildTalk == 0)
    local previous = map.parkPlayground
    for _, index in ipairs({ motion, build }) do
        local place = missions.branches[index].place
        local point = map[place]
        local dx, dy = point[1]-previous[1], point[2]-previous[2]
        assert(dx*dx+dy*dy > 100^2)
        assert(g.missions:setTrack(index))
        local x, y, _, _, kind = g:destination()
        assert(x == point[1] and y == point[2] and kind == "talk")
        g.player.x, g.player.y = table.unpack(point)
        assert(select(3, g:interaction()) == place)
        g:action()
        assert(g.dialogue.optional and g.dialogue.lines == data.discussions[place].lines and not g.intro)
        if index == motion then
            assert(g.dialogue.lines[1][2]:find("hands-free freestyle", 1, true))
            assert(g.dialogue.lines[2][2] == "Have you crashed it yet?")
            assert(g.dialogue.lines[3][2]:find("hasn't let me crash", 1, true))
        else
            assert(g.dialogue.lines[1][2]:find("build my own FPV drone", 1, true))
            assert(g.dialogue.lines[2][2] == "Did you try Google?")
            assert(g.dialogue.lines[4][2]:find("Go to JB's FPV Shop", 1, true))
        end
        finishTalk(g)
        local total = index == motion and 2 or 3
        assert(g.notice.text == string.format("+1 Reddit Karma. %d total.", total))
        assert(g.state.track == 0 and not g.missions:mapConversation(index))
        assert(not g.missions:contactPreview(place))
        local toast = g.notice
        g:action()
        finishTalk(g)
        assert(g.notice == toast and g.state.subs == 0 and g.state.story == 1)
        previous = point
    end
    local persisted = Save.new(store, map).state
    assert(persisted.playgroundTalk == 1 and persisted.parkMotionTalk == 1 and persisted.parkBuildTalk == 1)
end
print("PASS three walk-up beginner chats, separate map routes and single karma reward per conversation")

g, store = gameAt(map.parkFlowChat, 5)
local flow
for index, branch in ipairs(missions.branches) do
    if branch.place == "parkFlowChat" then flow = index; break end
end
assert(not g.missions:setTrack(flow) and select(3, g.missions:branch(flow)) == "Meet Vega FPV at Red Tag")
assert(select(3, g:interaction()) ~= "parkFlowChat")
g.state.mallBrief = 1
assert(g.missions:setTrack(flow) and select(5, g:destination()) == "talk")
g:action()
assert(g.dialogue.optional and g.dialogue.lines[3][2]:find("open-prop five-inch", 1, true))
g:action()
g:advanceDialogue(true)
assert(not g.dialogue and g.state.flowTalk == 0 and g.state.track == flow)
g:action()
while g.dialogue.lines[g.dialogue.line][1] ~= "lane" do g:action() end
assert(g.dialogue.lines[g.dialogue.line][2]:find("DJX Mavix", 1, true))
assert(g.dialogue.lines[g.dialogue.line+1][1] == "vega"
    and g.dialogue.lines[g.dialogue.line+1][2] == "The /r/djx Subreddit is that way.")
shot(g, "106-optional-flow-debate")
finishTalk(g)
assert(g.state.flowTalk == 1 and g.state.track == 0 and g.state.subs == 0 and g.state.parkTalk == 0)
assert(Save.new(store, map).state.flowTalk == 1)
print("PASS optional flow debate, tracked route, skip behavior and saved visit")

g, store = gameAt(map.rcBashTalk, 5)
assert(select(3, g:interaction()) == "rcBashTalk")
g:action()
assert(g.dialogue.optional and g.intro == data.people.wade)
assert(g.dialogue.lines[1][2]:find("ExpressLink", 1, true) and g.dialogue.lines[2][2]:find("failsafe", 1, true))
shot(g, "109-wade-axle")
finishTalk(g)
assert(Save.new(store, map).state.bashTalk == 1 and g.state.subs == 0)
print("PASS opportunistic ExpressLink story at the basher pits")

for _, venue in ipairs({ { "rcCrawlerTalk", "crawlerTalk", "portals" }, { "rcRaceTalk", "racePitTalk", "gyro" } }) do
    g, store = gameAt(map[venue[1]], 5)
    g.state.rcCarBest, g.state.rcCrawlerBest = 1, 1
    assert(select(3, g:interaction()) == venue[1])
    g:action()
    local words = {}
    for _, line in ipairs(g.dialogue.lines) do words[#words+1] = line[2] end
    local script = table.concat(words, " ")
    assert(g.dialogue.optional and script:find(venue[3], 1, true) and script:find("FPV", 1, true))
    finishTalk(g)
    assert(Save.new(store, map).state[venue[2]] == 1 and g.state.subs == 0)
end
print("PASS optional crawler and race setup chats, FPV reactions, and save readback")

g = gameAt(map.parkFlightPad, 5)
local firstDrone = g.encounters.parkDrones[1]
local original = firstDrone.x
for _ = 1, 70 do g:update(cfg.step, idle) end
assert(#g.encounters.parkDrones == 2 and firstDrone.x ~= original and firstDrone.z > 10)
assert(g.bubble and g.bubble.actor.id == "parkPilot")
assert(g.encounters:district(g.player) == "/r/fpv PARK")
shot(g, "33-reddit-park-practice")
g:launch()
assert(g.drone.active and g.drone.assistHeight and g.clip.gates == map.parkCourse)
print("PASS larger /r/fpv park has live demonstration flights, nearby chatter and pilot practice gates")

g, store = gameAt(map.devAlley, 5)
local branches = import("data.missions").branches
g.state.job = 1
assert(g.missions:setTrack(1) and select(4, g:destination()) == "Print Shop")
for i, branch in ipairs(branches) do
    if branch.place == "devAlley" then
        assert(not g.missions:setTrack(i) and select(3, g.missions:branch(i)) == "Clear the first Red Tag race to unlock Leftovers.")
        g.state.foodPaid = 1
        assert(g.missions:setTrack(i))
    end
end
assert(select(5, g:destination()) == "talk")
shot(g, "15-patch-alley")
assert(select(3, g:interaction()) == "devAlley")
g:action()
assert(g.intro and g.intro.name == data.people.wren.name)
finishTalk(g)
assert(g.state.devTalk == 1 and g.state.cash == cfg.startingCash)
assert(g.state.track == missions.borrowedIndex and g.state.job == 1 and select(4, g:destination()) == "Beer Goggles")
local afterPatch = Save.new(store, map).state
assert(afterPatch.devTalk == 1 and afterPatch.job == 1 and afterPatch.track == missions.borrowedIndex)
print("PASS Patch Alley follows the Beer Goggles lead and keeps the accepted Cable Management job")

do
    local Population, remarks = import("world.population"), import("data.pedestrians")
    local population = Population.new({
        pedestrians = { {0, 0, 0, 0, 0}, {8, 0, 8, 0, 0}, {16, 0, 16, 0, 0} }, traffic = {},
    })
    local hostile, annoyed, concerned = table.unpack(population.people)
    assert(hostile.attitude == "hostile" and annoyed.attitude == "annoyed" and concerned.attitude == "concerned")
    annoyed.lightCrowd = false
    local first = function() return 1 end
    for turn, topic in ipairs(remarks.hostile.foot) do
        local now = (turn-1)*24
        assert(population:nearby(0, 0, 25, 1, now) == hostile)
        assert(population:speech(hostile, "foot", now, first) == topic[1])
        assert(population:nearby(0, 0, 25, 1, now+7.5) == concerned)
        assert(population:nearby(0, 0, 25, 2, now+7.5) == annoyed)
        assert(population:speech(hostile, "foot", now+12, first) == topic[2])
    end
    assert(population:speech(concerned, "foot", 1, first) == "Why are you wearing goggles?")
    assert(population:speech(concerned, "flight", 13, first) == remarks.concerned.flight[1][1])
    assert(population:nearby(0, 0, 25, 0) == nil)
    local underFAA = Save.defaults(map)
    underFAA.mallWins = 1
    population:update(100, nil, 0, underFAA)
    for turn = 1, #remarks.hostile.foot-1 do
        assert(population:speech(hostile, "foot", 100+(turn-1)*30, first) == remarks.hostile.foot[turn][1])
    end
    assert(population:speech(hostile, "foot", 190, first) == remarks.hostile.faa[1][1])
    assert(population:speech(hostile, "foot", 202, first) == remarks.hostile.faa[1][2])
    for _, attitude in pairs(remarks) do
        for _, topics in pairs(attitude) do
            for _, topic in ipairs(topics) do
                for _, line in ipairs(topic) do assert(spanish(line) ~= line, line) end
            end
        end
    end

    g = gameAt(map.spawn, 5)
    local actor = g.population.people[1]
    g.player.x, g.player.y, g.time, g.ambientTimer = actor.x, actor.y, 720, 0
    g:updateAmbient(cfg.step, g.player)
    assert(g.bubble and g.bubble.actor == actor and g.bubble.text ~= actor.reply)
    local reply = actor.reply
    assert(g:interaction() == "ped")
    g:action()
    assert(not g.bubble and g.dialogue.lines[1][2] == reply)
end
print("PASS pedestrian attitudes, varied replies, context switching, cooldown, and translations")

g, store = gameAt(map.voltBison, 5)
local shaggs
for _, id in ipairs({ "frankie", "vanny", "shaggs" }) do
    for _, actor in ipairs(g.encounters.actors) do
        if actor.id == id then
            g.player.x, g.player.y = actor.x, actor.y
            assert(select(3, g:interaction()) == id)
            g:action()
            assert(g.intro and g.intro.name == data.people[id].name)
            g:action()
            assert(g.dialogue.lines[1][1] == id)
            finishTalk(g)
            if id == "shaggs" then shaggs = actor end
        end
    end
end
assert(not g.encounters.run and select(2, g:interaction()) == "Five-inch required. $950 at JB's")
g.state.freestyle = 1
g:action()
assert(g.dialogue.lines[1][2] == "Equip the Five-inch")
finishTalk(g)
assert(not g.encounters.run)
g:garage(3)
g.player.x, g.player.y = shaggs.x, shaggs.y
g:action()
finishTalk(g)
assert(g:mission() == data.team.launch)
local padX, padY = g:target()
assert(padX == map.voltBison[1] and padY == map.voltBison[2])
g.player.x, g.player.y = padX, padY
g:garage(1)
g:launch()
assert(not g.drone.active and g.notice.text == "Equip the Five-inch")
g:garage(3)
assert(g.state.range == 0)
g:action()
assert(g.drone.active and g.encounters.run.laps == 3)
g:update(cfg.step, idle)
local gates = {}
g.bus:on("teamGate", function(index) gates[#gates+1] = index end)
shot(g, "13-red-beast-flight-line")

local teamGates = map.teamCourse.gates
for lap = 1, 3 do
    for i, gate in ipairs(teamGates) do
        local expected = (lap-1)*#teamGates+i
        assert(g:mission().gate == i and g.encounters.run.lap == lap)
        local tx, ty = gate[1]+gate[8]*12, gate[2]+gate[9]*12
        for _ = 1, 250 do
            if #gates >= expected then break end
            local d = g.drone
            local dx, dy = tx-d.x, ty-d.y
            local distance = math.max(48, math.sqrt(dx*dx+dy*dy))
            g:update(cfg.step, {
                x = dx/distance,
                y = dy/distance,
            })
        end
        assert(gates[expected] == i and #gates == expected, "Blue Beast L" .. lap .. " gate " .. i .. " did not advance")
    end
end
assert(g:mission() == data.team.land and g.state.teamCircuitBest == 0)
assert(not g.drone.linkWarned, "Stock Five-inch should have clean reception on the Blue Beast line.")
g:returnDrone()
for _ = 1, 420 do
    if not g.drone.active then break end
    g:update(cfg.step, idle)
end
assert(not g.drone.active and not g.encounters.run and g.state.teamCircuitBest > 0)
assert(Save.new(store, map).state.teamCircuitBest == g.state.teamCircuitBest)
assert(g.state.clips == 1 and g.reward.data.radness > 0 and not g.reward.data.cash)
shot(g, "14-flight-radness")
print("PASS Blue Beast equipment, closed three-lap course, clip subs and saved circuit time")
