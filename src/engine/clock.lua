local cfg = require("config")
local Clock = {}
Clock.__index = Clock

function Clock.new()
    return setmetatable({ debt = 0, dropped = 0 }, Clock)
end

function Clock:advance(elapsed, game, input)
    self.debt = self.debt + math.max(0, math.min(elapsed, 0.25))
    local steps = 0
    while self.debt >= cfg.step and steps < cfg.maxSteps do
        game:update(cfg.step, input)
        self.debt = self.debt - cfg.step
        steps = steps + 1
    end
    if self.debt >= cfg.step then
        local overflow = math.floor(self.debt / cfg.step)
        self.dropped = self.dropped + overflow
        self.debt = self.debt - overflow * cfg.step
    end
    return steps
end

return Clock
