local HUD = require("ui.hud")
local FAA = require("engine.faa_art")
local Alert = { asset = "faa_intercept" }

local ink, navy = 0x081323, 0x12233a
local amber, light, blue = 0xffa269, 0xfff1e5, 0x7298c6
local statuses = {
    "Enabling WiFi Access Point", "Connecting to FAA ...", "Uploading incident report to FAA",
    "Upload done - disabling access point", "Wiping local logs", "FAA incident report uploaded successfully",
}

function Alert.stage(elapsed)
    local step = math.floor(math.max(0, elapsed)/2)
    return math.min(#statuses, step+1), step >= #statuses
end

function Alert.status(p, step)
    local done = step == #statuses
    local indicator = done and 0x8de1be or amber
    p.fill(0, 274, 480, 46, ink)
    p.line(0, 274, 479, 274, 0x38526f)
    p.fill(24, 289, 4, 4, indicator)
    HUD.wrap(p, 37, 281, p.tr(statuses[step or 1]), 421, 13, light, "small", 2)
    for i = 1, #statuses do
        p.fill(24+(i-1)*13, 311, 9, 2, step and i <= step and indicator or 0x38526f)
    end
end

local function checkpoint(p)
    p.tri(161, 0, 480, 0, 480, 320, 0x142740)
    p.tri(480, 0, 294, 189, 480, 189, 0x254363)
    p.tri(480, 25, 337, 183, 480, 139, 0x304d6d)
    p.line(309, 182, 474, 16, 0x426587)
    p.fill(302, 168, 178, 9, 0x101b2b)
    for x = 306, 474, 20 do p.tri(x, 169, x+5, 176, x+11, 169, amber) end
    p.fill(323, 177, 4, 20, 0x2e4965)
    p.fill(464, 177, 4, 20, 0x2e4965)
    FAA.seal(p, 397, 97, 2)
end

local function narrative(p, tr, bottom)
    local notice = tr("IN-GAME ENFORCEMENT NOTICE")
    local heading = tr("FAA INTERCEPT")
    local alert = tr("Flight device tampering detected.")
    local threat = tr("The FAA has been notified. Remain where you are. Prepare for arrest and imprisonment.")
    local width, titleSize, titleStep, textSize, textStep = 263, "heading", 25, "normal", 16
    local noticeRows, titleRows, alertRows, threatRows
    local function measure()
        noticeRows = HUD.lineCount(p, notice, width, "tiny")
        titleRows = HUD.lineCount(p, heading, width, titleSize)
        alertRows = HUD.lineCount(p, alert, width, textSize)
        threatRows = HUD.lineCount(p, threat, width, textSize)
        return 53+12*noticeRows+titleStep*titleRows+textStep*(alertRows+threatRows)
    end
    local height = measure()
    if height > bottom then
        titleSize, titleStep, textSize, textStep = "normal", 17, "small", 13
        height = measure()
    end
    if height > bottom then
        width = 432
        height = measure()
    end

    p.shade(13, 15, width+21, math.min(bottom, height)-15, ink, 89)
    p.fill(15, 20, 2, math.min(bottom, height)-26, amber)
    HUD.wrap(p, 24, 22, notice, width, 12, amber, "tiny", noticeRows)
    local y = 31+12*noticeRows
    HUD.wrap(p, 24, y, heading, width, titleStep, light, titleSize, titleRows)
    y = y+titleStep*titleRows+12
    p.fill(24, y-6, 29, 2, amber)
    HUD.wrap(p, 24, y, alert, width, textStep, amber, textSize, alertRows)
    HUD.wrap(p, 24, y+textStep*alertRows+6, threat, width, textStep, light, textSize, threatRows)
end

function Alert.render(p, backup, artwork, step)
    local tr = p.tr
    p.fill(0, 0, 480, 320, ink)
    if artwork == nil and not p.prepareArt then artwork = Alert.asset end
    if not artwork or not p.bitmap(artwork, 0, 0, 100, p.prepareArt ~= nil) then checkpoint(p) end
    p.fill(0, 0, 480, 4, amber)

    local recovery = tr(backup and "A verified backup is available." or "Save verification failed.")
    local recoveryRows = HUD.lineCount(p, recovery, 428, "normal")
    local recoveryY = 268-(12+16*recoveryRows)
    narrative(p, tr, recoveryY-7)
    p.fill(18, recoveryY, 444, 268-recoveryY, navy)
    p.fill(18, recoveryY, 2, 268-recoveryY, blue)
    HUD.wrap(p, 25, recoveryY+6, recovery, 428, 16, light, "normal", recoveryRows)
    Alert.status(p, step or 1)
end

return Alert
