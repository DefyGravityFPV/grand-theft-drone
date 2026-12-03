local room = require("data.downtown").mallInterior
local Mall = { name = "Red Tag Superstore" }

Mall.cartOffsets = { n = { 0, -12 }, s = { 0, 8 }, e = { 11, -4 }, w = { -11, -4 } }

Mall.person = {
    name = "Vega FPV", portrait = "vega", color = 0x99dca6, introBit = 65536,
    tagline = "Guerilla whoop video headliner", quote = "I scout the exit before I shoot the gap.",
}

Mall.courses = {
    {
        title = "Guerilla Whooping at Red Tag", gates = "gates", best = "redTagBest", laps = 2, subs = 120,
        description = "Film two laps through the store aisles during opening hours.",
        briefing = {
            { "vega", "I'm Vega. Store's open. We do not have permission. The lady by the carts absolutely does." },
            { "player", "I thought those cereal aisles looked huge on camera. Turns out that's because we're filming from a cereal box." },
            { "vega", "Two laps on one pack. Watch the battery at the crossings. If someone asks you to land, that's the end of the take." },
            { "vega", "Ease off the right stick at crossings. The amber marker is a cart or shopper ahead. Center the stick to stop." },
            { "player", "One take. No cart cameos if I can help it." },
            { "spider", "I want a clean clip. If the manager comes on camera, that's a different kind of reel." },
        },
    },
    {
        title = "Whoop the Food Court", gates = "foodGates", best = "foodCourtBest", laps = 3, subs = 210,
        afterInterview = true, batteryLevel = 2,
        description = "Get three laps past checkout in one take. The Tiny Whoop needs Battery +2.",
        briefing = {
            { "vega", "You made it through the interview. I've got a faster line across the cafe and past checkout." },
            { "player", "If I get that last turn in one take, that's the thumbnail." },
            { "vega", "Three laps. You brought the Battery +2 pack. The carts still have the right of way." },
            { "spider", "The checkout marshal is in a vest and she does not work for the race." },
        },
    },
}

Mall.pizzaLead = {
    { "vega", "I'm giving the store a break. Spider's got a pizza for Patch Alley over at Beer Goggles." },
}

Mall.checkoutWait = {
    { "vega", "We're giving the store a breather. Check back later for the checkout line." },
}

Mall.batteryRequirement = "Upgrade the Tiny Whoop to Battery +2 at JB's"
Mall.parkRequirement = "Finish your visit to /r/fpv park"
Mall.checkoutRequirement = "Continue the main story to unlock this race"
Mall.checkoutBattery = {
    { "vega", "The checkout line takes three laps. Get Battery +2 for your Tiny Whoop at JB's and come back." },
}

function Mall.requirement(state, number)
    local course = Mall.courses[number]
    if state.mallBrief < number and state.mallWins < number then
        if number == 1 and state.parkTalk == 0 then return Mall.parkRequirement end
        if state.mallWins < number-1 then return "Complete Guerilla Whooping at Red Tag" end
        if course.afterInterview and state.faaCase < 3 then return Mall.checkoutRequirement end
    end
    local battery = state.equipped == 1 and state.battery or state.whoopBattery
    if course.batteryLevel and (battery or 0) < course.batteryLevel then return Mall.batteryRequirement end
end

for _, course in ipairs(Mall.courses) do
    course.contact = { title = course.title, text = "Talk to Vega FPV", place = "vega" }
    course.pad = { title = course.title, text = "Launch a Tiny Whoop from the pickup mat", place = "pad" }
    course.land = { title = course.title, text = "Return to the launch mat", signal = "mallLand" }
    course.steps = {}
    for i = 1, #room[course.gates] do
        local prompt = i == #room[course.gates] and "Cross the finish stripe" or "Fly through the next gate"
        course.steps[i] = { title = course.title, text = prompt, gate = i }
    end
end

return Mall
