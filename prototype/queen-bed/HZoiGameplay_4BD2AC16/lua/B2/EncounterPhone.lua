-- SPDX-License-Identifier: GPL-3.0-only
-- The scheduler owns opt-in, timing and dispatch deduplication.
local Memory = require("EncounterMemory")
local Eligibility = require("InvitationEligibility")
local Native = require("WitnessNative")
local Post = require("PostText")
local Openers = require("PhoneOpeners")
local M = {}

-- The phone stores plain text. Keep the routing ID on the ticket for
-- diagnostics and personality selection, and match the text at the boundary.
local language = "en"
function M.setLanguage(culture)
    language = Openers[culture] and culture or "en"
    return true
end

local function messageText(id, locale)
    local lines = Openers[locale or language]
    return (lines and lines[id]) or (Openers.en and Openers.en[id]) or id
end


-- Native TMap:Find compares entity IDs by value. Plain Lua tables in tests
-- and converted maps can have separate FB1EntityId objects as keys.
local function threadFor(component, partner)
    local map = component:GetMessageList().MobileMessageListMap
    if type(map) ~= "table" or type(map.Find) == "function" then return map:Find(partner) end
    for key, thread in pairs(map) do
        local value = type(key) == "number" and key or key.Value
        if value == partner.Value then return thread end
    end
end

-- Never retain reflected structs between simulation ticks.
local function list(thread)
    local messages = thread.MobileMessageList
    if type(messages) == "table" and type(messages.Num) ~= "function" then
        return #messages, function(i) return messages[i] end
    end
    return messages:Num(), function(i) return messages:Get(i) end
end

-- Keep the scalar only. Native message structs belong to the current tick.
local function timestamp(message)
    local time = message and message.TimeStamp
    return time and time.Ticks
end

local function inspect(component, partner)
    local thread = threadFor(component, partner)
    if not thread then return {count = 0} end
    local n, get = list(thread)
    local last = n > 0 and get(n) or nil
    if n > 0 and not last then return nil end
    local due = thread.ResponseDueTicks
    return {
        count = n,
        id = last and last.MessageId,
        stamp = timestamp(last),
        text = last and last.MessageText,
        sent = last and last.bIsSend,
        needsAnswer = last and last.bNeedResponse,
        canChat = last and last.bCanStartNewChat,
        -- The native compose button can remain disabled even on completed
        -- outgoing texts. Check pending work on both phones instead.
        busy = (due and due > 0) or (last and (last.bIsWait or last.bNeedResponse or last.bNeedResponseReply
            or last.bSetResponseTimer)),
    }
end

local function checkSide(component, partner)
    if component:IsBlockingContact(partner) ~= false then return "blocked" end
    if component:IsWaitingReply(partner) ~= false then return "waiting" end
    if component:HasContact(partner) ~= true then return "no_contact" end
end

local function prepare(sender, recipient, ctx)
    if not sender or not recipient then return "unavailable" end
    ctx.step = "identity"
    ctx.from, ctx.to = sender:GetEntityId(), recipient:GetEntityId()
    if ctx.from.Value <= 0 or ctx.to.Value <= 0 or ctx.from.Value == ctx.to.Value then return "invalid_pair" end
    if not ctx.manual and (Native.isGhost(sender) or Native.isGhost(recipient)) then return "ineligible" end
    ctx.step = "relationship"
    if not Eligibility.canText(sender, recipient) then return "relationship" end
    ctx.step = "component"
    local kind = inzoi.EB2ComponentType.MobileMessage
    ctx.outbox, ctx.inbox = sender:GetComponent(kind), recipient:GetComponent(kind)
    if not ctx.outbox or not ctx.inbox then return "no_phone" end
    ctx.step = "sender"
    local reason = checkSide(ctx.outbox, ctx.to)
    if reason then return "sender_" .. reason end
    -- inZOI's NPC scheduler can decline both playable partners even when
    -- their custom threads work. Only the autonomous scheduler can request
    -- this fallback for a pair in the active household. Keep both phone checks.
    if not ctx.manual then
        local allowed = ctx.outbox:CanSendMessage(ctx.from)
        if allowed ~= true then
            if allowed ~= false or not (ctx.followup or ctx.autonomous) then return "cannot_send" end
            local household = inzoi.FB2ControllerSystem.IsPossessedHouseholdId
            if household(sender:GetHouseholdEntityId()) ~= true
                or household(recipient:GetHouseholdEntityId()) ~= true
                or ctx.outbox:CanReceiveMobilMessage(ctx.from) ~= true then return "cannot_send" end
            ctx.household = true
        end
    end
    ctx.step = "recipient"
    reason = checkSide(ctx.inbox, ctx.from)
    if reason then return "recipient_" .. reason end
    if ctx.inbox:CanReceiveMobilMessage(ctx.to) ~= true then return "cannot_receive" end
    ctx.step = "threads"
    ctx.outgoing = inspect(ctx.outbox, ctx.to)
    ctx.incoming = inspect(ctx.inbox, ctx.from)
    if not ctx.outgoing or not ctx.incoming then return "unknown_thread" end
    if ctx.outgoing.busy or ctx.incoming.busy then return "pending" end
end

function M.check(sender, recipient, manual)
    local ctx = {manual = manual == true}
    local ok, reason = pcall(prepare, sender, recipient, ctx)
    if not ok then return "unavailable_" .. tostring(ctx.step) end
    return reason
end

local function valid(id)
    return type(id) == "string" and Memory.validPhone(id)
end

local function choicePrefix(phase, moment, side, choices)
    if not valid(choices.positive) or not valid(choices.normal) or not valid(choices.negative) then return end
    local voice = choices.positive:match("%.([%w_%-]+)$")
    if not voice then return end
    if phase == "before" then
        local suffix = ".free.recipient." .. voice
        if choices.positive ~= "before.yes"..suffix or choices.normal ~= "before.later"..suffix
            or choices.negative ~= "before.no"..suffix then return end
        return "HZoiGameplay_before_free_recipient_" .. voice
    end
    local role = side == "actor" and "target" or "actor"
    local action = Memory.baseAction(moment)
    if not action then return end
    local suffix = "." .. action .. "." .. role .. "." .. voice
    for family, turns in pairs(Memory.followupTurns) do
        if choices.positive == turns.positive..suffix and choices.normal == turns.normal..suffix
            and choices.negative == turns.negative..suffix then
            return "HZoiGameplay_" .. family .. "_" .. action .. "_" .. role .. "_" .. voice, family
        end
    end
end

local before = {hint = true, suggest = true, play = true, close = true, callback = true}
local prefix = "mod_CustomMobileMessage_MessageData_"

local names = {"Positive","Normal","Negative"}
local function slotMap(family)
    local map = {}
    for i,name in ipairs(names) do map[Post.slots[family][i]] = name end
    return map
end
local families = {mutual=slotMap("mutual"),after=slotMap("after")}

-- Read the last exchanges in this save, in this direction. Never replay a
-- past reward. Only the other Zoi's answers to our own verified follow-ups
-- inform the next turn. No save-specific data leaves the native phone.
local function priorAnswers(component,partner)
    local history = {lastAck={},streak=0}
    local thread = threadFor(component,partner)
    if not thread then return history end
    local count,get = list(thread)
    local consecutive=true
    for i=count-1,math.max(2,count-95),-1 do
        local msg=get(i)
        if msg and msg.bIsSend==false and type(msg.MessageId)=="string" then
            local template,family,slot=msg.MessageId:match("^"..prefix.."(HZoiGameplay_(%a+)_[%w_%-]+)_(%a+)AnswerStrId$")
            local slots=families[family]
            if slots then
                local start,closing=get(i-1),get(i+1)
                local key=closing and closing.MessageId
                if start and start.bIsSend and start.CustomResponse and start.CustomResponse.DtId==template
                    and closing and closing.bIsSend and type(key)=="string" and key:find(prefix.."HZoiGameplay_"..family.."_",1,true)==1 then
                    for branch,name in pairs(slots) do
                        if name==slot then
                            history.lastAck[branch]=history.lastAck[branch] or key:match("_alternate_(%a+)_") or "primary"
                            history.previous=history.previous or branch
                            consecutive=consecutive and history.previous==branch
                            if consecutive then history.streak=math.min(history.streak+1,3) end
                        end
                    end
                end
            end
        end
    end
    return history
end

local function responseFor(id, choices)
    if not valid(id) then return end
    local phase, turn, moment, side, voice = id:match("^(%w+)%.(%w+)%.(%w[%w_]*)%.(%w+)%.([%w_%-]+)$")
    if not ((phase == "before" and before[turn]) or (phase == "after" and turn == "send")) then return end
    local reply = inzoi.FB1MobileMessageCustomResponse()
    reply.ResponseTimeout = -1
    if not choices then return reply end
    local template, family = choicePrefix(phase, moment, side, choices)
    if not template or family == "mutual" and not Memory.mutualTopic(id) then return end
    reply.DtId = template
    -- Native replies require an existing reward row. None_0 awards zero
    -- points on all three branches. An empty ID leaves the chat stuck.
    reply.MobileMessageRewardId = "None_0"
    local key = prefix .. template .. "_"
    reply.PositiveAnswerStrId = key .. "PositiveAnswerStrId"
    reply.NormalAnswerStrId = key .. "NormalAnswerStrId"
    reply.NegativeAnswerStrId = key .. "NegativeAnswerStrId"
    -- inZOI appends a final message on every answered branch, even for an
    -- empty key. The sender owns that message, the recipient owns the buttons.
    if not valid(choices.ack) then return end
    local sender
    if phase == "before" then
        if choices.ack ~= "before.ack.free.sender." .. voice then return end
        sender = prefix .. "HZoiGameplay_before_free_recipient_" .. voice .. "_"
    else
        -- The opener can end in a moodlet or event. Use the sender's
        -- current voice captured by dispatch instead of inferring it.
        local nature = choices.ack:match("%.([%w_%-]+)$")
        if not nature or choices.ack ~= Memory.followupTurns[family].ack .. ".free.sender." .. nature then return end
        sender = prefix .. "HZoiGameplay_" .. family .. "_free_sender_" .. nature .. "_"
    end
    reply.PositiveReplyStrId = sender .. "PositiveAnswerReplyStrId"
    reply.NormalReplyStrId = sender .. "NormalAnswerReplyStrId"
    reply.NegativeReplyStrId = sender .. "NegativeAnswerReplyStrId"
    return reply
end

local function confirmed(previous, current, text, sent)
    return current and (current.count > previous.count or (current.id and current.id ~= previous.id)
        or (current.stamp and current.stamp ~= previous.stamp))
        and current.text == text and current.sent == sent or false
end

local function dispatch(sender, recipient, id, choices, ctx, outcome)
    ctx.step = "catalog"
    local reply = responseFor(id, choices)
    if not reply then return "invalid_message" end
    ctx.followup = id:match("^after%.send%.") ~= nil
    local reason = prepare(sender, recipient, ctx)
    if reason then return reason end
    local plan
    if ctx.followup and choices then
        local family=choices.positive:match("^(%a+)%.")
        local voice=choices.ack:match("%.([%w_%-]+)$")
        local second=choices.positive:match("%.([%w_%-]+)$")
        local history=priorAnswers(ctx.outbox,ctx.to)
        plan=Post.plan(sender,recipient,voice,second,family,history)
        for branch,slot in pairs(families[family]) do
            local variant=plan.variants[branch]
            if variant and variant~="primary" then
                reply[slot.."ReplyStrId"]=prefix.."HZoiGameplay_"..family.."_alternate_"..variant.."_"..slot.."AnswerReplyStrId"
            end
        end
    end
    ctx.step = "dispatch"
    -- Never resend after an exception or missing receipt. This native call
    -- returns void and the second thread can update on a later tick.
    outcome.household = ctx.household
    outcome.attempted = true
    local text = messageText(id)
    ctx.outbox:SendCustomMessagePlainText(ctx.from, ctx.to, text, reply, "None", true)
    ctx.step = "receipt"
    local outbox, inbox = inspect(ctx.outbox, ctx.to), inspect(ctx.inbox, ctx.from)
    outcome.sender_seen = confirmed(ctx.outgoing, outbox, text, true)
    outcome.recipient_seen = confirmed(ctx.incoming, inbox, text, false)
    if outcome.recipient_seen then
        outcome.needs_response = inbox.needsAnswer
        outcome.can_chat = inbox.canChat
    end
    if outcome.recipient_seen and inbox.needsAnswer and reply.DtId then
        outcome.ticket = {index=inbox.count, stamp=inbox.stamp, template=reply.DtId, id=id, language=language, post=plan}
    end
    if outcome.sender_seen and outcome.recipient_seen then return "sent" end
    return "submitted"
end

-- Only the direct dispatch fixture uses manual=true.
function M.send(sender, recipient, id, choices, origin)
    local ctx, result = {manual = origin == true, autonomous = origin == "autonomous"}, {attempted = false}
    local ok, code = pcall(dispatch, sender, recipient, id, choices, ctx, result)
    if ok then
        result.code = code
    else
        result.code = result.attempted and "unconfirmed" or "unavailable"
        result.step = ctx.step
        result.method = tostring(code):match("::(%w+)") or tostring(code):match("method '(%w+)'")
    end
    return result
end

local branches = {yes = "Positive", later = "Normal", no = "Negative"}

-- Resolve only the response to our exact incoming opener. Acknowledgments
-- and replies to an unrelated later message are never evidence of a choice.
local function response(sender, recipient, ticket, choice)
    local from, to = sender:GetEntityId(), recipient:GetEntityId()
    local kind = inzoi.EB2ComponentType.MobileMessage
    local inbox, outbox = recipient:GetComponent(kind), sender:GetComponent(kind)
    if not inbox or not outbox then return "blocked" end
    local thread = threadFor(inbox, from)
    if not thread then return "stale" end
    local n, get = list(thread)
    local branches = ticket.post and families[ticket.post.family] or branches
    local i = ticket.index
    if not i or i < 1 or n == 0 then return "stale" end
    -- A full phone history drops its oldest entries as the reply and its
    -- acknowledgment arrive. The opener can move toward the front. Never
    -- recover it by text alone, as a later exchange may repeat the same line.
    if i > n and not ticket.stamp then return "stale" end
    i = math.min(i, n)
    local expected = messageText(ticket.id, ticket.language)
    local opener = get(i)
    -- A reply while paused can give all three messages the same timestamp.
    -- Check the complete opener identity before accepting a shifted index.
    while not (opener and (not ticket.stamp or timestamp(opener) == ticket.stamp)
        and opener.bIsSend == false and opener.MessageText == expected
        and opener.CustomResponse and opener.CustomResponse.DtId == ticket.template) do
        if not ticket.stamp or i == 1 then return "stale" end
        i = i - 1
        opener = get(i)
    end
    if opener.bIsIgnored then return "stale" end
    if inbox:IsBlockingContact(from) ~= false or outbox:IsBlockingContact(to) ~= false
        or inbox:HasContact(from) ~= true or outbox:HasContact(to) ~= true then return "blocked" end
    if n > i then
        local answer = get(i+1)
        if answer and answer.bIsSend == true then
            for key, field in pairs(branches) do
                if answer.MessageId == prefix .. ticket.template .. "_" .. field .. "AnswerStrId" then
                    return key
                end
            end
        end
        return "stale"
    end
    if not opener.bNeedResponse or opener.bIsWait or opener.bSetResponseTimer
        or (thread.ResponseDueTicks or -1) > 0 or not thread.CustomResponse
        or thread.CustomResponse.DtId ~= ticket.template then return "stale" end
    if not choice then return "pending" end
    local branch = branches[choice]
    if not branch or thread.CustomResponse[branch.."AnswerStrId"] ~=
        prefix .. ticket.template .. "_" .. branch .. "AnswerStrId" then return "stale" end
    if Native.isGhost(sender) or Native.isGhost(recipient)
        or not Eligibility.canText(sender,recipient) or not Eligibility.canText(recipient,sender)
        or outbox:CanReceiveMobilMessage(from) ~= true or inbox:CanReceiveMobilMessage(to) ~= true then
        return "blocked"
    end
    -- The public API takes the person answering first. This is a void
    -- operation. Only a subsequent read of the native thread confirms it.
    inbox:SendMessageResponse(to, from, "None", inzoi.EB1MobileMessageResponseType[branch])
    return "submitted"
end

function M.response(sender, recipient, ticket, choice)
    return response(sender, recipient, ticket, choice)
end

return M
