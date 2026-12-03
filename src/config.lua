return {
    version = "0.17.95",
    -- Save slots use these indexes. The first five preserve the original bindings.
    radioSwitches = { "Auto", "SD", "SC", "SA", "SB", "SE", "SF", "SG", "SH", "SI", "SJ" },
    width = 480,
    height = 320,
    step = 1 / 30,
    maxSteps = 3,
    zoom = { foot = 1, bike = 0.86, drone = 0.93, indoor = 1.01, rcCar = 1.01, rcCrawler = 1.06, rcPlane = 0.85 },
    dayLength = 1440,
    startingCash = 50,
    colors = {
        ink = 0x111923, black = 0x080e15, panel = 0x182533, line = 0x344556,
        paper = 0xfff1d6, muted = 0xb8bec1, dim = 0x8495a0,
        orange = 0xff6a32, gold = 0xffc366, mint = 0x74e3c5,
        red = 0xf17075, blue = 0x8eb8eb, road = 0x424954,
        concrete = 0x666265, grass = 0x354b49, shadow = 0x202937,
    },
}
