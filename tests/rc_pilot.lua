-- Follow the same RC checkpoints and controls used by the player.
local function heading(x, y, vehicle)
    local angle = math.atan(y-vehicle.y, x-vehicle.x)
    return (angle-vehicle.yaw+math.pi)%(2*math.pi)-math.pi
end

local function drive(r, run, power)
    local crawler = run.job.kind == "rcCrawler"
    for _ = 1, 5700 do
        if run.finished then return end
        assert(r.g.rc.run == run, "Car returned before the last checkpoint")
        local gate, vehicle = run.gates[run.gate], run.vehicle
        local turn = heading(gate[1]+gate[8]*16, gate[2]+gate[9]*16, vehicle)
        local throttle = crawler and power or r.clamp(power-math.abs(turn)*0.43, 0.27, power)
        r:tick({ x = r.clamp(turn*2.8, -1, 1), y = 0, z = 0, yaw = 0,
            throttlePosition = run.throttleReady and throttle or 0 })
    end
    error(run.job.title .. " missed a checkpoint")
end

return { drive = drive, heading = heading }
