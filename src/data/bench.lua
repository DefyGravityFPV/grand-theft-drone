local Bench = {}
Bench.colorReview = {
    pass = "Every circuit checks out. I'd ship it.",
    passRepair = "Fine, Chuggy. Whatever. Redo the marked ends.",
    failRepair = "Fix the marked ends. Then test it again.",
    advice = {
        ["5V"] = "Red means power. The next tech will trust that color before plugging in a battery.",
        GND = "Black is ground. Guess wrong on a repair and you can short the power rail.",
        TX = "We use yellow for FC transmit. A tech tracing it should know where it starts.",
        RX = "We use white for FC receive. Swap colors and the next tech may swap the pads too.",
        SDA = "This shop uses blue for compass data so the next person can meter the line quickly.",
        SCL = "Green marks the compass clock here. If we mix them up, the wiring diagram lies.",
        M1 = "The wires are all white. The M1 sleeve tells us which motor we're about to spin.",
        M2 = "There's no universal motor color. Read M2 before someone powers the wrong motor.",
        M3 = "Trace sleeve M3 before testing it. You can't tell white signal leads apart by color.",
        M4 = "M4 is the label on this wire. The next tech shouldn't have to guess which corner fires.",
        TLM = "The ESC sends telemetry. The flight controller listens.",
    },
}

local function uart(rx, tx)
    return {
        { color = "red", tint = 0xf27778, part = "5V", fc = "5V", sleeve = "5V" },
        { color = "black", tint = 0x11131a, part = "GND", fc = "GND", sleeve = "GND" },
        { color = "yellow", tint = 0xffd45f, part = rx, fc = "TX%d", sleeve = "TX" },
        { color = "white", tint = 0xfaffff, part = tx, fc = "RX%d", sleeve = "RX" },
    }
end

local compass = uart("RXD", "TXD")
compass[5] = { color = "blue", tint = 0xa6c9f7, part = "SDA", fc = "SDA", sleeve = "SDA", repairPrint = true }
compass[6] = { color = "green", tint = 0x92ddc1, part = "SCL", fc = "SCL", sleeve = "SCL", repairPrint = true }

Bench.boards = {
    { name = "Receiver", tint = 0x83cfe1, repairSleeves = true, partPads = { "GND", "5V", "RX", "TX" },
      fcPads = { "RX%d", "GND", "TX%d", "5V" }, wires = uart("RX", "TX"),
      signalFault = "JB: Two people talking and nobody listening.",
      success = "JB: Smoke stopper's still dark. That's the best light show in the shop." },
    { name = "GPS Only", silk = "M10 PPS", tint = 0xeda8cf, hideGround = true,
      partPads = { "RXD", "GND", "5V", "TXD", "PPS" },
      fcPads = { "5V", "TX%d", "GND", "RX%d", "EN" }, wires = uart("RXD", "TXD"),
      signalFault = "JB: The GPS found six satellites. The flight controller heard none.",
      success = "JB: It knows where it is. That's a first for this shop." },
    { name = "4-in-1 ESC", silk = "4 IN 1 ESC", tint = 0xefbd7b, partPads = { "M2", "M4", "GND", "M1", "VBAT", "M3", "TLM" },
      fcPads = { "M3", "M1", "GND", "M4", "VCC", "M2", "RX5" }, repairSleeves = true,
      wires = { { color = "white", tint = 0xfaffff, part = "M1", fc = "M1", sleeve = "M1", printed = true },
          { color = "white", tint = 0xfaffff, part = "M2", fc = "M2", sleeve = "M2", printed = true },
          { color = "white", tint = 0xfaffff, part = "M3", fc = "M3", sleeve = "M3", printed = true },
          { color = "white", tint = 0xfaffff, part = "M4", fc = "M4", sleeve = "M4", printed = true },
          { color = "white", tint = 0xfaffff, part = "TLM", fc = "RX5", sleeve = "TLM", printed = true },
          { color = "black", tint = 0x11131a, part = "GND", fc = "GND", sleeve = "GND" } },
      signalFault = "JB: The motors answered in the wrong order.",
      success = "JB: Four motors, four correct addresses. Let's keep it that way." },
    { name = "GPS + Compass", silk = "M10 + MAG", tint = 0x80d9c4, hideGround = true,
      partPads = { "RXD", "GND", "5V", "TXD", "SDA", "SCL", "PPS" },
      fcPads = { "5V", "TX%d", "GND", "RX%d", "SDA", "SCL", "EN" }, wires = compass,
      signalFault = "JB: Our compass thinks the bench is north.",
      success = "JB: It knows where it is and which way it's facing." },
}

Bench.chargeTraining = {
    { rate = 10, hint = "At 1C, divide mAh by 1000 to get amps.",
      packs = { { 450, 2 }, { 3000, 4 }, { 850, 3 } } },
    { rate = 10, packs = { { 550, 2 }, { 1300, 4 }, { 2200, 4 } } },
    { rate = 10, packs = { { 875, 3 }, { 1675, 4 }, { 3825, 6 } } },
}

-- Rates are tenths of C. Each mAh range fits the dial at its requested rate.
local chargeRates = { 15, 20, 10, 15, 20 }
local chargeRanges = {
    [10] = { { 900, 1450, 3 }, { 1900, 3000, 4 }, { 4025, 5000, 6 } },
    [15] = { { 750, 1250, 3 }, { 1450, 2025, 4 }, { 2825, 3325, 6 } },
    [20] = { { 575, 900, 2 }, { 1100, 1475, 4 }, { 2050, 2500, 6 } },
}

function Bench.chargeOrder(count, random)
    if Bench.chargeTraining[count+1] then return Bench.chargeTraining[count+1] end
    local rate = chargeRates[(count-#Bench.chargeTraining)%#chargeRates+1]
    local packs = {}
    for i, range in ipairs(chargeRanges[rate]) do
        local first, last, cells = range[1], range[2], range[3]
        local capacity = first+25*(random((last-first)//25+1)-1)
        packs[i] = { capacity, cells }
    end
    return { rate = rate, packs = packs }
end

return Bench
