local Duel = {}

function Duel.start(run)
    local origin = run.gates.origin
    run.rival = {
        kind = "duelDrone", x = origin[1]+20, y = origin[2]-14, z = 30,
        next = 1, score = 0,
    }
end

function Duel.update(run, dt)
    local rival = run.rival
    local gate = run.gates[rival.next]
    if not gate then return end
    local x, y = gate[1]-gate[9]*19, gate[2]+gate[8]*19
    local dx, dy = x-rival.x, y-rival.y
    local distance = math.sqrt(dx*dx+dy*dy)
    local travel = run.job.duel.pace*dt
    rival.z = (gate[6]+gate[7])/2
    if distance <= travel then
        rival.x, rival.y = x, y
        rival.score = math.floor(run.job.duel.score*rival.next/#run.gates)
        rival.next = rival.next+1
    else
        rival.x = rival.x+dx/distance*travel
        rival.y = rival.y+dy/distance*travel
    end
end

return Duel
