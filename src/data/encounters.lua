local hardware = require("data.hardware")
local rc = require("data.rc")
local E = {}

E.people = {
    gearKev = { name = "LuGear-Kev", portrait = "gearKev", color = 0x93ceb6, introBit = 16,
        tagline = "REDDIT PARK REGULAR", quote = "The races never run out." },
    nils = { name = "Nils Voss", portrait = "nils", color = 0xa8c2da, introBit = 32,
        tagline = "SIM PHYSICS PURIST", quote = "I know exactly why that propwash feels wrong." },
    ash = { name = "Ash Dayvis", portrait = "ash", color = 0xf5a1b9, introBit = 64,
        tagline = "LAP TIME SPECIALIST", quote = "Give me a clean lap and splits I can trust." },
    lou = { name = "Lou Rocket", portrait = "lou", color = 0xf1be76, introBit = 128,
        tagline = "FREESTYLE COURSE BUILDER", quote = "Give me a blank map. I'll find a line." },
    defy = { name = "DefyGravityFPV", preserveCase = true, portrait = "defy_avatar", color = 0x84e1c7, introBit = 256,
        tagline = "absolute nobody", quote = "FPV all the things" },
    parkNewbie = { name = "New Pilot", portrait = "park_newbie", color = 0xb4dec6 },
    parkRegular = { name = "Park Regular", portrait = "park_regular", color = 0xe8a876 },
    parkBuilder = { name = "Rookie Ray", portrait = "ari", color = 0xf3be91 },
    lane = { name = "Lens Lane", portrait = "lane", color = 0x9bd1db },
    glen = { name = "Glen Mercer", portrait = "glen", color = 0xb1baeb },
    frankie = { name = "FrankieFPV", portrait = "frankie", color = 0xf28279, introBit = 512,
        tagline = "CINEMATIC FPV", quote = "I'm here for the shot." },
    vanny = { name = "Capt Vanny", portrait = "vanny", color = 0x82b9ed, introBit = 1024,
        tagline = "FACTORY RACE PILOT", quote = "The clock's already running." },
    shaggs = { name = "Shaggs FPV", portrait = "shaggs", color = 0xf3b85c, introBit = 2048,
        tagline = "BLUE BEAST TEAM CAPTAIN", quote = "One line. Make it worth watching." },
    wren = { name = "Wren Betts", portrait = "wren", color = 0xe1a778, introBit = 8192,
        tagline = "BETAWING MAINTAINER", quote = "I can fix a flight controller on a park bench." },
    vera = { name = "Vern Edge", portrait = "vera", color = 0x86c6ba, introBit = 16384,
        tagline = "EDGETUNE MAINTAINER", quote = "Tell me the version and what you actually pressed." },
    eli = { name = "Eli Press", portrait = "eli", color = 0x90afdd, introBit = 32768,
        tagline = "EXPRESSLINK MAINTAINER", quote = "Works on my radio is the start of a bug report." },
    soot = { name = "Ranger Soot", portrait = "soot", color = 0xe4c383, introBit = 67108864,
        tagline = "LIPO COUNTY RANGER SERVICE", quote = "Use a smoke stopper. This bench isn't a campsite." },
    flick = { name = "Flick FPV", portrait = "flick", color = 0x9bdbca, introBit = 134217728,
        tagline = "CINEWHOOP CAMERA PILOT", quote = "My tripod used to have wheels." },
    ipaRegular = { name = "IPA Regular", portrait = "ipaRegular", color = 0xf3aac5 },
    tapRegular = { name = "Taproom Regular", portrait = "tapRegular", color = 0xc6a4e3 },
    tess = { name = "Tess Tapline", portrait = "tess", color = 0xf4a48d, introField = "tessSeen",
        tagline = "BEER GOGGLES BARTENDER", quote = "Buzzed sim flying is always legal." },
    headroom = { name = "Infinity FPV", portrait = "headroom", color = 0x95decb, introId = "headroom",
        tagline = "TINY WHOOP TRICK TUTORIALS", quote = "The gap looks bigger when it isn't your quad." },
    wade = { name = "Wade Axle", portrait = "wade", color = 0xe6b17d, introBit = 268435456,
        tagline = "BASH & BREAK REGULAR", quote = "I had steering until I needed it." },
}

E.people.parkPilot = { name = "/r/fpv pilot", portrait = "local", color = 0xa6d3b7 }
E.arenaGuests = { frankie = "arenaWestConcourse", vanny = "arenaEastPits" }

E.cast = {
    { id = "gearKev", district = "redditPark", x = 20, y = -8, style = 2, facing = "w" },
    { id = "nils", district = "redditPark", x = -41, y = -50, style = 3, facing = "s" },
    { id = "ash", district = "redditPark", x = 90, y = -50, style = 4, facing = "e" },
    { id = "lou", district = "redditPark", x = 102, y = 61, style = 8, facing = "w" },
    { id = "defy", district = "redditPark", x = -40, y = 91, style = 19, facing = "n" },
    { id = "parkPilot", district = "parkFlightPad", x = -17, y = 15, style = 10 },
    { id = "moss", district = "parkFlowChat", x = -22, y = -12, style = 8 },
    { id = "rin", district = "parkFlowChat", x = 23, y = -15, style = 4 },
    { id = "vega", district = "parkFlowChat", x = -20, y = 16, style = 10 },
    { id = "lane", district = "parkFlowChat", x = 21, y = 16, style = 1 },
    { id = "parkNewbie", district = "parkPlayground", x = -17, y = 17, style = 24 },
    { id = "parkRegular", district = "parkMotionDemo", x = 5, y = -5, style = 25 },
    { id = "parkBuilder", district = "parkBuildBench", x = -5, y = 6, style = 29 },
    { id = "lane", district = "cameraPlaza", x = -44, y = -8, style = 1, controller = hardware.camera },
    { id = "glen", district = "djxDemoBlock", x = 0, y = 0, style = 3, controller = hardware.motion },
    { id = "frankie", district = E.arenaGuests.frankie, x = 0, y = 0, style = 7 },
    { id = "vanny", district = E.arenaGuests.vanny, x = 0, y = 0, style = 5 },
    { id = "shaggs", district = "voltBison", x = 11, y = -27, style = 18 },
    { id = "wren", district = "devAlley", x = -29, y = 3, style = 2 },
    { id = "vera", district = "devAlley", x = -2, y = -5, style = 3 },
    { id = "eli", district = "devAlley", x = 24, y = 2, style = 5 },
    { id = "soot", district = "rangerPost", x = 0, y = 0, style = 13 },
    { id = "wade", district = "rcBashTalk", x = 0, y = -5, style = 11 },
    { id = "dale", district = "rcClubTalk", x = -15, y = -7, style = 12 },
    { id = "bev", district = "rcClubTalk", x = 17, y = -10, style = 3 },
    { id = "joss", district = "rcHangarTalk", x = 0, y = 0, style = 12 },
    { id = "pinwheel", district = "rcHeliTalk", x = 0, y = 0, style = 29, facing = "e" },
    { id = "ollie", district = "rcCrawlerTalk", x = -14, y = -3, style = 13 },
    { id = "ruthstone", district = "rcCrawlerTalk", x = 14, y = 1, style = 3 },
    { id = "juneking", district = "rcRaceTalk", x = -13, y = -4, style = 9 },
    { id = "nicoapex", district = "rcRaceTalk", x = 14, y = 1, style = 15 },
}

E.discussions = {
    beerBartender = {
        room = "beerInterior", title = "Tess behind the bar",
        lines = {
            { "tess", "Tap list's up there. Three California IPAs." },
            { "player", "Do you fly, or just watch their clips?" },
            { "tess", "Never flown. I run the tab and the replay button. Get through a gate sideways and I'll put your clip on the big screen." },
            { "player", "What do you pour for someone who doesn't like hops?" },
            { "tess", "Lager is what I rinse the glasses with. What can I pour you?" },
        },
    },
    beerRegulars = {
        room = "beerInterior", start = "Chat with the IPA regulars",
        lines = {
            { "ipaRegular", "Wait, you're really an FPV pilot? Are you seeing anyone?" },
            { "player", "My spotter. We fly Saturdays." },
            { "tapRegular", "That's the first time I've heard a spotter ruin a date." },
        },
        replies = {
            {
                { "tapRegular", "My last boyfriend couldn't fly freestyle to save his life. Think you could do better?" },
                { "player", "I can send him a few drills." },
                { "tapRegular", "I didn't say I wanted him back." },
            },
            {
                { "ipaRegular", "Can I get your number? I want to see you again." },
                { "player", "Raceband Six. That's where you'll find me." },
                { "tapRegular", "A number she can text, sweetheart." },
            },
            {
                { "tapRegular", "Want to get dinner after you fly?" },
                { "player", "I've still got three packs left." },
                { "tapRegular", "You're on a Tiny Whoop. So I'll see you in eight minutes." },
                { "player", "Nine if I keep it smooth." },
            },
            {
                { "ipaRegular", "I'd like to see you without those goggles." },
                { "player", "I'm on YouTube. Search for LiPo City FPV. You'll find me." },
                { "tapRegular", "She wants the pilot in the shot this time." },
            },
            {
                { "tapRegular", "I like a freestyle pilot who takes his time. You ever go slow on purpose?" },
                { "player", "Sure. I set the rates low when somebody new is on the sticks." },
                { "ipaRegular", "I think he just put you in beginner mode." },
            },
        },
    },
    beerChuggy = {
        room = "beerInterior", start = "Talk to Chuggy-FPV",
        lines = {
            { "blunte", "I came here to get away from work. Somebody put an XT60 next to my coaster." },
            { "player", "That's a pretzel." },
            { "blunte", "Huh. I wondered why the polarity marks were salt." },
        },
    },
    beerHeadroom = {
        room = "beerInterior", start = "Talk to Infinity FPV",
        lines = {
            { "headroom", "I'm filming a whoop trick tutorial. First, find a bar stool. Then find your exit." },
            { "player", "What if I hit the stool?" },
            { "headroom", "Then it's a troubleshooting video. Those get more views anyway." },
        },
    },
    beerGoggles = {
        room = "beerInterior", unlock = 5,
        save = "beerTalk", start = "Join the back-booth meetup", revisit = "Catch up in the booth",
        complete = "Beer Goggles meetup heard.",
        lines = {
            { "spider", "Welcome to the back booth. The bartender just used the words coastal terroir to describe a pint." },
            { "bot", "The tap list says analog finish. That's a fancy way to say it cuts out halfway through." },
            { "spider", "You ever see Switchstep? The guy who shot it is right here. Flick, show them the longboard clip." },
            { "flick", "First thing I shot with a cinewhoop. I used to push a board with a camera in my hand just to get that low." },
            { "player", "Right there, when the dancer starts to cross his feet. I thought you were losing him." },
            { "flick", "I hung back so you could see the footwork. Then I came around when he spun. He was setting the pace the whole time." },
            { "player", "I want a clip people rewind like that. Anybody know a skater who can do the same turn twice?" },
            { "flick", "Ask one. Tell them they'll get the good footage. That's how I got a second try." },
        },
    },
    redditPark = {
        save = "parkTalk", parkKarma = true, start = "Talk to the picnic group", revisit = "Talk to the group again",
        reward = { label = "Discover Reddit Park", subscribers = 300,
            shoutout = "Chat wants in on that park debate. Go sub to our pilot! +%d subs." },
        lines = {
            { "gearKev", "Which FPV sim is best? We never settle that one. Somebody asks again every time we open a lobby." },
            { "gearKev", "Takeoff FPV for me. The whole crew can race in one lobby all night." },
            { "spider", "LIVE at /r/fpv Park. A huge argument is brewing over which sim is best. Kev just put Takeoff on the board.", "newsBreak" },
            { "nils", "Flow Zone has the best physics. If it were half as fun as it is accurate, I'd never leave." },
            { "ash", "VeloRotor. The split times tell me exactly where I'm losing a race." },
            { "lou", "StillFlying. I can tune everything and build whatever line I want." },
            { "defy", "Stick time is stick time - they all make you a better pilot. Play the one that's fun for you." },
        },
    },
    parkPlayground = {
        save = "playgroundTalk", parkKarma = true, start = "Talk to the pilot by the playground", revisit = "Revisit the playground chat",
        lines = {
            { "parkNewbie", "I need to build the cheapest FPV drone possible. I've got $20. Please, somebody just send me the link." },
            { "player", "Did you do any research at all?" },
            { "parkNewbie", "I googled 'cheapest FPV drone full kit free shipping.' Everything was over twenty. What's the actual link?" },
            { "player", "Does that twenty have to cover the radio and goggles too?" },
            { "parkNewbie", "Obviously. And a battery. I can do twenty-one if shipping's free." },
            { "player", "Start with a sim. Ask JB about a used Tiny Whoop and check what comes in the box." },
            { "parkNewbie", "Sure. Does JB have a link?" },
        },
    },
    parkMotionDemo = {
        save = "parkMotionTalk", parkKarma = true, title = "Motion Controller Demo",
        prerequisite = "playgroundTalk", need = "Talk to the pilot by the playground",
        start = "Ask about the Motion Controller", revisit = "Revisit the Motion Controller demo",
        lines = {
            { "parkRegular", "I'm an FPV pilot too. DJX FPV with the Motion Controller. It's real FPV with autopilot. I call it hands-free freestyle." },
            { "player", "Have you crashed it yet?" },
            { "parkRegular", "Nah. The drone hasn't let me crash yet. You guys have that setting too, right?" },
            { "player", "Yeah. Mine's a bag of spare props." },
        },
    },
    parkBuildBench = {
        save = "parkBuildTalk", parkKarma = true, title = "First Build", start = "Talk to the rookie about a first build",
        prerequisite = "parkMotionTalk", need = "Visit the Motion Controller demo",
        revisit = "Revisit the first build chat",
        lines = {
            { "parkBuilder", "I want to build my own FPV drone. How do you build one? Where do I even start?" },
            { "player", "Did you try Google?" },
            { "parkBuilder", "Yeah. I searched 'drone parts' and bought four propellers. Is that most of it?" },
            { "player", "(Sigh.) I don't have time to explain a whole build. Go to JB's FPV Shop. He'll get you started." },
        },
    },
    parkFlowChat = {
        save = "flowTalk", parkKarma = true, start = "Join the flow debate", revisit = "Revisit the flow debate",
        lines = {
            { "rin", "We all brought clips for the night session. Vega, yours starts under a park bench. Was that a race line or freestyle?" },
            { "vega", "I flew a Tiny Whoop under that bench, around both legs, and out the other side. You calling that freestyle?" },
            { "moss", "I learned on an open-prop five-inch with a grainy analog feed. The exit from one gap sets up the next. Same flow, smaller furniture." },
            { "vega", "Racing has flow too. Find a fast line, hit it three laps in a row, and leave room for the other pilot's line." },
            { "rin", "Cine starts with the subject. Keep the bike framed through the turn and give the editor a shot they can cut into." },
            { "lane", "My DJX Mavix took a follow shot for a bike shop this morning. I tapped the rider on my phone and it framed the whole ride. Put that in the FPV category." },
            { "vega", "The /r/djx Subreddit is that way." },
            { "moss", "Ever tried following a bike on the sticks, Lane?" },
            { "rin", "Try it through a corner. You have to fly the line and keep the rider in frame." },
            { "spider", "LIVE: DJX camera dronie gets schooled by real FPV pilots. Chat, clip that!", "newsBreak" },
            { "player", "DJX can get a great shot. You tell it where to go and it flies there. The fun of FPV is flying that line yourself." },
        },
    },
    rcBashTalk = {
        save = "bashTalk", start = "Ask about the runaway buggy", revisit = "Hear the buggy story again",
        complete = "Runaway buggy story heard.",
        lines = {
            { "wade", "You fly ExpressLink? My brother's uncle put one of those receivers in his buggy. Thing took off across the lot and nobody ever saw it again." },
            { "player", "He should've checked his failsafe. If the link drops, the throttle ought to go to zero." },
            { "wade", "I'm telling you it's true. That buggy might still be out there, driving itself." },
            { "spider", "Breaking news from Bash & Break. We have a vehicle of interest and zero eyewitnesses who agree on the color.", "newsBreak" },
            { "wade", "Two little tire tracks by the creek culvert last week. The real question is what batteries that man was buying." },
            { "player", "If I see it, I'll ask." },
            { "player", "Ever put a little FPV camera on a buggy?" },
            { "wade", "Why would I put a camera on my buggy? I can see it just fine." },
            { "player", "If you put a camera on your buggy, then you could... never mind." },
            { "wade", "Yeah, that sounds like more things to break." },
        },
    },
    rcClubTalk = {
        title = "Crosswind Model Club", save = "clubTalk", start = "Talk to the model club", revisit = "Revisit the model club",
        complete = "Crosswind club rules heard.", lines = require("data.rc").clubTalk,
    },
    rcHangarTalk = {
        title = "Joss's Mustang", save = "hangarTalk", unlock = 5,
        prerequisite = "clubTalk", need = "Hear the Crosswind Model Club rules",
        start = "Ask Joss about the Mustang", revisit = "Revisit Joss's Mustang",
        complete = "Joss's story heard.", lines = require("data.rc").hangarTalk,
    },
    rcHeliTalk = {
        title = "Pinwheel's Hover", save = "pinwheelTalk",
        start = "Talk to Len Maddox", revisit = "Catch Len between packs",
        complete = "Pinwheel's story heard.", lines = rc.heliTalk, revisitLines = rc.heliAfter,
    },
    rcCrawlerTalk = {
        save = "crawlerTalk", start = "Talk scale with the crawlers", revisit = "Revisit the crawler debate",
        complete = "Crawler debate heard.",
        lines = {
            { "ollie", "Ruth drives a Traxxon. My AxleLine's a scale build. I want it to look like a real trail truck, just a tenth the size." },
            { "ollie", "Mine climbs forty-two degrees with both diffs locked and low gear engaged. Rolls at thirty-eight on a sidehill. Different numbers." },
            { "ruthstone", "How much brass did you buy? The bag weighed more than my truck." },
            { "ollie", "Two hundred grams. I put it on all four portals and both axles. Weight down low keeps the tires planted on a climb." },
            { "ruthstone", "All that headroom and you built him a dash, a shoulder belt and a glove box. Did you run out of things to do on the truck?" },
            { "ollie", "The truck needed a driver. I spent all Monday lacing his boots." },
            { "ruthstone", "A driver's got a license. That's a doll with a glove box." },
            { "ollie", "You can call him an action figure after you've made his seat belt buckle work with tweezers." },
            { "player", "You think you could put an FPV camera in there and drive from the front seat?" },
            { "ollie", "Where would I put the driver? I just got his legs to fit." },
            { "spider", "We've been here twenty minutes. They moved the truck one inch and it was apparently the correct inch." },
        },
    },
    rcRaceTalk = {
        save = "racePitTalk", start = "Talk setup at the pit table", revisit = "Revisit the race pits",
        complete = "Race setup debate heard.",
        lines = {
            { "juneking", "Fatuba Pit King Elite. Keep the gyro at fifteen through the gravel cut. At thirty it straightens the car before you've cleared the corner." },
            { "nicoapex", "Fifteen with those front tires? The car's sliding before the gyro even wakes up." },
            { "juneking", "That's why I point it into the turn before braking. Watch the split, not the rear bumper." },
            { "nicoapex", "Two tenths. Fine. Your gyro gets credit for one. I'll blame my tires for the other." },
            { "player", "Any of you ever tried a little FPV system on one?" },
            { "juneking", "I'd have to move the receiver to get your camera in. You paying for the hour it takes to get my weight balance back?" },
            { "spider", "Camera failed tech inspection. That's fine. I know a fence we can stand behind." },
        },
    },
    devAlley = {
        save = "devTalk", start = "Meet the Patch Alley developers", revisit = "Revisit the developers",
        complete = "Patch Alley conversation complete.",
        lines = {
            { "wren", "We sleep under the viaduct. I started BetaWing by tuning somebody else's flight controller code." },
            { "vera", "I'm Vern. EdgeTune grew out of the old open radio firmware. The first patch put the mixers on a touchscreen." },
            { "eli", "I'm Eli. We built ExpressLink with cheap long-range radio chips. A whole crew traded test logs before I'd fly it." },
            { "wren", "Our projects are open source. Downloads are free. Keeping the servers on costs us every month." },
            { "spider", "Breaking news from Patch Alley. Starving open-source devs are stalling progress. No solution in sight.", "newsBreak" },
            { "wren", "Could you spare a few dollars in cash? Even enough for a bus fare would help." },
            { "player", "Oh, I would. I just... left my wallet at home." },
            { "player", "Gotta go." },
            { "vera", "I was hoping to get a load of laundry done today. Guess I'll wear these again." },
        },
    },
}

E.beerClips = {
    { id = "beer.downhill", guest = "shaggs", style = 18, title = "Watch Shaggs's downhill chase", lines = {
        { "spider", "Shaggs brought a cut from Blue Beast's downhill race. Run it back to the stairs." },
        { "player", "The back wheel just skipped. I thought he was about to put it sideways." },
        { "shaggs", "I'd walked that turn the day before. I took the alley earlier than the rider so I could hold him in frame when he dropped in." },
        { "spider", "Good thing you did. For a second he was using both handrails as suggestions." },
    } },
    { id = "beer.formula", guest = "shaggs", style = 18, title = "Watch the Silver Bend lap", lines = {
        { "spider", "Silver Bend. One full lap behind a Formula car. Shaggs, chat wants to know why you don't fly a straighter line.",
            withBot = "Silver Bend. One full lap behind a Formula car. Shaggs, Spider's chat wants to know why you don't fly a straighter line." },
        { "shaggs", "Watch the braking boards. The car loses half its speed before that corner. I go wide to bleed speed and keep the camera on its back wing." },
        { "flick", "Right there. The car barely changes size in frame. That's why the viewer feels like they're on it." },
        { "player", "I need to stop trying to outdrag the subject." },
    } },
    { id = "beer.bobsled", guest = "shaggs", style = 18, title = "Watch the Winter Games bobsled chase", lines = {
        { "spider", "That's the Winter Games broadcast. Shaggs, tell them what it was like following a bobsled down an ice chute live." },
        { "shaggs", "The sled vanished around every bank. We rehearsed the sight lines, then the director counted me in on the broadcast." },
        { "shaggs", "Too close and all you see is a helmet. Too far and the sled's gone by the time you see the next wall." },
        { "player", "You get one pass and everybody at home sees it as it happens. I'm suddenly less upset about having to do a second take." },
    } },
    { id = "beer.last-rig", guest = "vanny", style = 5, title = "Watch Capt Vanny's movie chase", lines = {
        { "bot", "Put on Last Rig Out. The quad drops down that tower and catches an ambulance right as it turns. Vanny flew it." },
        { "vanny", "I had a call from the stunt driver at the awning. I couldn't see him until I was falling past it. I could hear when he'd be there." },
        { "spider", "Then they cut into the cab. The whole theater leaned into the turn." },
        { "player", "Two crews had to hit their marks just so we could get half a second of that feeling." },
    } },
}

local rcVenues = { rcBashTalk = rc.byPlace.rcCar, rcCrawlerTalk = rc.byPlace.rcCrawler,
    rcRaceTalk = rc.byPlace.rcSprint, rcClubTalk = rc.byPlace.rcPlane, rcHangarTalk = rc.byPlace.rcPlane,
    rcHeliTalk = rc.byPlace.rcPlane }

function E.discussionRequirement(state, key)
    local talk = E.discussions[key]
    if not talk or talk.save and state[talk.save] == 1 then return end
    local venue = rcVenues[key]
    local rcRequirement = venue and rc.requirement(state, venue)
    if rcRequirement then return rcRequirement end
    local level = talk.unlock or (key == "redditPark" and 5)
    if level and state.story < level then return "Finish First Flight" end
    if key == "devAlley" and state.foodPaid == 0 then
        if state.mallWins == 0 then return "Clear the first Red Tag race to unlock Leftovers." end
        if state.foodJob == 0 then return "Pick up Leftovers from Spider at Beer Goggles." end
        return "Deliver Leftovers to Patch Alley."
    end
    if key == "parkFlowChat" and state.mallBrief == 0 and state.mallWins == 0 then return "Meet Vega FPV at Red Tag" end
    if talk.prerequisite and state[talk.prerequisite] == 0 then return talk.need end
end

E.dialogue = {
    soot = {
        { "soot", "LiPo County Ranger Service. Put a smoke stopper between the pack and the quad for its first power-up." },
        { "player", "Do they pay extra for the raccoon suit?" },
        { "soot", "They pay me to patrol. The suit is how I get grown men to unplug things." },
        { "spider", "Chat, if the raccoon knows why your quad caught fire, you have to listen to the raccoon." },
    },
    lane = {
        { "lane", "DJX Mavix. I touch the subject on the ViewLink and walk behind it holding a coffee." },
        { "lane", "Does that dollar-store drone even have obstacle avoidance?" },
        { "player", "Yeah. I'm the obstacle avoidance." },
        { "lane", "Do you have your Part 107 card? My clients ask for it before they ask to see the reel." },
        { "spider", "I want to see which of you spills the coffee first." },
    },
    glen = {
        { "glen", "DJX Mavix 8K. Scharfenfreude Optik. I export in 1080p, but clients see the box when I show up." },
        { "glen", "I use the Motion Controller. Point at the listing, send the invoice. The drone does the middle bit." },
        { "glen", "The obstacle sensors stop at the wall. I make a second pass and invoice it as a reveal." },
        { "glen", "My Part 107 card is laminated twice. Once for the FAA and once for the realtor." },
        { "player", "I hit a wall once and called it a reveal. Money never came." },
    },
    parkPilot = {
        { "parkPilot", "The two whoops are practicing laps. There's room for another. Launch from the grass and pick a gate." },
    },
    frankie = { { "frankie", "Sorry, I don't give autographs." } },
    vanny = { { "vanny", "Can't talk. I've got one more lap in this pack." } },
    teamLocked = { { "shaggs", "Come back once you've finished JB's flight lesson. Then I'll put you on the line." } },
    team = {
        { "shaggs", "I'm Shaggs with Blue Beast. FrankieFPV and Capt Vanny set the bar here. Even our factory team watches their lines." },
        { "shaggs", "Sponsors pay for all this, right down to the guy who sweeps up the props. Think the subs on your Red Tag clip cover that?" },
        { "shaggs", "The sponsor says we've got to bring up new talent. Fine. Bring a Five-inch and I'll give you three laps." },
        { "spider", "Did he just call getting lapped a development opportunity?" },
        { "shaggs", "The barriers come up fast. Stay off the outside wall and get back to your pad clean to bank the run." },
        { "player", "One clean line might get me a few viewers. I'll make it count." },
    },
}

E.parkSpeech = {
    gearKev = { "Who's opening the next lobby?", "I saved a replay of the final lap." },
    nils = { "The yaw just feels different on that sim.", "Try the same line in both before you decide." },
    parkNewbie = { "Anybody got a spare RadioKing?", "Maybe I'll start with a sim." },
    parkRegular = { "Want to see how the Motion Controller works?" },
    parkBuilder = { "Is there a kit that comes with all the parts?" },
    parkPilot = { "Clear for another lap!", "The third gate comes up fast." },
}

E.cameraSpeech = {
    lane = { "I kept the lens sticker on. That's how they know it's German.", "My case has a case. Yours came in a sandwich bag?" },
    glen = { "I only film listings with a three-car garage. Gives my drone a spot.", "Tripod mode is ninety dollars an hour." },
}

E.team = {
    launch = { title = "Blue Beast Flight Line", text = "Launch from the marked pad", place = "voltBison" },
    gates = {
        { title = "Blue Beast Flight Line", text = "Thread gate A", gate = 1 },
        { title = "Blue Beast Flight Line", text = "Thread gate B", gate = 2 },
        { title = "Blue Beast Flight Line", text = "Thread gate C", gate = 3 },
    },
    land = { title = "Blue Beast Flight Line", text = "Return to your pilot to bank the run", signal = "teamLand" },
}

function E.team.requirement(state)
    if state.freestyle ~= 1 then return "Five-inch required. $950 at JB's" end
    if state.equipped ~= 3 then return "Equip the Five-inch" end
end

return E
