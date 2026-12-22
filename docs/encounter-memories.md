# Encounter memories, messages and witness reactions

**Design proposal and to-do list** · Based on HZoi Gameplay 1.6.0,
SceneZOI 1.15.0, HZoi 1.9.0 and inZOI ModKit build 17819.
These are proposed features. The native data and Lua bindings below have
been inspected. The new behavior still needs a packaged game test.

## What should the Zois remember?

Two sexual partners have an HZoi Gameplay encounter in the sofa. One gives the other a handjob.
They change positions, then the player returns to HZoi Sofa Idle and
chooses **Exit**. If we write the Relationship Log entry using only the
last scene, both Zois will remember sitting on the sofa together.

The [HZoi sofa handjob scene][sofa] gives us a much better one. The
female Zoi gives the male Zoi a handjob (`handjob`), he holds her waist
(`holding_waist`), and they look each other in the eye (`eye_contact`).
Here’s how those details could appear in each Zoi’s Relationship Log,
in speech bubbles during the handjob and in texts afterward.

| When | Example copy |
| --- | --- |
| Her Relationship Log | “He held my waist while I gave him a handjob on the sofa.” |
| His Relationship Log | “She looked me in the eye as she gave me a handjob on the sofa.” |
| Her speech bubble during HZoi Sofa Handjob | “Keep looking at me.” |
| His text after the encounter | “I keep thinking about that handjob on the sofa. I could barely look away.” |
| His text before their next encounter | “I want you on that sofa again tonight. This time, let me return the favor.” |

Write both Relationship Log entries from the same scene. If a pack
declares `handjob` without `holding_waist`, leave the waist hold out of
her entry. If it omits `eye_contact`, leave eye contact out of his.
Use speech bubbles and follow-up texts occasionally so players don’t
see the same exchange five times. Writers can change the lines without
changing how HZoi Gameplay decides who did what.

## Implementation order

| Order | Work item | What we already have | First proof |
| --- | --- | --- | --- |
| 1 | [Witness flinch](#1-reuse-the-bathroom-witness-animation) | Exact native reaction and a first-sighting callback | One flinch, then the existing choice to stay or leave |
| 2 | [Relationship Log](#2-write-one-memory-from-two-points-of-view) | SceneZOI playback history and Pregnancy's tested native writer | Two perspectives on one real action, still present after reload |
| 3 | [In-scene speech](#3-let-the-participants-speak) | Gameplay already queues witness reactions | One timely remark that yields to a protection conversation |
| 4 | [Texts and sexting](#4-send-messages-through-the-phone) | Native message bindings and branching post-date messages | A normal two-Zoi thread that still accepts ordinary messages |

We can release the witness animation independently. Test phone delivery
before writing the full sexting dialogue. For the other three features,
HZoi Gameplay can read the actions, roles and tags that SceneZOI already
exposes. Use the current scene for speech bubbles and the encounter’s
playback history for memories and texts. Other content packs can supply
the same actions. This design requires no new scene fields, HZoi dependency,
SceneZOI changes or in-game text generation.

## 1. Reuse the bathroom witness animation

When a Zoi walks in on two Zois having sex, play the same startled
animation inZOI uses when someone opens a bathroom door and sees another
Zoi using the toilet. We want the animation of the Zoi **entering** the
bathroom. These ModKit rows show how inZOI triggers it.

| Table | Row | What it does |
| --- | --- | --- |
| `Howling` | `Howling_Use_Toilet_MoveAway` | Starts the bathroom witness response |
| `HowlingEffect` | `Effect_Howling_Use_Toilet_MoveAway` | Routes the reaction to the witness |
| `InteractionBag` | `Next_Self_Surprised_02` | Plays the surprise interaction, then chains to `Next_Self_MoveAway` |
| `Interaction` | `Next_Self_Surprised_02` | Runs `Next_Self_Surprised` |
| `Action_Interaction` | `Next_Self_Surprised` | `RotateTo`, then `PlayAnim` with `S1 = Self_Surprised` |
| `AnimCharacter_Interaction` | `Self_Surprised` | Standing, both hands. The two animation tracks use `ANIM_F_GetSurprised_Interaction_Montage` and `ANIM_M_GetSurprised_Interaction_Montage` |

The next bag runs `RunAway` with `F1 = 250`. The accompanying
`Script_Howling.Script_Effect_Howling_Use_Toilet_MoveAway` also adds
`Emotion_Surprised_By_Toilet`. Both would interfere with [our witness
rules][witness-rules]. The similarly named `InteractionBag_Hide.Self_Surprised`
belongs to another reaction.

- [ ] Append a Gameplay-owned reaction bag such as
  `HZoiGameplay_WitnessStartled` to [the native patches][patches]. First try
  referencing the stock **interaction** from this bag without a next bag,
  scripts, group propagation or a player menu entry. Target the participant
  the witness saw. Check where `RotateTo` points. If it turns the witness
  unnaturally, give the mod its own interaction and action containing only
  the native, wait-for-finish `PlayAnim` step. Reference the installed animation.
- [ ] Keep [WitnessPolicy][policy] as the sole judge of a first sighting.
  In [VenueInvite][invite] call the reaction from `onOrdinarySighting` after
  the moodlet and **before** the `not shouldWalkAway` return. A witness
  in the `Close` pool can flinch and stay. Exclude arrival chatter, failed privacy
  checks, ghosts and repeated traces. Leave official partners to
  [NativeAffair][affair] so inZOI plays its cheating reaction only once.
- [ ] For the first build, play the animation only for an idle, standing
  witness outside the player’s control with an empty queue, no other encounter and no pending reaction.
  Check `FB2PostureComponent:IsStanding()` and the same interaction checks as
  [WitnessNative.walkAway][native]. Never clear a queue or interrupt a
  player command. If animation is unavailable, keep today's behavior.
- [ ] Register one pending reaction per witness **before** calling
  `FB2InteractionComponent:AddInteractionQueueByParam` with play reason
  `Reaction` and no front insertion. The call returns a
  status such as `EB1AddInteractionQueueResult.Success`. Collect the queue
  ID separately. Handle synchronous starts as [PartnerWait][wait] does.
  Route the new bag at the top of
  `onNativeEvent` using the witness ID, bag, expected target and queue ID
  when supplied. Look up missing queue IDs via `InteractionQueue` or
  `GetCurrentInteractionQueueId()`. Keep the owning session token locally.
  Never let a later encounter consume an ambiguous callback.
- [ ] On a matched start and finish, recheck the witness next tick. Call
  `walkAway` once only if the original vote requested it and the witness
  is still free. A definite enqueue refusal can fall back immediately.
  Drop deferred work on interruption, timeout, possession, unload or
  world reset. An empty queue cannot confirm the animation played. A session stop or
  affair consequence must never wait for the flinch.

**Acceptance test.** Compare the stock bathroom walk-in and the new reaction
side by side. Check facing, foot sliding and return to idle. Try an ordinary
witness below 30 Romance, one at 30–59, and one at 60 or above. Use the
higher of the witness’s two Romance scores with the participants.
Only the first two should try to leave. Repeat with a seated witness, a
queued player command, an official partner, a closed door, and two sessions
seen by one witness. Confirm no toilet moodlet, double retreat or stuck
action. The current `witness_surprised` diagnostic only confirms a moodlet
request. Record animation queued, started, finished or skipped separately.

## 2. Write one memory from two points of view

### Collect facts once

- [ ] Add a small `EncounterMemory.lua` module beside [EncounterLedger][ledger].
  In `observeSession`, consume only snapshots accepted by `Ledger.observe`.
  Scope the record to the current host instance, client, start request,
  session and verified pair. Include **Have Sex**, **Have Sex Here** and
  autonomous invitations. Switching the controlled Zoi changes neither role.
  A debug start or another mod's session is outside this first version.
- [ ] On a current playing snapshot, use [Client.roles and Client.actions][sdk]
  to resolve roles to participant IDs. Keep the scene's `tags` and each
  role's `participant_tags` separately. Cache only useful details by node
  for the current encounter. The action history omits tags. An old reply
  must never replace the live scene used for speech.
- [ ] When the encounter ends, read `snapshot.result_facts` before `release(attempt)`.
  `Ledger.finish` returns a smaller result that omits the scene history.
  Use [SceneZOI's recorded facts][facts] as follows.

| Evidence | Rule |
| --- | --- |
| `played_scenes` | First 64 distinct nodes actually sampled, with up to 16 directed actions apiece. Resolve their role names using the verified roster. |
| `visited_scenes` | Last 128 visits. Join on `node_id`, include repeat visits and ignore zero-duration entries. A new outfit revision alone does not start another visit. |
| Live tags and venue | Attach details only to the matching node and roles. Use the confirmed venue, never a rejected candidate or the scene label. |
| `task_completed` and the ledger | Only mention an orgasm during a particular act if we observed the corresponding Excitement completion during that visit. A session total cannot tell us which act it happened during. |

### Pick a moment the pair actually shared

1. Identify the sexual act and who did it to whom. Look up each action in
   `attempt.actionDefinitions` from `get_definitions`, as
   [WitnessPolicy.actionPairs][policy] does. That helper filters out
   general actions. Keep the full list too, so we can pair `handjob` with
   `holding_waist` in the same scene. A hug, a hold, the scene rating or
   a planned stage alone cannot tell us which sexual act took place.
   Match the text to the action ID, regardless of the scene ID or menu title.
2. Count each combination of action type, actor and target once per visit.
   In [HZoi Sofa Rear Sex][rear], both Zois perform `vaginal_sex`. The
   two entries have the same actor and target but different performers.
   Keep both performers and count one act. Track who invited whom and who
   speaks separately. A waist hold or eye contact from a different scene
   cannot supply details for this one.
3. Start with a two-second minimum per visit using `playing_seconds`, or
   a directly observed matching completion. Among eligible moments, prefer
   a reliably linked completion, then the longest total sampled time for
   the act, then the latest qualifying visit. Cap each visit's contribution
   at 30 seconds so one long manual loop needn't dominate. Break remaining
   ties by stable action ID. These are tuning proposals.
4. Select **once** for both viewpoints. Fall back from a specific act plus
   detail to the act alone. If `history_truncated` is true, use only the
   surviving, matched evidence. Skip an entry when there is no reliable
   match. An animation alone cannot tell us whether either Zoi had an
   orgasm, enjoyed the encounter, used a condom, became pregnant or
   changed their feelings about their partner.

**Example test.** Play HZoi Sofa Handjob for eight seconds, switch to
HZoi Sofa Rear Sex for half a second, then exit from HZoi Sofa Idle.
Both Relationship Log entries should describe the handjob. Repeat with
the other Zoi initiating the encounter. The same Zoi should still give
the handjob. If the player exits before either activity plays, neither
Zoi should get an entry.

### Commit the memory to inZOI

- [ ] Use the existing `result.apply_outcome` branch after scoring
  and before release. The branch checks for a started encounter, complete
  task counts and cleanup. Require sampled playback separately. The branch
  also accepts Gameplay’s own witness stops. If a witness ended the
  encounter, use an entry that mentions the interruption when available
  and skip flirtatious follow-up texts. Skip failed starts, technical exits and unverified
  results. Keep this write independent of whether either Zoi earned points.
- [ ] Follow Pregnancy's [NativeStory.remember][story] and
  [Aftermath][aftermath]. Create HZoi Gameplay's own
  `RelationshipRecord_patch.json` rows with `bIsImportant = false` and a
  single `DataList` entry with `ListKey = "1"` and a localized `DescTextId`
  per perspective. One row per meaning keeps the two accounts consistent.
  The record ID selects authored text. The call accepts no free-text
  argument.
- [ ] Resolve the loaded owner and partner entity ID. Call
  `owner:GetComponent(inzoi.EB2ComponentType.Relationship)`, then call
  `relationship:TryAddRelationshipRecordData(partnerId, recordId)` once
  per direction under separate protected calls. Mark each direction
  attempted before dispatch. Record true, false or error separately.
  Never repeat a successful side, retry an uncertain write or let a failed
  write cancel cleanup. Keep only bounded in-memory duplicate guards.
  The game's Relationship Log owns persistence.

**Acceptance test.** Inspect both profiles under **Relationships → partner
profile → Relationship Log**, then save and reload. Verify the two accounts,
no third-party entry, no Milestone and no second score change. Repeat the
same act in a fresh session to learn how inZOI treats repeated record IDs.
Compare `FindRelationshipRecordData(partnerId).NormalTextRecordDataArray`
with the UI. A row ID alone cannot identify an encounter.
Test one unavailable owner, a duplicate terminal event, recovery through
`get_session_result` and two overlapping sessions. Pregnancy has already
[verified the two-direction save path][preg-test] for its own rows.

## 3. Let the participants speak

If the female Zoi says “Keep looking at me” during HZoi Sofa Handjob,
the line depends on the scene’s `eye_contact` tag. If the player switches
to HZoi Sofa Rear Sex before she speaks, discard the line. The handjob
can still appear in the Relationship Log after the encounter.

- [ ] Move speech submission out of the witness-trace reply branch in
  [VenueInvite][invite]. Today that branch installs `record.queueSpeech`
  at priority 50 and all `speech-*` failures are labeled as witness errors.
  Create a shared helper when playback is confirmed, with separate keys,
  request IDs and diagnostics for witness and participant speech.
- [ ] Require `result.features.session_speech == 1` from `get_version`,
  a focused playing session, a running game clock and a
  matching live action. Use the existing observation stream. For a first
  trial, wait for three seconds of observed playback in the same visit,
  allow one opportunity per visit and leave at least 20 unpaused seconds
  between exchanges. Cap ambient speech at two exchanges per session.
  Never replay missed lines on focus return.
- [ ] Submit one `queue_speech` request with `session_id`, current
  `revision`, a stable occurrence `key`, `priority = 10`, `expires_in = 4`
  and one or two `lines`. Each line carries `speaker_id`, `target_id`,
  `row`, `text_table` and `text_key` as in [EncounterWitness][witness].
  Put a reply in the same request. Omit task holds and handoff. Skip the
  remark if the feature is missing or the queue rejects it.
- [ ] Keep witness reactions at 50 and Pregnancy decisions at 100.
  [SceneZOI's speech queue][speech] can let an active ambient line finish
  up to 4.5 seconds before yielding. Avoid starting chatter during an
  observed decision or a walk-in. Never stall tasks, Auto or Exit.
- [ ] Route `speech_changed` separately in the SDK event callback.
  Keep `speech_changed` in the event filter if replacing the default
  wildcard subscription. [Speech.lua][speech-code] sends a ticket update
  without the original start request ID. The current `forRequest(event.request_id)` path can
  miss it. Register the session and key before dispatch, then correlate by
  host, session, key and ticket. Keep the same client and carrier for
  `get_speech` or `cancel_speech`. Only `line_index` advancing establishes
  native dispatch. An accepted ticket alone does not.

**Acceptance test.** Trigger a speech bubble during HZoi Sofa Handjob
with no witnesses present. Then queue that line alongside both a witness and a Pregnancy decision. Check
priority, uninterrupted replies, pause and fast-forward. Switch focus, change
stage, take over manually and exit while a line is pending. No orphaned reply,
task hold or speech from a previous session should survive.

## 4. Send messages through the phone

### First prove delivery

Test two ways to send texts through inZOI’s phone. First send a single
message. Then try a message with three replies, using the game’s post-date
texts as a reference. Neither route has been tested in a packaged HZoi
Gameplay build. Use two Zois who have each other’s number and a third
household member who should receive nothing. Start with a unique test
sentence so a misdirected message is easy to spot.

- [ ] **Plain message.** Obtain the proposed sender's B2
  `inzoi.EB2ComponentType.MobileMessage` component. Probe the following
  binding with real `FB1EntityId` values. Verify which owner must issue the
  call and whether a blank response structure leaves the thread free.

  ```lua
  local response = inzoi.FB1MobileMessageCustomResponse()
  response.ResponseTimeout = -1
  messages:SendCustomMessagePlainText(senderId, receiverId, localizedText, response)
  ```

  The exported message argument is `FText`, exposed as a Lua string.
  Omitted parameters default to no system sender and a required phone
  number. A timeout of −1 means no timeout. Check the reply flags rather
  than assuming this disables replies. Leave answer IDs, rewards, scripts
  and schedule overrides empty. The method returns no delivery result.
  Use the native phone thread to check delivery. The mod bridge
  `inzoi.message.send_to_client` only transports data between mod scripts.

- [ ] **Verify both sides.** Compare `GetMessageList().MobileMessageListMap`
  before and after sending. Inspect the other Zoi's entry and its ordered
  `MobileMessageList`. Look for one new `MessageId` per thread, correct
  `bIsSend` direction, text, unread state and notification. Verify
  `bNeedResponse`, `bNeedResponseReply` and `bCanStartNewChat` in the UI.
  Open the phone, respond to an ordinary message, switch Zois, save and
  reload. No third-party or system conversation should change. If delivery
  is uncertain, record that and do not send again.

- [ ] **Interactive thread.** Inspect
  `CustomMobileMessage.DateEnd_BestScore_ReceiveMessage_01` for the layout
  of a message, three response buttons, answers and follow-ups. Its
  `MobileMessageParties.Date_Target` searches for a tagged date partner.
  Its `MobileMessageReward.Romance` changes the score by +5, +1 or −5.
  Borrow only the structure.

  Prototype a separate `MobileMessageParties` row with sender `Self` and
  receiver `Target` from `EB1MobileMessageBaseObject`. Bind those IDs in
  `FB2ScriptContext`, set `FB1Execute.Command` to
  `inzoi.EB1ExecuteType.CustomMobileMessage`, set `S1` to our row ID and try
  `inzoi.FB2Script_System.Execute_CustomMobileMessage(context, command)`.
  [EncounterRelationship][relationship] already builds a similar context.
  Keep the phone requirement. Leave rewards, appointments and additional
  scripts out. Verify a reply goes to the right sender even when the
  controlled Zoi or the recipient's date is somebody else. For a
  player-initiated phone menu option, separately investigate
  `MobileMessageSend` and its answer pools.

### When should a Zoi text?

Let the player send a sext to a romantic partner. For example,
“I want you to go down on me tonight. Interested?” could lead to
“Yes. Come over later”, “Let’s talk when I get home” or “Not tonight”.
The first answer expresses interest only. Meeting and accepting an
invitation still happen through normal gameplay.

| Opportunity | Proposed trigger | What the message can say |
| --- | --- | --- |
| Before | The player sends a sext to a romantic partner. Later, try occasional autonomous flirting between established partners who are apart. | Express a wish or refer to a verified earlier memory. Never claim a future encounter will happen. |
| After | A qualifying encounter ends normally and the pair separate. Start with one possible follow-up 30–90 in-game minutes later, expiring after six hours. | Mention the handjob on the sofa or another act the pair actually performed. Vary the tone using the sender's own outcome and traits. |
| Interrupted | A confirmed walk-in stopped the encounter. | Initially suppress sexting. A later text could ask “Are you okay after we got caught?” without naming the witness. |

- [ ] Keep texting separate from starting an encounter. A positive reply
  can continue the flirting. A neutral reply can change the subject.
  A negative reply or silence ends the exchange. Never accept an invitation,
  move either Zoi or spend an encounter cooldown on the player's behalf.
- [ ] Recheck both identities, current relationship, willingness to exchange
  intimate messages and phone availability at dispatch. Keep sexting opt-in for both
  partners. Check autonomy settings before a Zoi initiates a text. Check `HasContact`, `IsBlockingContact` and
  `IsWaitingReply` on both sides, plus `CanSendMessage(senderId)` and
  `CanReceiveMobilMessage(receiverId)` (native spelling). Preserve any pending
  native response or appointment. Drop the send if the state is unknown.
  Test what happens if one Zoi blocks the other, leaves a date request
  unanswered or ends the relationship before the text is due. In each
  case, discard the scheduled sext.
- [ ] Use [NpcInitiative's clock][initiative],
  `inzoi.FB2TimeManager.StaticGetCurrentTicks()` with 600,000,000 ticks per
  game minute. Keep a bounded list of due items keyed by the unordered
  pair, with explicit sender and recipient IDs. Use at most one pending
  message per pair and a proposed one-day autonomous texting cooldown.
  Check due items in `VenueInvite.tick` while the simulation runs. Never scan every contact
  each frame or retain live character objects after an encounter.
- [ ] Replace stale drafts after a newer encounter. Drop unsent items on
  host change, clock rewind, world teardown or expiry. Keep the last
  verified moment per pair in a bounded cache for callbacks. Clear it
  on reload and omit “again” if that evidence is gone. For the first build
  only native records and delivered messages persist. Reloading must never
  reconstruct a draft from diagnostic logs. If neither route produces a
  safe native conversation, defer texting and ship the other features.

## Writing and release checklist

- [ ] Give each meaning a stable ID, channel, speaker perspective, required
  directed actions, optional matching tags, venue and tone. For example,
  `sofa.handjob.giver.waist` needs a handjob and the reverse waist hold
  in the same visit. Keep separate complete sentences for the log, phone
  and speech. Let writers change the copy without touching Lua. Only use
  pronouns supported by the selected text variant. Provide neutral wording
  otherwise. Start with a few well-tested combinations.
- [ ] Give writers a worksheet with one row per meaning and viewpoint.
  Lock the evidence columns and let them edit just the line and its
  translations. Include a short “do not assume” note. For HZoi Sofa Handjob,
  the writer can mention the handjob, waist hold and sofa. The scene’s
  actions alone cannot tell us whether he had an orgasm. Test by swapping the wording without changing the selected
  moment, direction, cooldown or native record ID.
- [ ] Test a second pack using completely different node IDs. For
  [HZoi Shower Fellatio][shower], `fellatio` and the booth support “I gave him
  oral sex in the shower.” An unsupported action with the same menu title
  should produce no such memory. This check keeps the selector independent
  of HZoi's filenames.
- [ ] Keep authored text local. Extend [prepare-localization.py][localize]
  deliberately. It currently validates three catalog sections and keys
  messages by English text. Map stable story IDs to native rows separately.
  Reuse [speech-text.csv][csv] and the speech patch for bubbles. Add a
  Relationship Record StringTable and include any new cooked tables in
  [prepare-release.py][release]'s `ASSETS` checks. Verify key and placeholder
  parity, English fallback and a packaged non-English playthrough across
  the 15-language catalog. Test long lines and missing translations.
- [ ] Isolate each optional handler with its own error boundary. The current
  invitation guard can turn an exception into a failed encounter. A failed
  story, phone or reaction call must leave scores, moodlets, queue ownership,
  witness votes and cleanup unchanged. Never use the gameplay random stream
  for cosmetic variation.
- [ ] Use [GameplayDiagnostics][diagnostics] to log compact reason codes,
  occurrence IDs, selected template ID, dispatch state and skip reasons.
  Keep names, message bodies, full threads and raw errors out of
  [history.cfg][history]. Log changes of state only.
- [ ] Add offline fixtures alongside [the current tests][tests] for each
  acceptance case, plus missing APIs, reordered snapshots, repeated visits,
  late callbacks and simultaneous sessions. Run a packaged test for each
  native UI or animation claim before marking it complete. Verify with
  Pregnancy both enabled and absent.

### Where to verify the native calls

Paths below are relative to the ModKit project. Table IDs above are searchable
in the ModKit data inspector. Generated Lua definitions document signatures.
Only the running game can confirm delivery, animation playback and persistence.

- `Content/Data/Lua/luals-defs/components/` contains
  `FB2RelationshipComponent.lua`, `FB2MobileMessageComponent.lua`,
  `FB2InteractionComponent.lua` and `FB2PostureComponent.lua`.
- Under `Content/Data/Lua/luals-defs/`, inspect
  `scripts/FB2Script_System.lua`, `structs/FB1MobileMessageCustomResponse.lua`
  and `structs/FB1MobileMessageList.lua`. Check optional argument defaults
  in `Content/Data/Lua/BlueLuaKit/cpp_export.json`.
- `Data/Tools/mcp/modkit/datatable_docs/09_talk_message.md`,
  `Data/Tools/mcp/modkit/datatable_docs/enum_EB1ExecuteType.md` and
  `Data/Tools/mcp/modkit/events_catalog.json` cover the message rows, command inputs and
  interaction lifecycle events.

[sofa]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/11_sofa_handjob.json
[shower]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/16_shower_fellatio.json
[rear]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/13_sofa_rear.json
[witness-rules]: encounter-design.md#witnesses-and-cheating
[patches]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/Content/JsonPatch/
[policy]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessPolicy.lua
[invite]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/Components/VenueInvite.lua
[affair]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/NativeAffair.lua
[native]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessNative.lua
[wait]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/PartnerWait.lua
[ledger]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterLedger.lua
[sdk]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/sdk/lua/SceneZOIAddon/Client.lua
[facts]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/docs/addon-controls.md#observation-and-outcomes
[story]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/workspace/lua/B2/SceneZOIPregnancy/NativeStory.lua
[aftermath]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/workspace/lua/B2/SceneZOIPregnancy/Aftermath.lua
[preg-test]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/docs/development.md#native-protection-dialogue-and-memories
[witness]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterWitness.lua
[speech]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/docs/session-speech.md
[speech-code]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/modkit/SceneZOI_93C44199/workspace/lua/B1/SceneZOI/Speech.lua
[relationship]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterRelationship.lua
[initiative]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/NpcInitiative.lua
[localize]: ../prototype/queen-bed/prepare-localization.py
[csv]: ../prototype/queen-bed/speech-text.csv
[release]: ../prototype/queen-bed/prepare-release.py
[diagnostics]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/GameplayDiagnostics.lua
[history]: ../CONTRIBUTING.md#reading-an-invitation-history
[tests]: ../prototype/queen-bed/README.md#run-the-source-checks
