local cfg = require("config")
local HUD = require("ui.hud")
local Input = require("engine.input")
local mathx = require("engine.mathx")
local bench = require("data.bench")
local boards = bench.boards
local Solder = {}
Solder.__index = Solder

local colors = cfg.colors
local speed = 190
local aimLevels = {
    { radius = 16, pull = 45 },
    { radius = 12, pull = 72 },
    { radius = 10, pull = 98 },
    { radius = 8, pull = 113 },
    { radius = 8, pull = 125 },
}
local sideLabels = { "Left end", "Right end" }
local padColumns = { 130, 346 }
local receiverMarks = { "RK 2.4 GHz", "JS 900 MHz", "RK 900 MHz", "JS 2.4 GHz" }
local controllerMarks = { "iF F7", "BTF F4", "iF F4", "BTF F7" }

local function layoutPads(random, x, names, uart, hideGround)
    local labels, pads = {}, {}
    for _, name in ipairs(names) do
        if not hideGround or name ~= "GND" and name ~= "5V" then
            labels[#labels+1] = string.format(name, uart)
        end
    end
    for i = #labels, 2, -1 do
        local j = random(i)
        labels[i], labels[j] = labels[j], labels[i]
    end
    if hideGround then
        if random(2) == 1 then
            table.insert(labels, 1, "5V")
            table.insert(labels, 1, "GND")
        else
            labels[#labels+1] = "5V"
            labels[#labels+1] = "GND"
        end
    end
    for i, label in ipairs(labels) do
        pads[i] = { x, 115+math.floor((i-1)*110/(#labels-1)+0.5), label,
            hidden = hideGround and label == "GND" }
    end
    return pads
end

function Solder.new(random, count, layoutRandom)
    count = count or 0
    layoutRandom = layoutRandom or random
    local order = boards[count%#boards+1]
    local uart, partSide = layoutRandom(6), layoutRandom(2)
    local wires = {}
    for i, wire in ipairs(order.wires) do
        wires[i] = { part = wire.part, fc = string.format(wire.fc, uart), tint = wire.tint,
            color = wire.color, sleeve = wire.sleeve, printed = wire.printed,
            repairPrint = order.repairSleeves or wire.repairPrint }
    end
    local board = setmetatable({ wires = wires }, { __index = order })
    local pads, marks = {}, {}
    for side = 1, 2 do
        local isPart = side == partSide
        pads[side] = layoutPads(layoutRandom, padColumns[side], isPart and board.partPads or board.fcPads, uart, board.hideGround)
        marks[side] = isPart and (board.silk or receiverMarks[layoutRandom(#receiverMarks)])
            or controllerMarks[layoutRandom(#controllerMarks)]
    end
    local heading = random(360)*math.pi/180
    local aim = aimLevels[math.min(count+1, #aimLevels)]
    local pull = aim.pull
    return setmetatable({ random = random, board = board, partSide = partSide, pads = pads, marks = marks,
        maskSwapped = layoutRandom(2) == 1,
        radius = aim.radius,
        x = 239, y = 170, dx = math.cos(heading)*pull, dy = math.sin(heading)*pull,
        heading = heading, pull = pull, turn = 0, turnGoal = 0, shift = 0,
        joints = { {}, {} }, faults = { {}, {} }, joint = 1, misses = 0 }, Solder)
end

function Solder:linedUp()
    local selected, boardSide, closest
    local limit = self.radius^2
    -- Only desoldering restricts the iron to a particular board.
    for side = self.side or 1, self.side or 2 do
        for i, pad in ipairs(self.pads[side]) do
            local distance = mathx.distance2(self.x, self.y, pad[1], pad[2])
            if distance <= limit and (not closest or distance < closest) then
                selected, boardSide, closest = i, side, distance
            end
        end
    end
    return selected, boardSide
end

function Solder:advance()
    self.removing, self.side = false, nil
    -- Free every failed joint before rewiring. Two crossed wires can occupy
    -- each other's intended pads, so repairing only the first would deadlock.
    for i = 1, #self.board.wires do
        for side = 1, 2 do
            if self.faults[side][i] then
                self.joint, self.side, self.removing = i, side, true
                return
            end
        end
    end
    for i = 1, #self.board.wires do
        if not self.joints[1][i] or not self.joints[2][i] then
            self.joint = i
            return
        end
    end
    self.joint = #self.board.wires+1
end

local function terminal(self, side, wire)
    return side == self.partSide and wire.part or wire.fc
end

local function isPower(label)
    return label == "5V" or label == "GND" or label == "VBAT" or label == "VCC"
end

function Solder:test()
    local wires, circuits = self.board.wires, { {}, {} }
    for index, wire in ipairs(wires) do
        for side = 1, 2 do circuits[side][terminal(self, side, wire)] = index end
    end
    local wrongColors, connected = {}, {}
    local failed, powerFault = false, false
    for i, wire in ipairs(wires) do
        local a, b = self.pads[1][self.joints[1][i]], self.pads[2][self.joints[2][i]]
        local left, right = a and circuits[1][a[3]], b and circuits[2][b[3]]
        -- Continuity follows the two pads. The color only determines which role the shop expects.
        if not left or left ~= right or connected[left] then
            failed = true
            powerFault = powerFault or isPower(wire.sleeve) or a and isPower(a[3]) or b and isPower(b[3])
        else
            connected[left] = true
        end
        self.faults[1][i], self.faults[2][i] = a and left ~= i or nil, b and right ~= i or nil
        if left ~= i or right ~= i then
            wrongColors[#wrongColors+1] = { index = i }
        end
    end
    if #wrongColors == 0 then return true, "benchClear" end
    local outcome = bench.colorReview.pass
    if failed then
        self.misses = self.misses+1
        if not self.failedTest then
            outcome = "JB: A lesson in that mistake, there is. Back to the bad joint, you go."
            self.failedTest = true
        else
            outcome = powerFault and "JB: The smoke stopper earned its pay." or self.board.signalFault
        end
    end
    self.colorReview = { page = 1, problems = wrongColors, passed = not failed, outcome = outcome }
    return false, failed and "benchFault" or "progress", true
end

function Solder:update(raw, dt)
    local yaw = math.abs(raw.yaw or 0)
    if yaw < 0.25 then self.ironTriggerReady = true end
    local trigger = self.ironTriggerReady and yaw >= 0.74
    if trigger then self.ironTriggerReady = false end
    local action = trigger or raw.action or raw.tapY and raw.tapY >= 292
    local review = self.colorReview
    if review then
        if not action then return end
        review.page = review.page+1
        if review.page > #review.problems+2 then
            self.colorReview = nil
            self:advance()
            self.notice = "Center the tip on the marked joint."
        end
        return false, "select"
    end
    if action then
        if self.joint > #self.board.wires then return self:test() end
        local selected, side = self:linedUp()
        if self.removing then
            local joints = self.joints[self.side]
            if not selected or selected ~= joints[self.joint] then
                self.notice = "Center the tip on the marked joint."
                return false, "select"
            end
            joints[self.joint], self.faults[self.side][self.joint] = nil, nil
            self:advance()
            self.notice = self.removing and "Remove the next marked joint." or "Joint removed. Reconnect the wire."
            return false, "solderJoint"
        end
        if not selected then
            self.misses = self.misses+1
            self.notice = "Cold joint. Try that pad again."
            return false, "select", true
        end
        local joints = self.joints[side]
        if joints[self.joint] then
            self.notice = "Joint set."
            return false, "select"
        end
        for _, used in pairs(joints) do
            if used == selected then
                self.misses = self.misses+1
                self.notice = "JB: One wire per pad. This isn't a group project."
                return false, "select", true
            end
        end
        local wire = self.board.wires[self.joint]
        local wrongPad = self.pads[side][selected][3] ~= terminal(self, side, wire)
        joints[self.joint] = selected
        self:advance()
        self.notice = self.joint > #self.board.wires and "Wires attached. Test through JB's smoke stopper."
            or "Joint set."
        return false, "solderJoint", wrongPad
    end
    if self.joint > #self.board.wires then return end
    dt = mathx.clamp(dt or 0, 0, 0.08)
    self.shift = self.shift-dt
    if self.shift <= 0 then
        self.turnGoal = (self.random(101)-51)/80
        self.shift = 1.45+self.random(126)/100
    end
    self.turn = mathx.approach(self.turn, self.turnGoal, dt*0.62)
    self.heading = self.heading+self.turn*dt
    self.dx, self.dy = math.cos(self.heading)*self.pull, math.sin(self.heading)*self.pull
    local x, y = mathx.axes(Input.axis(raw.x, 0, 0.13), Input.axis(raw.y, 0, 0.13))
    self.x = mathx.clamp(self.x+(x*speed+self.dx)*dt, 25, 455)
    self.y = mathx.clamp(self.y+(y*speed+self.dy)*dt, 96, 235)
end

local function chip(p, x, y, w, h)
    for pin = 3, w-2, 7 do
        p.fill(x+pin, y-4, 3, 5, 0xb0a284)
        p.fill(x+pin, y+h, 3, 5, 0xb0a284)
    end
    p.fill(x, y, w, h, 0x273343)
    p.fill(x+3, y+2, w-6, 2, 0x5f6973)
end

local function shaft(p, x, y, ux, uy, first, last, near, far, tint)
    if last <= first then return end
    local a, b, c, d = x+ux*first, y+uy*first, x+ux*last, y+uy*last
    local ax, ay, bx, by = a-uy*near, b+ux*near, a+uy*near, b-ux*near
    local cx, cy, dx, dy = c-uy*far, d+ux*far, c+uy*far, d-ux*far
    p.tri(ax, ay, bx, by, cx, cy, tint)
    p.tri(bx, by, cx, cy, dx, dy, tint)
end

local function drawIron(p, x, y, side)
    local uy = (166-y)*0.003
    local ux = math.sqrt(1-uy*uy)*(side == 1 and 1 or -1)
    local reach = math.min(350, (side == 1 and 470-x or x-10)/math.abs(ux))
    -- Draw the iron in the work area beneath the contacts and live cursor.
    shaft(p, x, y, ux, uy, 0, math.min(31, reach), 0, 5, 0xc9d0ca)
    shaft(p, x, y, ux, uy, 29, math.min(91, reach), 5, 8, 0x687d87)
    shaft(p, x, y, ux, uy, 89, math.min(111, reach), 8, 14, 0x66a8aa)
    shaft(p, x, y, ux, uy, 109, math.min(294, reach), 14, 19, 0x1a3843)
    shaft(p, x, y, ux, uy, 292, math.min(335, reach), 19, 11, 0x22333b)
    shaft(p, x, y, ux, uy, 334, reach, 4, 4, 0x394451)
    shaft(p, x, y, ux, uy, 112, math.min(281, reach), 4, 6, 0x37616b)
    for groove = 119, 158, 13 do
        shaft(p, x, y, ux, uy, groove, math.min(groove+4, reach), 14, 15, 0x457d80)
    end
end

local function wireLine(p, x, y, u, v, tint)
    local across = y == v
    local offsetX, offsetY = across and 0 or 1, across and 1 or 0
    p.line(x+offsetX, y+offsetY, u+offsetX, v+offsetY, 0x9aacb7)
    p.line(x, y, u, v, tint)
    p.line(x-offsetX, y-offsetY, u-offsetX, v-offsetY, tint)
end

local function drawWire(p, i, lane, a, b, tint)
    local left, right = a and 156+i*9 or 202, b and 320-i*9 or 276
    if a then
        wireLine(p, a[1], a[2], left, a[2], tint)
        wireLine(p, left, a[2], left, lane, tint)
    else
        p.fill(left-10, lane-1, 10, 3, 0xe7ae72)
    end
    if b then
        wireLine(p, b[1], b[2], right, b[2], tint)
        wireLine(p, right, b[2], right, lane, tint)
    else
        p.fill(right, lane-1, 10, 3, 0xe7ae72)
    end
    wireLine(p, left, lane, right, lane, tint)
end

local function drawContact(p, pad, radius, side, connected, fault, aiming)
    local x, y = pad[1], pad[2]
    local edge = aiming and colors.mint or fault and colors.red or 0x916548
    p.fill(x-radius, y-radius+2, radius*2+1, radius*2-3, colors.black)
    p.fill(x-radius+2, y-radius, radius*2-3, radius*2+1, colors.black)
    p.fill(x-radius+2, y-radius+2, radius*2-3, radius*2-3, edge)
    p.fill(x-4, y-4, 9, 9, connected and 0xd2dddc or 0x775c52)
    p.fill(x-2, y-3, 5, 2, connected and colors.paper or edge)
    if pad.hidden then return end
    local name = pad[3]
    local width = p.measure(name, "tiny")
    local left = side == 1 and x-radius-7-width or x+radius+8
    p.fill(left-3, y-7, width+6, 14, 0x1c2e31)
    p.text(left, y-6, name, colors.paper, "tiny")
end

function Solder:draw(p, controls)
    local tr, board = p.tr, self.board
    local wire = board.wires[self.joint]
    local repairSide = self.removing and self.side
    local selected = repairSide and self:linedUp()
    local review = self.colorReview
    local problem = review and review.problems[review.page-1]
    local reviewWire = problem and board.wires[problem.index]
    p.fill(0, 0, 480, 320, colors.ink)
    HUD.box(p, 11, 10, 458, 40, board.tint)
    HUD.wrap(p, 24, 16, tr("Bench Queue"), 300, 21, colors.paper, "heading", 1)
    local progress = wire and string.format(tr("WIRE %d/%d"), self.joint, #board.wires) or tr("TEST BOARD")
    p.text(454-p.measure(progress, "tiny"), 29, progress, colors.gold, "tiny")

    p.fill(11, 54, 458, 28, 0x293342)
    if wire then
        p.fill(23, 62, 31, 12, 0x9aacb7)
        p.fill(25, 64, 27, 8, wire.tint)
        local prompt = self.removing and "Desolder the %s wire" or "Solder the %s wire"
        local instruction = string.format(tr(prompt), tr(wire.color))
        local width = repairSide and 267 or 390
        local size = p.measure(instruction, "normal") <= width and "normal" or "tiny"
        HUD.wrap(p, 62, 61, instruction, width, 11, colors.paper, size, 2)
        if repairSide then
            p.fill(335, 56, 132, 24, 0x345460)
            HUD.wrap(p, 345, 61, tr(sideLabels[repairSide]), 113, 11, colors.mint, "small", 2)
        end
    elseif review then
        local status = review.passed and "CONTINUITY PASS" or "CONTINUITY FAIL"
        p.text(24, 60, tr(status), review.passed and colors.mint or colors.red, "small")
        if reviewWire then
            p.fill(414, 62, 31, 12, 0x9aacb7)
            p.fill(416, 64, 27, 8, reviewWire.tint)
        end
    else
        HUD.wrap(p, 24, 60, tr("Wires attached. Test through JB's smoke stopper."), 430,
            12, colors.paper, "small", 2)
    end

    p.fill(11, 87, 458, 157, 0x35404c)
    local leftBoard, rightBoard = 0x2b424d, 0x2e5449
    if self.maskSwapped then leftBoard, rightBoard = rightBoard, leftBoard end
    p.fill(15, 88, 128, 153, leftBoard)
    p.fill(332, 88, 134, 153, rightBoard)
    p.fill(15, 88, 128, 2, repairSide == 1 and colors.mint or 0x58747c)
    p.fill(332, 88, 134, 2, repairSide == 2 and colors.mint or 0x58747c)
    chip(p, 36, 155, 41, 28)
    chip(p, 399, 151, 52, 33)
    if wire then drawIron(p, self.x, self.y, repairSide or (self.x <= 239 and 1 or 2)) end

    local spacing = math.floor(100/(#board.wires-1))
    for i, cord in ipairs(board.wires) do
        local lane = 112+(i-1)*spacing
        local a, b = self.pads[1][self.joints[1][i]], self.pads[2][self.joints[2][i]]
        if a or b or i == self.joint then drawWire(p, i, lane, a, b, cord.tint) end
        if i == self.joint and (cord.printed or repairSide and cord.repairPrint) then
            local width = p.measure(cord.sleeve, "tiny")
            p.fill(239-width/2-4, lane-7, width+8, 14, colors.black)
            p.text(239-width/2, lane-6, cord.sleeve, colors.paper, "tiny")
        end
    end
    for side, pads in ipairs(self.pads) do
        local badPad = repairSide == side and self.joints[side][self.joint]
        if problem and self.faults[side][problem.index] then badPad = self.joints[side][problem.index] end
        for i, pad in ipairs(pads) do
            local connected = false
            for _, used in pairs(self.joints[side]) do
                if used == i then connected = true; break end
            end
            drawContact(p, pad, self.radius, side, connected, i == badPad, i == badPad and i == selected)
        end
    end
    p.fill(17, 90, 107, 14, leftBoard)
    p.fill(369, 90, 95, 14, rightBoard)
    p.text(22, 91, self.marks[1], board.tint, "tiny")
    p.text(458-p.measure(self.marks[2], "tiny"), 91, self.marks[2], board.tint, "tiny")
    if wire then
        local aiming = selected and selected == self.joints[repairSide][self.joint]
        p.fill(self.x-3, self.y-3, 7, 7, colors.black)
        p.fill(self.x-2, self.y-2, 5, 5, aiming and colors.mint or colors.paper)
    end

    local cancel = HUD.actionPrompt(controls.back or (p.native and "RTN" or "Esc"), tr("Cancel order"))
    local cancelX = 455-p.measure(cancel, "tiny")
    local action
    if review then
        local copy = bench.colorReview
        local line = reviewWire and copy.advice[reviewWire.sleeve] or review.page == 1 and review.outcome
            or review.passed and copy.passRepair or copy.failRepair
        local page = review.page .. "/" .. (#review.problems+2)
        HUD.box(p, 11, 247, 458, 64, review.passed and colors.mint or colors.red)
        p.text(24, 252, reviewWire and "Chuggy-FPV" or "JB", colors.paper, "small")
        p.text(455-p.measure(page, "tiny"), 254, page, colors.mint, "tiny")
        HUD.wrap(p, 24, 269, (string.gsub(tr(line), "^JB: ", "")), 432, 12, colors.paper, "small", 2)
        action = "CONTINUE"
    else
        local notice = wire and (self.notice or "Center the tip on a pad.")
        if notice then HUD.wrap(p, 24, 252, tr(notice), 432, 13, colors.paper, "small", 2) end
        local hint = p.native and "Right stick moves the iron. Flick left yaw to place or lift a joint."
            or "WASD / right stick moves the iron. Left yaw can also apply the iron."
        HUD.wrap(p, 24, 281, tr(hint), 432, 12, colors.muted, "tiny", 1)
        action = self.removing and "Desolder" or wire and "Solder" or "Test board"
    end
    local apply = p.native and tr("Left yaw") or controls.action
    HUD.wrap(p, 24, 298, HUD.actionPrompt(apply, tr(action)),
        cancelX-32, 13, colors.gold, "small", 1)
    p.text(cancelX, 299, cancel, colors.muted, "tiny")
end

return Solder
