# Invitations during social events

**You can invite an eligible Zoi during any social event.** HZoi Gameplay
checks event duties only when Zois take the initiative. Both paths still
use the usual relationship, mood, venue and privacy rules.

## How to play

Use **Romance → Have Sex** or choose a spot with **Have Sex Here**.
On a date, you can invite someone outside your group and leave
**Scripted Actions** running. The picker and playback leave each Zoi's group intact,
including its leader and other members.

Your invitation still waits for earlier actions. If inZOI cancels it to
send someone back to an event, you get a notice. This interruption carries
no refusal penalty. You can pause **Scripted Actions**
on a calendar date if the game keeps calling someone away.

Once the date couple starts an encounter together, even at your request,
neither Zoi will ask the other again on this date. You can still invite
manually. An encounter with someone else, a refusal, a failed walk or a privacy denial
doesn't use up that opportunity. The usual
[NPC retry and sender cooldown](encounter-design.md#npc-initiative) apply.
This history lasts for the current simulation and isn't written to the save.

## Event and role decisions

These rules apply to **autonomous invitations only**. A Zoi's own event
and role matter. Another guest's duties on the same property have no effect.
“Free” means no current or queued event action and, where an ordered
sequence exists, no running **Scripted Actions**.
[Event policy in Lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/SocialEvents.lua)

| Event | When Zois can act on their own | What the game asks participants to do |
| --- | --- | --- |
| Date, Night Date, Night Market Date and romance meetings | When free and no longer holding hands. Both Zois must be ungrouped or share a group. | The standard Date has seven ordered actions, including the greeting and sitting together, plus 36 optional activities. Idle gaps between actions can be very short. |
| Parties, birthdays and gender reveals | Hosts and guests during free time | The party host welcomes and thanks guests. The birthday sequence includes setting out the cake, lighting it and taking pictures. |
| Reading and swimming parties, club nights, social meetups and Girls' Night | During free time | The game can send guests dancing, bowling or to a shared meal. |
| Cahaya pool party, beach dining, private spa and barbecue | Customers, hosts and guests when free. The DJ, waiter, therapist and cook stay on duty. | The pool party has optional activities and no ordered sequence. The barbecue includes a request to the cook. |
| Sand art and Cahaya festivals | During free time | Sand art and the Sea and Full Haul festivals have no ordered actions. The Luck festival has a sequence that includes picking a fortune. |
| Awards after-party | Host, guest and attendee during free time. The bartender stays on duty. | The party has its own template. The awards ceremony and the separate Secret Date sequence keep their participants occupied. |
| Wedding and retirement celebration | Everyone attending waits until the event ends, including guests. | The wedding uses one ceremony phase for the procession, rings and dance. There is no separate reception phase. Retirement has a host, a retiree, three exchanges and a celebration. |
| Work, interviews, promotions, auditions, filming, performances, fan events and celebrity story dates | Wait until the event is over. | These have assigned tasks or directed story phases. An idol debut party is part of the job. |
| Funerals, trials, emergencies, family duties and scripted visits | Wait until the event is over. | The funeral assigns greetings, a eulogy and flowers. The housewarming visit scripts the arrival and handover. |
| School and student social events | Prom, graduation, clubs, dates and other student social events allow invitations under the usual rules. The school exclusions are exams, misconduct and assault interviews, competitions, assessments and counseling. | Exam and disciplinary interview templates run as events. Exam and counseling actions can also be scheduled directly. The school competitions and assessments identified in the game data are rabbit-hole activities and already fall outside the loaded-participant flow. |

## How the checks work

The policy was reviewed against 135 `SocialEventTemplate` rows and 129
`SocialEventSequence` rows in the December 2026 game data. Use the template's
`sequenceId` to find the sequence. Compare each phase's ordered
`actionInfos` with the optional actions on the sequence itself. Check
initiator and target roles, the event panel's visibility and autonomy flags.
For example, the funeral permits autonomy while the wedding blocks it.
Neither flag alone describes who can step away.

- The simulation reads each member's active event, role and group. Scheduled
  events don't reserve a Zoi all day. Closing events, unreviewed active
  templates and missing roles on staff-sensitive events keep members busy.
- The native scenario condition tracks **Scripted Actions**. The base event
  object doesn't expose a reliable current phase. A running ordered
  sequence takes priority even if the action queue is briefly empty.
  Current or queued event actions also take priority under the event policy.
  Allowed school events have no playlist or generic event-action restriction.
- The NPC scan reads each eligible Zoi's event at most once per scan.
  It skips blocked pairs before rolling for an invitation or starting a
  retry window. Check again before the conversation, movement, retries and
  playback. City, event ID and template identify the date for repeat pacing.
- For autonomous dates and other group-sensitive events, check both
  memberships, including a partner without an event. Pass
  [`expected_group_id`](https://github.com/acepleiades/SceneZOI/blob/main/docs/addons.md#keep-a-shared-gameplay-group)
  with the shared ID or `"none"` for an ungrouped date invitation. Cancel
  the attempt if the required membership changes before startup.
- Player invitations omit `expected_group_id` and require SceneZOI's
  `preserve_groups_by_default` feature. Earlier hosts could remove a
  participant from a group when this field was absent.
- If inZOI takes over an action mid-approach, cancel only the mod's pending
  work, leave the event intact and skip refusal consequences.
  See [reading an invitation history](../CONTRIBUTING.md#reading-an-invitation-history).

## Regression checks

1. During a date with **Scripted Actions** running, invite someone in
   another group through **Romance** and then **Have Sex Here**. Neither
   should produce an event denial. Check both groups through Exit. Repeat
   after pausing the sequence and verify the mod leaves the switch alone.
2. Compare player invitations with autonomous choices at a pool party and
   a wedding. The NPC scan should skip the DJ and wedding guests before
   rolling. A free pool party guest can still initiate.
3. Start a work event between acceptance and the walk. The event should
   stop an autonomous attempt. For a player invitation, verify event
   membership alone does not stop the walk. If inZOI cancels the action,
   check for one interruption notice and no refusal penalty.
4. For offline coverage run [the Lua fixtures](../prototype/queen-bed/README.md),
   including `test-social-events.lua`, `test.lua`, `test-npc-initiative.lua`
   and `test-npc-invitations.lua`.
