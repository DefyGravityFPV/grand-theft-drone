local colors = require("config").colors
local HUD = require("ui.hud")
local mathx = require("engine.mathx")
local bench = require("data.bench")
local Charger = {}
Charger.__index = Charger

local total = 3
local maxCurrent = 50
local brands = {
    { name = "Fire Bomb", label = "FIRE BOMB", frame = 0xc46572, wrapper = 0x423141, stripe = 0xd57779, ink = 0xffae8c },
    { name = "Spicy Pillow", label = "SPICY PILLOW", frame = 0x9277b3, wrapper = 0x4b3c60, stripe = 0x9c80bf, ink = 0xead8f0 },
}

function Charger.new(count, random)
    count = count or 0
    local order = bench.chargeOrder(count, random or mathx.random(count+1947))
    return setmetatable({ order = order, position = 1, dial = 1, misses = 0, brandOffset = count%#brands }, Charger)
end

function Charger:pack()
    return self.order.packs[self.position]
end

function Charger:rateLabel()
    local rate = self.order.rate
    return rate == 10 and "1C" or string.format("%d.%dC", rate//10, rate%10)
end

function Charger:target()
    -- Convert the order's tenths of C into tenths of an amp, always rounding down.
    return self:pack()[1]*self.order.rate//1000
end

function Charger:adjust(step)
    if self.result ~= "set" and step ~= 0 then
        self.dial = mathx.clamp(self.dial+step, 1, maxCurrent)
    end
end

function Charger:confirm()
    if self.result == "set" then
        if self.position == total then return true, "benchClear" end
        self.position, self.dial, self.result = self.position+1, 1, nil
        return false, "select"
    end
    local target = self:target()
    if self.dial == target then
        self.result = "set"
        return false, "chargeSet"
    end
    self.misses = self.misses+1
    self.result = self.dial < target and "low" or "high"
    return false, "benchFault", true
end

function Charger:tap(x, y)
    if y >= 292 then return self:confirm() end
    if y >= 165 and y < 193 and x >= 238 and x < 451 then self:adjust(x < 344 and -1 or 1) end
end

local function amps(tenths)
    return string.format("%d.%d A", tenths//10, tenths%10)
end

local function requestedAmps(capacity, rate)
    local exact = capacity*rate
    local fraction = string.gsub(string.format("%04d", exact%10000), "0+$", "")
    return tostring(exact//10000) .. (fraction ~= "" and "." .. fraction or "")
end

function Charger:draw(p, controls)
    local tr, pack = p.tr, self:pack()
    local brand = brands[(self.brandOffset+self.position-1)%#brands+1]
    local rate = self:rateLabel()
    local tint = self.result == "high" and colors.red or self.result == "set" and colors.mint or 0xffbe78
    p.fill(0, 0, 480, 320, colors.ink)
    HUD.box(p, 11, 10, 458, 43, tint)
    p.text(24, 16, tr("Charge Queue"), colors.paper, "heading")
    local orderLabel = self.order.rate > 10 and string.format(tr("RUSH %s"), rate) or rate
    p.text(454-p.measure(orderLabel, "small"), 14, orderLabel, tint, "small")
    local label = string.format(tr("PACK %d/%d"), self.position, total)
    p.text(454-p.measure(label, "tiny"), 32, label, tint, "tiny")

    HUD.box(p, 24, 68, 203, 128, brand.frame)
    p.fill(32, 76, 183, 77, brand.wrapper)
    p.fill(33, 77, 181, 3, brand.stripe)
    p.fill(213, 94, 7, 4, 0xbc7e72)
    p.fill(213, 101, 7, 4, 0x7e808a)
    p.text(42, 84, brand.label, brand.ink, "normal")
    p.text(42, 110, string.format("%d mAh", pack[1]), colors.paper, "heading")
    p.text(42, 163, string.format("%dS LiPo", pack[2]), colors.muted, "small")

    HUD.box(p, 235, 68, 221, 128, 0x577b90)
    p.text(247, 77, "HOLA D6 PRO CHARGER", 0x92d4dc, "normal")
    p.fill(246, 101, 198, 53, 0x203b42)
    p.fill(248, 103, 194, 2, tint)
    p.text(257, 112, amps(self.dial), tint, "heading")
    p.fill(257, 141, 174, 5, 0x152a35)
    p.fill(257, 141, 174*self.dial/maxCurrent, 5, tint)
    for _, x in ipairs({ 244, 345 }) do
        p.fill(x, 166, 100, 22, 0x435462)
        p.text(x+47, 167, x == 244 and "-" or "+", colors.paper, "normal")
    end

    local instruction = string.format(tr("Set the charger to %s."), rate)
    local feedback = instruction
    if self.result == "high" then feedback = string.format(tr("Over the limit. %s is a label. Turn it down."), brand.name)
    elseif self.result == "low" then feedback = tr("JB: Too slow! The customer is already here.")
    elseif self.result == "set" then feedback = tr("Pack cleared for the pickup shelf.") end
    HUD.wrap(p, 24, 210, feedback, 432, 14, self.result and tint or colors.paper, "small", 2)
    local mathLine = self.order.hint and tr(self.order.hint)
    if self.result == "set" or self.result and self.order.hint then
        mathLine = string.format(tr("%s = %s A. Required setting: %s"),
            rate, requestedAmps(pack[1], self.order.rate), amps(self:target()))
    elseif self.result then
        mathLine = instruction
    end
    if mathLine then HUD.wrap(p, 24, 242, mathLine, 432, 13, colors.muted, "small", 2) end

    local hint = p.native and "Right stick L/R or wheel: 0.1 A. U/D: 1.0 A." or "Right stick / arrows L/R: 0.1 A. U/D: 1.0 A."
    HUD.wrap(p, 24, 270, tr(hint), 432, 12, colors.muted, "tiny", 2)
    p.line(24, 292, 456, 292, 0x435462)
    local action = self.result == "set" and (self.position == total and "Hand to JB" or "Next pack") or "Check setting"
    p.text(24, 297, HUD.actionPrompt(controls.action, tr(action)), tint, "small")
    local cancel = HUD.actionPrompt(controls.back or (p.native and "RTN" or "Esc"), tr("Cancel order"))
    p.text(456-p.measure(cancel, "small"), 297, cancel, colors.muted, "small")
end

return Charger
