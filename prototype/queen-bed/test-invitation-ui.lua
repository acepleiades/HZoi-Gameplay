-- Run from prototype/queen-bed.
local source = "HZoiGameplay_4BD2AC16/lua/B1/"
local initiator, partner, bystander = {Value = 1}, {Value = 2}, {Value = 3}
local controlled, toasts = initiator, {}
local actor = {GetEntityId = function() return initiator end}
local controller = {GetCharacterEntityId = function() return controlled end}

package.loaded.WitnessTraceBridge = {}
package.loaded.Localization = {text = function(message) return message end}
UE = {
    UGameplayStatics = {GetPlayerController = function(context, index)
        assert(context == actor and index == 0)
        return controller
    end},
}
inzoi = {cli = {execute = function(command) toasts[#toasts + 1] = command end}}

local UI = assert(loadfile(source .. "Components/InvitationUI.lua"))()
local state = {actor = actor}
local function deliver(code)
    UI.on_lua_message(state, nil, "HZoiGameplay.Notice", code)
end

deliver("arrival_privacy_denied")
assert(#toasts == 1 and toasts[1]:match("They need more privacy%."))

controlled = partner
deliver("arrival_privacy_denied")
assert(#toasts == 1, "Switching to the partner before delivery must suppress the privacy toast")
controlled = bystander
deliver("arrival_privacy_denied")
assert(#toasts == 1, "Switching to a bystander before delivery must suppress the privacy toast")
controlled = nil
deliver("arrival_privacy_denied")
assert(#toasts == 1, "A transition without an active character must suppress the privacy toast")

controlled = initiator
deliver("session_already_running")
assert(#toasts == 2 and toasts[2]:match("End the current SceneZOI session"))
controlled = bystander
deliver("session_already_running")
assert(#toasts == 2, "Do not show a delayed active session notice for another Zoi")

controlled = initiator
for _, bag in ipairs({"HZoiGameplay_SelectVenue", "HZoiGameplay_QueuedFurniture", "HZoiGameplay_FindVenue"}) do
    local before = #toasts
    UI.on_lua_message(state, nil, "SceneZOI.InteractionBlocked", bag)
    assert(#toasts == before + 1 and toasts[#toasts]:match("End the current SceneZOI session"))
end
UI.on_lua_message(state, nil, "SceneZOI.InteractionBlocked", "ClickMove_Self")
controlled = bystander
UI.on_lua_message(state, nil, "SceneZOI.InteractionBlocked", "HZoiGameplay_QueuedFurniture")
assert(#toasts == 5, "Only owned actions from the controlled Zoi should show a session toast")

controlled = initiator
for _, notice in ipairs({
    {"no_eligible_partners", "No eligible partners are available."},
    {"picker_busy", "Close the open picker before choosing a partner."},
    {"picker_unavailable", "The partner picker could not open."},
    {"social_event_interrupted", "An event interrupted the invitation. Try again when both Zois are free."},
    {"social_event_busy", "One or both Zois have event duties. Try again when both are free."},
    {"social_event_group", "This invitation could interrupt a group activity."},
    {"social_event_scripted", "Pause Scripted Actions in the event panel and wait for both Zois to finish their current actions."},
}) do
    local before = #toasts
    deliver(notice[1])
    assert(#toasts == before + 1, notice[1])
    assert(toasts[#toasts] == "toast.show immediate=true message=" .. string.format('%q', notice[2]))
end

local function textStatus(status)
    UI.on_lua_message(state, nil, "HZoiGameplay.TextStatus", "preview.text." .. status)
end
local before = #toasts
controlled = bystander
textStatus("sent")
controlled = initiator
textStatus("unknown status")
assert(#toasts == before, "Suppress delayed text notices for other Zois and malformed payloads")
local messages = require("Translations")["ja-jp"]
package.loaded.Localization.text = function(key) return assert(messages[key]) end
for status, label in pairs({
    sent = "Text sent.",
    submitted = "Delivery unconfirmed. Check Messages before sending again.",
    unconfirmed = "Delivery unconfirmed. Check Messages before sending again.",
    relationship = "These Zois can’t flirt by text right now.",
    sender_no_contact = "These Zois need each other’s phone numbers.",
    recipient_no_contact = "These Zois need each other’s phone numbers.",
    sender_blocked = "One of these Zois has blocked the other.",
    recipient_blocked = "One of these Zois has blocked the other.",
    sender_waiting = "This conversation is waiting for a reply.",
    recipient_waiting = "This conversation is waiting for a reply.",
    pending = "This conversation is waiting for a reply.",
    cannot_receive = "This Zoi can’t receive texts right now.",
    unavailable = "Couldn’t send the text.",
    unknown_thread = "Couldn’t send the text.",
}) do
    before = #toasts
    textStatus(status)
    assert(#toasts == before + 1 and toasts[#toasts]:find(messages[label], 1, true), status)
end

print("Privacy, picker and localized text notices follow the initiating Zoi at receipt time.")
