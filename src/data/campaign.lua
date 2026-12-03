local C = {}
C.audience = { studio = 1800, major = 2500 }
local majorSubs = "Reach 2,500 subs"

C.bits = {
    afterglow = 512, creator = 1024, orchard = 2048, freight = 4096,
    relay = 8192, supply = 16384, record = 32768, qualifier = 65536, final = 131072,
    whoopJam = 262144, jbInvite = 524288, domeHeat = 1048576, domeSemi = 2097152, domeFinal = 4194304,
    ghost = 8388608, hotBench = 16777216, golf = 33554432,
    skateReel = 67108864, creekReel = 134217728, sideDoor = 268435456,
}
local bit = C.bits

C.people = {
    rin = { name = "Rin Cutaway", portrait = "rin", color = 0x82d7d7, introBit = 33554432,
        tagline = "Creator Row producer", quote = "Give me a shot that earns its cut." },
}

C.places = {
    { "parkAfterglow", "North practice path" }, { "creatorPad", "Creator Row" },
    { "orchardPad", "Windbreak Orchard" }, { "freightPad", "Freight Works" },
    { "relayDock", "Floodway Harbor relay" }, { "supplyPad", "Flood drill supply pad" },
    { "recordDesk", "Airspace review desk" }, { "alderQualifier", "Propstock Grounds" },
    { "alderFinal", "Last Pack Cup flight line" },
    { "whoopJam", "LiPo Whoop Jam" }, { "jbInvitational", "JB Invitational staging" },
    { "domeHeat", "Thunderdome entrance" }, { "domeSemi", "Thunderdome catwalk" }, { "domeFinal", "Thunderdome main floor" },
    { "ghostVan", "Freight Works pullout" }, { "hotBench", "Depot north ramp" },
    { "foxRun", "Fox Run Golf Course" },
    { "skateReel", "West skate plaza" }, { "creekReel", "Breakwater overlook" },
    { "sideDoor", "Dockside pullout" },
}

C.jobs = {
    {
        bit = bit.afterglow, place = "parkAfterglow", title = "Park Afterglow", person = "bot", style = 5,
        gates = true, loop = true, laps = 2, drone = 1, permit = true, featured = 620, reel = "street",
        description = "Film the park's lamp line for Spider's local pilot feature.",
        contact = "Meet Bot at the north practice path", action = "Ask Bot about the lamp line",
        briefing = {
            { "bot", "People keep arguing about which sim feels most like this park. The park's right here." },
            { "bot", "The club put lights along the outside path. Give me two laps. Keep enough pack for the turn back to this pad." },
            { "spider", "Give me at least ten seconds on the sticks and a landing. I'll put the take on the channel." },
            { "player", "I know this place by the sidewalk. Let's see if the camera makes it look new." },
            { "spider", "We're finally testing the park physics. The park is undefeated." },
        },
    },
    {
        bit = bit.creator, place = "creatorPad", title = "Creator's Cut", person = "rin", style = 14,
        any = bit.afterglow | 8 | 16 | 1, anyText = "Finish Park Afterglow, Rolling Take, One More Take, or Back Hall Burn",
        follow = true, drone = 2, permit = true, partCert = true, shots = 3, shotSeconds = 7, followSpeed = 52, shotLegs = { 2, 3, 4 },
        subGoal = C.audience.studio, subText = "Reach 1,800 subs for Creator Row",
        cash = 720, featured = 8500, reel = "film",
        description = "Film the studio van across three stretches of Creator Row for an opening credit and a featured upload.",
        contact = "Meet Rin at the Creator Row studio", action = "Hear Rin's studio brief",
        briefing = {
            { "rin", "That van has our set inside. The director wants the delivery in the opening credits. If we miss it, the whole crew will wait a day for another take." },
            { "rin", "Get a steady shot along the studio row. Pick the van back up at the turn, then follow it down the next block." },
            { "player", "Three takes on one pack. I'll leave you enough room to cut between them." },
            { "spider", "If you catch the van driver doing his own stunts, he's gonna ask for a credit too." },
        },
    },
    {
        bit = bit.orchard, place = "orchardPad", title = "Orchard Cut", person = "jb", style = 7,
        prerequisite = 2, unlockText = "Complete House Call", gates = true, freestyle = true, loop = false,
        drone = 3, permit = true, subs = 6200, reel = "freestyle", subGoal = C.audience.major, subText = majorSubs,
        description = "Cut a freestyle reel at Windbreak Orchard, from the cedar gap to the farm lane.",
        contact = "Meet JB at Windbreak Orchard", action = "Ask JB about the farm line",
        briefing = {
            { "jb", "The grower lets the club fly here after picking. The course map came on the back of a crate label." },
            { "jb", "Twelve openings through the trees, stone and old farm gear. Get the camera down the line before each gap." },
            { "player", "The video starts in the orchard and comes out by the barn. That's a full story on one pack." },
        },
    },
    {
        bit = bit.freight, place = "freightPad", title = "Freight Hold", person = "spider", style = 6,
        any = bit.creator | bit.orchard | bit.afterglow, anyText = "Finish an orchard, park or Creator Row run",
        gates = true, drone = 1, mallWins = 1, pressure = true, risk = { 9, 25, 36 }, subGoal = C.audience.major, subText = majorSubs,
        cash = 390, extra = 320, subs = 4400, reel = "street",
        description = "Take Spider's paid commission for a freight yard clip. The full line pays extra.",
        contact = "Meet Spider at Freight Works", action = "Hear Spider's freight pitch",
        briefing = {
            { "spider", "I'll pay $390 for one pass at the old depot. Get all seven marks and I'll put in another $320." },
            { "player", "Is this a booking or another fence situation?" },
            { "spider", "Fence situation. If the feed goes to land order, bring it home with what you've got." },
        },
    },
    {
        bit = bit.relay, place = "relayDock", title = "Proof of Signal", person = "mina", style = 5,
        prerequisite = 128, unlockText = "Complete The Uncut Take", workshop = true, sealed = true,
        gates = true, station = "relay", hold = 4,
        prototype = true, permit = true, cash = 760, subs = 19500, reel = "relief",
        description = "Hold the relay over four moving volunteer boats so the clinics can check in for the hearing.",
        contact = "Meet Mina at the Floodway Harbor relay", action = "Ask Mina about the emergency relay",
        briefing = {
            { "mina", "Holt got the vote paused and secured a hearing. She has your clearance on tape. Now the board needs to see who relies on this relay." },
            { "player", "The footage clears me. These tests are for the crews that might lose contact in the next flood." },
            { "mina", "Pretend the shore repeaters are down. Follow each of the four moving boat markers and match its drift until the meter fills." },
            { "mina", "Land back here after all four check-ins. The clinics have their own logs, so the board can verify every call." },
            { "spider", "I got the dock clock in frame. I finally found the one time live chat actually wants a timestamp." },
        },
    },
    {
        bit = bit.supply, place = "supplyPad", title = "Cold Pack", person = "kitmarin", style = 3,
        prerequisite = bit.relay, unlockText = "Complete Proof of Signal", sealed = true, gates = true, station = "drop", hold = 2.25,
        prototype = true, permit = true, cash = 920, subs = 32500, reel = "relief",
        description = "Deliver exercise packs to five mats around the harbor and record the receipts.",
        contact = "Meet Kit at the flood drill supply pad", action = "Load the exercise packs",
        briefing = {
            { "kitmarin", "All four calls made it through. During the flood the clinic could call for medicine, but the road to it had washed out." },
            { "player", "So we fly the medicine over the road closure. How many deliveries do we need for the drill?" },
            { "kitmarin", "Five practice cold packs, five marked mats. Hold steady in each circle until the meter fills and you get a delivery receipt." },
            { "kitmarin", "Take the outside lane around the buildings. Bring the rig home with all five receipts." },
            { "spider", "I finally got the dock crew and live chat cheering for the same thing. A signed delivery receipt." },
        },
    },
    {
        bit = bit.record, place = "recordDesk", title = "On the Record", person = "holt", style = 1,
        prerequisite = bit.relay | bit.supply, unlockText = "Complete the Floodway Harbor flood drill", sealed = true,
        cash = 1000, subs = 90000,
        description = "File the volunteers' drill logs with Holt and hear what the board decided.",
        contact = "Bring the test record to Holt outside FAA headquarters", action = "File the exercise record with Holt",
        briefing = {
            { "holt", "I played your launch clearance at the hearing. The clinics brought their own records of four check-ins and five deliveries from the drill." },
            { "player", "Here are the volunteers' logs for the file. Same times, same drops." },
            { "holt", "My bosses asked me to stick to Calder's clip. I played the whole recording and put my name on the report." },
            { "player", "And SkyGrid?" },
            { "holt", "The board voted it down. DJX has to return the crates. Skynet stays off the controls, and I'm voiding your theft report." },
            { "holt", "Calder's file is with investigations. The signatures are public. If my office gives your crew trouble over the relay, call me." },
            { "spider", "Everybody on that pier gets a credit. Deputy, I can put you down as a guest appearance if you want." },
            { "holt", "Spell 'Deputy' right. Propstock's taking entries out at Sasquatch Marsh. Tell Shaggs I sent you." },
            { "player", "A race, a good line, and nobody cutting my footage into evidence. I'm in." },
        },
    },
    {
        bit = bit.qualifier, place = "alderQualifier", title = "Last Pack Qualifier", person = "shaggs", style = 18,
        any = 4 | 256 | bit.orchard, anyText = "Clear Meadow Open, Slatewash or the orchard",
        subGoal = C.audience.major, subText = majorSubs,
        gates = true, race = true, permit = true, drone = 3, best = "alderBest", qualify = 105, goldSeconds = 57,
        subs = 28000, reel = "race",
        description = "Run three timed laps to earn a spot in the Last Pack Cup at Propstock.",
        contact = "Meet Shaggs at Propstock", action = "Enter the Last Pack Qualifier",
        briefing = {
            { "shaggs", "Three laps of the outer field. Get home in a hundred and five seconds and your name goes on the board." },
            { "shaggs", "The Last Pack Cup line changes direction at the sheds. This is your chance to learn where everything is." },
            { "player", "I've seen your laps. If I can make three of mine look like that, I'll have a video worth posting." },
        },
    },
    {
        bit = bit.final, place = "alderFinal", title = "Last Pack Cup", person = "vanny", style = 7,
        prerequisite = bit.qualifier | bit.record, unlockText = "Qualify at Propstock and finish the main story",
        arcadeCrew = true,
        cashGoal = 700, cashText = "Raise $700 for the Last Pack Cup",
        gates = true, race = true, permit = true, drone = 3, best = "invitationalBest", goldSeconds = 61,
        subs = 330000, reel = "race", final = true,
        description = "Race the Propstock infield for the Cup and a citywide broadcast.",
        contact = "Meet Capt Vanny at the Last Pack Cup flight line", action = "Enter the Last Pack Cup",
        briefing = {
        { "frankie", "Lane's clear behind me. Save your battery for the inside turn." },
            { "vanny", "Three laps. Infield today. Keep the pack for the last turn by the sheds." },
            { "spider", "PROPSTOCK, MAKE SOME NOISE. The whole city is watching the Last Pack Cup. Bot bought a tie-dye shirt for this." },
            { "player", "A clean race and a clean recording. Let's see what the city does with that." },
        },
    },
    {
        bit = bit.whoopJam, place = "whoopJam", title = "LiPo Whoop Jam", person = "vega", style = 10,
        any = bit.afterglow | 1, anyText = "Finish Park Afterglow or Back Hall Burn",
        subGoal = C.audience.major, subText = majorSubs,
        gates = true, race = true, permit = true, drone = 1, best = "jamBest", goldSeconds = 49,
        description = "Race three Tiny Whoop laps in front of the festival crowd.",
        subs = 13200, reel = "street",
        contact = "Meet Vega at the LiPo Whoop Jam gates", action = "Enter the Whoop Jam main course",
        briefing = {
            { "bot", "Somebody brought a hot plate for soldering. Somebody else is making breakfast on it. The culture is alive." },
            { "vega", "Welcome to the Jam. Swap tables, flight demos, food trucks, and three laps on the main course." },
            { "defy", "This is where the people you met online hand you a charger in real life." },
            { "player", "I'm putting the whole crowd in the shot. Then I'm going after that finish stripe." },
        },
    },
    {
        bit = bit.jbInvite, place = "jbInvitational", title = "JB Invitational", person = "jb", style = 7,
        prerequisite = 2, unlockText = "Complete House Call", drone = 3, gates = true, race = true, permit = true,
        subGoal = C.audience.major, subText = majorSubs,
        best = "jbInviteBest", goldSeconds = 43, subs = 19600, reel = "race",
        description = "Chase a podium on JB's neighborhood course from his driveway to the back field.",
        contact = "Meet JB at the start in his driveway", action = "Enter JB's backyard FPV race",
        briefing = {
            { "jb", "You came by on a quiet day last time. Today the whole club's in my driveway." },
            { "jb", "Three laps around the house and up the back field. The neighbors know about it. Keep your line inside the marks." },
            { "shaggs", "He said backyard race. He meant your thumbs better be warmed up." },
            { "player", "A start line in the driveway and a crowd at the shed. This one's going up tonight." },
        },
    },
    {
        bit = bit.domeHeat, place = "domeHeat", title = "Thunderdome Heat", person = "spider", style = 6,
        any = bit.orchard | 256 | bit.whoopJam, anyText = "Finish Slatewash, Orchard Cut or Whoop Jam",
        subGoal = C.audience.major, subText = majorSubs,
        gates = true, freestyle = true, loop = false, permit = true, drone = 3, best = "domeHeatBest",
        duel = { opponent = "Vega FPV", score = 63, pace = 118 }, subs = 16200, reel = "freestyle",
        description = "Beat Vega's freestyle score to advance in Spider's bracket.",
        contact = "Meet Spider at the Thunderdome entrance", action = "Take the Thunderdome opening heat",
        briefing = {
            { "spider", "THUNDERDOME. TWO PILOTS ENTER. ONE LEAVES WITH THE NEXT MATCH." },
            { "vega", "It's freestyle. I fly my line while you fly yours. The judges count clean gaps, control, and the landing." },
            { "spider", "Finish the whole line. Keep the lens pointed into each gap. Beat Vega's score or the board sends you back to the heat." },
            { "player", "I didn't come all the way out here to be somebody else's warmup." },
        },
    },
    {
        bit = bit.domeSemi, place = "domeSemi", title = "Thunderdome Semifinal", person = "spider", style = 6,
        prerequisite = bit.domeHeat, unlockText = "Win the Thunderdome opening heat", gates = true, freestyle = true,
        loop = false, permit = true, drone = 3, best = "domeSemiBest",
        duel = { opponent = "Moss Rippin", score = 74, pace = 141 }, subs = 36700, reel = "freestyle",
        description = "Fly the catwalk line against Moss Rippin for a place in the finals.",
        contact = "Meet Spider at the catwalk start", action = "Enter the Thunderdome semifinal",
        briefing = {
            { "moss", "The catwalk has two exits. The good one looks like a wall until you're in it." },
            { "spider", "MOSS RIPPIN. SLATEWASH LEGEND. YOUR FIRST HEAT WAS A NICE LITTLE INTRODUCTION." },
            { "player", "I'll take the line I can finish. Then I'll make it fast." },
        },
    },
    {
        bit = bit.domeFinal, place = "domeFinal", title = "Thunderdome Finals", person = "spider", style = 6,
        prerequisite = bit.domeSemi, unlockText = "Win the Thunderdome semifinal", gates = true, freestyle = true,
        loop = false, permit = true, drone = 3, best = "domeFinalBest", final = true,
        duel = { opponent = "FrankieFPV", score = 81, pace = 157 }, subs = 390000, reel = "freestyle",
        description = "Outscore FrankieFPV on the main floor to win Thunderdome.",
        contact = "Meet Spider on the Thunderdome main floor", action = "Enter the Thunderdome Finals",
        briefing = {
            { "spider", "LI-PO CITY. THIS IS THE FINAL. FRANKIE FPV. ONE PACK, ONE LINE, ONE WINNER." },
        { "frankie", "Leave the last gap for last. It has ruined a lot of good runs." },
            { "vanny", "Whole floor is live. The last gap is tighter than it looks." },
            { "player", "I used to watch this from my phone behind the shop. Let's put my name on that board." },
        },
    },
    {
        bit = bit.ghost, place = "ghostVan", title = "Ghost the Van", person = "bot", style = 5,
        prerequisite = bit.freight, unlockText = "Complete Freight Hold", drone = 2, follow = true,
        shots = 2, shotSeconds = 4.6, followSpeed = 64, suspect = true, cash = 690, subs = 12200, reel = "film",
        description = "Get two angles of the Cutline van for Bot's paid footage job.",
        contact = "Meet Bot at the Freight Works pullout", action = "Ask Bot about the rival crew's van",
        briefing = {
            { "bot", "The Cutline crew got an early test frame. They keep bragging the tune can save a turn nobody else makes." },
            { "player", "We could ask them to let me fly it." },
            { "bot", "I did. They asked me to leave the parking lot. I'll pay $690 for two shots of their van through the depot." },
            { "player", "I want a frame that can make that turn. I'll follow it." },
            { "spider", "Chat, welcome to the world's least relaxing car commercial." },
        },
    },
    {
        bit = bit.hotBench, place = "hotBench", title = "Hot Bench", person = "bot", style = 5,
        prerequisite = bit.ghost, unlockText = "Complete Ghost the Van", drone = 3, gates = true, carry = 2,
        deadline = 32, cash = 980, subs = 18600, reel = "street",
        description = "Run Bot's depot line for cash and a motor upgrade before the alarm fills.",
        contact = "Meet Bot at the depot's north ramp", action = "Hear Bot's prototype job",
        briefing = {
            { "bot", "You found their bench. I want the test frame off it. This is the part where you're supposed to tell me no." },
            { "player", "They trust that turn at full stick. I want to know what that feels like." },
            { "bot", "Run the marked line. The second mark picks up the frame. Get the whole load home before the depot alarm fills." },
            { "player", "I'm posting the flight. If they recognize it, they can come talk to me." },
        },
    },
    {
        bit = bit.golf, place = "foxRun", title = "Fox Run Open", person = "shaggs", style = 18,
        gates = true, race = true, permit = true, drone = 3, best = "golfBest", goldSeconds = 58,
        subGoal = C.audience.major, subText = majorSubs,
        subs = 4500, reel = "race",
        description = "Chase a podium on a three-lap Five-inch race through the back greens.",
        contact = "Meet Shaggs by the Fox Run clubhouse", action = "Enter the Fox Run Open",
        briefing = {
            { "shaggs", "Club hired us after closing. Three laps, from the clubhouse around the back greens. The bunkers make the fast line look wider than it is." },
            { "spider", "Chat, I'm being told twelve over par is a golf expression. Your lap time is still your lap time." },
            { "player", "I'll bring the five-inch back over the same patch of grass I left from." },
        },
    },
    {
        bit = bit.skateReel, place = "skateReel", title = "Skate Plaza One-Take", person = "flick", style = 22,
        gates = true, loop = true, laps = 2, drone = 1, permit = true, featured = 700, reel = "street",
        description = "Film bowl airs, stair gaps, and rail grinds at East Ridge for a featured video.",
        contact = "Meet Flick at the west end of the skate plaza", action = "Ask Flick about the skate plaza shoot",
        briefing = {
            { "flick", "East Ridge skate night. The bowl crew's airing out and the street crew has the stairs and rail. We've got our own camera line." },
            { "flick", "Take the Tiny Whoop from the painted pad. Two loops. Use the flat to swing around for the bowl again, then keep it rolling back to the pad." },
            { "player", "I'll make the bowl look as big as it felt the first time I dropped in." },
            { "spider", "I'll run it on the channel and tag your pilot page if you land with the whole line." },
        },
    },
    {
        bit = bit.creekReel, place = "creekReel", title = "Creekside Postcard", person = "spider", style = 6,
        mallWins = 1, gates = true, drone = 1, permit = true, featured = 800, reel = "street",
        description = "Give the Breakwater shoreline a one-take flyby for the channel.",
        contact = "Meet Spider at the Breakwater overlook", action = "Ask Spider about the Breakwater video",
        briefing = {
            { "spider", "Chat thinks the city ends at the Red Tag parking lot. I booked the Breakwater path. Show them the shoreline." },
            { "spider", "Fly the marked line from the gravel pad and land here to post the whole take. Give me ten seconds of piloted footage, minimum." },
            { "player", "I'll get the warehouses at the start and bring the creek into view on the turn." },
            { "spider", "I can put it in tonight's feature. Keep it clean and this will do numbers." },
        },
    },
    {
        bit = bit.sideDoor, place = "sideDoor", title = "Side Door Footage", person = "bot", style = 5,
        mallWins = 1, gates = true, drone = 1, flyby = true, private = true, suspect = true,
        cameraTarget = "sideDoorSubject", flybyDistance = 52, cash = 285,
        description = "Circle Mostly Declared Imports and record six moving angles for Bot's client.",
        contact = "Meet Bot at the dockside pullout", action = "Hear Bot's private filming offer",
        briefing = {
            { "bot", "A buyer wants to see what goes in and out of Mostly Declared Imports. Two eighty-five if you cover every side of the building." },
            { "player", "When somebody pays that much for a warehouse, they're buying something that isn't a warehouse." },
            { "bot", "Start on the loading doors and circle the warehouse. Keep it in frame through all six windows. Give each recording bar time to fill." },
            { "player", "It's a strange job. I'll take it. I could use the money for a better frame." },
            { "spider", "You bought me fries in exchange for a blank stream slot. I'm pretending this is a sponsorship." },
        },
    },
}

C.goal = 1000000
C.chapters = { "Dumpster Demo", "Underground Famous", "The Algorithm", "Permit Pending", "Public Menace", "Grand Finale" }
C.styles = { street = 1, film = 2, freestyle = 4, race = 8, relief = 16 }
C.sponsors = {
    { bit = 1, name = "Sidewall Media", cash = 280, subs = 5000, clips = 3, rad = 55, subGoal = C.audience.major,
        any = bit.afterglow | bit.skateReel | bit.creekReel | bit.freight | 1,
        need = "2,500 subs, 3 qualifying clips, RAD 55 and a park or street clear" },
    { bit = 2, name = "Cutaway Collective", cash = 570, subs = 42000, styles = 2,
        any = bit.creator | bit.orchard, need = "Creator's Cut or Orchard Cut plus 2 reel styles" },
    { bit = 4, name = "Relay Fund", cash = 830, subs = 120000,
        all = bit.record, need = "Finish the main story" },
    { bit = 8, name = "Blue Beast Broadcast", cash = 1500, subs = 180000,
        all = bit.qualifier, rad = 75, need = "Qualify at Propstock and reach RAD 75" },
    { bit = 16, name = "Citywide Premiere", cash = 3000, subs = 250000,
        all = bit.domeFinal, finalRad = 82, styles = 4, need = "Win Thunderdome Finals at RAD 82 and post 4 reel styles" },
}

C.rivals = {
    { name = "Spider Streamer", subs = 18000, pace = 175 },
    { name = "Moss Rippin", subs = 67000, pace = 270 },
    { name = "FrankieFPV", subs = 212000, pace = 425 },
    { name = "CaptVanny", subs = 369000, pace = 540 },
    { name = "Shaggs / Blue Beast", subs = 520000, pace = 630 },
}

C.outfits = {
    { name = "Street hoodie", style = 4 }, { name = "Cutaway jacket", style = 15, sponsor = 2 },
    { name = "Relay crew vest", style = 16, sponsor = 4 },
    { name = "Thunderdome champion shirt", style = 17, cleared = bit.domeFinal },
}

C.spectators = {
    { 1796, 2855, 2, "I brought six packs and charged five of them.", "Has anybody seen a blue whoop? It's probably still on the roof." },
    { 1896, 2898, 11, "Prop swap's over there. Free if you know what size you need.", "Somebody took my last clockwise prop." },
    { 2040, 2778, 9, "Analog looks like a pizza oven. I love it.", "They moved the start under that banner. Just follow the little arrows." },
    { 2154, 2888, 3, "That's a soldering tent with a registration table attached.", "One guy screamed about his VTX, and three people had the part he needed." },
    { 2253, 2870, 8, "I'm here for the swap table. The batteries were a mistake.", "I said I was only buying props. Now I have a second radio." },
    { 2357, 2972, 7, "You can watch the final from the food truck line.", "They race the same little frames I fly around my couch." },
    { 6190, 965, 3, "JB said bring a chair. He meant all the chairs.", "The driveway's become a proper start line." },
    { 6285, 971, 12, "You can see the whole back field from this bench.", "If you knock the beanbag off the start arch, you owe JB a beanbag." },
    { 6374, 947, 9, "Who let Shaggs set the pace lap?", "The turnaround up by the trees is the one to practice." },
    { 6598, 781, 3, "Vega's got the first side of the bracket. I want to see him against Frankie.", "Goggles down. Heat's up." },
    { 6744, 726, 8, "This is the only event I know with a designated prop sweeper.", "I can hear a five-inch from the parking lot." },
    { 7010, 933, 11, "If you tag that rail in the semifinal, the judges see it.", "Moss makes the fade through that corner look easy." },
    { 7362, 974, 10, "A final with Frankie. You got a fresh pack?", "Last round. The whole floor's watching." },
    { 7458, 975, 2, "Two pilots on the stream and we're all holding our breath.", "I came for the wrecks, stayed for the landing." },
    { 1035, 3054, 7, "Last Pack timing desk is under the tie-dye tent.", "I got three laps out of the same pack." },
    { 1182, 3034, 3, "CaptVanny hasn't looked away from that field all morning.", "That's the infield finals course. It's tighter in person." },
}

return C
