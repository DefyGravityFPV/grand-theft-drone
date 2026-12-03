local RC = {}

RC.medals = {
    [0] = { subs = 0 },
    { name = "BRONZE", subs = 0 },
    { name = "SILVER", subs = 30 },
    { name = "GOLD", subs = 65 },
}

RC.people = {
    mara = { name = "Mara Treads", portrait = "mara", color = 0xebaa7d, introBit = 1048576,
        tagline = "Bash & Break pit marshal", quote = "The dirt tells you what your throttle is doing." },
    joss = { name = "Joss Bixley", portrait = "joss", color = 0xa9d3c3, introBit = 2097152,
        tagline = "Crosswind Model Club founder", quote = "I still check both sides of the runway when nobody's there." },
    dale = { name = "Dale Heller", portrait = "dale", color = 0xd6ac78, introBit = 536870912,
        tagline = "HAM Radio Enthusiast", quote = "K7PIQ calling. Anybody copy? Anybody at all?" },
    bev = { name = "Bev Rollins", portrait = "bev", color = 0xc7aed9, introBit = 1073741824,
        tagline = "Crosswind club secretary and aviator", quote = "I'm the only approved FPV instructor." },
    ollie = { name = "Ollie Lowgear", portrait = "ollie", color = 0xdcbc78, introBit = 16777216,
        tagline = "Copper Canyon scale builder", quote = "I stopped adding up receipts when the truck cost more than my first Jeep." },
    ruthstone = { name = "Ruth Stone", portrait = "ruthstone", color = 0xe0af82, introId = "ruthstone",
        tagline = "Scale trail collector", quote = "The tire rack is in the living room. It's staying there." },
    juneking = { name = "June King", portrait = "juneking", color = 0x89e0c9, introId = "juneking",
        tagline = "Switchyard street circuit", quote = "Show me a split before you show me a part." },
    nicoapex = { name = "Nico Apex", portrait = "nicoapex", color = 0xaabbee, introId = "nicoapex",
        tagline = "Switchyard street circuit", quote = "That corner has grip. You just can't have all of it at once." },
    pinwheel = { name = "Len Maddox", portrait = "pinwheel", color = 0xf0a56d, introField = "pinwheelSeen",
        tagline = "Pinwheel / 3D heli pilot", quote = "I love the smell of nitro in the morning. First hover's upside down." },
}

RC.clubTalk = {
    { "joss", "Crosswind Model Club. We own the field and make the rules. We're like the HOA with a runway." },
    { "dale", "I heard the same voice saying Information Bravo all night. I think it was aliens." },
    { "joss", "Airport weather loop, Dale. They never said your call sign because they weren't talking to you." },
    { "bev", "Quads stay off our field. When the FAA calls, I pick up on the first ring. You don't want to find out what happens if they call twice." },
    { "bev", "Motors off behind the flight line. Call your landings. And the orange lawn chair. I shouldn't have to say anything else." },
    { "bev", "A spotter at the flight line for every launch. Yes, the trainer too. That's a Crosswind rule." },
    { "dale", "Getting paid for a shot? We want your Part 107 card on file before you put a prop on." },
    { "player", "Ever thought about putting an FPV system in one of these planes?" },
    { "joss", "Then we'd have to re-certify as FPV pilots. Crosswind rules. Twenty hours of supervised flight on a buddy box." },
    { "player", "Who's free to supervise me?" },
    { "bev", "My sign-off is the one the club accepts. I stopped taking students in 2009. We voted to leave the rule in place." },
}

RC.hangarTalk = {
    { "joss", "I flew a full-size P-51 in the war. Shot down two Messerschmitts. Open the throttle in one of those and you felt it through the seat." },
    { "player", "Is that your old Mustang on the workbench?" },
    { "joss", "Same paint, same markings, just smaller. My dream is to fly her again, even if I'm standing at the end of the runway this time." },
    { "dale", "Eight months on the wing alone. He rejected my first skin because the rivet rows were off by a pencil mark." },
    { "joss", "I'll give it another eight if that's what it takes to fly the way I remember." },
    { "bev", "Pick a morning when the wind's quiet, Joss. I'll keep the runway clear." },
}

RC.heliTalk = {
    { "pinwheel", "Len Maddox. Folks here call me Pinwheel. They wrote it on my membership card so they could stop saying it." },
    { "player", "I thought your heli was coming apart. Then it did the same thing in the exact same spot." },
    { "pinwheel", "Tic-tocs. The blades can bite both ways. The rotor stays up to speed even when it's belly-up." },
    { "pinwheel", "I flew Hueys in Vietnam. Used to sneak a look down at my instruments. With this thing, if I blink it turns into a ceiling fan with opinions." },
    { "player", "They let you use this part of the field all to yourself?" },
    { "pinwheel", "Bev painted a box and told me to stay in it. Get this: every time I fly out of it, that windsock turns to look." },
    { "player", "Len. That's what a windsock does." },
    { "pinwheel", "That's what it wants you to think. Anyway, I've got it on a separate frequency." },
}

RC.heliAfter = {
    { "pinwheel", "I checked with the club secretary. That windsock pays no dues and gets a permanent spot on the flight line. Wish I knew who its uncle was." },
    { "player", "Did you ask the windsock about any of this?" },
    { "pinwheel", "Couldn't get a statement. It kept turning away from the microphone." },
}

RC.jobs = {
    {
        bit = 1, kind = "rcCar", place = "rcCar", best = "rcCarBest", person = "mara", style = 11,
        title = "Bash & Break Shakedown", text = "Meet Mara at the Bash & Break dirt track",
        practiceCash = 75,
        talk = "Talk to Mara", start = "Drive the loaner buggy", cash = 170, subs = 65,
        briefing = {
            { "mara", "Goggles off, eyes on the buggy. The 4S guys and the 6S guys only agree on which hobby store is still open." },
            { "mara", "Left throttle adds power. All the way down is your brake. Steer with right-stick aileron." },
            { "mara", "This one's on 4S. Plenty for dirt. My cousin puts 6S in his basher and brings home a grocery bag of parts." },
            { "mara", "Three laps. I'll pay $170 for your first shakedown and $75 for each run after. Brake before the switchbacks." },
            { "player", "Three clean laps and the loaner's still in one piece. Fair deal." },
        },
    },
    {
        bit = 2, kind = "rcPlane", place = "rcPlane", best = "rcPlaneBest", person = "joss", style = 12,
        title = "Crosswind Checkout", text = "Meet Joss at Crosswind Field",
        talk = "Hear the Crosswind club briefing", start = "Fly the loaner airplane", subs = 85,
        requires = "rcSprintBest", requirement = "Finish Switchyard Flat Out",
        requiredBrief = true,
        briefing = {
            { "joss", "I'll spot for this flight. I'll watch the airspace while you fly the pattern." },
            { "joss", "Left throttle for power. Bank with the right stick and pull back gently once you've got runway speed." },
            { "joss", "Get your height right at the arches. If the wing stalls, ease the nose down and add power." },
            { "joss", "Three circuits. Line up with the runway, reduce power, and fly it onto the ground. Take the long way around if you need it." },
        },
    },
    {
        bit = 4, kind = "rcCar", place = "rcSprint", best = "rcSprintBest", person = "juneking", style = 9,
        title = "Switchyard Flat Out", text = "Meet June at the Switchyard",
        talk = "Talk to June", start = "Drive the sprint car", subs = 105, sprint = true,
        requires = "rcCrawlerBest", requirement = "Finish Copper Canyon Crawl or its short trial",
        medal = "rcSprintMedal",
        briefing = {
            { "juneking", "Fatuba owns the time sheet out here. This is their 1:10 Sprint touring car on 6S. I've set the gyro light so you can feel the rear move." },
            { "juneking", "Three laps around the rail yard. The blacktop hooks up. Brake before the turn over the gravel." },
            { "juneking", "A finish gets bronze. Stay on the blacktop for a faster medal. The freight shed won't give you a split." },
        },
    },
    {
        bit = 8, kind = "rcCrawler", place = "rcCrawler", best = "rcCrawlerBest", person = "ollie", style = 13,
        title = "Copper Canyon Crawl", text = "Meet Ollie at Copper Canyon",
        talk = "Talk to Ollie", start = "Drive the crawler", subs = 95,
        requires = "rcCarBest", requirement = "Finish Bash & Break Shakedown or its short trial",
        briefing = {
            { "ollie", "See those tow hooks? One-tenth scale, right down to the threads. Took me a whole Sunday." },
            { "ollie", "Left throttle, right-stick steering. Bring the throttle all the way down to brake. Roll on gentle to keep the tires hooked up." },
            { "ollie", "Follow the markers across the terraces. The last one is the lookout. Take the time you need." },
        },
    },
    {
        bit = 16, kind = "rcPlane", place = "rcRidgePlane", best = "rcRidgeBest", person = "joss", style = 12,
        title = "Suncrest Wind Check", text = "Meet Joss at Suncrest Field",
        talk = "Talk to Joss", start = "Fly the crosswind course", subs = 180,
        requires = "rcPlaneBest", requirement = "Finish Crosswind Checkout",
        briefing = {
            { "joss", "I'll spot from the flight line again. If I call traffic, give it room." },
            { "joss", "At Suncrest the wind shifts along the ridge. Check the windsocks before you take off and again on approach." },
            { "joss", "Three laps over the outer field, then land on the long runway. Get the speed down before you touch." },
        },
    },
    {
        bit = 32, kind = "rcCrawler", place = "rcBreakwater", best = "rcBreakwaterBest", person = "ollie", style = 13,
        title = "Breakwater Rock Crawl", text = "Meet Ollie at the Breakwater RC Trail",
        talk = "Talk to Ollie", start = "Drive the rock crawler", subs = 145,
        requires = "rcCrawlerBest", requirement = "Finish Copper Canyon Crawl",
        briefing = {
            { "ollie", "The city dropped those concrete blocks to keep the creek out. They make a full-size road for my tiny truck." },
            { "ollie", "Take the steep slabs slow. The raised markers count once you're up on the rock. Ease off if the tires slip." },
            { "player", "No crowd, ten gates, and a loaner I can't afford to replace. Sounds like my kind of afternoon." },
        },
    },
}

RC.borrowedDialogue = {
    { "spider", "The food's delivered. Now I've got a slot on the stream and a request from chat: find out what you can do without a quad." },
    { "jb", "Start with the dirt buggy at Bash & Break. The other crews will loan you a crawler or plane if you've worked your way up to them." },
    { "player", "Pick one, bring it back in one piece, give Spider something worth cutting. I can do that." },
    { "spider", "Finish the short course and I'll cut a feature for your channel. Save the full course for when you want your name on the board." },
}

RC.borrowedSubs = 340
RC.borrowedSelected = 2
RC.borrowedComplete = 5
RC.borrowedTrials = {
    {
        place = "rcCar", title = "Dirt buggy", detail = "Bash & Break: two dirt laps with Mara.", laps = 2,
        text = "Meet Mara at Bash & Break for the buggy", launch = "Start the two-lap buggy trial",
        briefing = {
            { "mara", "JB called. Two laps on the dirt. Use the first to see where the buggy slides. I'll clock the second." },
            { "mara", "Left throttle for power and all the way down to brake. Steer with right-stick aileron. Brake before you turn." },
        },
    },
    {
        place = "rcCrawler", title = "Scale crawler", detail = "Copper Canyon: four checkpoints with Ollie.",
        text = "Meet Ollie at Copper Canyon for the crawler", launch = "Start the four-checkpoint crawl", gateCount = 4,
        briefing = {
            { "ollie", "JB wants it back before I can invoice him for the tiny mirrors. Four markers up the first slabs will do." },
            { "ollie", "Left throttle and right-stick steering. Zero is your brake. Add power slowly so the tires stay hooked up." },
        },
    },
    {
        place = "rcPlane", title = "Trainer airplane", detail = "Crosswind Field: one circuit and a runway landing with Joss.",
        text = "Meet Joss at Crosswind Field for the trainer", launch = "Start the one-circuit trainer flight",
        briefing = {
            { "joss", "The club signed off on one circuit. I spot, you fly. No quads on our field and call it when you're landing." },
            { "joss", "Left throttle for power. Bank with the right stick and pull back gently once you've got runway speed." },
            { "joss", "Match your height to the arches. After the last one, turn back for the runway, ease off the throttle, and roll it out." },
        },
    },
}

-- Preserve job order and bit values used by older save files and the mission board.
RC.byPlace = {}
for _, job in ipairs(RC.jobs) do RC.byPlace[job.place] = job end
RC.progression = { RC.byPlace.rcCar, RC.byPlace.rcCrawler, RC.byPlace.rcSprint, RC.byPlace.rcPlane,
    RC.byPlace.rcBreakwater, RC.byPlace.rcRidgePlane }
RC.followup = {
    rcCar = RC.byPlace.rcCrawler, rcCrawler = RC.byPlace.rcSprint,
    rcSprint = RC.byPlace.rcPlane, rcPlane = RC.byPlace.rcRidgePlane,
}

function RC.requirement(state, job)
    if state.story < 5 then return "Finish First Flight" end
    if not job.requires or state[job.requires] > 0 or (state.rcBrief or 0) & job.bit ~= 0 or state[job.best] > 0 then return end
    if job.place == "rcCrawler" and state.borrowedGear == RC.borrowedComplete then return end
    if job.place == "rcSprint" and state.borrowedGear == RC.borrowedComplete+1 then return end
    return job.requirement
end

return RC
