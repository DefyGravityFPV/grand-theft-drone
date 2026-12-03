local step = require("config").step
local Records = {}

local racePilots = { "Capt Vanny", "FrankieFPV", "Shaggs FPV", "Botshredder", "Spider Streamer", "Chase Mojo" }
local whoopPilots = { "Vega FPV", "Botshredder", "Spider Streamer", "Moss Rippin", "Lou Rocket", "Chase Mojo" }
local bashDrivers = { "Mara Treads", "Wade Axle", "Spider Streamer" }
local sprintDrivers = { "June King", "Nico Apex", "Spider Streamer" }
local crawlerDrivers = { "Ollie Lowgear", "Ruth Stone", "Spider Streamer" }
local planePilots = { "Joss Bixley", "Bev Rollins", "Dale Heller", "JB", "Spider Streamer" }
Records.tracks = {
    { key = "redTagBest", title = "Red Tag Aisles", times = { 24.9, 30.8, 39.5 }, pilots = whoopPilots, ticks = true },
    { key = "foodCourtBest", title = "Red Tag Food Court", times = { 47.2, 60.4, 73.4 }, pilots = whoopPilots, ticks = true },
    { key = "teamCircuitBest", title = "Blue Beast Flight Line", times = { 27.2, 34.3, 37.2 } },
    { key = "meadowBest", title = "Meadow Open", times = { 21.5, 26.8, 28.6 } },
    { key = "jamBest", title = "LiPo Whoop Jam", times = { 32.4, 40.3, 43.1 } },
    { key = "jbInviteBest", title = "JB Invitational", times = { 18.8, 23.2, 24.9 } },
    { key = "golfBest", title = "Fox Run Open", times = { 25.4, 30.5, 33.1 } },
    { key = "alderBest", title = "Last Pack Qualifier", times = { 30.6, 37.2, 40.4 } },
    { key = "invitationalBest", title = "Last Pack Cup", times = { 34.6, 40.9, 43.7 } },
    { key = "rcCarBest", title = "Bash & Break Shakedown", times = { 32.6, 38.5, 46.3 }, pilots = bashDrivers, ticks = true },
    { key = "rcSprintBest", title = "Switchyard Flat Out", times = { 31.8, 36.2, 46.4 }, pilots = sprintDrivers, ticks = true },
    { key = "rcCrawlerBest", title = "Copper Canyon Crawl", times = { 47.1, 55.9, 67.6 }, pilots = crawlerDrivers, ticks = true },
    { key = "rcBreakwaterBest", title = "Breakwater Rock Crawl", times = { 72.7, 83.4, 105.5 }, pilots = crawlerDrivers, ticks = true },
    { key = "rcPlaneBest", title = "Crosswind Checkout", times = { 47.2, 53.6, 64.8, 67.3, 77.2 }, pilots = planePilots, ticks = true },
    { key = "rcRidgeBest", title = "Suncrest Wind Check", times = { 82.8, 89.6, 98.8, 105.4, 117.6 }, pilots = planePilots, ticks = true },
}

local byKey = {}
for _, track in ipairs(Records.tracks) do byKey[track.key] = track end

function Records.snapshot(state, key, runTime)
    local track = assert(byKey[key], "Unknown track record " .. tostring(key))
    local times, rows = track.times, {}
    local entrants = track.pilots or racePilots
    for i, name in ipairs(entrants) do
        rows[i] = { name = name, time = times[i] or times[3]*(1+(i-3)*0.18) }
    end
    local time = runTime or state[key]*(track.ticks and step or 1)
    local place
    if time > 0 then
        place = 1
        while rows[place] and rows[place].time <= time do place = place+1 end
        table.insert(rows, place, { name = "You", time = time, player = true })
    end
    return { title = track.title, rows = rows, place = place, time = time }
end

function Records.time(seconds)
    local tenths = math.floor(seconds*10+0.5)
    return string.format("%d:%02d.%d", tenths//600, tenths//10%60, tenths%10)
end

return Records
