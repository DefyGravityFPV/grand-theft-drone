local SdBudget = {}
SdBudget.__index = SdBudget

function SdBudget.new(settings)
    settings = settings or {}
    local bytesPerMs = (settings.bytesPerSecond or 128*1024)/1000
    local latencyMs = settings.latencyMs or 4
    local refillLatencyMs = settings.refillLatencyMs or latencyMs
    local bufferBytes = settings.bufferBytes or 2048
    local refillBytes = settings.refillBytes or 512
    local pcmBytesPerMs = settings.pcmBytesPerMs or 32 -- 16 kHz mono, signed 16-bit PCM.
    assert(bytesPerMs > 0 and latencyMs >= 0 and refillLatencyMs >= 0 and bufferBytes > 0
        and refillBytes > 0 and pcmBytesPerMs > 0)
    return setmetatable({
        bytesPerMs = bytesPerMs, latencyMs = latencyMs, bufferBytes = bufferBytes, pcmBytesPerMs = pcmBytesPerMs,
        -- Amortize one SD transaction per firmware refill. Store at most one buffer's worth.
        refillBytesPerMs = refillBytes/(refillLatencyMs+refillBytes/bytesPerMs),
        nowMs = 0, busyUntilMs = 0, remainingPcmBytes = 0, bufferedBytes = 0,
        underrunBytes = 0, audioOverlapMs = 0, gameOperations = 0, gameBytes = 0, gameBusyMs = 0,
    }, SdBudget)
end

local function consume(model, elapsed, canRefill)
    local demand = math.min(elapsed*model.pcmBytesPerMs, model.remainingPcmBytes)
    if demand <= 0 then return end
    local playbackMs = demand/model.pcmBytesPerMs
    local supplied = canRefill and playbackMs*model.refillBytesPerMs or 0
    if not canRefill then model.audioOverlapMs = model.audioOverlapMs+playbackMs end
    local available = model.bufferedBytes+supplied-demand
    -- Missing samples are recorded as missed deadlines to keep both runs on one timeline.
    model.underrunBytes = model.underrunBytes+math.max(0, -available)
    model.remainingPcmBytes = model.remainingPcmBytes-demand
    model.bufferedBytes = math.max(0, math.min(available, model.bufferBytes, model.remainingPcmBytes))
end

function SdBudget:advance(nowMs)
    assert(nowMs >= self.nowMs, "The SD model needs monotonic time")
    local busyMs = math.max(0, math.min(nowMs, self.busyUntilMs)-self.nowMs)
    consume(self, busyMs, false)
    consume(self, nowMs-self.nowMs-busyMs, true)
    self.nowMs = nowMs
end

function SdBudget:startAudio(nowMs, pcmBytes)
    self:advance(nowMs)
    assert(pcmBytes > 0 and self.remainingPcmBytes == 0)
    -- Give playback a primed buffer. Competing art can still exhaust it between refills.
    self.remainingPcmBytes = pcmBytes
    self.bufferedBytes = math.min(pcmBytes, self.bufferBytes)
end

function SdBudget:gameIO(nowMs, fileBytes, occupiedMs)
    self:advance(nowMs)
    local busyMs = occupiedMs or self.latencyMs+fileBytes/self.bytesPerMs
    assert(fileBytes >= 0 and busyMs >= 0)
    self.busyUntilMs = math.max(nowMs, self.busyUntilMs)+busyMs
    self.gameOperations = self.gameOperations+1
    self.gameBytes = self.gameBytes+fileBytes
    self.gameBusyMs = self.gameBusyMs+busyMs
end

function SdBudget.selfCheck()
    local function replay(firstArtReadMs)
        local model = SdBudget.new()
        model:startAudio(0, 128000)
        for band = 0, 19 do
            -- Two 480×16 storage reads admitted per 40 ms game callback.
            model:gameIO(firstArtReadMs+(band//2)*40, 480*16*2+54)
        end
        model:advance(8000)
        return model
    end
    local competing, isolated = replay(40), replay(4200)
    assert(competing.gameBytes == isolated.gameBytes and competing.gameOperations == isolated.gameOperations)
    assert(competing.underrunBytes > 0 and competing.audioOverlapMs > 0,
        "The finite PCM buffer must underrun when title art occupies the SD bus")
    assert(isolated.underrunBytes == 0 and isolated.audioOverlapMs == 0,
        "The same art loads after PCM deadlines without starving audio")
    return competing, isolated
end

return SdBudget
