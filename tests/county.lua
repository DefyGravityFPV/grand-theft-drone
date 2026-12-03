local app, import = assert(loadfile(gtd_bundle))()
local Game, Save = import("gameplay.game"), import("engine.save")
local map, cfg = import("data.downtown"), import("config")
local Route = import("world.route")
local places = import("data.missions").places
local HUD, Screens = import("ui.hud"), import("ui.screens")
-- Schema 9 stored both the pilot position and a separate mounted bike position.
local legacy = [[GTD
schema=9
build=0.0.80
seq=10
story=5
x=741
y=990
bikeX=779
bikeY=896
mounted=1
whoop=1
introduced=65540
mallBrief=2
mallWins=2
rcBrief=31
rcSprintBest=1490
check=14519
]]
local files = { ["gtd-a.sav"] = legacy }
local storage = {
    read = function(name) return files[name] end,
    write = function(name, content) files[name] = content; return true end,
}
local save = Save.new(storage, map)
local state = assert(save.state)
assert(state.rcSprintMedal == 1 and state.mallWins == 2 and state.rcSprintBest == 1490)
assert(state.introduced == 0 and state.rcBrief == 31 and state.rcBreakwaterBest == 0)
assert(state.x == 741 and state.y == 990 and state.mounted == 1)
assert(state.bikeX == nil and state.bikeY == nil)
print("PASS schema 9 position, resumed mount, store wins, sprint time and updated Vega intro")

local game = Game.new(map, save, app.p, state)
app.g = game
app:open("play")
local frames, drawn = 0, 0
local stops = { "megaMall", "rcBreakwater", "rcCrawler", "rcRidgePlane", "rcSprint", "jbHouse", "redditPark", "shop" }
local visited, crossings = {}, {}
local facings = {}
local border = map.outer.crossingX
assert(game.mounted and game.player.x == 741 and game.player.y == 990 and not game.bike)

for _, key in ipairs({ "shop", "usb", "redditPark", "cncBros", "jbHouse", "rcBreakwater", "floodwayHarbor" }) do
    local tx, ty = table.unpack(map[key])
    local walking = tx < map.outer.crossingX
    local radius = walking and 6 or 9
    local reference = assert(Route.find(map, 581, 659, tx, ty, radius, walking))
    local indexed = assert(Route.find(map, 581, 659, tx, ty, radius, walking, game.space))
    assert(#reference == #indexed, "Collision grid changed the route to " .. key)
    for i, point in ipairs(reference) do
        assert(point.x == indexed[i].x and point.y == indexed[i].y, "Collision grid changed a turn to " .. key)
    end
end
print("PASS indexed walking routes preserve the same turns from Downtown to seven city and county destinations")

local surface = game.rideSurface
for _, point in ipairs({ {7083,1590}, {7112,1797}, {5390,3060}, {5918,3540}, {7696,3500},
    {3408,1950}, {3740,1590}, {3950,1797}, {7000,339}, {6174,813} }) do
    assert(not surface:contains(point[1], point[2]), "Removed road or dirt driveway is still rideable")
end

local function checkHandoff(startX, startY, targetX, targetY, rideLimit, walkLimit)
    local route = assert(Route.ride(game.space, surface, startX, startY, targetX, targetY))
    local travel = 0
    for i = 2, #route do
        local from, to = route[i-1], route[i]
        local dx, dy = to.x-from.x, to.y-from.y
        travel = travel+math.sqrt(dx*dx+dy*dy)
        assert(dx == 0 or dy == 0, "Ride route must turn at right angles")
        local endX, endY = surface:move(from.x, from.y, to.x, to.y)
        assert(endX == to.x and endY == to.y, "Ride route leaves pavement")
        assert(Route.segmentClear(map, from, to, 9, 0, game.space, true), "Ride route crosses an obstacle")
    end
    local curb = route[#route]
    assert(travel <= rideLimit and surface:contains(curb.x, curb.y), "Ride takes an unnecessary detour")
    assert(math.abs(curb.x-targetX)+math.abs(curb.y-targetY) <= walkLimit, "Curb is too far from the contact")
    local walk = assert(Route.find(map, curb.x, curb.y, targetX, targetY, 6, true, game.space))
    assert(walk[#walk].x == targetX and walk[#walk].y == targetY, "Walking handoff cannot reach the contact")
end
checkHandoff(741, 990, 812, 1025, 106, 0)
checkHandoff(6070, 990, map.jbHouse[1], map.jbHouse[2], 220, 135)
checkHandoff(6300, 990, map.jbHouse[1], map.jbHouse[2], 220, 135)
checkHandoff(4028, 2868, map.rcCrawler[1], map.rcCrawler[2], 1450, 115)
checkHandoff(3605, 1797, 3408, 2134, 2700, 0)
print("PASS finite roads keep courses, shoreline and dirt driveways clear, with direct paved handoffs to JB and Copper Canyon")

local testRoot = debug.getinfo(1, "S").source:sub(2):match("^(.*[/\\])")
local roadPilot = assert(loadfile(testRoot .. "road_pilot.lua"))()
local function ride(key)
    local target = map[key]
    game:setWaypoint(target, places[key] or key)
    local route = assert(game.route, "No route to " .. key)
    local pilot = game.player
    roadPilot(game, 8, function(input)
        local west = pilot.x < border
        game:update(cfg.step, input)
        assert(game.rideSurface:contains(pilot.x, pilot.y), "Mounted travel must stay on the road or sidewalk.")
        facings[pilot.facing] = true
        if west ~= (pilot.x < border) then
            local bridge = math.abs(pilot.y-map.outer.crossing[2]) < 53 and "north" or "south"
            crossings[bridge] = (crossings[bridge] or 0)+1
            if crossings[bridge] == 1 then
                app:draw()
                host.snapshot(bridge == "north" and "75-ridgeway-bridge.png" or "76-south-creek-bridge.png")
            end
        end
        frames = frames+1
        if frames % 3 == 0 then
            app:draw()
            drawn = drawn+1
        end
    end, 2400)
    local curb = route[#route]
    assert(game.mounted and game.rideSurface:contains(curb.x, curb.y)
        and math.abs(game.player.x-curb.x) < 8 and math.abs(game.player.y-curb.y) < 8)
    visited[key] = (visited[key] or 0)+1
end

for _, key in ipairs(stops) do ride(key) end
app:open("pause")
app:open("map")
game:setWaypoint(map.rcBreakwater, places.rcBreakwater)
app:draw()
host.snapshot("49-breakwater-city-route.png")
assert(select(3, HUD.mapWindow(game, true)) == map.width)
app:menuEvent({ nav = 1 }, cfg.step)
assert(app.mapZoom == 2 and select(3, HUD.mapWindow(game, true, app.mapZoom)) == map.width/2)
app:menuEvent({ yaw = 0 }, cfg.step)
app:menuEvent({ yaw = 0.85 }, cfg.step)
assert(app.mapZoom == 3)
app:menuEvent({ x = 0, yaw = 0 }, cfg.step)
local from = app:mapWindow()
for _ = 1, 8 do app:menuEvent({ x = 1 }, cfg.step) end
local left, top, spanX, spanY = app:mapWindow()
assert(left > from and left <= map.width-spanX)
app:menuEvent({ tapX = Screens.mapX+Screens.mapWidth*0.5, tapY = Screens.mapY+Screens.mapHeight*0.5 }, cfg.step)
assert(math.abs(game.waypoint[1]-left-spanX/2) < 1 and math.abs(game.waypoint[2]-top-spanY/2) < 1)
app:draw()
host.snapshot("77-local-map.png")
app:menuEvent({ action = true }, cfg.step)
assert(app.screen == "mapPlaces")
app:menuEvent({ back = true }, cfg.step)
assert(app.screen == "map" and app:mapWindow() == left)
app:open("play")

-- Warm the route again after using each map view so the retention sample starts with those caches populated.
for _, key in ipairs(stops) do ride(key) end
collectgarbage("collect")
local before = collectgarbage("count")
while game.elapsed < 960 do
    for _, key in ipairs(stops) do ride(key) end
end
for _, key in ipairs(stops) do assert(visited[key] >= 5) end
assert(crossings.north and crossings.south, "The route should cross both e-bike bridges.")
assert(facings.n and facings.e and facings.s and facings.w, "The e-bike should turn all four ways.")
game:checkpoint()
local saved = Save.new(storage, map)
local resumed = assert(saved.state)
assert(resumed.mounted == 1 and resumed.bikeX == nil and resumed.bikeY == nil)
assert(not files["gtd-" .. saved.slot .. ".sav"]:find("bike[XY]="))
assert(resumed.x == math.floor(game.player.x+0.5) and resumed.y == math.floor(game.player.y+0.5))
assert(resumed.mallWins == 2 and resumed.rcSprintMedal == 1 and resumed.rcSprintBest == 1490)
collectgarbage("collect")
local after = collectgarbage("count")
assert(after-before < 65, string.format("County soak heap grew by %.1f KB", after-before))
print(string.format("PASS county soak %.1f simulated minutes, %d renders, both bridges, %d stops, heap %.1f to %.1f KB",
    game.elapsed/60, drawn, #stops*visited[stops[1]], before, after))
