local cfg = require("config")
local clamp = require("engine.mathx").clamp
local definitions = require("data.missions")
local MissionHistory = require("gameplay.mission_history")
local expansion = require("data.expansion")
local jobMask = expansion.jobMask
local Loadout = require("gameplay.loadout")
local drones = require("data.content").drones
local vehicles = require("data.vehicles")
local encounters = require("data.encounters")
local licensing = require("data.part107")
local Auth = require("engine.save_auth")
local Preferences = require("engine.preferences")
local Progress = require("engine.content_progress")
local branchCount = #definitions.branches
local mavixJobCount = #definitions.mavixTracks
local Save = {}
Save.__index = Save

local schema = 35
Save.maxTextBytes = 6144
local introducedMask = 2147483647
-- Keep legacy bike coordinate and preference indexes reserved in sealed saves.
local fields = {
    "cash", "subs", "story", "x", "y", "inside", "bikeX", "bikeY", "mounted",
    "time", "job", "jobPaid", "equipped", "whoop", "cine", "freestyle",
    "battery", "speed", "range", "wear", "whoopColor", "cineColor", "freestyleColor",
    "dead", "neutral", "invertZ", "wide", "fx", "sound", "haptic", "fov",
    "density", "detail", "mapping", "launchMapping", "mapMapping",
    "language", "units", "music", "introduced", "clips", "bestRadness", "parkTalk", "teamBest", "devTalk", "parkPaid",
    "packJob", "packPaid", "mallBrief", "mallWins", "track", "jbDemo",
    "expAccepted", "expDone", "expEvidence", "courier", "courierPaid", "courierTicks", "playgroundTalk", "flowTalk",
    "bashTalk", "clubTalk", "crawlerTalk", "racePitTalk", "talkTrack",
    "teamCircuitBest", "meadowBest", "rcBrief", "rcCarBest", "rcPlaneBest", "faaCase",
    "rcSprintBest", "rcCrawlerBest", "rcRidgeBest",
    "rcBreakwaterBest", "rcSprintMedal",
    "careerSponsors", "reelMask", "careerFinalRad", "outfit",
    "alderBest", "invitationalBest", "jamBest", "jbInviteBest",
    "domeHeatBest", "domeSemiBest", "domeFinalBest",
}
for i = 1, 12 do fields[#fields+1] = Loadout.fields[i] end
fields[#fields+1] = "vehicleSeen"
fields[#fields+1] = "stormVisit"
fields[#fields+1] = "recordsJob"
fields[#fields+1] = "foodJob"
fields[#fields+1] = "foodPaid"
fields[#fields+1] = "faaCard"
fields[#fields+1] = "sidewalkStop"
fields[#fields+1] = "golfBest"
fields[#fields+1] = "redTagBest"
fields[#fields+1] = "foodCourtBest"
fields[#fields+1] = "partCert"
fields[#fields+1] = "examRetry"
fields[#fields+1] = "beerTalk"
fields[#fields+1] = "benchJobs"
fields[#fields+1] = "pilotIntroSeen"
fields[#fields+1] = "chargeJobs"
fields[#fields+1] = "borrowedGear"
fields[#fields+1] = "hangarTalk"
fields[#fields+1] = "tessSeen"
fields[#fields+1] = "controlCardsSeen"
fields[#fields+1] = "elliotSeen"
fields[#fields+1] = "playDeciseconds"
for i = 13, #Loadout.fields do fields[#fields+1] = Loadout.fields[i] end
for _, key in ipairs({ "mavix", "mavixColor", "mavixCompleted", "mavixAccepted", "mavixReadyAt", "mavixDebrief", "grahamSeen" }) do
    fields[#fields+1] = key
end
fields[#fields+1] = "parkMotionTalk"
fields[#fields+1] = "parkBuildTalk"
fields[#fields+1] = "blunteSeen"
fields[#fields+1] = "bikeLesson"
fields[#fields+1] = "pinwheelSeen"
fields[#fields+1] = "pinwheelTalk"
fields[#fields+1] = "venueSeen"
fields[#fields+1] = "venueSeenMore"
fields[#fields+1] = "venueSeenMissions"
fields[#fields+1] = "storyBreak"
fields[#fields+1] = "storyBreakUntil"
fields[#fields+1] = "storyBreakActivity"
fields[#fields+1] = "shortcutLessons"
fields[#fields+1] = "shortcutPending"
fields[#fields+1] = "qualifyingClips"
fields[#fields+1] = "clipCityBest"
fields[#fields+1] = "clipParkBest"
fields[#fields+1] = "clipSkateBest"
fields[#fields+1] = "clipHarborBest"
fields[#fields+1] = "workOrdersUsed"
fields[#fields+1] = "workOrdersAway"
fields[#fields+1] = "workOrderSeed"
fields[#fields+1] = "workOrderFaults"
fields[#fields+1] = "examSeed"
fields[#fields+1] = "examAnswers"
local arcadeFields = { "arcadeUltra", "arcadeFlappy", "arcadeReflex", "arcadeCred" }
for _, key in ipairs(arcadeFields) do fields[#fields+1] = key end
local reflexFields = { arcadeReflexCleared = true, arcadeReflexSeed = true, arcadeReflexBank = true }
fields[#fields+1] = "arcadeReflexCleared"
fields[#fields+1] = "arcadeReflexSeed"
fields[#fields+1] = "arcadeReflexBank"

function Save.defaults(map)
    local state = {
        cash = cfg.startingCash, subs = 0, story = 1, x = map.spawn[1], y = map.spawn[2],
        inside = 0, mounted = 0, bikeLesson = 0,
        time = 17*60, job = 0, jobPaid = 0, equipped = 1,
        whoop = 0, cine = 0, freestyle = 0, battery = 0, speed = 0, range = 0, wear = 0,
        whoopColor = 0, cineColor = 0, freestyleColor = 0,
        introduced = 0, parkPaid = 0,
        clips = 0, bestRadness = 0, parkTalk = 0, teamBest = 0, devTalk = 0,
        qualifyingClips = 0, clipCityBest = 0, clipParkBest = 0, clipSkateBest = 0, clipHarborBest = 0,
        packJob = 0, packPaid = 0, mallBrief = 0, mallWins = 0, track = 0,
        jbDemo = 0, expAccepted = 0, expDone = 0, expEvidence = 0,
        courier = 0, courierPaid = 0, courierTicks = 0,
        playgroundTalk = 0, flowTalk = 0, bashTalk = 0, clubTalk = 0, crawlerTalk = 0, racePitTalk = 0, beerTalk = 0,
        teamCircuitBest = 0, meadowBest = 0,
        rcBrief = 0, rcCarBest = 0, rcPlaneBest = 0, faaCase = 0,
        rcSprintBest = 0, rcCrawlerBest = 0, rcRidgeBest = 0,
        rcBreakwaterBest = 0, rcSprintMedal = 0,
        careerSponsors = 0, reelMask = 0, careerFinalRad = 0, outfit = 1,
        alderBest = 0, invitationalBest = 0, jamBest = 0, jbInviteBest = 0,
        domeHeatBest = 0, domeSemiBest = 0, domeFinalBest = 0, vehicleSeen = 0, stormVisit = 0, recordsJob = 0,
        foodJob = 0, foodPaid = 0, faaCard = 0, sidewalkStop = 0, golfBest = 0, redTagBest = 0, foodCourtBest = 0,
        partCert = 0, examRetry = 0, examSeed = 0, examAnswers = 0,
        benchJobs = 0, pilotIntroSeen = 0, chargeJobs = 0, borrowedGear = 0,
        workOrdersUsed = 0, workOrdersAway = 0, workOrderSeed = 0, workOrderFaults = 0,
        hangarTalk = 0, tessSeen = 0, controlCardsSeen = 0, elliotSeen = 0, playDeciseconds = 0,
        mavix = 0, mavixColor = 0, mavixCompleted = 0, mavixAccepted = 0, mavixReadyAt = 0, mavixDebrief = 0, grahamSeen = 0,
        parkMotionTalk = 0, parkBuildTalk = 0, blunteSeen = 0,
        pinwheelSeen = 0, pinwheelTalk = 0,
        venueSeen = 0, venueSeenMore = 0, venueSeenMissions = 0,
        storyBreak = 0, storyBreakUntil = 0, storyBreakActivity = 0,
        shortcutLessons = 0, shortcutPending = 0,
        arcadeUltra = 0, arcadeFlappy = 0, arcadeReflex = 0, arcadeCred = 0,
        arcadeReflexCleared = 0, arcadeReflexSeed = 0, arcadeReflexBank = 0,
        missionHistory = "", contentProgress = {},
    }
    for _, key in ipairs(Loadout.fields) do state[key] = 0 end
    return Preferences.apply(state)
end

local function fingerprint(body)
    local value = 137
    for i = 1, #body do value = (value*31 + string.byte(body, i)) % 65521 end
    return value
end

local function rounded(value)
    return math.tointeger(value) or math.floor(value+0.5)
end

local function historyText(state, version)
    local journal = state.missionHistory
    if version >= 29 and MissionHistory.valid(journal, version) then return journal end
    return ""
end

local legacyTrackingFields = { track = true, talkTrack = true }

local function includeField(state, key, version, omitPreferences)
    return state[key] ~= nil and not (omitPreferences and Preferences.keys[key])
        and not (version >= 30 and legacyTrackingFields[key]) and not (version < 35 and reflexFields[key])
end

function Save.encode(state, sequence, version, omitPreferences, trackOverride)
    version = version or schema
    local lines = { "GTD", "schema=" .. version, "build=" .. cfg.version, "seq=" .. sequence }
    for _, key in ipairs(fields) do
        if includeField(state, key, version, omitPreferences) then
            lines[#lines+1] = key .. "=" .. rounded(state[key])
        end
    end
    local journal = historyText(state, version)
    if journal ~= "" then lines[#lines+1] = "missionHistory=" .. journal end
    if version >= 30 then
        local progress = Progress.encode(state.contentProgress)
        if not progress then return nil end
        if progress ~= "" then lines[#lines+1] = "contentProgress=" .. progress end
        local trackId = trackOverride or definitions.trackingId(state.track)
        if trackId ~= "" then lines[#lines+1] = "trackContent=" .. trackId end
    end
    local body = table.concat(lines, "\n") .. "\n"
    return body .. "check=" .. fingerprint(body) .. "\n"
end

function Save.decode(payload, map, authenticated)
    if type(payload) ~= "string" or #payload > Save.maxTextBytes then return nil end
    local body, check = string.match(payload, "^(GTD\n.*\n)check=(%d+)\n$")
    if not body or tonumber(check) ~= fingerprint(body) then return nil end

    local sequence = tonumber(string.match(body, "\nseq=(%d+)\n"))
    local version = tonumber(string.match(body, "\nschema=(%d+)\n"))
    if version and version > schema then return nil, nil, true end
    if not sequence or sequence > 100000000 or not version or version < 1 then return nil end

    local entries = {}
    for key, number in string.gmatch(body, "([%a]+)=([%-]?%d+)\n") do
        local value = tonumber(number)
        local maximum = key == "introduced" and introducedMask
            or (key == "expDone" or key == "expAccepted") and jobMask or 100000000
        if value and value >= -100000000 and value <= maximum then entries[key] = value end
    end
    if version < 23 then
        local previousWorkshopKey = "do" .. "veVisit"
        entries.stormVisit = entries.stormVisit or entries[previousWorkshopKey]
    end
    entries.bikeX, entries.bikeY = nil, nil
    local state = Save.defaults(map)
    for _, key in ipairs(fields) do
        if entries[key] and not (version >= 30 and legacyTrackingFields[key]) then state[key] = entries[key] end
    end
    for key in pairs(Preferences.keys) do
        if entries[key] ~= nil then state.legacyPreferences = true; break end
    end
    if state.legacyPreferences and entries.music == nil then state.music = 0 end
    state.story = clamp(state.story, 1, 5)
    state.cash = clamp(state.cash, 0, 100000000)
    state.subs = clamp(state.subs, 0, 100000000)
    state.playDeciseconds = clamp(state.playDeciseconds, 0, 100000000)
    for _, key in ipairs(arcadeFields) do state[key] = clamp(state[key], 0, key == "arcadeCred" and 3 or 1000000) end
    local cleared, seed, bank = entries.arcadeReflexCleared, entries.arcadeReflexSeed, entries.arcadeReflexBank
    if not (authenticated and version >= 35 and cleared and cleared >= 0 and cleared <= 27
        and seed and seed > 0 and seed <= 100000000 and bank and bank >= 0 and bank <= 1000000
        and (cleared > 0 or bank == 0)) then
        state.arcadeReflexCleared, state.arcadeReflexSeed, state.arcadeReflexBank = 0, 0, 0
    end
    state.dead = clamp(state.dead, 5, 30)
    state.neutral = clamp(state.neutral, -85, 85)
    state.equipped = clamp(state.equipped, 1, #drones)
    state.mavix = state.mavix == 1 and 1 or 0
    if state.equipped == 4 and state.mavix == 0 then state.equipped = 1 end
    state.mavixCompleted = clamp(state.mavixCompleted, 0, mavixJobCount)
    state.mavixDebrief = clamp(state.mavixDebrief, 0, state.mavixCompleted)
    state.mavixAccepted = state.mavixAccepted == 1 and state.mavixCompleted < mavixJobCount and state.mavix == 1 and 1 or 0
    state.mavixReadyAt = clamp(state.mavixReadyAt, 0, math.min(100000000, state.playDeciseconds+1200))
    state.grahamSeen = state.grahamSeen == 1 and 1 or 0
    state.mapping = clamp(state.mapping, 1, #cfg.radioSwitches)
    state.launchMapping = clamp(state.launchMapping, 1, #cfg.radioSwitches)
    state.mapMapping = clamp(state.mapMapping, 1, #cfg.radioSwitches)
    state.density = clamp(state.density, 0, 2)
    state.detail = clamp(state.detail, 0, 2)
    state.wear = clamp(state.wear, 0, 99)
    state.job = clamp(state.job, 0, 2)
    local lastRoom = version >= 25 and 8 or version >= 23 and 7 or version >= 19 and 6
        or version >= 13 and 5 or version >= 8 and 3 or version >= 4 and 2 or 1
    state.inside = clamp(state.inside, 0, lastRoom)
    if version < 6 then
        local scale = map.legacyScale or 1
        if state.inside == 0 and entries.x and entries.y then
            state.x, state.y = math.floor(state.x*scale+0.5), math.floor(state.y*scale+0.5)
        end
    end
    if version < 7 and state.inside == 2 then
        state.x, state.y = map.mallInterior.entry[1], map.mallInterior.entry[2]
    end
    if version < 11 and state.inside == 1 then
        local old = map.interior.legacyEntry
        if (state.x-old[1])^2+(state.y-old[2])^2 <= 28^2 then
            state.x, state.y = map.interior.entry[1], map.interior.entry[2]
        end
    end
    state.packJob = clamp(state.packJob, 0, 2)
    state.mallBrief = clamp(state.mallBrief, 0, 2)
    state.mallWins = clamp(state.mallWins, 0, state.mallBrief)
    state.track = clamp(state.track, 0, branchCount)
    if version >= 30 then
        local encoded = string.match(body, "\ncontentProgress=([^\n]*)\n") or ""
        local progress = Progress.decode(encoded)
        if not progress then return nil end
        state.contentProgress = progress
        local trackId = string.match(body, "\ntrackContent=([^\n]*)\n")
        if trackId then
            if not Progress.valid(trackId) then return nil end
            state.track = definitions.trackingIndex(trackId)
        end
    else
        local talk = definitions.branches[state.talkTrack]
        if talk and (talk.conversation or state.talkTrack == definitions.parkIndex) then
            state.track = state.talkTrack
        end
        state.talkTrack = nil
    end
    if state.track == definitions.parkIndex and state.parkTalk == 1 then state.track = 0 end
    if version < 5 and state.track == 0 and state.job > 0 and state.jobPaid == 0 then state.track = 1 end
    state.introduced = clamp(state.introduced, 0, introducedMask)
    -- Replay revised contact cards on their next conversations.
    if version < 11 then state.introduced = state.introduced & ~(15 | 1048576 | 16777216) end
    -- Replay Vega's updated card on the next conversation in older saves.
    if version < 10 then state.introduced = state.introduced & ~65536 end
    if version < 18 then state.introduced = state.introduced & ~encounters.people.defy.introBit end
    if version < 19 then state.introduced = state.introduced & ~encounters.people.flick.introBit end
    if version < 23 then
        state.introduced = state.introduced & ~(expansion.people.mina.introBit | expansion.people.kitmarin.introBit)
    end
    state.jbDemo = clamp(state.jbDemo, 0, 4)
    state.expDone = clamp(state.expDone, 0, jobMask) & jobMask
    state.expAccepted = clamp(state.expAccepted, 0, jobMask) & jobMask & ~state.expDone
    state.expEvidence = clamp(state.expEvidence, 0, 2)
    state.courier = clamp(state.courier, 0, 2)
    state.courierTicks = clamp(state.courierTicks, 0, math.floor(definitions.courier.bonusSeconds/cfg.step)+1)
    state.clips = clamp(state.clips, 0, 100000000)
    state.qualifyingClips = version < 31 and state.clips or clamp(state.qualifyingClips, 0, state.clips)
    for _, field in ipairs({ "clipCityBest", "clipParkBest", "clipSkateBest", "clipHarborBest" }) do
        state[field] = clamp(state[field], 0, 250)
    end
    state.bestRadness = clamp(state.bestRadness, 0, 100)
    state.teamBest = clamp(state.teamBest, 0, 1000000)
    for _, key in ipairs({ "teamCircuitBest", "meadowBest", "rcCarBest", "rcPlaneBest",
        "rcSprintBest", "rcCrawlerBest", "rcRidgeBest", "rcBreakwaterBest",
        "alderBest", "invitationalBest", "jamBest", "jbInviteBest", "golfBest", "redTagBest", "foodCourtBest" }) do
        state[key] = clamp(state[key], 0, 1000000)
    end
    for _, key in ipairs({ "domeHeatBest", "domeSemiBest", "domeFinalBest", "careerFinalRad" }) do
        state[key] = clamp(state[key], 0, 100)
    end
    state.careerSponsors = clamp(state.careerSponsors, 0, 31)
    if version < 21 then state.redTagBest = 0 end -- The old board timed a three-lap course.
    state.benchJobs = clamp(state.benchJobs, 0, 100000000)
    state.chargeJobs = clamp(state.chargeJobs, 0, 100000000)
    state.workOrdersUsed = version >= 32 and clamp(state.workOrdersUsed, 0, definitions.workOrderCapacity) or 0
    state.workOrdersAway = state.workOrdersUsed == definitions.workOrderCapacity
        and clamp(state.workOrdersAway, 0, definitions.workOrderRestock-1) or 0
    state.workOrderSeed = version >= 33 and clamp(state.workOrderSeed, 0, 99999989) or 0
    state.workOrderFaults = version >= 33 and clamp(state.workOrderFaults, 0, 3) or 0
    state.borrowedGear = clamp(state.borrowedGear, 0, 7)
    state.controlCardsSeen = clamp(state.controlCardsSeen, 0, 31)
    state.reelMask = clamp(state.reelMask, 0, 31)
    state.outfit = clamp(state.outfit, 1, 4)
    state.rcBrief = clamp(state.rcBrief, 0, 63)
    state.rcSprintMedal = state.rcSprintBest > 0 and clamp(state.rcSprintMedal, 1, 3) or 0
    state.faaCase = clamp(state.faaCase, 0, 3)
    for _, key in ipairs({ "battery", "range", "speed", "whoopColor", "cineColor", "freestyleColor", "mavixColor" }) do
        state[key] = clamp(state[key], 0, 3)
    end
    Loadout.restore(state, version < 11)
    for _, key in ipairs({ "mounted", "jobPaid", "packPaid", "courierPaid", "whoop", "cine", "freestyle",
        "invertZ", "wide", "fx", "sound", "haptic", "fov", "units", "music",
        "parkTalk", "parkPaid", "devTalk", "playgroundTalk", "parkMotionTalk", "parkBuildTalk",
        "flowTalk", "bashTalk", "clubTalk", "crawlerTalk", "racePitTalk",
        "foodJob", "foodPaid", "faaCard", "sidewalkStop", "partCert", "beerTalk", "hangarTalk", "tessSeen", "elliotSeen",
        "blunteSeen", "pinwheelSeen", "pinwheelTalk" }) do
        state[key] = state[key] == 1 and 1 or 0
    end
    state.language = clamp(state.language, 0, #require("data.languages")-1)
    state.vehicleSeen = clamp(state.vehicleSeen, 0, vehicles.mask)
    state.venueSeen = clamp(state.venueSeen, 0, 65535)
    state.venueSeenMore = clamp(state.venueSeenMore, 0, 65535)
    state.venueSeenMissions = clamp(state.venueSeenMissions, 0, 16777215)
    state.storyBreak = clamp(state.storyBreak, 0, 2)
    state.storyBreakUntil = clamp(state.storyBreakUntil, 0, 100000000)
    state.storyBreakActivity = state.storyBreakActivity == 1 and 1 or 0
    state.shortcutLessons = clamp(state.shortcutLessons, 0, 7)
    state.shortcutPending = clamp(state.shortcutPending, 0, 7) & ~state.shortcutLessons
    -- Older saves may have acknowledged the e-bike card before its art loaded.
    if version < 18 then state.vehicleSeen = state.vehicleSeen & ~vehicles.ebike.bit end
    state.bikeLesson = (state.bikeLesson == 1 or state.vehicleSeen & vehicles.ebike.bit ~= 0) and 1 or 0
    state.stormVisit = clamp(state.stormVisit, 0, 2)
    state.recordsJob = clamp(state.recordsJob, 0, 3)
    state.examRetry = state.partCert == 1 and 0 or clamp(state.examRetry, 0, math.floor(licensing.retrySeconds/cfg.step+0.5))
    state.examSeed = version >= 33 and state.partCert == 0 and state.faaCase == 3
        and clamp(state.examSeed, 0, 100000000) or 0
    state.examAnswers = state.examSeed > 0 and state.examRetry == 0
        and clamp(state.examAnswers, 0, (1 << (3*(licensing.length-1)))-1) or 0
    state.pilotIntroSeen = (state.pilotIntroSeen == 1 or state.story > 1) and 1 or 0
    if state.story >= 4 then state.whoop = 1 end
    state.time = state.time % 1440
    state.missionHistory = MissionHistory.clean(state, string.match(body, "\nmissionHistory=([^\n]*)\n"), version)
    return state, sequence
end

local function savePrefix(index)
    return index and index > 1 and ("gtd-" .. index .. "-") or "gtd-"
end

local function useCopies(self, a, sa, na, b, sb, nb)
    self.newer = na or nb
    if a and (not b or sa >= sb) then
        self.state, self.seq, self.slot = a, sa, "a"
    elseif b then
        self.state, self.seq, self.slot = b, sb, "b"
    end
end

local function protectedFilesExist(io)
    for index = 1, 3 do
        local prefix = savePrefix(index)
        if io.read(prefix .. "high.auth") or io.read(prefix .. "a.sealed") or io.read(prefix .. "b.sealed") then
            return true
        end
    end
    return false
end

local function varint(value)
    local bytes = {}
    while value >> 7 ~= 0 do
        bytes[#bytes+1] = string.char((value & 127) | 128)
        value = value >> 7
    end
    bytes[#bytes+1] = string.char(value)
    return table.concat(bytes)
end

local function readVarint(body, at)
    local value = 0
    for shift = 0, 28, 7 do
        local byte = string.byte(body, at)
        if not byte or shift == 28 and byte > 15 then return end
        at = at+1
        value = value | ((byte & 127) << shift)
        if byte < 128 then return value, at end
    end
end

local function readSection(body, at, maximum)
    local length
    length, at = readVarint(body, at)
    if length and length >= 0 and length <= maximum and at+length-1 <= #body then
        return string.sub(body, at, at+length-1), at+length
    end
end

local function pack(state, sequence, omitPreferences)
    -- The indexed fields are append-only. Zero represents a missing field.
    local journal = historyText(state, schema)
    local progress = Progress.encode(state.contentProgress)
    if not progress then return nil end
    local trackId = definitions.trackingId(state.track)
    local parts = { "P", varint(schema), varint(sequence), varint(#journal), journal,
        varint(#progress), progress, varint(#trackId), trackId }
    for _, key in ipairs(fields) do
        local value = state[key]
        local encoded = 0
        if includeField(state, key, schema, omitPreferences) then
            value = rounded(value)
            encoded = value >= 0 and ((value << 1) | 1) or ((-value) << 1)
        end
        parts[#parts+1] = varint(encoded)
    end
    return table.concat(parts)
end

local function unpackSave(body, map)
    if not body then return end
    if string.sub(body, 1, 1) ~= "P" then return end
    local version, at = readVarint(body, 2)
    if not version or version < 1 then return end
    if version > schema then return nil, nil, true end
    local sequence
    sequence, at = readVarint(body, at)
    if not sequence or sequence < 0 or sequence > 100000000 then return end
    local state = {}
    if version >= 29 then
        state.missionHistory, at = readSection(body, at, MissionHistory.maxBytes)
        if not MissionHistory.valid(state.missionHistory, version) then return end
    end
    local trackId = ""
    if version >= 30 then
        local progress
        progress, at = readSection(body, at, Progress.maxBytes)
        state.contentProgress = Progress.decode(progress)
        if not state.contentProgress then return end
        trackId, at = readSection(body, at, Progress.maxKeyLength)
        if not trackId or (trackId ~= "" and not Progress.valid(trackId)) then return end
    end
    for _, key in ipairs(fields) do
        if at > #body then break end
        local encoded
        encoded, at = readVarint(body, at)
        if not encoded then return end
        if encoded ~= 0 then
            local value = encoded >> 1
            state[key] = (encoded & 1) == 1 and value or -value
        end
    end
    return Save.decode(Save.encode(state, sequence, version, false, trackId), map, true)
end

local function sealedCopy(map, key, name, file)
    return unpackSave(Auth.open(key, name, file), map)
end

function Save.new(io, map, index)
    local prefix = savePrefix(index)
    local authenticated = io.authenticatedSaves == true or io.saveEntropy ~= nil
    local self = setmetatable({ io = io, seq = 0, slot = "b", prefix = prefix,
        authenticated = authenticated }, Save)
    if authenticated then
        local left, right, high = prefix .. "a.sealed", prefix .. "b.sealed", prefix .. "high.auth"
        local fileA, fileB, marker = io.read(left), io.read(right), io.read(high)
        self.keyFile = io.read(Auth.keyFile)
        self.key = Auth.readKey(io, self.keyFile)
        if not self.key and (fileA or fileB or marker or protectedFilesExist(io)) then
            self.integrityIssue, self.integrityLocked = true, true
            return self
        end
        self.marker = marker
        if fileA or fileB or marker then
            self.sealedInitialized = true
            local a, sa, na = sealedCopy(map, self.key, left, fileA)
            local b, sb, nb = sealedCopy(map, self.key, right, fileB)
            useCopies(self, a, sa, na, b, sb, nb)
            local body = Auth.open(self.key, high, marker)
            local highSeq = body and string.match(body, "^%d+$") and tonumber(body)
            if highSeq and highSeq > 100000000 then highSeq = nil end
            self.integrityIssue = (fileA and not a and not na) or (fileB and not b and not nb)
                or (marker and not highSeq) or (highSeq and highSeq > self.seq and not self.newer) or nil
            self.integrityLocked = not self.state and not self.newer
            self.seq = math.max(self.seq, highSeq or 0)
            return self
        end
    end
    local a, sa, na = Save.decode(io.read(prefix .. "a.sav"), map)
    local b, sb, nb = Save.decode(io.read(prefix .. "b.sav"), map)
    useCopies(self, a, sa, na, b, sb, nb)
    return self
end

local function verifiedWrite(io, name, payload)
    return io.write(name, payload) and io.read(name) == payload
end

function Save:recoveryReceipt()
    if not (self.integrityIssue and self.state and self.key and not self.newer) then return end
    return self.prefix .. "recovery.auth", "GTD recovery 1\n" .. self.seq .. "\n" .. self.slot
end

function Save:recoveryAcknowledged()
    local name, body = self:recoveryReceipt()
    return name and Auth.open(self.key, name, self.io.read(name)) == body
end

function Save:acknowledgeRecovery()
    local name, body = self:recoveryReceipt()
    return name and verifiedWrite(self.io, name, Auth.seal(self.key, name, body))
end

function Save:write(state)
    if self.newer or self.integrityLocked then return false end
    local slot = self.slot == "a" and "b" or "a"
    local name = self.prefix .. slot .. (self.authenticated and ".sealed" or ".sav")
    local sequence = self.seq+1
    local payload, body, high
    local omitPreferences = self.preferences and self.preferences:ensureStored()
    if self.authenticated then
        local keyFile = self.io.read(Auth.keyFile)
        if self.key and keyFile ~= self.keyFile then
            self.integrityIssue, self.integrityLocked = true, true
            return false
        end
        if not self.key then
            self.key, self.keyFile = Auth.readKey(self.io, keyFile), keyFile
            if not self.key and not protectedFilesExist(self.io) then
                self.key, self.keyFile = Auth.newKey(self.io)
            end
            if not self.key then return false end
        end
        high = self.prefix .. "high.auth"
        if self.io.read(high) ~= self.marker then return false end
        body = pack(state, sequence, omitPreferences)
        payload = body and Auth.seal(self.key, name, body)
    else
        payload = Save.encode(state, sequence, nil, omitPreferences)
    end
    if not payload then return false end
    if verifiedWrite(self.io, name, payload) then
        if high then
            if not self.sealedInitialized then
                local backup = self.prefix .. self.slot .. ".sealed"
                if not verifiedWrite(self.io, backup, Auth.seal(self.key, backup, body)) then
                    self.integrityIssue = true
                end
                self.sealedInitialized = true
            end
            verifiedWrite(self.io, high, Auth.seal(self.key, high, tostring(sequence)))
            self.marker = self.io.read(high)
        end
        state.legacyPreferences = not omitPreferences or nil
        self.seq, self.slot, self.state = sequence, slot, state
        return true
    end
    return false
end

return Save
