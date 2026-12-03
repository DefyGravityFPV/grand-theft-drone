local Broker = {}

Broker.people = {
    graham = { name = "Gaspard Reverneau", portrait = "graham", color = 0x9adcee, introField = "grahamSeen",
        tagline = "AERIAL CAREER COACH", quote = "The sky is full of billable hours." },
}

Broker.meet = {
    { "graham", "Gaspard Reverneau. I run Reverneau Aerial Academy and book flights for the East Ridge property crowd." },
    { "graham", "If you can keep a horizon level and answer an email, you're already ahead of half my graduates." },
    { "player", "How much is the course?" },
    { "graham", "I'm recruiting. I'd rather have you deliver the footage than buy a video of me talking about it." },
    { "spider", "His course must be good if even he wants you to skip to the part where they pay you." },
    { "graham", "Bring your Part 107 and a Mavix. The owners signed off. The buyers' agents think I'm the one flying." },
    { "graham", "If JB's got you pricing an FPV build, save for a Mavix first. These jobs can cover that FPV frame." },
    { "player", "Put my name on the invoice. They can have your name on the launch announcement." },
}

Broker.locked = {
    license = {
        { "graham", "Take your Part 107 test at FAA headquarters. My clients ask for the certificate before they'll write a check." },
        { "player", "I'll swing by the test counter. You can keep the prep course loaded up for the next guy." },
    },
    aircraft = {
        { "graham", "You'll need your own Mavix for these commissions. The listing agency insists on the camera profile they bought for the office." },
        { "player", "I can save for the drone. First I want to see the size of these checks." },
    },
    endurance = {
        { "graham", "The breakwater client needs enough reserve to send you up for a second take. JB can install Mavix Plus Battery level two." },
        { "player", "I'll upgrade the Mavix before I head to the harbor." },
    },
    wait = {
        { "graham", "I'm waiting for the client's next release. Once the paperwork clears, I'll have the next address." },
        { "player", "I'll go fly a pack before the inbox eats my afternoon." },
    },
}

Broker.jobs = {
    {
        title = "Listing With a View",
        briefing = {
            { "graham", "The brochure crops out half the acreage. The owner wants ten photos that show the house, the orchard, and where the driveway goes." },
            { "graham", "Work around the house. The Mavix changes height for the wide shots. Wait until the frame locks, then take the photo at each mark." },
            { "spider", "Chat, does an aerial shot add square footage? Asking for the real estate industry." },
        },
        success = {
            { "graham", "Ten usable angles. The buyers can spend all day looking at a house they won't tour." },
            { "player", "I'll send you the files. Send me the part of the listing I can actually afford." },
        },
        retry = {
            { "graham", "Let's try again. Center the house at each mark and press action when the shutter is ready." },
        },
    },
    {
        title = "Fairway Survey",
        briefing = {
            { "graham", "Fox Run wants an overhead map of the fairway. The grounds crew blocked out the area for our flight." },
            { "graham", "Seven samples per pass, five passes across the fairway. The camera stays pointed down. Slow over each mark so the next photo overlaps the last." },
            { "player", "I'll let the drone handle the camera. Just don't hand me a lawnmower when I land." },
            { "spider", "The client finally found a way to make money off a drone filming grass." },
        },
        success = {
            { "graham", "Every seam lines up. The greenskeeper can measure the fairway from his chair now. That's his dream job." },
        },
        retry = {
            { "graham", "A couple of strips don't join. Give the camera a beat at every mark before you move on." },
        },
    },
    {
        title = "Blue Hour Quay",
        briefing = {
            { "graham", "The waterfront association wants to make its whole south quay look worth getting off the ferry for. They hired us for nine moving shots, from the loading district to open water." },
            { "graham", "Glide through each mark without stopping. Turn the camera toward the quay and hold it in frame as you go by." },
            { "player", "I'll give them one smooth line to cut from. If they want a close-up of the dumpster, that's a change order." },
            { "spider", "Don't cut the dumpster. It's doing more for the waterfront than half the city council." },
        },
        success = {
            { "graham", "They used all nine takes. Your check cleared before they finished their first PowerPoint." },
            { "player", "Good. My battery charger takes cash." },
            { "spider", "Client gets the footage. Pilot gets paid. Somebody print that and put it on a course completion certificate." },
        },
        retry = {
            { "graham", "Ease through the marks without stopping. You can turn the camera toward the quay while the drone is still moving." },
        },
    },
    {
        title = "Breakwater Watch",
        briefing = {
            { "graham", "The harbor crew wants to see where the boat wakes hit the rock wall. It's the labeled gray strip at the south waterline. Keep that strip in frame for eight ten-second shots." },
            { "graham", "Get the Mavix Plus Battery to level two at JB's. Keep 55 percent in the pack when you land. The harbor crew wants room for a second take." },
            { "player", "You want me to lurk over the harbor without killing the battery. Finally, a job where flying slow pays." },
            { "spider", "Eight takes, one rock wall. Good luck finding a thumbnail face for that." },
        },
        success = {
            { "graham", "All eight angles and enough charge to go back up. I can invoice that." },
        },
        retry = {
            { "graham", "The watch needs all eight angles. Frame the breakwater and hold each mark for the full ten seconds." },
        },
    },
}

Broker.finished = {
    { "graham", "The East Ridge clients have their footage. If another listing needs a pilot, I'll have your invoice template ready." },
    { "player", "You can keep the template. Let me know when you've got a deposit." },
}

return Broker
