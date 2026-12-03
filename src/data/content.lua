local C = {}

C.people = {
    player = { name = "You", portrait = "player", color = 0x8eb8eb },
    bot = { name = "Botshredder", portrait = "bot", color = 0xb8e593, introBit = 1,
        tagline = "Alley freestyle", quote = "Go fly or something. Whatever." },
    spider = { name = "Spider Streamer", portrait = "spider", color = 0xff784c, introBit = 2,
        tagline = "Always broadcasting", quote = "Streaming live from the heart of LiPo City." },
    jb = { name = "JB", portrait = "jb", color = 0x79e0c4, introBit = 4,
        tagline = "Shop owner and flight coach", quote = "Are you ready to learn?" },
    blunte = { name = "Chuggy-FPV", portrait = "blunte", color = 0xe6bb7e, introField = "blunteSeen", preserveCase = true,
        tagline = "Bench tech and co-host", quote = "AryuPilot on a Tiny Whoop? Worst firmware choice ever." },
    chase = { name = "Chase Mojo", portrait = "chase", color = 0xffc366, introBit = 8,
        tagline = "Pilot with a plus-one", quote = "Mika and I are kind of a package deal." },
    mika = { name = "Mika", portrait = "mika", color = 0xceaff2, introBit = 4096,
        tagline = "Here for her own reasons", quote = "You can just say I instead of we. It's allowed." },
    local1 = { name = "LiPo Local", portrait = "local", color = 0xbdadc9 },
}
C.people.vega = require("data.mall").person
for id, person in pairs(require("data.encounters").people) do
    C.people[id] = person
end

C.pilotIntro = {
    name = "Pilot", portrait = C.people.player.portrait, color = C.people.player.color,
    introLabel = "LIPO CITY", tagline = "Beginner FPV pilot",
    quote = "First I need a quad. Then I want a clip worth watching.",
    goal = "Find Botshredder in the alley. He knows who can get you flying.",
}

C.spiderVideoNews = {
    "New JB deep dive. One tick in a gyro log. The fix was a loose screw.",
    "Vega posted a whoop lap through a laundromat at rush hour. Chat, he wasn't there to do laundry.",
    "FrankieFPV dropped a drift chase. He loses the car in smoke and finds it at the next apex.",
    "Bot uploaded a whoop run at the bus depot. He flew past twelve departure boards and somehow only read the one that said SECURITY.",
    "JB weighed three brands of heat shrink. The lightest one costs more than the scale.",
    "Blue Beast chased a snowmobile. Shaggs held the shot through a whiteout. Does that lens have defrost?",
    "JB's new upload is 'UART or UARN'T?' Three ports on the board. The only free one is under the stack.",
    "Flick FPV dropped a train chase. I thought it was full-size until he passed a bottle cap.",
    "New JB upload. Four ways to route a zip tie. I used up all four ways getting it off.",
    "Capt Vanny threaded a moving stage set. The door shut behind his quad right on the orchestra's downbeat.",
}

C.spiderRedTagTip = "Tip from OSDGremlinFPV. FAA jackets by Red Tag. The cart return is a federal observation post now."

C.spiderRepeatClips = {
    "That spot again? Even the pigeons are asking for royalties.",
    "Same spot? Chat's getting mail there now. Find us a new one.",
}

local cableThanks = {
    { "chase", "Mika and I knew you'd come through. Thanks for the cable." },
    { "mika", "Chase called three times to make sure you got it. They started answering 'Yes, Chase.'" },
}

C.dialogue = {
    blunteBench = {
        { "blunte", "Won't arm? Props off first. Move a stick and watch the bars in the receiver tab." },
        { "player", "The radio sees the stick. The quad doesn't." },
        { "blunte", "Check the receiver is powered and bound. Then make sure Serial RX is on the UART you actually wired." },
        { "player", "So I buy another board, right? Let this one mature in the drawer." },
        { "blunte", "Save the config and change one thing at a time. The drawer's full of boards that needed one correct setting." },
    },
    blunteAfter = {
        { "blunte", "JB's USB-C lead powered the board. The one with tape carries data too. Use that one for the configurator." },
        { "player", "You tested both?" },
        { "blunte", "Yeah. I restarted the configurator twice before it occurred to me to try another cable." },
    },
    dumpster = {
        { "player", "Botshredder? Want a hand with that lid?" },
        { "bot", "Hang on. I found a crust with cheese on it. That's lunch and a side." },
        { "spider", "Live chat, Bot's got a food sponsor. Slice Joint just doesn't know it yet.", "newsBreak" },
        { "player", "I saw you rip past the laundromat. There's a gap behind it I walk past every day. I want to fly that." },
        { "bot", "Over the dryer vent? My first quad's still stuck in the grille. I posted the run where I made it.",
            action = "SUBSCRIBE", signal = "dumpster" },
        { "player", "Found it. Subscribed. Who can get me flying?" },
        { "bot", "Go to JB's FPV Shop. Tell him I sent you. He'll get you in the air." },
        { "player", "Thanks, Bot. Next time I'll bring a slice." },
        resumeAt = 6,
    },
    shop = {
        { "jb", "Bot sent you? Last time he paid me in arcade tokens. You'll do better, right?" },
        { "player", "I've got fifty bucks and a list of gaps I want to film. Can we start with something small?" },
        { "jb", "Fifty bucks should get you out the door with something that flies." },
        { "jb", "I brought out two loaners. Break one and it's still my problem. I'd like to see what you do with the sticks." },
        { "jb", "This is Low Expectations. Launch it right here. Give it a nudge sideways and see if it holds a line.", "spark" },
    },
    shopReady = {
        { "jb", "The loaner's ready. Launch and give it a nudge. I'll stand back." },
    },
    shopSecond = {
        { "player", "That PID tune's got two modes. Twitch and panic." },
        { "jb", "I tuned it for my thumbs. I should probably get my thumbs checked." },
        { "jb", "Take a breath. The Bench Special flew a whole pack yesterday." },
        { "player", "And nothing's changed since yesterday?" },
        { "jb", "Just the props. And the tune. And most of the things holding it together." },
        { "jb", "Easy on the stick. Same little nudge as before.", "wobble" },
    },
    shopBeforeReveal = {
        { "player", "You all right? I can come back when the smoke clears." },
        { "jb", "I'm fine. There's one more in that long box. Hold out your hand." },
    },
    shopReveal = {
        { "jb", "I've fixed a lot of these. I've never had one do that." },
        { "player", "You saw it come right at me, right?" },
        { "jb", "Yeah. It's not supposed to glow like that. I need to check the BetaWing diff file." },
        { "jb", "That board has no LEDs. There's not even a battery in it." },
        { "jb", "I could warranty it, or I could let you have it for free." },
        { "player", "What's the catch?" },
        { "jb", "Three builds due tonight. I've got time to hand you a box." },
        { "jb", "Take it through five gates around the shop, then bring it back to you." },
        { "player", "Deal. Let's see what it saw in me." },
    },
    chase = {
        { "chase", "Mika and I need a USB data cable for the quad. I left mine at the last spot. The Print Shop set one aside." },
        { "mika", "I got both of us and three quads home. Apparently the cable didn't make the cut." },
        { "chase", "Mika and I put a hundred aside for the pickup. That little cable's all that's keeping me on the ground." },
        { "mika", "Use action outdoors to get on your e-bike. It'll save you a walk." },
        { "mika", "Follow the blue route to the Print Shop. Take the cable from the pickup spot out front." },
        { "spider", "A hundred bucks for a cable run. Chat, I take back everything I said about that drawer full of old cords." },
    },
    chaseWaiting = {
        { "chase", "Mika and I will be here when you get back from the print shop." },
        { "mika", "The cable's under Chase Mojo. The pickup's out front." },
    },
    chaseDelivered = {
        cableThanks[1], cableThanks[2],
        { "mika", "We've got a parts run for JB once the box is ready. Go meet the picnic group at /r/fpv Park, then find us outside CNC Bros." },
    },
    chaseDeliveredAfterPark = {
        cableThanks[1], cableThanks[2],
        { "mika", "The box for JB just came in. Find us outside CNC Bros if you want another paid run." },
    },
    chaseAfter = {
        { "chase", "Mika and I are waiting on JB's parts from CNC Bros. Have you met the picnic group at /r/fpv Park?" },
        { "mika", "Look for the picnic table. They brought a toolbox, so I assume somebody forgot lunch." },
    },
    courier = {
        { "chase", "Mika and I have a parts box for JB. He's home in Cedar Heights." },
        { "mika", "$120 for the drop. Get it there in forty-two seconds and I'll double it." },
        { "chase", "Mika picked the curb west of CNC Bros. Meet us there on your e-bike. Taking the box starts the clock." },
        { "spider", "Forty-two seconds. Chat, you can race the clock and still get paid if the clock wins." },
    },
    courierDelivered = {
        { "jb", "There they are. I was about to build this thing with spare screws from my toaster." },
    },
    courierInTransit = {
        { "chase", "Mika says JB's waiting for the box you've got. Cedar Heights, up the dirt driveway." },
    },
    courierAfter = {
        { "chase", "Mika and I can line up another parts run. Track Rush Delivery on your mission board if you want it." },
    },
    food = {
        { "spider", "Good news, chat. Everybody left the meetup before the second pizza order showed up." },
        { "spider", "Hey, can you take these extra pizzas down to Patch Alley? It's next to the Dollar Store. I'll cover the delivery." },
        { "player", "I'll get them there while they're still hot." },
    },
    botAfter = {
        { "bot", "I subscribed back. If a mysterious account named Bin Dinner shows up, that's me." },
    },
    botPack = {
        { "bot", "Orange backpack's gone. I had it on my back when I filmed the pizza sign. I remember setting it down, which is where my memory generally stops." },
        { "player", "Did the camera keep recording after that?" },
        { "bot", "I sent Spider the outtake. Start outside Slice Joint and see if he can line the shot up. Find my bag and I'll cover a pack and put you in my next video." },
    },
    botPackClue = {
        { "spider", "Got it. Here's the outtake. Look past the pizza box when he turns. Pink HOUDINI RECORDS letters out of focus, orange flap by the service lane." },
        { "player", "That means he's behind the tape shop. I'll check the lane." },
        { "spider", "If you find an actual tape, give it to Bot. He'll try to flash it." },
    },
    botWaiting = {
        { "bot", "I didn't delete it off Spider's phone. That's about as good as my backup system gets." },
    },
    botReturned = {
        { "bot", "You found it! Everything's here. Even the slice I was saving." },
        { "player", "Keep the slice. Send those viewers my way." },
    },
    jbAfter = {
        { "jb", "Need a new frame or a tune? I'll be here till the last build arms." },
    },
}

C.hints = {
    "Bot? Check the alley behind Slice Joint. Follow the rattling.",
    "Someone's livestreaming a dumpster. You've got a lead.",
    "I already reported that trash can. I stand by my decision.",
}

C.reactions = {
    crash = { "SOMEBODY CLIP THAT SHIT!", "CHAT, THAT'S A FINANCIAL DISASTER!" },
}

C.drones = {
    { id = "whoop", name = "Tiny Whoop", class = "INDOOR", speed = 124, accel = 315,
      brake = 375, climb = 60, battery = 52, range = 420, price = 0, repair = 12,
      purpose = "Fly the shop loop, park practice and the Red Tag aisles.",
      payload = 0, camera = 1, color = 0xff784c },
    { id = "cine", name = "Cinewhoop", class = "CINEMATIC", speed = 153, accel = 265,
      brake = 290, climb = 65, battery = 68, range = 440, price = 750, repair = 30,
      purpose = "Follow cars and vans. Part 107 opens paid filming jobs.",
      payload = 1, camera = 3, color = 0x74e3c5, upgradeBonus = { battery = 22 } },
    { id = "freestyle", name = "Five-inch", class = "FREESTYLE", speed = 212, accel = 415,
      brake = 440, climb = 89, battery = 82, range = 530, price = 950, repair = 45,
      purpose = "Race and fly freestyle. Upgrade the VTX for the Slatewash ridge.",
      payload = 1, camera = 2, color = 0xf17075, upgradeBonus = { range = 55 } },
    { id = "mavix", name = "DJX Mavix 8K", class = "CAMERA DRONE", speed = 111, accel = 155,
      brake = 315, climb = 50, battery = 152, range = 580, price = 575, repair = 55,
      purpose = "Part 107 opens paid camera work. A Plus Battery unlocks Breakwater Watch.",
      payload = 0, camera = 4, color = 0xa0e7e7, cameraOnly = true, yawSpeed = 1.85, sprite = "djx_mavix",
      upgradeBonus = { battery = 25, speed = 5, range = 35 },
      upgradeNames = { battery = "Plus Battery", speed = "Power Profile", range = "Link Module" } },
}

C.upgrades = {
    { name = "Battery", shortName = "Batt", id = "battery", price = 45, bonus = 17 },
    { name = "Motors", id = "speed", price = 55, bonus = 14 },
    { name = "VTX", id = "range", price = 55, bonus = 50 },
}

C.paint = {
    { name = "Stock" },
    { name = "Orange", color = 0xff6a32 },
    { name = "Mint", color = 0x74e3c5 },
    { name = "Rose", color = 0xf170a0 },
}

return C
