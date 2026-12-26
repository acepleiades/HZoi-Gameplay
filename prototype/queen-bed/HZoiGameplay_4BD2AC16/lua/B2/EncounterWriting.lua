-- SPDX-License-Identifier: GPL-3.0-only
-- Only loaded in a staged writing or ID preview. Keep native writes independent of scoring,
-- cleanup and the invitation queue. Never store live actors across ticks.
local Memory = require("EncounterMemory")
local Phone = require("EncounterPhone")
local Texts = require("TextAutonomy")
local Style = require("TextPersonality")
local Native = require("WitnessNative")
local Initiative = require("NpcInitiative")
local History = require("GameplayDiagnostics")
local M = {bag = "HZoiGameplay_TextPreview", setLanguage = Phone.setLanguage}
local MINUTE, MAX_PAIRS = 600000000, 64
local pairsById, order, lastTime, poll, pending = {}, {}, nil, 0, 0
local Selection = require("DialogueSelection")

local function adult(person)
    if not person then return false end
    local step, ages = person:GetGrowthStep(), inzoi.EB1GrowthStep
    return step ~= nil and (step == ages.Youth or step == ages.Adult or step == ages.Old or step == ages.Elderly)
        and not Native.isGhost(person)
end

local function voice(person)
    return Memory.voice(function(trait) return Native.hasTrait(person, trait) end)
end

local function characteristics(person)
    return Memory.characteristics(function(trait) return Native.hasTrait(person, trait) end)
end

local pairKey = Selection.key

local function clearDue(pair)
    if pair and pair.due then
        pending = pending - 1
        pair.due = nil
    end
end

local function recent(a, b)
    local key = pairKey(a, b)
    local state = pairsById[key]
    if state then return state end
    if #order >= MAX_PAIRS then
        local oldest = table.remove(order, 1)
        clearDue(pairsById[oldest])
        pairsById[oldest] = nil
    end
    state = {turn = 0}
    order[#order+1] = key
    pairsById[key] = state
    return state
end

function M.reset(seed)
    pairsById, order, lastTime, poll, pending = {}, {}, nil, 0, 0
    Memory.reset(seed)
    Texts.reset()
end

local function clock()
    local now = inzoi.FB2TimeManager.StaticGetCurrentTicks()
    if type(now) ~= "number" then return end
    if lastTime and now < lastTime then M.reset() end
    lastTime = now
    return now
end

local function nativeRow(key)
    return "HZoiGameplay_" .. key:gsub("[%.%-]", "_")
end

-- End an older exchange only for the people actually playing together.
local function started(state, a, b)
    local key = pairKey(a,b)
    if state.started[key] then return end
    state.started[key] = true
    Texts.played(a,b,clock())
    local prev = pairsById[key]
    clearDue(prev)
    if prev then prev.memory = nil end
end

function M.observe(attempt, snapshot, actor)
    local record = attempt.encounter
    if record.preview == false then return end
    if not record.preview then
        if not record.started then return end
        record.preview = false
        local n = #record.participants
        if n < 2 then return end
        local state = {count = 0, started = {}, session = {}, wait = 0, poll = 0}
        if n == 2 then started(state, record.initiator, record.partner) end
        record.voices, record.characteristics = {}, {}
        for _, id in ipairs(record.participants) do
            local person = actor(id)
            if not person then return end
            record.voices[id], record.characteristics[id] = voice(person), characteristics(person)
        end
        record.memoryOutcomes, record.preview = {}, state
    end
    Memory.observe(record, snapshot, attempt.actionDefinitions)
    local state = record.preview
    local visit = Memory.visit(record)
    if visit ~= state.visitKey then
        state.visitKey, state.poll = visit, 0
        if visit then
            -- Let the action settle without bypassing a previous cooldown.
            state.wait = math.max(3, state.wait)
            for _, act in ipairs(record.memory.live.acts) do started(state, act.actor, act.target) end
        end
    end
end

function M.speak(attempt, dt, request)
    local record = attempt.encounter
    local state = record and record.preview
    if not state or state.done or record.ended or not attempt.sessionSpeech or dt <= 0 then return end
    local snap = record.snapshot
    if not snap or snap.phase ~= "playing" or snap.game_scale == 0
        or (record.witnessPolicy and record.witnessPolicy.stopRequested) then return end
    -- Check the native clock at most four times a second. Never catch up
    -- a backlog of turns after a pause or losing a carrier.
    if not state.visitKey and state.wait <= 0 then return end
    state.poll = state.poll + math.min(dt, 1)
    if state.poll < 0.25 then return end
    local elapsed = state.poll
    state.poll = 0
    if not Initiative.isSimulationRunning() then return end
    state.wait = state.wait - elapsed
    if state.wait > 0 or not state.visitKey then return end
    state.wait = 3
    local selected = Memory.live(record, nil, nil, state)
    if not selected or not selected[1] then return end
    local speaker, edge = selected[1].speaker_id, selected[1].pair
    local lines = {}
    for i, item in ipairs(selected) do
        lines[i] = {speaker_id = item.speaker_id, target_id = item.target_id,
            row = nativeRow(item.id), seconds = 4.5}
    end
    state.count, state.wait = state.count + 1, 15 + Selection.draw(edge, 9)
    state.session[edge] = state.count
    local key = "ambient." .. state.count
    -- Even two lines and the full queue expiry fit inside the minimum
    -- interval. A missing terminal event must not retain old manual turns.
    state.pending = {key = key, lines = selected, delivered = 0}
    History.record("ambient_requested", {session=record.session_id, key=key, speaker=speaker,
        target=selected[1].target_id, template=selected[1].id, answer=selected[2] and selected[2].id}, attempt)
    request(attempt, "ambient-" .. state.count, "queue_speech", {
        session_id=record.session_id, revision=snap.revision, key=key,
        priority=10, expires_in=4, lines=lines})
end

local terminal = {finished=true, failed=true, cancelled=true, expired=true}
function M.speechEvent(attempts, event)
    if not event.key or not event.key:match("^ambient%.") then return end
    for _, attempt in pairs(attempts) do
        local record = attempt.encounter
        local state = record and record.preview
        local pending = state and state.pending
        if pending and pending.key == event.key and record.session_id == (event.session_id or event.id) then
            if pending.ticket and pending.ticket ~= event.ticket then return end
            pending.ticket = event.ticket
            local count = tonumber(event.line_index) or 0
            if count > pending.delivered and count <= #pending.lines and count % 1 == 0 then
                for i = pending.delivered + 1, count do Memory.delivered(pending.lines[i]) end
                pending.delivered = count
            end
            if terminal[event.state] then state.pending = nil end
            History.record("ambient_status", {session=record.session_id, key=event.key,
                ticket=event.ticket, status=event.state, delivered=event.line_index, reason=event.reason}, attempt)
            return
        end
    end
end

local function remember(actor, ownerId, partnerId, key)
    local owner, partner = actor(ownerId), actor(partnerId)
    if not owner or not partner then return "unloaded" end
    local relationship = owner:GetComponent(inzoi.EB2ComponentType.Relationship)
    if not relationship then return "unavailable" end
    local ok = relationship:TryAddRelationshipRecordData(partner:GetEntityId(), nativeRow(key))
    return ok == true and "added" or "declined"
end

local function publishMemory(attempt, r, moment, actor)
    local a, b = moment.actor, moment.target
    -- A recovered final snapshot can be the first verified evidence for a pair.
    started(r.preview, a, b)
    for _, who in ipairs({a, b}) do
        local other = who == a and b or a
        local key = moment.logs[who]
        local ok, status = pcall(remember, actor, who, other, key)
        History.record("memory_log", {session=r.session_id, owner=who, partner=other, template=key,
            status=ok and status or History.errorCode(status)}, attempt)
    end
    if not next(moment.after) then return end
    local now = clock()
    if not now then return end
    local pair = recent(a,b)
    pair.memory = moment
    if pair.cooldown and now < pair.cooldown then return end
    -- Keep the invited Zoi as sender for the original pair. If neither
    -- participant invited the group, let one of the two start the thread.
    local key = pairKey(a,b)
    local sender = a == r.initiator and b or b == r.initiator and a
        or (Selection.draw(key, 2) == 1 and a or b)
    local recipient = sender == a and b or a
    local minutes = 29 + Selection.draw(key, 61)
    pair.due = {sender=sender, recipient=recipient, at=now + minutes*MINUTE, expires=now + 360*MINUTE}
    pending = pending + 1
    History.record("text_scheduled", {session=r.session_id, delay=minutes, sender=sender, recipient=recipient}, attempt)
end

function M.finish(attempt, snapshot, result, actor)
    local r = attempt.encounter
    if not result.apply_outcome or not r.preview or r.preview.done then return end
    r.preview.done = true
    local memories = Memory.finish(r, snapshot, result)
    if not memories then
        History.record("memory_skipped", {session=r.session_id, reason="no_verified_pair"}, attempt)
        return
    end
    for _, moment in ipairs(memories) do publishMemory(attempt, r, moment, actor) end
end

local openings = {"before.hint", "before.play", "before.suggest", "before.close"}

local function dispatch(pair, now, who, other, a, b, after, origin)
    local sender, recipient, fact = voice(a), voice(b), pair.memory
    local id, choices, turn, opening
    if after then
        fact = fact.follow or fact
        id = fact.after[who]
        local mutual = fact.bothCompleted and Memory.mutualTopic(id)
        local turns = Memory.followupTurns[mutual and "mutual" or "after"]
        choices = {
            positive=Memory.phone(turns.positive, recipient, fact, other),
            normal=Memory.phone(turns.normal, recipient, fact, other),
            negative=Memory.phone(turns.negative, recipient, fact, other),
            ack=Memory.phone(turns.ack, sender)}
    else
        turn = pair.turn + 1
        local callback = fact and fact.callback and fact.callback[who]
        if origin == "autonomous" then
            local style = Style.opening(sender,Style.getMood(a),callback ~= nil,pair.lastOpener)
            id = Memory.phone(style,sender,fact,who)
        elseif callback and turn % 2 == 1 then
            id = Memory.phone("before.callback", sender, fact, who)
        else
            -- Shuffle all four player-initiated styles without immediate repeats.
            local remaining = pair.styles or {}
            if #remaining == 0 then
                for i = 1, #openings do remaining[i] = i end
                pair.styles = remaining
            end
            local index = Selection.draw(pairKey(who, other), #remaining)
            if #remaining > 1 and remaining[index] == pair.opening then index = index % #remaining + 1 end
            opening = remaining[index]
            id = Memory.phone(openings[opening], sender, nil, who)
        end
        choices = {
            positive=Memory.phone("before.yes", recipient, nil, other),
            normal=Memory.phone("before.later", recipient, nil, other),
            negative=Memory.phone("before.no", recipient, nil, other),
            ack=Memory.phone("before.ack", sender, nil, who)}
    end
    if not id then return "no_template" end
    local result = Phone.send(a,b,id,choices,origin)
    -- Pending replies can block a manual preview. Do not lose the draft or
    -- rotate past an unsent opener. Never retry an uncertain native dispatch.
    if result.attempted then
        if after then
            if result.code == "sent" then Memory.sent(who,other,id) end
            clearDue(pair)
            pair.cooldown = now + 1440*MINUTE
        else
            if result.code == "sent" then
                if opening then
                    for i, style in ipairs(pair.styles) do
                        if style == opening then table.remove(pair.styles, i); break end
                    end
                end
                pair.turn, pair.opening = turn, opening or pair.opening
                pair.lastOpener = id
            end
            Texts.sent(who,other,now,result.ticket,origin == "autonomous")
        end
    end
    History.record("text_dispatch", {sender=who,recipient=other,template=id,status=result.code,
        attempted=result.attempted, household=result.household, needs_response=result.needs_response, can_chat=result.can_chat,
        sender_seen=result.sender_seen, recipient_seen=result.recipient_seen, method=result.method, step=result.step})
    return result.code, result.attempted
end

M.interest = Texts.interest

local function canOpen(a,b)
    local pair = pairsById[pairKey(a,b)]
    return not pair or (not pair.due and (not pair.cooldown or lastTime >= pair.cooldown))
end

local function sendOpener(a,b,now)
    return dispatch(recent(a.id,b.id),now,a.id,b.id,a.person,b.person,false,"autonomous")
end

function M.opportunity(now,current,members)
    if lastTime and now < lastTime then M.reset() end
    lastTime = now
    return Texts.scan(now,current,members,canOpen,adult,sendOpener)
end

function M.manual(who, other, actor, busy)
    if not who or not other or who==other or busy(who) or busy(other) then return "unavailable" end
    local a,b = actor(who),actor(other)
    if not a or not b then return "unavailable" end
    local now = clock()
    if not now then return "unavailable" end
    local pair = recent(who, other)
    if pair.due and now >= pair.due.expires then clearDue(pair) end
    return dispatch(pair,now,who,other,a,b,pair.due ~= nil,true)
end

local function due(pair, now, actor, busy)
    local draft = pair.due
    if now >= draft.expires then return clearDue(pair) end
    if now < draft.at or busy(draft.sender) or busy(draft.recipient) then return end
    local a, b = actor(draft.sender), actor(draft.recipient)
    if not a or not b then return end
    if not Initiative.canAct(a) then return end
    local p,q = a:GetLocation(), b:GetLocation()
    if (p.X-q.X)^2 + (p.Y-q.Y)^2 + (p.Z-q.Z)^2 < 300^2 then return end
    local status, attempted = dispatch(pair, now, draft.sender, draft.recipient, a, b, true)
    -- A temporarily unavailable phone gets another chance before expiry.
    -- A block, a pending conversation or any actual send is terminal.
    if not attempted and (status == "cannot_send" or status == "cannot_receive") then
        draft.at = now + 15*MINUTE
    else
        clearDue(pair)
    end
    History.record("text_followup", {sender=draft.sender,recipient=draft.recipient,status=status})
end

function M.tick(dt, actor, busy, controlled)
    if pending == 0 and not Texts.pending() then return end
    poll = poll + math.min(dt, 1)
    if poll < 1 then return end
    poll = 0
    if not Initiative.isSimulationRunning() then return end
    local now = clock()
    if not now then return end
    if Texts.pending() then Texts.tick(now,actor,busy,controlled and controlled(),voice) end
    if pending == 0 then return end
    for _, pair in pairs(pairsById) do
        if pair.due then
            local ok, problem = pcall(due, pair, now, actor, busy)
            if not ok then
                clearDue(pair)
                History.record("text_skipped", {reason=History.errorCode(problem)})
            end
        end
    end
end

return M
