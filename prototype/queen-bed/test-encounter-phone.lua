-- SPDX-License-Identifier: GPL-3.0-only
-- Isolate the phone bindings. Use the real preview catalog to test valid
-- branches, including a recipient with a different nature from the sender.
package.loaded.InvitationEligibility = {canSelect = function(a, b) return a.allowed and b.allowed end}
package.loaded.InvitationEligibility.canText = package.loaded.InvitationEligibility.canSelect
package.loaded.WitnessNative = {isGhost = function(person) return person.ghost end}
inzoi = {
    EB1GrowthStep = {Youth = 32, Adult = 64, Old = 128, Elderly = 256},
    EB2ComponentType = {MobileMessage = 35},
    EB1MobileMessageResponseType = {Normal = 0, Positive = 1, Negative = 2, InvitationExpired = 3},
    FB1MobileMessageCustomResponse = function() return {} end,
}
local Phone = require("EncounterPhone")
local calls, answer, delivery = 0, nil, "both"
local people = {}

local function newPerson(id, growth)
    local owner, contacts = {Value = id}, {}
    local c = {owner = owner, available = true, contacts = contacts, history = {}}
    local z = {id = owner, phone = c, allowed = true, growth = growth, ghost = false}
    people[id] = z
    function z:GetEntityId() return self.id end
    function z:GetHouseholdEntityId() return self.home end
    function z:GetGrowthStep() return self.growth end
    function z:GetComponent(kind) assert(kind == 35) return self.phone end
    function c:HasContact(target) return contacts[target.Value] == true end
    function c:IsBlockingContact(target) return self.blocked == target.Value end
    function c:IsWaitingReply(target) return self.waiting == target.Value end
    function c:CanSendMessage(sender) assert(sender == owner) return self.available and not self.npcOnly end
    function c:CanReceiveMobilMessage(recipient) assert(recipient == owner) return self.available end
    function c:GetMessageList()
        if self.broken then error("read unavailable") end
        local map = {}
        if self.native then
            function map:Find(key)
                local thread = c.history[key.Value]
                if not thread then return end
                local list = thread.MobileMessageList
                local native = setmetatable({}, {__len = function() error("no TArray length") end})
                function native:Num() return #list end
                function native:Get(i) assert(i >= 1 and i <= #list) return list[i] end
                return {MobileMessageList = native, ResponseDueTicks = thread.ResponseDueTicks,
                    CustomResponse = thread.CustomResponse}
            end
        else
            for key, thread in pairs(self.history) do map[{Value = key}] = thread end
        end
        return {MobileMessageListMap = map}
    end
    function c:SendCustomMessagePlainText(sender, recipient, idKey, response, system, needContact)
        assert(self.owner == sender and recipient ~= sender)
        assert(system == "None" and needContact == true)
        if response.DtId then
            assert(response.MobileMessageRewardId == "None_0")
        else
            assert(not response.MobileMessageRewardId)
        end
        assert(not response.bHasOverrideSchedule)
        assert(not response.ReceivedScriptIds and not response.OpenScriptIds)
        assert(response.ResponseTimeout == -1)
        calls = calls + 1
        answer = response
        if delivery == "throw" then error("native transport failed") end
        if delivery == "delayed" then return end
        local function append(component, partner, outgoing)
            local thread = component.history[partner.Value] or {MobileMessageList = {}, ResponseDueTicks = -1}
            component.history[partner.Value] = thread
            thread.CustomResponse = response
            table.insert(thread.MobileMessageList, {
                MessageText = idKey, MessageId = tostring(calls), bIsSend = outgoing, TimeStamp = {Ticks = calls},
                CustomResponse = response, bIsIgnored = false, bIsWait = false,
                bNeedResponse = not outgoing and response.PositiveAnswerStrId ~= nil,
                bCanStartNewChat = false,
            })
        end
        append(self, recipient, true)
        if delivery == "both" then append(people[recipient.Value].phone, sender, false) end
    end
    return z
end

local a, b = newPerson(1, 32), newPerson(2, 256)
a.phone.contacts[2], b.phone.contacts[1], a.phone.native = true, true, true
local before = "before.hint.free.sender.Romantic"
local catalogs = require("PhoneOpeners")
catalogs.en = catalogs.en or {}
local openers = catalogs.en
-- Source fixtures have no copy. Exercise a non-ID payload for the full
-- manual and autonomous flows, including stale and identical messages.
openers[before] = openers[before] or 'A "quoted" message, with an ellipsis…'
local text = openers[before]
assert(text ~= before)
local options = {
    positive = "before.yes.free.recipient.Helper",
    normal = "before.later.free.recipient.Helper",
    negative = "before.no.free.recipient.Helper",
    ack = "before.ack.free.sender.Romantic",
}
local function assertBlocked(code)
    local count = calls
    assert(Phone.check(a,b) == code)
    local result = Phone.send(a, b, before, options)
    assert(result.code == code and not result.attempted and count == calls, result.code)
end

assert(Phone.check(a, a) == "invalid_pair")
assert(Phone.check(nil, b) == "unavailable")
b.growth = 16
assert(Phone.check(a,b) == nil)
b.growth = nil
assert(Phone.check(a,b) == nil)
b.growth = 64
a.ghost = true
assert(Phone.check(a,b,true) == nil)
assertBlocked("ineligible")
a.ghost = false
a.allowed = false
assertBlocked("relationship")
a.allowed = true
b.phone.contacts[1] = nil
assertBlocked("recipient_no_contact")
b.phone.contacts[1] = true
b.phone.blocked = 1
assertBlocked("recipient_blocked")
b.phone.blocked = nil
a.phone.waiting = 2
assertBlocked("sender_waiting")
a.phone.waiting = nil
a.phone.available = false
assertBlocked("cannot_send")
assert(Phone.check(a, b, true) == nil)
assert(Phone.check(a, b, "true") == "cannot_send")
b.phone.available = false
assert(Phone.send(a,b,before,options,true).code == "cannot_receive")
b.phone.available = true
b.phone.blocked = 1
assert(Phone.send(a,b,before,options,true).code == "recipient_blocked")
b.phone.blocked = nil
a.phone.contacts[2] = nil
assert(Phone.send(a,b,before,options,true).code == "sender_no_contact")
a.phone.contacts[2] = true
a.phone.available, b.phone.available = true, false
assertBlocked("cannot_receive")
b.phone.available = true
b.phone.history[1] = {MobileMessageList = {}, ResponseDueTicks = 200}
assertBlocked("pending")
b.phone.history[1] = {MobileMessageList = {{bNeedResponseReply = true}}}
assertBlocked("pending")
b.phone.history[1] = {MobileMessageList = {{bCanStartNewChat = false}}}
assert(Phone.check(a,b) == nil)
b.phone.history[1].MobileMessageList[1].bIsWait = true
assertBlocked("pending")
assert(Phone.send(a,b,before,options,true).code == "pending")
b.phone.history[1] = nil
a.phone.broken = true
assert(Phone.check(a,b) == "unavailable_threads")
assert(Phone.send(a,b,before,options).attempted == false)
a.phone.broken = false
assert(Phone.check(a,b) == nil and calls == 0)
assert(Phone.send(a,b,"bogus",options).code == "invalid_message")
assert(Phone.send(a,b,options.positive).code == "invalid_message")
assert(Phone.send(a,b,before,{positive=options.positive}).code == "invalid_message")
options.ack = nil
assert(Phone.send(a,b,before,options).code == "invalid_message")
options.ack = "before.ack.free.sender.Helper"
assert(Phone.send(a,b,before,options).code == "invalid_message")
options.ack = "before.ack.free.sender.Romantic"
a.phone.available = false
local result = Phone.send(a, b, before, options, true)
a.phone.available = true
assert(result.code == "sent" and calls == 1 and result.needs_response and result.can_chat == false)
assert(answer.DtId == "HZoiGameplay_before_free_recipient_Helper")
local prefix = "mod_CustomMobileMessage_MessageData_"
assert(answer.PositiveAnswerStrId == prefix .. answer.DtId .. "_PositiveAnswerStrId")
assert(answer.NormalAnswerStrId == prefix .. answer.DtId .. "_NormalAnswerStrId")
assert(answer.NegativeAnswerStrId == prefix .. answer.DtId .. "_NegativeAnswerStrId")
local senderKey = prefix .. "HZoiGameplay_before_free_recipient_Romantic_"
assert(answer.PositiveReplyStrId == senderKey .. "PositiveAnswerReplyStrId")
assert(answer.NormalReplyStrId == senderKey .. "NormalAnswerReplyStrId")
assert(answer.NegativeReplyStrId == senderKey .. "NegativeAnswerReplyStrId")
assertBlocked("pending")
local incoming = b.phone.history[1].MobileMessageList[1]
assert(incoming.MessageText == text and a.phone.history[2].MobileMessageList[1].MessageText == text)
assert(result.ticket.id == before and Phone.response(a, b, result.ticket) == "pending")
catalogs["ja-jp"] = catalogs["ja-jp"] or {[before] = "また会いたいな。"}
Phone.setLanguage("ja-jp")
assert(Phone.response(a, b, result.ticket) == "pending")
Phone.setLanguage("en-us")
incoming.bNeedResponse = false
assert(Phone.check(a,b) == nil)

local after = "after.send.sofa_handjob.actor.PerfectImprovisation"
openers[after] = openers[after] or 'A "quoted" follow-up…'
local responses = {
    positive = "after.echo.handjob.target.Dreamer",
    normal = "after.ask.handjob.target.Dreamer",
    negative = "after.end.handjob.target.Dreamer",
}
assert(Phone.send(b,a,after,responses).code == "invalid_message")
responses.ack = options.ack
assert(Phone.send(b,a,after,responses).code == "invalid_message")
responses.ack = "after.ack_echo.free.sender.PerfectImprovisation"
assert(Phone.send(b,a,after,responses).code == "invalid_message")
responses.ack = "after.ack_echo.free.sender.Artist"
assert(Phone.send(b,a,"after.send.sofa_handjob.target.Dreamer",responses).code == "invalid_message")
assert(Phone.send(b,a,"after.send.fellatio.actor.plain",responses).code == "invalid_message")
assert(Phone.send(b,a,after,options).code == "invalid_message")
inzoi.FB2ControllerSystem = {IsPossessedHouseholdId = function(h) return h == 42 end}
b.phone.npcOnly = true
b.home = 42
assert(Phone.send(b,a,after,responses).code == "cannot_send")
a.home = 42
assert(Phone.send(b,a,before,options).code == "cannot_send")
b.phone.available = false
assert(Phone.send(b,a,after,responses).code == "cannot_send")
b.phone.available = true
a.phone.blocked = 2
assert(Phone.send(b,a,after,responses).code == "recipient_blocked")
a.phone.blocked = nil
a.phone.available = false
assert(Phone.send(b,a,after,responses).code == "cannot_receive")
a.phone.available = true
local followup = Phone.send(b,a,after,responses)
assert(followup.code == "sent" and followup.household and followup.ticket.post.family == "after" and calls == 2)
b.phone.npcOnly = false
assert(answer.DtId == "HZoiGameplay_after_handjob_target_Dreamer")
for _, branch in ipairs({"Positive", "Normal", "Negative"}) do
    assert(answer[branch .. "AnswerStrId"] == prefix .. answer.DtId .. "_" .. branch .. "AnswerStrId")
    assert(answer[branch .. "ReplyStrId"] == prefix .. "HZoiGameplay_after_free_sender_Artist_"
        .. branch .. "AnswerReplyStrId")
end
local reply = a.phone.history[2].MobileMessageList[2]
assert(reply.MessageText ~= after and reply.MessageText == openers[after])
assert(b.phone.history[1].MobileMessageList[2].MessageText == reply.MessageText)
reply.bNeedResponse, reply.bCanStartNewChat = false, true

-- Pre-existing identical text in both threads cannot prove a second dispatch.
delivery = "delayed"
result = Phone.send(b,a,after)
assert(result.attempted and result.code == "submitted" and not result.sender_seen and not result.recipient_seen)
assert(not answer.DtId and not answer.PositiveAnswerStrId and calls == 3)
delivery = "sender_only"
result = Phone.send(a,b,"before.callback.handjob.actor.Romantic",options)
assert(result.code == "submitted" and result.sender_seen and not result.recipient_seen and not result.ticket and calls == 4)
delivery = "throw"
result = Phone.send(a,b,before)
assert(result.attempted and result.code == "unconfirmed" and result.step == "dispatch" and calls == 5)

-- An existing conversation can contain prior identical openers. Track the
-- specific incoming message and its following answer, never the ACK at the end.
delivery = "both"
local sender, recipient = newPerson(3, 32), newPerson(4, 64)
sender.home, recipient.home = 42, 42
sender.phone.contacts[4], recipient.phone.contacts[3] = true, true
sender.phone.npcOnly, recipient.phone.native = true, true
local inbox, outbox = recipient.phone, sender.phone
local replies = 0
local kinds = inzoi.EB1MobileMessageResponseType
local names = {[kinds.Positive] = "Positive", [kinds.Normal] = "Normal", [kinds.Negative] = "Negative"}
function inbox:SendMessageResponse(from, to, system, kind)
    replies = replies + 1
    assert(self == inbox and from == recipient.id and to == sender.id and system == "None")
    local thread = self.history[to.Value]
    local key = thread.CustomResponse[names[kind] .. "AnswerStrId"]
    assert(key and thread.MobileMessageList[#thread.MobileMessageList].bNeedResponse)
    if self.delayed then return end
    for _, side in ipairs({thread, outbox.history[from.Value]}) do
        local list = side.MobileMessageList
        list[#list].bNeedResponse = false
        list[#list+1] = {MessageText = "", MessageId = key, bIsSend = side == thread}
        -- inZOI inserts a final bubble on every branch, even if its key is missing.
        local ack = thread.CustomResponse[names[kind] .. "ReplyStrId"]
        list[#list+1] = {MessageText = "", MessageId = ack or "", bIsSend = side ~= thread}
    end
end

local function opener()
    outbox.history[4], inbox.history[3] = nil, nil
    local sent = Phone.send(sender, recipient, before, options, "autonomous")
    assert(sent.code == "sent" and sent.household and sent.ticket)
    assert(sent.ticket.index == 1 and sent.ticket.id == before and sent.ticket.template == answer.DtId)
    local thread = inbox.history[3]
    assert(Phone.response(sender, recipient, sent.ticket) == "pending")
    return sent.ticket, thread, thread.MobileMessageList[1]
end

recipient.home = 77
assert(Phone.send(sender, recipient, before, options, "autonomous").code == "cannot_send")
recipient.home = 42
-- Verify both follow-up families use their own ticket and native closing.
local Memory = require("EncounterMemory")
local mutual = {
    positive = "mutual.praise.handjob.actor.Helper",
    normal = "mutual.tease.handjob.actor.Helper",
    negative = "mutual.challenge.handjob.actor.Helper",
    ack = "mutual.ack_praise.free.sender.Dreamer",
}
local fromTarget = "after.send.sofa_handjob.target.TheWorldWentQuiet"
assert(Phone.send(sender, recipient, after, mutual).code == "invalid_message")
assert(Phone.send(sender, recipient, "after.send.fellatio.target.plain", mutual).code == "invalid_message")
for _, topic in ipairs({"Satisfied", "OutOfSync", "UnfinishedMoment", "NowhereToHide", "CouldUseAShower"}) do
    assert(Phone.send(sender, recipient, "after.send.handjob.target." .. topic, mutual).code == "invalid_message")
end
for _, wrong in ipairs({"after.ask.handjob.actor.Helper", "mutual.tease.handjob.actor.Artist",
    "mutual.tease.handjob.target.Helper", "mutual.challenge.handjob.actor.Helper"}) do
    mutual.normal = wrong
    assert(Phone.send(sender, recipient, fromTarget, mutual).code == "invalid_message")
end
mutual.normal = "mutual.tease.handjob.actor.Helper"
mutual.ack = responses.ack
assert(Phone.send(sender, recipient, fromTarget, mutual).code == "invalid_message")

local function checkFollowup(id, choices, template, family, voice)
    for kind, branch in pairs(names) do
        outbox.history[4], inbox.history[3] = nil, nil
        local sent = Phone.send(sender, recipient, id, choices)
        assert(sent.code == "sent" and sent.ticket.post.family==family)
        assert(answer.DtId == template)
        local list = inbox.history[3].MobileMessageList
        assert(#list == 1 and list[1].bNeedResponse)
        inbox:SendMessageResponse(recipient.id, sender.id, "None", kind)
        local expected = prefix .. "HZoiGameplay_" .. family .. "_free_sender_" .. voice .. "_" .. branch .. "AnswerReplyStrId"
        local other = outbox.history[4].MobileMessageList
        assert(#list == 3 and #other == 3 and not list[1].bNeedResponse)
        local branchName = ({Positive=1,Normal=2,Negative=3})[branch]
        assert(Phone.response(sender,recipient,sent.ticket)==require("PostText").slots[family][branchName])
        assert(list[2].MessageId == prefix .. template .. "_" .. branch .. "AnswerStrId")
        assert(list[3].MessageId == expected and not list[3].bIsSend)
        assert(other[3].MessageId == expected and other[3].bIsSend)
    end
end
for _, voice in ipairs({"plain", table.unpack(require("MemoryCatalog").voices)}) do
    responses.ack = Memory.phone("after.ack_echo", voice)
    checkFollowup(after, responses, "HZoiGameplay_after_handjob_target_Dreamer", "after", voice)
    mutual.ack = Memory.phone("mutual.ack_praise", voice)
    checkFollowup(fromTarget, mutual, "HZoiGameplay_mutual_handjob_actor_Helper", "mutual", voice)
end
-- Two fresh sends after the same Challenge must see the native history.
-- Generated text, reply and acknowledgment are three distinct messages.
outbox.history[4], inbox.history[3] = nil,nil
local last
for turn=1,4 do
    local sent=Phone.send(sender,recipient,fromTarget,mutual)
    assert(sent.ticket and sent.ticket.post.streak==math.min(turn-1,3))
    if turn>1 then assert(sent.ticket.post.previous=="challenge") end
    assert(answer.NegativeReplyStrId~=last)
    last=answer.NegativeReplyStrId
    assert(Phone.response(sender,recipient,sent.ticket,"challenge")=="submitted")
    assert(Phone.response(sender,recipient,sent.ticket)=="challenge")
end
for choice, kind in pairs({yes = kinds.Positive, later = kinds.Normal, no = kinds.Negative}) do
    local ticket, thread = opener()
    local prev = replies
    local status = Phone.response(sender, recipient, ticket, choice)
    assert(status == "submitted" or status == choice, tostring(status))
    assert(thread.MobileMessageList[2].MessageId == answer[names[kind] .. "AnswerStrId"])
    local expected = senderKey .. names[kind] .. "AnswerReplyStrId"
    local received = thread.MobileMessageList[3]
    local sent = outbox.history[4].MobileMessageList[3]
    assert(received.MessageId == expected and not received.bIsSend)
    assert(sent.MessageId == expected and sent.bIsSend)
    assert(Phone.response(sender, recipient, ticket) == choice)
    Phone.response(sender, recipient, ticket, "yes")
    assert(replies == prev + 1, "An existing answer must never be sent again")
end

-- At capacity inZOI drops one old entry for the answer, then another for
-- the closing line. Test both snapshots and an identical replacement text.
for choice, kind in pairs({yes = kinds.Positive, later = kinds.Normal, no = kinds.Negative}) do
    opener()
    for _, side in ipairs({inbox.history[3], outbox.history[4]}) do
        side.MobileMessageList = {}
        for i=1,29 do side.MobileMessageList[i] = {MessageId="", TimeStamp={Ticks=-i}} end
    end
    local sent = Phone.send(sender, recipient, before, options, "autonomous")
    local current = sent.ticket
    assert(current.index == 30 and current.stamp)
    local list = inbox.history[3].MobileMessageList
    assert(Phone.response(sender, recipient, current) == "pending")
    inbox:SendMessageResponse(recipient.id, sender.id, "None", kind)
    -- Paused phones can give all three entries exactly the same timestamp.
    -- In both eviction snapshots an answer or closing now sits at ticket.index.
    list[#list-1].TimeStamp = {Ticks=current.stamp}
    list[#list].TimeStamp = {Ticks=current.stamp}
    local final = table.remove(list)
    table.remove(list,1)
    assert(#list == 30 and Phone.response(sender, recipient, current) == choice)
    table.remove(list,1)
    table.insert(list,final)
    assert(#list == 30 and Phone.response(sender, recipient, current) == choice)
    list[28].TimeStamp = {Ticks=current.stamp+1}
    assert(Phone.response(sender, recipient, current) == "stale")
end

catalogs["ko-kr"] = catalogs["ko-kr"] or {[before] = "우리 또 만날까?"}
catalogs["zh-cn"] = catalogs["zh-cn"] or {[before] = "晚点见个面？"}
catalogs["ru-ru"] = catalogs["ru-ru"] or {[before] = "Может, увидимся?"}
catalogs["zh-tw"] = catalogs["zh-tw"] or {[before] = "還想再見你。"}
for locale, lines in pairs(catalogs) do
    Phone.setLanguage(locale)
    local localized, _, first = opener()
    assert(first.MessageText == (lines[before] or text), locale)
    Phone.setLanguage("en-us")
    assert(Phone.response(sender, recipient, localized) == "pending")
end
-- A language with some translated openers still falls back per missing ID.
local traditional = catalogs["zh-tw"]
catalogs["zh-tw"] = {[after] = "還記得那天嗎？"}
Phone.setLanguage("zh-tw")
local fallback, _, first = opener()
assert(first.MessageText == text)
Phone.setLanguage("ja-jp")
assert(Phone.response(sender, recipient, fallback) == "pending")
Phone.setLanguage("en-us")
catalogs["zh-tw"] = traditional
local ticket, thread = opener()
inbox:SendMessageResponse(recipient.id, sender.id, "None", kinds.Negative)
assert(Phone.response(sender, recipient, ticket) == "no", "Detect a reply made through the native UI")
local again = Phone.send(sender, recipient, before, options, true)
assert(again.ticket.index == 4 and Phone.response(sender, recipient, again.ticket) == "pending")
assert(Phone.response(sender, recipient, ticket) == "no", "A later identical opener cannot steal an earlier answer")
-- Replace the real answer with a lookalike from another template and an ACK.
thread.MobileMessageList[2].MessageId = "mod_CustomMobileMessage_MessageData_Another_PositiveAnswerStrId"
thread.MobileMessageList[3].MessageId = answer.PositiveReplyStrId
assert(Phone.response(sender, recipient, ticket) == "stale")
local msg
ticket, thread, msg = opener()
local prev = replies
inbox.blocked = 3
assert(Phone.response(sender, recipient, ticket, "yes") == "blocked")
inbox.blocked = nil
recipient.allowed = false
assert(Phone.response(sender, recipient, ticket, "yes") == "blocked")
recipient.allowed = true
thread.ResponseDueTicks = 100
assert(Phone.response(sender, recipient, ticket, "yes") == "stale")
thread.ResponseDueTicks = -1
msg.bIsIgnored = true
assert(Phone.response(sender, recipient, ticket, "yes") == "stale")
msg.bIsIgnored = false
thread.CustomResponse = {DtId = "Other"}
assert(Phone.response(sender, recipient, ticket, "yes") == "stale")
thread.CustomResponse = msg.CustomResponse
msg.MessageText = before -- A matching ID is not a matching displayed message.
assert(Phone.response(sender, recipient, ticket, "yes") == "stale")
msg.MessageText = text
thread.MobileMessageList[2] = {MessageText = "unrelated", MessageId = "other", bNeedResponse = true, bIsSend = false}
assert(Phone.response(sender, recipient, ticket, "yes") == "stale")
assert(replies == prev, "Do not answer blocked, native-timed, ignored or displaced requests")
ticket = opener()
inbox.delayed = true
assert(Phone.response(sender, recipient, ticket, "yes") == "submitted")
assert(replies == prev + 1 and Phone.response(sender, recipient, ticket) == "pending")
print("Player replies, autonomous replies, terminal markers and stale phone conversations passed.")
print("Phone contacts, eligibility, reply IDs, opposite roles, pending threads and one-shot delivery passed.")
