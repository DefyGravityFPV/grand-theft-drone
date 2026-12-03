local cfg = require("config")
local beer = require("data.beer")
local Clock = require("engine.clock")
local Input = require("engine.input")
local Save = require("engine.save")
local Preferences = require("engine.preferences")
local Game = require("gameplay.game")
local Arcade = require("gameplay.arcade")
local Loadout = require("gameplay.loadout")
local Renderer = require("engine.renderer")
local HUD = require("ui.hud")
local Intro = require("ui.intro")
local Venue = require("ui.venue")
local Venues = require("data.venues")
local ControlCard = require("ui.control_card")
local Shortcuts = require("ui.menu_shortcuts")
local SaveAlert = require("ui.save_alert")
local Screens = require("ui.screens")
local CareerBoard = require("ui.career")
local Benchmarks = require("ui.benchmarks")
local content = require("data.content")
local missions = require("data.missions")
local MissionHistory = require("gameplay.mission_history")
local rc = require("data.rc")
local mathx = require("engine.mathx")
local Entrances = require("world.entrances")
local Locale = require("engine.locale")
local Progress = require("engine.content_progress")
local campaign = require("data.campaign")
local expansion = require("data.expansion")
local mall = require("data.mall")
local Terminal = require("ui.terminal")
local Exam = require("ui.part107")
local Solder = require("ui.solder")
local Charger = require("ui.charger")
local App = {}
App.__index = App
local splashSeconds = 4
local nativeThemeLeadTime = 0.15
local parkedHoldDelay = 10
local parkedArtRecoverySeconds = 6
local campaignCompleteKey = "screen.campaign-complete"
local openingSeconds = 3
local openingFile, openingMarker = "gtd-opening.seen", "GTD OPENING 1\n"

local function noop() end
local function onOff(value) return value == 1 and "ON" or "OFF" end
local function toggle(state, key) state[key] = 1-state[key] end
local settingsPages = { language = true, controls = true, diagnostics = true }
local diagnosticPages = { imageStatus = true, benchmarks = true, deviceCalibration = true }
local calibrationFile = "GTD-calibration.txt"
local controlBits = { drone = 1, car = 2, cine = 4, mavix = 8, plane = 16 }
local minigameScreens = { terminal = true, partExam = true, solder = true, charger = true, arcade = true }
local shortcutMenus = { pause = true, missions = true, garage = true, map = true }
local shortcutFamilies = { map = "map", mapPlaces = "map", missions = "missions", garage = "backpack", drone = "backpack" }
local function momentaryMapPressed(raw)
    return raw.map and not raw.mapHeld
end

local function menuDpad(raw)
    if raw.device == "gamepad" or raw.device == "usb" then return raw.dpadX or 0, raw.dpadY or 0 end
    return 0, 0
end

local function menuAxes(raw)
    local padX, padY = menuDpad(raw)
    if padX ~= 0 or padY ~= 0 then return padX, padY, padX, padY end
    return raw.menuX or raw.x or 0, raw.menuY or raw.y or 0, padX, padY
end

local function desktopMenuAxes(raw)
    if raw.menuX ~= nil or raw.menuY ~= nil then return true end
    local padX, padY = menuDpad(raw)
    return padX ~= 0 or padY ~= 0
end

function App.new(p, map)
    local self = setmetatable({
        p = p, map = map, save = Save.new(p, map), clock = Clock.new(), renderer = Renderer.new(p, map),
        controls = {}, raw = { x = 0, y = 0, z = 0, yaw = 0 }, input = {},
        inputSettings = {}, safety = p.safe(), lastChange = 0, lastRender = -1, last = p.now(),
        stats = { frames = 0, duration = 0, fps = 0, interval = 0, cost = 0,
            peak = 0, heap = 0, draws = 0, entities = 0, buildings = 0 },
        debug = false, benchmark = Benchmarks.scenes[1], benchIndex = 1,
        mapZoom = 1, saveIndex = 1,
    }, App)
    self.slots = { self.save, Save.new(p, map, 2), Save.new(p, map, 3) }
    self.preferences = Preferences.new(p, self.slots)
    for _, slot in ipairs(self.slots) do slot.preferences = self.preferences end
    self.bootState = Preferences.apply(self.save.state or Save.defaults(map), self.preferences.values)
    self.waypoints = {
        { "Bot's alley", map.dumpster }, { "JB's FPV Shop", map.shop },
        { "Mojo Lofts", map.chase }, { "Print Shop", map.usb },
        { map.commonGround.name, map.commonGround.waypoint },
        { "Reddit Park /r/fpv", map.redditPark }, { "/r/fpv Playground", map.parkPlayground },
        { "Park practice field", map.parkFlightPad },
        { "Blue Beast Flight Line", map.voltBison }, { "Patch Alley", map.devAlley },
        { missions.places.megaMall, map.megaMall }, { "JB's house", map.jbHouse },
        { "Meadow Park", map.meadowArena }, { missions.places.followPad, map.followPad, "followPad" },
        { "Floodway Harbor", map.floodwayHarbor },
        { "FAA headquarters", map.faaHq }, { "DJX Headquarters", map.djxHq }, { "Skynet Arena", map.outerArena },
        { "East Ridge Skate Plaza", map.skatePark }, { "East Ridge Terrace", map.cameraPlaza },
        { missions.places.mavixBroker, map.mavixBroker },
        { missions.places.djxDemoBlock, map.djxDemoBlock },
        { "County ranger kiosk", map.rangerPost },
        { "Bash & Break RC Track", map.rcCar }, { "Crosswind Field", map.rcPlane },
        { "Slatewash freestyle", map.freestyleTrail }, { "Switchyard", map.rcSprint },
        { "Copper Canyon", map.rcCrawler }, { "Suncrest Field", map.rcRidgePlane },
        { missions.places.rcBreakwater, map.rcBreakwater },
        { "South Creek Bridge", map.southBridge },
    }
    for _, key in ipairs({ "dollarStore", "pastaSupply", "lipoPlus", "cncBros", "heatShrink", "benchPawn",
        "importExport", "beerGoggles", "gotFpv", "trackDay", "rotorRuckus" }) do
        self.waypoints[#self.waypoints+1] = { missions.places[key], map[key] }
    end
    for _, key in ipairs({ "recordsDoor", "stormPad", "calderPad", "manifestPier", "stormLab", "faaStaging", "faaCorner" }) do
        self.waypoints[#self.waypoints+1] = { missions.places[key], map[key], key }
    end
    for _, place in ipairs(campaign.places) do self.waypoints[#self.waypoints+1] = { place[2], map[place[1]], place[1] } end
    self.waypoints[#self.waypoints+1] = { "Clear waypoint" }
    self:labels()
    if p.native and p.supported == false then
        self:open("blocked")
    elseif (not p.native or self.safety == "off") and p.read(openingFile) ~= openingMarker then
        self:startOpening("splash")
    else
        self:open("splash")
    end
    return self
end

function App:state()
    return self.g and self.g.state or self.bootState
end

function App:openingAudioActive()
    return self.p.native and (self.openingCuePhase ~= nil
        or self.openingCueUntil and self.p.now() < self.openingCueUntil)
end

function App:labels()
    local state = self:state()
    self.p.labels(self.controls, state, self.raw)
    if self.p.language ~= state.language then
        self.p.language, self.p.tr = state.language, Locale.translator(state.language, self.p)
        if self.p.setLanguage then self.p.setLanguage(state.language) end
    end
    local s = self.inputSettings
    s.neutral, s.dead, s.invertZ = state.neutral/100, state.dead/100, state.invertZ == 1
end

function App:controlMode()
    if self.screen ~= "play" then return end
    local g = self.g
    local _, focus = g:focus()
    local mode
    if focus == "drone" then
        local id = g.drone.spec and g.drone.spec.id
        mode = (id == "cine" or id == "mavix") and id or "drone"
    elseif focus == "rcCar" or focus == "rcCrawler" then
        mode = "car"
    elseif focus == "rcPlane" then
        mode = "plane"
    end
    if mode and (g.state.controlCardsSeen & controlBits[mode]) == 0 then return mode end
end

function App:shortcutLesson()
    local g = self.g
    if self.screen ~= "play" or not g or g.state.shortcutPending == 0 or g.vehicleCard or g.pilotIntro
        or g.intro or g.dialogue or g.venueCard or g.jbDemo.reveal or g.jbDemo.burst
        or g.bikeTrialRemaining or g.state.faaCard == 1 or g:resultPending()
        or g.mounted or g.drone.active or g.rc:focus() then return end
    return Shortcuts.next(g.state.shortcutPending)
end

function App:openShortcut(lesson, raw, tutorial)
    if self.screen == lesson.screen then
        if not raw[lesson.held] then self:open(self.backTo) end
        return
    end
    self:open(lesson.screen)
    if tutorial then
        self.tutorialShortcut = lesson.key
        self.switchShortcutBack = self.backTo
    end
    if raw[lesson.held] and (tutorial or raw[lesson.key]) then
        self.switchShortcut, self.switchShortcutBack = lesson.key, self.backTo
    end
end

function App:menuShortcut(raw)
    local screen = self.screen
    if not shortcutMenus[screen] or self.g.drone.active or self.g.rc:focus() then return false end
    for _, lesson in ipairs(Shortcuts.ordered) do
        if raw[lesson.key] and (lesson.key ~= "map" or screen ~= "map") then
            self:openShortcut(lesson, raw)
            return true
        end
    end
    return false
end

function App:checkpoint()
    local success
    if self.g then success = self.g:checkpoint()
    else success = self.save:write(self.bootState) end
    if not success then
        self.notice = self.save.newer and "SAVE FROM A NEWER BUILD" or "SAVE WRITE FAILED"
        if self.g then self.g:note(self.notice) end
    end
    return success
end

function App:savePreferences(state)
    local saved = self.preferences:save(state)
    if not saved then
        Preferences.apply(state, self.preferences.values)
        self.notice = "SAVE WRITE FAILED"
    end
    self:labels()
    return saved
end

function App:cycleMap()
    self.mapZoom = self.mapZoom % #Screens.mapZoomLabels + 1
end

function App:mapWindow()
    return HUD.mapWindow(self.g, true, self.mapZoom, self.mapCenter)
end

function App:followMapConversation(index)
    local g = self.g
    if not g.missions:mapConversation(index) or not g.missions:setTrack(index) then return false end
    g:setWaypoint()
    self:checkpoint()
    return true
end

function App:start(fresh)
    if self.g and self.g.drone.active then self.g:finishFlight() end
    local state = fresh and Save.defaults(self.map) or self.bootState
    Preferences.apply(state, self.preferences.values)
    self.bootState, self.lastAutosave = state, nil
    if not fresh and self.p.beginRoomTransition then self.p.beginRoomTransition()
    elseif self.p.prepareArt then self.p.prepareArt(nil) end
    self.g = Game.new(self.map, self.save, self.p, state)
    self.g.bus:on("openingStage", function(stage)
        local lesson = Shortcuts.stage[stage]
        if lesson and state.shortcutLessons & lesson.bit == 0 then
            state.shortcutPending = state.shortcutPending | lesson.bit
        end
    end)
    if state.story == 1 and state.pilotIntroSeen == 0 then self.g.pilotIntro = content.pilotIntro end
    self:labels()
    self:open("play")
    if self.g.mounted and self.g:showVehicle("ebike") then return end
    self:checkpoint()
end

function App:showSaveAlert(destination)
    if self.saveAlertSeen then return false end
    for _, save in ipairs(self.slots) do
        if save.integrityIssue and not save:recoveryAcknowledged() then
            self.saveAlertSeen, self.saveAlertBackup = true, save.state ~= nil
            self.saveAlertSlot = save
            self.saveAlertDestination = destination
            if self:state().sound == 1 then self.p.play("faaRadio") end
            self:open("saveAlert")
            return true
        end
    end
    return false
end

function App:openSlots(fresh)
    self.newSlot = fresh
    if not self:showSaveAlert("slots") then self:open("slots") end
end

function App:loadSlot(index, fresh)
    local save = self.slots[index]
    self.save, self.saveIndex = save, index
    self.bootState = save.state or self.bootState
    self:start(fresh or not save.state)
end

function App:mainMenu()
    self.g:finishFlight()
    if not self:checkpoint() then return end
    self.bootState, self.g, self.backTo = self.g.state, nil, "title"
    self:open("title")
end

function App:selectMissionBranch(index)
    if not index or index == 0 then return end
    for i, option in ipairs(self.options) do
        if option.branchIndex == index then self.selected = i; return end
    end
end

function App:open(screen, missionGroup)
    local previous = self.screen
    if previous == "arcade" then self:leaveArcade(screen == "play") end
    if previous == "deviceCalibration" and self.calibration then
        self.calibration:stop()
        self.calibration = nil
    end
    self.backTo = self.screen == "play" and "play" or self.screen == "pause" and "pause" or
        self.screen == "title" and "title" or self.backTo or "title"
    if CareerBoard.headings[screen] then self.backTo = screen == "career" and "pause" or "career" end
    if screen == "trackBoard" then self.backTo = "trackBoards" end
    if screen == "thunderdomeRound" then self.backTo = "thunderdome" end
    if screen == "slots" then self.backTo = "title" end
    if screen == "confirm" then self.backTo = "slots" end
    if screen == "drone" then
        if previous == "garage" then self.droneBack = self.backTo end
        self.backTo = "garage"
    elseif screen == "garage" and previous == "drone" then
        self.backTo = self.droneBack
    end
    if previous == "jbShop" and (screen == "droneShop" or screen == "workOrders") then
        self.backTo = "jbShop"
    elseif screen == "jbShop" then self.backTo = "play" end
    if screen == "map" then
        self.mapCallouts = nil
        if self.g then self.g:updateRoute() end
        if previous == "mapPlaces" then self.backTo = self.mapBack
        else
            self.mapBack, self.mapCenter = self.backTo, nil
            self.mapPanReady, self.mapYawReady = false, false
            if not self.p.native then
                local padX, padY = menuDpad(self.raw)
                self.mapPanReady = padX == 0 and padY == 0
                    and math.max(math.abs(self.raw.x or 0), math.abs(self.raw.y or 0)) < 0.30
                self.mapYawReady = math.abs(self.raw.yaw or 0) < 0.30
            end
        end
    elseif screen == "mapPlaces" then
        self.backTo = "map"
    end
    if settingsPages[screen] and previous == "settings" then
        self.settingsBack, self.backTo = self.backTo, "settings"
    elseif settingsPages[previous] and screen == "settings" and self.backTo == "settings" then
        self.backTo = self.settingsBack
    end
    if diagnosticPages[screen] and previous == "diagnostics" then
        self.diagnosticsBack, self.backTo = self.backTo, "diagnostics"
    elseif diagnosticPages[previous] and screen == "diagnostics" then
        self.backTo = self.diagnosticsBack
    end
    if screen == "missions" then
        local tracked = missions.branches[self.g.state.track]
        self.missionGroup = missionGroup or (tracked and not tracked.main and not tracked.conversation and "side" or "main")
    end
    if shortcutFamilies[screen] ~= self.switchShortcut then self.switchShortcut = nil end
    if shortcutFamilies[screen] ~= self.tutorialShortcut then self.tutorialShortcut = nil end
    self.screen, self.selected, self.notice, self.controlPreview = screen, 1, nil, nil
    if screen == "deviceCalibration" then
        self.p.releaseArt()
        self.calibration = require("engine.device_calibration").new({ freeMemory = self.p.freeMemory })
        self.calibrationStored = nil
    end
    if screen == "splash" then self.splashShownAt, self.openingCuePhase, self.openingCueUntil = nil, nil, nil end
    if screen == "saveAlert" then self.saveAlertShownAt, self.saveAlertRecovery = nil, nil end
    if screen == "campaignComplete" then self.campaignShown = false end
    if screen ~= "missions" or previous ~= "missions" then self:resetMenuNavigation(self.raw) end
    self.options = self:optionsFor(screen)
    self.terminal = screen == "terminal" and Terminal.new(self.g.random, self.raw) or nil
    self.exam = nil
    if screen == "partExam" then
        local state = self.g.state
        if state.examSeed == 0 then
            local clock = math.floor(self.p.now()*100)%100000000
            state.examSeed = (self.g.random(100000000)+clock+state.playDeciseconds)%100000000+1
            self.g:checkpoint()
        end
        self.exam = Exam.new(self.raw, state.examSeed, state.examAnswers)
    end
    self.solder = screen == "solder" and Solder.new(self.g.random, self.g.state.benchJobs,
        self.g:workOrderRandom(missions.bench)) or nil
    self.charger = screen == "charger" and Charger.new(self.g.state.chargeJobs,
        self.g:workOrderRandom(missions.charge)) or nil
    if #self.options > 0 and screen ~= "title" and screen ~= "pause" and screen ~= "confirm" and screen ~= "slots" then
        self.options[#self.options+1] = { "Back", function() self:open(self.backTo) end }
    end
    if screen == "slots" then self.selected = self.saveIndex end
    if screen == "garage" and previous == "drone" then
        for i, option in ipairs(self.options) do
            if option.droneIndex == self.droneIndex then self.selected = i; break end
        end
    end
    if previous == "trackBoard" and screen == "trackBoards" or previous == "thunderdomeRound" and screen == "thunderdome" then
        for i, option in ipairs(self.options) do
            if option.recordKey and option.recordKey == self.recordTrack or option.match and option.match == self.domeMatch then
                self.selected = i
                break
            end
        end
    end
    if screen == "workOrders" and (previous == "charger" or previous ~= "solder"
        and self.g.state.track == missions.chargeIndex) then
        self.selected = 2
    end
    local lesson = Shortcuts.byScreen[screen]
    if lesson then
        local state = self.g.state
        if state.shortcutPending & lesson.bit ~= 0 then
            state.shortcutPending = state.shortcutPending & ~lesson.bit
            state.shortcutLessons = state.shortcutLessons | lesson.bit
            self:checkpoint()
        end
    end
    if screen == "conversations" or screen == "missions" and self.missionGroup ~= "history" then
        local tracked = self.g.state.track
        if screen == "missions" and self.missionGroup == "main" then
            local branch = missions.branches[tracked]
            if not branch or not branch.main then tracked = self.g.missions:nextMain() end
        end
        self:selectMissionBranch(tracked)
    end
    if screen == "title" and self.save.newer then self.notice = "SAVE FROM A NEWER BUILD" end
end

function App:startOpening(destination)
    self.openingDestination = destination
    self.openingScene, self.openingShownAt = 1, nil
    self.openingCoverReady, self.startupRetained = nil, nil
    if destination == "about" and self.p.stopAudio then self.p.stopAudio() end
    self:open("opening")
end

function App:openingEvent(raw)
    local skip = raw.action or raw.back or raw.pause or raw.tapX
    if not skip and (not self.openingShownAt or self.p.now()-self.openingShownAt < openingSeconds) then return end
    if not skip and Intro.openingScenes[self.openingScene+1] then
        if self.p.native and self.p.prepareArt then return end
        self.openingScene = self.openingScene+1
        self.openingShownAt = nil
        return
    end
    local destination = self.openingDestination
    if not skip and destination == "splash" and self.p.native and self.p.prepareArt
        and not self.openingCoverReady then return end
    if destination == "splash" then
        -- Only completing or deliberately dismissing the first viewing records it.
        self.openingMarkPending = not self:storeOpeningSeen()
    end
    self:open(destination)
end

function App:storeOpeningSeen()
    local p = self.p
    local ok, stored = pcall(function()
        return p.write(openingFile, openingMarker) and p.read(openingFile) == openingMarker
    end)
    return ok and stored
end

function App:close()
    self:clearDialogueFrame()
    if self.calibration then self.calibration:stop() end
    if self.g and not self.quit then
        if self.arcade then self:leaveArcade(true) end
        self.g:finishFlight()
        return self:checkpoint()
    end
    return true
end

function App:beginArcade(cabinet)
    local g, p = self.g, self.p
    if not cabinet.pack then g:note("Cabinet unavailable."); return end
    self.resumeWorldAfterCard = true
    self.arcadeSerial = (self.arcadeSerial or 0)+1
    local session = Arcade.open(g, cabinet, self.arcadeSerial)
    if not session then g:note("Cabinet unavailable."); return end
    if p.stopArcadeAudio then p.stopArcadeAudio() end
    g.jukeboxReadyAt = nil
    if cabinet.direct then
        if p.native and session.reflex then session:queueReflexStart()
        else session:start() end
        if session.phase == "fault" then g:note("Cabinet unavailable."); return end
    end
    g.player.vx, g.player.vy = 0, 0
    self.clock.debt, self.arcade = 0, session
    self:open("arcade")
end

function App:leaveArcade(bank)
    local session = self.arcade
    if bank then
        self.arcade:bank(true)
        if self.arcade.unsaved then self.g:note("SAVE WRITE FAILED")
        elseif self.arcade.crewEarned then self.g:note("Vanny's crew is in.")
        elseif self.arcade.markEarned then self.g:note("Crew mark earned.") end
    end
    self.arcade = nil
    if self.p.native and session.reflex then
        session:releaseChapter(true)
        return
    end
    if self.p.stopArcadeAudio then self.p.stopArcadeAudio() end
    if self.p.releaseArt then self.p.releaseArt() end
    if self.p.releaseArcadeMedia then self.p.releaseArcadeMedia() end
end

function App:optionsFor(screen)
    local g, state = self.g, self:state()
    local function open(name) return function() self:open(name) end end
    local function setting(name, key, change, label, detail)
        return { name, function()
            if change then change() else toggle(state, key) end
            self:savePreferences(state)
        end, label or function() return onOff(state[key]) end, detail }
    end
    local function navOptions(items)
        local choices = {}
        for i, item in ipairs(items) do choices[i] = { item[1], open(item[2]) } end
        return choices
    end
    if screen == "title" then
        local hasSave = false
        for _, save in ipairs(self.slots) do if save.state then hasSave = true; break end end
        return { { hasSave and "Continue game" or "Start game", function() self:openSlots(false) end },
            { "New game", function() self:openSlots(true) end }, { "Controls", open("controls") },
            { "Settings", open("settings") }, { "About", open("about") },
            { "Exit", function() self.quit = true end } }
    elseif screen == "slots" then
        local choices = {}
        for i, save in ipairs(self.slots) do
            choices[i] = { string.format(self.p.tr("Slot %d"), i), function()
                if save.newer then self.notice = "SAVE FROM A NEWER BUILD"; return end
                if save.integrityLocked then self.notice = "Save could not be verified. Choose another slot."; return end
                if self.newSlot and save.state then self.pendingSlot = i; self:open("confirm"); return end
                self:loadSlot(i, self.newSlot)
            end, function()
                return save.newer and "SAVE FROM A NEWER BUILD" or save.integrityLocked and "Verification failed" or save.state and
                    string.format(self.p.tr("$%d    %d SUBS"), save.state.cash, save.state.subs) or "Empty slot"
            end, slot = save }
        end
        return choices
    elseif screen == "pause" then
        local choices = navOptions({ { "Continue", "play" }, { "Map", "map" },
            { "Missions", "missions" }, { "Conversations", "conversations" },
            { "Drone backpack", "garage" }, { "Pilot career", "career" },
            { "About", "about" }, { "Settings", "settings" } })
        if g:photoMode() then
            choices[4] = { "Return + land", function() g:returnDrone(true); self:open("play") end }
        end
        choices[#choices+1] = { "Main menu", function() self:mainMenu() end }
        choices[#choices+1] = { "Exit", function()
            if not self:close() then return end
            self.p.exit()
            self.quit = true
        end }
        return choices
    elseif CareerBoard.headings[screen] then
        return CareerBoard.options(self, screen)
    elseif screen == "confirm" then
        return { { "Keep current game", open("slots") }, { "Start over", function() self:loadSlot(self.pendingSlot, true) end } }
    elseif screen == "beerMenu" then
        local choices = {}
        for i, drink in ipairs(beer) do
            choices[i] = { drink.name, function()
                local cash = state.cash
                if cash < drink.price then self.notice = "Not enough cash."; return end
                state.cash = cash-drink.price
                if not self:checkpoint() then state.cash = cash; return end
                self.notice = "IPA purchased."
                g:sound("select")
            end, function() return "$" .. drink.price end, function() return drink.pitch end }
        end
        choices[#choices+1] = { "Talk to Tess", function()
            self:open("play")
            g:talkToBartender()
        end }
        return choices
    elseif screen == "settings" then
        local choices = { { "Language", open("language"), function() return Locale.names[state.language+1] end },
            setting("Units", "units", nil, function() return state.units == 1 and "Imperial (ft)" or "Metric (m)" end),
            setting("Sound effects", "sound"), setting("Music", "music"),
            setting("Haptics", "haptic"), setting("Visual effects", "fx"),
            setting("Wide camera", "wide", nil, nil, function() return "Pulls back the gameplay camera. Map zoom is separate." end),
            setting("Long camera aim guide", "fov", nil, nil, function() return "Extends the on-screen guide during aimed shots." end),
            setting("Crowd density", "density", function() state.density = (state.density+1)%3 end,
                function() return ({ "OFF", "LOW", "FULL" })[state.density+1] end),
            setting("Graphics detail", "detail", function() state.detail = (state.detail+1)%3 end,
                function() return ({ "PLAIN", "TEXTURED", "FULL" })[state.detail+1] end),
        }
        choices[#choices+1] = { "Diagnostics", open("diagnostics") }
        if g then
            choices[#choices+1] = { "Controls", open("controls") }
            choices[#choices+1] = { "Save & exit", function()
                if not self:close() then return end
                self.p.exit()
                self.quit = true
            end }
        end
        return choices
    elseif screen == "about" then
        return { { "Replay opening", function() self:startOpening("about") end } }
    elseif screen == "diagnostics" then
        local p = self.p
        local choices = {}
        if p.openSupportFolder then choices[1] = { "Open support folder", p.openSupportFolder } end
        choices[#choices+1] = { "Test storage and feedback", function()
            local probe = "Grand Theft Drone I/O test\n"
            local stored = p.write("diagnostic.txt", probe) and p.read("diagnostic.txt") == probe
            self.notice = stored and "Storage passed. Check for the sound and vibration." or "Storage write or read failed."
            p.play("publish")
            p.haptic("publish")
        end }
        if p.artReport then choices[#choices+1] = { "Image Status", open("imageStatus") } end
        choices[#choices+1] = { "Performance benchmark", open("benchmarks") }
        if p.deviceCalibration and not g then
            choices[#choices+1] = { "Measure radio performance", open("deviceCalibration") }
        end
        return choices
    elseif screen == "language" then
        local choices = {}
        for i, name in ipairs(Locale.names) do
            local language = i-1
            choices[i] = { name, function()
                state.language = language
                if self:savePreferences(state) then self:open("settings") end
            end }
        end
        return choices
    elseif screen == "controls" then
        local function remap(key, other, third)
            state[key] = self.p.nextSwitchMapping(state[key], state[other], state[third])
        end
        local choices = {
            { "Drone controls", function() self.controlPreview = "drone" end },
            { "RC car controls", function() self.controlPreview = "car" end },
            { "Fixed-wing controls", function() self.controlPreview = "plane" end },
            { "Cinewhoop controls", function() self.controlPreview = "cine" end },
            { "Mavix controls", function() self.controlPreview = "mavix" end },
            { "Walking and flight", function() self.notice = self.p.axisHelp end,
                function() return self.p.axisLabels end },
            { "Camera aiming", function()
                    self.notice = self.controls.device == "keyboard"
                        and "Left and Right arrows aim the camera. Hold Shift for finer aim. Q/Z also works."
                        or "Aim the camera during filming and freestyle flights."
                end,
                function() return self.controls.cameraAim or "LEFT YAW" end },
            setting("Bike throttle neutral", "neutral", function()
                if self.controls.device == "gamepad" then self.notice = self.p.padHelp; return end
                state.neutral = math.floor(mathx.clamp(self.raw.z, -0.85, 0.85)*100+0.5)
                self.notice = "Bike throttle neutral captured."
            end, function() return self.controls.device == "gamepad" and "USB / EdgeTX" or state.neutral .. "%" end),
            setting("Stick dead zone", "dead", function()
                state.dead = state.dead >= 28 and 8 or state.dead+4
            end, function() return state.dead .. "%" end),
        }
        if self.p.native or self.raw.radioModel == "tx15" then
            table.insert(choices, 1, { "Radio quick guide", function() self.controlPreview = "radio" end })
        end
        if self.p.native then
            choices[#choices+1] = setting("Primary action", "mapping",
                function() remap("mapping", "launchMapping", "mapMapping") end, function() return self.controls.action end,
                function() return "Hold OK or the spring switch to pause or go back." end)
            choices[#choices+1] = setting("Launch / auto return", "launchMapping",
                function() remap("launchMapping", "mapping", "mapMapping") end,
                function()
                    return self.controls.launchFlight == self.controls.returnFlight and self.controls.launchFlight
                        or self.controls.launchFlight .. " / " .. self.controls.returnFlight
                end)
            choices[#choices+1] = setting("Full map", "mapMapping",
                function() remap("mapMapping", "mapping", "launchMapping") end,
                function() return self.controls.map or "Pause menu" end,
                function()
                    if not self.controls.map then return "Open Map from Pause." end
                    return self.controls.momentaryMap and "Press to open or close the map."
                        or "Switch down to open the map. Switch up to close it."
                end)
            self.notice = "Right stick flies. The left throttle can drive the e-bike after passing neutral."
        else
            choices[#choices+1] = { "Action / launch / map", function()
                    self.notice = string.format(self.p.tr("%s returns and lands."), self.controls.returnFlight)
                end,
                function() return self.controls.action .. " / " .. self.controls.launchFlight .. " / " .. self.controls.map end }
            choices[#choices+1] = { "Gamepad", function() self.notice = self.p.padHelp end,
                function() return "RT / LT / View" end }
        end
        for _, lesson in ipairs(Shortcuts.ordered) do
            choices[#choices+1] = { lesson.title, function() self.controlPreview = lesson end,
                function() return Shortcuts.binding(self.controls, lesson) or "Pause menu" end }
        end
        return choices
    elseif screen == "missions" or screen == "conversations" then
        local choices = {}
        local talks = screen == "conversations"
        local history = not talks and self.missionGroup == "history"
        local active, blocked
        if not talks and not history then active, blocked = {}, {} end
        local listed = {}
        local nextMain = not talks and g.missions:nextMain()
        local function addChapter(chapter, complete)
            local group = complete and choices or active
            group[#group+1] = { complete and chapter.revealTitle or chapter.title, noop,
                function() return complete and "COMPLETE" or "ACTIVE" end,
                function() return chapter.description end, readOnly = true, archived = complete }
        end
        local function detailFor(branch, index, archived)
            local objective, status, requirement = g.missions:branch(index)
            if talks then return requirement or objective and objective.text end
            local job = branch.expansion
            local spec = branch.job or job or branch.rc or (branch.wins and mall.courses[branch.wins+1]) or branch
            local tr = self.p.tr
            local description = spec.description or branch.description or (objective and objective.text) or branch.text
            local details = description and tr(description) or ""
            if archived then return details end
            local terms
            if requirement then
                terms = tr(requirement)
                if spec.cashGoal and requirement == spec.cashText then
                    if spec == missions.records then
                        terms = string.format("$%d / $%d. %s.", state.cash, spec.cashGoal, terms)
                    else
                        terms = string.format(tr("%s. $%d / $%d. Try Bench Queue or Rush Delivery."), terms, state.cash, spec.cashGoal)
                    end
                elseif job and job.subGoal and requirement == job.subText then
                    terms = string.format(tr("%s. %d / %d subs."), terms, state.subs, job.subGoal)
                end
                local aircraft = spec.drone and content.drones[spec.drone]
                if aircraft and aircraft.price > 0 and state[aircraft.id] ~= 1 then
                    terms = terms .. " " .. string.format(tr("%s budget $%d / $%d."), tr(aircraft.name), state.cash, aircraft.price)
                end
            elseif branch.borrowed and (status == "AVAILABLE" or status == "ACTIVE") then
                terms = string.format(tr("Featured video: +%d subs."), rc.borrowedSubs)
            elseif spec == missions.courier then
                terms = tr("Repeatable delivery. $120 or $240 on time.")
            elseif spec.completions then
                return details
            elseif branch.rc and branch.rc.practiceCash then
                terms = tr("Paid practice. $75 per repeat finish.")
            elseif status == "AVAILABLE" or status == "ACTIVE" then
                local cash = spec.cash or spec.reward and spec.reward.cash
                if spec.featured and cash then terms = string.format(tr("$%d and a featured upload."), cash)
                elseif spec.featured then terms = tr("Featured upload.")
                elseif cash then terms = string.format(tr("First clear pays $%d."), cash) end
            end
            if details == "" then return terms end
            return terms and details .. " " .. terms or details
        end
        local function addBranch(index, archived)
            if listed[index] or not talks and not archived and index ~= state.track
                and not g.missions:known(index, nextMain) then return end
            local branch = missions.branches[index]
            local objective, status = g.missions:branch(index)
            local historyId = MissionHistory.idForBranch(index)
            if not talks and not archived and (status == "COMPLETE" or MissionHistory.completed(state, historyId)) then
                local paidReplay = branch.completions or branch.job and branch.job.repeatable
                    or branch.rc and branch.rc.practiceCash
                if not objective or index ~= state.track and status ~= "ACTIVE" and not paidReplay then return end
            end
            listed[index] = true
            local group = choices
            if active and not archived then
                if status == "LOCKED" or status == "WAITING" then group = blocked
                elseif status == "ACTIVE" or objective and index == state.track then group = active end
            end
            group[#group+1] = { branch.title, function()
                local objective, _, requirement = g.missions:branch(index)
                if not objective then self.notice = requirement; return end
                if state.track == index then state.track = 0 else g.missions:setTrack(index) end
                self.notice = nil
                g:setWaypoint()
                if self:checkpoint() and active then
                    self:open("missions", self.missionGroup)
                    self:selectMissionBranch(index)
                end
            end, function()
                local objective, status = g.missions:branch(index)
                if objective and state.track == index then return "TRACKING" end
                if archived then return history and objective and "REPLAY" or "COMPLETE" end
                if branch.best and state[branch.best] > 0 then
                    return string.format(self.p.tr("BEST %ds"), state[branch.best])
                end
                if branch.score and state[branch.score] > 0 then
                    return string.format(self.p.tr("BEST %d RAD"), state[branch.score])
                end
                return status == "ACTIVE" and "IN PROGRESS" or status
            end, function() return detailFor(branch, index, archived) end, branchIndex = index,
                archived = archived, readOnly = archived and not objective }
        end
        local function addCompleted(id)
            local item = MissionHistory.items[id]
            if item.chapter then addChapter(item.chapter, true)
            else addBranch(item.index, true) end
        end
        local function finishBoard()
            -- Preserve authored order within each status and keep recent clears separate.
            for _, option in ipairs(choices) do active[#active+1] = option end
            choices = active
            for _, option in ipairs(blocked) do choices[#choices+1] = option end
            for _, id in ipairs(MissionHistory.list(state, MissionHistory.recentLimit)) do
                if MissionHistory.items[id].group == self.missionGroup then addCompleted(id) end
            end
        end
        if history then
            for _, id in ipairs(MissionHistory.list(state)) do addCompleted(id) end
            if #choices == 0 then choices[1] = { "No completed missions yet", noop, readOnly = true } end
            return choices
        end
        if not talks and self.missionGroup == "main" then
            if state.story < 5 then
                local stage = state.story <= 2 and 1 or state.story
                addChapter(missions.story[stage], false)
            end
            if state.story >= 5 then addBranch(missions.parkIndex) end
            if state.story >= 5 and state.cine == 0 and state.freestyle == 0 then
                local cine, freestyle = content.drones[2], content.drones[3]
                choices[#choices+1] = { "Workshop budget", function()
                    if state.cash >= cine.price then
                        if g.room == self.map.interior then g:note("Visit JB to purchase a drone.")
                        else g:setWaypoint(self.map.shop, "JB's FPV Shop") end
                    else g:trackMission(missions.benchIndex) end
                    self:checkpoint()
                    self:open("play")
                end, function()
                    return string.format("$%d / $%d", state.cash, cine.price)
                end, function()
                    local filming = string.format(self.p.tr("$%d Cinewhoop for filming and paid follow shots."), cine.price)
                    local racing = string.format(self.p.tr("$%d Five-inch for racing and freestyle."), freestyle.price)
                    return filming .. " " .. racing .. " " .. self.p.tr("Earn cash at JB's repair bench or make deliveries.")
                end }
            end
            for _, index in ipairs(missions.mainPath) do
                addBranch(index)
                if index == missions.examIndex and state.faaCase == 3 and state.recordsJob == 0 then
                    for _, qualification in ipairs(missions.records.qualifications) do
                        local complete = qualification.complete(state)
                        choices[#choices+1] = { qualification.title, noop,
                            function() return complete and "COMPLETE" or "CHOOSE ONE" end,
                            function() return qualification.text end, readOnly = true }
                        if not complete then
                            for _, choice in ipairs(qualification.choices) do addBranch(choice) end
                        end
                    end
                    local missing = expansion.dockSubs-state.subs
                    if missing > 0 then
                        choices[#choices+1] = { "Earn subs", noop, function()
                            return string.format(self.p.tr("%d / %d SUBS"), state.subs, expansion.dockSubs)
                        end, function()
                            return string.format(self.p.tr("%d to go. Try Park Afterglow, Skate Plaza One-Take, or Creekside Postcard."), missing)
                                .. " " .. self.p.tr(CareerBoard.freeFlightTip)
                        end, readOnly = true }
                    end
                end
            end
            finishBoard()
            if #choices == 0 then choices[1] = { "No main story missions to track", noop, readOnly = true } end
            return choices
        end
        local rcListed
        for index, branch in ipairs(missions.branches) do
            if not talks and branch.rc then
                if not rcListed then
                    for _, job in ipairs(rc.progression) do addBranch(missions.rcIndex[job]) end
                    rcListed = true
                end
            elseif talks and branch.conversation or not talks and not branch.main and not branch.conversation then
                addBranch(index)
            end
        end
        if not talks then finishBoard() end
        return choices
    elseif screen == "loaners" then
        local choices = {}
        for i, trial in ipairs(rc.borrowedTrials) do
            choices[i] = { trial.title, function()
                if g.rc:chooseLoaner(g, i) then self:open("play")
                else self.notice = g.rc:loanerRequirement(i) end
            end, function()
                if state.borrowedGear == rc.borrowedSelected+i-1 then return "TRACKING" end
                return g.rc:loanerRequirement(i) and "LOCKED" or "AVAILABLE"
            end, function() return g.rc:loanerRequirement(i) or trial.detail end }
        end
        return choices
    elseif screen == "workOrders" then
        local tr = self.p.tr
        local locked = g.missions:workOrderRequirement() ~= nil
        local function pay(order)
            if locked then return "LOCKED" end
            if not g:workOrderClean(order) then return "$" .. order.cash .. "  " .. tr("BASE PAY") end
            return string.format(tr("$%d  +$%d CLEAN"), order.cash, order.perfect)
        end
        local function choose(activity)
            if not locked then self:open(activity) end
        end
        return {
            { missions.bench.title, function() choose("solder") end, function() return pay(missions.bench) end,
                function() return "Solder both ends, then test." end,
                readOnly = locked, sideColor = locked and cfg.colors.red or nil },
            { missions.charge.title, function() choose("charger") end, function() return pay(missions.charge) end,
                function() return "Set the requested rate for three packs on JB's Hola D6 Pro." end,
                readOnly = locked, sideColor = locked and cfg.colors.red or nil },
        }
    elseif screen == "jbShop" then
        return {
            { "Buy drones", open("droneShop") },
            { "View JB's work orders", open("workOrders") },
        }
    elseif screen == "droneShop" then
        local choices = {}
        for i, spec in ipairs(content.drones) do
            if spec.price > 0 and state[spec.id] ~= 1 then
                choices[#choices+1] = { spec.name, function()
                    local message = g:garage(i)
                    if state[spec.id] == 1 then
                        self:open("play")
                        g:note(message)
                    else self.notice = message end
                end, function() return "$" .. spec.price end, function() return spec.purpose end,
                    droneIndex = i }
            end
        end
        if #choices == 0 then choices[1] = { "All drones purchased", noop, readOnly = true } end
        return choices
    elseif screen == "garage" then
        local choices = {}
        for i, spec in ipairs(content.drones) do
            if state[spec.id] == 1 then
                choices[#choices+1] = { spec.name, function()
                    self.droneIndex = i
                    self:open("drone")
                end, function() return state.equipped == i and "READY" or "OWNED" end,
                    function() return Loadout.summary(state, i, self.p.tr) end, droneIndex = i }
            end
        end
        if #choices == 0 then choices[1] = { "No drones yet", noop, readOnly = true } end
        if self.p.native and not self.controls.launchSwitch and g:canFreeLaunch() then
            choices[#choices+1] = { g:launchPrompt(), function()
                self:open("play")
                g:launch()
            end }
        end
        return choices
    elseif screen == "drone" then
        local index = self.droneIndex
        local equipped = state.equipped == index
        local label = equipped and "Equipped" or "Equip drone"
        local choices = { { label, function()
            if state.equipped == index then return end
            self.notice = g:garage(index)
            if state.equipped == index then self.options[1][1] = "Equipped" end
        end } }
        for i, item in ipairs(content.upgrades) do
            choices[#choices+1] = { item.name, function() self.notice = g:service(i, index) end, function()
                local cost = g:servicePrice(i, index)
                return cost and "$" .. cost or "MAX"
            end, upgrade = item, upgradeIndex = i }
        end
        choices[#choices+1] = { "Repair", function() self.notice = g:service(0, index) end, function()
            local cost = g:servicePrice(0, index)
            return cost and "$" .. cost or "100%"
        end, repair = true }
        choices[#choices+1] = { "Paint", function() self.notice = g:changePaint(index) end,
            function() return string.upper(g:paint(index).name) end }
        return choices
    elseif screen == "mapPlaces" then
        local function route(point, label)
            g:setWaypoint(point, label)
            self:open("map")
        end
        local choices = {
            { "Route to map center", function()
                local left, top, w, h = self:mapWindow()
                route({ left+w/2, top+h/2 }, "Waypoint")
            end },
            { "Center on pilot", function() self.mapCenter = nil; self:open("map") end },
            { "Zoom", function() self:cycleMap(); self:open("map") end },
        }
        for _, index in ipairs(missions.conversationIndices) do
            local branch, tracked = g.missions:mapConversation(index)
            if branch and g:locationKnown(branch.place) then
                choices[#choices+1] = { branch.title, function()
                    if self:followMapConversation(index) then self:open("map") end
                end, function() return tracked and "TRACKING" or "Talk" end }
            end
        end
        for _, point in ipairs(self.waypoints) do
            if not point[3] or g:locationKnown(point[3]) then
                choices[#choices+1] = { point[1], function() route(point[2], point[1]) end }
            end
        end
        return choices
    end
    return {}
end

function App:benchStart()
    local scene = self.benchmark
    local state = Save.defaults(self.map)
    state.story, state.whoop = 5, 1
    state.x, state.y, state.inside = scene.x or state.x, scene.y or state.y, scene.inside and 1 or 0
    if scene.night then state.time = 1370 end
    if self.g then state.detail, state.density, state.fx = self.g.state.detail, self.g.state.density, self.g.state.fx end
    local mute = { play = noop, haptic = noop }
    local disposable = { write = function() return true end }
    self.benchGame = Game.new(self.map, disposable, mute, state)
    Benchmarks.setup(scene, self.benchGame)
    self.stats.peak, self.stats.cost, self.stats.frames, self.stats.duration = 0, 0, 0, 0
    self.benchSample = { scene = scene.name, frames = 0, duration = 0, maxInterval = 0 }
    self.screen = "bench"
end

function App:resetMenuNavigation(raw)
    if not desktopMenuAxes(raw) then
        self.menuSticks = { x = { axis = 0, wait = 0 }, y = { axis = 0, wait = 0 } }
        return
    end
    local function begin(value, dpad)
        local ready = math.abs(value) < 0.35
        local held = not ready and (value > 0 and 1 or -1) or nil
        return { axis = 0, wait = 0, ready = ready, held = held, dpad = dpad }
    end
    local x, y, padX, padY = menuAxes(raw)
    self.menuSticks = { x = begin(x, padX), y = begin(y, padY) }
end

function App:menuDirection(value, dt, axis, dpad)
    local stick = self.menuSticks[axis]
    local magnitude = math.abs(value)
    local freshDpad = dpad and dpad ~= 0 and dpad ~= stick.dpad
    stick.dpad = dpad
    if magnitude < 0.35 then
        stick.ready, stick.axis, stick.wait, stick.held = true, 0, 0, nil
        return 0
    end
    if magnitude < 0.62 then return 0 end
    local direction = value > 0 and 1 or -1
    if not stick.ready and not freshDpad and (not stick.held or direction == stick.held) then return 0 end
    if freshDpad or direction ~= stick.axis then
        stick.ready, stick.axis, stick.wait, stick.held = true, direction, 0.35, nil
        return direction, freshDpad == true
    end
    stick.wait = stick.wait-dt
    if stick.wait > 0 then return 0 end
    stick.wait = 0.15
    return direction, false
end

local function moveInGrid(selected, count, columns, horizontal, vertical)
    local row, column = (selected-1)//columns, (selected-1)%columns
    local height = (count-1)//columns+1
    if height == 1 then return (selected-1+(horizontal ~= 0 and horizontal or vertical))%count+1 end
    if horizontal ~= 0 then
        local first = row*columns
        local span = math.min(count-first, columns)
        return first+(column+horizontal)%span+1
    end
    return math.min(count, ((row+vertical)%height)*columns+column+1)
end

function App:mapEvent(raw, dt)
    if raw.back or raw.pause or momentaryMapPressed(raw) or raw.tapY and raw.tapY >= 287 then
        self:open(self.mapBack)
        return
    end
    local yaw, x, y = raw.yaw or 0, raw.x or 0, raw.y or 0
    local zoom = raw.nav or 0
    local padX, padY = menuDpad(raw)
    if padX ~= 0 or padY ~= 0 then
        x, y = padX, 0
        self.mapYawReady = math.abs(yaw) < 0.30
    elseif math.abs(yaw) < 0.30 then self.mapYawReady = true
    elseif self.mapYawReady and math.abs(yaw) >= 0.60 then
        zoom, self.mapYawReady = yaw > 0 and 1 or -1, false
    end
    self.mapZoom = mathx.clamp(self.mapZoom+zoom, 1, #Screens.mapZoomLabels)
    if math.max(math.abs(x), math.abs(y)) < 0.30 then self.mapPanReady = true end
    if self.mapPanReady and self.mapZoom > 1 and math.max(math.abs(x), math.abs(y)) > 0.28 then
        local left, top, w, h = self:mapWindow()
        local move = math.min(dt, 0.1)*0.85
        self.mapCenter = self.mapCenter or {}
        local cx = left+w/2+ (math.abs(x) > 0.28 and x*w*move or 0)
        local cy = top+h/2+ (math.abs(y) > 0.28 and y*h*move or 0)
        self.mapCenter.x = mathx.clamp(cx, w/2, self.map.width-w/2)
        self.mapCenter.y = mathx.clamp(cy, h/2, self.map.height-h/2)
    end
    if raw.action then self:open("mapPlaces"); return end
    if not raw.tapX then return end
    local vx, vy, w, h = Screens.mapX, Screens.mapY, Screens.mapWidth, Screens.mapHeight
    if raw.tapX >= 341 and raw.tapX <= 456 and raw.tapY >= 44 and raw.tapY < vy then
        self:cycleMap()
    elseif raw.tapY >= vy+h and raw.tapX >= 245 then
        self:open("mapPlaces")
    elseif raw.tapX >= vx and raw.tapX < vx+w and raw.tapY >= vy and raw.tapY < vy+h then
        for _, label in ipairs(self.mapCallouts or {}) do
            if raw.tapX >= label.x and raw.tapX < label.x+label.w
                and raw.tapY >= label.y and raw.tapY < label.y+label.h and self:followMapConversation(label.index) then
                return
            end
        end
        local g = self.g
        local left, top, spanX, spanY = self:mapWindow()
        local goal, name = { left+(raw.tapX-vx)*spanX/w, top+(raw.tapY-vy)*spanY/h }, "Waypoint"
        local nearest = 7^2
        for _, site in ipairs(Entrances.sites) do
            if site.available(g) then
                local point = g.map[site.place]
                local x, y = vx+(point[1]-left)*w/spanX, vy+(point[2]-top)*h/spanY
                local distance = mathx.distance2(raw.tapX, raw.tapY, x, y)
                if distance < nearest then goal, name, nearest = point, site.name, distance end
            end
        end
        g:setWaypoint(goal, name)
    end
end

function App:menuEvent(raw, dt)
    local screen = self.screen
    if screen == "deviceCalibration" then
        if raw.back or raw.pause or raw.tapY and raw.tapY > 287 then self:open(self.backTo)
        elseif self.calibration:status() ~= "complete" then self.calibration:step()
        elseif self.calibrationStored == nil then self:storeCalibration() end
        return
    end
    if self.p.native and self.p.prepareArt and (screen == "title" or screen == "slots")
        and self.startupRetained and self.startupRetained ~= screen and not (raw.back or raw.pause) then return end
    if screen == "campaignComplete" then
        local continue = self.campaignShown and (raw.action or raw.tapX and raw.tapY and raw.tapY >= 286)
        if continue or raw.back or raw.pause then
            if not self.p.native and self.p.prepareArt then self.p.prepareArt(nil) end
            self.g.campaignDismissed = true
            self:open("play")
            if Progress.finish(self.g.state, campaignCompleteKey) then self:checkpoint() end
        end
        return
    end
    local menuX, menuY, padX, padY = menuAxes(raw)
    if screen == "saveAlert" then
        if self.saveAlertShownAt then
            local _, finished = SaveAlert.stage(self.p.now()-self.saveAlertShownAt)
            if finished then
                if self.saveAlertRecovery == nil then
                    self.saveAlertRecovery = self.saveAlertSlot:acknowledgeRecovery() == true
                end
                if raw.back or raw.system then
                    if self.saveAlertRecovery then self.quit = true
                    else self:open(self.saveAlertDestination) end
                end
            end
        end
        return
    end
    if self.controlPreview then
        if raw.action or raw.back or raw.pause or raw.tapX then
            self.controlPreview = nil
            self:resetMenuNavigation(raw)
        end
        return
    end
    if screen == "partExam" then self:examEvent(raw, dt); return end
    if screen == "solder" or screen == "charger" then
        if raw.back or raw.pause or raw.tapX and raw.tapX >= 240 and raw.tapY and raw.tapY >= 292 then
            self:open("workOrders")
            return
        end
    end
    if screen == "solder" then
        local finished, cue, fault = self.solder:update(raw, dt)
        if fault then self.g:recordWorkOrderFault(missions.bench) end
        if cue and not finished then self.g:sound(cue, cue == "benchFault") end
        if finished then
            self.g:completeWorkOrder(missions.bench, self.solder.misses, self.solder.board.success)
            self:open("play")
        end
        return
    end
    if screen == "charger" then
        local dial = self.charger
        local gamepad = raw.device == "gamepad" and desktopMenuAxes(raw)
        local fine = self:menuDirection(gamepad and menuX or raw.x or 0, dt or 0, "x", padX)
        local coarse = -self:menuDirection(gamepad and menuY or raw.y or 0, dt or 0, "y", padY)
        dial:adjust((not gamepad and raw.nav or 0)+fine+coarse*10)
        local finished, cue, fault
        if raw.action then finished, cue, fault = dial:confirm()
        elseif raw.tapX then finished, cue, fault = dial:tap(raw.tapX, raw.tapY) end
        if fault then self.g:recordWorkOrderFault(missions.charge) end
        if cue and not finished then self.g:sound(cue, cue == "benchFault") end
        if finished then
            self.g:completeWorkOrder(missions.charge, dial.misses, "JB: Three happy packs. Put them on the pickup shelf.")
            self:open("play")
        end
        return
    end
    if screen == "terminal" then
        if raw.back or raw.pause or raw.tapY and raw.tapY >= 289 then self:open("play"); return end
        local finished, cue = self.terminal:update(raw, dt)
        if cue then self.g:sound(cue) end
        if finished then
            self.g.records:openSafe(self.g)
            self:open("play")
        end
        return
    end
    if screen == "opening" then
        self:openingEvent(raw)
        return
    end
    if screen == "splash" then
        local p = self.p
        if p.native and raw.back then
            self.quit = true
            return
        end
        local now = p.now()
        local cueActive = self:openingAudioActive()
        local finished = self.splashShownAt and (now-self.splashShownAt >= splashSeconds
            or raw.action or raw.back or raw.tapX)
        if p.native and (not cueActive and finished or cueActive and now-self.lastChange >= 0.45) then
            self.safety, self.lastChange = p.safe(), now
            if self.safety ~= "off" then
                self.openingCuePhase = nil
                self:open("blocked")
                return
            end
        end
        if cueActive then return end
        if finished then
            if self.openingMarkPending then
                self.openingMarkPending = not self:storeOpeningSeen()
            end
            if self.preferences.inheritedRadio then self.preferences:ensureStored() end
            if not self:showSaveAlert("title") then self:open("title") end
        end
        return
    end
    if screen == "blocked" then
        if raw.back then self.quit = true end
        return
    end
    local direct = self.switchShortcut
    if direct and raw[direct .. "Close"] then
        self:open(self.switchShortcutBack)
        return
    end
    local tutorial = self.tutorialShortcut
    if tutorial and direct ~= tutorial and raw[tutorial .. "Held"] then
        self.switchShortcut = tutorial
        return
    end
    if screen == "bench" then
        if raw.back or raw.pause or raw.diagnostics then self.screen = "benchmarks"; self.benchGame = nil end
        return
    end
    if self:menuShortcut(raw) then return end
    if screen == "map" then self:mapEvent(raw, dt or 0); return end
    if raw.pause and screen == "title" then return end
    if screen == "mapPlaces" and momentaryMapPressed(raw) then self:open(self.mapBack); return end
    if raw.back or raw.pause then
        if screen == "title" then self.quit = true
        elseif screen == "pause" then self:open("play")
        else self:open(self.backTo) end
        return
    end
    if screen == "imageStatus" then
        if raw.action or raw.tapY and raw.tapY >= 284 then self:open(self.backTo) end
        return
    end
    if self.p.native and self.artReady == false and (screen == "missions" or screen == "garage") then
        return
    end
    local columns = Screens.columns(screen)
    local desktopAxes = desktopMenuAxes(raw)
    local horizontal, newHorizontal = 0, false
    if columns > 1 or desktopAxes or screen == "missions" then
        horizontal, newHorizontal = self:menuDirection(menuX, dt or 0, "x", padX)
    end
    local vertical, newVertical = self:menuDirection(menuY, dt or 0, "y", padY)
    if desktopAxes and raw.device == "keyboard" and menuY == 0 then vertical = raw.nav or vertical end
    if desktopAxes and horizontal ~= 0 and vertical ~= 0 and (newVertical and not newHorizontal
        or newVertical == newHorizontal and math.abs(menuY) > math.abs(menuX)) then horizontal = 0 end
    if screen == "missions" then
        local group = raw.tapX and Screens.missionTab(raw.tapX, raw.tapY)
        if not group and horizontal ~= 0 then group = Screens.stepMissionTab(self.missionGroup, horizontal) end
        if group and group ~= self.missionGroup then self:open("missions", group); return end
        horizontal = 0
    end
    local stick = horizontal ~= 0 and horizontal or vertical*(screen == "slots" and 1 or columns)
    local nav = not desktopAxes and raw.nav and raw.nav ~= 0 and raw.nav or stick
    if screen == "benchmarks" then
        if nav ~= 0 then
            self.benchIndex = (self.benchIndex-1+nav)%#Benchmarks.scenes+1
            self.benchmark = Benchmarks.scenes[self.benchIndex]
        end
        if raw.tapY and raw.tapY >= 284 then self:open(self.backTo)
        elseif raw.action or raw.tapX then self:benchStart() end
        return
    end
    if #self.options == 0 then return end
    if nav ~= 0 then
        if desktopAxes and columns > 1 then
            self.selected = moveInGrid(self.selected, #self.options, columns, horizontal, vertical)
        else
            self.selected = (self.selected-1+nav)%#self.options+1
        end
    end
    if raw.tapY and raw.tapY > 287 and screen ~= "title" then self:open(self.backTo); return end
    if raw.tapX then
        for _, row in ipairs(Screens.rows(self)) do
            if raw.tapX >= row.x and raw.tapX < row.x+row.w and raw.tapY >= row.y and raw.tapY < row.y+row.h then
                self.selected, raw.action = row.i, true
                break
            end
        end
    end
    if raw.action then self.options[self.selected][2]() end
end

function App:storeCalibration()
    local p = self.p
    local fields, lines = self.calibration:report(), {}
    fields.build, fields.radio = cfg.version, p.version()
    for key, value in pairs(fields) do lines[#lines+1] = key .. "=" .. tostring(value) end
    table.sort(lines)
    local payload = "GTD CALIBRATION 1\n" .. table.concat(lines, "\n") .. "\n"
    local ok, stored = pcall(function() return p.write(calibrationFile, payload) and p.read(calibrationFile) == payload end)
    self.calibrationStored = ok and stored or false
end

function App:examEvent(raw, dt)
    if raw.back or raw.pause then self:open("play"); return end
    local exam = self.exam
    local edge = Input.puzzleEdge(raw, exam.positions)
    local confirm = edge == nil and (raw.action or raw.tapY and raw.tapY >= 280)
    if exam.result then
        if confirm then self:open("play") end
        return
    end
    if exam.answered then
        if confirm then exam:advance() end
        return
    end
    local x, y, padX, padY = menuAxes(raw)
    local desktopAxes = desktopMenuAxes(raw)
    local nav, freshVertical = self:menuDirection(y, dt or 0, "y", padY)
    if desktopAxes then
        local horizontal, freshHorizontal = self:menuDirection(x, dt or 0, "x", padX)
        if nav == 0 or freshHorizontal and not freshVertical then nav = horizontal end
    end
    if raw.nav and raw.nav ~= 0 and (not desktopAxes or raw.device == "keyboard" and y == 0) then nav = raw.nav end
    if nav ~= 0 then exam:select(nav) end
    local choice = edge and edge > 0 and edge or confirm and exam.selected
    if not choice and raw.tapX then choice = exam:tap(self.p, raw.tapX, raw.tapY) end
    if choice then
        local right, last = exam:answer(choice)
        if last then self.g.airspace:examResult(self.g, exam.score)
        else
            self.g.state.examAnswers = exam.answers
            self.g:checkpoint()
        end
        self.g:sound(right and "gate" or "impact", true)
    end
end

function App:findCampaignEnd()
    local g = self.g
    if g.state.expDone & campaign.bits.record == 0 or g.campaignDismissed or Progress.complete(g.state, campaignCompleteKey)
        or g.dialogue or g.intro or g.pilotIntro or g.venueCard or g.vehicleCard or g:resultPending()
        or g.drone.active or g.rc:focus() or g.state.faaCard == 1 or self:shortcutLesson() then return end
    self.clock.debt = 0
    self:open("campaignComplete")
end

function App:findVenue()
    local g = self.g
    if g.venueCard or g.vehicleCard or g.pilotIntro or g.intro or g.dialogue or g:resultPending()
        or g.state.faaCard == 1 or g.jbDemo.reveal or g.jbDemo.burst or g.bikeTrialRemaining
        or g.drone.active or g.rc:focus() or g.state.courier == 2 or g.mounted or self:shortcutLesson() then return end

    local venue = Venues.find(g)
    if not venue then return end
    g.venueCard = venue
    self.venueCamera = Venue.camera(g, venue)
    self.venueShown = false
    g.player.vx, g.player.vy = 0, 0
end

function App:playEvent(raw)
    local g = self.g
    local portrait = self.p.native and raw.back and (g.pilotIntro or g.intro)
    if raw.pause or portrait and not self:cardReady(portrait) then
        self:checkpoint()
        self:open("pause")
        return
    end
    if g.vehicleCard then
        if (raw.action or raw.back or raw.tapX) and self:cardReady(g.vehicleCard) then g:dismissVehicle(self.artAsset) end
        return
    end
    local controlMode = self:controlMode()
    if controlMode then
        if (raw.action or raw.back or raw.pause or raw.tapX) and self:cardReady(controlMode) then
            g.state.controlCardsSeen = g.state.controlCardsSeen | controlBits[controlMode]
            self:checkpoint()
        end
        return
    end
    if g.pilotIntro then
        if (raw.action or raw.tapX) and self:cardReady(g.pilotIntro) then
            g.pilotIntro = nil
            if self.artAsset ~= false then g.state.pilotIntroSeen = 1 end
            g:sound("progress")
            self:checkpoint()
        end
        return
    end
    local faaIntro = g:faaIntro()
    if faaIntro then
        if (raw.action or raw.tapX) and self:cardReady(faaIntro) then g:action() end
        return
    end
    if g.venueCard then
        if self.venueShown and (raw.action or raw.back or raw.pause or raw.tapX) then
            Venues.acknowledge(g.state, g.venueCard)
            g.venueCard, self.venueCamera = nil, nil
            self:checkpoint()
        end
        return
    end
    local lesson = self:shortcutLesson()
    if lesson and not (raw.pause or raw.back) then
        if (raw[lesson.key] or raw[lesson.held] or raw.action or raw.tapX and raw.tapY >= 272)
            and self:cardReady(lesson) then
            self:openShortcut(lesson, raw, true)
        end
        return
    end
    if g.jbDemo.reveal and not raw.back then return end
    if g.intro then
        if raw.action and self:cardReady(g.intro) then g:advanceDialogue(false) end
        return
    end
    if g.dialogue then
        if raw.action or raw.tapX then g:action() end
        if raw.back and g.dialogue then g:advanceDialogue(true) end
        if g.menuRequest then self:open(g.menuRequest); g.menuRequest = nil end
        return
    end
    if g:resultPending() then
        if raw.action or raw.back or raw.tapX then g:action() end
        return
    end
    if raw.back or raw.tapX and raw.tapY < HUD.topBottom and raw.tapX >= (g.hudPauseLeft or 0)
        and raw.tapX < (g.hudPauseRight or 210) then
        self:checkpoint()
        self:open("pause")
    elseif raw.map or raw.tapX and raw.tapY < (g.hudMapBottom or HUD.mapBottom) and raw.tapX >= HUD.mapLeft then
        self:openShortcut(Shortcuts.byScreen.map, raw)
    elseif raw.missions and not g.drone.active and not g.rc:focus() then
        self:openShortcut(Shortcuts.byScreen.missions, raw)
    elseif raw.backpack and not g.drone.active and not g.rc:focus() then
        self:openShortcut(Shortcuts.byScreen.garage, raw)
    elseif raw.diagnostics then
        self.debug = not self.debug
    elseif raw.switchLaunch then
        g:launch()
    elseif raw.launch then
        if g.drone.active then g:returnDrone(true) else g:launch() end
    elseif raw.action or raw.tapX and raw.tapY >= (g.hudFooterY or 277) then
        g:action()
        if g.menuRequest then self:open(g.menuRequest); g.menuRequest = nil end
        if g.arcadeRequest then
            local cabinet = g.arcadeRequest
            g.arcadeRequest = nil
            self:beginArcade(cabinet)
        end
    end
end

function App:cardReady(card)
    return not self.p.prepareArt or (self.artCard == card and self.artReady)
end

function App:drawNativeOpening()
    local p, index, shown = self.p, self.openingScene, self.openingShownAt
    local scene = Intro.openingScenes[index]
    if shown then
        local following = Intro.openingScenes[index+1]
        if not following then
            if self.openingDestination == "splash" then
                self.openingCoverReady = p.prepareArt("boot", "boot_sd")
            else
                p.prepareArt(nil)
            end
            return
        end
        scene, index = following, index+1
    end
    -- Loading the successor releases the previous source. Its pixels stay in the LCD.
    local ready, asset = p.prepareArt(scene.asset, scene.asset .. "_sd")
    if shown and (not ready or p.now()-shown < openingSeconds) then return end
    self.artReady, self.artAsset, self.openingScene = ready, asset, index
    Intro.opening(p, index, self.controls, asset, not ready)
    if p.endFrame then p.endFrame() end
    if p.presentArt then p.presentArt() end
    if ready then
        self.openingShownAt, self.startupRetained = p.now(), "opening"
    end
    self.stats.entities, self.stats.buildings, self.stats.draws = 0, 0, p.drawCount()
end

function App:clearDialogueFrame()
    if not self.dialogueFrame then return end
    self.p.closeRetainedPortrait(self.dialogueFrame)
    self.dialogueFrame = nil
    self.resumeWorldAfterCard = true
end

function App:drawDialogueFrame(g)
    local p, frame = self.p, self.dialogueFrame
    if not frame then
        frame = { dialogue = g.dialogue, line = g.dialogue.line, releaseRoom = true }
        self.dialogueFrame = frame
        self.stats.entities, self.stats.buildings = self.renderer:world(g)
        HUD.dialogue(p, g, self.controls, nil, frame)
    elseif frame.releaseRoom then
        -- The LCD keeps the room. Give texture release its own callback before portrait I/O.
        p.releaseDialogueImages()
        frame.releaseRoom = false
    elseif frame.line ~= g.dialogue.line then
        p.closeRetainedPortrait(frame)
        frame.line = g.dialogue.line
        HUD.dialogue(p, g, self.controls, nil, frame)
    elseif not frame.portraitDone then
        frame.portraitDone = p.drawRetainedPortrait(frame, HUD.dialoguePortrait(g), 20, frame.portraitY)
    end
end

function App:draw()
    local p, screen = self.p, self.screen
    local g = screen == "play" and self.g or screen == "bench" and self.benchGame
    if not g or screen ~= "play" or not g.dialogue then self:clearDialogueFrame() end
    if p.setFastVehicleActive then p.setFastVehicleActive(g and g:fastVehicleActive()) end
    p.beginFrame()
    if screen == "deviceCalibration" then
        Screens.deviceCalibration(self)
        if p.endFrame then p.endFrame() end
        self.stats.entities, self.stats.buildings, self.stats.draws = 0, 0, p.drawCount()
        return
    end
    if screen == "arcade" then
        self.arcade:draw(p, self.controls)
        if p.endFrame then p.endFrame() end
        self.stats.entities, self.stats.buildings, self.stats.draws = 0, 0, p.drawCount()
        return
    end
    if p.native and p.prepareArt then
        if screen == "opening" then return self:drawNativeOpening() end
        if screen == "splash" and self.splashShownAt then
            if self.openingCuePhase == "release" then
                -- Keep the cover in the LCD while returning its bitmaps to the heap.
                p.releaseArt()
                self.openingCuePhase = "play"
            elseif self.openingCuePhase == "play" then
                self.openingCuePhase = nil
                self.openingCueUntil = p.now()+splashSeconds+nativeThemeLeadTime
                p.play("theme")
            elseif not self.openingCueUntil or p.now() >= self.openingCueUntil then
                if self.safety == "off" then p.prepareArt("rooftop_menu", "rooftop_menu_sd")
                else p.prepareArt(nil) end
            end
            return
        end
    end
    if screen == "blocked" then
        if self:openingAudioActive() then
            self.artAsset = false
            Screens.blocked(self)
            if p.endFrame then p.endFrame() end
            return
        end
        if p.rfModelSuggestion then self.safeModelName = p.rfModelSuggestion() end
        if self.rfTemplate == nil and p.rfTemplateAvailable then self.rfTemplate = p.rfTemplateAvailable() end
    end
    local stats = self.stats
    local vehicle = screen == "play" and g and g.vehicleCard or nil
    local controlMode = self.controlPreview or self:controlMode()
    local lesson = type(controlMode) == "table" and controlMode or self:shortcutLesson()
    controlMode = lesson or controlMode
    local controlState = controlMode and self:state()
    local controlBindings = controlMode and p.controlBindings(controlState, self.raw)
    local character = g and (g.pilotIntro or g.intro or g:faaIntro())
    local venue = g and not controlMode and not vehicle and not character and g.venueCard
    local venueArt, venueFallback
    if venue then venueArt, venueFallback = Venue.art(venue) end
    local radioResults = p.native and g and g:resultPending() and not (vehicle or controlMode or character or venue)
    local interview = g and g.state.faaCase == 2 and g.dialogue and g.dialogue.required
        and not (vehicle or controlMode or character or venue)
    local dialogueFrame = p.drawRetainedPortrait and g and g.dialogue
        and not (vehicle or controlMode or character or venue or interview or g.jbDemo.reveal or self.debug)
    if self.dialogueFrame and (not dialogueFrame or self.dialogueFrame.dialogue ~= g.dialogue) then
        self:clearDialogueFrame()
    end
    local certificate = screen == "partExam" and self.exam:passed()
    local showedSplash, alertStage
    if g and p.prepareRoom and not (vehicle or character or controlMode or radioResults or venueArt or interview) then
        p.prepareRoom(g.room or g.map)
        if self.resumeWorldAfterCard then
            p.resumeWorld()
            self.resumeWorldAfterCard = nil
        end
    end
    self.artCard = vehicle or controlMode or character or venue
    local streamed
    if p.prepareArt then
        local primary, fallback, x, y, frame, subject
        if vehicle then
            primary, fallback = Intro.vehicleAssets(vehicle)
            x, y, frame, subject = 19, 42, Intro.vehicleFrame, vehicle
        elseif lesson then
            primary, fallback = lesson.asset, lesson.asset .. "_sd"
            if lesson.key ~= "map" then x, y, subject = 0, 0, lesson end
        elseif controlMode then
            primary = ControlCard.artwork(controlBindings, controlState)
            fallback = primary and primary .. "_sd"
        elseif character then
            primary, fallback = Intro.portraitAssets(character)
            -- Keep the slot picker intact until the startup portrait is complete.
            frame, subject = Intro.portraitFrame, character
            if not g.pilotIntro then x, y = 24, 44 end
        elseif venue then
            primary, fallback = venueArt, venueFallback
            x, y = 0, 0
        elseif screen == "opening" then
            primary = Intro.openingScenes[self.openingScene].asset
            fallback = primary .. "_sd"
        elseif screen == "splash" then primary, fallback = "boot", "boot_sd"
        elseif screen == "title" then primary, fallback = "rooftop_menu", "rooftop_menu_sd"
        elseif screen == "missions" or screen == "garage" then
            primary = screen == "missions" and "mission_board" or "shortcut_backpack"
            fallback, x, y, subject = primary .. "_sd", 0, 0, screen
        elseif screen == "pause" then primary, fallback = "pause_header", "pause_header_sd"
        elseif screen == "slots" then primary, fallback = "slot_header", "slot_header_sd"
        elseif screen == "saveAlert" then primary, fallback = SaveAlert.asset, SaveAlert.asset .. "_sd"
        elseif screen == "blocked" then primary, fallback = "rf_warning", "rf_warning_sd"
        elseif screen == "campaignComplete" then primary, fallback = "campaign_complete", "campaign_complete_sd"
        elseif certificate then primary, fallback = "faa_certificate", "faa_certificate_sd"
        elseif interview then primary, fallback = "faa_interview", "faa_interview_sd"
        elseif radioResults then
            primary, x, y = HUD.rewardArt(p, g.reward.data)
            fallback = primary .. "_sd"
            frame = HUD.rewardFrame
        elseif g and not radioResults and g.room and g.room.background == "faa_room" then primary = g.room.background
        elseif not g and screen ~= "pause" and screen ~= "blocked" and screen ~= "partExam"
            and screen ~= "terminal" and screen ~= "solder" and screen ~= "charger" then primary, fallback = "menu", "menu_sd" end
        self.artReady, self.artAsset, streamed = p.prepareArt(primary, fallback, x, y, frame, subject)
    end
    if streamed and self.artReady == false and not radioResults then
        stats.entities, stats.buildings, stats.draws = 0, 0, p.drawCount()
        if p.endFrame then p.endFrame() end
        return
    end
    local startup = p.native and (screen == "splash" or screen == "title" or screen == "slots"
        or screen == "play" and g.pilotIntro)
    if startup and self.artReady == false and self.startupRetained and self.startupRetained ~= screen then return end
    if screen == "opening" then
        Intro.opening(p, self.openingScene, self.controls, self.artAsset, self.artReady == false)
        stats.entities, stats.buildings = 0, 0
    elseif self.artReady == false and not radioResults and screen ~= "saveAlert" and screen ~= "pause" and screen ~= "slots"
        and (self.artCard or screen == "splash" or screen == "campaignComplete" or p.previewActive and p.previewActive()) then
        Intro.loading(p)
        stats.entities, stats.buildings = 0, 0
    elseif vehicle then
        Intro.vehicle(p, vehicle, self.controls, self.artAsset, streamed)
        stats.entities, stats.buildings = 0, 0
    elseif venue then
        local art = self.artAsset == nil and venueArt or self.artAsset
        if not streamed then p.fill(0, 0, 480, 320, cfg.colors.ink) end
        if streamed or art and p.bitmap(art, 0, 0, 100) then
            stats.entities, stats.buildings = 0, 0
        else
            if p.prepareRoom then p.prepareRoom(g.room or g.map) end
            local camera = g.camera
            g.camera = self.venueCamera
            stats.entities, stats.buildings = self.renderer:world(g, true)
            g.camera = camera
        end
        Venue.draw(p, venue, self.controls)
    elseif controlMode then
        if lesson then Shortcuts.draw(p, lesson, self.controls, controlBindings, self.controlPreview ~= nil, self.artAsset, streamed)
        else ControlCard.render(p, controlMode, controlBindings, controlState, self.artAsset) end
        stats.entities, stats.buildings = 0, 0
    elseif screen == "saveAlert" then
        self.saveAlertShownAt = self.saveAlertShownAt or p.now()
        alertStage = SaveAlert.stage(p.now()-self.saveAlertShownAt)
        SaveAlert.render(p, self.saveAlertBackup, self.artAsset, alertStage)
        stats.entities, stats.buildings = 0, 0
    elseif screen == "terminal" then
        self.terminal:draw(p)
        stats.entities, stats.buildings = 0, 0
    elseif screen == "partExam" then
        self.exam:draw(p, self.controls, self.artAsset)
        stats.entities, stats.buildings = 0, 0
    elseif screen == "solder" then
        self.solder:draw(p, self.controls)
        stats.entities, stats.buildings = 0, 0
    elseif screen == "charger" then
        self.charger:draw(p, self.controls)
        stats.entities, stats.buildings = 0, 0
    elseif radioResults then
        -- The result has no moving world underneath it on the radio. Let textures reload after Continue.
        self.resumeWorldAfterCard = true
        HUD.reward(p, g, self.controls, self.artAsset, streamed)
        stats.entities, stats.buildings = 0, 0
    elseif interview then
        p.fill(0, 0, 480, 320, 0x0b2038)
        p.bitmap(self.artAsset or "faa_interview", 0, 0, 100)
        if p.primeBitmap then p.primeBitmap(HUD.dialoguePortrait(g)) end
        HUD.dialogue(p, g, self.controls, 0x89b5ed)
        stats.entities, stats.buildings = 0, 0
    elseif g then
        if character then
            Intro.render(p, character, self.controls, self.artAsset, streamed)
            stats.entities, stats.buildings = 0, 0
        elseif screen == "bench" and self.benchmark.empty then
            p.fill(0, 0, 480, 320, cfg.colors.ink)
            stats.entities, stats.buildings = 0, 0
        elseif dialogueFrame then
            self:drawDialogueFrame(g)
        else
            if g.dialogue and p.primeBitmap then p.primeBitmap(HUD.dialoguePortrait(g)) end
            stats.entities, stats.buildings = self.renderer:world(g)
            HUD.render(p, g, self.controls)
        end
        if (self.debug or screen == "bench") and not character and not g.jbDemo.reveal then
            local c = cfg.colors
            HUD.box(p, 12, 126, 220, 71, c.mint)
            p.text(21, 133, screen == "bench" and self.benchmark.name or "PERFORMANCE", c.mint, "small")
            p.text(21, 153, string.format("%.1f FPS   %d draw   %d KB", stats.fps, stats.draws, stats.heap), c.paper, "small")
            local info = screen == "bench" and (p.native and "RTN  Back" or "ESC  Back") or
                string.format("X %d  Y %d  CAM %d%%", math.floor(g.player.x), math.floor(g.player.y), g.camera.scale)
            p.text(21, 173, info, c.muted, "small")
        end
    else
        showedSplash = Screens.draw(self, streamed)
    end
    if p.endFrame then p.endFrame() end
    if p.presentArt then p.presentArt() end
    self.startupRetained = startup and self.artReady ~= false and screen or nil
    if self.artReady ~= false then
        if screen == "campaignComplete" then self.campaignShown = true end
        local card = screen == "play" and (venue or character or vehicle)
        if radioResults or p.native and (card or screen == "campaignComplete" or certificate or alertStage) then
            self.nativeFrame = { screen = screen, reward = radioResults and g.reward, card = card,
                artHeld = true, backlightAt = p.now()+1, alertStage = alertStage }
        end
    end
    if venue and self.artReady ~= false then self.venueShown = true end
    if screen == "opening" and self.artReady ~= false and not self.openingShownAt then
        self.openingShownAt = p.now()
    end
    if screen == "splash" and showedSplash and not self.splashShownAt then
        self.splashShownAt = p.now()
        if not self.openingCueHandled then
            self.openingCueHandled = true
            if self.preferences.values.music == 1 and (not p.native or self.safety == "off") then
                if p.native then self.openingCuePhase = "release" else p.play("theme") end
            end
        end
    end
    stats.draws = p.drawCount()
end

function App:holdNativeFrame(handoff)
    self.resumeNativePaint = handoff and "handoff" or "world"
    self.clock.debt = 0
    return 0
end

function App:retainParkedFrame(game, start, resumingParked)
    local player, frame = game.player, self.parkedFrame
    local dark = game.time > 1200 or game.time < 330
    if frame and self.p.keepBacklight and start >= frame.backlightAt then
        self.p.keepBacklight()
        frame.backlightAt = start+1
    end
    if frame and (resumingParked or start < frame.refreshAt)
        and frame.x == player.x and frame.y == player.y and frame.route == game.route
        and frame.notice == game.notice and frame.reward == game.reward and frame.stream == game.stream
        and frame.track == game.state.track and frame.story == game.state.story and frame.dark == dark then
        return true
    end
    if not frame then
        frame = { backlightAt = start+1 }
        self.parkedFrame = frame
    end
    frame.x, frame.y, frame.route = player.x, player.y, game.route
    frame.notice, frame.reward, frame.stream = game.notice, game.reward, game.stream
    frame.track, frame.story, frame.dark = game.state.track, game.state.story, dark
    return false
end

function App:frame(raw, forcedDelta)
    local p = self.p
    local ticks = p.timeTicks and p.timeTicks()
    local start = ticks and ticks/100 or p.now()
    local checkpointAt = p.checkpointSerial
    local dt = forcedDelta or start-self.last
    local game = self.g
    -- Charge the outgoing screen before an action can checkpoint or switch slots.
    -- Long gaps can come from suspension or debugging.
    local shortcutWasOpen = self:shortcutLesson()
    local clip = p.native and game and game.clip
    if clip and clip.freeFlight then
        clip.recordedTicks = clip.recordedTicks or 0
        local elapsedTicks = not forcedDelta and ticks and self.lastTicks and ticks-self.lastTicks
            or math.floor(dt*100+0.5)
        -- Count the interval before this callback can start a return or open a menu.
        if elapsedTicks > 0 and elapsedTicks <= 500 and self.screen == "play" and game.drone.active and not game.drone.returning
            and not shortcutWasOpen and not self:controlMode() and not self.nativeFrame and not self.resumeNativePaint
            and not game.dialogue and not game.pilotIntro and not game.intro and not game.vehicleCard
            and not game.venueCard and game.state.faaCard ~= 1 and not game:resultPending() then
            -- Keep the total in radio centiseconds so the exact boundary survives Lua float rounding.
            clip.recordedTicks = clip.recordedTicks+elapsedTicks
        end
    end
    if game and not shortcutWasOpen and self.screen ~= "arcade"
        and (self.screen == "play" or minigameScreens[self.screen]) and dt > 0 and dt <= 5 then
        local elapsed = game.playRemainder + dt*10
        local deciseconds = math.floor(elapsed)
        game.playRemainder = elapsed-deciseconds
        local state = game.state
        state.playDeciseconds = math.min(100000000, state.playDeciseconds+deciseconds)
    end
    if dt < 0 then dt = 0.033 end
    self.last, self.lastTicks, self.raw = start, ticks, raw
    if not p.native and (raw.device ~= self.labelDevice or raw.usbButtons ~= self.labelButtons
        or raw.radioModel ~= self.labelRadioModel) then
        self.labelDevice, self.labelButtons, self.labelRadioModel = raw.device, raw.usbButtons, raw.radioModel
        self:labels()
    end
    if p.native and self.screen ~= "blocked" and self.screen ~= "splash" and start-self.lastChange >= 0.45 then
        self.safety, self.lastChange = p.safe(), start
        if self.safety ~= "off" then
            local startupOpening = self.screen == "opening" and self.openingDestination == "splash"
            self:open(startupOpening and "splash" or "blocked")
        end
    end
    local controlWasOpen = self:controlMode()
    local g = self.g
    local resumeNativePaint = self.resumeNativePaint
    self.resumeNativePaint = nil
    local pendingRoom = g and g.pendingRoomEntry
    if pendingRoom then
        g.pendingRoomEntry = nil
        if self.screen == "play" and not raw.back and not raw.pause then
            -- Commit the door and select its venue card before simulation or artwork.
            g:transition(pendingRoom.inside, pendingRoom.destination, true)
            self:findVenue()
            return self:holdNativeFrame(true)
        end
    end
    if self.screen == "play" and g.state.story <= 2 and (raw.action or raw.tapX and raw.tapY >= (g.hudFooterY or 277))
        and g:primaryAction() == "dumpster" then
        self:findVenue()
    end
    local venueWasOpen = self.g and self.g.venueCard
    local previousScreen, previousMissionGroup, previousSelection = self.screen, self.missionGroup, self.selected
    local previousMapZoom, previousMapX, previousMapY, previousMapShortcut
    if p.native and previousScreen == "map" then
        local center = self.mapCenter
        previousMapZoom, previousMapShortcut = self.mapZoom, self.switchShortcut
        if center then previousMapX, previousMapY = center.x, center.y end
    end
    local previousArcadePhase = self.arcade and self.arcade.phase
    local previousArcadeRun = self.arcade and self.arcade.run
    if self.g and not minigameScreens[self.screen] and raw.switchReturn then self.g:returnDrone(true) end
    local handoff = resumeNativePaint == "handoff"
    local shortcutEdge = handoff and (raw.map or raw.mapClose or raw.missions or raw.missionsClose
        or raw.backpack or raw.backpackClose or raw.switchLaunch or raw.launch)
    -- Consume repeated action until the destination is visible. Hardware edges cannot wait.
    if handoff then raw.action, raw.tapX, raw.tapY = nil, nil, nil end
    if not handoff or shortcutEdge or raw.back or raw.pause or self.screen == "blocked" then
        if self.screen == "play" then self:playEvent(raw)
        elseif self.screen == "arcade" then
            if raw.back or raw.pause then self:open("play")
            else self.arcade:advance(raw, dt, self.inputSettings.dead, self.inputSettings.invertZ) end
        else self:menuEvent(raw, dt) end
    end
    if self.quit then return 1 end
    if p.native and previousScreen == "splash" and (self.screen == "title" or self.screen == "saveAlert") then
        return self:holdNativeFrame(true)
    end
    if p.checkpointSerial ~= checkpointAt then
        -- Let the LCD keep its previous frame while sealing and reading back a checkpoint.
        local arcadeChanged = self.arcade and self.arcade.phase ~= previousArcadePhase
        return self:holdNativeFrame(previousScreen ~= self.screen or arcadeChanged or raw.action or raw.tapX or raw.back
            or raw.switchLaunch or raw.launch)
    end
    if self.screen == "play" and self.g.pendingRoomEntry then return self:holdNativeFrame(true) end
    if p.native and (previousScreen == "arcade" and self.screen == "play"
        or self.screen == "arcade" and (previousScreen ~= "arcade"
            or self.arcade.run and self.arcade.run ~= previousArcadeRun)) then
        -- Give cartridge loads and releases their own callback before the next LCD frame.
        return self:holdNativeFrame(true)
    end
    if self.screen == "play" and not resumeNativePaint then self:findCampaignEnd() end
    local held = self.nativeFrame
    if held then
        local card = held.card
        local stillShowingCard = not card or g and (card == g.vehicleCard or card == g.pilotIntro
            or card == g.intro or card == g:faaIntro() or card == g.venueCard)
        if self.screen == held.screen and stillShowingCard and (not held.reward or self.g.reward == held.reward) then
            if held.artHeld then
                -- Release source images after the finished LCD frame has been presented.
                held.artHeld = false
                if p.releaseArt then p.releaseArt()
                elseif p.prepareArt then p.prepareArt(nil) end
            end
            if held.alertStage then
                local nextStage = SaveAlert.stage(start-self.saveAlertShownAt)
                if nextStage ~= held.alertStage then
                    p.beginFrame()
                    SaveAlert.status(p, nextStage)
                    if p.endFrame then p.endFrame() end
                    held.alertStage = nextStage
                end
            end
            if p.keepBacklight and start >= held.backlightAt then
                p.keepBacklight()
                held.backlightAt = start+1
            end
            return 0
        end
        if self.screen == "play" then self.resumeWorldAfterCard = true end
        self.nativeFrame = nil
    end
    local controlPaused = controlWasOpen or shortcutWasOpen or self:controlMode() or self:shortcutLesson()
    local runningGame
    local resumingParked = resumeNativePaint == "world" and self.nativeIdle
    if self.screen == "play" and (not resumeNativePaint or resumingParked) and not controlPaused
        and not self.g.dialogue and not self.g.vehicleCard
        and not self.g.pilotIntro and not self.g.venueCard then runningGame = self.g
    elseif self.screen == "bench" then runningGame = self.benchGame end
    local focus, mode
    if runningGame then focus, mode = runningGame:focus() end
    local autoFlight = mode == "drone" and focus.assistHeight and not focus.manualCamera
    Input.read(raw, self.inputSettings, self.input, mode, autoFlight)
    local inputEvent = raw.action or raw.back or raw.pause or raw.launch or raw.switchLaunch or raw.switchReturn
        or raw.map or raw.mapClose or raw.missions or raw.backpack or raw.missionsClose or raw.backpackClose
        or raw.tapX or raw.nav
    local idle = false
    if p.native and self.screen == "play" and mode == "foot" and not inputEvent and not runningGame.intro
        and not runningGame.jbDemo.reveal and not runningGame.jbDemo.burst and not runningGame:resultPending()
        and self.input.x == 0 and self.input.y == 0 and math.abs(focus.vx)+math.abs(focus.vy) < 3 then
        self.stillSince = self.stillSince or start
        idle = start-self.stillSince >= 1.5
    else
        self.stillSince = nil
    end
    local waking = self.nativeIdle and not idle
    self.nativeIdle = idle
    local parked = idle and not forcedDelta and not runningGame.inside and start-self.stillSince >= parkedHoldDelay
        and (runningGame.state.courier ~= 2 or runningGame.missions:courierSeconds() == 0)
    if p.setWorldIdle then p.setWorldIdle(idle, parked and start >= (self.parkedArtRecoveryUntil or 0)) end
    if self.g then self.g.idleQuiet, self.g.parkedOnRadio = idle, parked end
    if p.prepareWorldHeap and self.screen == "play" and runningGame and not inputEvent
        and not runningGame.intro and not runningGame:resultPending() and p.prepareWorldHeap(start, idle, waking) then
        -- Retain the LCD while freeing heap. Give the next callback the world work.
        return self:holdNativeFrame(false), true
    end
    if self.screen == "play" then
        if resumeNativePaint or previousScreen == "arcade" or controlPaused or self.g.vehicleCard
            or self.g.pilotIntro or self.g.venueCard or venueWasOpen
            or self.g.state.faaCard == 1 or self.g:resultPending() then self.clock.debt = 0
        else self.clock:advance(dt, self.g, self.input) end
        if p.checkpointSerial ~= checkpointAt then
            local game = self.g
            return self:holdNativeFrame(game:resultPending() or game.intro or game.vehicleCard or game.dialogue
                or game.state.faaCard == 1)
        end
        if not resumeNativePaint and not controlPaused and not venueWasOpen then self:findVenue() end
        if not resumeNativePaint and self.g.elapsed >= (self.lastAutosave or 60)
            and not self.g.drone.active and not self.g.dialogue then
            local needsSave = not p.native or self.g:needsAutosave()
            if needsSave and parked and p.prepareParkedAutosave and p.prepareParkedAutosave() then
                -- Give heap relief its own callback and keep the LCD intact until the save.
                self.parkedArtRecoveryUntil = start+parkedArtRecoverySeconds
                return self:holdNativeFrame(false)
            end
            self.lastAutosave = self.g.elapsed+60
            if needsSave then self:checkpoint() end
            if p.checkpointSerial ~= checkpointAt then return self:holdNativeFrame(false) end
        end
    elseif self.screen == "bench" and not self.benchmark.empty then
        self.clock:advance(dt, self.benchGame, self.input)
    end
    local renderInterval = idle and 0.125 or 0.029
    local staticMenu = p.native and not self.controlPreview and (self.screen == "title"
        or self.screen == "slots" or self.screen == "pause" or self.screen == "missions" or self.screen == "garage")
    if staticMenu and self.artReady then renderInterval = 0.25 end
    if p.previewActive and p.previewActive() and (not runningGame or self.artCard) then
        renderInterval = math.max(renderInterval, 0.10)
    end
    if p.native and runningGame and self.screen == "play" then
        local drone, input = runningGame.drone, self.input
        local steering = input.x ~= 0 or input.y ~= 0 or not drone.assistHeight and input.z ~= 0
            or (drone.manualCamera or not drone.assistHeight) and input.yaw ~= 0
        -- Let neutral hover and automatic return draw less often without slowing the simulation.
        if drone.active and (drone.returning or not steering) then renderInterval = 0.06 end
    end
    local boardMoved = self.screen == "missions" and (previousScreen ~= "missions"
        or self.missionGroup ~= previousMissionGroup or self.selected ~= previousSelection)
    local menuMoved = staticMenu and (previousScreen ~= self.screen or self.selected ~= previousSelection)
    parked = parked and self.screen == "play" and (not resumeNativePaint or resumingParked) and not runningGame.venueCard
        and not runningGame.intro and not runningGame.dialogue and not runningGame:resultPending()
    if parked then
        -- Show the live neighborhood at a lower cadence. HUD changes and input can paint sooner.
        if self:retainParkedFrame(runningGame, start, resumingParked) then return 0 end
    else self.parkedFrame = nil end
    if p.native and not forcedDelta and not (inputEvent or waking or boardMoved or menuMoved or resumeNativePaint or parked) then
        local mapMoved = false
        if self.screen == "map" then
            local center = self.mapCenter
            mapMoved = previousScreen ~= "map" or self.mapZoom ~= previousMapZoom
                or (center and center.x) ~= previousMapX or (center and center.y) ~= previousMapY
                or self.switchShortcut ~= previousMapShortcut
            if not mapMoved and self.artReady and self.mapCallouts then
                -- The open map pauses the world. Hold the finished frame and keep the backlight on.
                if p.keepBacklight and start >= (self.mapBacklightAt or 0) then
                    p.keepBacklight()
                    self.mapBacklightAt = start+1
                end
                return 0
            end
        end
        if not mapMoved and start-self.lastRender < renderInterval then return 0 end
    end
    self:draw()
    local stats, endTime = self.stats, p.now()
    local drawCost = math.max(0, endTime-start)
    if parked then
        -- Leave more time between parked paints when the display itself takes longer.
        self.parkedFrame.refreshAt = endTime+math.max(0.25, math.min(0.75, drawCost*3))
    end
    local interval = self.lastRender < 0 and dt or (forcedDelta or start-self.lastRender)
    self.lastRender = start
    stats.frames, stats.duration = stats.frames+1, stats.duration+interval
    stats.cost = stats.cost*0.9 + drawCost*0.1
    stats.peak = math.max(stats.peak, endTime-start)
    if p.native and self.screen == "play" and runningGame and interval > 0 and interval <= 2
        and not runningGame.jbDemo.reveal and not runningGame.jbDemo.burst and not runningGame:resultPending() then
        if mode == "foot" and not idle then
            stats.walkDraws = math.max(stats.walkDraws or 0, stats.draws)
            stats.walkGap = math.max(stats.walkGap or 0, interval)
        elseif mode == "drone" then
            stats.flightDraws = math.max(stats.flightDraws or 0, stats.draws)
            stats.flightGap = math.max(stats.flightGap or 0, interval)
        end
    end
    if self.screen == "bench" then
        local sample = self.benchSample
        if sample.frames > 0 then
            sample.duration = sample.duration+interval
            sample.maxInterval = math.max(interval, sample.maxInterval)
        end
        sample.frames = sample.frames+1
        sample.cost, sample.peak = stats.cost, stats.peak
        local vm = p.usagePercent and p.usagePercent()
        if type(vm) == "number" then sample.vm = math.max(sample.vm or 0, vm) end
        local free = p.freeMemory and p.freeMemory()
        if type(free) == "number" then sample.free = math.min(sample.free or free, free) end
    end
    if stats.duration >= 0.45 then
        stats.fps, stats.interval = stats.frames/stats.duration, stats.duration/stats.frames
        stats.heap = p.heap()
        stats.frames, stats.duration = 0, 0
    end
    return 0
end

return App
