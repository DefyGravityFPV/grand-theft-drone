local distance2 = require("engine.mathx").distance2
local missions = require("data.missions")
local mavixJobs = require("data.mavix_jobs")
local Progress = require("engine.content_progress")

local Venues = {}
-- Keep the original 49 entries in order. New entries use their names as save IDs.
local entries = {
    { "jb", "JB's FPV Shop", "Someone came in for a prop. JB's still explaining why their brand-new receiver won't bind.",
        0xeb9c66, door = "shop", view = { 490, 230 } },
    { "red_tag", "Red Tag Superstore", "The whoop crowd calls it an indoor spot. Management calls it the third incident this week.",
        0xf27687, door = "megaMall", view = { 750, 689 } },
    { "faa", "FAA Headquarters", "LiPo City's ceiling belongs to the FAA. Their jurisdiction starts wherever they put the sign.",
        0x7bbcff, door = "faaHq", view = { 235, 145 } },
    { "stormline", "Floodway Repair Co-op", "Bring a broken radio or lend a soldering hand. When the river rises, everyone here gets the call.",
        0x90ddcb, door = "stormLab", view = { 503, 311 } },
    { "records", "Records Annex", "Three clerks signed off on the permit. Each signature gets its own filing cabinet.",
        0xe6c47e, door = "recordsDoor", view = { 401, 251 } },
    { "beer", "Beer Goggles", "California IPAs at the bar. A pool game and a sim rematch are already underway.",
        0xff76aa, door = "beerGoggles", view = { 325, 291 } },
    { "djx", "DJX Headquarters", "Manual pilots make mistakes. DJX drones fly perfectly every time. Ask the demo pilots. They're paid to agree.",
        0x9adbe0, door = "djxHq", view = { 684, 203 } },
    { "academy", "Reverneau Aerial Academy", "Gaspard teaches aerial photography. His first lesson is figuring out what the client means by cinematic.",
        0xe7c081, door = "mavixBroker", view = { 286, 197 } },
    { "alley", "Bot's Alley", "Bot's crowd grades a clip on how good it looked and how much fence they had to climb to get it.",
        0xfab47d, point = "dumpster", via = { "backpack" }, radius = 61 },
    { "reddit", "/r/fpv Park", "Veterans, hot sticks, and rookies fresh out of the comments. The rookies give the most advice.",
        0x9bdfa5, area = "redditGrounds", view = { 1660, 568 } },
    { "common_ground", "LiPo Common Ground", "The lunch crowd admires the seasonal decorations. The whoop crowd estimates prop clearance.",
        0xafded1, area = "commonGround", view = { 867, 1138 } },
    { "skate", "East Ridge Skate Plaza", "Skaters call it a line. The camera crew calls it a take. Both swear this is the last one.",
        0xcab6ff, area = "skateGrounds" },
    { "patch", "Patch Alley", "With a foul smell and questionable vermin activity, Patch Alley is no place to linger. The Wi-Fi does reach the curb.",
        0xd2ca8e, point = "devAlley", radius = 55 },
    { "harbor", "Floodway Harbor", "Dock crews have names for every wind on the water. Camera pilots know them by the sound of the props.",
        0x77d7e7, point = "floodwayHarbor", via = { "stormPad", "manifestPier", "relayDock" },
        radius = 110, view = { 3330, 1792 } },
    { "blue_beast", "Blue Beast Flight Line", "Factory pilots retire packs that start to sag. The rest of LiPo City would fly them for another season.",
        0x8bbfff, point = "voltBison", radius = 150, view = { 5950, 1240 } },
    { "meadow", "Meadow Park", "Local racers blame the wind until its direction helps. Then they call it knowing the field.",
        0xacdb7b, point = "meadowArena", radius = 100 },
    { "jb_house", "JB's House", "JB calls it a driveway. His neighbors know the qualifying time by heart.",
        0xdab78d, point = "jbHouse", via = { "jbInvitational" }, radius = 74, compactCaption = true },
    { "arena", "Skynet Arena", "A cathedral of steel and light built to see every aircraft. Nothing above it goes unnoticed.",
        0x93d4ef, point = "outerArena", via = { "arenaWestConcourse", "arenaEastPits" }, radius = 110,
        view = { 5936, 1160 } },
    { "slatewash", "Slatewash", "The locals name gaps after whoever lost a quad in them. Moss has three.",
        0xd5ac88, point = "freestyleTrail", radius = 92 },
    { "jam", "LiPo Whoop Jam", "Micro racers queue up by the repair tent. Somebody is always looking for one more prop.",
        0xc0a6ff, point = "whoopJam", radius = 110, event = true },
    { "propstock", "Propstock Grounds", "Somebody brought a timing system to the fly-in. Somebody else brought a banjo. Both got a stage.",
        0xecc088, point = "alderQualifier", via = { "alderFinal" }, radius = 105, event = true },
    { "orchard", missions.places.orchardPad, "After the harvest, the owner opens the rows to FPV. The trees collect prop tips in lieu of rent.",
        0xa4daa5, point = "orchardPad", radius = 78 },
    { "thunderdome", "Thunderdome", "Spider gives two pilots the same obstacles. The crowd has strong opinions about which ruined them better.",
        0xf882a7, point = "domeHeat", via = { "domeSemi", "domeFinal" }, radius = 107, event = true },
    { "fox_run", "Fox Run Golf Course", "Groundskeepers fine golfers for divots. Five-inch racers prefer to call theirs unscheduled aeration.",
        0xb3db8b, point = "foxRun", radius = 96 },
    { "bash_break", "Bash & Break", "At the bash pits, a clean landing is a bonus. Walking back empty-handed is an achievement.",
        0xe9a068, point = "rcCar", via = { "rcBashTalk" }, radius = 67, view = { 4405, 1324 } },
    { "crosswind", "Crosswind Field", "Trainers climb past the windsock. Pilots, spotters, and one sleeping dog stay behind the line.",
        0x9cd3e7, point = "rcPlane", via = { "rcClubTalk", "rcHangarTalk", "rcHeliTalk" },
        radius = 67, view = { 4420, 482 } },
    { "switchyard", "Switchyard", "The pit crews argue over half a degree of toe. The timing loop settles it to the thousandth.",
        0xf8c572, point = "rcSprint", via = { "rcRaceTalk" }, radius = 67, view = { 8100, 1526 } },
    { "copper_canyon", "Copper Canyon", "The rig's got a winch, a shovel, and a tiny cooler. Nobody packed lunch for the driver.",
        0xe9a576, point = "rcCrawler", via = { "rcCrawlerTalk" }, radius = 67, view = { 5225, 2862 } },
    { "suncrest", "Suncrest Field", "The old hands land crosswind, then go right back to arguing over whose windsock reads better.",
        0xb6d596, point = "rcRidgePlane", radius = 67, view = { 7130, 3537 } },
    { "breakwater", "Breakwater Flats", "Crawlers come back from the flats with salt in their bearings and new opinions on tire inserts.",
        0x8fcbdb, point = "rcBreakwater", radius = 67, view = { 3310, 3020 } },
    { "creator_row", "Creator Row", "A whole crew will wait a day for the right light. They will give the editor six seconds of it.",
        0xaca4ed, point = "creatorPad", radius = 97 },
    { "freight", "Freight Works", "Spider calls it industrial freestyle. The truckers call it Tuesday and keep backing up.",
        0xf4ac7e, point = "freightPad", via = { "ghostVan" }, radius = 95 },
    { "red_tag_service", "Red Tag Loading Bays", "The receiving crew takes lunch at noon. The whoop crowd calls that a practice slot.",
        0xf27687, point = "mallService", via = { "faaStaging" }, radius = 82, view = { 2406, 735 } },
    { "parking_deck", "East Ridge Parking Deck", "A parking stub costs two bucks. Getting your quad back off the wrong level costs dignity.",
        0xf2a1bb, point = "garageDeck", radius = 86, view = { 2711, 815 } },
    { "waterfront_pullout", missions.places.followPad, "The follow-shot crew has two jobs. Make a normal drive look fast and keep the driver from waving.",
        0x82cddc, point = "followPad", radius = 77, view = { 2920, 1719 } },
    { "north_practice", "North Practice Path", "After dark, every LED build looks expensive. Then somebody asks what you paid for the camera.",
        0xc8b7ed, point = "parkAfterglow", radius = 83, view = { 1904, 165 } },
    { "depot_ramp", "Depot North Ramp", "After hours, somebody always claims they have permission. The depot crew would love to know who gave it.",
        0xe6ba8a, point = "hotBench", radius = 89 },
    { "breakwater_overlook", "Breakwater Overlook", "The postcard crowd wants a glassy creek. They get gulls, gusts, and one take they can actually use.",
        0x8ec3cf, point = "creekReel", radius = 81 },
    { "dockside_warehouse", "Dockside Warehouse", "It's the kind of paid shoot nobody puts on a reel. Even the client wants to stay out of the credits.",
        0xd9a986, point = "sideDoor", radius = 60, view = { 3468, 1722 } },
    { "orchard_listing", missions.places.mavixListing, "The listing agent calls it a country retreat. The aerial photographer asks about power lines.",
        0xe8bd87, cameraJob = 1, radius = 56, view = { 8020, 931 } },
    { "fairway_survey", "Fox Run Survey Pad", "The grounds crew wants a stitched map. They'd like proof of whose mower made that wavy stripe.",
        0xaad9a1, cameraJob = 2, radius = 71, view = { 5935, 2490 } },
    { "south_quay", "South Quay", "The tourism board asked for a cinematic sunset. The gulls are doing unpaid background work.",
        0x89c7df, cameraJob = 3, radius = 73, view = { 3250, 2190 } },
    { "breakwater_watch", "Breakwater Watch Pad", "The harbor crew pays for steady footage. The regulars compare landing percentages like lap times.",
        0x85c5c8, cameraJob = 4, radius = 71, view = { 3428, 2115 } },
    { "east_slips", "East Slips", "Test crews count a good day in returned aircraft. Boring footage is fine by them.",
        0x83bdcd, point = "calderPad", radius = 73, event = true },
    { "flood_supply", "Floodway Supply Yard", "The volunteers fly practice deliveries. The dock crew still claps when the boxes land upright.",
        0xdac48a, point = "supplyPad", radius = 81, event = true },
    { "faa_plaza", "FAA Plaza", "The sidewalk gets a lot of traffic. The FAA would like each person to produce a reason for it.",
        0x89b9ed, point = "faaCorner", via = { "recordDesk" }, radius = 66, view = { 2690, 626 } },
    { "slatewash_ridge", "Slatewash Ridge", "A clean ridge clip makes the bluff look effortless. Ask the spotter how long they held their breath.",
        0xe3a87c, point = "ridgeSurf", radius = 82, view = { 6990, 1270 } },
    { "food_court", "Red Tag Food Court", "The crew calls it a food court run. Half of them spend longer waiting for fries than flying.",
        0xf29ba1, door = "megaMall", roomPoint = "pad", brief = 2, radius = 54, view = { 545, 697 } },
    { "park_flight_field", "Park Practice Field", "The regulars lend beginners spare gates and unsolicited rates. Everyone gets their quad back eventually.",
        0x95dbad, point = "parkFlightPad", radius = 76, view = { 1760, 609 } },
}
Venues.entries = entries
local banks = { "venueSeen", "venueSeenMore", "venueSeenMissions" }
local legacyCount = 49

local rooms, roomZones, outdoor, ids = {}, {}, {}, {}
for i, venue in ipairs(entries) do
    local progressKey = "venue." .. venue[1]
    assert(Progress.valid(progressKey) and not ids[progressKey], "Invalid or duplicate venue ID: " .. venue[1])
    ids[progressKey] = true
    if i <= legacyCount then
        local bank = math.min(1+(i-1)//16, #banks)
        venue.bank, venue.bit = banks[bank], 1 << (i-1-16*(bank-1))
    else
        venue.progressKey = progressKey
    end
    venue.asset = "venue_" .. venue[1]
    if venue.roomPoint then
        roomZones[venue.door] = venue
    elseif venue.door then
        rooms[venue.door] = venue
    else
        if venue.cameraJob then venue.point = mavixJobs[venue.cameraJob].place end
        outdoor[#outdoor+1] = venue
    end
end

local function canShow(state, venue)
    if venue.progressKey then
        return not Progress.complete(state, venue.progressKey) and Progress.canRecord(state, venue.progressKey)
    end
    return ((state[venue.bank] or 0) & venue.bit) == 0
end

local function realDistance(g, venue, key, limit)
    local point = g.map[key]
    if not point then return end
    local distance = distance2(g.player.x, g.player.y, point[1], point[2])
    if distance >= limit or distance > venue.radius^2 or not g:locationKnown(key) then return end
    local index = venue.event and missions.expansionByPlace[key]
    if not index or not g.expansion:progressRequirement(missions.branches[index].expansion) then
        return distance
    end
end

local function cameraSiteKnown(state, index)
    return not index or index <= state.mavixCompleted
        or (index == state.mavixCompleted+1 and state.mavixAccepted == 1)
end

function Venues.find(g)
    local state, map, player = g.state, g.map, g.player
    if g.room then
        local venue = rooms[g.room.door]
        if venue and canShow(state, venue) then return venue end
        local zone = roomZones[g.room.door]
        if zone and canShow(state, zone) and state.mallBrief >= zone.brief then
            local point = g.room[zone.roomPoint]
            if distance2(player.x, player.y, point[1], point[2]) <= zone.radius^2 then return zone end
        end
        return
    end

    -- The nearest card owns its space after dismissal too, so neighbors do not stack.
    local selected, best = nil, math.huge
    for _, venue in ipairs(outdoor) do
        if cameraSiteKnown(state, venue.cameraJob) then
            if venue.area then
                local area = map[venue.area]
                area = area and (area.bounds or area)
                if not selected and area and player.x >= area[1] and player.x <= area[1]+area[3]
                    and player.y >= area[2] and player.y <= area[2]+area[4] then selected = venue end
            else
                local distance = realDistance(g, venue, venue.point, best)
                if distance then selected, best = venue, distance end
                if venue.via then
                    for _, key in ipairs(venue.via) do
                        distance = realDistance(g, venue, key, best)
                        if distance then selected, best = venue, distance end
                    end
                end
            end
        end
    end
    if selected and canShow(state, selected) then return selected end
end

function Venues.acknowledge(state, venue)
    if venue.progressKey then return Progress.finish(state, venue.progressKey) end
    state[venue.bank] = (state[venue.bank] or 0) | venue.bit
end

return Venues
