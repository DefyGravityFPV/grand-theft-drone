local A = {}

A.intro = { name = "The FAA", portrait = "faaUnit", color = 0xff976d, introLabel = "NEW FACTION",
    tagline = "YOUR BACKYARD. OUR AIRSPACE.", quote = "We heard somebody having fun." }

A.people = {
    holt = { name = "Deputy Inez Holt", portrait = "holt", color = 0xe3ba78, introBit = 4194304,
        tagline = "FAA AIRSPACE SUPERVISOR", quote = "You borrow the airspace. I decide when you're done with it." },
    elliot = { name = "Elliot Bixley", portrait = "elliot", color = 0x9dccf6, introField = "elliotSeen",
        tagline = "CIVIL FLIGHT CADET / FAA INTERN", quote = "I put my clearance badge on my graduation cap." },
    officer = { name = "FAA Officer", portrait = "officer", color = 0xe6bc82 },
}

A.stop = { title = "Sidewalk Stop", sidewalk = true, conversation = true, place = "faaCorner",
    text = "Walk by the sidewalk west of FAA headquarters",
    description = "See how the FAA reacts when a pilot keeps filming on foot." }
A.patrolTalk = {
    "ID and Flight Card. Right now.", "Stand here, show ID. That's our rule.", "Put the camera down. This is my sidewalk.",
    "You there. Is that radio for flying or standing suspiciously?",
    "Keep your hands where my bodycam can see them. Mine has low storage.",
    "We have a form for interference. It's whatever was happening before I arrived.",
}
A.sidewalk = {
    { "officer", "Turn the camera off. You can't film me on this sidewalk." },
    { "player", "I'm filming the building from the curb. Am I being detained, or am I free to go?" },
    { "officer", "You're standing out here. That's why I need your ID. Flight Card too." },
    { "player", "The drone's off and the battery's in my pocket. Which one of those is flying?" },
    { "officer", "You're being detained while I investigate." },
    { "player", "What's the investigation?" },
    { "officer", "Why you're refusing to identify yourself during my investigation." },
    { "player", "And before I refused?" },
    { "officer", "I was investigating whether you'd give me your ID." },
    { "spider", "I came for a sidewalk audit. We're getting a rough draft of the charge." },
    { "player", "I'll leave the entrance clear. Camera stays on." },
    { "officer", "Fine. For the record, you're leaving because I let you." },
}

local title = "Unauthorized Upload"
A.branch = { title = title, airspace = true, place = "faaStaging",
    description = "Film Red Tag's loading door as it rolls shut and find out who's watching your channel." }
A.steps = {
    contact = { title = title, text = "Meet Vega at the Red Tag service fence", place = "faaStaging" },
    launch = { title = title, text = "Launch from the service fence", place = "faaStaging" },
    shot = { title = title, text = "Film the loading door as it closes", place = "faaShot" },
    returnFlight = { title = title, text = "FAA land order. Return to your pilot.", signal = "faaLand" },
    retry = { title = title, text = "Loading door closed. Return and try again.", signal = "faaLand" },
    custody = { title = title, text = "Field interview at FAA headquarters" },
}

A.briefing = {
    { "vega", "The FAA was watching Red Tag after the aisle run. I saw one of their cruisers across from the loading bay." },
    { "vega", "Red Tag's roll-up loading door closes after hours. Film it coming down from outside. Stay clear of the doorway." },
    { "vega", "Nobody at Red Tag approved it, and I can't spot this one. Your call." },
    { "player", "One outside pass for the thumbnail. I know the corner." },
    { "spider", "Keep the uncut file. The comment section's going to measure that door with a ruler." },
}

A.interview = {
    { "holt", "Deputy Inez Holt. Our officer ordered you to land at Red Tag. We brought you in because you flew by the loading door while the crew was still working.", "faaInterview" },
    { "holt", "You have the right to remain silent. Anything you say can be used against you." },
    { "holt", "You have the right to a lawyer during questioning. If you can't afford one, one will be appointed." },
    { "player", "Understood. I'll answer." },
    { "holt", "Who was your spotter when you flew past the loading door?" },
    { "player", "Nobody. I had goggles down and the camera rolling." },
    { "holt", "Red Tag says camera crews need proof of insurance to work on that property. Did you show them any?" },
    { "player", "There isn't any. I didn't have permission from Red Tag either." },
    { "holt", "You went back to shoot for your channel. Can I see your Part 107 certificate?" },
    { "player", "I don't have one." },
    { "holt", "Was your quad under 250 grams with the battery installed?" },
    { "player", "I went by the listed dry weight. I never weighed it with the pack in." },
    { "holt", "So you checked the battery, the angle and the record light. Those are the only three boxes you checked." },
    { "holt", "When that door started moving, what was your plan if somebody stepped out?" },
    { "player", "I didn't have a plan. I had my eye on the door and lost track of the crew." },
    { "holt", "Walk the route before you arm. Pick a landing spot. An empty landing spot. Underline 'empty' on your little checklist." },
    { "holt", "Brief your spotter. Agree on a stop call. I recommend 'land.' Most people get it in one syllable." },
    { "holt", "When the crew steps into your flight path, you end the take. Go ahead and disappoint your subscribers. I'll authorize that." },
    { "holt", "You're leaving with a warning. Go home. On foot will be fine.", "faaLatch" },
}

A.visitor = {
    { "holt", "This is the interview room. The public test counter is to your right." },
}

A.room = {
    door = "faaHq", label = "FAA HEADQUARTERS", background = "faa_room",
    width = 512, height = 320, left = 32, top = 25, right = 480, bottom = 300, ceiling = 40,
    entry = { 256, 251 }, examDesk = { 401, 209 }, gates = {},
    buildings = {
        { x = 196, y = 119, w = 120, d = 36, h = 11, style = "bench" },
        { x = 49, y = 48, w = 88, d = 41, h = 16, style = "shelf" },
        { x = 375, y = 48, w = 88, d = 41, h = 16, style = "shelf" },
        { x = 356, y = 151, w = 91, d = 34, h = 11, style = "bench" },
    },
}

return A
