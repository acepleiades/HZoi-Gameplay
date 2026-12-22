# Contribute to HZoi Gameplay

Fork the repository, make a branch and open a pull request against `main`.
Explain what changes for players or authors and how you checked it. A small
fix or a correction to the docs is welcome. For authoring help or to talk
through an idea, join the [OStim/SceneZOI Community Discord](https://discord.gg/RECvhVaRcU).

The [authoring walkthrough](docs/gameplay-authoring.md) points to the Lua,
ModKit rows and tests. To run the mod from source, see the
[build and test guide](docs/release-build.md). If you change a native
interaction, test the relevant branch in game and say what happened. If
you change an example, check the request fields and links.

## Report a problem

Search the [open issues](https://github.com/acepleiades/HZoi-Gameplay/issues)
first. Include the inZOI, HZoi Gameplay, SceneZOI and content pack versions.
Say what you clicked, which Zois and venue you chose, what you expected, and
what happened. For example, say whether the picker opened, the invitation
finished, both Zois arrived or playback actually began.

Let the game run for a few seconds after the problem. Copy this file while
the attempt is still recent. Include the approximate time, time zone, which
Zoi you controlled and whether you switched control during the invitation.

    Documents\inZOI\Mods\InGame\HZoiGameplay_4BD2AC16\gameplay_runtime\history.cfg

The file keeps up to 512 recent entries or 128 KiB, whichever fills first.
It can include previous runs, other encounters, in-game IDs, coordinates,
relationship checks, needs and outcomes. Review it before sharing. If the
file is missing or the build predates this feature, copy the relevant
`[HZoiGameplay]` lines from `%LOCALAPPDATA%\BlueClient\Saved\inzoi_lua.log`
before restarting inZOI.

### Reading an invitation history

Start at `event=attempt_started` and follow the same `run` and `attempt`.
Simulation records have a sequence number and elapsed seconds. Client records
can arrive in a different order. Match them by time, click ID or notice code
and recipient. For an invitation that never started, look for
`furniture_click`, `invitation_entry`, `entry_dropped` or `invitation_entry_denied`.

| Last step | What to check next |
| --- | --- |
| `venues_ranked` | Compare `previous_group` (if present) with `first_group`. Look at the next preflight replies to see why a venue was skipped. |
| `venue_claimed` | Check `venue_group`, `repeat_fallback` and `occupied_room_fallback`. A claim changes the inviter's history only when playback starts. |
| `social_event_denied` | An autonomous attempt (`origin=npc`) failed an [event check](docs/social-events.md). Compare the participant, template (`site_event_dt`), role and `block`. For a group conflict, compare `initiator_group`, `partner_group` and `expected_group`. Pairs excluded before the initial roll have no attempt ID. |
| `social_event_allowed` | An autonomous attempt passed an event check. Either Zoi's obligations can change before arrival. |
| `date_playback` | The pair reached playback. The same date cannot trigger another autonomous invitation between the two Zois. A player can still invite manually. |
| `social_event_interrupted` | Check `participant`, `phase`, `bag`, `status`, `reason` and the optional `queue_id`. The game took over an action before playback. The invitation ended without a refusal or a movement retry. |
| `accepted` | The Zois agreed. Check each `walk_queued`, native action, retry and `walk_arrived`. A `participant_state` at failure records the active action and distance from the destination when available. |
| `partner_wait_queued` | The first arrival queued a wait. The native action is `HZoiGameplay_WaitForPartner`. Match the wait’s `queue_id` to its release. Look for `partner_wait_released` when the partner arrives or the attempt ends, or a cancellation with `User` or `Clear` followed by `walk_cancelled`. A simultaneous arrival needs no wait. |
| `partner_wait_skipped` | The first Zoi was busy, had another action queued, or the game could not add the wait. The attempt can still proceed if both arrive. |
| `both_arrived` | Find the `api_reply` with `step=arrival` for the second validation. Check `valid`, `result_code` and the selected scene. Look for a venue change, a displaced Zoi or a privacy check. |
| `arrival_privacy_requested` | Distinguish `arrival_privacy_denied` from unresolved traces, expired replies and retries. A confirmed check should lead to a start request. |
| `arrival_wall_check` or `witness_wall_check` | `blocked_rays` counts physical sightlines that a structural wall cut off. The first example includes the wall key, observer, target and endpoints. Another target can still be visible. `wall_error` means the game could only use the physical result for an affected ray. Playback logs the first block and first error per encounter. |
| `start_accepted` | SceneZOI accepted the request. Look for `session_start_failed`, cancellation, timeout, or verified playback in `session_started`. |
| `session_started` | Check `session_focus` and `control_changed`. An unfocused session can play in the background. Focus alone cannot prove the panel rendered. |
| `session_ended` | Check playback duration, the stop reason and source, cleanup, completion counts and whether gameplay outcomes applied. |

For an unexpected stop, read `failed` and `failure_context` together. Check
`notice_suppressed` or match `notice_requested` with a `client_notice`. A sent
toast means the client issued the command. A gap in sequence numbers or a
`dropped` count can indicate missing evidence.

For a social event, `ClickMove_Self` can be the approach to the invitation
conversation. A later walk takes the pair to the venue. Match the queue IDs
when available. A `conversation_walk_ignored` or `venue_walk_ignored` record means the callback
belonged to another move. A `site_event_lookup` of `present` can include
the event ID, city, definition, type and state. `absent` or `unavailable`
means we could not identify a current event. The action's native
`SocialEventAction` reason still explains the interruption.

For **They need more privacy**, include `arrival_privacy_denied` and any
nearby `arrival_ghosts_ignored` or `arrival_privacy_unresolved` entries.
The denial records the observer, the first visible arrival point and the
relationship checks that ran. A screenshot of the walls and doors helps
us compare the recorded sightline with the room. Review the excerpt for
anything you want to keep private before posting.

If playback started, the framework reported a start error or the panel
was missing during a focused session, include the `scenezoi_runtime`
diagnostics too.
[Where to find SceneZOI's logs](https://github.com/acepleiades/SceneZOI/blob/main/docs/playing.md#report-a-problem)

File issues about invitations, venue choice or gameplay outcomes here. If the
same playback or restoration problem happens from SceneZOI's own manual start,
report that reproduction to [SceneZOI](https://github.com/acepleiades/SceneZOI/issues).
For an issue in one particular animation or asset, give the pack author the
scene name and the steps to reproduce it.
