local frameTime = 0
host.now = function() return frameTime end
assert(host.write("gtd-opening.seen", "GTD OPENING 1\n"))
local app, import = assert(loadfile(gtd_bundle))()
local tick = gtd_tick
local launchYaw

function gtd_tick(...)
    frameTime = frameTime+1/30
    return tick(...)
end

function check_cabinet_signal_bindings()
    local p = app.p
    local state = {}
    local raw = { device = "gamepad", x = 0.8, y = -0.4, yaw = -1, z = 1, dpadY = -1 }
    local x, y, lane, labels = p.arcadeSignals(raw, 0.1, state)
    assert(x == -1 and y == -1 and lane == nil and labels[2] == "D-PAD U")
    raw.dpadY, raw.yaw, raw.z = 0, 0, 0
    p.arcadeSignals(raw, 0.1, state)
    raw.dpadY = -1
    x, y, lane = p.arcadeSignals(raw, 0.1, state)
    assert(x == 0 and y == 0 and lane == 2 and raw.x == 0.8 and raw.y == -0.4)
    assert(select(3, p.arcadeSignals(raw, 0.1, state)) == nil)
    raw.dpadY = 0
    p.arcadeSignals(raw, 0.1, state)
    raw.dpadX, raw.dpadY = 1, 1
    assert(select(3, p.arcadeSignals(raw, 0.1, state)) == nil, "D-pad diagonals must not select a signal")

    raw.device, raw.dpadX, raw.dpadY = "usb", nil, nil
    p.readRadio(raw, 2)
    x, y, lane, labels = p.arcadeSignals(raw, 0.1, state)
    assert(x == nil and y == nil and lane == nil and labels.downOnly)
    assert(table.concat(labels, " ") == "SA SB SC SD")
    assert(labels.positions == raw.puzzleSwitches and labels.positions[1] == 1 and labels.positions[4] == 0)
    local initialLevels = labels.positions
    local function radioLane(buttons)
        p.readRadio(raw, buttons)
        local auxX, auxY, note, radioLabels = p.arcadeSignals(raw, 0.1, state)
        labels = radioLabels
        assert(auxX == nil and auxY == nil and raw.x == 0.8 and raw.y == -0.4)
        assert(labels.positions == raw.puzzleSwitches, "Use the live decoded switch readings")
        return note
    end
    raw.yaw, raw.z = 1, -1
    assert(radioLane(0) == nil and radioLane(2) == nil, "Center does not arm a held switch")
    for answer = 1, 4 do
        local up, down = 1 << ((answer-1)*2), 2 << ((answer-1)*2)
        assert(radioLane(up) == nil and radioLane(0) == nil, "Up arms without itself playing a note")
        assert(radioLane(down) == answer and radioLane(down) == nil, "Only the down edge plays a note")
        assert(radioLane(0) == nil and radioLane(down) == nil, "Center does not rearm the note")
    end
    assert(radioLane(0x55) == nil and radioLane(0xAA) == nil and radioLane(0xAA) == nil,
        "Simultaneous down edges must not leave a delayed note")
    assert(radioLane(1) == nil)
    p.readRadio(raw, nil)
    assert(next(initialLevels) == nil, "Retained readings must clear when the radio disconnects")
    assert(radioLane(2) == nil, "Reconnecting while down must not use the previous connection's up state")
    assert(labels.positions ~= initialLevels and labels.positions[1] == 1)
    raw.puzzleSwitches[3] = nil
    x, y, lane, labels = p.arcadeSignals(raw, 0.1, state)
    assert(lane == nil and labels.positions == nil, "Do not expose a partially missing switch snapshot")
    p.readRadio(raw, nil)
    raw.device, raw.arcadeLane = "keyboard", 4
    x, y, lane, labels = p.arcadeSignals(raw, 0.1, state)
    assert(x == nil and y == nil and lane == 4 and labels[4] == "L")
    raw.device, raw.arcadeLane = "usb", nil
    x, y, lane, labels = p.arcadeSignals(raw, 0.1, state)
    assert(x == nil and y == nil and lane == nil and labels[4] == "L",
        "Generic USB movement remains independent of cabinet signals")
end

local observed, observedLane, observedLabels, observedTaps, observedPauses

function prepare_observed_radio()
    local signals = {}
    observedTaps, observedPauses = 0, 0
    function app:frame(raw)
        observed = raw
        local auxX, auxY
        auxX, auxY, observedLane, observedLabels = self.p.arcadeSignals(raw, 0.1, signals)
        assert(auxX == nil and auxY == nil, "Radio stick movement must stay independent of cabinet switch signals")
        if raw.action then observedTaps = observedTaps+1 end
        if raw.pause then observedPauses = observedPauses+1 end
        return 0
    end
end

function check_observed_radio_axes(x, y, throttle, yaw)
    assert(observed.device == "usb" and observed.radioModel == "tx15" and observed.springless and not observed.digital)
    assert(observed.x == x and observed.y == y and observed.z == throttle and observed.yaw == yaw)
end

local observedSwitchFields = {
    { "missions", "missionsHeld", "missionsClose" },
    { "backpack", "backpackHeld", "backpackClose" },
    { "map", "mapHeld", "mapClose" },
    { "switchLaunch", "flightSelected", "switchReturn" },
}
local observedSwitchPositions = { -1, 0, 1, 1, 0, 1, -1 }

function check_observed_radio_switch(bank, phase)
    local raw, fields = observed, observedSwitchFields[bank]
    assert(table.concat(observedLabels, " ") == "SA SB SC SD" and observedLabels.downOnly)
    assert(observedLabels.positions == raw.puzzleSwitches
        and observedLabels.positions[bank] == observedSwitchPositions[phase])
    assert((not not raw[fields[1]]) == (phase == 3) and (not not raw[fields[2]]) == (phase >= 3 and phase <= 6)
        and (not not raw[fields[3]]) == (phase == 7), fields[1] .. " emitted the wrong shortcut state")
    assert(observedLane == (phase == 3 and bank or nil), "Cabinet lane must fire only on a down edge after up")
    assert(observedTaps == 0 and observedPauses == 0)
end

function check_observed_radio_action(phase)
    assert(observedLane == nil and not observed.missions and not observed.backpack and not observed.map
        and not observed.switchLaunch and not observed.switchReturn)
    if phase == "idle" then
        assert(observedTaps == 0 and observedPauses == 0 and not observed.action and not observed.pause)
    elseif phase == "tap" then
        assert(observedTaps == 1 and observedPauses == 0 and observed.action and not observed.pause)
    else
        assert(observedTaps == 1 and observedPauses == 1 and not observed.action)
    end
end

function check_xbox_title()
    local raw = app.raw
    assert(app.screen == "title" and app.selected == 2 and app.controls.action == "RT")
    assert(raw.device == "gamepad" and not raw.digital and not raw.springless and raw.usbButtons == "0,0,0,0")
    assert(raw.x == 16384/32767 and raw.y == -24576/32767 and raw.z == 4096/32767 and raw.yaw == -8192/32768)
    assert(raw.menuX == 1 and raw.menuY == 0 and raw.dpadX == 1 and raw.dpadY == 0)
    assert(raw.tapX == nil and raw.tapY == nil)
end

function check_xbox_settings()
    assert(app.screen == "settings" and app.selected == 1 and app.raw.action)
end

function check_xbox_reversal()
    assert(app.screen == "settings" and app.selected == #app.options and app.raw.dpadY == -1)
end

function check_xbox_left()
    assert(app.screen == "settings" and app.selected == #app.options-1 and app.raw.dpadX == -1)
end

function check_xbox_settings_back()
    assert(app.screen == "title" and app.raw.back and app.controls.hold == "LT")
end

function prepare_xbox_flight()
    local map = import("data.downtown")
    local state = import("engine.save").defaults(map)
    state.story, state.whoop, state.cine, state.equipped = 5, 1, 1, 2
    state.controlCardsSeen = 15
    state.x, state.y = 400, 990
    app.bootState = state
    app:start(false)
end

function check_xbox_shortcut(screen, field, edge)
    assert(app.screen == screen and app.raw[field] == edge)
end

function check_xbox_shortcut_back()
    assert(app.screen == "play" and app.raw.back and not app.raw.action)
end

function check_xbox_map()
    assert(app.screen == "map" and app.mapZoom == 2 and app.raw.nav == 0 and app.raw.dpadY == 1)
end

function capture_xbox_heading()
    assert(app.screen == "play" and app.g.drone.active and app.g.drone.manualCamera and app.raw.launch)
    launchYaw = app.g.drone.yaw
end

function check_xbox_flight()
    local drone = app.g.drone
    assert(app.screen == "play" and app.raw.launch and drone.active and drone.returning)
    local angle = (drone.yaw-launchYaw)%(2*math.pi)
    assert(angle > 0.05 and angle < math.pi, "Xbox left stick did not aim the Cinewhoop camera")
end

local analogRoute

local function playCabinets(device, frame, tap)
    local Save, map = import("engine.save"), app.map
    local room, cabinets = map.beerInterior, import("data.arcade")
    local played = 0
    for index, cabinet in ipairs(cabinets) do
        if cabinet.pack then
            local x, y = room.arcade[1]+32+(index-1)*room.cabinetPitch, room.arcade[2]+104
            coroutine.yield(function()
                local state = Save.defaults(map)
                state.story, state.inside, state.x, state.y = 5, 6, x, y
                state.venueSeen, state.venueSeenMore = 65535, 65535
                app.bootState = state
                app:start(false)
            end)
            frame(0, 0, 0)
            assert(app.g:primaryAction() == "beerArcade", cabinet.title .. " cabinet approach failed")
            tap("action", 0)
            assert(app.screen == "arcade" and app.arcade.phase == (cabinet.direct and "run" or "ready")
                and app.arcade.cabinet == cabinet)
            if not cabinet.direct then tap("action", 0) end
            local session = app.arcade
            assert(session.phase == "run" and not session.input.action)
            frame(0.52, -0.45, 0)
            assert(session.input.x > 0.40 and session.input.y < -0.30, "Steering did not reach the cabinet")
            if cabinet.id == "flappy-drone" then
                frame(0, 0, 0.50)
                assert(math.abs(session.input.throttle-0.75) < 0.002, "Absolute height did not reach Flappy Drone")
                frame(0, 0, 0)
                if device == "gamepad" then
                    for _ = 1, 6 do frame(0, 0, 0, 0, "dpad-up") end
                    local height = session.input.throttle
                    assert(height > 0.65 and height < 0.9, "D-pad did not trim Flappy Drone's height")
                    frame(0, 0, 0)
                    assert(session.input.throttle == height, "Releasing the D-pad reset the commanded height")
                    frame(0, 0, -0.50)
                    assert(math.abs(session.input.throttle-0.25) < 0.002, "Analog input did not reclaim height control")
                end
            elseif device == "gamepad" then
                frame(0, 0, 0, -0.70)
                assert(session.input.x < -0.6, "The Xbox left stick did not steer the cabinet")
            end
            assert(session.phase == "run", cabinet.title .. " failed to play")
            if device == "usb" and index == 1 then
                for _ = 1, 25 do frame(0, 0, 0, 0, "action") end
                frame(0, 0, 0)
            else
                frame(0, 0, 0, 0, "back")
            end
            local g = app.g
            assert(app.screen == "play" and not app.arcade and g.player.x == x and g.player.y == y,
                "Back must return to the same cabinet")
            played = played+1
        end
    end
    if played > 0 then
        print("PASS Windows " .. device .. " action, steering, height and exit through " .. played .. " packaged cabinets")
    end
end

local function playAnalogRoute(device)
    local radio = device == "usb"
    local Save, clamp = import("engine.save"), import("engine.mathx").clamp
    local map, job = app.map, import("data.expansion").jobs[5]
    local g, player = app.g, app.g.player

    local function frame(x, y, z, yaw, button)
        coroutine.yield(x or 0, y or 0, z or (radio and -1 or 0), yaw or 0, button)
    end

    local function tap(button, throttle)
        frame(nil, nil, throttle, nil, button)
        if radio and button == "action" then assert(not app.raw.action, "SF acted before its release") end
        frame(nil, nil, throttle)
        if radio and button == "action" then assert(app.raw.action, "A short SF press did not act on release") end
    end

    local function snapshot(shot)
        coroutine.yield(function() host.snapshot("windows-" .. device .. "-" .. shot .. ".png") end)
    end

    local function ground(x, y, leftStick)
        if leftStick then frame(0, 0, -y, x) else frame(x, y) end
    end

    local function goToward(x, y, leftStick)
        for _ = 1, 220 do
            local dx, dy = x-player.x, y-player.y
            local distance = math.sqrt(dx*dx+dy*dy)
            if distance < 3 then return end
            local pace = clamp(distance/76, 0.20, 0.42)
            ground(pace*dx/distance, pace*dy/distance, leftStick)
        end
        error(("Could not walk or ride to %.0f, %.0f from %.1f, %.1f"):format(x, y, player.x, player.y))
    end

    frame()
    assert(app.raw.device == device and not app.raw.digital and app.raw.springless == radio)
    if radio then
        local binding = app.p.controlBindings(g.state, app.raw)
        assert(app.raw.radioModel == "tx15" and binding.radioBrand == "RadioKing" and binding.action == "SF")
        assert(binding.launchFlight == "SD DOWN" and binding.returnFlight == "SD UP")
        for switch, shortcut in ipairs({ { "missions", "missions" }, { "backpack", "garage" }, { "map", "map" } }) do
            local button, screen = shortcut[1], shortcut[2]
            frame(nil, nil, nil, nil, button)
            assert(app.screen == screen and app.raw[button.."Held"] and app.raw.puzzleSwitches[switch] == 1)
            frame()
            assert(app.screen == screen and not app.raw[button], "A held TX-15 switch repeated its press")
            frame(nil, nil, nil, nil, button)
            assert(app.screen == "play" and app.raw[button.."Close"] and app.raw.puzzleSwitches[switch] == -1)
        end
        for tickIndex = 1, 25 do
            frame(nil, nil, nil, nil, "action")
            if tickIndex < 19 then assert(app.screen == "play", "SF paused before its hold interval") end
            assert(not app.raw.action, "Holding SF acted while pausing")
        end
        assert(app.screen == "pause", "Holding SF did not pause")
        frame()
        assert(app.screen == "pause" and not app.raw.action, "Releasing held SF acted in the pause menu")
        tap("action")
        assert(app.screen == "play")
        frame(nil, nil, nil, nil, "disconnect")
        assert(app.raw.device == "keyboard" and not app.raw.radioModel and not app.raw.puzzleSwitches
            and app.controls.action == "E")
        frame()
        assert(app.raw.device == "usb" and app.raw.radioModel == "tx15" and app.controls.action == "SF"
            and not app.raw.switchLaunch and not app.raw.action and not app.raw.map)
        print("PASS virtual RadioKing TX-15 switched menus, SF tap and hold, puzzle endpoints, and keyboard fallback")
    end
    local originX, originY = player.x, player.y
    for _ = 1, 8 do ground(0.05, -0.04, false) end
    assert(player.x == originX and player.y == originY, "Stick drift moved the pilot within the dead zone")
    goToward(2549, 962, not radio)
    assert(player.x > 2545 and not g.mounted and g:primaryAction() == "bike", "Analog walking missed the mount point")
    tap("action")
    assert(g.mounted and g.vehicleCard and g.vehicleCard.id == "ebike", "The action did not summon the e-bike")
    tap("action")
    assert(g.bikeTrialRemaining, "The first ride did not start after dismissing its card")
    goToward(2606, 921, false)
    assert(g.state.bikeLesson == 1 and g.mounted, "Analog riding did not finish the first-ride lesson")
    tap("action")
    assert(not g.mounted, "The primary action did not dismount at the curb")
    if g.venueCard then tap("action") end
    goToward(map.garageDeck[1], map.garageDeck[2], false)
    assert(g:interaction() == "expansion", "The launch-pad approach missed Spider")
    tap("action")
    assert(g.dialogue, "The controller did not open Spider's normal briefing")
    for _ = 1, 12 do
        if not g.dialogue then break end
        tap("action")
    end
    assert(not g.dialogue and g.state.expAccepted & job.bit ~= 0)
    tap("flight")
    local drone, run = g.drone, g.expansion.run
    assert(drone.active and drone.manualCamera and run and run.job == job and app:controlMode() == "drone")

    local artwork = radio and "controls_radioking" or "controls_xbox"
    local bitmap, artworkDrawn = app.p.bitmap, false
    local text, brandDrawn, modelDrawn = app.p.text, false, false
    app.p.bitmap = function(name, ...)
        local drawn = bitmap(name, ...)
        if name == artwork and drawn then artworkDrawn = true end
        return drawn
    end
    if radio then
        app.p.text = function(x, y, value, ...)
            brandDrawn = brandDrawn or value == "RadioKing"
            modelDrawn = modelDrawn or string.find(value, "TX-15", 1, true) ~= nil
            return text(x, y, value, ...)
        end
    end
    local startX, startY = drone.x, drone.y
    frame(0.65, 0.22)
    app.p.bitmap, app.p.text = bitmap, text
    assert(drone.x == startX and drone.y == startY, "Analog motion continued behind the control guide")
    assert(artworkDrawn, "The flight guide did not draw " .. artwork)
    if radio then assert(brandDrawn and modelDrawn, "The control guide did not show the RadioKing TX-15 name") end
    snapshot("flight-controls")
    tap("action")
    assert(not app:controlMode())

    -- Send signed analog reports through the host, including the physical
    -- dead zone on each axis, so the game sees the intended flight command.
    local function stick(amount)
        local dead = app.inputSettings.dead
        if amount == 0 then return 0 end
        return (amount < 0 and -dead or dead)+amount*(1-dead)
    end
    for _ = 1, 160 do
        if run.finished then break end
        local gate = run.gates[run.gate]
        local dx, dy = gate[1]+gate[8]*43-drone.x, gate[2]+gate[9]*43-drone.y
        local divisor = math.max(48, math.sqrt(dx*dx+dy*dy))
        local yaw = (math.atan(gate[9], gate[8])-drone.yaw+math.pi)%(2*math.pi)-math.pi
        frame(stick(dx/divisor), stick(dy/divisor), nil, stick(clamp(yaw*2.2, -1, 1)))
        assert(drone.active and not run.gapRetry, run.objective.text)
    end
    assert(run.finished and not g.clip:publishable(), "The analog route did not complete the three-mark short take")
    snapshot("roof-take")
    tap("flight")
    assert(drone.returning, "The dedicated flight control did not start the return")
    for _ = 1, 400 do
        if not drone.active then break end
        frame()
    end
    assert(not drone.active and g:resultPending() and g.reward.data.published and g.state.expDone & job.bit ~= 0)
    coroutine.yield(function()
        assert(Save.new(app.p, map, app.saveIndex).state.expDone & job.bit ~= 0, "The landed result did not persist")
    end)
    tap("action")
    assert(not g:resultPending(), "The controller could not dismiss the result")
    print("PASS Windows " .. device .. " analog walking, first e-bike ride, rooftop course, and saved landing result")

    -- Continue from a separate checkpoint where Mara has already briefed the driver.
    local buggy = import("data.rc").byPlace.rcCar
    coroutine.yield(function()
        local checkpoint = Save.defaults(map)
        checkpoint.story, checkpoint.whoop, checkpoint.rcBrief = 5, 1, buggy.bit
        checkpoint.x, checkpoint.y = table.unpack(map.rcCar)
        app.bootState = checkpoint
        app:start(false)
    end)
    g = app.g
    frame()
    if g.venueCard then tap("action") end
    tap("action", 1)
    local rc = assert(g.rc.run, "The basher did not start through the normal action")
    if g.vehicleCard then tap("action", 1) end
    if app:controlMode() then tap("action", 1) end
    local car = rc.vehicle
    for _ = 1, 12 do frame(0, 0, 1) end
    assert(not rc.throttleReady and car.speed == 0, "An elevated throttle moved the buggy before it armed")
    frame()
    assert(rc.throttleReady and car.braking and car.speed == 0, "Idle throttle did not arm the buggy")
    local throttle = radio and -0.20 or stick(0.40)
    for _ = 1, 18 do frame(0, 0, throttle) end
    assert(math.abs(car.throttle-0.40) < 0.01 and car.speed > 0, "Fractional throttle did not reach the buggy")
    for _ = 1, 14 do frame() end
    assert(car.braking and car.speed == 0, "Returning to idle did not brake the buggy")
    if not radio then
        frame(0, 0, -1)
        assert(car.braking and car.speed == 0, "Negative Xbox throttle should not reverse")
    end
    for _ = 1, 170 do
        if rc.gate == 2 then break end
        local gate = rc.layout.gates[1]
        local heading = math.atan(gate[2]+gate[9]*16-car.y, gate[1]+gate[8]*16-car.x)
        local turn = (heading-car.yaw+math.pi)%(2*math.pi)-math.pi
        frame(stick(clamp(turn*2.8, -1, 1)), 0, radio and 0.32 or stick(0.66))
    end
    assert(rc.gate == 2 and rc.clean, "Fractional steering and throttle did not reach the first basher checkpoint")
    print("PASS Windows " .. device .. " buggy throttle interlock, fractional power, brake and steering")
    playCabinets(device, frame, tap)
end

function prepare_analog_playthrough(device)
    local state = import("engine.save").defaults(app.map)
    state.story, state.whoop, state.mallWins, state.foodPaid, state.devTalk = 5, 1, 1, 1, 1
    state.borrowedGear = import("data.rc").borrowedComplete
    state.x, state.y = 2508, 962
    state.introduced, state.sidewalkStop = 2147483647, 1
    app.preferences.values.density, app.preferences.values.sound, app.preferences.values.music = 0, 0, 0
    app.bootState = state
    app:start(false)
    analogRoute = coroutine.create(function() playAnalogRoute(device) end)
end

function next_analog_frame()
    while true do
        local ok, x, y, z, yaw, button = coroutine.resume(analogRoute)
        assert(ok, x)
        if coroutine.status(analogRoute) == "dead" then return 0 end
        -- Windows host callbacks use the main Lua stack.
        if type(x) == "function" then x()
        else
            replay.analog(x, y, z, yaw, button)
            return 1
        end
    end
end
