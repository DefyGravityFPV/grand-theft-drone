local Exam = { length = 5, pass = 4, retrySeconds = 12 }

Exam.branch = { title = "Paperwork Before Payday", exam = true, place = "faaHq",
    description = "Pass the FAA exam to qualify for paid camera work.",
    text = "Take the Part 107 test at FAA headquarters" }
Exam.desk = { title = Exam.branch.title, text = "Use the Part 107 desk", place = "examDesk" }
Exam.requirement = "Get Part 107 at FAA headquarters"

Exam.advice = {
    { "spider", "Live outside FAA headquarters. They gave you a warning and absolutely no parking validation.", "newsBreak" },
    { "bot", "You want real checks? Studios ask for Part 107. Walk back in and ask for the test desk. Might as well get paid for the good shots." },
    { "player", "Walked out with a warning. Walking back in for a paycheck." },
}

Exam.intake = {
    { "elliot", "Hi! Elliot Bixley. The Civil Flight Cadets got me this internship. I've wanted to work for the FAA since I was nine." },
    { "player", "Ever flown yourself, or do you just get to grade the people who do?" },
    { "elliot", "RC, with my granddad. Joss Bixley runs Crosswind Field. He flew a full-size P-51. I'm applying to the Federal Flight Academy." },
    { "elliot", "A lot of pilots call the FAA intimidating. I always found the uniforms reassuring. Shall we start?" },
}

Exam.questions = {
    {
        prompt = "This LiPo looks like a tiny pillow. How do you recharge it?",
        answers = { "Set the charger to 1000C.", "Squeeze it flat in a vise.", "Take the damaged pack out of service.", "Read it a bedtime story." },
        correct = 3, reason = "A swollen pack is damaged. Extra zeroes buy you a longer incident report.",
    },
    {
        prompt = "Your goggles go black mid-flight. What is the spotter there for?",
        answers = { "Watch the aircraft and call out hazards.", "Keep your stream chat open.", "Shake the goggles until video comes back.", "Confirm the drone probably still exists." },
        correct = 1, reason = "Your spotter keeps eyes on the aircraft and the airspace. Chat can wait.",
    },
    {
        prompt = "The mall manager says no flying. A million subs say send it. Who wins?",
        answers = { "The poll in your livestream.", "The sub with the biggest tip.", "Your sponsor's lawyer-shaped keychain.", "The manager. Keep the drone grounded." },
        correct = 4, reason = "Ask for permission before you fly in somebody else's store.",
    },
    {
        prompt = "A helicopter is coming through your shot. What's your next move?",
        answers = { "Ask it to hold for the thumbnail.", "Yield and land safely.", "Remove the helicopter in post.", "Challenge it to a split-S." },
        correct = 2, reason = "Give crewed aircraft room. Film your close-up some other time.",
    },
    {
        prompt = "The ad says 249 grams. The battery is on your bench. What goes on the scale?",
        answers = { "The box with 249 printed on it.", "The quad ready to fly, battery included.", "The battery's receipt.", "Just the sticker." },
        correct = 2, reason = "Weigh everything that goes into the air. Leave the copywriter off the scale.",
    },
    {
        prompt = "Your drone must broadcast Remote ID. Will #RemoteID in the video title cover it?",
        answers = { "Yes, if the hashtag trends.", "Print the hashtag on the battery.", "Check that the drone is broadcasting before takeoff.", "Tag the FAA on the upload." },
        correct = 3, reason = "The drone has to broadcast. The algorithm can sit this one out.",
    },
    {
        prompt = "The realtor says the roof includes its own airspace. Your shoot needs clearance. What now?",
        answers = { "Get the required authorization before flying.", "Ask for the deed to the sky.", "Stay below the highest gutter.", "Have the realtor initial your props." },
        correct = 1, reason = "The realtor can sell the house. The sky isn't in the listing.",
    },
    {
        prompt = "A crowd fills the flight line. You can't fly over them on this job. How do you get the shot?",
        answers = { "Call it a group selfie.", "Print PARTICIPANT on every ticket.", "Tell everyone to duck on three.", "Move the flight line clear of the crowd." },
        correct = 4, reason = "They bought tickets. Nobody volunteered to be a prop guard.",
    },
    {
        prompt = "In a props-off test, your quad spins up instead of disarming on signal loss. What now?",
        answers = { "Ground it until the failsafe works.", "Put a sticky note on the radio's power button.", "Call it a self-launch feature.", "Turn the radio off more gently." },
        correct = 1, reason = "You wanted Disarm. You got Launch. Fix that before you fly.",
    },
    {
        prompt = "Your second pilot bails. The client wants both quads up at once. No waiver. What's the plan?",
        answers = { "One radio in each hand.", "Fly one quad at a time.", "Put the second quad on unpaid standby in the air.", "Tell the client the other pilot is remote." },
        correct = 2, reason = "You can fly one at a time. The double-booking fee is between you and the client.",
    },
    {
        prompt = "The low-battery warning comes on. The client says 'one more take' for the fourth time. What now?",
        answers = { "Mute the warning so the client can focus.", "Ask the battery for one more take.", "Land safely while you still have power.", "Request a higher battery percentage in post." },
        correct = 3, reason = "Land with a reserve. You can negotiate with clients. Voltage has made its decision.",
    },
    {
        prompt = "Night shoot. Your RadioKing MAX lights up the whole launch mat. What's missing?",
        answers = { "Glow sticks for the spotter.", "A second radio, for symmetry.", "A brighter setting for the gimbals.", "A compliant anti-collision light on the drone." },
        correct = 4, reason = "The gimbals look magnificent. They're staying on the ground.",
    },
    {
        prompt = "Fog cuts visibility below minimums. Your drone has obstacle avoidance. Do you launch?",
        answers = { "Wait for legal, safe visibility.", "Turn up the screen brightness.", "Take off in Map View.", "Fog is my co-pilot" },
        correct = 1, reason = "Obstacle avoidance can't fill out the weather report. Wait for a usable day.",
    },
    {
        prompt = "The client wants a sponsor flag hanging off your quad. The loose end brushes a prop. What's next?",
        answers = { "Do a fast takeoff to straighten it.", "Remove or secure the load and check the quad is safe to fly.", "Make the flag bigger so it flaps slower.", "Give the flag its own Part 107." },
        correct = 2, reason = "Your quad does not offer aerial flag shredding. Secure the load before takeoff.",
    },
    {
        prompt = "You're the certified pilot in charge of a paid shoot. Which two documents do you need on you?",
        answers = { "Your invoice and parking receipt.", "Your sponsor badge and pilot lanyard.", "Your remote pilot certificate and photo ID.", "A screenshot of chat saying you're legit." },
        correct = 3, reason = "Keep both handy. The FAA doesn't accept a character reference from chat.",
    },
}

return Exam
