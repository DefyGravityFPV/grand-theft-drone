local mall = require("data.mall")
local campaign = require("data.campaign")
local mavixJobs = require("data.mavix_jobs")
local brokerName = require("data.mavix_broker").people.graham.name
local encounters = require("data.encounters")
local M = {
    places = {
        dumpster = "Bot's alley", shop = "JB's FPV Shop", chase = "Mojo Lofts",
        redditPark = "Reddit Park /r/fpv", parkPlayground = "/r/fpv Playground", parkFlowChat = "Practice field benches",
        parkBuildBench = "South path build bench", parkMotionDemo = "East lawn motion demo",
        arenaWestConcourse = "Skynet Arena — west concourse", arenaEastPits = "Skynet Arena — east pits",
        voltBison = "Blue Beast Flight Line", devAlley = "Patch Alley", usb = "Print Shop", slicePickup = "Slice Joint",
        dollarStore = "Dollar Store", pastaSupply = "Pasta 3D Printers", lipoPlus = "Puff Daddy LiPos",
        cncBros = "CNC Bros", courierPickup = "CNC Bros curb", heatShrink = "Heat Shrink World", benchPawn = "Bench Test Pawn",
        importExport = "Mostly Declared Import/Export", beerGoggles = "Beer Goggles", djxHq = "DJX Headquarters",
        djxDemoBlock = "DJX demo block", mavixBroker = "Reverneau Aerial Academy",
        gotFpv = "GotFPV?", trackDay = "Track Day Quads", rotorRuckus = "Rotor Ruckus",
        mavixListing = "Windbreak listing pad", mavixSurvey = "Fox Run survey pad", mavixQuay = "South quay filming pad",
        mavixWatch = "Breakwater watch pad", ridgeSurf = "Slatewash ridge pad",
        backpack = "Bot's backpack", megaMall = mall.name, mallService = "Red Tag service lanes",
        garageDeck = "Parking deck", jbHouse = "JB's house", meadowArena = "Meadow Park",
        followPad = "Floodway West Quay", stormPad = "Mina's test pad", calderPad = "East slips",
        manifestPier = "Floodway manifest pier", stormLab = "Floodway Repair Co-op", recordsDoor = "Records annex",
        pad = "Launch mat", vega = "Vega FPV",
        outerArena = "Skynet Arena", rcCar = "Bash & Break RC Track", rcPlane = "Crosswind Field",
        rcBashTalk = "Bash & Break pits",
        rcClubTalk = "Crosswind club gate",
        rcHangarTalk = "Crosswind hangar",
        rcHeliTalk = "Crosswind heli pit",
        rcCrawlerTalk = "Copper Canyon scale pits", rcRaceTalk = "Switchyard pit table",
        rcSprint = "Switchyard", rcCrawler = "Copper Canyon", rcRidgePlane = "Suncrest Field",
        rcBreakwater = "Breakwater RC Trail",
        southBridge = "South Creek Bridge",
        freestyleTrail = "Slatewash freestyle", faaHq = "FAA headquarters", faaStaging = "Red Tag service fence",
        faaShot = "Red Tag loading door",
        faaCorner = "FAA sidewalk",
    },
    story = {
        { id = "where", title = "Where's Bot?", text = "Find Bot in the alley", place = "dumpster",
          description = "You're new to FPV and need a first quad. Find Botshredder in the alley. He knows who can get you flying.",
          signal = "dumpster" },
        { id = "subscribe", title = "Where's Bot?", text = "Finish talking to Bot", place = "dumpster",
          signal = "subscribed" },
        { id = "shop", title = "JB's Bench Test", revealTitle = "The Drone Chooses the Pilot",
          text = "Meet JB at the FPV shop", place = "shop",
          description = "Fly JB's shop loaners and find a drone you can call yours.",
          signal = "firstDrone" },
        { id = "first", title = "First Flight", text = "Practice inside JB's shop", place = "shop",
          description = "Fly the five-gate shop loop and land your Tiny Whoop.",
          signal = "lessonLanded" },
        { id = "explore", title = "Underground Famous", text = "Choose a mission or explore LiPo City" },
    },
    tutorial = {
        { signal = "launch", text = "Launch the Tiny Whoop" },
        { signal = "gate1", text = "Fly through the next gate", gate = 1 },
        { signal = "gate2", text = "Fly through the next gate", gate = 2 },
        { signal = "gate3", text = "Fly through the next gate", gate = 3 },
        { signal = "gate4", text = "Fly through the next gate", gate = 4 },
        { signal = "gate5", text = "Fly through the next gate", gate = 5 },
        { signal = "dock", text = "Return and land by your pilot" },
    },
    job = {
        id = "usb", title = "Cable Management", progress = "job", complete = "jobPaid", accept = "jobAccepted",
        description = "Turn Chase's missing cable into cash for your next build.",
        contact = { text = "Meet Chase Mojo at Mojo Lofts", place = "chase" },
        steps = {
            { text = "Pick up Chase's cable at the Print Shop", place = "usb",
                action = "Pick up cable", signal = "cable" },
            { text = "Bring Chase his USB cable", place = "chase",
                action = "Deliver cable", signal = "delivered" },
        },
        reward = { label = "CABLE MANAGEMENT", cash = 100, subscribers = 1,
            comments = { "Did you just monetize a USB cable?" } },
    },
    backpack = {
        title = "Dumpster Diplomacy", progress = "packJob", complete = "packPaid", accept = "packAccepted",
        description = "Trace Bot's missing backpack from his last recording, then bring it home for cash and a channel plug.",
        contact = { text = "Meet Bot in the alley", place = "dumpster" },
        clue = { id = "job.backpack.clue", text = "Review the last take outside Slice Joint", place = "slicePickup" },
        steps = {
            { text = "Find Bot's orange backpack", place = "backpack", signal = "packFound" },
            { text = "Return the backpack to Bot", place = "dumpster", signal = "packReturned" },
        },
        reward = { label = "Dumpster Diplomacy", cash = 80, subscribers = 15 },
    },
    courier = {
        title = "Rush Delivery", progress = "courier", complete = "courierPaid",
        description = "Pick up parts at CNC Bros and ride to JB's house. Beat the clock to double your pay.",
        accept = "courierAccepted", prerequisite = "jobPaid", bonusSeconds = 42, repeatable = true,
        contact = { text = "Meet Chase and Mika outside CNC Bros", place = "cncBros" },
        steps = {
            { text = "Pick up the parts at the curb while mounted", place = "courierPickup",
                signal = "courierPicked" },
            { text = "Deliver the parts to JB's house", place = "jbHouse",
                signal = "courierDropped", courierTimer = true },
        },
        reward = { label = "Rush Delivery", cash = 120, subscribers = 18,
            comments = { "Parts delivered to JB." } },
        expressReward = { label = "Rush Delivery", cash = 240, subscribers = 18,
            comments = { "Express bonus +$120" } },
    },
    food = {
        title = "Leftovers", progress = "foodJob", complete = "foodPaid", accept = "foodAccepted", mallWins = 1,
        description = "Bring Spider's extra pizzas from Beer Goggles to Patch Alley.",
        contact = { text = "Get Spider's pizza at Beer Goggles", place = "beerGoggles", roomPoint = "food",
            roomContact = "foodPickup" },
        steps = { { text = "Bring the food to Patch Alley", place = "devAlley", signal = "foodDropped" } },
        after = { title = "Leftovers", text = "Hear what the developers need", place = "devAlley" },
        reward = { label = "Food delivered", cash = 65, subscribers = 10 },
    },
}

M.errands = { M.job, M.backpack, M.courier, M.food }
for _, place in ipairs(campaign.places) do M.places[place[1]] = place[2] end
M.branches = {
    { title = M.job.title, unlock = 5, job = M.job },
    { title = M.backpack.title, unlock = 5, job = M.backpack },
    { title = mall.courses[1].title, unlock = 5, wins = 0,
        text = "Meet Vega FPV at Red Tag", place = "megaMall" },
    { title = mall.courses[2].title, unlock = 5, wins = 1,
        text = "Ask Vega about the checkout lap", place = "megaMall" },
    { title = "Blue Beast Flight Line", unlock = 5, best = "teamCircuitBest", drone = 3,
        description = "Put a Five-inch up against the factory team's lap times and post the result.",
        text = "Meet Shaggs at Blue Beast", place = "voltBison" },
    { title = "Discover Reddit Park", unlock = 5, main = true, complete = "parkTalk",
        description = "See who's hanging out at the picnic area.",
        text = "Discover Reddit Park", place = "redditPark" },
    { title = "Patch Alley", conversation = true, complete = "devTalk", food = true,
        text = "Meet the Patch Alley developers", place = "devAlley" },
}
M.mallTracks = { 3, 4 }
M.parkIndex = 6

M.expansionIndex = {}
M.expansionByPlace = {}
M.expansionById = {}
M.followup = {
    recordDesk = "alderFinal", alderQualifier = "alderFinal",
    domeHeat = "domeSemi", domeSemi = "domeFinal",
}
local expansion = require("data.expansion")
local function addExpansion(job)
    local best = job.best or (job.place == "meadowArena" and "meadowBest" or nil)
    M.branches[#M.branches+1] = { title = job.title, expansion = job,
        best = not job.duel and best or nil, score = job.duel and best or nil }
    M.expansionIndex[job] = #M.branches
    M.expansionByPlace[job.place] = #M.branches
    if job.id then M.expansionById[job.id] = #M.branches end
end
for _, job in ipairs(expansion.jobs) do
    if job.bit and job.bit <= 128 then addExpansion(job) end
end
M.branches[#M.branches+1] = { title = M.courier.title, unlock = 5, job = M.courier }
M.job.trackIndex, M.courier.trackIndex = 1, #M.branches
M.branches[#M.branches+1] = { title = "/r/fpv Playground", conversation = true, complete = "playgroundTalk",
    text = encounters.discussions.parkPlayground.start, place = "parkPlayground" }
-- Keep the earlier job numbers stable in saves.
for _, job in ipairs(expansion.jobs) do
    if job.bit == 256 then addExpansion(job) end
end
M.rcIndex = {}
local rcJobs = require("data.rc").jobs
local function addRc(job)
    M.branches[#M.branches+1] = { title = job.title, rc = job }
    M.rcIndex[job] = #M.branches
end
for _, job in ipairs(rcJobs) do
    if job.bit <= 2 then addRc(job) end
end
M.branches[#M.branches+1] = require("data.airspace").branch
M.airspaceIndex = #M.branches
for _, job in ipairs(rcJobs) do
    if job.bit > 2 then addRc(job) end
end
for _, job in ipairs(campaign.jobs) do
    if job.bit and job.bit <= campaign.bits.golf then addExpansion(job) end
end

M.branches[#M.branches+1] = { title = "Inside the Workshop", lab = true,
    description = "Meet the workshop crew and try their loaners on the test floor.",
    text = "Enter Floodway Repair Co-op on the dock road", place = "stormLab" }
M.labIndex = #M.branches
M.records = {
    title = "Off the Books", records = true, place = "recordsDoor", text = "Meet Bot at the records annex",
    description = "Find the signed freight ledger in the records annex and bring it to Bot.",
    cashGoal = 350, cashText = "Save $350. Try JB's Bench Queue or Rush Delivery",
}
M.records.inside = { title = M.records.title, text = "Find the safe and open the terminal", place = "safe" }
M.records.exit = { title = M.records.title, text = "Take the ledger outside to Bot", place = "recordsDoor" }
M.branches[#M.branches+1] = M.records
M.recordsIndex = #M.branches
M.branches[#M.branches+1] = { title = M.food.title, unlock = 5, job = M.food }
M.food.trackIndex = #M.branches
M.branches[#M.branches+1] = require("data.airspace").stop
M.sidewalkIndex = #M.branches
M.branches[#M.branches+1] = { title = "What Counts as Flow?", conversation = true, complete = "flowTalk",
    text = "Join the flow debate", place = "parkFlowChat" }
M.branches[#M.branches+1] = { title = "The Runaway Buggy", conversation = true, complete = "bashTalk",
    text = "Ask about the runaway buggy", place = "rcBashTalk" }
M.branches[#M.branches+1] = { title = "Crosswind Model Club", conversation = true, complete = "clubTalk",
    text = "Talk to the model club", place = "rcClubTalk" }
M.branches[#M.branches+1] = { title = "That's a Scale Driver", conversation = true, complete = "crawlerTalk",
    text = "Talk scale with the crawlers", place = "rcCrawlerTalk" }
M.branches[#M.branches+1] = { title = "One Click at a Time", conversation = true, complete = "racePitTalk",
    text = "Talk setup at the pit table", place = "rcRaceTalk" }
M.branches[#M.branches+1] = require("data.part107").branch
M.examIndex = #M.branches
M.branches[#M.branches+1] = { title = "Beer Goggles Meetup", conversation = true, complete = "beerTalk",
    unlock = 5, text = "Meet Flick at the back booth", place = "beerGoggles", roomPoint = "meet" }
for _, job in ipairs(campaign.jobs) do
    if job.bit and job.bit > campaign.bits.golf then addExpansion(job) end
end

M.bench = { title = "Bench Queue", unlock = 5, place = "shop", text = "Check JB's workshop for repair orders",
    description = "Wire a flight controller for JB. Earn $150 per repair and $25 extra for clean work. Save it for your next quad.",
    completions = "benchJobs", faultBit = 1, cash = 150, perfect = 25 }
M.charge = { title = "Charge Queue", unlock = 5, place = "shop", text = "Check JB's workshop for charging orders",
    description = "Set the charge current for three packs. Earn $100 per order and $15 extra for a clean pass. Put it toward your next quad.",
    completions = "chargeJobs", faultBit = 2, cash = 100, perfect = 15 }
for _, order in ipairs({ M.bench, M.charge }) do
    order.inside = { title = order.title, place = "solderBench", text = "Choose an order at JB's repair bench" }
    M.branches[#M.branches+1] = order
    order.trackIndex = #M.branches
end
M.benchIndex = M.bench.trackIndex
M.chargeIndex = M.charge.trackIndex
M.workOrderCapacity = 2
M.workOrderRestock = 300 -- Deciseconds of play outside JB's shop.

local rc = require("data.rc")
M.borrowed = { title = "Borrowed Gear", borrowed = true, place = "beerGoggles", roomPoint = "loaners",
    roomContact = "borrowedGear", text = "Meet Spider at Beer Goggles about JB's loaners",
    description = "Try one RC loaner for Spider's featured video. Finish events to open more courses.",
    subs = rc.borrowedSubs }
for _, trial in ipairs(rc.borrowedTrials) do
    trial.objective = { title = M.borrowed.title, place = trial.place, text = trial.text }
    trial.launchObjective = { title = M.borrowed.title, place = trial.place, text = trial.launch }
end
M.branches[#M.branches+1] = M.borrowed
M.borrowedIndex = #M.branches

M.branches[#M.branches+1] = { title = "Joss's Mustang", conversation = true, complete = "hangarTalk",
    unlock = 5, text = "Ask Joss about the Mustang", place = "rcHangarTalk" }

M.mavixTracks = {}
local function addMavix(i)
    local job = mavixJobs[i]
    M.branches[#M.branches+1] = { title = job.title, mavix = i, cash = job.cash, description = job.description,
        place = "mavixBroker", roomPoint = "academyDesk", roomContact = "mavixBroker",
        text = "See " .. brokerName .. " about paid camera work" }
    M.mavixTracks[i] = #M.branches
end
for i = 1, 3 do addMavix(i) end

local motionDemo = encounters.discussions.parkMotionDemo
M.branches[#M.branches+1] = { title = motionDemo.title, conversation = true, complete = motionDemo.save,
    text = motionDemo.start, place = "parkMotionDemo" }
M.branches[#M.branches+1] = { title = "First Build", conversation = true, complete = "parkBuildTalk",
    text = "Talk to the rookie about a first build", place = "parkBuildBench" }

local arenaGuests = encounters.arenaGuests
M.branches[#M.branches+1] = { title = "FrankieFPV at the West Concourse", conversation = true,
    unlock = 5, text = "Find FrankieFPV along the west concourse", place = arenaGuests.frankie }
M.branches[#M.branches+1] = { title = "Capt Vanny in the East Pits", conversation = true,
    unlock = 5, text = "Find Capt Vanny in the east pits", place = arenaGuests.vanny }

-- Append new branches to preserve tracked job and conversation indexes in existing saves.
for _, job in ipairs(expansion.jobs) do
    if job.place == "ridgeSurf" then addExpansion(job); break end
end
for i = 4, #mavixJobs do addMavix(i) end
M.branches[#M.branches+1] = { title = "Pinwheel's Hover", conversation = true, complete = "pinwheelTalk",
    text = "Talk to Len Maddox", place = "rcHeliTalk" }

-- New expansion jobs have stable progress IDs and append after the legacy tracking indexes.
local legacyBranchCount = #M.branches
for _, job in ipairs(expansion.jobs) do
    if job.id then addExpansion(job) end
end

function M.trackingId(index)
    local branch = M.branches[index]
    if not branch then return "" end
    local job = branch.expansion
    return job and job.id and ("job." .. job.id) or ("base." .. index)
end

function M.trackingIndex(id)
    local base = string.match(id, "^base%.(%d+)$")
    if base then
        local index = tonumber(base)
        return index >= 1 and index <= legacyBranchCount and index or 0
    end
    local job = string.match(id, "^job%.(.+)$")
    return M.expansionById[job] or 0
end

M.conversationIndices = { M.parkIndex }
for index, branch in ipairs(M.branches) do
    if branch.conversation then M.conversationIndices[#M.conversationIndices+1] = index end
end

local places = M.expansionByPlace
M.mainPath = {
    M.mallTracks[1], M.food.trackIndex, M.borrowedIndex, places.garageDeck, M.airspaceIndex, M.examIndex, M.recordsIndex, places.stormPad, places.calderPad,
    places.manifestPier, M.labIndex, places.relayDock, places.supplyPad, places.recordDesk,
}
M.mainNext, M.mainStage = {}, {}
for step, index in ipairs(M.mainPath) do
    M.branches[index].main = true
    M.mainNext[index] = M.mainPath[step+1]
    M.mainStage[index] = step
end
M.records.flying = {
    title = "Flying credentials", text = "Finish Rolling Take, Meadow Open, or Find the Line",
    complete = function(state) return state.expDone & expansion.dockSkills ~= 0 end,
    choices = { places.followPad, places.meadowArena, places.freestyleTrail },
}
local rcPlaces = require("data.rc").byPlace
M.records.driving = {
    title = "RC driving", text = "Finish a full RC driving event, such as Bash & Break Shakedown or Copper Canyon Crawl",
    complete = function(state)
        return state.rcCarBest > 0 or state.rcCrawlerBest > 0 or state.rcSprintBest > 0 or state.rcBreakwaterBest > 0
    end,
    choices = { M.rcIndex[rcPlaces.rcCar], M.rcIndex[rcPlaces.rcCrawler] },
}
M.records.workshop = {
    title = "Workshop orders", text = "Finish a Bench Queue repair or a Charge Queue order",
    complete = function(state) return state.benchJobs > 0 or state.chargeJobs > 0 end,
    choices = { M.benchIndex, M.chargeIndex },
}
M.records.qualifications = { M.records.flying, M.records.driving, M.records.workshop }
M.unlockAnnouncements = {}
for _, job in ipairs(require("data.rc").progression) do
    M.unlockAnnouncements[#M.unlockAnnouncements+1] = M.rcIndex[job]
end
for _, place in ipairs({ "whoopJam", "freightPad", "domeHeat", "alderFinal" }) do
    M.unlockAnnouncements[#M.unlockAnnouncements+1] = places[place]
end

return M
