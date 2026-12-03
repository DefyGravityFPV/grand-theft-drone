-- Follow an authored route with real controls, yielding or steering around traffic.
return function(game, tolerance, update, stepLimit, route)
    route = assert(route or game.route)
    for i = 2, #route do
        local point = route[i]
        local dodge, retry, side = 0, 0, 1
        local acrossX, acrossY, alongX, alongY
        local distance
        for step = 1, stepLimit or 960 do
            local player = game.player
            local dx, dy = point.x-player.x, point.y-player.y
            distance = math.sqrt(dx*dx+dy*dy)
            if distance < tolerance then break end
            local lastContact = math.max(game.streetContactAt or -math.huge, game.pedContactAt or -math.huge)
            if dodge == 0 and step >= retry and game.elapsed-lastContact < 0.12 then
                alongX, alongY = dx/distance, dy/distance
                acrossX, acrossY = alongY*side, -alongX*side
                local x, y
                if game.mounted then x, y = game:moveBike(player.x, player.y, acrossX*32, acrossY*32)
                else x, y = game.space:move(player.x, player.y, acrossX*32, acrossY*32, 0, 6) end
                if (x-player.x)^2+(y-player.y)^2 < 14^2 then
                    acrossX, acrossY = -acrossX, -acrossY
                end
                dodge, retry, side = 22, step+30, -side
            end
            local scale = math.max(26, distance)
            local x, y = dx/scale, dy/scale
            if game.mounted then
                -- Correct sideways drift even when the next street turn is far away.
                x = math.max(-1, math.min(1, dx/26))
                y = math.max(-1, math.min(1, dy/26))
            end
            if dodge > 11 then x, y = acrossX, acrossY
            elseif dodge > 0 then x, y = alongX, alongY end
            dodge = math.max(0, dodge-1)
            update({ x = x, y = y, z = 0, yaw = 0 })
        end
        assert(distance < tolerance, ("City route could not reach %.1f, %.1f from %.1f, %.1f")
            :format(point.x, point.y, game.player.x, game.player.y))
    end
end
