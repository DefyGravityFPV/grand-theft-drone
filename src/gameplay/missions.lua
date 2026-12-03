local definitions = require("data.missions")
local encounters = require("data.encounters")
local mall = require("data.mall")
local team, discussionRequirement = encounters.team, encounters.discussionRequirement
local expansion = require("data.expansion")
local licensing = require("data.part107")
local Course = require("gameplay.course")
local Progress = require("engine.content_progress")
local History = require("gameplay.mission_history")
local stepTime = require("config").step
local Missions = {}
Missions.__index = Missions
local expressTicks = math.floor(definitions.courier.bonusSeconds / stepTime)
local breakDuration = 300 -- Deciseconds of active play.
local breakTarget = definitions.recordsIndex
local activityNeeded = "Finish a side job or post a clean free-flight line."
local leadPending = "The next lead is coming. Check Missions for side jobs."

for _, job in ipairs(definitions.errands) do
    job.contact.title = job.title
    if job.clue then job.clue.title = job.title end
    for _, step in ipairs(job.steps) do step.title = job.title end
end

local contactBranches = {}

local function contactOf(objective)
    if not objective then return end
    return objective.roomContact or (objective.place == "megaMall" and "vega")
        or (objective.exam and licensing.desk.place) or objective.place
end

local function indexContact(role, index)
    if not role then return end
    local group = contactBranches[role] or {}
    if group[#group] == index then return end
    group[#group+1] = index
    contactBranches[role] = group
end

for index, branch in ipairs(definitions.branches) do
    if branch.job then
        indexContact(contactOf(branch.job.contact), index)
        for _, step in ipairs(branch.job.steps) do indexContact(contactOf(step), index) end
    else
        local spec = branch.expansion or branch.rc or branch
        indexContact(contactOf(spec), index)
    end
end

function Missions.new(state, bus, expansion, rc, airspace, mavix)
    local self = setmetatable({ state = state, bus = bus, expansion = expansion, rc = rc,
        airspace = airspace, mavix = mavix, tutorial = 1, unlockSeen = 0, unlockPending = 0 }, Missions)
    -- Stage 1 was the wait after the picnic group. Stage 2 is still saved as the wait after Part 107.
    if state.storyBreak == 1 then
        state.storyBreak, state.storyBreakActivity, state.storyBreakUntil = 0, 0, 0
        if self:nextMain() == definitions.mallTracks[1] then
            self:follow(definitions.parkIndex, definitions.mallTracks[1])
        end
    end
    self:checkUnlocks(false)
    return self
end

function Missions:unlockStatus(index)
    local job = definitions.branches[index].expansion
    -- Switching between owned aircraft does not make an event newly available.
    if job then
        local _, status = self.expansion:branch(job, true)
        return status
    end
    local _, status = self:branch(index)
    return status
end

function Missions:checkUnlocks(announce)
    for i, index in ipairs(definitions.unlockAnnouncements) do
        local flag = 1 << (i-1)
        if self.unlockSeen & flag == 0 then
            local status = self:unlockStatus(index)
            if status ~= "LOCKED" then
                self.unlockSeen = self.unlockSeen | flag
                if announce and status == "AVAILABLE" then self.unlockPending = self.unlockPending | flag end
            end
        end
    end
end

function Missions:nextUnlock()
    if self.unlockPending == 0 then return end
    for i, index in ipairs(definitions.unlockAnnouncements) do
        local flag = 1 << (i-1)
        if self.unlockPending & flag ~= 0 then
            self.unlockPending = self.unlockPending & ~flag
            local status = self:unlockStatus(index)
            if status == "AVAILABLE" then return definitions.branches[index].title end
        end
    end
end

local function storyBreakRequirement(state, index)
    if state.storyBreak ~= 2 or index ~= breakTarget then return end
    if state.storyBreakActivity == 0 then return activityNeeded end
    if state.playDeciseconds < state.storyBreakUntil then return leadPending end
end

function Missions:beginStoryBreak(previous)
    local state = self.state
    if previous ~= definitions.examIndex or state.partCert ~= 1 or state.recordsJob ~= 0
        or state.storyBreak ~= 0 then return false end
    state.storyBreak, state.storyBreakActivity = 2, 0
    state.storyBreakUntil = math.min(100000000, state.playDeciseconds+breakDuration)
    if state.track == previous or state.track == breakTarget then state.track = 0 end
    self.cachedLead = nil
    return true
end

function Missions:markStoryActivity()
    if self.state.storyBreak ~= 0 then self.state.storyBreakActivity = 1 end
end

function Missions:resumeStory(previous)
    return self.state.storyBreak == 2 and self:follow(previous or 0, breakTarget)
end

function Missions:objective(inside)
    local state = self.state
    if state.story == 4 and inside then return definitions.tutorial[self.tutorial] end
    if state.story >= 5 then
        local tracked, status, requirement = self:branch(state.track)
        if tracked then return tracked end
        if status == "LOCKED" and requirement then
            self.blocked = self.blocked or {}
            self.blocked.title, self.blocked.text = definitions.branches[state.track].title, requirement
            return self.blocked
        end
        return self:lead()
    end
    return definitions.story[state.story]
end

function Missions:lead()
    local pause = storyBreakRequirement(self.state, breakTarget)
    if pause then
        local hint = self.breakLead or { title = "STORY BREAK", lead = true }
        hint.text, self.breakLead = pause, hint
        return hint
    end
    if self.cachedLead then return self.cachedLead end
    local prompt = "Open Missions for leads around LiPo City."
    local best, leadTitle = 0, nil
    local nextMain = self:nextMain()
    for index, branch in ipairs(definitions.branches) do
        if not branch.conversation then
            local objective, status = self:branch(index)
            local rank = status == "ACTIVE" and 3 or status == "AVAILABLE" and (index == nextMain and 2 or 1) or 0
            if rank > best then
                prompt, best = objective.text, rank
                leadTitle = status == "ACTIVE" and branch.title or nil
            end
        end
    end
    local _, _, requirement = self:branch(nextMain)
    if requirement and best < 3 then
        self.cachedLead = { title = "MAIN STORY", text = requirement, lead = true }
    else
        self.cachedLead = { title = "NEXT LEAD", text = prompt, lead = true, leadTitle = leadTitle }
    end
    return self.cachedLead
end

function Missions:workOrderRequirement()
    if self.state.workOrdersUsed < definitions.workOrderCapacity then return end
    return "Come back later"
end

function Missions:branch(index)
    local branch, state = definitions.branches[index], self.state
    if not branch then return end
    local breakRequirement = storyBreakRequirement(state, index)
    if breakRequirement then return nil, "LOCKED", breakRequirement end
    if branch.mavix then return self.mavix:branch(branch.mavix) end
    if branch.sidewalk then
        if state.sidewalkStop == 1 then return nil, "COMPLETE" end
        if state.mallWins < 1 then return nil, "LOCKED", "Complete Guerilla Whooping at Red Tag" end
        return branch, "NEW"
    end
    if branch.conversation then
        local need = discussionRequirement(state, branch.place)
        if need then return nil, "LOCKED", need end
        if branch.unlock and state.story < branch.unlock then return nil, "LOCKED", "Finish First Flight" end
        if not branch.complete then return branch, "AVAILABLE" end
        return branch, state[branch.complete] == 1 and "VISITED" or "NEW"
    end
    if branch.airspace then return self.airspace:branch() end
    if branch.exam then return self.airspace:examBranch() end
    if branch.borrowed then return self.rc:loanerBranch() end
    if branch.records then
        if state.recordsJob == 3 then return nil, "COMPLETE" end
        if state.recordsJob == 2 then return branch.exit, "ACTIVE" end
        if state.recordsJob == 1 then return branch, "ACTIVE" end
        if state.faaCase < 3 then return nil, "LOCKED", "Finish Unauthorized Upload" end
        if state.partCert == 0 then return nil, "LOCKED", licensing.requirement end
        if state.parkTalk == 0 then return nil, "LOCKED", "Finish your visit to /r/fpv park" end
        if not branch.flying.complete(state) then return nil, "LOCKED", branch.flying.text end
        if state.subs < expansion.dockSubs then return nil, "LOCKED", expansion.dockRequirement end
        if state.cash < branch.cashGoal then return nil, "LOCKED", branch.cashText end
        if not branch.driving.complete(state) then return nil, "LOCKED", branch.driving.text end
        if not branch.workshop.complete(state) then return nil, "LOCKED", branch.workshop.text end
        return branch, "AVAILABLE"
    end
    if branch.lab then
        if state.stormVisit == 2 then return nil, "COMPLETE" end
        if state.expDone & expansion.bits.uncut == 0 then return nil, "LOCKED", "Complete The Uncut Take" end
        return branch, "AVAILABLE"
    end
    if branch.rc then return self.rc:branch(branch.rc) end
    if branch.expansion then
        local objective, status = self.expansion:branch(branch.expansion)
        return objective, status, status == "LOCKED" and self.expansion:requirement(branch.expansion) or nil
    end
    if branch.unlock and state.story < branch.unlock then return nil, "LOCKED", "Finish First Flight" end
    if branch.completions then
        local requirement = self:workOrderRequirement()
        if requirement then return nil, "LOCKED", requirement end
        return branch, state[branch.completions] > 0 and "REPLAY" or "AVAILABLE"
    end
    if branch.best == "teamCircuitBest" then
        local requirement = team.requirement(state)
        if requirement then return nil, "LOCKED", requirement end
    end
    if branch.job then
        local job = branch.job
        local paid = state[job.complete] == 1
        if paid and job.after and state.devTalk == 0 then return job.after, "ACTIVE" end
        if paid and not job.repeatable then return nil, "COMPLETE" end
        if job.prerequisite and state[job.prerequisite] ~= 1 then return nil, "LOCKED", "Complete Cable Management" end
        if job == definitions.courier and not self:courierReady() then return nil, "LOCKED", "Finish your visit to /r/fpv park" end
        if job.mallWins and state.mallWins < job.mallWins then return nil, "LOCKED", "Complete Guerilla Whooping at Red Tag" end
        local step = job == definitions.backpack and self:packSearch() or job.steps[state[job.progress]]
        return step or job.contact, step and "ACTIVE" or paid and "REPLAY" or "AVAILABLE"
    end
    if branch.wins then
        local requirement = mall.requirement(state, branch.wins+1)
        if requirement then return nil, "LOCKED", requirement end
        if state.mallWins > branch.wins then return branch, "REPLAY" end
        return branch, state.mallBrief > branch.wins and "ACTIVE" or "AVAILABLE"
    end
    if branch.complete and state[branch.complete] == 1 then return nil, "COMPLETE" end
    if branch.best and state[branch.best] > 0 then return branch, "REPLAY" end
    return branch, "AVAILABLE"
end

function Missions:packSearch()
    local clue = definitions.backpack.clue
    if self.state.packJob == 1 and not Progress.complete(self.state, clue.id)
        and Progress.canRecord(self.state, clue.id) then return clue end
end

function Missions:nextMain()
    local path = definitions.mainPath
    for step = #path, 1, -1 do
        local index = path[step]
        if History.completed(self.state, History.idForBranch(index)) then return path[step+1] end
        local _, status = self:branch(index)
        if status == "ACTIVE" then return path[step] end
    end
    return path[1]
end

function Missions:known(index, nextMain)
    local branch = definitions.branches[index]
    if branch and branch.mavix then return self.state.story >= 5 and branch.mavix <= self.state.mavixCompleted+1 end
    local stage = definitions.mainStage[index]
    if not stage then return true end
    if self.state.story < 5 then return false end
    return not nextMain or stage <= definitions.mainStage[nextMain]
end

function Missions:setTrack(index)
    if not self:branch(index) then return false end
    self.state.track = index
    if self.state.storyBreak == 2 and index == breakTarget then
        self.state.storyBreak, self.state.storyBreakActivity, self.state.storyBreakUntil = 0, 0, 0
    end
    return true
end

function Missions:clearCompletedTrack()
    self.cachedLead = nil
    local index = self.state.track
    if index == 0 then return end
    local branch = definitions.branches[index]
    local objective, status = self:branch(index)
    if status == "COMPLETE" or not branch or (branch.conversation and not objective) then
        self.state.track = 0
    end
end

function Missions:follow(previous, nextIndex)
    local state = self.state
    if not nextIndex or state.track ~= 0 and state.track ~= previous then return false end
    local _, status = self:branch(nextIndex)
    if status == "AVAILABLE" or status == "ACTIVE" then return self:setTrack(nextIndex) end
    return false
end

function Missions:followSide(previous, nextIndex)
    if self:resumeStory(previous) then return true end
    local redTag = definitions.mallTracks[1]
    if previous == definitions.job.trackIndex and self:nextMain() == redTag and self:follow(previous, redTag) then
        return true
    end
    return self:follow(previous, nextIndex)
end

function Missions:heardConversation(place)
    local branch = self:conversation()
    if branch and branch.place == place then self.state.track = 0 end
end

function Missions:conversation()
    local index = self.state.track
    local branch = definitions.branches[index]
    if branch and branch.conversation then return self:branch(index) end
end

function Missions:mapConversation(index)
    local branch, status = self:branch(index)
    if not branch then return end
    local tracked = self.state.track == index
    if tracked or status == "NEW" or status == "AVAILABLE" then return branch, tracked end
end

function Missions:contactPreview(role, person)
    local state = self.state
    if role == "jb" and state.story >= 5 and state.workOrdersUsed < definitions.workOrderCapacity then return "mission" end
    if role == licensing.desk.place and (state.examRetry or 0) > 0 then return end
    if role == "blunte" and state.blunteSeen == 0 or role == "tess" and state.tessSeen == 0 then return "talk" end
    local group = role and contactBranches[role]
    if not group then return end
    local optional
    for _, index in ipairs(group) do
        local objective, status = self:branch(index)
        if contactOf(objective) == role then
            local branch = definitions.branches[index]
            if branch.conversation then
                local visitor = encounters.people[person]
                if status == "NEW" or status == "AVAILABLE"
                    and visitor and visitor.introBit and state.introduced & visitor.introBit == 0 then
                    optional = true
                end
            elseif status == "AVAILABLE" or status == "ACTIVE" then return "mission" end
        end
    end
    if optional then return "talk" end
end

function Missions:trackedContact()
    local index = self.state.track
    local branch = definitions.branches[index]
    if branch and not branch.conversation then return contactOf(self:branch(index)) end
end

function Missions:resetFlight()
    self.tutorial = 1
end

function Missions:courierReady()
    local state = self.state
    return state.courier > 0 or state.courierPaid == 1 or state.jobPaid == 1 and state.parkTalk == 1
end

function Missions:chasePlace()
    if self.state.courier == 1 then return definitions.courier.steps[1].place end
    return self:courierReady() and definitions.courier.contact.place or definitions.job.contact.place
end

function Missions:tickCourier()
    if self.state.courier == 2 then
        self.state.courierTicks = math.min(expressTicks+1, self.state.courierTicks+1)
    end
end

function Missions:courierSeconds()
    return math.max(0, (expressTicks-self.state.courierTicks)*stepTime)
end

function Missions:signal(signal, waypoint)
    local state = self.state
    local step = definitions.story[state.story]
    if signal == step.signal then
        state.story = state.story+1
        self.bus:emit("openingStage", state.story)
        if signal == "lessonLanded" then
            self:follow(0, state.parkTalk == 0 and definitions.parkIndex or definitions.mallTracks[1])
        end
        if step.reward then self.bus:emit("reward", step.reward) end
        self.bus:emit("checkpoint")
        return
    end
    local lesson = definitions.tutorial[self.tutorial]
    if state.story == 4 and lesson.signal == signal then
        if signal == "dock" then
            self:signal("lessonLanded")
        else
            self.tutorial = self.tutorial+1
            if not lesson.gate then self.bus:emit("progress") end
        end
        return
    end
    if state.story < 5 then return end
    for _, job in ipairs(definitions.errands) do
        local progress = state[job.progress]
        local paid = state[job.complete] == 1
        if (not paid or job.repeatable) and (not job.prerequisite or state[job.prerequisite] == 1)
            and (not job.mallWins or state.mallWins >= job.mallWins)
            and (job ~= definitions.courier or self:courierReady()) then
            if progress == 0 and signal == job.accept then
                state[job.progress] = 1
                if job.repeatable then state.courierTicks = 0 end
                if job.trackIndex then self:setTrack(job.trackIndex) end
                self.bus:emit("checkpoint")
                return
            elseif progress > 0 and job.steps[progress].signal == signal then
                if progress == #job.steps then
                    state[job.progress], state[job.complete] = 0, 1
                    local reward = job.expressReward and state.courierTicks <= expressTicks and job.expressReward or job.reward
                    if job.repeatable and state.track == job.trackIndex then state.track = 0 end
                    if paid then reward = { label = reward.label, cash = reward.cash, comments = reward.comments } end
                    if job ~= definitions.food then self:markStoryActivity() end
                    self.bus:emit("reward", reward)
                    if not waypoint then
                        if job == definitions.job then self:followSide(job.trackIndex, definitions.courier.trackIndex) end
                        if job == definitions.food and state.devTalk == 1 then self:follow(job.trackIndex, definitions.mainNext[job.trackIndex]) end
                    end
                else
                    state[job.progress] = progress+1
                end
                self.bus:emit("checkpoint")
                return
            end
        end
    end
end

function Missions:updateFlight(drone, room)
    if self.state.story ~= 4 or not drone.active or drone.returning then return end
    local step = definitions.tutorial[self.tutorial]
    if step.gate and Course.crossed(room.gates[step.gate], drone, true) then
        self:signal(step.signal)
    end
end

return Missions
