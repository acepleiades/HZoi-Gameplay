local WitnessTrace = require("WitnessTraceBridge")
local Json = require("SceneZOIAddon.Json")
local Localization = require("Localization")
local History = require("GameplayHistory")
local M = {context = nil}
local nativeInvitations = {
    HZoiGameplay_SelectVenue = true,
    HZoiGameplay_QueuedFurniture = true,
    HZoiGameplay_FindVenue = true,
}
local textNotices = {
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
}
local notices = {
    picker_unavailable = "The partner picker could not open.",
    picker_busy = "Close the open picker before choosing a partner.",
    busy = "An HZoi invitation is already in progress.",
    failed = "Could not finish the invitation.",
    furniture_unavailable = "That furniture is occupied or unavailable.",
    sofa_unavailable = "The selected sofa seats are occupied or unavailable.",
    sofa_walk_failed = "Both Zois need a clear path to the selected sofa seats.",
    shower_unavailable = "The selected shower booth is occupied or unavailable.",
    shower_walk_failed = "Both Zois need a clear path to the selected shower booth.",
    ground_unavailable = "Choose a walkable spot for the encounter.",
    ground_click_missing = "Could not read the selected ground spot. Open the ground menu and try again.",
    ground_walk_failed = "Both Zois need a clear path and room to stand at the selected spot.",
    initiator_not_controlled = "Select the Zoi who sent the invitation first.",
    partner_ineligible = "No eligible partner was selected.",
    no_eligible_partners = "No eligible partners are available.",
    mood_blocked = "Your Zoi cannot ask in this mood.",
    arrival_privacy_denied = "They need more privacy.",
    no_matching_scenes = "No scenes were found for these Zois at this spot.",
    no_reachable_venue = "No suitable place is available.",
    goal_unreachable = "No scenes at this spot can complete the goals for this pair.",
    not_eligible = "These Zois cannot use Set the Mood right now.",
    participant_busy = "One of the Zois is already in a SceneZOI session. Try again afterward.",
    queue_failed = "The invitation could not be added to the action queue.",
    required_stage_unavailable = "An activity needed for this encounter is unavailable.",
    session_already_running = "End the current SceneZOI session before starting another.",
    social_event_interrupted = "An event interrupted the invitation. Try again when both Zois are free.",
    social_event_busy = "One or both Zois have event duties. Try again when both are free.",
    social_event_group = "This invitation could interrupt a group activity.",
    social_event_scripted = "Pause Scripted Actions in the event panel and wait for both Zois to finish their current actions.",
    timeout = "The invitation took too long. Check the Zois' action queues and try again.",
    transport_timeout = "SceneZOI did not respond. Check that it is installed and enabled.",
    unsupported_venue = "SceneZOI could not find a supported venue here.",
    update_scenezoi = "Update SceneZOI to use HZoi Gameplay.",
    walk_cancelled = "The walk to the venue was canceled.",
    walk_failed = "Both Zois need a clear path to the selected bed.",
}

function M.on_begin(self, component)
    self.actor = component:GetOwner()
    if not M.context then M.context = self.actor end
end

function M.on_tick(self, component)
    if not M.context then M.on_begin(self, component) end
end

local function noticeRecipients(actor)
    if not actor then return end
    local controller = UE.UGameplayStatics.GetPlayerController(actor, 0)
    local controlledId = controller and controller:GetCharacterEntityId()
    return actor:GetEntityId().Value, controlledId and controlledId.Value
end

local function showNotice(actor, code, blockedBag)
    local ok, recipient, controlled = pcall(noticeRecipients, actor)
    if not ok then recipient, controlled = nil, nil end
    local info = {recipient = recipient, controlled = controlled, blocked_bag = blockedBag,
        code = notices[code] and code or "failed"}
    -- The player can switch Zois while a notice is in transit.
    if (code == "arrival_privacy_denied" or code == "session_already_running")
        and (not controlled or recipient ~= controlled) then
        info.status = "suppressed"
    else
        local message = Localization.text(notices[info.code])
        local sent = inzoi.cli.execute("toast.show immediate=true message=" .. Json.encode(message))
        info.status = sent == false and "failed" or "sent"
    end
    History.client("client_notice", info)
end

function M.on_lua_message(self, component, kind, content)
    if kind == History.MESSAGE then return History.receive(content) end
    if kind == "HZoiGameplay.WritingLocaleAck" then
        M.writingLanguage = content
        History.client("writing_locale", {language = content})
        return
    end
    if kind == "HZoiGameplay.TextStatus" then
        local ok, recipient, controlled = pcall(noticeRecipients, self.actor)
        local status = type(content) == "string" and content:match("^preview%.text%.([%w_]+)$")
        if ok and controlled and controlled == recipient and status then
            local message = Localization.text(textNotices[status] or "Couldn’t send the text.")
            inzoi.cli.execute("toast.show immediate=true message=" .. Json.encode(message))
        end
        return
    end
    if kind == "HZoiGameplay.WitnessTrace" then
        if self.actor then WitnessTrace.reply(self.actor, content) end
        return
    end
    if kind == "SceneZOI.InteractionBlocked" then
        if nativeInvitations[content] then
            showNotice(self.actor, "session_already_running", content)
        end
        return
    end
    if kind == "HZoiGameplay.Notice" then
        showNotice(self.actor, content)
    end
end

function M.on_end(self)
    if M.context == self.actor then M.context = nil end
    self.actor = nil
end

return M
