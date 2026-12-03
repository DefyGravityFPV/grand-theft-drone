local colors = require("config").colors
local HUD = require("ui.hud")
local FAA = require("engine.faa_art")
local Input = require("engine.input")
local Math = require("engine.mathx")
local rules = require("data.part107")
local examiner = require("data.airspace").people.elliot
local questions = rules.questions
local Exam = {}
Exam.__index = Exam

local choices = { "A", "B", "C", "D" }
local switches = { "SA", "SB", "SC", "SD" }
local shell, panel, rule = 0x0b1523, 0x15263b, 0x3a5570
local gold, paper, muted = 0xe8c88d, 0xffedda, 0xb5cce1

local function drawQuestions(seed)
    local random = Math.random(seed)
    local pool, exam = {}, {}
    for index = 1, #questions do pool[index] = index end
    for index = 1, rules.length do
        local last = #questions-index+1
        local pick = random(last)
        local question = questions[pool[pick]]
        pool[pick] = pool[last]
        local order = { 1, 2, 3, 4 }
        for row = #order, 2, -1 do
            local swap = random(row)
            order[row], order[swap] = order[swap], order[row]
        end
        local answers, correct = {}, nil
        for row, choice in ipairs(order) do
            answers[row] = question.answers[choice]
            if choice == question.correct then correct = row end
        end
        exam[index] = { prompt = question.prompt, reason = question.reason, answers = answers, correct = correct }
    end
    return exam
end

function Exam.new(raw, seed, committed)
    local self = setmetatable({ questions = drawQuestions(seed), index = 1, score = 0, selected = 1, answers = 0,
        positions = Input.puzzlePositions(raw) }, Exam)
    -- Restore the last feedback screen, so leaving never loses a submitted choice.
    for index = 1, rules.length-1 do
        local choice = (committed >> ((index-1)*3)) & 7
        if choice < 1 or choice > #choices then break end
        self.index = index
        self:answer(choice)
    end
    return self
end

function Exam:select(nav)
    self.selected = (self.selected-1+nav)%#choices+1
end

function Exam:answer(choice)
    self.answered = choice
    self.answers = self.answers | (choice << ((self.index-1)*3))
    local right = choice == self.questions[self.index].correct
    if right then self.score = self.score+1 end
    return right, self.index == rules.length
end

function Exam:advance()
    if self.index == rules.length then self.result = true
    else self.index, self.answered, self.selected = self.index+1, nil, 1 end
end

local function questionLayout(p, question)
    local prompt = p.tr(question.prompt)
    local lines = HUD.lineCount(p, prompt, 430, "normal")
    local y, rows = 72+lines*16, {}
    for i, answer in ipairs(question.answers) do
        local label = p.tr(answer)
        local height = math.max(25, HUD.lineCount(p, label, 342, "small")*12+8)
        rows[i] = { y = y, height = height, label = label }
        y = y+height+3
    end
    return prompt, lines, rows, y
end

function Exam:tap(p, x, y)
    if x < 20 or x >= 460 then return end
    local _, _, rows = questionLayout(p, self.questions[self.index])
    for i, row in ipairs(rows) do
        if y >= row.y and y < row.y+row.height then return i end
    end
end

local function instruction(p, y, text, color)
    HUD.wrap(p, 24, y, text, 432, 13, color, "small", 2)
end

function Exam:passed()
    return self.result and self.score >= rules.pass
end

local function terminalFrame(p)
    p.fill(0, 0, 480, 320, shell)
    p.fill(12, 10, 456, 302, rule)
    p.fill(13, 11, 454, 300, panel)
    p.fill(13, 11, 454, 31, 0x233a54)
    p.tri(252, 11, 466, 11, 466, 41, 0x2e4661)
    p.fill(13, 41, 454, 1, gold)
    p.fill(13, 278, 454, 33, 0x111e2e)
    FAA.seal(p, 35, 26, 0.8)
    local title = p.tr("FAA / PART 107")
    p.text(57, 15, title, paper, "heading")
    local nameLeft = 427-p.measure(examiner.name, "small")
    if nameLeft >= 67+p.measure(title, "heading") then
        p.text(nameLeft, 20, examiner.name, muted, "small")
    end
    p.fill(433, 13, 26, 26, gold)
    p.fill(434, 14, 24, 24, examiner.color)
    p.bitmap("p_" .. examiner.portrait .. "0", 435, 15, 34)
end

local function progressMarks(p, availableLeft, availableRight, index)
    local width = rules.length*13-3
    local left = math.floor((availableLeft+availableRight-width)/2)
    if left < availableLeft+8 then return end
    for step = 1, rules.length do
        local color = step == index and gold or step < index and 0x78c6bc or rule
        p.fill(left+(step-1)*13, 51, 10, 4, color)
    end
end

local function retest(p, controls, score)
    local tr = p.tr
    p.fill(20, 66, 440, 137, 0x182a41)
    p.fill(20, 66, 440, 39, 0x402c3d)
    p.fill(20, 66, 4, 137, 0xd27b85)
    p.fill(24, 104, 436, 1, 0x7e495a)
    p.text(34, 76, tr("RETEST REQUIRED"), 0xffb9be, "heading")
    p.text(34, 113, string.format(tr("%d/%d correct"), score, rules.length), paper, "heading")
    instruction(p, 146, tr("Four correct answers are required."), muted)
    for step = 1, rules.length do
        p.fill(34+(step-1)*28, 181, 24, 4, step <= score and 0xd27b85 or rule)
    end
    local notice = string.format(tr("Return here after %d seconds of play to retake the test."), rules.retrySeconds)
    instruction(p, 220, notice, paper)
    instruction(p, 284, HUD.actionPrompt(controls.action, tr("CONTINUE")), gold)
end

local function certificate(p, controls, score, artwork)
    local tr = p.tr
    p.fill(0, 0, 480, 320, 0x111f36)
    if not p.bitmap(artwork or "faa_certificate", 0, 0, 100) then
        p.fill(48, 41, 151, 208, 0xd1a45f)
        p.fill(53, 46, 141, 198, 0xf5e5ca)
        p.fill(61, 54, 125, 182, 0xacc4d6)
        p.fill(64, 57, 119, 176, 0xf5e5ca)
        p.tri(94, 135, 124, 105, 154, 135, 0xd1a45f)
        p.tri(94, 135, 124, 165, 154, 135, 0xd1a45f)
        p.text(102, 127, "FAA", 0x172b44, "heading")
    end
    p.shade(258, 48, 207, 216, 0x081728, 86)
    p.fill(258, 48, 207, 2, 0xdfc487)
    p.text(271, 61, "FAA / PART 107", 0x9cb7de, "small")
    local y = 87
    local lines = HUD.wrap(p, 271, y, tr("CERTIFICATE ISSUED"), 182, 26, 0xf6d590, "heading", 3)
    y = y+lines*26+10
    p.text(271, y, string.format(tr("%d/%d correct"), score, rules.length), colors.paper, "normal")
    HUD.wrap(p, 271, y+26, tr("Paid filming jobs are open."), 182, 15, 0xc5d8eb, "small", 4)
    p.fill(0, 274, 480, 46, 0x0a1627)
    instruction(p, 290, HUD.actionPrompt(controls.action, tr("CONTINUE")), colors.paper)
end

function Exam:draw(p, controls, artwork)
    if self:passed() then return certificate(p, controls, self.score, artwork) end
    local tr = p.tr
    terminalFrame(p)
    if self.result then return retest(p, controls, self.score) end
    local questionNumber = string.format(tr("QUESTION %d / %d"), self.index, rules.length)
    local passMark = string.format(tr("%d%% TO PASS"), math.floor(rules.pass*100/rules.length))
    local passLeft = 456-p.measure(passMark, "small")
    p.text(24, 48, questionNumber, muted, "small")
    p.text(passLeft, 48, passMark, gold, "small")
    progressMarks(p, 24+p.measure(questionNumber, "small"), passLeft, self.index)
    p.fill(22, 62, 436, 1, rule)
    local question = self.questions[self.index]
    local prompt, count, rows, foot = questionLayout(p, question)
    HUD.wrap(p, 24, 68, prompt, 430, 16, paper, "normal", count)
    local correct = question.correct
    for i, row in ipairs(rows) do
        local marked = self.answered == i or not self.answered and self.selected == i
        local state = self.answered and (i == correct and 0x94ddcb or marked and 0xff9ea6)
        local accent = state or (marked and gold or rule)
        p.fill(20, row.y, 440, row.height, (state or marked) and 0x2c445e or 0x1b3048)
        p.fill(20, row.y, 3, row.height, accent)
        p.fill(30, row.y+4, 51, 17, shell)
        p.text(36, row.y+7, choices[i] .. (self.positions and " " .. switches[i] or ""), (state or marked) and accent or muted, "tiny")
        HUD.wrap(p, 92, row.y+5, row.label, 342, 12, paper, "small", math.huge)
    end
    if self.answered then
        local right = self.answered == correct
        local label = tr(right and "CORRECT" or "INCORRECT")
        local tint = right and 0x94ddcb or 0xffa4ad
        local y = math.max(246, foot+2)
        local offset = p.measure(label, "small")+14
        p.text(24, y, label, tint, "small")
        HUD.wrap(p, 24+offset, y, tr(question.reason), 432-offset, 13, paper, "small", 2)
        instruction(p, 284, HUD.actionPrompt(controls.action, tr("CONTINUE")), gold)
    else
        local hint = self.positions and tr("Flip SA-SD to answer. The middle is ignored.")
            or controls.menuMove and HUD.actionPrompt(tr(controls.menuMove), tr("Select an answer"))
            or tr("Right stick or wheel selects an answer.")
        instruction(p, math.max(246, foot+2), hint, muted)
        local back = HUD.actionPrompt(controls.hold or "Esc", tr("Back"))
        instruction(p, 284, HUD.actionPrompt(controls.action, tr("ANSWER")) .. "    " .. back, gold)
    end
end

return Exam
