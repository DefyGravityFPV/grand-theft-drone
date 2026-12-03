local Arcade = {}
Arcade.__index = Arcade

local mathx = require("engine.mathx")
local Input = require("engine.input")
local HUD = require("ui.hud")
local cabinets = require("data.arcade")
local step = 1/60
local bossesPerChapter, reflexChapters = 9, 3
local reflexFinish, reflexSeedLimit = bossesPerChapter * reflexChapters, 100000000
local reflexReadTime = 0.60

local function currentStory(session, key)
    local story = session.reflexStory
    if not story or story.key ~= key then
        story = { key = key }
        session.reflexStory = story
    end
    return story
end

local function effectPriority(key)
    if key == "clear" or key == "hit" then return 3 end
    return string.sub(key, 1, 6) == "voice-" and 2 or 1
end

local function environment()
    return {
        assert = assert, error = error, ipairs = ipairs, next = next, pairs = pairs, pcall = pcall,
        rawequal = rawequal, rawget = rawget, rawset = rawset, getmetatable = getmetatable,
        setmetatable = setmetatable, select = select, tonumber = tonumber, tostring = tostring,
        type = type, math = math, string = string, table = table,
    }
end

local function loadModule(p, id, descriptor, prepared)
    local ok, chunk = pcall(p.loadArcade, descriptor.file, descriptor.size, prepared)
    if not ok or type(chunk) ~= "function" then return end
    local loaded, module = pcall(chunk, environment())
    if not loaded or type(module) ~= "table" or module.api ~= 1 or module.id ~= id
        or type(module.new) ~= "function" then return end
    return module
end

function Arcade.open(game, cabinet, serial)
    local p, pack = game.platform, cabinet.pack
    if not pack or not p.loadArcade then return end
    local reflex = cabinet.id == "bad-reflex"
    local encore = reflex and pack.segments and pack.segments.encore
    if encore and type(encore) ~= "table" then return end
    local module
    if not reflex then
        module = loadModule(p, cabinet.id, pack)
        if not module then return end
    end

    local host = { fill = p.fill, line = p.line, tri = p.tri, text = p.text, measure = p.measure }
    local nativeBitmaps = p.native and pack.nativeBitmaps
    local compactBitmaps = p.native and pack.compactBitmaps
    host.bitmap = function(key, x, y)
        local image = nativeBitmaps and nativeBitmaps[key] or pack.bitmaps[key]
        return image ~= nil and p.arcadeBitmap ~= nil
            and p.arcadeBitmap(image[1], x, y, image[2], image[3], image[4], compactBitmaps and compactBitmaps[key]) or false
    end
    local playfield = nativeBitmaps and nativeBitmaps.playfield
    if playfield and p.prepareArcadeBitmap then
        host.preparePlayfield = function()
            p.prepareArcadeBitmap(playfield[1], playfield[2], playfield[3])
        end
    end
    local seed = ((math.floor(p.now()*100) % 1000000) + game.state.playDeciseconds + serial*9719) % 2147483646+1
    local session = setmetatable({ game = game, cabinet = cabinet, module = module, host = host,
        reflex = reflex, reflexCheckpoint = reflex and (encore or pack.reflexCheckpoint == true),
        reflexEnd = encore and reflexFinish or bossesPerChapter,
        reflexTimed = p.native and reflex and pack.soundSeconds and pack.backdrops and p.arcadeAudioBusy ~= nil,
        encore = encore, random = mathx.random(seed), input = {}, phase = "ready", keysThrottle = 0.5 }, Arcade)
    if session.reflexTimed then
        host.storyElapsed = function(hold)
            local story = session.reflexStory
            if not story or not story.startedAt then return 0 end
            local now = p.now()
            local elapsed = math.floor(math.max(0, now-story.startedAt)*100+0.5)
            if elapsed >= hold and story.readyAt and now-story.readyAt >= reflexReadTime
                and not story.cue and not p.arcadeAudioBusy() then
                story.ended = true
                return hold
            end
            return math.min(elapsed, hold-1)
        end
    end
    if pack.backdrops and p.arcadeBackdrop then
        host.backdrop = function(key)
            local asset = pack.backdrops[key]
            local story
            if session.reflexTimed and session.phase == "run" and string.sub(key, 1, 6) == "story-" then
                story = currentStory(session, "scene-" .. string.sub(key, 7))
                story.startedAt = story.startedAt or p.now()
            end
            local started, complete
            if asset then
                started, complete = p.arcadeBackdrop(asset)
                if p.native and reflex then session.reflexLoading = started and not complete end
            end
            if story and (complete or not started) then story.readyAt = story.readyAt or p.now() end
            return started or false, complete
        end
    end
    host.play = function(key)
        if type(key) ~= "string" then return end
        local cue = pack.sounds[key]
        local sceneCue = string.sub(key, 1, 6) == "scene-"
        if session.reflexTimed and sceneCue then
            currentStory(session, key).cue = game.state.sound == 1 and cue and key or nil
        elseif not cue or game.state.sound ~= 1 then return
        elseif session.reflexTimed then
            local priority = effectPriority(key)
            if priority == 1 and p.arcadeAudioBusy() then return end
            if not session.reflexEffect or priority >= effectPriority(session.reflexEffect) then session.reflexEffect = key end
        elseif p.native and reflex and sceneCue then
            session.reflexCue = cue
        else
            p.play(cue)
        end
    end
    if encore then host.signalLabels = function() return session.signalLabels end end
    return session
end

function Arcade:releaseChapter(releaseWorld)
    self.run, self.module = nil, nil
    self.panelPhase, self.artReady, self.qrDrawn = nil, nil, nil
    self.reflexLoading, self.reflexCue, self.reflexStartingSave = nil, nil, nil
    self.reflexStory = nil
    local p = self.game.platform
    if p.stopArcadeAudio then p.stopArcadeAudio() end
    if p.releaseArcadeMedia then p.releaseArcadeMedia(releaseWorld)
    elseif collectgarbage then collectgarbage("collect") end
end

function Arcade:queueReflexStart()
    self:releaseChapter(true)
    self.reflexEffect = nil
    self.reflexStartFrom, self.phase = self.phase, "loadReflex"
end

function Arcade:start(prepared)
    local cabinet, state, p = self.cabinet, self.game.state, self.game.platform
    local keepPracticeHeight = cabinet.id == "flappy-drone" and self.phase == "ready"
    local record = state[cabinet.record]
    local checkpoint, seed, cleared, bank
    if self.reflex then
        cleared, bank, seed = state.arcadeReflexCleared or 0, state.arcadeReflexBank or 0, state.arcadeReflexSeed
        local complete = cleared >= self.reflexEnd
        if complete and self.phase == "ready" then
            self.phase = self.encore and "complete" or "chapterClear"
            self.level, self.score = self.reflexEnd, bank
            return
        end
        self.reflexReplay = not self.encore and complete
        if complete or not self.reflexCheckpoint or not seed or seed == 0 then
            cleared, bank, seed = 0, 0, self.random(reflexSeedLimit)
        end
        self.chapter = cleared // bossesPerChapter + 1
        self.reflexSeed, self.replayBank = seed, 0
        if self.reflexCheckpoint then
            checkpoint = { chapter = self.chapter, boss = cleared % bossesPerChapter + 1, score = bank }
        end
        if not prepared then self:releaseChapter() end
        self.module = loadModule(p, cabinet.id, self.chapter == 1 and cabinet.pack or self.encore, prepared)
    elseif cabinet.art and p.releaseArt then
        p.releaseArt()
    end
    self.panelPhase, self.artReady = nil, nil
    self.bestAtStart, self.newBest = record, nil
    if cabinet.goal then self.host.bestLevel = record else self.host.bestScore = record end
    if not self.module then
        self.phase = "fault"
        return
    end
    if not seed then seed = self.random(2147483646) end
    local ok, run
    if checkpoint then ok, run = pcall(self.module.new, self.host, seed, checkpoint)
    else ok, run = pcall(self.module.new, self.host, seed) end
    if not ok or type(run) ~= "table" or type(run.step) ~= "function" or type(run.draw) ~= "function" then
        self.phase, self.run = "fault", nil
        if self.reflex then self:releaseChapter() end
        return
    end
    self.run, self.phase, self.debt, self.action = run, "run", 0, false
    self.level, self.score = cleared or 0, bank or 0
    self.signalState, self.signalLabels, self.pendingLane = nil, nil, nil
    if not keepPracticeHeight then self.keysThrottle, self.heightByDpad = 0.5, nil end
    self.markEarned, self.crewEarned = nil, nil
    if self.encore then self.signalState = {} end
    if self.reflexCheckpoint and not self.reflexReplay then
        state.arcadeReflexCleared, state.arcadeReflexBank = cleared, bank
        local started = state.arcadeReflexSeed ~= seed
        state.arcadeReflexSeed = seed
        self.progressDirty = self.progressDirty or started
        if prepared then self.reflexStartingSave = self.progressDirty
        else self:bank() end
    end
end

function Arcade:bank(force)
    local g, cabinet = self.game, self.cabinet
    local state, earned = g.state, self.level or 0
    local mark = cabinet.goal and earned >= cabinet.goal and state.arcadeCred & cabinet.cred == 0
    local value = self.reflexReplay and self.replayBank
        or self.reflexCheckpoint and state.arcadeReflexBank or cabinet.goal and earned or (self.score or 0)
    local improved = value > state[cabinet.record]
    if not (improved or mark or self.unsaved or self.progressDirty) then self.reflexBankPending = nil; return end
    if self.reflexTimed and not force and g.platform.arcadeAudioBusy() then
        self.reflexBankPending = true
        return
    end
    self.reflexBankPending = nil
    if improved then state[cabinet.record] = value end
    if mark then state.arcadeCred = state.arcadeCred | cabinet.cred end
    self.unsaved = not g:checkpoint()
    self.progressDirty = nil
    if mark then
        if cabinets.crewGate and state.arcadeCred == 3 then self.crewEarned = true end
        self.markEarned = true
    end
end

local function metric(n)
    if type(n) ~= "number" then return false end
    local integer = math.tointeger(n)
    return integer and integer >= 0 and integer <= 1000000
end

local function throttlePosition(position, heightKeys, analog, dt)
    if heightKeys then return mathx.clamp(position-heightKeys*dt*1.2, 0, 1) end
    return analog
end

function Arcade:advance(raw, dt, dead, invert)
    local platform = self.game.platform
    if self.phase == "loadReflex" then
        if self.reflexTimed and platform.arcadeAudioBusy() then return end
        self.phase, self.reflexStartFrom = self.reflexStartFrom, nil
        self:start(true)
        return
    end
    if self.reflexStartingSave or self.reflexBankPending then
        if self.reflexTimed and platform.arcadeAudioBusy() then return end
        self.reflexStartingSave = nil
        self:bank()
        return
    end
    if self.reflexTimed and not platform.arcadeAudioBusy() then
        local story, cue = self.reflexStory, self.reflexEffect
        if cue then self.reflexEffect = nil
        elseif story and story.readyAt then cue, story.cue = story.cue, nil end
        if cue then
            local pack = self.cabinet.pack
            -- Bank any completed encounter before opening its sound file.
            platform.play(pack.sounds[cue], pack.soundSeconds[cue])
            return
        end
    end
    if self.reflexLoading then return end
    if self.reflexCue then
        platform.play(self.reflexCue)
        self.reflexCue = nil
        return
    end
    if self.phase == "loadPlayfield" then
        self.host.preparePlayfield()
        self.phase = "ready"
        self:start()
        return
    end
    local practicing = self.phase == "ready" and self.cabinet.id == "flappy-drone"
    if self.phase ~= "run" and not practicing then
        if raw.action then
            if self.phase == "chapterClear" then self.phase = "standalone"
            elseif self.phase ~= "fault" then
                if self.reflex and platform.native then self:queueReflexStart()
                else self:start() end
            end
        end
        return
    end
    local input = self.input
    local x, y, dz = raw.x, raw.y, raw.z
    local signals = self.encore and self.chapter > 1
    if platform.arcadeAxes then x, y, dz = platform.arcadeAxes(raw) end
    x, y = Input.axis(x, 0, dead), Input.axis(y, 0, dead)
    dz = dz or 0
    local heightKeys = raw.digital and not raw.springless and y
    if signals and platform.arcadeSignals then
        local auxX, auxY, lane, labels = platform.arcadeSignals(raw, dead, self.signalState)
        input.auxX, input.auxY = auxX, auxY
        self.pendingLane = self.pendingLane or lane
        self.signalLabels = labels
    elseif raw.device == "gamepad" and not signals then
        local lx, ly = Input.axis(raw.yaw, 0, dead), -Input.axis(dz, 0, dead)
        if lx*lx+ly*ly > x*x+y*y then x, y = lx, ly end
        local dx, dy = raw.dpadX or 0, raw.dpadY or 0
        if dx ~= 0 or dy ~= 0 then x, y = dx, dy end
        if self.cabinet.id == "flappy-drone" then
            if dy ~= 0 then self.heightByDpad = true
            elseif math.abs(dz) > dead then self.heightByDpad = nil end
            if self.heightByDpad then heightKeys = dy end
        end
    end
    local direction = raw.device ~= "gamepad" and invert and -1 or 1
    local analog = mathx.clamp((dz*direction+1)*0.5, 0, 1)
    dt = mathx.clamp(dt, 0, 0.10)
    if practicing then
        self.keysThrottle = throttlePosition(self.keysThrottle, heightKeys, analog, dt)
        if raw.action then
            if self.host.preparePlayfield then
                -- The ready frame stays onscreen while art is released, then the
                -- playfield opens on its own callback before the launch sound.
                if platform.releaseArt then platform.releaseArt() end
                self.phase = "loadPlayfield"
            else
                self:start()
            end
        end
        return
    end
    input.x, input.y = mathx.axes(x, y)
    self.debt = self.debt+dt
    self.action = self.action or raw.action
    while self.debt >= step do
        self.debt = self.debt-step
        self.keysThrottle = throttlePosition(self.keysThrottle, heightKeys, analog, step)
        input.throttle = self.keysThrottle
        input.action, self.action = self.action == true, false
        input.lane, self.pendingLane = self.pendingLane, nil
        local story = self.reflexStory
        local ok, level, score, finished = pcall(self.run.step, self.run, step, input)
        local state = self.game.state
        local chapterEnd = self.reflex and self.chapter * bossesPerChapter
        local scoreFloor = self.reflexReplay and self.replayBank or state.arcadeReflexBank
        if not ok or not metric(level) or not metric(score) or type(finished) ~= "boolean"
            or self.reflex and (level < self.level or level > self.level + 1 or level > chapterEnd)
            or self.reflexCheckpoint and score < scoreFloor then
            self.phase, self.run = "fault", nil
            if self.reflex then self:releaseChapter() end
            return
        end
        local chapterCleared = finished and level == chapterEnd
        if self.reflexReplay and level > self.level then self.replayBank = score end
        if self.reflex and not self.reflexReplay and level > state.arcadeReflexCleared
            and (chapterCleared or self.reflexCheckpoint and level < self.reflexEnd) then
            state.arcadeReflexCleared, state.arcadeReflexBank, state.arcadeReflexSeed = level, score, self.reflexSeed
            self.progressDirty = true
        end
        self.level = math.max(self.level, level)
        self.score = self.reflexCheckpoint and score or math.max(self.score, score)
        local cabinet = self.cabinet
        if finished or self.progressDirty
            or cabinet.goal and self.level >= cabinet.goal and state.arcadeCred & cabinet.cred == 0 then
            self:bank()
        end
        if finished then
            self.newBest = state[cabinet.record] > self.bestAtStart
            if chapterCleared then
                self.phase = not self.encore and "chapterClear"
                    or self.chapter == reflexChapters and "complete" or "intermission"
                self:releaseChapter()
            else
                self.phase = "result"
                if self.reflexCheckpoint then self:releaseChapter()
                elseif not cabinet.direct then self.run = nil end
            end
            return
        end
        if self.reflexStory ~= story or story and (story.ended or story.cue) or self.reflexCue then
            -- Present the next card or the first fight frame before another simulation tick.
            if self.reflexStory == story and story and story.ended then self.reflexStory = nil end
            self.debt = 0
            return
        end
    end
end

local function noBackdrop() end

local function drawThrottleCheck(p, throttle, accent, paper)
    local center, top, bottom = 447, 63, 219
    p.fill(432, 52, 31, 178, 0x101820)
    p.fill(center, top, 1, bottom-top+1, 0x405367)
    for i = 0, 4 do p.fill(center-4, top+i*39, 9, 1, 0x62778b) end
    local y = math.floor(bottom-(bottom-top)*throttle+0.5)
    p.fill(center-9, y-4, 6, 2, paper)
    p.fill(center+4, y-4, 6, 2, paper)
    p.line(center-6, y-3, center, y+2, accent)
    p.line(center+7, y-3, center+1, y+2, accent)
    p.fill(center-3, y-1, 8, 5, accent)
end

local reflexEndings = {
    { "finish-fuse", "story-city", "THE SUN IS HOME", "You returned the last fuse.", 0xffc078, 0x301d38 },
    { "finish-bell", "encore-bellmouth", "TIME MOVES AGAIN", "You rang the city into the next hour.", 0x8af5df, 0x132840 },
    { "finish-dawn", "encore-teeth", "THE CITY WAKES", "You brought both cities out of rehearsal.", 0xffc7a4, 0x25213e },
}

local function drawReflexTransition(self, p, controls, tr, back)
    local complete, lost = self.phase == "complete", self.phase == "result"
    local chapter = complete and 3 or self.chapter or 1
    local card = reflexEndings[chapter]
    local ink, paper, muted = 0x0c0d17, 0xfff1df, 0xc4bed0
    local accent, sky = lost and 0xff908e or card[5], card[6]
    if not (self.host.backdrop and self.host.backdrop(card[lost and 2 or 1])) then
        p.fill(0, 0, 480, 320, sky)
        for i = 0, 17 do
            local x, y = i * 28, 92 + (i * 47) % 75
            p.fill(x, y, 24, 208 - y, ink)
            p.tri(x, y, x + 24, y, x + 12, y - 21, ink)
            p.fill(x + 10, y + 11, 3, 8, accent)
        end
        p.tri(272, 158, 412, 158, 359, 31, accent)
        p.tri(282, 154, 400, 154, 359, 42, sky)
        p.fill(355, 98, 6, 36, accent)
    end
    local status = lost and "Checkpoint held" or complete and "Campaign complete" or "Chapter complete"
    p.fill(13, 12, 188, 25, ink)
    p.fill(13, 12, 3, 25, accent)
    HUD.wrap(p, 24, 18, string.format("%02d   %s", chapter, tr(status)), 170, 14, accent, "small", 1)
    p.fill(12, 176, 321, 92, ink)
    p.fill(12, 176, 321, 2, accent)
    local title = tr(lost and "OUT OF HITS" or card[3])
    local size = p.measure(title, "adDisplay") <= 303 and "adDisplay" or "heading"
    HUD.wrap(p, 23, 183, title, 303, 32, paper, size, 1)
    local story = lost and "Retry this boss. Earlier wins are safe." or card[4]
    HUD.wrap(p, 24, 218, tr(story), 301, 13, muted, "small", 2)
    local state = self.game.state
    local cleared = self.reflexReplay and self.level or math.min(state.arcadeReflexCleared, self.reflexEnd)
    local count = self.encore and "%d of 27 bosses cleared" or "%d of 9 bosses cleared"
    local score = self.reflexReplay and self.replayBank or state.arcadeReflexBank
    HUD.wrap(p, 24, 247, string.format(tr(count), cleared), 200, 14, accent, "small", 1)
    HUD.wrap(p, 223, 247, string.format(tr("Score: %d"), score), 104, 14, paper, "small", 1)
    p.fill(0, 274, 480, 46, ink)
    p.fill(344, 245, 122, 22, ink)
    for i = 1, self.reflexEnd do
        local x = 350 + (i - 1) * 4 + ((i - 1) // 9) * 2
        p.fill(x, 253, 3, 6, i <= cleared and accent or 0x3d3b4d)
    end
    p.fill(16, 281, 286, 31, accent)
    local prompt = lost and "%s - Retry" or complete and "%s - Replay from Chapter 1" or "%s - Next chapter"
    HUD.wrap(p, 26, 288, string.format(tr(prompt), controls.action), 262, 16, ink, "normal", 1)
    local exit = self.unsaved and tr("SAVE WRITE FAILED") or back
    HUD.wrap(p, 317, 283, exit, 146, 13, muted, "small", 2)
end

local function drawReflexHandoff(self, p, controls, tr, back)
    local standalone = self.phase == "standalone"
    local link = standalone and require("data.bad_reflex_qr")
    local key = standalone and "cabinet-standalone" or "cabinet-last-fuse"
    local ink, paper, muted = 0x100e19, 0xffefda, 0xd7c7d1
    local accent = standalone and 0xf88b8c or 0xffbd77
    local art, complete
    if self.host.backdrop then art, complete = self.host.backdrop(key) end
    if art then
        if standalone and p.native then
            if not complete then self.qrDrawn = nil
            elseif not self.qrDrawn then
                -- The packed image has a QR. Snap a fresh symbol to the native LCD grid.
                p.fill(319, 83, 130, 125, 0xffffff)
                HUD.drawQR(p, link.modules, 384, 146, 123)
                self.qrDrawn = true
            end
        end
    else
        p.fill(0, 0, 480, 320, standalone and 0x301a2d or 0x392137)
        p.tri(0, 0, 480, 0, 478, 248, 0x211826)
        p.line(0, 255, 480, 98, accent)
        p.fill(13, 16, standalone and 246 or 425, 250, ink)
        p.fill(13, 16, 3, 250, accent)
        if standalone then
            HUD.wrap(p, 25, 27, "BAD REFLEX", 218, 15, accent, "small", 1)
            p.text(25, 58, tr("CHAPTER 2"), paper, "small")
            HUD.wrap(p, 25, 75, tr("The Hour That Wouldn't End"), 218, 16, accent, "normal", 2)
            HUD.wrap(p, 25, 112, tr("Four switches. One looping second."), 218, 13, muted, "small", 2)
            p.text(25, 151, tr("CHAPTER 3"), paper, "small")
            HUD.wrap(p, 25, 168, tr("The City Inside the Fuse"), 218, 16, accent, "normal", 2)
            HUD.wrap(p, 25, 202, tr("Steer the spark. Answer the city."), 218, 13, muted, "small", 3)
            HUD.drawQR(p, link.modules, 366, 143, 188)
            HUD.wrap(p, 279, 241, tr("SCAN FOR THE FULL GAME"), 194, 13, paper, "small", 2)
        else
            HUD.wrap(p, 28, 34, tr("CHAPTER 1 COMPLETE"), 388, 16, accent, "normal", 2)
            HUD.wrap(p, 28, 76, tr("THE CABINET GOES DARK"), 388, 28, paper, "adDisplay", 2)
            HUD.wrap(p, 28, 149, tr("You brought back the dawn. The cabinet only had one reel."), 388, 19, muted, "normal", 3)
            HUD.wrap(p, 28, 222, tr("Continue in standalone Bad Reflex."), 388, 19, accent, "normal", 2)
        end
    end
    p.fill(0, 275, 480, 45, ink)
    p.fill(16, 293, 448, 1, 0x534056)
    local detail = link and string.sub(link.url, 9) or string.format(tr("Score: %d"), self.score)
    local detailSize = p.measure(detail, "small") <= 448 and "small" or "tiny"
    p.text((480-p.measure(detail, detailSize))/2, 278, detail, accent, detailSize)
    local nextAction = tr(standalone and "Replay" or "Continue")
    HUD.wrap(p, 16, 298, HUD.actionPrompt(controls.action, nextAction), 254, 11, paper, "small", 2)
    local exit = self.unsaved and tr("SAVE WRITE FAILED") or back
    local width = p.measure(exit, "small")
    HUD.wrap(p, math.max(272, 464-width), 298, exit, 192, 11, muted, "small", 2)
end

function Arcade:draw(p, controls)
    if self.phase == "loadPlayfield" or self.reflexStartingSave or self.reflexBankPending then return end
    local story = self.reflexStory
    if story and not story.readyAt and (self.reflexEffect or p.arcadeAudioBusy()) then return end
    local function tr(key)
        local value = p.tr and p.tr(key) or key
        return (not p.canRenderText or p.canRenderText(value)) and value or key
    end
    local cabinet, phase = self.cabinet, self.phase
    local flappy = cabinet.id == "flappy-drone"
    local paper, accent, muted = 0xfff1d6, cabinet.color, 0xb8bec1
    local result = phase == "result"
    local back = string.format(tr("%s - Back to bar"), controls.back)
    if phase == "chapterClear" or phase == "standalone" then
        drawReflexHandoff(self, p, controls, tr, back)
        return
    end
    if self.reflexCheckpoint and (phase == "intermission" or phase == "complete" or result) then
        drawReflexTransition(self, p, controls, tr, back)
        return
    end
    if self.run then
        if pcall(self.run.draw, self.run) then
            if self.reflexLoading then
                local hint = tr("Loading artwork...") .. "  |  " .. back
                local width, heights = p.measure(hint, "tiny"), p.adTextHeight
                local y = math.max(302, 288+math.ceil(heights and heights.small or 12))
                -- The producer repaints this caption margin, clearing the hint when the art finishes.
                if width <= 426 and y+(heights and heights.tiny or 12) <= 316 then
                    p.text(454-width, y, hint, muted, "tiny")
                end
            end
            if result then
                p.fill(16, 260, 448, 47, 0x101820)
                HUD.wrap(p, 27, 267, string.format(tr("%s - Retry"), controls.action), 420, 14, accent, "normal", 1)
                HUD.wrap(p, 27, 288, back, 420, 12, paper, "small", 1)
            end
            return
        end
        self.phase, self.run = "fault", nil
        if self.reflex then self:releaseChapter() end
        phase = "fault"
    end
    if phase == "fault" or phase == "loadReflex" then
        p.fill(0, 0, 480, 320, 0x101820)
        HUD.wrap(p, 22, 32, cabinet.title, 432, 24, accent, "heading", 1)
        local detail = phase == "fault" and "Cabinet unavailable." or "Loading artwork..."
        HUD.wrap(p, 22, 127, tr(detail), 432, 16, paper, "normal", 2)
        HUD.wrap(p, 22, 289, back, 432, 14, muted, "small", 2)
        return
    end

    local art = cabinet.art .. (result and self.newBest and "_top_score" or "_hero")
    local streaming = p.prepareArt ~= nil
    if not streaming or self.panelPhase ~= phase then
        p.fill(0, 0, 480, 320, 0x101820)
        p.fill(246, 10, 224, 300, 0x222d3e)
        p.fill(246, 10, 3, 300, accent)
        self.panelPhase = phase
    end
    if streaming and not self.artReady then
        self.artReady = p.prepareArt(art, art .. "_sd", 250, 10, noBackdrop)
        if self.artReady then
            p.presentArt()
            p.releaseArt()
        end
    elseif not streaming then
        p.bitmap(art, 250, 10, 100)
    end

    local function text(y, value, size, color)
        local line = size == "heading" and 23 or size == "normal" and 17 or 14
        if size == "heading" and p.measure(value, size) > 216 then size, line = "normal", 17 end
        return y+line*HUD.wrap(p, 20, y, value, 216, line, color or paper, size, 2)
    end
    p.fill(8, 10, 232, 300, 0x101820)
    p.fill(20, 12, 46, 2, accent)
    text(23, cabinet.title, "heading", paper)
    local club = result and self.level >= cabinets.houseLevel
    local status = self.newBest and tr("New personal best") or club and string.format(tr("Level %d Club"), cabinets.houseLevel)
        or tr(result and "Run complete" or "Free play")
    local y = text(53, status, "small", accent)+4
    if result then
        y = text(y, string.format(tr(flappy and "Gaps cleared: %d" or "Level reached: %d"), self.level), "heading")+1
    end
    y = text(y, string.format(tr("Your best: %d"), self.game.state[cabinet.record]), "small")+1
    local goal = flappy and "Crew mark: %d gaps" or "Crew mark: level %d"
    y = text(y, string.format(tr(goal), cabinet.goal), "small", accent)+1
    if not result or club and self.newBest then
        local label = result and "Level %d Club" or "House challenge: level %d"
        y = text(y, string.format(tr(label), cabinets.houseLevel), "small", muted)
    end

    local boardTop = math.max(132, y+5)
    p.fill(20, boardTop-4, 216, 1, 0x405367)
    local scoreLine = math.max(14, math.ceil(p.adTextHeight and p.adTextHeight.small or 0))
    y = math.max(boardTop+scoreLine+1, text(boardTop, tr("House scores"), "small", muted)+1)
    for i, entry in ipairs(cabinet.standings) do
        local rank, value = i .. ".", tostring(entry[2])
        local color = i == 1 and accent or paper
        p.text(20, y, rank, muted, "small")
        p.text(43, y, entry[1], color, "small")
        p.text(232-p.measure(value, "small"), y, value, color, "small")
        y = y+scoreLine
    end
    if result then
        local earned = self.crewEarned and "Vanny's crew is in." or self.markEarned and "Crew mark earned."
        if earned then
            p.fill(250, 281, 220, 29, 0x101820)
            HUD.wrap(p, 259, 285, tr(earned), 203, scoreLine, accent, "small", 1)
        end
    else
        p.fill(250, 249, 220, 61, 0x101820)
        if flappy then
            drawThrottleCheck(p, self.keysThrottle, accent, paper)
            HUD.wrap(p, 259, 253, tr("Throttle check"), 203, scoreLine, accent, "small", 1)
            local movement = controls.device == "keyboard" and "W/S - Set height"
                or controls.device == "gamepad" and "Left stick / D-pad - Set height" or "Left stick up/down - Set height"
            HUD.wrap(p, 259, 253+scoreLine, tr(movement), 203, scoreLine, paper, "small", 2)
        else
            local movement = controls.device == "keyboard" and "WASD - Move"
                or controls.device == "gamepad" and "Either stick - Move" or "Right stick - Move"
            local rows = HUD.wrap(p, 259, 253, tr(movement), 203, scoreLine, paper, "small", 2)
            local help = string.format(tr("%s - Use bomb"), controls.action)
            HUD.wrap(p, 259, 253+rows*scoreLine, help, 203, scoreLine, muted, "small", 3-rows)
        end
    end
    p.fill(20, 266, 216, 23, accent)
    local prompt = string.format(tr(result and "%s - Retry" or "%s - Start"), controls.action)
    local size = p.measure(prompt, "normal") <= 200 and "normal" or "small"
    HUD.wrap(p, 28, 269, prompt, 200, 15, 0x101820, size, 1)
    text(294, back, "small", muted)
end

return Arcade
