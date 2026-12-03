local mathx = require("engine.mathx")
local HUD = require("ui.hud")
local Input = require("engine.input")
local cfg = require("config")
local colors = cfg.colors
local clamp = mathx.clamp
local Terminal = {}
Terminal.__index = Terminal

local switchLabels = { "SA", "SB", "SC", "SD" }
local stickLabels = { "LEFT", "UP", "RIGHT", "DOWN" }
local pads = { 0xe87991, 0xf0c46a, 0x75c7a7, 0x80a9eb }
local firstLength, roundCount = 5, 3
local pauseBefore, beat = 0.55, 0.74

function Terminal.new(random, raw)
    local sequence, positions = {}, Input.puzzlePositions(raw)
    for i = 1, firstLength+roundCount-1 do sequence[i] = random(4) end
    return setmetatable({ useSwitches = positions ~= nil, positions = positions, sequence = sequence,
        phase = "watch", age = 0, round = 1, entered = 0, x = 96, y = 211, vx = 0, vy = 0,
        ringX = 330, ringY = 135, trim = 0, held = 0 }, Terminal)
end

function Terminal:length()
    return firstLength+self.round-1
end

function Terminal:symbol(raw)
    local edge = self.useSwitches and Input.puzzleEdge(raw, self.positions) or nil
    local x, y = raw.x or 0, raw.y or 0
    local extent = math.max(math.abs(x), math.abs(y))
    if extent < 0.30 then self.stickReady = true end
    if not self.stickReady or extent < 0.63 then return edge end
    self.stickReady = false
    if edge ~= nil then return edge end
    if math.abs(x) > math.abs(y) then return x < 0 and 1 or 3 end
    return y < 0 and 2 or 4
end

local function steer(value)
    return math.abs(value) < 0.1 and 0 or clamp(value, -1, 1)
end

function Terminal:align(raw, dt)
    local drag = math.max(0, 1-dt*2.7)
    self.vx = (self.vx+steer(raw.x or 0)*360*dt)*drag
    self.vy = (self.vy+steer(raw.y or 0)*360*dt)*drag
    self.x = clamp(self.x+self.vx*dt, 51, 429)
    self.y = clamp(self.y+self.vy*dt, 99, 240)
    self.trim = clamp(self.trim+steer(raw.yaw or 0)*105*dt, -115, 72)
    self.ringX = 330+self.trim+math.sin(self.age*1.1)*19
    self.ringY = 144+math.sin(self.age*0.94)*24
    local close = mathx.distance2(self.x, self.y, self.ringX, self.ringY) <= 13^2
    local steady = self.vx*self.vx+self.vy*self.vy < 65^2
    self.held = close and steady and self.held+dt or 0
    return self.held >= 0.8
end

function Terminal:update(raw, dt)
    dt = clamp(dt or 0, 0, 0.08)
    self.age = self.age+dt
    if self.phase == "align" then return self:align(raw, dt) end
    local symbol, length = self:symbol(raw), self:length()
    if self.phase == "watch" then
        if self.age >= pauseBefore+length*beat then self.phase, self.age = "echo", 0 end
    elseif self.phase == "retry" then
        if self.age >= 0.9 then self.phase, self.age = "watch", 0 end
    elseif symbol and symbol ~= 0 then
        if symbol ~= self.sequence[self.entered+1] then
            self.phase, self.age, self.entered = "retry", 0, 0
            return false, "impact"
        end
        self.entered = self.entered+1
        if self.entered == length then
            if self.round == roundCount then self.phase = "align"
            else self.round, self.phase = self.round+1, "watch" end
            self.age, self.entered = 0, 0
        end
        return false, "gate"
    end
end

local function centered(p, y, text, color, font)
    if p.measure(text, font) <= 444 then
        p.text(math.floor((480-p.measure(text, font))/2), y, text, color, font)
    else
        HUD.wrap(p, 18, y, text, 444, 13, color, font)
    end
end

local function disc(p, x, y, radius, color)
    for row = -radius, radius, 2 do
        local half = math.sqrt(radius*radius-row*row)
        p.fill(x-half, y+row, 2*half+1, 2, color)
    end
end

local function safePanel(p, color)
    p.fill(0, 0, 480, 320, 0x101924)
    p.fill(8, 8, 464, 304, 0x4d697e)
    p.fill(9, 9, 462, 301, 0x22394b)
    p.fill(12, 12, 456, 293, 0x304858)
    p.fill(19, 17, 442, 281, 0x121f2b)
    p.line(19, 53, 461, 53, 0x547a91)
    p.fill(26, 49, 428, 4, color)
    for _, x in ipairs({ 14, 465 }) do
        for _, y in ipairs({ 14, 90, 230, 306 }) do
            p.fill(x-2, y-2, 5, 5, 0x94a5ae)
            p.line(x-1, y+1, x+2, y-2, 0x253d4e)
        end
    end
    for x = 33, 57, 6 do p.fill(x, 26, 3, 11, 0x638c9d) end
    for x = 421, 445, 6 do p.fill(x, 26, 3, 11, 0x638c9d) end
end

function Terminal:draw(p)
    local tr = p.tr
    safePanel(p, self.phase == "retry" and colors.red or 0x6ad5cc)
    centered(p, 20, tr("ARCHIVE TERMINAL"), colors.paper, "heading")
    if self.phase == "align" then
        centered(p, 61, tr("Hold the ball inside the ring"), colors.mint, "normal")
        HUD.box(p, 38, 88, 404, 165, 0x6697ac)
        p.fill(43, 92, 394, 156, 0x102f40)
        for x = 64, 425, 32 do p.fill(x, 96, 1, 149, 0x305667) end
        for y = 115, 244, 25 do p.fill(46, y, 387, 1, 0x305667) end
        local rx, ry = self.ringX, self.ringY
        p.line(rx-27, ry, rx+27, ry, 0x70a29e)
        p.line(rx, ry-27, rx, ry+27, 0x70a29e)
        disc(p, self.ringX, self.ringY, 20, self.held > 0 and colors.mint or colors.gold)
        disc(p, self.ringX, self.ringY, 17, 0x163849)
        disc(p, self.x+1, self.y+1, 7, 0x14202d)
        disc(p, self.x, self.y, 6, 0x84cce4)
        p.fill(self.x-2, self.y-3, 4, 3, colors.paper)
        p.fill(40, 261, 400, 4, 0x355161)
        p.fill(40, 261, 400*self.held/0.8, 4, colors.mint)
        local hint = p.native and "Right stick moves ball. Left yaw moves ring."
            or "Right stick / WASD moves ball. Left yaw / Q-Z moves ring."
        centered(p, 273, tr(hint), colors.paper, "small")
    else
        local label = self.phase == "watch" and "Watch the sequence"
            or self.phase == "retry" and "Signal rejected. Watch again." or "Repeat the sequence"
        centered(p, 67, tr(label), self.phase == "retry" and colors.red or colors.mint, "normal")
        local offset = self.age-pauseBefore
        local pulse = self.phase == "watch" and offset >= 0 and offset%beat < 0.48
            and self.sequence[math.floor(offset/beat)+1]
        local labels = self.useSwitches and switchLabels or stickLabels
        for i, tint in ipairs(pads) do
            local x = 41+(i-1)*101
            local lit = pulse == i
            p.fill(x, 120, 94, 70, 0x4e6372)
            p.fill(x+2, 122, 90, 66, 0x0b1823)
            p.fill(x+5, 125, 84, 59, lit and tint or 0x263f50)
            p.fill(x+5, 125, 84, 4, tint)
            p.fill(x+7, 175, 80, 4, lit and colors.paper or 0x1a2c3b)
            local caption = tr(labels[i])
            p.text(x+(94-p.measure(caption, "normal"))/2, 145, caption,
                lit and colors.ink or tint, "normal")
            if self.useSwitches then
                local alternate = tr(stickLabels[i])
                p.text(x+(94-p.measure(alternate, "tiny"))/2, 166, alternate,
                    pulse == i and colors.ink or colors.muted, "tiny")
            end
        end
        centered(p, 205, string.format(tr("Round %d / %d"), self.round, roundCount), colors.paper, "small")
        local length = self:length()
        for i = 1, length do
            local x = 240+(i-(length+1)/2)*22-7
            p.fill(x, 232, 14, 8, 0x52788b)
            p.fill(x+1, 233, 12, 6, i <= self.entered and colors.mint or 0x102a3b)
        end
        local hint = self.useSwitches and "Flip to either end. The middle is ignored."
            or p.native and "Use the right stick. Center it between inputs."
            or "Use WASD or the right stick. Center between inputs."
        centered(p, 273, tr(hint), colors.paper, "small")
    end
    centered(p, 296, tr(p.native and "Back" or "ESC  Back"), colors.muted, "tiny")
end

return Terminal
