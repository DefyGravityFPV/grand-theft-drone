local Benchmarks = {}

Benchmarks.scenes = {
    { name = "Empty world", empty = true },
    { name = "Dense Downtown", x = 515, y = 890 },
    { name = "Tall buildings", x = 1332, y = 641 },
    { name = "Moving traffic", x = 1277, y = 975 },
    { name = "Busy sidewalk", x = 858, y = 920 },
    { name = "Drone flight", x = 668, y = 896, drone = true },
    { name = "JB's shop", x = 267, y = 191, inside = true },
    { name = "Downtown at night", x = 1077, y = 927, night = true },
    { name = "Livestream overlay", x = 450, y = 837, live = true },
}

function Benchmarks.setup(scene, g)
    if scene.drone then
        g.drone:launch(g.player, g:spec(), g.state, 65)
        g.drone.z = 65
    end
    if scene.live then g:live("CHAT! This is scientifically a benchmark.") end
end

return Benchmarks
