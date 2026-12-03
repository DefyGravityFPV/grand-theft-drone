local campaign = require("data.campaign")
local Progress = require("engine.content_progress")
local E = {}

local bit = { meadow = 4, rolling = 8, deck = 16, research = 32, frameup = 64, uncut = 128, slatewash = 256,
    ridgeSurf = 536870912 }
E.bits = bit
E.dockSkills = bit.rolling | bit.meadow | bit.slatewash
E.dockSubs = campaign.audience.major
E.dockRequirement = "Reach 2,500 subs"

E.people = {
    mina = { name = "Mina Vale", portrait = "mina", color = 0xa5dcbe, introBit = 131072,
        tagline = "Floodway Repair Co-op relay technician", quote = "If the lights go out, I want options." },
    calder = { name = "Inspector Calder", portrait = "calder", color = 0xe6bc82, introBit = 262144,
        tagline = "Federal Airspace Authority", quote = "You asked for more government. Here I am." },
    kitmarin = { name = "Kit Marin", portrait = "kitmarin", color = 0x9bc6eb, introBit = 524288,
        tagline = "Floodway Harbor freight clerk", quote = "Never trust a crate marked Miscellaneous." },
    moss = { name = "Moss Rippin", portrait = "moss", color = 0xb8cb87, introBit = 8388608,
        tagline = "Slatewash freestyle", quote = "If you can see the exit, you've got a line." },
}

E.jobs = {
    { bit = 1, title = "Back Hall Burn", place = "mallService", person = "vega", style = 10,
      mallWins = 1, food = true, contactAfterAisles = true, drone = 1, gates = true, loop = true, laps = 2, subs = 100,
      description = "Fly two laps around Red Tag's loading bays, storefront and garden, then bring the Tiny Whoop home.",
      contact = "Meet Vega at the loading bays behind Red Tag", action = "Talk to Vega about the back line",
      briefing = {
          { "vega", "Thanks for getting the pizza to Patch Alley. Want a line with room to carry speed?" },
          { "vega", "Start here at the loading bays. Go clockwise past the storefront and around the garden." },
          { "vega", "Two full laps. The first one shows you the corners. On the second, see how much speed you can carry past the storefront." },
          { "player", "I want that long storefront pass in one take." },
      },
    },
    { bit = 2, title = "House Call", place = "jbHouse", person = "jb", style = 7, cash = 100, subs = 10, resident = true,
      description = "Help JB at home for cash and an introduction to the local Five-inch scene.",
      contact = "Visit JB's house in Cedar Heights", action = "Visit JB at home",
      briefing = {
          { "jb", "Welcome to Cedar Heights. That's a house. The shed with the prop marks is a different matter." },
          { "jb", "Can you give me a hand moving this parts bin onto the porch? Careful. The casters have opinions." },
          { "player", "Got it. Hey, is that the field where everyone practices out here?" },
          { "jb", "Meadow Park. Good place to stretch a five-inch. Shaggs is there if you want a proper course." },
          { "spider", "JB's backyard counts as a district on my stream." },
      },
    },
    { bit = bit.meadow, title = "Meadow Open", place = "meadowArena", person = "shaggs", style = 18,
      drone = 3, gates = true, race = true, permit = true, subs = 320, goldSeconds = 42,
      description = "Fly Shaggs's three-lap field race for a podium and a racing credential.",
      contact = "Meet Shaggs at the Meadow Park flight field", action = "Ask Shaggs about the Meadow Open",
      briefing = {
          { "shaggs", "The club has the field today. Three laps through the bales, then hit the finish stripe." },
          { "shaggs", "Brake before the far turn. If you want gold, go under forty-two seconds and keep the props clean." },
          { "player", "I've got enough room to make this look fast. Let's get it on camera." },
          { "spider", "Chat, three laps. Save the stopwatch conspiracy for after the finish." },
      },
    },
    { bit = bit.rolling, title = "Rolling Take", place = "followPad", person = "kitmarin", style = 3,
      drone = 2, follow = true, permit = true, partCert = true, cash = 430, subs = 250,
      shots = 3, shotSeconds = 6.2, followSpeed = 33, shotLegs = { 2, 3, 5 },
      description = "Put a car in frame on a paid Cinewhoop shoot and earn a filming credential.",
      contact = "Meet Kit at Floodway West Quay", action = "Talk to Kit about the follow shot",
      briefing = {
          { "kitmarin", "That blue car is shooting a promo for a local detail shop. They paid for paintwork they can show off in motion." },
          { "kitmarin", "Catch the rear quarter on the approach, pick it up along the quay, and get the last take as it heads back. Stay off to the side and yaw to keep the car framed." },
          { "player", "Good. I want a take that looks like I meant to be there." },
          { "spider", "If the car leaves the frame, chat will say it beat you." },
      },
    },
    { bit = bit.deck, title = "One More Take", place = "garageDeck", person = "spider", style = 6,
      mallWins = 1, food = true, borrowed = true, drone = 1, alternateDrone = 2, gates = true, freestyle = true, loop = false,
      gap = true, pressure = true, subs = 360,
      description = "Film a flowing pass between the parking deck's rooftop vents and land with the whole take.",
      contact = "Meet Spider at the parking deck", action = "Hear Spider's parking deck pitch",
      briefing = {
          { "spider", "Chat paused your Red Tag clip right before the good bit. I want a shot that makes them lean forward before they even see the gap." },
          { "spider", "Start wide at the southwest corner. Give your Tiny Whoop or Cinewhoop room to build speed before gate A." },
          { "spider", "Aim the camera down the gap and keep your speed through all three marks. I'll post the full take even if it's only a few seconds." },
          { "player", "I'll line it up out wide. If I have to stop in the gap, I'll swing around and do it again." },
      },
    },
    { bit = bit.research, title = "Special Research", place = "stormPad", person = "mina", style = 5,
      records = true, sealed = true,
      description = "Fly two harbor circuits recording the rebuilt relay's repeat coverage checks.",
      gates = true, loop = true, laps = 2, permit = true, prototype = true, cash = 540, subs = 320,
      contact = "Meet Mina at Floodway Harbor", action = "Talk to Mina about the prototype",
      briefing = {
          { "mina", "That's our crate in the ledger. DJX has the original relay. We salvaged another radio and put it on the spare drone over there." },
          { "player", "Can the rebuild get a call to both sides of the harbor?" },
          { "mina", "That's today's job. Fly two laps around the same markers, then land here. The radio crew needs repeat passes to compare where the calls drop." },
          { "mina", "Inspector Calder signed the test window. He's the only inspector who's called me back." },
          { "player", "His name's on the freight transfer too. Any chance he'll tell us why DJX got your gear?" },
          { "mina", "I'll ask while he's still picking up. Today I need clean numbers. The work order pays $540." },
          { "spider", "Put me down as the guy who touches zero switches. Keep your camera on through touchdown." },
      },
    },
    { bit = bit.frameup, title = "Cleared to Fly", place = "calderPad", person = "calder", style = 1,
      prerequisite = bit.research, sealed = true, gates = true, betrayal = true, prototype = true, subs = 300,
      description = "Fly the test rig for Calder at the east slips with the camera running.",
      contact = "Meet Calder by the east slips", action = "Get Calder's flight clearance",
      briefing = {
          { "calder", "Mina filed both west-side runs. The board wants a check at the east slips before it reviews the seizure. I can clear you for it now." },
          { "player", "You signed off on the transfer too. Can you get the crate back?" },
          { "calder", "I'll take the results to the board myself. Fly the same rig and keep the camera rolling." },
          { "calder", "Inspector Calder, flight window open. You're cleared to launch. I'll meet you after the last marker." },
          { "player", "Copy. Clearance received. Camera's already rolling." },
          { "spider", "I've got you on the pad cam, too. Chat, note the time." },
      },
    },
    { bit = bit.uncut, title = "The Uncut Take", place = "manifestPier", person = "kitmarin", style = 3,
      prerequisite = bit.frameup, sealed = true, reveal = true, cash = 500, subs = 740,
      description = "Bring Kit the full recording from the east slips.",
      contact = "Take your uncut recording to Kit at the pier", action = "Show Kit the original recording",
      briefing = {
          { "player", "Calder says I flew a stolen relay. The video he filed starts after takeoff." },
          { "spider", "Mine starts on the pad. Same flight, same timestamp. There's Calder clearing you to launch." },
          { "kitmarin", "You flew Mina's rebuild. The signed ledger says Calder sent the seized crate to DJX before you ever set foot on the pad." },
          { "player", "What does a camera drone company want with a volunteer relay?" },
          { "mina", "The transfer packet includes Skynet's SkyGrid proposal. It lists our relay for DJX's emergency demo.", "faaLatch" },
          { "kitmarin", "The FAA gets an override that can ground the city. DJX gets automatic clearance for its drones." },
          { "mina", "Skynet runs the clearances and keeps the flight logs. LiPo City becomes their sales demo." },
          { "spider", "Here's the payment schedule. 'Consulting fee due on acceptance.' Same Calder signature as the transfer. He gets paid if it passes." },
          { "player", "He puts my name on a stolen rig. The board sees one unsafe pilot and gets a reason to ground every independent pilot in town." },
          { "kitmarin", "Holt pulled the original report. She wants the signed ledger and both recordings so she can ask the board to stop the vote." },
          { "mina", "They can replace Calder and sign the same deal. Let's show them what grounding our volunteers means in the next flood." },
          { "mina", "Meet me inside the Floodway Repair Co-op. We'll set up a drill they can watch." },
      },
    },
    { bit = bit.slatewash, title = "Find the Line", place = "freestyleTrail", person = "moss", style = 2,
      prerequisite = 2, unlockText = "Complete House Call", drone = 3, gates = true, freestyle = true, permit = true,
      subs = 290,
      description = "Aim the camera through the Slatewash gaps to earn a freestyle credential.",
      contact = "Meet Moss at the Slatewash trailhead", action = "Talk to Moss about the ridge line",
      briefing = {
          { "moss", "JB sent you? He lets me use this side of the ridge on club days. The trail starts at those two split timbers." },
          { "moss", "Anybody can fly past those rocks. The clip earns views when people see the opening coming and stay with you through the exit." },
          { "moss", "Set your line early. Use yaw to look into each gap while you fly toward it. Keep the exit in the shot as you round the rock." },
          { "player", "I can be past the gap before the camera ever sees it. That's a pretty lousy video." },
          { "moss", "Exactly. Loop back if you lose the frame. Bring the whole run home to the trailhead in one piece." },
          { "spider", "That's a tree on the left. Chat picked it as the favorite." },
      },
    },
    { bit = bit.ridgeSurf, title = "Slatewash Ridge Surf", place = "ridgeSurf", person = "moss", style = 2,
      prerequisite = bit.slatewash, unlockText = "Complete Find the Line", drone = 3, rangeLevel = 2,
      gates = true, freestyle = true, permit = true, subs = 440,
      description = "Film a wide Slatewash ridge loop. The far bluff requires Five-inch VTX +2.",
      contact = "Meet Moss at the Slatewash ridge pad", action = "Ask Moss about the long ridge line",
      briefing = {
          { "moss", "From here you can surf the face, round the bluff and bring the whole ridge back in one clip." },
          { "moss", "On stock video, the goggles show snow before you see the far face. Get VTX +2 at JB's or you'll be watching the return warning." },
          { "player", "I'll watch the link on the outside turn, then use the slope to bring it back." },
          { "spider", "If you get all the way around that ridge, I'm putting it on the stream." },
      },
    },
}

E.extraEvidence = { "kitmarin", "Your last pass caught the DJX crew waiting at the handoff before Calder made that theft call. Save the timecode." }

for _, job in ipairs(campaign.jobs) do E.jobs[#E.jobs+1] = job end
for id, person in pairs(campaign.people) do E.people[id] = person end

function E.progressKey(id)
    return "mission." .. id
end

E.jobMask = 0
E.byId = {}
for _, job in ipairs(E.jobs) do
    assert(job.bit or job.id, "Expansion job needs a progress ID: " .. job.title)
    if job.bit then E.jobMask = E.jobMask | job.bit end
    if job.id then
        assert(not job.bit, "Keep legacy expansion job bits separate from new IDs: " .. job.title)
        local key = E.progressKey(job.id)
        assert(Progress.valid(key) and string.match(job.id, "^[a-z]"), "Invalid expansion job ID: " .. job.id)
        assert(not E.byId[job.id], "Duplicate expansion job ID: " .. job.id)
        assert(not (job.race or job.duel) or type(job.best) == "string",
            "New timed or judged expansion jobs need their own record field: " .. job.title)
        E.byId[job.id] = job
        job.progressKey = key
    end
end

local function validatePrerequisites(job, ids, requirement)
    if not ids then return end
    assert(#ids > 0 and type(requirement) == "string" and requirement ~= "",
        "Name the required expansion jobs for " .. job.title)
    local seen = {}
    for _, id in ipairs(ids) do
        assert(E.byId[id] and E.byId[id] ~= job, "Unknown or self-referencing expansion requirement: " .. id)
        assert(not seen[id], "Duplicate expansion requirement: " .. id)
        seen[id] = true
    end
end

for _, job in ipairs(E.jobs) do
    validatePrerequisites(job, job.requiresIds, job.unlockText)
    validatePrerequisites(job, job.anyIds, job.anyText)
end

return E
