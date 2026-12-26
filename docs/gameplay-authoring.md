# Build a gameplay mod with SceneZOI

If this is your first ModKit project, start with
[Make your first SceneZOI gameplay add-on](https://github.com/acepleiades/SceneZOI/blob/main/docs/first-gameplay-addon.md).
It takes you from a new project to a working add-on installed in inZOI.
Come back here when you want to see how a released mod handles a particular
part of an encounter.

[`prototype/queen-bed/`](../prototype/queen-bed/) is where HZoi Gameplay's
first queen-bed invitation was built. It still holds the ModKit project source
used for the player release, alongside the tests and build scripts.
[How to build HZoi Gameplay](release-build.md)

- **Start a session.** Read [the invitation code](#add-the-interaction-and-get-an-answer)
  if your mod needs an interaction or picker. If you already have the gameplay
  that leads up to playback, start with [the SceneZOI request](autonomous-scene-start.md).
- **React to a session.** If your mod watches scenes started elsewhere, start
  with [SceneZOI event subscriptions](https://github.com/acepleiades/SceneZOI/blob/main/docs/addons.md#events-and-ownership).
  [The witness code](#handle-witnesses-and-interruptions) shows how HZoi Gameplay
  uses scene snapshots and reacts when a Zoi sees what is happening.

For the full flow from invitation to outcome, read the
[encounter design](encounter-design.md). For help from other authors, ask in
the [OStim/SceneZOI Community Discord](https://discord.gg/RECvhVaRcU).

## Add the interaction and get an answer

For furniture and ground invitations, check for `participant_picker` and
`participant_picker_proximity` and use SceneZOI's [participant picker](https://github.com/acepleiades/SceneZOI/blob/main/docs/addons.md#choosing-participants).
Send `open_participant_picker` in roster mode with `self = "required"` and
`min = 2, max = 2, nearby = true`. SceneZOI applies the Basic group radius
and its visitor and group exceptions. Include the initiator first, then loaded Zois who pass
`meetsRelationshipThreshold`. Mark ghosts in `disabled` and show the
no-partners notice if nobody is selectable, including when SceneZOI
returns `no_candidates` after applying proximity. A confirmed
`participant_picker_finished` supplies the chosen partner in `participants[2]`.
Recheck the pair's eligibility. The Romance menu already has a target,
so it goes straight to that check. Only autonomous invitations apply the
[social event rules](social-events.md). All three paths meet in
[`VenueInvite.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/Components/VenueInvite.lua).

Require `get_version` to report `features.preserve_groups_by_default == 1`.
Omit `expected_group_id` for a player invitation so each participant can
stay in a different group. Both player and autonomous invitations use
`start_autonomous_scene` to run the animation plan. The invitation's
origin determines whether to check event duties.

SceneZOI supplies the furniture profiles and shared menu, so an add-on can
support mod-added furniture without maintaining its own list of furniture IDs.
[Shared controls and picker](https://github.com/acepleiades/SceneZOI/blob/main/docs/addon-controls.md)

Pass the object ID to `find_furniture` when SceneZOI advertises
`exact_furniture_search`. We use it when the player clicks a bed, sofa or
shower booth and again after the player chooses a partner for a sofa.
SceneZOI identifies `shower.booth` from the furniture profile. HZoi Gameplay
looks for approach points near its entrance and passes the whole booth ID.
The wider search is for invitations that need to find their own venue.
[How room priority and venue rotation work](../prototype/queen-bed/npc-venues.md)

Start from a native interaction close to what you're making. For HZoi Gameplay
that was **Set the Mood**. We use its conversation and answer rules in our
own `HZoiGameplay_*` rows. When you borrow a sequence, follow it through the
co-op and action rows to see which scripts and effects it runs. The native
bed sequence can change the relationship and trigger an affair event before
bed playback. HZoi keeps the conversation but applies its own consequences
later. The [inZOI romance reference](inzoi-romance.md#set-the-mood-next-to-bed-menu-rules)
shows the original rows and their conditions. Compare them with
[`InteractionBag_patch.json`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/Content/JsonPatch/InteractionBag_patch.json),
[`Coop_patch.json`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/Content/JsonPatch/Coop_patch.json)
and [`InvitationEligibility.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/InvitationEligibility.lua).

The invitation code checks both Zois' `GetBodyAgeType()` values against
`EB1BodyAgeType.Adult`, then checks the relationship, `IsLovable` and
remote-city status. `canInvite` also checks the sender's mood. SceneZOI
separately checks the actual pack's roles and route. An eligible partner in
the picker can still lack a compatible scene at a particular venue.

**Wait for the conversation to finish.** The opening queue entry can finish
or report a co-op cancellation when the native scheduler takes over. Check
that the expected co-op actually owns both Zois, then wait for its answer
and dialogue to finish. The player might switch to another Zoi during this
time. Keep the participant IDs on the attempt and use the current controlled
Zoi only for things like deciding where to show a toast.
[Invitation fixture](../prototype/queen-bed/test.lua)

## Bring the Zois to the right place

Check that installed content can work for the pair and venue before sending
anyone across the house. With furniture, keep the chosen object ID and, for a
sofa, the exact seat pair ID. With standing scenes, keep the bindings and the
Zoi who anchors the scene at the selected point. Preflight is a check at one
moment in time. After walking, check the same place again before you start.
Another Zoi can take a seat or walk into view in the meantime.
[Venue search and test cases](../prototype/queen-bed/npc-venues.md)

**Let the native game do the walking.** Give the pair separate reachable spots
on the correct floor. Leave enough tolerance for how inZOI ends a walk. For
example, two Zois can reach a single bed from different points along one narrow
aisle. Requiring both to hit exact coordinates would reject a usable bed.
For a walk canceled by overlap, the add-on waits for the native movement to
settle and retries once where it can preserve the same venue. Respect
ordinary player cancellation.

[`PartnerWait.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/PartnerWait.lua)
adds one cancellable delay after the first verified arrival if the queue is
free. Finish it before checking whether either Zoi needs to return to the spot.
On interruption or timeout, release only this attempt's wait. The pair keep
their autonomy and group settings. See
[`VenuePath.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/VenuePath.lua),
[`BedArrival.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/BedArrival.lua)
and [`VenueApproach.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/VenueApproach.lua).

## Tell SceneZOI how the encounter should progress

Give each participant a scene task and a completion goal. HZoi Gameplay asks
for one Excitement completion per Zoi and lets SceneZOI advance through four
stages as progress builds. The early stages prefer foreplay. The later
stages give vaginal and anal sex equal priority whenever the pack offers
compatible scenes for the pair. A pack with limited variety can still
work if its scenes give both Zois a way to finish. Use
`stage_priorities` to express a preference and
`validate_start` to find out whether the installed scenes can satisfy the
whole request. [Worked Lua example and fallback behavior](autonomous-scene-start.md)

A yes from the partner lets you prepare the venue. A successful start reply
means SceneZOI accepted the request. Use `session_started` as evidence of
actual playback. HZoi Gameplay starts the sender's autonomy cooldown at that
point. Once playback ends, use the confirmed result and restored state to
award an outcome. HZoi tracks each task completion by session, participant
and completion index so a repeated message can't award the same effect twice.
[`EncounterLedger.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterLedger.lua)
· [`EncounterConsequences.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterConsequences.lua)

## Handle witnesses and interruptions

A Zoi can be nearby and still be behind a wall. HZoi Gameplay requests a
trace in B1 (the presentation environment) and makes the privacy or witness
decision in B2 (the simulation). Before playback, check who can see the
arrival spots. During playback, check who can see both Zois in the current
intimate action. Test an open door, a closed door and the game's cutaway
camera. Both simple and complex collision must leave a clear ray on
`Visibility` and `WorldStatic`. If the ray hits a door's invisible movement
blocker, check the door panels and other geometry before tracing beyond it.
Some wall display modes remove collision on solid partitions. B1 sends
each observer's eye position, the head-height target points and a bit per
participant whose ray cleared the physical checks. B2 checks those rays
against the current site's wall segments and openings before deciding who
is visible. A sightline can pass through an open door or over a low wall,
then hit another partition. A missing floor plan leaves the B1 result in
place. The plan is shared only within one sample.

[`WitnessTrace.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B1/WitnessTrace.lua)
· [`WitnessWalls.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessWalls.lua)
· [`ArrivalPrivacy.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/ArrivalPrivacy.lua)
· [`EncounterWitness.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterWitness.lua)

[`WitnessNative.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessNative.lua)
checks for ghosts in B2. B1 forwards even a missing arrival viewpoint so
B2 can skip a ghost or retry an unresolved check for a living Zoi.
`EncounterWitness` filters ghosts again during playback and before handing
an incident to the native game. The `Adult` body-age check gates both types
of witness speech. It doesn't decide who can see the pair or walk away.
[Arrival tests](../prototype/queen-bed/test-arrival-privacy.lua) ·
[Wall tests](../prototype/queen-bed/test-witness-walls.lua) ·
[Witness tests](../prototype/queen-bed/test-witness.lua) ·
[Reading the privacy log](../CONTRIBUTING.md#report-a-problem)

[`WitnessPolicy.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessPolicy.lua)
decides whether an ordinary witness wants to leave.
[`WitnessReaction.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessReaction.lua)
handles the flinch, interruption, walk and cooldown. Compare the
[walk-in rules and log examples](encounter-design.md#what-the-witness-does)
with the [queue tests](../prototype/queen-bed/test-witness-walk.lua)
and [interaction checks](../prototype/queen-bed/test-witness-walk.js).

Keep the reaction to a sighting separate from the decision to stop. A Zoi
can comment even if the other participant votes to continue. If an official
partner catches the pair, remember the witness and both participant IDs.
Start the native confrontation once SceneZOI has restored the Zois so the
game can queue its reactions. For an ordinary stop, your add-on can pass a
localized reason to SceneZOI.
[`WitnessPolicy.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessPolicy.lua)
· [`NativeAffair.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/NativeAffair.lua)
· [SceneZOI stop and witness examples](https://github.com/acepleiades/SceneZOI/blob/main/docs/addon-authoring.md#a-romantic-partner-catches-the-encounter)

## Connect dialogue to playback

Use [EncounterMemory.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterMemory.lua)
to see how the mod identifies a shared action from the content pack’s
declared roles. Follow the action into [EncounterWriting.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterWriting.lua)
for live speech and the partners’ separate records. For the phone,
[EncounterPhone.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterPhone.lua)
handles delivery and [PostText.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/PostText.lua)
handles how each answer lands. A reply can change the original sender’s mood
even if their closing message sounds confident.

To add a translation, start with the [writing catalog](encounter-writing/README.md).
Test the act from each side and change who sends the invitation.
[Speech and memories](encounter-design.md#speech-and-memories) ·
[Pairing tests](../prototype/queen-bed/test-dialogue-matrix.lua)

## Give an AI agent the part you want to work on

Point it to the relevant code and its test. Ask it to check the current
SceneZOI SDK and the game's native conditions before proposing new APIs or
duplicating a game interaction. Give it the expected behavior and a save
where it can try the change in game.

| To work on | Read first |
| --- | --- |
| Menu entries and partner eligibility | [Native interaction tests](../prototype/queen-bed/test-invitation-rules.js) and [picker tests](../prototype/queen-bed/test-furniture-click.lua) |
| Social events and dates | [Event policy and native evidence](social-events.md) and [role tests](../prototype/queen-bed/test-social-events.lua) |
| Venue search and native movement | [Venue tests](../prototype/queen-bed/test-npc-venues.lua) and [approach tests](../prototype/queen-bed/test-venue-approach.lua) |
| Stage selection, interruptions and recovery | [Invitation and playback fixture](../prototype/queen-bed/test.lua) and [SceneZOI API reference](https://github.com/acepleiades/SceneZOI/blob/main/docs/addons.md) |
| Witnesses and relationship changes | [Witness tests](../prototype/queen-bed/test-witness.lua), [trace tests](../prototype/queen-bed/test-witness-trace.lua) and [relationship tests](../prototype/queen-bed/test-relationship.lua) |
| Game text or packaging | [Source and localization notes](../prototype/queen-bed/README.md) and [build guide](release-build.md) |
| Invitation history | [Simulation records](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/GameplayDiagnostics.lua), [client file writer](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B1/GameplayHistory.lua), [delivery tests](../prototype/queen-bed/test-gameplay-diagnostics.lua) and [file tests](../prototype/queen-bed/test-gameplay-history.lua) |

Try refusal, acceptance, a failed start and an immediate retry. Switch control
during the approach, then Exit a running session and check that both Zois can
take ordinary game actions. Use the automated tests for decisions and repeat
the relevant case in game when it depends on native queues, routing or UI.

## Witness conversations

When SceneZOI advertises `session_speech`, HZoi Gameplay queues the witness
and participant lines together in the session where the sighting occurred.
The same request works when neither participant is controlled. The reaction
has priority 50 and can wait up to 30 seconds behind a higher-priority
conversation. Changing scene or stage discards the old reaction. Switching
control keeps the queue running. Reactions leave tasks running and never
delay a witness-triggered stop. Hosts without a speech queue use native
bubble calls and a removal timer.
[SceneZOI conversation guide](https://github.com/acepleiades/SceneZOI/blob/main/docs/session-speech.md)

## Coordinate with other add-ons

Publish the information another mod needs through the framework. HZoi Gameplay
1.2.0 introduced the original invitation source and a stage plan in the start request.
Pregnancy reads that metadata, checks the current scene, and requests changes
through Barrier Protection's policy when Zois agree. HZoi Gameplay runs
without either add-on. To test Pregnancy separately, keep Barrier Protection
and HZoi enabled and start a compatible scene from SceneZOI's picker.
[Invitation origin and stages](autonomous-scene-start.md#read-the-invitations-origin) ·
[Pregnancy source](https://github.com/acepleiades/SceneZOI-Pregnancy) ·
[Barrier Protection integration](https://github.com/acepleiades/SceneZOI-Barrier-Protection#integration)

Use the shared queue when both mods might speak during the same scene.
Pregnancy uses priority 100 for its protection conversation and can hold the
two participants' relevant tasks. HZoi Gameplay uses priority 50 for
witness reactions and 10 for [ambient speech](encounter-memories.md#2-let-the-participants-speak).
Neither holds tasks. Test all three together, including a control switch
during a line and a scene change while a reaction is waiting.
[SceneZOI speech and priority rules](https://github.com/acepleiades/SceneZOI/blob/main/docs/session-speech.md)
