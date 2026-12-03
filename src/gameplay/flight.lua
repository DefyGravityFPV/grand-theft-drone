local mathx = require("engine.mathx")
local bonus = require("gameplay.loadout").bonus
local approach, clamp = mathx.approach, mathx.clamp
local fullTurn, gimbalLimit = 2*math.pi, math.rad(8)
local Flight = { linkCaution = 0.40, linkCritical = 0.16 }
Flight.__index = Flight

function Flight.new()
    return setmetatable({ active = false, returning = false, battery = 1, z = 0 }, Flight)
end

function Flight:launch(player, spec, state, assistHeight)
    self.x, self.y, self.z = player.x, player.y, 10
    self.lastX, self.lastY = nil, nil
    self.vx, self.vy, self.vz, self.yaw, self.yawRate = 0, 0, 0, -math.pi/2, 0
    self.bodyYaw = spec.cameraOnly and self.yaw or nil
    self.speed = spec.speed + state.speed*bonus(spec, "speed")
    self.range = spec.range + state.range*bonus(spec, "range")
    self.endurance = spec.battery + state.battery*bonus(spec, "battery")
    self.spec, self.signal = spec, 1
    self.assistHeight = assistHeight
    self.manualCamera = false
    self.returning, self.active = false, true
    self.fastReturn, self.returnHeight = nil, nil
    self.linkWarned = false
    self.warning, self.hitCooldown, self.wear, self.returnReserve = 0, 0, state.wear, 0.11
end

function Flight:update(dt, input, player, space, bus, clip)
    local map = space.map
    local limit = map.ceiling or 128
    local dx, dy = player.x-self.x, player.y-self.y
    local dist = math.sqrt(dx*dx + dy*dy)
    self.signal = clamp(1 - dist / self.range, 0, 1)
    local throttle = self.assistHeight and 0 or input.z
    local effort = self.returning and math.max(math.abs(self.vx), math.abs(self.vy))/self.speed
        or math.max(math.abs(input.x), math.abs(input.y))
    local vertical = self.returning and math.abs(self.vz)/self.spec.climb or math.abs(throttle)
    self.battery = math.max(0, self.battery-dt*(0.70+0.36*effort+0.14*vertical)/self.endurance)

    -- Keep enough charge to clear the local obstacles, fly home and descend.
    local recovery = limit-5
    local climb = dist >= 13 and math.max(0, recovery-8-self.z)/(self.spec.climb*0.72) or 0
    local descent = math.max(0, (dist >= 13 and recovery or self.z)-4)/(self.spec.climb*0.65)
    local returnTime = climb+descent+1.22*dist/self.speed+0.7
    self.returnReserve = math.max(0.11, (returnTime*1.2+0.4)/self.endurance)
    local warning = self.battery <= self.returnReserve and 2
        or (self.battery <= math.max(0.24, self.returnReserve+0.09) and 1 or 0)
    if warning > self.warning then
        self.warning = warning
        bus:emit("battery", warning)
    end
    if not self.returning then
        if warning == 2 then
            self.returning = true
        elseif self.signal <= 0.07 then
            self.returning = true
            bus:emit("flightLink", true)
        elseif self.signal <= Flight.linkCaution and not self.linkWarned then
            self.linkWarned = true
            bus:emit("flightLink", false)
        end
    end
    -- Older EdgeTX builds round fractional values in mixed numeric equality.
    if self.battery <= 0 then
        self.active = false
        bus:emit("crash", "Battery exhausted")
        return
    end
    if clip and not self.returning then clip.duration = clip.duration+dt end

    local x, y, z = input.x, input.y, throttle
    if self.returning then
        if self.fastReturn and dist >= 13 then
            if not self.returnHeight then
                -- Reserve room for the motion already in progress when the pilot presses Return.
                local speed = math.max(math.abs(self.vx), math.abs(self.vy))
                local braking = math.min(self.spec.accel, self.spec.brake)
                local padding = 5+speed^2/(2*braking)+speed*dt
                local obstacle = space:flightClearance(self.x, self.y, player.x, player.y, padding)
                self.returnHeight = math.min(recovery, obstacle+14)
            end
            recovery = self.returnHeight
        end
        local goal = dist < 13 and 1 or recovery
        z = clamp((goal-self.z)*0.11, -1, 1)
        local speed = (self.z >= recovery-8 or dist < 13) and math.min(1, dist/37) or 0
        x, y = dx/math.max(1, dist)*speed, dy/math.max(1, dist)*speed
        if dist < 12 and self.z < 4 then
            self.active = false
            bus:emit("land")
            return
        end
    elseif self.assistHeight then
        z = clamp((self.assistHeight-self.z)*0.12, -1, 1)
    elseif map.gates then
        -- The practice room gives the left gimbal more room for small adjustments.
        z = z*0.67
    end
    local steerCamera = not self.returning and (self.manualCamera or not self.assistHeight)
    self.yawRate = steerCamera and (input.yaw or 0)*(self.spec.yawSpeed or 2.9) or 0
    self.yaw = (self.yaw + self.yawRate*dt) % fullTurn
    if self.bodyYaw then
        local offset = (self.yaw-self.bodyYaw+math.pi)%fullTurn-math.pi
        -- A little camera movement fits on the gimbal. Bigger pans turn the whole aircraft.
        self.bodyYaw = (self.bodyYaw+offset-clamp(offset, -gimbalLimit, gimbalLimit))%fullTurn
    end
    local accel = x*x + y*y > 0 and self.spec.accel or self.spec.brake
    self.vx = approach(self.vx, x*self.speed, accel*dt)
    self.vy = approach(self.vy, y*self.speed, accel*dt)
    self.vz = approach(self.vz, z*self.spec.climb, 226*dt)
    local floor = space:floor(self.x, self.y, 5)
    self.z = clamp(self.z + self.vz*dt, math.max(4, floor+2), limit)
    -- Land only next to the pilot or through automated return. Rooftops still
    -- arrest descent and permit the player to fly away.
    if self.returning and dist < 12 and self.z <= 4 then
        self.active = false
        bus:emit("land")
        return
    end
    if (self.z <= math.max(4, floor+2) and self.vz < 0) or (self.z >= limit and self.vz > 0) then
        self.vz = 0
    end

    local nx, ny, hitX, hitY = space:move(self.x, self.y, self.vx*dt, self.vy*dt, self.z-2, 5)
    local impact = (hitX and math.abs(self.vx) or 0) + (hitY and math.abs(self.vy) or 0)
    self.lastX, self.lastY = self.x, self.y
    self.x, self.y = nx, ny
    if hitX then self.vx = 0 end
    if hitY then self.vy = 0 end
    self.hitCooldown = math.max(0, self.hitCooldown-dt)
    if impact > 43 and self.hitCooldown <= 0 then
        self.wear = self.wear + (impact > 108 and 26 or 13)
        self.hitCooldown = 0.65
        bus:emit("impact", self.wear)
        if self.wear >= 100 then
            self.active = false
            bus:emit("crash", "Whoop recovered")
        end
    end
end

return Flight
