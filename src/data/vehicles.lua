local vehicles = {}

local entries = {
    { "whoop", "Tiny Whoop", "An aisle menace that fits in your palm. Great for guerilla whooping. Watch the carts.", 0xff9c67 },
    { "cine", "Cinewhoop", "Four ducts and one job. Make the subject look like they meant to do that.", 0x7be0d9 },
    { "freestyle", "Five-inch", "Five inches of confidence. The trees still get a vote.", 0xed9bd6 },
    { "ebike", "LiPo City E-bike", "One owner, one cargo crate, and fifteen noises that are probably fine.", 0xf2a079 },
    { "dirt", "Bash & Break 4S Buggy", "The pit crew calls it 4S. The quarry calls it a very small dust storm.", 0xf1ad76 },
    { "sprint", "Fatuba 1:10 Sprint", "A 6S touring car for blacktop. Low stance, quick steering, and painted mirrors that never make it past the third run.", 0x8dcdea },
    { "crawler", "Ollie's Scale Crawler", "Overbuilt, overgeared, obsessively scale. The little winch has a bigger tool budget than you.", 0xeeb88c },
    { "trainer", "Crosswind Club Trainer", "A forgiving foam trainer until the wind has an opinion.", 0xf4d69d },
    { "expectations", "Low Expectations", "Hand-tuned. Nobody said what for. The electrical tape is structural.", 0x90badc },
    { "bench", "Bench Special", "Three kinds of screws. Each one emptied a different drawer.", 0xffc36d },
    { "relay", "Floodway Relay Prototype", "Extra range, extra braking, and just enough labels to raise more questions.", 0x8dd9b4 },
    { "suncrest", "Suncrest Crosswind Special", "Too pretty to stall. Too light to ignore the windsock.", 0xcfabe8 },
    { "mavix", "DJX Mavix 8K", "Eight thousand pixels from Scharfenfreude Optik. It flies itself and still wants a pilot credit.", 0xa0e7e7 },
}

vehicles.mask = (1 << #entries)-1
for i, entry in ipairs(entries) do
    vehicles[entry[1]] = { id = entry[1], name = entry[2], text = entry[3], color = entry[4], bit = 1 << (i-1) }
end

vehicles.loaners = { rcCar = "dirt", rcSprint = "sprint", rcCrawler = "crawler", rcBreakwater = "crawler",
    rcPlane = "trainer", rcRidgePlane = "suncrest" }

return vehicles
