local app, import = assert(loadfile(gtd_bundle))()
local Locale, Save = import("engine.locale"), import("engine.save")
local Game, Camera = import("gameplay.game"), import("engine.camera")
local Screens, HUD = import("ui.screens"), import("ui.hud")
local Units = import("engine.units")
local Exam, questions = import("ui.part107"), import("data.part107").questions
local map = import("data.downtown")
local cfg = import("config")
local p = app.p

do
    local App, Progress = import("app"), import("engine.content_progress")
    local key = "screen.campaign-complete"
    for _, full in ipairs({ false, true }) do
        local adapter, writes = {}, 0
        for name, fn in pairs(p) do adapter[name] = fn end
        adapter.read = function() end
        adapter.prepareArt = function(asset) return not asset end
        local profile, state = App.new(adapter, map), Save.defaults(map)
        profile.save.write = function() writes = writes+1; return false end
        state.story, state.whoop, state.expDone = 5, 1, import("data.campaign").bits.record
        if full then
            for i = 1, 40 do assert(Progress.finish(state, string.format("screen.fixture.%033d", i))) end
            assert(not Progress.canRecord(state, key))
        end
        profile.g = Game.new(map, profile.save, adapter, state)
        profile:open("play")
        profile:labels()
        profile:frame({}, cfg.step)
        assert(profile.screen == "campaignComplete" and not profile.campaignShown)
        profile:frame({ back = true }, cfg.step)
        assert(profile.screen == "play" and profile.g.campaignDismissed and writes == (full and 0 or 1))
        assert(full or profile.notice == "SAVE WRITE FAILED")
        profile:frame({}, cfg.step)
        assert(profile.screen == "play", "RTN must dismiss a pending epilogue without trapping the loaded slot")
    end
    print("PASS epilogue can skip pending artwork with Back and keeps free roam open after a failed or unavailable journal write")
end

do
    local App = import("app")
    local Course = import("gameplay.course")
    local content = import("data.content")
    local profile = App.new(p, map)
    local state = Save.defaults(map)
    state.story, state.whoop, state.mavix, state.controlCardsSeen = 5, 1, 1, 15
    local game = Game.new(map, profile.save, p, state)
    profile.g = game
    profile:open("play")

    local function expectTarget(wx, wy, height, worldRadius, tint, filename)
        local camera = game.camera
        local x, y = camera:point(wx, wy, height)
        local outer = camera:point(wx+worldRadius, wy, height)-x
        local inner, outerEdges, innerEdges = outer*0.32, 0, 0
        local function onRing(u, v, radius)
            return math.abs((u-x)^2+(v-y)^2-radius^2) < 0.05
        end
        local original = p.line
        p.line = function(a, b, u, v, color)
            if color == tint then
                if onRing(a, b, outer) and onRing(u, v, outer) then outerEdges = outerEdges+1 end
                if onRing(a, b, inner) and onRing(u, v, inner) then innerEdges = innerEdges+1 end
            end
            original(a, b, u, v, color)
        end
        profile:draw()
        p.line = original
        assert(outerEdges == 16 and innerEdges == 8,
            string.format("%s capture target must match the measured lock radius (%d outer, %d inner edges)",
                filename, outerEdges, innerEdges))
        host.snapshot(filename .. ".png")
    end

    state.equipped = 4
    game.mavix:start()
    local shot = game.mavix.run
    local mark = shot:current()
    game.camera = Camera.new(mark.x+23, mark.y-8)
    game.player.x, game.player.y = mark.x-46, mark.y+26
    game.drone:launch(game.player, content.drones[4], state, shot.spec.height)
    game.drone.z = shot.spec.height
    game.drone.manualCamera = true
    expectTarget(mark.x, mark.y, mark.altitude, mark.radius, cfg.colors.gold, "photo-target-bullseye")

    game.mavix.run = nil
    state.equipped = 1
    local definitions = import("data.missions")
    game.expansion:start(definitions.branches[definitions.expansionByPlace.relayDock].expansion)
    local station = game.expansion.run
    local gate = station.gates[1]
    local height = Course.height(station.gates, 1)
    game.camera = Camera.new(gate[1]+42, gate[2]-20)
    game.player.x, game.player.y = gate[1]-30, gate[2]+18
    game.drone:launch(game.player, content.drones[1], state, height)
    game.drone.x, game.drone.y, game.drone.z = station.stationPoint[1]+9, station.stationPoint[2]-6, height
    game.expansion:update(game, cfg.step)
    assert(station.objective.inFrame and station.objective.shotMeter > 0)
    expectTarget(station.stationPoint[1], station.stationPoint[2], height, Course.stationRadius(gate), cfg.colors.mint, "hold-target-bullseye")
    print("PASS photo and hold targets show two concentric rings sized to the capture zone")
end

do
    local function drawResult(data, file, expectedArt, native, missingArt)
        local painted, skylineCalls = {}, 0
        local adapter = {
            native = native, tr = function(text) return text end, measure = p.measure,
            text = function(x, y, text, ink, size)
                painted[text] = { x = x, y = y, size = size }
                if native then
                    assert(x >= 0 and x+p.measure(text, size) <= 480 and y+12 <= 320, text)
                    if y < 276 and expectedArt == "result_receipt" then
                        assert(x+p.measure(text, size) < 280, "Receipt text entered the artwork: " .. text)
                    end
                else p.text(x, y, text, ink, size) end
            end,
            fill = function(x, y, w, h, ink)
                if ink == 0x222337 then skylineCalls = skylineCalls+1 end
                if not native then p.fill(x, y, w, h, ink) end
            end,
            tri = function(...) if not native then p.tri(...) end end,
            line = function(...) if not native then p.line(...) end end,
            bitmap = function(name, x, y, scale)
                local receipt = expectedArt == "result_receipt"
                assert(name == expectedArt and x == (receipt and 280 or 0) and y == (receipt and 6 or 0))
                return native or p.bitmap(name, x, y, scale)
            end,
        }
        assert(HUD.rewardArt(adapter, data) == expectedArt)
        local art = expectedArt
        if missingArt then art = false end
        HUD.reward(adapter, { reward = { data = data } }, { action = "OK/SF" }, art)
        assert((skylineCalls > 0) == (missingArt == true), "Use the procedural skyline only if artwork is unavailable")
        if file then host.snapshot(file .. ".png") end
        assert(painted["OK/SF - CONTINUE"].y == 290)
        return painted
    end
    local job = {
        label = "Bench Queue", cash = 175, report = "Receiver order tested and delivered.",
        comments = { "One less cold joint in LiPo City." },
    }
    local jobText = drawResult(job, "result-job-receipt", "result_receipt", false)
    assert(jobText["JOB COMPLETE"] and jobText["+$175"].size == "heading")
    local reportShown, commentShown
    for text in pairs(jobText) do
        if text:find("delivered.", 1, true) then reportShown = true end
        if text:find("City.", 1, true) then commentShown = true end
    end
    assert(reportShown and commentShown)
    drawResult(job, nil, "result_receipt", true)
    assert(drawResult(job, nil, "result_receipt", true, true)["+$175"], "Payout should remain visible without artwork")
    local video = { label = "Borrowed Gear", featured = true, published = true, views = 2720, subscribers = 340,
        report = "Spider posted your loaner feature." }
    local videoText = drawResult(video, "result-featured-receipt", "result_receipt", false)
    assert(videoText["FEATURED VIDEO"] and videoText["2720 VIEWS / +340 SUBS"].size == "normal")
    local board = import("gameplay.track_records").snapshot({}, "golfBest", 62)
    local race = { label = "Fox Run Open", report = "Course cleared.", cash = 450, radness = 82,
        line = 36, control = 28, landing = 22, penalty = 4, record = board }
    local raceText = drawResult(race, "result-track-finish", "result_banner", false)
    assert(raceText["TRACK FINISH"] and raceText["RAD 82/100"] and raceText["Penalty -4"]
        and raceText[string.format("%d. You 1:02.0", board.place)])
    assert(HUD.rewardArt(p, { label = "Course complete", report = string.rep("Long localized result text ", 15) })
        == "result_banner", "A translated summary that fills a narrow receipt uses the full-width layout")
    print("PASS static result layouts preserve payout, rank, artwork placement, and localized room")
end

do
    local App = import("app")
    local adapter, labels, assets = {}, {}, {}
    for key, value in pairs(p) do adapter[key] = value end
    adapter.read = function() end
    adapter.write = function() return true end
    adapter.text = function(x, y, text, ink, size)
        labels[text] = y
        assert(x >= 0 and x+p.measure(text, size) <= 480 and y+12 <= 320, text)
        p.text(x, y, text, ink, size)
    end
    adapter.bitmap = function(name, x, y, scale)
        assets[#assets+1] = name
        assert(x == 0 and y == 0 and scale == 100)
        return p.bitmap(name, x, y, scale)
    end
    local profile = App.new(adapter, map)
    profile.g = Game.new(map, profile.save, adapter, Save.defaults(map))
    profile:open("pause")
    profile.controls = { device = "radio", action = "OK/SF", back = "Hold OK/SF", map = "SC",
        launchSwitch = true, launchFlight = "SD DOWN", returnFlight = "SD UP" }
    adapter.native, profile.artAsset, profile.artReady = true, "pause_header", true
    Screens.draw(profile)
    host.snapshot("pause-illustrated-header.png")
    assert(#assets == 1 and assets[1] == "pause_header" and labels["PAUSE"] == 18)
    assert(labels["Continue"] and labels.About < labels["SC DOWN - Open city map"]
        and labels["Main menu"] < labels["SC DOWN - Open city map"]
        and labels["SD UP - Return + land"] < labels["Hold OK/SF - Resume"])
    local pauseCards = Screens.rows(profile)
    local exitCard = pauseCards[#pauseCards]
    assert(exitCard.label == "Exit" and labels.Exit == labels["Main menu"] and exitCard.y+exitCard.h <= 241)
    for index, option in ipairs(profile.options) do if option[1] == "About" then profile.selected = index end end
    profile:menuEvent({ action = true })
    assert(profile.screen == "about" and profile.backTo == "pause")
    profile:menuEvent({ back = true })
    assert(profile.screen == "pause")
    profile.artReady, assets, labels = false, {}, {}
    Screens.draw(profile)
    assert(#assets == 0 and labels["Continue"] and labels["SC UP - Close map"],
        "Pause remains actionable while the illustration loads")
    adapter.native = false
    profile.slots[1].state = Save.defaults(map)
    profile.slots[1].state.playDeciseconds = 36610
    profile.slots[3].integrityLocked = true
    profile:open("slots")
    assets, labels, profile.artAsset, profile.artReady = {}, {}, nil, nil
    Screens.draw(profile)
    host.snapshot("save-slots-illustrated-header.png")
    assert(#assets == 1 and assets[1] == "slot_header")
    assert(labels["SAVE SLOTS"] == 18 and labels["Slot 1"] > 105 and labels["Slot 3"] == labels["Slot 1"])
    assert(labels["Empty slot"] and (labels["Verification failed"] or labels["Verification"] and labels["failed"])
        and labels["Playtime"] < labels["01:01:01"] and labels["01:01:01"] < labels["Choose a save slot"])
    local saves, exits = 0, 0
    profile.g.checkpoint = function()
        saves = saves+1
        return saves == 2
    end
    adapter.exit = function() exits = exits+1 end
    profile:open("pause")
    profile.selected = #profile.options
    profile:menuEvent({ action = true })
    assert(saves == 1 and exits == 0 and not profile.quit and profile.notice == "SAVE WRITE FAILED")
    profile:menuEvent({ action = true })
    assert(saves == 2 and exits == 1 and profile.quit)
    print("PASS Pause and Save Slots preserve live controls, slot status, and playtime around one header image")
end

do
    local marker = "gtd-opening.seen"
    local App = import("app")
    local now, read, write, play, stop = p.now, p.read, p.write, p.play, p.stopAudio
    local clock, seen, cue, stops = 0, nil, nil, 0
    p.now = function() return clock end
    p.read = function(name) if name == marker then return seen end; return read(name) end
    p.write = function(name, data) assert(name == marker); seen = data; return true end
    p.play = function(sound) assert(not cue); cue = sound end
    p.stopAudio = function() stops = stops+1 end
    local fresh = App.new(p, map)
    fresh.preferences.values.music = 1
    for i, name in ipairs({ "opening_city", "opening_street", "opening_pilots", "opening_drones" }) do
        assert(fresh.screen == "opening" and fresh.openingScene == i and not cue and not seen)
        assert(p.bitmap(name, 0, 0, 100), "Missing packaged cinematic art " .. name)
        fresh:draw()
        host.snapshot(name .. ".png")
        clock = clock+2.99
        fresh:menuEvent({})
        assert(fresh.openingScene == i and fresh.screen == "opening")
        clock = clock+0.02
        fresh:menuEvent({})
    end
    assert(fresh.screen == "splash" and seen == "GTD OPENING 1\n" and not cue)
    fresh:draw()
    assert(cue == "theme")
    fresh:menuEvent({ action = true })
    assert(fresh.screen == "title" and App.new(p, map).screen == "splash")

    assert(fresh.options[4][1] == "Settings" and fresh.options[5][1] == "About")
    fresh.selected = 5
    fresh:menuEvent({ action = true })
    assert(fresh.screen == "about" and fresh.backTo == "title")
    local rows = Screens.rows(fresh)
    assert(#rows == 2 and rows[1].label == "Replay opening" and rows[2].label == "Back")
    fresh:menuEvent({ action = true })
    assert(fresh.screen == "opening" and fresh.openingScene == 1 and stops == 1)
    fresh:draw()
    fresh:menuEvent({ back = true })
    assert(fresh.screen == "about" and fresh.backTo == "title" and cue == "theme")
    assert(seen == "GTD OPENING 1\n", "The About replay must preserve the first-run marker")
    fresh.selected = 2
    fresh:menuEvent({ action = true })
    assert(fresh.screen == "title")
    p.beginFrame()
    import("ui.intro").loading(p)
    host.snapshot("loading-artwork.png")
    p.now, p.read, p.write, p.play, p.stopAudio = now, read, write, play, stop
    print("PASS Windows four-shot silent opening, visible timing, single main theme cue, persistence and About replay")
end

do
    local App = import("app")
    local adapter, files = {}, {}
    for key, value in pairs(p) do adapter[key] = value end
    adapter.read = function(name) return files[name] end
    adapter.write = function(name, value) files[name] = value; return true end
    local profile = App.new(adapter, map)
    profile.bootState.story, profile.bootState.pilotIntroSeen = 2, 1
    profile.bootState.x, profile.bootState.y = map.dumpster[1], map.dumpster[2]+24
    profile:start(false)
    local g = profile.g
    assert(g:primaryAction() == "dumpster", "Resume the conversation from an existing stage-two save")
    g:action()
    assert(g.dialogue.line == g.dialogue.lines.resumeAt and g.state.subs == 0)
    while g.dialogue do g:action() end
    assert(g.state.story == 3 and g.state.cash == 50 and g.state.subs == 0)
    assert(g.state.shortcutPending == 1 and Save.new(adapter, map).state.shortcutPending == 1)
    g.player.x, g.player.y = table.unpack(map.spawn)
    g:updateRoute()
    profile:frame({ pause = true }, cfg.step)
    assert(profile.screen == "pause" and g.state.shortcutPending == 1)
    profile:frame({ back = true }, cfg.step)
    local x, time = g.player.x, g.state.playDeciseconds
    profile:frame({ x = 1, backpack = true, device = "gamepad" }, 0.1)
    assert(profile.screen == "play" and g.player.x == x and g.state.playDeciseconds == time)
    host.snapshot("onboarding-map.png")
    profile:frame({ map = true, device = "gamepad" }, cfg.step)
    assert(profile.screen == "map" and g.state.shortcutLessons == 1 and g.route,
        "The first map should already show the route to JB")
    profile:frame({ back = true, device = "gamepad" }, cfg.step)

    g.state.whoop = 1
    g:objective("firstDrone")
    profile:frame({ device = "gamepad" }, cfg.step)
    assert(profile:shortcutLesson().key == "backpack")
    host.snapshot("onboarding-backpack.png")
    profile:frame({ backpack = true, device = "gamepad" }, cfg.step)
    assert(profile.screen == "garage" and g.state.shortcutLessons == 3)
    profile:frame({ back = true, device = "gamepad" }, cfg.step)

    g:objective("lessonLanded")
    profile:frame({ device = "gamepad" }, cfg.step)
    assert(profile:shortcutLesson().key == "missions")
    host.snapshot("onboarding-missions.png")
    -- Action also opens the real board when no spare switch is available.
    profile:frame({ action = true, device = "gamepad" }, cfg.step)
    local saved = Save.new(adapter, map).state
    assert(profile.screen == "missions" and profile.missionGroup == "main")
    assert(saved.shortcutLessons == 7 and saved.shortcutPending == 0 and saved.track > 0)
    host.snapshot("onboarding-mission-board.png")
    print("PASS earned, persistent map, backpack and Missions onboarding opens the real menus")
end

do
    local App, definitions = import("app"), import("data.missions")
    local history = import("gameplay.mission_history")
    local race = import("data.rc").byPlace.rcCrawler
    local adapter, files = {}, {}
    for key, value in pairs(p) do adapter[key] = value end
    adapter.read = function(name) return files[name] end
    adapter.write = function(name, value) files[name] = value; return true end

    local before = Save.defaults(map)
    before.story, before.whoop, before.parkTalk = 5, 1, 1
    before.mallBrief, before.mallWins, before.foodPaid = 1, 1, 1
    before.jobPaid, before.benchJobs, before.rcCarBest = 1, 1, 44
    before.teamCircuitBest = 55
    before.missionHistory = nil
    local profile = App.new(adapter, map)
    profile.bootState = assert(Save.decode(Save.encode(before, 1, 28), map))
    profile:start(false)
    local state = profile.g.state
    state.courier = 1

    local function find(title)
        for i, option in ipairs(profile.options) do
            if option[1] == title then return option, i end
        end
    end
    local redTag = definitions.branches[definitions.mallTracks[1]].title
    local foodCourt = definitions.branches[definitions.mallTracks[2]].title
    local blueBeast = definitions.places.voltBison
    local future = definitions.branches[definitions.mainPath[#definitions.mainPath]].title
    local firstFlight = definitions.story[4].title

    profile:open("missions", "main")
    assert(not find(firstFlight) and not find(redTag), "Legacy clears have no reliable recent order")
    assert(profile.options[1][1] == definitions.food.title, "In-progress Leftovers should lead the main story")
    profile:open("missions", "side")
    assert(not find(definitions.job.title) and not find(blueBeast))
    local _, delivery = find(definitions.courier.title)
    local _, benchReplay = find(definitions.bench.title)
    local availableRow, available = find(definitions.backpack.title)
    local _, locked = find(foodCourt)
    assert(delivery == 1 and benchReplay and available and locked and available < locked and benchReplay < locked,
        "Side jobs should list accepted work, available work including paid replays, then locked jobs")
    profile.selected = available
    profile:menuEvent({ action = true }, cfg.step)
    assert(state.track == availableRow.branchIndex and profile.selected == 1
        and profile.options[profile.selected][1] == definitions.backpack.title,
        "Tracking should move a row into the active group and keep it selected")
    profile:menuEvent({ action = true }, cfg.step)
    local _, restored = find(definitions.backpack.title)
    assert(state.track == 0 and profile.selected == restored and profile.options[1][1] == definitions.courier.title,
        "Canceling tracking should leave the same row selected in the available group")
    state.courier = 0
    local pad = { device = "gamepad", dpadX = 1 }
    profile:frame(pad, cfg.step)
    assert(profile.missionGroup == "history", "D-pad right should reach History from Side jobs")
    assert(find(firstFlight) and find(redTag) and find(definitions.job.title) and find(blueBeast))
    assert(not find(definitions.food.title) and not find(future) and not find("Patch Alley"))
    assert(#history.list(state, history.recentLimit) == 0)
    profile:frame({ device = "gamepad", tapX = 74, tapY = 77 }, cfg.step)
    assert(profile.missionGroup == "main", "Touch should select the correct tab in the three-tab layout")

    -- Earn out of branch-index order, with completions spread across both tabs.
    state.packPaid = 1
    assert(profile:checkpoint())
    state[race.best] = 34
    assert(profile:checkpoint())
    state.mallBrief, state.mallWins = 2, 2
    assert(profile:checkpoint())
    state.devTalk = 1
    assert(profile:checkpoint())

    state.benchJobs = 2
    assert(profile:checkpoint())
    profile = App.new(adapter, map)
    profile:start(false)
    state = profile.g.state
    local recent = history.list(state, history.recentLimit)
    assert(#recent == 3 and recent[1] == definitions.food.trackIndex and recent[2] == definitions.mallTracks[2]
        and recent[3] == definitions.rcIndex[race],
        "Wrong recent completion order after reload: " .. table.concat(recent, ", "))

    profile:open("missions", "main")
    assert(find(definitions.food.title) and not find(redTag) and not find(firstFlight))
    profile:open("missions", "side")
    local _, checkout = find(foodCourt)
    local _, crawler = find(race.title)
    local _, bench = find(definitions.bench.title)
    assert(checkout and crawler and bench and bench < checkout and checkout < crawler,
        "Recent rows follow available work and keep completion order")
    assert(not find(definitions.backpack.title) and not find(definitions.job.title))
    profile.selected = checkout
    profile:draw()
    host.snapshot("mission-board-recent-completions.png")

    profile:open("missions", "history")
    assert(find(definitions.backpack.title) and find(definitions.job.title) and not find(future))
    local _, replay = find(redTag)
    profile.selected = assert(replay)
    profile:draw()
    host.snapshot("mission-board-history.png")
    profile:frame({ action = true, device = "gamepad" }, cfg.step)
    assert(state.track == definitions.mallTracks[1], "A completed race can be replayed from History")
    profile:open("missions", "main")
    assert(find(redTag), "A tracked replay must stay on the active board")
    profile:frame({ back = true, device = "gamepad" }, cfg.step)
    assert(profile.screen == "play")
    print("PASS mission board orders active, available and locked work, preserves tracking selection, and keeps recent/legacy history")
end

do
    local options, resolved = {}, {}
    for i = 1, 20 do
        options[i] = { "Mission " .. i, nil, function()
            resolved[i] = (resolved[i] or 0)+1
            return "AVAILABLE"
        end }
    end
    local rows = Screens.rows({ p = p, screen = "missions", options = options, selected = 12 })
    assert(rows[1].i == 8 and rows[#rows].i == 12, "The selected row must stay in view on a long board")
    for i = 1, #options do
        assert(resolved[i] == (i >= 8 and i <= 12 and 1 or nil), "Offscreen mission rows should not resolve their status")
    end
    print("PASS long mission lists resolve and lay out only the visible rows")
end

do
    local App, Venues, Venue = import("app"), import("data.venues"), import("ui.venue")
    local adapter, files = {}, {}
    for key, value in pairs(p) do adapter[key] = value end
    adapter.read = function(name) return files[name] end
    adapter.write = function(name, value) files[name] = value; return true end
    local profile = App.new(adapter, map)
    local legacy = Save.defaults(map)
    legacy.venueSeen, legacy.venueSeenMore, legacy.venueSeenMissions = 32, 2, nil
    local state = assert(Save.decode(Save.encode(legacy, 1, 26), map))
    assert(state.venueSeen == 32 and state.venueSeenMore == 2 and state.venueSeenMissions == 0)
    state.venueSeen, state.venueSeenMore = 0, 0
    state.story, state.whoop, state.mallWins = 5, 1, 1
    profile.bootState = state
    profile:start(false)
    local g = profile.g
    local raw = { x = 0, y = 0, yaw = 0, z = 0 }
    local rooms = {}
    for _, room in ipairs({ map.interior, map.mallInterior, map.faaInterior, map.stormInterior,
        map.recordsInterior, map.beerInterior, map.djxInterior, map.academyInterior }) do rooms[room.door] = room end
    local function place(point)
        g.player.x, g.player.y, g.player.vx, g.player.vy = point[1], point[2], 0, 0
        g.camera = Camera.new(point[1], point[2], g.room)
    end
    place(map.domeHeat)
    assert(not Venues.find(g), "A venue intro must not reveal a locked tournament.")
    for _, key in ipairs({ "calderPad", "supplyPad", "mavixSurvey", "mavixListing", "chase" }) do
        place(map[key])
        assert(not Venues.find(g), key .. " should not announce a location")
    end
    state.mavixCompleted, state.mavixAccepted = 1, 1
    place(map.mavixSurvey)
    assert(Venues.find(g)[1] == "fairway_survey")
    place(map.mavixQuay)
    assert(not Venues.find(g), "The next photography location appears before the contract")
    state.mavixCompleted, state.mavixAccepted = 4, 0
    state.expDone = import("data.expansion").jobMask
    assert(import("engine.content_progress").finish(state, "screen.campaign-complete"))
    place(map.dumpster)
    g.drone.active = true
    profile:findVenue()
    assert(not g.venueCard, "Location intros must not interrupt a flight.")
    g.drone.active = false
    state.courier = 2
    profile:findVenue()
    assert(not g.venueCard, "Location intros must not interrupt a timed delivery.")
    state.courier = 0

    local seenTitles = {}
    for _, card in ipairs(Venues.entries) do
        if card.door then
            local room = assert(rooms[card.door], card[2])
            if card.roomPoint then
                if g.inside then g:transition(false) end
                g:transition(true, room)
                place(room[card.roomPoint])
                assert(not Venues.find(g), "The checkout course must wait for Vega's briefing")
                state.mallBrief = 2
            elseif card.door == "beerGoggles" then
                if g.inside then g:transition(false) end
                place(map.beerGoggles)
                raw.action = true
                profile:frame(raw, cfg.step)
                raw.action = nil
                assert(g.room == room)
            else g:transition(true, room) end
        else
            if g.inside then g:transition(false) end
            local point = card.point and map[card.point]
            if not point then
                local area = map[card.area]
                local x, y, w, h = table.unpack(area.bounds or area)
                point = { x+w/2, y+h/2 }
            end
            place(point)
        end
        profile:frame(raw, cfg.step)
        assert(g.venueCard == card and profile.venueShown and not seenTitles[card[2]], card[2])
        seenTitles[card[2]] = true
        local art = assert(Venue.art(card), "Missing location illustration: " .. card[2])
        assert(p.bitmap(art, 0, 0, 100), art)
        profile:draw()
        host.snapshot("venue-" .. card[1] .. ".png")
        local x, y, elapsed, room = g.player.x, g.player.y, g.elapsed, g.room
        raw.x = 1
        profile:frame(raw, cfg.step)
        assert(g.player.x == x and g.player.y == y and g.elapsed == elapsed, card[2])
        raw.x, raw.action = 0, true
        profile:frame(raw, cfg.step)
        raw.action = nil
        assert(not g.venueCard and g.room == room and not g.dialogue, card[2])
        profile:findVenue()
        assert(not g.venueCard, card[2] .. " replayed after dismissal")
        if card[1] == "blue_beast" then
            place({ map.voltBison[1]+25, map.voltBison[2] })
            assert(not Venues.find(g), "A repeat visit to the Blue Beast approach must not announce the arena")
        elseif card[1] == "red_tag_service" then
            state.faaCase = 3
            place(map.faaStaging)
            assert(not Venues.find(g), "The service fence shares the loading lanes' card")
        end
    end

    local first = assert(Save.new(adapter, map).state)
    assert(first.venueSeen == 65535 and first.venueSeenMore == 65535
        and first.venueSeenMissions == (1 << (#Venues.entries-32))-1)
    local other = Save.new(adapter, map, 2)
    assert(other:write(Save.defaults(map)) and other.state.venueSeen == 0
        and other.state.venueSeenMore == 0 and other.state.venueSeenMissions == 0)
    print("PASS all " .. #Venues.entries .. " location cards, gated job sites, shared arrivals, and save compatibility")
end

local storage = { read = function() end, write = function() return true end }
local state = Save.defaults(map)
state.story, state.whoop = 5, 1
local g = Game.new(map, Save.new(storage, map), p, state)
app.g = g

local function at(x, y)
    g.player.x, g.player.y, g.player.vx, g.player.vy = x, y, 0, 0
    g.camera = Camera.new(x, y)
    g.bubble, g.notice = nil, nil
end

local function shot(name)
    app:draw()
    host.snapshot(name .. ".png")
end

app:open("play")
do
    local quietTown = Save.defaults(map)
    quietTown.density = 1
    quietTown.x, quietTown.y = 3091, 1872
    local port = Game.new(map, Save.new(storage, map), p, quietTown)
    local town, roles = port.population, {}
    town:update(7, port.player, 0.05, quietTown)
    for _, actor in ipairs(town.people) do
        if actor.streetJob then
            roles[actor.streetJob] = (roles[actor.streetJob] or 0)+1
            assert(actor.lightCrowd)
            local first = town:speech(actor, "foot", 7, port.random)
            local nextLine = town:speech(actor, "foot", 20, port.random)
            assert(#first > 8 and nextLine ~= first, "Local workers have distinctive rotating lines")
        end
    end
    assert(roles.dockCrew == 3 and roles.dockCart == 2 and roles.groundskeeper == 1 and roles.photographer == 1)
    app.g = port
    shot("venue-life-docks")
    app.g = g
    print("PASS dock shifts, pocket-park groundskeeping and East Ridge photographers appear on light crowd settings")
end
do
    local clockDate = p.clockDate
    local month, day = 12, 25
    p.clockDate = function() return { year = 2026, mon = month, day = day } end
    local parkState = Save.defaults(map)
    parkState.x, parkState.y = table.unpack(map.commonGround.waypoint)
    local park = Game.new(map, Save.new(storage, map), p, parkState)
    assert(park.publicTheme == "christmas")
    app.g = park
    local sign, drawText = {}, p.text
    p.text = function(x, y, value, ink, size)
        if ink == 0xd8e6d2 then sign[value] = true end
        return drawText(x, y, value, ink, size)
    end
    local camera = Camera.new(parkState.x+0.25, parkState.y)
    import("engine.common_ground").draw(p, camera, map.commonGround, park.publicTheme)
    p.text = drawText
    assert(sign["LiPo Common"] and sign["Ground"], "Both Common Ground sign rows must fit their panel at a fractional camera position.")
    shot("common-ground-christmas")
    day = 26
    park.elapsed = 60
    park:update(1/30, { x = 0, y = 0, z = 0, yaw = 0 })
    assert(park.publicTheme == "new_year", "The park should change after Christmas without a restart")
    month, day = 13, 1
    park.elapsed = 121
    park:update(1/30, { x = 0, y = 0, z = 0, yaw = 0 })
    assert(park.publicTheme == nil, "An invalid radio date should restore the everyday park")
    shot("common-ground-everyday")
    app.g, p.clockDate = g, clockDate
    print("PASS Common Ground uses the platform clock, refreshes after Christmas and tolerates an invalid clock")
end

local function within(x, y, area)
    return x >= area[1] and x < area[1]+area[3] and y >= area[2] and y < area[2]+area[4]
end

local function inArea(x, y, areas)
    for _, area in ipairs(areas) do if within(x, y, area) then return true end end
    return false
end

local outdoor = app.renderer.ads[map]
assert(#outdoor == #map.ads and #outdoor >= 45 and #map.interior.ads >= 2)
local mallSigns = app.renderer.ads[map.mallInterior]
assert(#mallSigns == 1 and mallSigns[1].id == "redtag"
    and mallSigns[1].panel.lines[3] == "PAY MORE, EXPECT ACTION")
assert(not app.renderer.ads[map.faaInterior], "FAA Headquarters should have no indoor ads")
local placements, checkedAds = 0, {}
for _, area in ipairs({ map, map.interior, map.mallInterior }) do
    assert(#app.renderer.ads[area] == #area.ads, "Each configured ad needs a valid mount")
    for _, ad in ipairs(app.renderer.ads[area]) do
        assert(ad.panel and #ad.panel.lines >= 2, ad.id .. " needs readable copy")
        if not checkedAds[ad.id] then
            assert(p.bitmap(ad.badge, 0, 0, 100), ad.id .. " must ship its small emblem")
            assert(not p.bitmap("ad_" .. ad.id, 0, 0, 100), ad.id .. " must not ship a whole-board bitmap")
            checkedAds[ad.id] = true
        end
        placements = placements+1
    end
end
print("PASS packaged emblems and live copy for all " .. placements .. " ad placements")

do
    local Signage = import("engine.signage")
    local bitmap, draw = p.bitmap, p.text
    local decoded, lettered
    p.bitmap = function() decoded = true; return true end
    p.text = function(x, y, label, ink, size)
        if label == "JB'S FPV" then lettered = true end
        draw(x, y, label, ink, size)
    end
    Signage.wordmark(p, "s_shop", "JB'S FPV", 100, 120, 61, 13, 81, 0xf3beff)
    p.bitmap, p.text = bitmap, draw
    assert(lettered and not decoded, "Scaled storefronts must letter at the display font size")
    print("PASS scaled storefront lettering stays readable without decoding a shrunken bitmap")
end

do
    local Signage = import("engine.signage")
    for _, ad in ipairs(outdoor) do
        if ad.id == "lipo" then
            assert(ad.support and ad.mount.compact, "Puff Daddy LiPos uses a compact roof mount")
            for _, zoom in ipairs({ 85, 100 }) do
                for _, offset in ipairs({ { -160, 0 }, { 160, 0 }, { 0, -160 }, { 0, 160 } }) do
                    local camera = Camera.new(ad.x+offset[1], ad.y+offset[2])
                    camera.scale = zoom
                    local left, top, width, height = Signage.bounds(p, camera, ad, true)
                    for _, road in ipairs(map.horizontal) do
                        local _, north = camera:point(ad.x, road[1]-road[2]/2)
                        local _, south = camera:point(ad.x, road[1]+road[2]/2)
                        assert(top+height+5 <= north or top-2 >= south, "Puff Daddy LiPos must clear the street in projection")
                    end
                    for _, road in ipairs(map.vertical) do
                        local west = camera:point(road[1]-road[2]/2, ad.y)
                        local east = camera:point(road[1]+road[2]/2, ad.y)
                        assert(left+width+7 <= west or left-2 >= east, "Puff Daddy LiPos must clear the street in projection")
                    end
                end
            end
        end
    end
end

do
    local Signage, panels = import("engine.signage"), import("data.ad_panels")
    local camera = { raisedPoint = function() return 240, 205 end, point = function() return 240, 205 end }
    local ad = { x = 0, y = 0, mount = { width = 192, height = 100, posts = 0, raise = 0 }, panel = panels.motor }
    local original, selected = p.text, {}
    local language, translator = p.language, p.tr
    p.text = function(x, y, text, ink, size)
        selected[text] = (selected[text] or 0)+1
        assert(x >= 0 and x+p.measure(text, size) <= 480)
        original(x, y, text, ink, size)
    end
    for i = 1, #Locale.names-1 do
        p.language, p.tr = i, Locale.translator(i)
        selected = {}
        p.fill(0, 0, 480, 320, cfg.colors.ink)
        Signage.draw(p, camera, ad, 0, true)
        assert(selected["G-MAXX MOTORS"] == 1)
        for line = 2, 3 do
            local value = ad.panel.lines[line]
            assert(p.tr(value) ~= value and selected[p.tr(value)] == 1,
                Locale.names[i+1] .. " needs its own fitting one-line motor joke: " .. value)
        end
        if i == 2 or i == 5 or i == 11 then host.snapshot("170-motor-localized-" .. i .. ".png") end
    end
    p.text, p.language, p.tr = original, language, translator
    print("PASS compact billboard preserves both translated motor punch lines in all supported languages")
end

do
    local selected = Save.defaults(map)
    selected.story, selected.whoop, selected.freestyle, selected.equipped = 5, 1, 1, 3
    selected.battery, selected.range, selected.cash = 3, 2, 320
    selected.cine, selected.cineBattery, selected.cineRange = 1, 1, 2
    selected.vehicleSeen = import("data.vehicles").mask
    local files = {}
    local store = { read = function(name) return files[name] end,
        write = function(name, value) files[name] = value; return true end }
    local preview = Game.new(map, Save.new(store, map), p, selected)
    preview:transition(true, map.interior)
    app.g = preview
    app:open("garage")
    local rows = Screens.rows(app)
    assert(rows[2].detail == "Batt +1 · VTX +2" and rows[3].detail == "Batt +3 · VTX +2")
    shot("171-backpack-loadout-summaries")
    app.selected = 2
    app:menuEvent({ action = true })
    assert(app.screen == "drone" and app.droneIndex == 2 and selected.equipped == 3)
    assert(app.options[1][1] == "Equip drone")
    for i, option in ipairs(app.options) do
        if option.upgrade and option.upgrade.id == "range" then
            app.selected = i
            rows = Screens.rows(app)
            local rangeRow
            for _, row in ipairs(rows) do if row.i == i then rangeRow = row end end
            assert(rangeRow.label == "VTX +2" and rangeRow.side == "$165")
            app:menuEvent({ action = true })
            assert(selected.equipped == 3 and selected.range == 2 and selected.cineRange == 3 and selected.cash == 155)
            assert(Save.new(store, map).state.cineRange == 3, "Upgrades belong to the selected airframe after reload")
            shot("171-permanent-upgrades")
        end
    end
    app:menuEvent({ back = true })
    assert(app.screen == "garage" and app.selected == 2 and app.backTo == "play")
    assert(not app.options[4].droneIndex and #app.options == 4)
    app:open("play")
    preview.player.x, preview.player.y = table.unpack(map.interior.talk)
    app:playEvent({ action = true })
    assert(app.screen == "jbShop")
    app:menuEvent({ action = true })
    assert(app.screen == "droneShop" and app.options[1].droneIndex == 4 and #app.options == 2)
    app:menuEvent({ action = true })
    assert(app.screen == "droneShop" and selected.mavix == 0 and selected.cash == 155 and not preview.vehicleCard)
    shot("171-mavix-shortfall")
    app:open("title")
    app:open("about")
    assert(app.backTo == "title")
    shot("172-about")
    local project = import("data.about_qr")
    local quiet, cells = 4, #project.modules
    local function checkCode(draw, x1, y1, x2, y2, minimum)
        local labels
        for _, scale in ipairs({ 1, 320/480, 272/320, 480/320 }) do
            local white, black = nil, {}
            labels = {}
            local function pixel(value) return math.floor(value*scale+0.5) end
            local device = setmetatable({ pixelScale = scale, fill = function(x, y, w, h, color)
                local rect = { pixel(x), pixel(y), pixel(x+w), pixel(y+h) }
                if color == 0xffffff then white = rect end
                if color == 0x000000 then black[#black+1] = rect end
            end, text = function(x, y, value, _, size)
                labels[value] = true
                if value == string.sub(project.url, 9) then
                    assert(x > 0 and x+p.measure(value, size) < 480 and y < 283)
                end
            end }, { __index = p })
            draw(setmetatable({ p = device }, { __index = app }))
            local step = (white[3]-white[1])//(cells+quiet*2)
            assert(labels[string.sub(project.url, 9)] and #black > 0 and step >= minimum
                and white[3]-white[1] == white[4]-white[2])
            assert(white[1] >= pixel(x1) and white[3] <= pixel(x2))
            assert(white[2] >= pixel(y1) and white[4] <= pixel(y2))
            local left, top = white[1]+quiet*step, white[2]+quiet*step
            for _, rect in ipairs(black) do
                assert(rect[1] >= left and rect[2] >= top and rect[3] <= left+cells*step and rect[4] <= top+cells*step)
                assert((rect[1]-left)%step == 0 and (rect[3]-left)%step == 0 and (rect[2]-top)%step == 0)
                assert(rect[4]-rect[2] == step)
            end
        end
        return labels
    end
    local aboutText = checkCode(Screens.about, 256, 67, 456, 261, 3)
    assert(aboutText.DefyGravityFPV and aboutText["Variable Gravity"] and aboutText["CONTRIBUTING.md"])
    for _, cabinet in ipairs(import("data.arcade")) do
        assert(not cabinet.pack or aboutText[cabinet.title], "About must credit the installed cabinet by name")
    end
    local campaignText = checkCode(Screens.campaignComplete, 282, 125, 437, 270, 2)
    assert(campaignText["CHAPTER 1"] and campaignText["COMPLETE"])
    print("PASS About and epilogue QR preserve a four-module quiet zone and integer LCD pixels on supported displays")
    app.g = g
    app:open("play")
    print("PASS airframe-specific backpack menus, summaries, prices, save persistence and purchase shortfalls")
end

do
    local renderer = app.renderer
    for _, point in ipairs({ { 581, 659 }, map.redditPark, map.beerGoggles, map.shop, map.cameraDocks, map.rcRidgePlane }) do
        at(point[1], point[2])
        local ranked = {}
        for index, entry in ipairs(renderer:actors(g)) do ranked[index] = entry.actor end
        function renderer:nearbyScenery()
            return { buildings = map.buildings, props = self.props, ads = outdoor }
        end
        local full = renderer:actors(g)
        renderer.nearbyScenery = nil
        assert(#full == #ranked, "Static scenery shortlist changed visible actor count")
        for index, entry in ipairs(full) do
            assert(entry.actor == ranked[index], "Static scenery shortlist changed draw order or hid a visible actor")
        end
    end
    print("PASS the scenery shortlist preserves visible actor order downtown, in parks, at the harbor and in the county")
end
for _, ad in ipairs(outdoor) do
    assert(not inArea(ad.x, ad.y, map.parks))
    assert(not inArea(ad.x, ad.y, { map.skateGrounds, map.golfGrounds, map.freestyleField }))
    assert(ad.support and g.space:floor(ad.x, ad.y, 0) == ad.support.h, ad.id .. " needs a roof")
    assert(ad.support.sign ~= "faa", "FAA Headquarters should have a clear roof")
end
assert(not map.overflowLots, "Billboards should use mounts without fabricated parking lots")
do
    local renderer, billboard = app.renderer
    local sign = import("engine.signage")
    for _, ad in ipairs(outdoor) do
        if ad.id == "iflying" and ad.mount.compact then billboard = ad end
    end
    assert(billboard and billboard.panel.lines[3] == "BUILT FOR BAD IDEAS")
    for _, offset in ipairs({ -42, 0, 42 }) do
        local x, y = billboard.x+offset, billboard.support.y+billboard.support.d+28
        assert(g.space:floor(x, y, 0) == 0, "The new billboard should have a walkable approach")
        at(x, y)
        renderer:actors(g)
        renderer:screenAds(g)
        local displayed
        for _, entry in ipairs(renderer.visible) do
            if entry.actor == billboard and not entry.covered then displayed = true end
        end
        assert(displayed, "The relocated iFlying billboard should be visible from the street")
        local left, top, w, h = sign.bounds(p, g.camera, billboard)
        assert(left >= 0 and left+w <= 480 and top >= 24 and top+h <= 279,
            "The relocated iFlying billboard should stay fully in view on approach")
    end
end
do
    local sign = import("engine.signage")
    local board = { kind = "advertisement", x = 2293, y = 1305, mount = outdoor[1].mount }
    local free = { kind = "advertisement", x = 2293-133, y = 1385, mount = outdoor[1].mount }
    local backup = { kind = "advertisement", x = free.x+8, y = free.y-6, mount = free.mount }
    at(table.unpack(map.beerGoggles))
    app.renderer:actors(g)
    app.renderer:collect(board, g.camera, 190)
    app.renderer:collect(backup, g.camera, 190)
    app.renderer:collect(free, g.camera, 190)
    app.renderer:screenAds(g)
    local visible = {}
    for _, entry in ipairs(app.renderer.visible) do visible[entry.actor] = not entry.covered end
    assert(not visible[board] and visible[backup] ~= visible[free], "The marquee wins and the competing boards do not overlap")
    local left, top, w, h = sign.bounds(p, g.camera, visible[free] and free or backup)
    assert(left > 0 and top > 24 and left+w < 480 and top+h < 279)
    local renderer = app.renderer
    renderer.adCount = 0
    assert(renderer:adFits(g, -60, 80, 144, 58) and renderer:adFits(g, 430, 80, 144, 58),
        "Indoor boards must stay visible while they cross either screen edge")
    assert(not renderer:adFits(g, 480, 80, 144, 58) and not renderer:adFits(g, 80, 287, 144, 58),
        "Offscreen or fully obscured boards must not compete for art loads")
end
do
    for _, x in ipairs({ 2193, 2197 }) do
        at(x, 63)
        local renderer, shown = app.renderer, 0
        renderer:actors(g)
        renderer:screenAds(g)
        for _, entry in ipairs(renderer.visible) do
            local ad = entry.actor
            if ad.kind == "advertisement" and (ad.id == "hornet" or ad.id == "iflying") and not entry.covered then
                shown = shown+1
            end
        end
        assert(shown == 2, "Adjacent downtown boards should remain readable across a short walk")
    end
end
do
    local renderer = app.renderer
    local building, sprite = renderer.building, renderer.sprite
    local function checkMotorMount(x, y)
        local geometry, billboard = 0, 0
        function renderer:building(...)
            geometry = geometry+1
            return building(self, ...)
        end
        function renderer:sprite(game, entry, dark)
            if entry.actor.kind == "tree" then geometry = geometry+1 end
            if not entry.covered and entry.actor.kind == "advertisement" and entry.actor.id == "motor" then billboard = geometry end
            return sprite(self, game, entry, dark)
        end
        at(x, y)
        app:draw()
        renderer.building, renderer.sprite = nil, nil
        assert(geometry > 0 and billboard == geometry, "Motor board must stay above buildings and trees")
    end
    checkMotorMount(2418, 1432)
    checkMotorMount(4863, 2708)
    checkMotorMount(989, 1326)
end
shot("75-monster-beast-billboard")
at(1921, 2352)
shot("103-luminous-rooftop")
at(3124, 902)
shot("104-djx-street-board")
at(table.unpack(map.redditPark))
shot("105-open-park")
at(1652, 724)
g.camera.scale = 86
shot("131-reddit-park-overview")
do
    local text = p.text
    local stops = {
        { 1412, 732, "/r/fpv PARK", 0xcbe8ac, "park-west-entrance" },
        { map.parkFlightPad[1], map.parkFlightPad[2], "PRACTICE FIELD", 0x8ce8bf, "park-practice-approach" },
        { map.parkPlayground[1]-6, map.parkPlayground[2]+51, "PLAYGROUND", 0xffca97, "park-playground-approach" },
    }
    for _, stop in ipairs(stops) do
        at(stop[1], stop[2])
        g.ambientTimer = 0
        g:updateAmbient(cfg.step, g.player)
        local painted
        p.text = function(x, y, value, ink, size)
            if value == stop[3] and ink == stop[4] then
                local width = p.measure(value, size)
                local mapLeft = HUD.minimapSize(g)
                assert(x >= 6 and x+width <= 474 and y >= 36 and y+16 < 267)
                assert(x+width < mapLeft-5 or y >= (g.hudMapBottom or HUD.mapBottom)+5)
                if g.bubble then
                    local sx, sy, w, h = HUD.speechBounds(p, g.bubble, g)
                    assert(not sx or x >= sx+w or x+width <= sx or y >= sy+h+5 or y+16 <= sy)
                end
                painted = true
            end
            return text(x, y, value, ink, size)
        end
        shot(stop[5])
        p.text = text
        assert(painted, stop[5] .. " should show the whole park sign on approach")
    end
end
at(2785, 1842)
shot("132-floodway-harbor-loading-bay")
at(883, 2727)
shot("133-alder-marsh-path")
at(8516, 3258)
shot("134-suncrest-fields")
at(6191, 929)
shot("135-cedar-heights")
do
    local bitmap, text = p.bitmap, p.text
    local attempted, labeled = false, false
    p.bitmap = function(name, ...)
        if name == "s_shop" then attempted = true; return false end
        return bitmap(name, ...)
    end
    p.text = function(x, y, value, ...)
        if value == "JB'S FPV" then labeled = true end
        return text(x, y, value, ...)
    end
    at(table.unpack(map.shop))
    shot("jb-storefront-missing-bitmap")
    p.bitmap, p.text = bitmap, text
    assert(attempted and labeled, "JB's storefront must be readable while its bitmap is unavailable")

    local signage = import("engine.signage")
    local roof = { x = -80, y = -30, w = 160, d = 60, h = 20 }
    local board = signage.collect({ { "motor", 0, 0, "roof" } }, { roof })[1]
    local cx, reads, row = 240, 0, nil
    local camera = { scale = 100, point = function() return cx, 192 end }
    local function nop() end
    local typeWidth = { adTall = 20, adDisplay = 16, heading = 10, adBold = 9,
        normal = 8, small = 7, tiny = 6, adTiny = 5 }
    local function measure(value, size)
        return #value*typeWidth[size]
    end
    local paint = {
        native = true, fill = nop, line = nop, tri = nop, shade = nop,
        bitmap = function(id) assert(id == board.badge); reads = reads+1; return reads >= 3 end,
        measure = measure,
        text = function(x, y, value, _, size)
            row = row or { x = x, value = value, size = size }
            assert(x >= 0 and x+measure(value, size) <= 480 and y >= 0)
        end,
    }
    signage.draw(paint, camera, board, 0)
    assert(row.value == "G-MAXX MOTORS")
    local whole = row
    local edge = whole.x+measure(whole.value, whole.size)
    for _, center in ipairs({ 224-whole.x, 232-whole.x, 728-edge, 736-edge }) do
        cx = center
        row = nil
        signage.draw(paint, camera, board, 0)
        local start = row and string.find(whole.value, row.value, 1, true)
        assert(start and row.value ~= whole.value and row.size == whole.size, "Crop the existing lettering")
        assert(row.x == whole.x+center-240+measure(string.sub(whole.value, 1, start-1), row.size),
            "Onscreen letters must keep their original position across retries")
    end
    local visibleReads = reads
    assert(visibleReads > 0, "The wide board has room for its emblem")
    cx = -120
    signage.draw(paint, camera, board, 0)
    signage.wordmark(paint, "s_shop", "JB'S FPV", -150, 40, 75, 15, 100, 0xd5aeff)
    assert(reads == visibleReads, "Fully offscreen signage should never request a texture")

    local bar = import("engine.beer_signs")
    local goggles
    paint.text = function(_, _, value) if string.find(value, "OGGLES", 1, true) then goggles = value end end
    bar.exterior(paint, -109, 104, 160)
    assert(goggles == "OGGLES", "Beer Goggles lettering must crop at the edge instead of disappearing")
end
for _, id in ipairs({ "radio_fatuba_wheel", "rc_sprint_0", "rc_sprint_practice_0" }) do
    assert(p.bitmap(id, 0, 0, 100), id)
end
for _, id in ipairs({ "arrnold", "balsa_kit", "grainline", "channel_club", "rift_rotors", "traxxon", "fatuba_car", "hornet_quad" }) do
    assert(checkedAds[id], id .. " needs a world placement")
end
local hardware = import("data.hardware")
assert(hardware.wheel.name == "Fatuba Pit King Elite" and hardware.radio.name == "RadioKing")
assert(import("data.vehicles").sprint.name == "Fatuba 1:10 Sprint")
assert(not checkedAds.pilotinvoice)

do
    local workshop = Game.new(map, Save.new(storage, map), p, state)
    workshop:transition(true, map.interior)
    local renderer, original = app.renderer, p.text
    local placements = {}
    p.text = function(x, y, value, ...)
        placements[value] = true
        return original(x, y, value, ...)
    end
    local previous = app.g
    app.g = workshop
    for _, x in ipairs({ 510, 562 }) do
        workshop.player.x, workshop.player.y = x, 375
        workshop.camera = Camera.new(x, 375, map.interior)
        placements = {}
        shot("140-workshop-signs-" .. x)
        assert(placements["JB + LUMINOUS"] and placements["SOLDER STATIONS"] and placements["WORK ORDERS"],
            "The workshop board and live area text stay readable across camera movement")
        for _, entry in ipairs(renderer.visible) do
            assert(entry.actor.kind ~= "advertisement", "Workshop boards must paint with the room, behind flight guides and actors")
        end
    end
    assert(workshop.space:floor(map.interior.practicePilot[1], map.interior.practicePilot[2], 5) == 0)
    app.g, p.text = previous, original
    print("PASS stable workshop panels, live labels, and a separate practice-pilot spot")
end
at(559, 650)
assert(g.space:floor(g.player.x, g.player.y, 6) == 0)
shot("120-radioking-max")
at(1165, 802)
shot("136-jb-rooftop")

do
    local traffic = g.population.traffic
    local day = Save.defaults(map)
    traffic:update(0, 0, day)
    assert(#traffic.signals == 16 and #traffic.heads == 32 and #traffic.vehicles >= 55)
    local painted, checkedRoutes, patrols, bus, shuttle, cyclist = {}, {}, 0
    for _, car in ipairs(traffic.vehicles) do
        if car.faaCruiser then assert(not car.active); patrols = patrols+1 end
        if car.asset == "city_bus" then bus = car end
        if car.asset == "county_shuttle" then shuttle = car end
        if car.bike then cyclist = car end
        painted[car.style] = true
        if not checkedRoutes[car.route] then
            for _, leg in ipairs(car.route.legs) do
                local samples = math.ceil(leg.length/11)
                for i = 0, samples do
                    local distance = leg.length*i/samples
                    assert(g.space:floor(leg.x+leg.dx*distance, leg.y+leg.dy*distance, 9) == 0,
                        "Traffic lanes must clear buildings, scenery props and water")
                end
            end
            checkedRoutes[car.route] = true
        end
    end
    assert(patrols == 2 and painted[4] and painted[5] and painted[6] and bus and shuttle and cyclist)
    assert(bus.halfLength > cyclist.halfLength and #g.population.people >= 64)
    for direction = 0, 3 do
        assert(p.bitmap("faa_cruiser_" .. direction, 0, 0, 100))
        assert(p.bitmap("city_bus_" .. direction, 0, 0, 100))
        assert(p.bitmap("county_shuttle_" .. direction, 0, 0, 100))
        for style = 4, 6 do assert(p.bitmap("car" .. style .. "_" .. direction, 0, 0, 100)) end
    end
    local target, stopSignal, stopVertical, stoppedAt, waitStarted, moved, sawAmber
    for tick = 1, 90/cfg.step do
        traffic:update(tick*cfg.step, cfg.step, day)
        for _, signal in ipairs(traffic.signals) do
            assert(signal.horizontal ~= 1 or signal.vertical == 3)
            assert(signal.vertical ~= 1 or signal.horizontal == 3)
            sawAmber = sawAmber or signal.horizontal == 2 or signal.vertical == 2
        end
        if not target then
            for _, car in ipairs(traffic.vehicles) do
                if car.waiting and not car.bike and not car.asset then
                    for _, line in ipairs(car.leg.stops) do
                        local signal = line.signal
                        local color = car.leg.vertical and signal.vertical or signal.horizontal
                        if color == 3 and math.abs(line.at-car.distance) < 0.01 and signal.x < 2000 and signal.y < 1200 then
                            target, stoppedAt, waitStarted = car, car.distance, tick
                            stopSignal, stopVertical = signal, car.leg.vertical
                            local listener = { x = car.x+car.leg.dx*28, y = car.y+car.leg.dy*28 }
                            assert(traffic:streetSound(listener) == "trafficHorn")
                            at((signal.x+car.x)/2, (signal.y+car.y)/2+24)
                            shot("131-downtown-traffic")
                            break
                        end
                    end
                end
                if target then break end
            end
        elseif target.distance > stoppedAt+1 then
            local color = stopVertical and stopSignal.vertical or stopSignal.horizontal
            assert(tick > waitStarted and target.speed > 0 and color == 1)
            moved = true
            break
        end
    end
    assert(target and moved and sawAmber, "Expected traffic to stop for red and leave on green")
    state.mallWins, state.mallBrief = 1, 1
    traffic:update(0, 0, state)
    for _, car in ipairs(traffic.vehicles) do if car.faaCruiser then assert(car.active) end end
    at(table.unpack(map.faaHq))
    shot("132-faa-headquarters-cruiser")
    state.mallWins, state.mallBrief = 0, 0
    traffic:update(0, 0, state)
end
print("PASS working signals, red-light waits and release, horns, buses, cyclists, and gated FAA cruisers")

do
    local Population = import("world.population")
    local idle, full = Population.new(map), Population.new(map)
    local state = Save.defaults(map)
    local focus = { x = map.spawn[1], y = map.spawn[2] }
    idle:update(0, focus, 0, state)
    full:update(0, focus, 0, state)
    local batched, simulated = 0, 0
    local advance = idle.traffic.advance
    idle.traffic.advance = function(self, dt)
        assert(dt <= cfg.step*3+1e-6, "No idle catch-up can simulate more than three traffic steps at once.")
        batched, simulated = batched+1, simulated+math.floor(dt/cfg.step+0.5)
        return advance(self, dt)
    end
    local waiting, releases = {}, 0
    local ticks = math.floor(90/cfg.step+0.5)
    for tick = 1, ticks do
        local time = tick*cfg.step
        idle:update(time, focus, cfg.step, state, true)
        full:update(time, focus, cfg.step, state)
        for i, signal in ipairs(idle.traffic.signals) do
            local reference = full.traffic.signals[i]
            assert(signal.horizontal == reference.horizontal and signal.vertical == reference.vertical)
        end
        for i, car in ipairs(idle.vehicles) do
            if waiting[i] then
                local line, distance, vertical = table.unpack(waiting[i])
                if car.distance > distance+1 then
                    assert((vertical and line.signal.vertical or line.signal.horizontal) == 1)
                    waiting[i], releases = nil, releases+1
                end
            elseif car.active and car.waiting and not car.bike and not car.asset then
                for _, line in ipairs(car.leg.stops) do
                    local color = car.leg.vertical and line.signal.vertical or line.signal.horizontal
                    if color == 3 and math.abs(line.at-car.distance) < 0.01 then
                        waiting[i] = { line, car.distance, car.leg.vertical }
                        break
                    end
                end
            end
        end
    end
    assert(batched < ticks*0.45 and releases > 5, "Idle traffic should save work and still stop and release for the lights.")
    local wakeTime = (ticks+1)*cfg.step
    local before = batched
    idle:update(wakeTime, focus, cfg.step, state, false)
    full:update(wakeTime, focus, cfg.step, state)
    assert(idle.traffic.pending == 0 and simulated == ticks+1)
    assert(batched == before+1 or batched == before+2)
    for i, person in ipairs(idle.people) do
        if (person.x-focus.x)^2+(person.y-focus.y)^2 < 385^2 then
            assert(person.x == full.people[i].x and person.y == full.people[i].y,
                "Nearby walkers must be current when movement resumes.")
        end
    end
    before = batched
    idle:update(wakeTime+cfg.step, focus, cfg.step, state, false)
    assert(batched == before+1 and idle.traffic.pending == 0)
    state.density, state.faaCase = 0, 2
    idle:update(wakeTime+2*cfg.step, focus, cfg.step, state, true)
    for _, car in ipairs(idle.vehicles) do assert(car.active == car.faaCruiser) end
end
print("PASS idle traffic cadence, exact light phases, braking and release, and immediate motion wake")

do
    local previous = g.elapsed
    for i, spec in ipairs(map.ambientFlights) do
        local flight = g.activity.flights[i]
        g.elapsed = (spec.cycle-spec.phase+1)%spec.cycle
        at(spec.home[1], spec.home[2])
        assert(g.space:floor(flight.x, flight.y, 6) == 0, "An ambient pilot needs a free place to stand")
        g.activity:update(g, g.player)
        local wanted = spec.kind == "camera" and "cameraDrone" or "practiceDrone"
        local actor
        for _, item in ipairs(g.activity.visible) do if flight.actor == item then actor = item end end
        assert(actor and actor.z > g.space:floor(actor.x, actor.y, 5), "A local demo flight should clear nearby props")
        assert(actor.kind == wanted)
        g.elapsed = (spec.cycle-spec.phase+spec.window+1)%spec.cycle
        g.activity:update(g, g.player)
        for _, item in ipairs(g.activity.visible) do assert(item ~= actor, "The ambient flight must be intermittent") end
    end
    g.elapsed = 1
    at(3190, 1874)
    g.activity:update(g, g.player)
    local docked, underway = 0, 0
    for _, item in ipairs(g.activity.visible) do
        if item.kind == "harborBoat" then
            if item.docked then docked = docked+1 else underway = underway+1 end
            local water = map.water
            assert(item.x > water[1] and item.x < water[1]+water[3] and item.y > water[2] and item.y < water[2]+water[4])
        end
    end
    assert(docked == 2 and underway == 2)
    g.elapsed = previous
end
print("PASS occasional location-appropriate street flights and moving and docked harbor boats")

at(map.cameraPlaza[1]-43, map.cameraPlaza[2]-7)
assert(select(3, g:interaction()) == "lane" and #g.encounters.cameraDrones == 2)
assert(g.encounters.cameraDrones[1].pilot.controller.name == "DJX ViewLink")
assert(g.encounters.cameraDrones[2].pilot.controller.name == "DJX Motion Controller")
assert(select(2, g.encounters:localSpeech(g.player)):find("lens sticker", 1, true))
shot("76-djx-at-east-ridge")
g:action()
assert(g.dialogue.optional and g.dialogue.lines[1][2]:find("DJX Mavix", 1, true))
assert(g.dialogue.lines[2][2]:find("obstacle avoidance", 1, true)
    and g.dialogue.lines[3][2] == "Yeah. I'm the obstacle avoidance.")
shot("77-camera-pilot-dialogue")
g:advanceDialogue(true)
at(table.unpack(map.djxDemoBlock))
assert(g.space:floor(g.player.x, g.player.y, 7) == 0 and select(3, g:interaction()) == "glen")
assert(select(2, g.encounters:localSpeech(g.player)):find("three-car garage", 1, true))
g:action()
assert(g.dialogue.optional and g.dialogue.lines[1][2]:find("Scharfenfreude Optik", 1, true)
    and g.dialogue.lines[2][2]:find("Motion Controller", 1, true))
shot("78-djx-demo-block")
g:advanceDialogue(true)
print("PASS DJX pilots across two blocks, both controllers, ambient lines, and the Mavix 8K demo")

do
    local ControlCard = import("ui.control_card")
    local radio = { device = "radio", radioModel = "tx15", radioBrand = "RadioKing", action = "OK / SF", actionAlias = "SF",
        launchSwitch = "SD", launchFlight = "SD DOWN", returnFlight = "SD UP", hold = "Hold OK / SF" }
    local maxRadio = setmetatable({ radioMax = true }, { __index = radio })
    local remapped = { device = "radio", radioModel = "tx15", action = "OK / SF / SB",
        actionSwitch = "SB", actionAlias = "SF", launchSwitch = "SA",
        launchFlight = "SA DOWN", returnFlight = "SA UP", hold = "Hold OK / SF" }
    local momentary = { device = "radio", radioModel = "tx15", action = "OK / SA", actionSwitch = "SA",
        launchSwitch = "SF", launchFlight = "SF", returnFlight = "SF", hold = "Hold OK" }
    local generic = { device = "radio", radioModel = "mode2", action = "OK / SH", actionAlias = "SH",
        launchSwitch = "SD", launchFlight = "SD DOWN", returnFlight = "SD UP", hold = "Hold OK / SH" }
    local otherRadio = setmetatable({ radioBrand = "FlyGuy", radioModel = "st16" }, { __index = generic })
    local mk3 = setmetatable({ radioBrand = "RadioKing", radioModel = "tx16smk3", map = "SC",
        missions = "SA", backpack = "SB" }, { __index = generic })
    local shark = setmetatable({ radioBrand = "JumpShark", radioModel = "t15pro", map = "SE",
        momentaryMap = true, missions = "SA", backpack = "SB" }, { __index = radio })
    local iflying = setmetatable({ radioBrand = "iFlying", radioModel = "c14",
        action = "OK", hold = "Hold OK" }, { __index = generic })
    local noFlight = { device = "radio", radioModel = "mode2", action = "OK / SH", actionAlias = "SH",
        launchFlight = "OK / SH", returnFlight = "OK / SH", hold = "Hold OK / SH" }
    local profiles = {
        { radio, "drone", "155-drone-controls-tx15" },
        { remapped, "drone", "156-drone-controls-remapped" },
        { momentary, "car", "157-car-controls-remapped" },
        { generic, "car", "158-car-controls-generic-radio" },
        { p.controlBindings(state, { device = "keyboard" }), "drone", "159-drone-controls-keyboard" },
        { p.controlBindings(state, { device = "gamepad" }), "car", "160-car-controls-xbox" },
        { p.controlBindings(state, { device = "usb", usbButtons = "29,30,31,32" }), "drone", "161-drone-controls-usb" },
        { radio, "cine", "162-cinewhoop-controls-tx15" },
        { radio, "mavix", "163-mavix-controls-tx15" },
        { noFlight, "mavix", "164-mavix-controls-pause-return" },
        { maxRadio, "drone", "165-radio-king-max-controls" },
        { otherRadio, "drone", "166-flyguy-controls" },
        { mk3, "drone", "167-radioking-mk3-controls" },
        { shark, "drone", "168-jumpshark-t15-controls" },
        { iflying, "drone", "169-iflying-controls" },
    }
    assert(ControlCard.artwork(mk3, { invertZ = 0 }) == "controls_radioking_mk3")
    assert(ControlCard.artwork(shark, { invertZ = 0 }) == "controls_jumpshark")
    assert(not ControlCard.artwork(mk3, { invertZ = 1 }) and not ControlCard.artwork(otherRadio, { invertZ = 0 }))
    local h7 = setmetatable({ radioModel = "t15h7" }, { __index = shark })
    assert(ControlCard.artwork(h7, { invertZ = 0 }) == "controls_jumpshark")
    local fontHeight = { tiny = 11, small = 12, normal = 15, heading = 25 }
    for index, profile in ipairs(profiles) do
        local bindings, shown, capture = table.unpack(profile)
        for _, width in ipairs({ 480, 320 }) do
            local scale = width/480
            local offset = width == 320 and 13 or 0
            local function physical(x) return math.floor(x*scale+0.5) end
            local labels = {}
            local paint = {
                tr = p.tr, native = bindings.device == "radio", fill = p.fill, line = p.line, tri = p.tri,
                shade = p.shade, bitmap = p.bitmap,
                measure = function(label, size) return math.ceil(p.measure(label, size)*scale)/scale end,
            }
            paint.text = function(x, y, label, color, size)
                labels[label] = true
                local left, top = physical(x), physical(y)+offset
                local right, bottom = left+math.ceil(p.measure(label, size)*scale), top+math.ceil(fontHeight[size]*scale)
                assert(left >= 0 and top >= offset and right <= width and bottom <= physical(320)+offset,
                    string.format("Control card %d (%dpx) clipped %s at %.0f,%.0f", index, width, label, x, y))
                if x >= 248 and y >= 55 and y < 273 then
                    assert(bottom <= physical(262)+offset, "Control instruction runs below its panel: " .. label)
                end
                p.text(x, y, label, color, size)
            end
            for _, mode in ipairs({ "drone", "car", "cine", "mavix" }) do
                p.beginFrame()
                ControlCard.render(paint, mode, bindings, { invertZ = bindings.radioBrand and 0 or index % 2 })
                if width == 480 and mode == shown then host.snapshot(capture .. ".png") end
            end
            if bindings.radioBrand then
                assert(labels[bindings.radioBrand] and labels.MAX == (bindings.radioMax or nil), capture)
            end
        end
    end
    for _, bindings in ipairs({ iflying, shark }) do
        p.beginFrame()
        ControlCard.render(p, "radio", bindings, { invertZ = 0 })
        host.snapshot("quick-guide-" .. bindings.radioModel .. ".png")
    end
    print("PASS branded drone, Cinewhoop, Mavix and car control diagrams fit including a no-map and spring-map radio guide")
end

local original = p.text
p.text = function(x, y, label, color, size)
    assert(x >= 0 and y >= 0 and y <= 306 and x+p.measure(label, size) <= 478,
        string.format("Text outside the screen (%s at %.0f,%.0f)", label, x, y))
    original(x, y, label, color, size)
end
local scriptNames = { [2] = "uk", [5] = "simplified-chinese", [6] = "traditional-chinese", [11] = "hindi" }
local Intro, Solder, Charger = import("ui.intro"), import("ui.solder"), import("ui.charger")
local pilot = import("data.content").pilotIntro
local examExamples = {}
do
    local bank, correctRows = {}, {}
    assert(#questions == 15)
    for _, question in ipairs(questions) do
        assert(not bank[question.prompt])
        bank[question.prompt] = question
    end
    for seed = 1, 64 do
        local drawn = Exam.new({}, seed, 0).questions
        local seen = {}
        assert(#drawn == 5)
        for index, question in ipairs(drawn) do
            assert(not seen[question.prompt])
            seen[question.prompt] = true
            local source = bank[question.prompt]
            assert(question.answers[question.correct] == source.answers[source.correct])
            correctRows[question.correct] = true
            examExamples[question.prompt] = examExamples[question.prompt] or { seed, index }
        end
    end
    for row = 1, 4 do assert(correctRows[row]) end
end
assert(#Locale.names == 12)
for language = 0, #Locale.names-1 do
    state.language = language
    app:labels()
    if language > 0 then assert(p.tr("Language") ~= "Language" and p.tr("Settings") ~= "Settings") end
    assert(Save.decode(Save.encode(state, 8), map).language == language)
    app:open("settings")
    for _, row in ipairs(Screens.rows(app)) do assert(row.y+row.h <= 281) end
    app:draw()
    if scriptNames[language] then shot("78-settings-" .. scriptNames[language]) end
    app:open("pause")
    app:draw()
    app:open("missions", "main")
    app:draw()
    Intro.render(p, pilot, app.controls)
    app:open("workOrders")
    app:draw()
    if language > 0 then
        assert(p.tr("Come back later") ~= "Come back later" and p.tr("Cancel order") ~= "Cancel order")
        assert(p.tr("Solder the %s wire") ~= "Solder the %s wire")
    end
    Solder.new(g.random, 0):draw(p, app.controls)
    local charger = Charger.new(language%3 == 0 and 0 or 2+language%3)
    if language > 0 then
        for _, phrase in ipairs({ "Cancel order", "At 1C, divide mAh by 1000 to get amps.",
            "RUSH %s", "Set the charger to %s.",
            "Over the limit. %s is a label. Turn it down.", "JB: Too slow! The customer is already here.",
            "%s = %s A. Required setting: %s" }) do
            assert(p.tr(phrase) ~= phrase, phrase)
        end
    end
    charger:draw(p, app.controls)
    local target = charger:target()
    for _, position in ipairs({ target-1, target+1, target }) do
        charger.dial = position
        charger:confirm()
        charger:draw(p, app.controls)
    end
    for index, question in ipairs(questions) do
        if language > 0 and index <= 5 then
            assert(p.tr(question.prompt) ~= question.prompt and p.tr(question.reason) ~= question.reason)
            for _, answer in ipairs(question.answers) do assert(p.tr(answer) ~= answer, answer) end
        end
        local seed, slot = table.unpack(assert(examExamples[question.prompt]))
        local exam = Exam.new({}, seed, 0)
        exam.index = slot
        local fill, targets = p.fill, {}
        p.fill = function(x, y, width, height, color)
            if x == 20 and width == 440 then targets[#targets+1] = { y, height } end
            fill(x, y, width, height, color)
        end
        exam:draw(p, app.controls)
        p.fill = fill
        assert(#targets == 4 and targets[4][1]+targets[4][2] < 266, question.prompt)
        for row, rect in ipairs(targets) do assert(exam:tap(p, 35, rect[1]+rect[2]/2) == row) end
        exam:answer(exam.questions[slot].correct)
        exam:draw(p, app.controls)
        exam:advance()
    end
end
state.language = 5
app:labels()
local phrase = string.rep(p.tr("Find Bot in the alley"), 6)
local parts = {}
local fake = { measure = p.measure, text = function(_, _, value)
    assert(p.measure(value, "small") <= 78 and utf8.len(value))
    parts[#parts+1] = value
end }
assert(HUD.wrap(fake, 0, 0, phrase, 78, 14, 0, "small", math.huge) > 3)
assert(table.concat(parts):gsub("%s+", "") == phrase:gsub("%s+", ""))

state.language = 2
app:labels()
app:open("play")
g:transition(true)
g:talk({ { "jb", "I brought out two loaners. Break one and it's still my problem. I'd like to see what you do with the sticks." } })
g.intro = nil
shot("79-uk-dialogue")
p.text = original
print("PASS ad and storefront priority, park sightlines, and 12-language intro, workshop, settings and all 15 quiz layouts")

local places = import("data.missions").places
local shops = {
    { "dollarStore", "dollar", "112-dollar-store", "DOLLAR STORE", "EVERYDAY BINS" },
    { "pastaSupply", "pasta", "113-pasta-3d-storefront", "PASTA 3D", "BY JOSEPH PASTA" },
    { "importExport", "imports", "114-mostly-declared" }, { "lipoPlus", "lipo" },
    { "cncBros", "cnc", "115-cnc-bros-storefront", "CNC BROS", "CARBON FRAMES" },
    { "heatShrink", "shrink", "115-heat-shrink-storefront", "HEAT SHRINK", "WORLD OF TUBING" },
    { "benchPawn", "pawn", "115-bench-test-pawn", "BENCH TEST", "PAWN & REPAIR" },
}
g.dialogue = nil
state.language = 0
app:labels()
g:transition(false)
for _, shop in ipairs(shops) do
    local key, sign, photo, titleText, subtitleText = table.unpack(shop)
    local point = map[key]
    local listed
    for _, waypoint in ipairs(app.waypoints) do
        if waypoint[1] == places[key] and waypoint[2] == point then listed = true; break end
    end
    assert(listed and g.space:floor(point[1], point[2], 9) == 0, key)
    at(table.unpack(point))
    local interaction = g:interaction()
    assert(interaction == nil or interaction == "ped", key)
    if titleText then
        local bitmap, text = p.bitmap, p.text
        local name, subtitle, oldPlaque
        p.bitmap = function(asset, ...)
            if asset == "s_" .. sign then oldPlaque = true end
            return bitmap(asset, ...)
        end
        p.text = function(x, y, value, ink, size)
            if value == titleText and size == "normal" then name = true end
            if value == subtitleText and size == "small" then subtitle = true end
            return text(x, y, value, ink, size)
        end
        app:draw()
        p.bitmap, p.text = bitmap, text
        assert(name and subtitle and not oldPlaque, titleText .. " should use legible live type at the curb")
    else assert(p.bitmap("s_" .. sign, 0, 0, 100), sign) end
    if photo then shot(photo) end
end
print("PASS closed storefront assets and walkable map destinations")

at(741, 990)
g:setWaypoint(map.shop, "JB's FPV Shop")
assert(g.route and #g.route > 1)
for _, waypoint in ipairs(app.waypoints) do assert(waypoint[1] ~= "Parked e-bike") end
app.renderer:actors(g)
for _, entry in ipairs(app.renderer.visible) do assert(entry.actor.kind ~= "bike") end
local routeColors = {}
HUD.worldRoute({ fill = function() end, tri = function(_, _, _, _, _, _, color) routeColors[color] = true end }, g)
assert(next(routeColors) and not routeColors[cfg.colors.gold], "The walking route should use the active destination only.")
g.dialogue = {}
local function unexpectedRoute() error("The walking route must stay hidden during conversations.") end
HUD.worldRoute({ fill = unexpectedRoute, tri = unexpectedRoute }, g)
g.dialogue = nil
shot("128-walking-route")
assert(g:primaryAction() == "bike")
shot("121-on-demand-bike")
app:playEvent({ action = true })
assert(g.mounted and g.vehicleCard and g.vehicleCard.id == "ebike")
shot("122-bike-intro")
app:playEvent({ action = true })
assert(g.bikeTrialRemaining)
for _ = 1, 30 do g:update(cfg.step, { x = 1, y = 0, z = 0, yaw = 0 }) end
assert(not g.bikeTrialRemaining and g.mounted)
shot("129-riding-route")
app:playEvent({ action = true })
assert(not g.mounted)

at(table.unpack(map.shop))
assert(g:primaryAction() == "shop")
shot("123-door-entrance")
app:playEvent({ action = true })
assert(g.room == map.interior)
g:setWaypoint(map.megaMall, "Red Tag Superstore")
local exitX, exitY, _, exitLabel = g:destination()
assert(exitX == g.room.entry[1] and exitY == g.room.entry[2] and exitLabel == "Exit to LiPo City")
at(exitX, exitY)
assert(g:primaryAction() == "out")
shot("124-door-exit")
app:playEvent({ action = true })
assert(not g.inside and g:destination() == map.megaMall[1])
app:open("map")
app.mapZoom = 3
local left, top, w, h = app:mapWindow()
app:mapEvent({ tapX = Screens.mapX+(map.shop[1]-left)*Screens.mapWidth/w,
    tapY = Screens.mapY+(map.shop[2]-top)*Screens.mapHeight/h }, 0)
assert(g.waypoint.name == "JB's FPV Shop" and g.waypoint[1] == map.shop[1])
shot("125-door-map")
g:setWaypoint()
app:open("play")
print("PASS clear bike interaction, door entry and exit prompts, indoor waypoint handoff, and door map selection")
g:transition(true)

g.dialogue = nil
state.language = 0
app:labels()
app:open("garage")
assert(not g.vehicleCard)
local frames = import("data.content").drones
for _, option in ipairs(app.options) do
    assert(not option.droneIndex or state[frames[option.droneIndex].id] == 1)
end
app:menuEvent({ action = true })
assert(app.screen == "drone" and not g.vehicleCard)

app:open("play")
local definitions = import("data.missions")
g:trackMission(definitions.benchIndex)
at(169, 240)
assert(g:primaryAction() ~= "garage" and g:characterCue() == nil)
at(table.unpack(g.room.talk))
local jbAction, jbPrompt = g:primaryAction()
local jbActor, jbCue = g:characterCue()
assert(jbAction == "jbShop" and jbPrompt == "Talk to JB" and jbActor == "jb" and jbCue == "mission")
app:playEvent({ action = true })
assert(app.screen == "jbShop" and app.options[1][1] == "Buy drones")
app:menuEvent({ action = true })
assert(app.screen == "droneShop" and not g.vehicleCard and state.cine == 0)
shot("86-jb-drone-shop")
local shopFiles = {}
local shopStorage = { read = function(name) return shopFiles[name] end,
    write = function(name, payload) shopFiles[name] = payload; return true end }
local purchaseState = assert(Save.decode(Save.encode(state, 20), map))
local vehicle = import("data.vehicles").cine
purchaseState.cash, purchaseState.vehicleSeen = 750, purchaseState.vehicleSeen | vehicle.bit
local buyer = Game.new(map, Save.new(shopStorage, map), p, purchaseState)
app.g = buyer
app:open("droneShop")
app:menuEvent({ action = true })
assert(app.screen == "play" and buyer.vehicleCard == vehicle and purchaseState.cash == 0 and purchaseState.cine == 1)
shot("86-cinewhoop-acquisition")
app:playEvent({ action = true })
assert(not buyer.vehicleCard and purchaseState.vehicleSeen & vehicle.bit ~= 0)
local bought = assert(Save.new(shopStorage, map).state)
assert(bought.vehicleSeen == purchaseState.vehicleSeen and bought.cine == 1 and bought.cash == 0)
app:open("garage")
assert(app.options[2].droneIndex == 2 and not buyer.vehicleCard)
print("PASS equipment-only backpack, JB purchases, and acquisition artwork for previously browsed frames")
app.g = g
app:open("play")
app:playEvent({ action = true })
assert(app.screen == "jbShop")
app:menuEvent({ nav = 1, action = true })
assert(app.screen == "workOrders" and app.options[1][1] == "Bench Queue" and app.options[2][1] == "Charge Queue")
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "jbShop")
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "play")
local bx, by = table.unpack(g.room.solderBench)
at(bx, by)
assert(g:target() == bx and g:primaryAction() == "workOrders")
g.activity:update(g, g.player)
local shopDrones = 0
for _, actor in ipairs(g.activity.visible) do
    if actor.kind == "practiceDrone" then shopDrones = shopDrones+1 end
end
assert(shopDrones == 3)
shot("147-jb-repair-station")

local cash = state.cash
local workshopStorage, previousSave
do
    local files = {}
    workshopStorage = {
        read = function(name) return files[name] end,
        write = function(name, data) files[name] = data; return true end,
        saveEntropy = function() return string.rep("57", 32) end,
    }
    previousSave, g.save = g.save, Save.new(workshopStorage, map)
end
app:playEvent({ action = true })
assert(app.screen == "workOrders" and app.options[1][1] == "Bench Queue" and app.options[2][1] == "Charge Queue")
shot("147-jb-work-orders")
app:menuEvent({ action = true }, cfg.step)
assert(app.screen == "solder")
local starterTicket = app.solder
app:menuEvent({ back = true }, cfg.step)
assert(g:workOrderClean(definitions.bench) and state.workOrdersUsed == 0)
app:menuEvent({ action = true }, cfg.step)
assert(app.solder.partSide == starterTicket.partSide and app.solder.maskSwapped == starterTicket.maskSwapped)
for side, pads in ipairs(starterTicket.pads) do
    assert(app.solder.marks[side] == starterTicket.marks[side])
    for index, pad in ipairs(pads) do assert(app.solder.pads[side][index][3] == pad[3]) end
end
app:menuEvent({ action = true }, cfg.step)
assert(app.solder.misses == 1 and state.cash == cash)
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "workOrders")
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "play" and state.cash == cash and state.benchJobs == 0 and state.workOrdersUsed == 0)
local backedOut = assert(Save.new(workshopStorage, map).state)
assert(backedOut.workOrderSeed == state.workOrderSeed and backedOut.workOrderSeed > 0
    and backedOut.workOrderFaults == definitions.bench.faultBit)
local function benchPad(board, side, target)
    local pad = board.pads[side][target]
    for _ = 1, 260 do
        local selected, aimedSide = board:linedUp()
        if selected == target and aimedSide == side then return end
        local dx, dy = pad[1]-board.x, pad[2]-board.y
        local gap = math.max(8, math.sqrt(dx*dx+dy*dy))
        app:menuEvent({ x = dx/gap, y = dy/gap }, cfg.step)
    end
    error("Could not reach the bench pad")
end

local function benchPin(board, side, terminal)
    for i, pad in ipairs(board.pads[side]) do if pad[3] == terminal then return i end end
    error("Missing pad " .. terminal)
end

local function wireBoard(board, fault)
    while board.joint <= #board.board.wires do
        local index = board.joint
        local firstSide = index%2 == 1 and 2 or 1
        local side = board.joints[firstSide][index] and 3-firstSide or firstSide
        if fault == "colors" and (index == 3 or index == 4) then index = 7-index end
        local wire = board.board.wires[index]
        local terminal = side == board.partSide and wire.part or wire.fc
        if fault == "signal" and side ~= board.partSide then
            local port = terminal:match("^[TR]X(%d)$")
            if port then terminal = (terminal:sub(1, 1) == "T" and "RX" or "TX") .. port end
        end
        benchPad(board, side, benchPin(board, side, terminal))
        app:menuEvent({ action = true }, cfg.step)
    end
end
do
    local function straight(n)
        if n == 360 then return 360 end
        if n == 101 then return 51 end
        return 1
    end
    local wandering, held = Solder.new(straight, 0), Solder.new(straight, 0)
    for _ = 1, 15 do
        wandering:update({}, cfg.step)
        held:update({ x = -0.34 }, cfg.step)
    end
    assert(wandering.x > 260 and math.abs(held.x-239) < 1,
        "The starter iron should drift steadily and respond to a modest stick correction")
    assert(held.board.name == "Receiver" and #held.pads[1] == 4 and #held.board.wires == 4)
    local hands = Solder.new(straight, 0)
    hands:update({}, 0)
    hands.x, hands.y = table.unpack(hands.pads[2][1], 1, 2)
    hands:update({ yaw = 0.9, x = 0.2 }, 0)
    assert(hands.joints[2][1] == 1 and not hands.joints[1][1] and hands.joint == 1)
    hands.x, hands.y = table.unpack(hands.pads[1][1], 1, 2)
    hands:update({ yaw = 0.9 }, 0)
    assert(not hands.joints[1][1])
    hands:update({}, 0)
    hands:update({ yaw = -0.9 }, 0)
    assert(hands.joints[1][1] == 1 and hands.joint == 2,
        "Left yaw must apply the iron once per flick without requiring the aiming hand")
    local previous = held
    for count = 1, 4 do
        local later = Solder.new(straight, count)
        assert(later.pull > previous.pull and later.radius <= previous.radius)
        if count < 4 then assert(#later.pads[1] >= #previous.pads[1] and later.radius < previous.radius) end
        for _, fixture in ipairs({ held, later }) do
            local pad = fixture.pads[1][1]
            fixture.x, fixture.y = pad[1]+13, pad[2]
        end
        assert(held:linedUp() == 1 and not later:linedUp(), "Only the first job should accept this wider aim")
        previous = later
    end
    local compass = Solder.new(straight, 3)
    local gps = Solder.new(straight, 1)
    assert(#gps.board.wires == 4 and #compass.board.wires == 6)
    assert(gps.marks[gps.partSide] == "M10 PPS" and compass.marks[compass.partSide] == "M10 + MAG")
    for _, pads in ipairs(gps.pads) do
        for _, pad in ipairs(pads) do assert(pad[3] ~= "SCL" and pad[3] ~= "SDA") end
    end
    assert(compass.board.wires[5].fc == "SDA" and compass.board.wires[6].fc == "SCL")
    local sides, ports, partOrders, fcOrders = {}, {}, {}, {}
    local blankEnds = {}
    for seed = 1, 16 do
        local receiver = Solder.new(import("engine.mathx").random(seed*27), 0)
        sides[receiver.partSide] = true
        local port = receiver.board.wires[3].fc:match("^TX(%d)$")
        assert(port and receiver.board.wires[4].fc == "RX" .. port)
        ports[port] = true
        local part, fc = receiver.pads[receiver.partSide], receiver.pads[3-receiver.partSide]
        partOrders[part[1][3]] = true
        fcOrders[fc[1][3]:gsub("%d$", "") .. fc[2][3]:gsub("%d$", "")] = true
        for _, count in ipairs({ 1, 3 }) do
            local hidden = Solder.new(import("engine.mathx").random(seed*27), count)
            for _, pads in ipairs(hidden.pads) do
                local ground = pads[1].hidden and 1 or #pads
                local adjacent = ground == 1 and 2 or #pads-1
                assert(pads[ground][3] == "GND" and pads[ground].hidden and pads[adjacent][3] == "5V")
                for i, pad in ipairs(pads) do assert(not pad.hidden or i == ground) end
                blankEnds[ground == 1 and "top" or "bottom"] = true
            end
        end
    end
    assert(sides[1] and sides[2] and next(ports, next(ports)) and next(partOrders, next(partOrders))
        and next(fcOrders, next(fcOrders)), "Seeded bench variants must move both boards, reorder pads and vary the UART")
    assert(blankEnds.top and blankEnds.bottom, "The blank ground pad moves with its labeled power neighbor")
    local turning = Solder.new(function(n) return n end, 2)
    local startX, startY = turning.dx, turning.dy
    for _ = 1, 62 do
        local dx, dy = turning.dx, turning.dy
        turning:update({}, cfg.step)
        assert(math.abs(turning.dx-dx)+math.abs(turning.dy-dy) < 3, "Drift must turn smoothly without jumps")
    end
    assert(math.abs(turning.dx-startX)+math.abs(turning.dy-startY) > 30, "The drift direction must continue to evolve")
    print("PASS wider starter aim, left and right solder placement, harder boards, and smooth drift")
end
do
    local complete, misrouted = 0, 0
    for order = 0, 3 do
        local function makeBoard()
            return Solder.new(import("engine.mathx").random(965+order), order)
        end
        local sample = makeBoard()
        local pins, owners = { {}, {} }, { {}, {} }
        local count = #sample.board.wires
        for side = 1, 2 do
            for index, wire in ipairs(sample.board.wires) do
                local label = side == sample.partSide and wire.part or wire.fc
                for pin, pad in ipairs(sample.pads[side]) do
                    if pad[3] == label then pins[side][index], owners[side][pin] = pin, index end
                end
            end
        end
        local roles, used = {}, {}
        local function testPermutations(index)
            if index <= count then
                for role = 1, count do
                    if not used[role] then
                        roles[index], used[role] = role, true
                        testPermutations(index+1)
                        used[role] = nil
                    end
                end
                return
            end
            local fixture, wrong = makeBoard(), 0
            for i, role in ipairs(roles) do
                for side = 1, 2 do fixture.joints[side][i] = pins[side][role] end
                if role ~= i then wrong = wrong+1 end
            end
            local pass = fixture:test()
            assert(pass == (wrong == 0) and fixture.misses == 0)
            if wrong > 0 then
                local review = assert(fixture.colorReview)
                assert(review.passed and #review.problems == wrong)
                for _, problem in ipairs(review.problems) do
                    assert(fixture.faults[1][problem.index] and fixture.faults[2][problem.index])
                end
            end
            complete = complete+1
        end
        testPermutations(1)
        for side = 1, 2 do
            for index, expected in ipairs(pins[side]) do
                for pin in ipairs(sample.pads[side]) do
                    if pin ~= expected then
                        local fixture = makeBoard()
                        for i = 1, count do
                            for endSide = 1, 2 do fixture.joints[endSide][i] = pins[endSide][i] end
                        end
                        local other = owners[side][pin]
                        fixture.joints[side][index] = pin
                        if other then fixture.joints[side][other] = expected end
                        assert(fixture:test() == false and fixture.misses == 1)
                        local review = assert(fixture.colorReview)
                        assert(not review.passed and #review.problems == (other and 2 or 1))
                        for _, problem in ipairs(review.problems) do
                            assert(fixture.faults[side][problem.index] and not fixture.faults[3-side][problem.index])
                        end
                        misrouted = misrouted+1
                    end
                end
            end
        end
    end
    assert(complete == 1488 and misrouted == 200)
    print("PASS all 1488 complete wire permutations and 200 single-sided misroutes across every board")
end
local function restockWorkshop()
    local capacity = definitions.workOrderCapacity
    assert(state.workOrdersUsed == capacity and state.workOrdersAway == 0)
    local loaded = assert(Save.decode(Save.encode(state, 50), map))
    assert(loaded.workOrdersUsed == capacity and loaded.workOrdersAway == 0)
    local previous = assert(Save.decode(Save.encode(state, 50, 31), map))
    assert(previous.workOrdersUsed == 0 and previous.benchJobs == state.benchJobs
        and previous.chargeJobs == state.chargeJobs)
    local requirement = "Come back later"
    for _, index in ipairs({ definitions.benchIndex, definitions.chargeIndex }) do
        local _, status, detail = g.missions:branch(index)
        assert(status == "LOCKED" and detail == requirement)
    end
    app:playEvent({ action = true })
    assert(app.screen == "workOrders" and app.options[1].readOnly and app.options[2].readOnly)
    local rows = Screens.rows(app)
    for index = 1, 2 do
        assert(rows[index].i == index and rows[index].side == p.tr("LOCKED")
            and rows[index].sideColor == cfg.colors.red)
    end
    local row = rows[2]
    app:menuEvent({ action = true, tapX = row.x+3, tapY = row.y+3 }, cfg.step)
    assert(app.screen == "workOrders" and not app.charger and not app.solder)
    shot("147a-jb-work-orders-restocking")
    app:menuEvent({ back = true }, cfg.step)
    local idle = { x = 0, y = 0, z = 0, yaw = 0 }
    local frames = definitions.workOrderRestock/(10*cfg.step)
    for _ = 1, frames do g:update(cfg.step, idle) end
    assert(state.workOrdersAway == 0 and state.workOrdersUsed == capacity,
        "Time in JB's shop cannot refill the shared queue")
    g:transition(false)
    for _ = 1, frames-1 do g:update(cfg.step, idle) end
    assert(state.workOrdersAway == definitions.workOrderRestock-1)
    local resumed = assert(Save.decode(Save.encode(state, 51), map))
    assert(resumed.workOrdersAway == state.workOrdersAway and resumed.workOrdersUsed == capacity)
    assert(g.missions:workOrderRequirement() == requirement)
    g:update(cfg.step, idle)
    assert(state.workOrdersUsed == 0 and state.workOrdersAway == 0)
    g:transition(true)
    at(bx, by)
end

do
    app:playEvent({ action = true })
    app:menuEvent({ action = true }, cfg.step)
    local board = assert(app.solder)
    wireBoard(board, "colors")
    app:menuEvent({ action = true }, cfg.step)
    local review = assert(board.colorReview)
    assert(review.passed)
    for _ = 1, #review.problems+2 do app:menuEvent({ action = true }, cfg.step) end
    assert(board.removing)
    app:menuEvent({ pause = true, action = true }, cfg.step)
    assert(app.screen == "workOrders" and app.selected == 1 and state.workOrdersUsed == 0 and state.cash == cash)
    app:menuEvent({ back = true }, cfg.step)
end

for order, name in ipairs({ "Receiver", "GPS Only", "4-in-1 ESC" }) do
    app:playEvent({ action = true })
    app:menuEvent({ action = true }, cfg.step)
    local board = assert(app.solder)
    assert(board.board.name == name)
    if order == 1 then
        shot("148-bench-queue")
        benchPad(board, 2, benchPin(board, 2, "5V"))
        wireBoard(board, "signal")
        assert(state.cash == cash and board.misses == 0 and #board.joints[1] == 4 and #board.joints[2] == 4,
            "Both ends are soldered, and fault feedback belongs at the test stage")
        app:menuEvent({ action = true }, cfg.step)
        local part, fc = board.partSide, 3-board.partSide
        local review = assert(board.colorReview)
        assert(state.cash == cash and board.misses == 1 and review.page == 1 and not review.passed
            and #review.problems == 2 and not board.removing)
        assert(review.outcome:find("A lesson in that mistake", 1, true) and board.joints[part][3] and board.joints[fc][3])
        for _ = 1, #review.problems+2 do app:menuEvent({ action = true }, cfg.step) end
        assert(board.joint == 3 and board.side == fc and board.removing and not board.colorReview)
        shot("148b-bench-rewire")
        local fixedPart, wrongFC = board.joints[part][3], board.joints[fc][3]
        benchPad(board, fc, board.joints[fc][4])
        app:menuEvent({ action = true }, cfg.step)
        assert(board.joints[fc][3] == wrongFC and board.joint == 3,
            "Aiming at another pad must never remove the marked joint")
        benchPad(board, fc, wrongFC)
        app:menuEvent({ action = true }, cfg.step)
        assert(board.joints[part][3] == fixedPart and not board.joints[fc][3] and board.joint == 4 and board.removing)
        benchPad(board, fc, board.joints[fc][4])
        app:menuEvent({ action = true }, cfg.step)
        assert(not board.removing and board.joint == 3 and board.misses == 1 and state.cash == cash)
    elseif order == 2 then
        local priorCash = state.cash
        wireBoard(board, "colors")
        assert(not g:workOrderClean(definitions.bench) and board.misses == 0,
            "A wrong committed joint must count against first-pass pay even before testing")
        app:menuEvent({ action = true }, cfg.step)
        local review = assert(board.colorReview)
        assert(review.page == 1 and review.passed and #review.problems == 2
            and not board.failedTest and not board.removing and board.misses == 0)
        shot("148c-bench-continues-check")
        app:menuEvent({}, cfg.step)
        assert(review.page == 1 and state.cash == priorCash and state.benchJobs == 1)
        app:menuEvent({ action = true }, cfg.step)
        assert(review.page == 2 and review.problems[1].index == 3)
        shot("148d-bench-chuggy-color-convention")
        app:menuEvent({ action = true }, cfg.step)
        assert(review.page == 3 and review.problems[2].index == 4)
        app:menuEvent({ action = true }, cfg.step)
        assert(review.page == 4)
        app:menuEvent({ action = true }, cfg.step)
        assert(not board.colorReview and board.removing and board.joint == 3 and board.side == 1)
        for index = 3, 4 do
            for side = 1, 2 do
                assert(board.removing and board.joint == index and board.side == side)
                benchPad(board, side, assert(board.joints[side][index]))
                app:menuEvent({ action = true }, cfg.step)
            end
        end
        assert(not board.removing and board.joint == 3)
        assert(board.joints[1][1] and board.joints[2][1] and board.joints[1][2] and board.joints[2][2])
        assert(state.cash == priorCash and state.benchJobs == 1,
            "Continuity and color review must not pay until all four marked joints have been corrected")
    end
    wireBoard(board, false)
    app:menuEvent({ action = true }, cfg.step)
    local expected = definitions.bench.cash+(order > 2 and definitions.bench.perfect or 0)
    assert(state.benchJobs == order and g.reward.data.cash == expected and state.workOrderFaults == 0)
    app:playEvent({ action = true })
    if order == 2 then restockWorkshop() end
end
assert(state.cash == cash+3*definitions.bench.cash+definitions.bench.perfect)
assert(Save.decode(Save.encode(state, 22), map).benchJobs == 3)
print("PASS work orders with two-ended soldering, electrical faults, UART color review, exact desoldering, and persisted pay")

do
    local training = {
        { "1C", { 450, 3000, 850 }, { 4, 30, 8 } },
        { "1C", { 550, 1300, 2200 }, { 5, 13, 22 } },
        { "1C", { 875, 1675, 3825 }, { 8, 16, 38 } },
    }
    local rates = { "1.5C", "2.0C", "1C", "1.5C", "2.0C" }
    local recent, distinct = {}, 0
    local replayState = assert(Save.decode(Save.encode(state, 52), map))
    local rebuilt = Game.new(map, Save.new(storage, map), p, replayState)
    for count = 0, #training+#rates*3-1 do
        state.chargeJobs, replayState.chargeJobs = count, count
        local order = Charger.new(count, g:workOrderRandom(definitions.charge))
        local replayed = Charger.new(count, rebuilt:workOrderRandom(definitions.charge))
        local tutorial = training[count+1]
        local rate = tutorial and tutorial[1] or rates[(count-#training)%#rates+1]
        assert(order:rateLabel() == rate and (order.order.hint ~= nil) == (count == 0))
        local sizes = {}
        for index, pack in ipairs(order.order.packs) do
            local capacity = order:pack()[1]
            local setting = capacity*order.order.rate//1000
            assert(order.position == index and capacity == replayed.order.packs[index][1] and capacity%25 == 0)
            assert(order:target() == setting and setting >= 1 and setting <= 50)
            if tutorial then assert(capacity == tutorial[2][index] and setting == tutorial[3][index]) end
            sizes[index] = pack[1]
            order.dial = setting-1
            assert(order:confirm() == false and order.result == "low")
            if setting < 50 then
                order.dial = setting+1
                assert(order:confirm() == false and order.result == "high")
            end
            order.dial = setting
            assert(order:confirm() == false and order.result == "set")
            assert(order:confirm() == (index == #order.order.packs))
        end
        local signature = table.concat(sizes, ",")
        if not tutorial and not recent[signature] then distinct = distinct+1; recent[signature] = true end
    end
    assert(distinct >= #rates*2, "Post-training tickets should vary and survive reloads")
    state.chargeJobs = 0
    local drawText, hasAnswer = p.text, false
    p.text = function(x, y, value, ...)
        if string.find(value, "Required setting", 1, true) then hasAnswer = true end
        return drawText(x, y, value, ...)
    end
    local rush = Charger.new(#training)
    rush:confirm()
    rush:draw(p, app.controls)
    assert(not hasAnswer)
    rush.dial = rush:target()
    rush:confirm()
    rush:draw(p, app.controls)
    assert(hasAnswer)
    p.text = drawText
    print("PASS charger training, exact 0.1 A floors, 25 mAh increments and stable varied rush tickets")
end

g:trackMission(definitions.chargeIndex)
assert(g:target() == bx and select(2, g:target()) == by)
local beforeCharging = state.cash
do
    app:playEvent({ action = true })
    app:menuEvent({ action = true }, cfg.step)
    local dial = assert(app.charger)
    app:menuEvent({ nav = dial:target()-dial.dial, action = true }, cfg.step)
    assert(dial.result == "set" and state.workOrdersUsed == 1 and g:workOrderClean(definitions.charge))
    app:menuEvent({ tapX = 440, tapY = 299, action = true }, cfg.step)
    assert(app.screen == "workOrders" and app.selected == 2 and state.chargeJobs == 0
        and state.workOrdersUsed == 1 and state.cash == beforeCharging)
    app:menuEvent({ back = true }, cfg.step)
end
app:playEvent({ action = true })
assert(app.screen == "workOrders" and app.selected == 2)
app:menuEvent({ action = true }, cfg.step)
local charger = assert(app.charger)
assert(charger:pack()[1] == 450 and charger.dial == 1 and charger:target() == 4)
app:menuEvent({ nav = 2, action = true }, cfg.step)
assert(charger.result == "low" and charger.dial == 3 and charger.position == 1 and state.cash == beforeCharging)
do
    local drawText, complaint = p.text, false
    p.text = function(x, y, value, ...)
        if string.find(value, "JB: Too slow!", 1, true) then complaint = true end
        return drawText(x, y, value, ...)
    end
    shot("149a-charger-too-slow")
    p.text = drawText
    assert(complaint)
end
app:menuEvent({ nav = 2 }, cfg.step)
app:menuEvent({ action = true }, cfg.step)
assert(charger.result == "high" and charger.dial == 5)
shot("149-charger-over-limit")
app:menuEvent({ tapX = 267, tapY = 173 }, cfg.step)
app:menuEvent({ action = true }, cfg.step)
assert(charger.result == "set" and charger.dial == 4)
shot("150-charger-correct")
assert(not g:workOrderClean(definitions.charge))
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "workOrders" and state.workOrdersUsed == 1 and app.options[2][3]() == "$100  BASE PAY")
local restarted = Save.new(workshopStorage, map)
assert(restarted.state.workOrderFaults == definitions.charge.faultBit
    and restarted.state.workOrderSeed == state.workOrderSeed and restarted.state.workOrdersUsed == 1)
state = restarted.state
g = Game.new(map, restarted, p, state)
app.g = g
app:open("play")
app:playEvent({ action = true })
assert(app.screen == "workOrders" and app.selected == 2 and app.options[2][3]() == "$100  BASE PAY")
app:menuEvent({ action = true }, cfg.step)
charger = assert(app.charger)
assert(charger.misses == 0 and charger:pack()[1] == 450 and charger:target() == 4)
app:menuEvent({ nav = 3, action = true }, cfg.step)
app:menuEvent({ action = true }, cfg.step)
assert(charger:pack()[1] == 3000 and charger.dial == 1)
for _ = 1, 3 do
    app:menuEvent({ y = 0 }, cfg.step)
    app:menuEvent({ y = -1 }, cfg.step)
end
app:menuEvent({ x = 0 }, cfg.step)
app:menuEvent({ x = -1 }, cfg.step)
assert(charger.dial == 30)
app:menuEvent({ action = true }, cfg.step)
app:menuEvent({ action = true }, cfg.step)
assert(charger:pack()[1] == 850 and charger:target() == 8)
app:menuEvent({ nav = 7 }, cfg.step)
app:menuEvent({ action = true }, cfg.step)
assert(charger.result == "set" and charger.misses == 0 and state.cash == beforeCharging)
app:menuEvent({ action = true }, cfg.step)
assert(app.screen == "play" and state.chargeJobs == 1 and state.cash == beforeCharging+definitions.charge.cash
    and state.workOrderFaults == 0)
app:playEvent({ action = true })
assert(Save.decode(Save.encode(state, 5), map).chargeJobs == 1)
print("PASS charger dial, rounding, coarse/fine selection, clean cancellation, and persisted first-pass pay")

restockWorkshop()
print("PASS two shared paid orders, cancel during rework and pack confirmation, save migration, and 30 seconds away")
g:trackMission(definitions.chargeIndex)
app:playEvent({ action = true })
app:menuEvent({ action = true }, cfg.step)
local nextOrder = assert(app.charger)
assert(nextOrder:rateLabel() == "1C" and nextOrder:pack()[1] == 550)
shot("150a-charger-second-standard-order")
for _ = 1, 3 do
    app:menuEvent({ nav = nextOrder:target()-nextOrder.dial }, cfg.step)
    app:menuEvent({ action = true }, cfg.step)
    app:menuEvent({ action = true }, cfg.step)
end
assert(state.chargeJobs == 2 and g.reward.data.cash == definitions.charge.cash+definitions.charge.perfect)
app:playEvent({ action = true })
local function fundedCounter(sequence)
    local files = {}
    local card = { read = function(name) return files[name] end,
        write = function(name, payload) files[name] = payload; return true end }
    local funded = Game.new(map, Save.new(card, map), p, assert(Save.decode(Save.encode(state, sequence), map)))
    funded.player.x, funded.player.y = table.unpack(map.interior.talk)
    app.g = funded
    app:open("play")
    app:playEvent({ action = true })
    assert(app.screen == "jbShop")
    app:menuEvent({ action = true })
    assert(app.screen == "droneShop")
    return funded, card
end
local funded = fundedCounter(6)
assert(funded.state.cash == 740 and funded.state.subs == 0)
app:menuEvent({ nav = 1, action = true })
assert(app.notice == "You need $950." and funded.state.freestyle == 0)
app:menuEvent({ nav = -1, action = true })
assert(app.notice == "You need $750." and funded.state.cine == 0)
app.g = g
app:open("play")
app:playEvent({ action = true })
app.selected = 2
app:menuEvent({ action = true }, cfg.step)
local thirdOrder = assert(app.charger)
for _ = 1, 3 do
    app:menuEvent({ nav = thirdOrder:target()-thirdOrder.dial, action = true }, cfg.step)
    app:menuEvent({ action = true }, cfg.step)
end
assert(state.chargeJobs == 3 and g.reward.data.cash == definitions.charge.cash+definitions.charge.perfect)
app:playEvent({ action = true })
local fundedCard
funded, fundedCard = fundedCounter(7)
app:menuEvent({ action = true })
local paid = assert(Save.new(fundedCard, map).state)
assert(app.screen == "play" and funded.state.cash == 105 and paid.cash == 105 and paid.equipped == 2)
app.g = g
g.save = previousSave
print("PASS repeat board and charge orders fund a Cinewhoop from the starting balance with no flight income")

g.state.track = 0
at(544, 361)
local sprite = app.renderer.sprite
local lastSprite
app.renderer.sprite = function(self, game, entry, dark)
    lastSprite = entry.actor
    return sprite(self, game, entry, dark)
end
shot("150-jb-ads-and-drones")
assert(lastSprite == g.player, "Large front boards and shop fixtures must not cover the active player")
app.renderer.sprite = sprite
g:transition(false)
at(map.chase[1]-120, map.chase[2])
g:trackMission(definitions.job.trackIndex)
assert(HUD.travelDistances(p, g, g:mission()) == "Goal 120 ft")
state.units = 0
assert(HUD.travelDistances(p, g, g:mission()) == "Goal 37 m")
shot("151-navigation-distances")
state.job = 1
assert(select(5, g:destination()) == "mission" and g:destination() == map.usb[1])
local dx, dy = map.usb[1]-g.player.x, map.usb[2]-g.player.y
assert(HUD.travelDistances(p, g, g:mission()) == "Goal " .. Units.distance(math.sqrt(dx*dx+dy*dy), state.units))
state.job, state.track, state.units = 0, 0, 1
print("PASS foreground player and compact goal distances in ft and m")

do
    at(669, 658)
    local curb = { x = 576, y = 658 }
    g.mounted, g.rideApproach, g.routeSpace = true, curb, map
    g.route = { { x = 669, y = 658 }, curb }
    local text, fill = p.text, p.fill
    local labels, mapIcon = {}, false
    p.text = function(x, y, value, ...)
        labels[value] = true
        return text(x, y, value, ...)
    end
    p.fill = function(x, y, w, h, color)
        if x >= HUD.mapLeft and y <= 10+HUD.mapHeight and color == 0x9ee8e3 then mapIcon = true end
        return fill(x, y, w, h, color)
    end
    shot("153-curb-dismount-label")
    assert(labels["Dismount here"] and mapIcon, "Mark the curb in the world and on the minimap")
    at(599, 658)
    labels = {}
    shot("154-curb-dismount-action")
    assert(labels["E - Dismount here"], "Give the dismount action the same name as its marker")
    p.text, p.fill = text, fill
    g.mounted, g.rideApproach, g.routeSpace, g.route = false, nil, nil, nil
    print("PASS world label, minimap icon, and contextual dismount prompt")
end

app:open("play")
local function checkActivity(place, kind, photo)
    local point = map[place]
    at(point[1], point[2])
    g.activity:update(g, g.player)
    local actor
    for _, candidate in ipairs(g.activity.visible) do
        if candidate.kind == kind then actor = candidate; break end
    end
    assert(actor and actor.practice, place .. " should have a practice " .. kind)
    local px, py = actor.x, actor.y
    for _ = 1, 20 do g:update(cfg.step, { x = 0, y = 0 }) end
    assert(actor.x ~= px or actor.y ~= py, "Practice actors should move along the course.")
    if photo then
        at(actor.x+45, actor.y+42)
        shot(photo)
    end
end
checkActivity("voltBison", "practiceDrone", "80-quads-on-the-track")
checkActivity("rcCar", "rcCar", "81-buggy-lapping")
checkActivity("rcCrawler", "rcCrawler")
checkActivity("rcRidgePlane", "rcPlane", "82-crosswind-practice")
print("PASS moving practice drones, buggies, crawlers, and planes at active venues")

do
    local priorX, priorY = g.player.x, g.player.y
    local story, density = state.story, state.density
    state.story, state.density = 1, 0
    for _, job in ipairs(import("data.rc").jobs) do
        local point = map[job.place]
        at(point[1], point[2])
        g.activity:update(g, g.player)
        local pilots, craft, props = 0, 0, {}
        for _, actor in ipairs(g.activity.visible) do
            if actor.practicePilot then
                pilots = pilots+1
                assert(g.space:floor(actor.x, actor.y, 4) == 0, job.place .. " practice line intersects scenery")
            elseif actor.kind == job.kind and actor.practice then
                craft = craft+1
            elseif actor.kind == "practiceProp" then
                props[actor.prop] = true
                assert(g.space:floor(actor.x, actor.y, 10) == 0, job.place .. " pit prop intersects scenery")
            end
        end
        assert(pilots == 1 and craft == 1, job.place .. " should be active on a quiet, early visit")
        if job.place == "rcPlane" then
            assert(props.walker and props.dog, "Crosswind flight-line props should be visible at check-in")
        elseif job.kind ~= "rcPlane" then
            assert(props.kit, job.place .. " should have a kit by the driver line")
        end
        g.rc.run = { job = job, layout = { gates = {} } }
        g.activity:update(g, g.player)
        for _, actor in ipairs(g.activity.visible) do
            assert(actor.kind ~= job.kind or not actor.practice, "Loaner trials should clear the matching practice course")
        end
        g.rc.run = nil
    end
    state.story, state.density = story, density
    at(priorX, priorY)
    g.activity:update(g, g.player)
    print("PASS all six RC venues have quiet practice and clear the course for loaner trials")
end
do
    local Paint, RC = import("engine.world_silhouettes"), import("gameplay.rc")
    local camera = Camera.new(100, 100)
    local crawler = { x = 100, y = 100, z = 12, yaw = 0 }
    local terrain = { surfaces = {
        { area = { 87, 104, 8, 8 }, height = 24, ramp = 2, grip = 1 },
        { area = { 105, 88, 8, 8 }, height = 24, ramp = 2, grip = 1 },
    } }
    local angles, links, hubs = {}, {}, 0
    local surface = {
        fill = function(_, _, _, _, color) if color == 0xffd78c then hubs = hubs+1 end end,
        tri = function() end,
        line = function(x, y, otherX, otherY, color)
            if color == 0xf4bc62 then angles[#angles+1] = y-otherY end
            if color == 0xc2dce4 then links[#links+1] = { x, y, otherX, otherY } end
        end,
    }
    Paint.crawler(surface, camera, nil, RC.surface, crawler)
    Paint.crawler(surface, camera, terrain, RC.surface, crawler)
    assert(#angles == 4 and #links == 8 and hubs == 8)
    assert((angles[3]-angles[1])*(angles[4]-angles[2]) < 0,
        "The front and rear axles must lean in opposite directions on diagonal rocks")
    for index = 1, 4 do
        local flat, flex = links[index], links[index+4]
        assert(flat[1] == flex[1] and flat[2] == flex[2] and flat[4] ~= flex[4],
            "Suspension links must keep their chassis pivot and follow their axle bracket")
    end
    print("PASS crawler rendering shows four brass hubs, four suspension links and independent axle articulation")
end

local missions = import("data.missions")
state.parkTalk, g.missions.cachedLead = 1, nil
assert(g:mission().lead and g:mission().text == "Meet Vega FPV at Red Tag")
g:trackMission(missions.job.trackIndex)
assert(g:mission() == missions.job.contact)
assert(not g.missions:follow(missions.mallTracks[1], missions.mallTracks[2]) and state.track == missions.job.trackIndex)
for index, branch in ipairs(missions.branches) do
    if branch.place == "parkPlayground" then assert(g.missions:setTrack(index)) end
end
assert(not g.missions:follow(missions.job.trackIndex, missions.mallTracks[1]) and
    g.missions:conversation().place == "parkPlayground")
print("PASS free-roam hints and preservation of an existing mission or conversation route")

do
    local files = {}
    local card = {
        read = function(name) return files[name] end,
        write = function(name, page) files[name] = page; return true end,
    }
    local visitor = Save.defaults(map)
    visitor.x, visitor.y = table.unpack(map.beerGoggles)
    visitor.story, visitor.whoop = 5, 1
    local bar = Game.new(map, Save.new(card, map), p, visitor)
    local meetup
    for _, index in ipairs(missions.conversationIndices) do
        if missions.branches[index].place == "beerGoggles" then meetup = index end
    end
    assert(meetup)
    assert(not bar.missions:mapConversation(7)) -- Patch Alley still needs Leftovers.
    visitor.story = 4
    assert(not bar.missions:mapConversation(meetup))
    visitor.story = 5
    app.g = bar
    app:open("play")
    app:open("map")
    app.mapZoom = 1
    shot("143-conversation-map")
    local meetupLabel
    for _, label in ipairs(app.mapCallouts) do
        if label.index == meetup then meetupLabel = label end
        assert(label.index ~= 7)
    end
    assert(meetupLabel, "Beer Goggles needs its own city-view conversation label")
    app:mapEvent({ tapX = meetupLabel.x+6, tapY = meetupLabel.y+5 }, 0)
    assert(visitor.track == meetup and not bar.waypoint)
    assert(bar:destination() == map.beerGoggles[1])
    app:mapEvent({ action = true }, 0)
    assert(app.screen == "mapPlaces")
    local foundMeetup = false
    for _, entry in ipairs(app.options) do
        if entry[1] == "Beer Goggles Meetup" then
            assert(entry[3]() == "TRACKING")
            foundMeetup = true
        end
    end
    assert(foundMeetup)
    app:open("play")
    local function signedShot(name, labels)
        local normalText, drawn = p.text, {}
        p.text = function(x, y, value, ink, size)
            drawn[value] = x >= 0 and x+p.measure(value, size) <= 480 and y >= 0 and y < 307
            normalText(x, y, value, ink, size)
        end
        shot(name)
        p.text = normalText
        for _, label in ipairs(labels) do assert(drawn[label], "Missing or clipped Beer Goggles sign: " .. label) end
    end
    assert(bar:primaryAction() == "beerEnter")
    signedShot("140-beer-goggles-exterior", { "BEER", "GOGGLES" })
    app:playEvent({ action = true })
    assert(bar.room == map.beerInterior and select(2, bar:destination()) == bar.room.meet[2])
    assert(Save.new(card, map).state.inside == 6)
    bar:launch()
    assert(not bar.drone.active)

    local function inside(point)
        bar.player.x, bar.player.y = table.unpack(point)
        bar.camera = Camera.new(bar.player.x, bar.player.y, bar.room)
        bar.notice = nil
    end
    local room = bar.room
    local jukeboxX, jukeboxY, jukeboxWidth, jukeboxDepth = table.unpack(room.jukebox)
    bar:trackMission(missions.job.trackIndex)
    assert(bar:destination() == bar.room.entry[1] and select(5, bar:destination()) == "mission")
    bar:trackMission(meetup)
    assert(bar:destination() == bar.room.meet[1] and select(5, bar:destination()) == "talk")
    local dx, dy = room.meet[1]-bar.player.x, room.meet[2]-bar.player.y
    local distance = "Goal " .. Units.distance(math.sqrt(dx*dx+dy*dy), visitor.units)
    assert(HUD.travelDistances(p, bar, bar:mission()) == distance)
    signedShot("151-beer-goggles-arrival", { "JUKEBOX", "FPV ARCADE", "Beer Goggles Meetup", distance })
    assert(bar.space:floor(jukeboxX+10, jukeboxY+10, 7) > 0, "The moved cabinet blocks walking")
    for _, approach in ipairs({
        { jukeboxX-30, jukeboxY+jukeboxDepth/2 },
        { jukeboxX+jukeboxWidth+30, jukeboxY+jukeboxDepth/2 },
        { jukeboxX+jukeboxWidth/2, jukeboxY-30 },
        { jukeboxX+jukeboxWidth/2, jukeboxY+jukeboxDepth+30 },
        { jukeboxX-23, jukeboxY-23 },
    }) do
        assert(bar.space:floor(approach[1], approach[2], 7) == 0, "Each jukebox approach must be walkable")
        inside(approach)
        assert(bar:primaryAction() == "beerJukebox", "The jukebox responds from every approach")
    end
    inside({ jukeboxX+jukeboxWidth/2, jukeboxY+jukeboxDepth+40 })
    assert(not bar:primaryAction(), "The jukebox only responds near the cabinet")
    inside({ room.entry[1], jukeboxY+jukeboxDepth/2 })
    assert(bar.space:floor(bar.player.x, bar.player.y, 7) == 0 and not bar:primaryAction(),
        "Keep the main aisle clear of the cabinet and its interaction")
    assert(bar.space:floor(room.pool[1]+20, room.pool[2]+20, 6) > 0)
    assert(bar.space:floor(room.arcade[1]+25, room.arcade[2]+35, 6) > 0)
    local cabinets = import("data.arcade")
    for i, cabinet in ipairs(cabinets) do
        local x, y = room.arcade[1]+32+(i-1)*room.cabinetPitch, room.arcade[2]+104
        inside({ x, y })
        local action, prompt, selected = bar:primaryAction()
        assert(action == "beerArcade" and selected == cabinet)
        assert(prompt == (cabinet.pack and "Play " .. cabinet.title or "Cabinet unavailable."))
        assert(bar.space:floor(x, y, 7) == 0, "Leave each cabinet approach clear")
    end
    signedShot("147-beer-goggles-arcade", { "FPV ARCADE", "ULTRA", "DOT", "FLAPPY", "DRONE", "BAD", "REFLEX" })
    inside({ room.pool[1]+room.pool[3]+46, room.pool[2]+35 })
    signedShot("148-beer-goggles-pool-jukebox", { "POOL TABLE", "JUKEBOX" })
    inside(bar.room.counter)
    assert(select(2, bar:primaryAction()) == "Meet Tess Tapline" and bar:characterCue() == "tess")
    signedShot("141-beer-goggles-interior", { "BEER GOGGLES", "CALIFORNIA IPA", "TAP LIST" })
    local introduced, cash = visitor.introduced, visitor.cash
    app:playEvent({ action = true })
    assert(bar.intro and bar.intro.portrait == "tess" and visitor.tessSeen == 0)
    assert(bar.intro.quote == "Buzzed sim flying is always legal.")
    shot("149-tess-tapline-intro")
    app:playEvent({ action = true })
    assert(not bar.intro and visitor.introduced == introduced and Save.new(card, map).state.tessSeen == 1)
    assert(bar.dialogue and bar.dialogue.optional and visitor.cash == cash)
    shot("150-tess-bar-dialogue")
    for _ = 1, #bar.dialogue.lines do app:playEvent({ action = true }) end
    assert(app.screen == "beerMenu" and #app.options == 5)
    for i = 1, 3 do assert(app.options[i][1]:find("IPA", 1, true) and app.options[i][3]():sub(1, 1) == "$") end
    shot("142-california-ipa-taps")
    app:menuEvent({ action = true }, 0)
    assert(visitor.cash == cash-14 and Save.new(card, map).state.cash == visitor.cash)
    visitor.cash = 2
    app:menuEvent({ action = true }, 0)
    assert(visitor.cash == 2 and app.notice == "Not enough cash.")
    visitor.cash = cash-14
    assert(app.options[4][1] == "Talk to Tess")
    app.options[4][2]()
    assert(app.screen == "play" and bar.dialogue and not bar.intro)
    app:playEvent({ back = true })
    assert(not bar.dialogue and visitor.cash == cash-14 and visitor.track == meetup)
    assert(select(2, bar:primaryAction()) == "Order an IPA from Tess")
    app:playEvent({ action = true })
    assert(app.screen == "beerMenu")
    app:menuEvent({ back = true }, 0)
    assert(app.screen == "play")

    inside(bar.room.regulars)
    assert(select(3, bar:primaryAction()) == "beerRegulars")
    app:playEvent({ action = true })
    assert(bar.dialogue and bar.dialogue.optional and bar.dialogue.lines[1][1] == "ipaRegular"
        and bar.dialogue.lines[1][2] == "Wait, you're really an FPV pilot? Are you seeing anyone?"
        and bar.dialogue.lines[2][2] == "My spotter. We fly Saturdays.")
    shot("146-beer-goggles-regulars")
    for _ = 1, #bar.dialogue.lines do bar:action() end
    assert(not bar.dialogue and visitor.track == meetup and visitor.beerTalk == 0)
    local discussion = import("data.encounters").discussions.beerRegulars
    local subsBefore, missionsBefore = visitor.subs, visitor.track
    local savedBefore = Save.encode(visitor, 1)
    for _, reply in ipairs(discussion.replies) do
        bar:action()
        assert(bar.dialogue and bar.dialogue.optional and bar.dialogue.lines == reply)
        for _ = 1, #reply do bar:action() end
    end
    bar:action()
    assert(bar.dialogue.lines == discussion.lines, "Bar banter repeats only after its full rotation")
    for _ = 1, #discussion.lines do bar:action() end
    assert(not bar.dialogue and visitor.cash == cash-14 and visitor.subs == subsBefore
        and visitor.beerTalk == 0 and visitor.track == missionsBefore and Save.encode(visitor, 1) == savedBefore,
        "Bar banter must never record progress or rewards")
    print("PASS repeating IPA regular banter rotates all variants without counting")

    inside(bar.room.meet)
    shot("144-beer-goggles-booth")
    bar:action()
    assert(bar.dialogue and bar.dialogue.optional)
    local sawFlick = false
    for _ = 1, #bar.dialogue.lines+3 do
        if not bar.dialogue then break end
        if bar.intro and bar.intro.portrait == "flick" then
            shot("145-flick-fpv-intro")
            sawFlick = true
        end
        bar:action()
    end
    assert(sawFlick, "Flick is introduced before speaking at the meetup")
    assert(not bar.dialogue and visitor.beerTalk == 1 and visitor.track == 0)
    local saved = Save.new(card, map)
    local resumed = Game.new(map, saved, p, saved.state)
    assert(resumed.room == map.beerInterior and resumed.state.beerTalk == 1)
    assert(not resumed.missions:mapConversation(meetup))
    assert(resumed.missions:setTrack(meetup))
    assert(select(2, resumed.missions:mapConversation(meetup)))
    inside(bar.room.entry)
    app:playEvent({ action = true })
    assert(not bar.inside and bar.player.x == map.beerGoggles[1])
end
print("PASS labeled conversation pins, Beer Goggles room, Tess's intro, IPA purchases, Flick intro and meetup save")

do
    local Progress = import("engine.content_progress")
    local spiderBit = import("data.content").people.spider.introBit
    local borrowedComplete = import("data.rc").borrowedComplete
    local files = {}
    local storage = {
        read = function(name) return files[name] end,
        write = function(name, page) files[name] = page; return true end,
    }
    local room, renderer = map.beerInterior, app.renderer
    local state = Save.defaults(map)
    local bar = Game.new(map, Save.new(storage, map), p, state)
    local function at(point)
        bar.player.x, bar.player.y = table.unpack(point)
        bar.camera = Camera.new(bar.player.x, bar.player.y, bar.room)
    end
    local function enter()
        at(map.beerGoggles)
        assert(bar:primaryAction() == "beerEnter")
        bar:action()
        assert(bar.room == room)
    end
    local function checkRegulars()
        for _, regular in ipairs({ { room.chuggy, "blunte", "beerChuggy" },
            { room.headroom, "headroom", "beerHeadroom" } }) do
            at(regular[1])
            assert(bar.space:floor(bar.player.x, bar.player.y, 7) == 0 and bar:characterCue() == regular[3])
            local present = 0
            for _, entry in ipairs(renderer:actors(bar)) do
                if entry.actor.id == regular[2] then present = present+1 end
            end
            assert(present == 1, "Each bar regular must be visible and reachable.")
        end
    end
    local function checkSpider(contact)
        local original, count = renderer.collect, 0
        renderer.collect = function(self, actor, ...)
            if actor.id == "spider" then
                count = count+1
                assert(actor.contact == contact, "Spider needs the location of his current role.")
            end
            return original(self, actor, ...)
        end
        -- Count collection before screen culling so two stations cannot hide a duplicate.
        renderer:actors(bar)
        renderer.collect = original
        assert(count == (contact and 1 or 0), "Keep at most one Spider in Beer Goggles.")
    end
    local function talk()
        for _ = 1, 10 do
            if not bar.dialogue then return end
            bar:action()
        end
        error("Bar regular conversation did not finish")
    end

    enter()
    checkRegulars()
    checkSpider(nil)
    at(room.regulars)
    assert(bar:characterCue() == "beerRegulars" and bar.space:floor(bar.player.x, bar.player.y, 7) == 0)
    local stoolCast = {}
    for _, entry in ipairs(renderer:actors(bar)) do
        local actor = entry.actor
        if actor.contact == "beerRegulars" then stoolCast[actor.id] = actor end
    end
    assert(stoolCast.ipaRegular.x == 270 and stoolCast.tapRegular.x == 303
        and stoolCast.ipaRegular.y == 226 and stoolCast.tapRegular.y == 226,
        "Both IPA regulars belong on the north bar stools.")
    at(room.counter)
    assert(bar:characterCue() == "tess", "Tess keeps her own direct approach and prompt.")
    at(room.headroom)
    bar:action()
    assert(bar.intro and bar.intro.portrait == "headroom" and bar.dialogue.optional)
    app.g = bar
    app:open("play")
    shot("173-infinity-fpv-intro")
    talk()
    assert(Progress.complete(Save.new(storage, map).state, "intro.headroom"))
    bar:action()
    assert(bar.dialogue and not bar.intro and state.story == 1)
    talk()
    at(room.chuggy)
    bar:action()
    assert(bar.dialogue and bar.dialogue.lines[1][1] == "blunte")
    shot("174-chuggy-at-beer-goggles")
    talk()
    at(room.entry)
    assert(bar:primaryAction() == "out")
    bar:action()
    assert(not bar.inside)

    state.introduced, state.story = state.introduced | spiderBit, 2
    enter()
    checkRegulars()
    checkSpider("beerGoggles")
    at(room.meet)
    assert(bar:primaryAction() ~= "encounter", "The cameo must leave the meetup gated.")
    state.story, state.mallWins = 5, 1
    checkSpider("foodPickup")
    at(room.food)
    assert(bar:primaryAction() == "foodPickup")
    at(room.loaners)
    assert(bar:primaryAction() ~= "borrowedGear")
    state.foodJob = 1
    checkSpider("beerGoggles")
    state.foodPaid, state.devTalk = 1, 1
    checkSpider("borrowedGear")
    assert(bar:primaryAction() == "borrowedGear")
    state.borrowedGear = borrowedComplete
    checkSpider("beerGoggles")
    assert(bar:primaryAction() ~= "borrowedGear")
    if import("data.arcade")[2].pack then
        at(room.arcadeRivals)
        checkSpider("arcadeRivals")
        assert(select(2, bar:primaryAction()) == "Talk to Bot and Spider")
    end
    checkRegulars()
end
print("PASS recurring Beer Goggles regulars, saved Infinity FPV intro and one Spider across mission roles")

do
    local IndoorActivity = import("world.indoor_activity")
    local visitor = Save.defaults(map)
    visitor.story, visitor.whoop, visitor.faaCase, visitor.density = 5, 1, 3, 0
    local tour = Game.new(map, Save.new(storage, map), p, visitor)
    local rooms = {
        { "shop", map.interior, 705, 454 },
        { "red-tag", map.mallInterior, 770, 823 },
        { "faa", map.faaInterior, 263, 196 },
        { "stormline", map.stormInterior, 649, 672 },
        { "archive", map.recordsInterior, 146, 406 },
        { "beer-goggles", map.beerInterior, 258, 371 },
        { "djx", map.djxInterior, 737, 327 },
        { "academy", map.academyInterior, 289, 211 },
    }
    local renderer = app.renderer
    for _, sample in ipairs(rooms) do
        local name, room, x, y = table.unpack(sample)
        tour:transition(true, room)
        assert(tour.space:floor(x, y, 7) == 0, "Indoor review camera should start in a walkable aisle")
        tour.player.x, tour.player.y = x, y
        tour.camera = Camera.new(x, y, room)
        tour.elapsed = 1.24
        renderer:world(tour)
        local activity = 0
        for _, entry in ipairs(renderer.visible) do
            local actor = entry.actor
            if actor.kind == "indoorActivity" or actor.indoors or actor.shopper then
                assert(not actor.contact and (actor.shopper or tour.space:floor(actor.x, actor.y, 5) == 0),
                    "Ambient actor must keep mission triggers and furniture clear at " .. name)
                activity = activity+1
            end
        end
        assert(activity > 0, "The visitor should see activity at " .. name)
        host.snapshot("indoor-activity-" .. name .. ".png")
    end

    tour:transition(true, map.beerInterior)
    local px, py = table.unpack(tour.room.pool)
    tour.camera = Camera.new(px+95, py+66, tour.room)
    local function ball(elapsed)
        local x, y
        IndoorActivity.drawFloor({ fill = function(u, v, _, _, ink)
            if ink == 0xffecc7 then x, y = u, v end
        end }, tour.camera, tour.room, elapsed)
        assert(x and y, "The cue ball should draw with no bitmap support")
        return x, y
    end
    assert(ball(1.2) < ball(2.1), "The first shot sends the cue ball across the felt")
    assert(math.abs(ball(5.99)-ball(6.00)) < 0.001, "The ball stays put as the players trade turns")
    assert(ball(6.9) > ball(8.1), "The second player shoots from the opposite side")

    tour:transition(true, map.faaInterior)
    tour.camera = Camera.new(263, 196, tour.room)
    tour.elapsed = 0.75
    renderer:world(tour)
    local squads = renderer.indoorActivity.rooms.faaHq
    local before = squads[1].x
    tour.elapsed = 2
    renderer:world(tour)
    assert(squads[1].x > before and tour.airspace.clerk.kind == "faaOfficer" and tour.airspace.clerk.intern)
    print("PASS live indoor activity, two-sided pool strokes, open paths and moving FAA uniforms")
end

do
    local Alert = import("ui.save_alert")
    local notice = "IN-GAME ENFORCEMENT NOTICE"
    local threat = "The FAA has been notified. Remain where you are. Prepare for arrest and imprisonment."
    local verified = "A verified backup is available."
    local failed = "Save verification failed."
    local first = "Enabling WiFi Access Point"
    local success = "FAA incident report uploaded successfully"
    local function recordAlert(backup, translations)
        local rows, priorY, priorRight, geometry = {}, 0, 0, 0
        local function shape() geometry = geometry+1 end
        local adapter = {
            prepareArt = function() return false end,
            bitmap = function() error("A pending native alert must render without bitmap reads") end,
            fill = shape, tri = shape, shade = shape, line = shape,
            tr = function(value) return translations[value] or value end,
            measure = p.measure,
            text = function(x, y, value, _, size)
                local right = x+p.measure(value, size)
                assert(x >= 0 and right <= 480, value)
                assert((y > priorY or y == priorY and x >= priorRight) and y+14 <= 320, value)
                rows[#rows+1], priorY, priorRight = value, y, right
            end,
        }
        Alert.render(adapter, backup, false, backup and 6 or 1)
        assert(geometry > 20, "A pending alert must still draw the FAA checkpoint artwork")
        return table.concat(rows, " ")
    end
    local fallback = recordAlert(false, {})
    for _, text in ipairs({ notice, "FAA INTERCEPT", threat, failed, first }) do
        assert(string.find(fallback, text, 1, true), text)
    end
    assert(not string.find(fallback, "Decline to comment", 1, true))
    local translations = {
        [notice] = "WARNHINWEIS DER SPIELINTERNEN FLUGAUFSICHT",
        ["FAA INTERCEPT"] = "KONTROLLE DURCH DIE FLUGAUFSICHT",
        [threat] = "Die FAA wurde benachrichtigt. Bleiben Sie an Ihrem Standort. Bereiten Sie sich auf eine Festnahme und eine anschließende Gefängnisstrafe vor.",
        [verified] = "Eine geprüfte Sicherungskopie ist verfügbar.",
        [success] = "Der vollständige FAA-Vorfallsbericht wurde erfolgreich hochgeladen und vom zentralen System bestätigt.",
    }
    local recovered = recordAlert(true, translations)
    for _, text in pairs(translations) do assert(string.find(recovered, text, 1, true), text) end

    app.g = nil
    app.slots[1].integrityIssue = true
    app.slots[1].integrityLocked = true
    app.slots[1].state = nil
    app:open("title")
    app:openSlots(false)
    assert(app.screen == "saveAlert" and not app.saveAlertBackup)
    assert(p.bitmap(Alert.asset, 0, 0, 100), "The desktop package must include the FAA intercept illustration")
    shot("162-faa-save-intercept")
    app:menuEvent({ action = true })
    assert(app.screen == "saveAlert")
    app:menuEvent({ back = true })
    assert(app.screen == "saveAlert")
    app.saveAlertShownAt = p.now()-12.1
    app:menuEvent({ back = true })
    assert(app.screen == "slots")
    app.options[1][2]()
    assert(app.screen == "slots" and app.notice == "Save could not be verified. Choose another slot.")
    print("PASS the FAA alert has no exit prompt and requires Back after all six messages")
end
