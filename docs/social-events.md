# Invitations during social events

**Can these two Zois step away right now?** Check each Zoi's role, current
event and action queue. Someone else's event on the same property has no
bearing on this decision. The usual relationship, mood, venue and privacy
rules still apply.

## How to play

On a calendar date, open the event panel, pause **Scripted Actions** and
let both Zois finish their current actions. Through **Romance**, you can
invite another eligible Zoi if both of you are free and either ungrouped
or in the same native group. If the game grouped just you and your date,
inviting someone outside the group would risk ending the group activity.

**Have Sex Here** opens the usual picker for an ungrouped Zoi. For a grouped
date, it invites the one eligible partner who shares both the date and the
group. It never picks another group member for you. You can resume
**Scripted Actions** whenever you're ready. HZoi Gameplay leaves that switch alone.

The same invitation rules apply to autonomous choices. Once the date couple
starts an encounter together, the two won't initiate another with each
other on this date. You can still invite manually. An encounter with
someone else, a refusal, a failed walk or a privacy denial doesn't use up
that opportunity. The usual
[NPC retry and sender cooldown](encounter-design.md#npc-initiative) apply.
This history lasts for the current simulation and isn't written to the save.

At a party, try the direct **Have Sex** invitation if your Zoi already
belongs to a group. The game's partner picker requires an ungrouped
initiator. Only a date with a single eligible match can skip the picker.

## Event and role decisions

The table summarizes the rules in [SocialEvents.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/SocialEvents.lua).
“Free” means no current or queued event action and, where an ordered
sequence exists, no running Scripted Actions. Hidden events have no
calendar controls. Wait for the game to release the participants.

| Event | When an invitation can proceed | What the game asks participants to do |
| --- | --- | --- |
| Date, Night Date, Night Market Date and romance meetings | When free and no longer holding hands. Both Zois must be ungrouped or share a group. | The standard Date has seven ordered actions, including the greeting and sitting together, plus 36 optional activities. Idle gaps between actions can be very short. |
| Parties, birthdays and gender reveals | Hosts and guests during free time | The party host welcomes and thanks guests. The birthday sequence includes setting out the cake, lighting it and taking pictures. |
| Reading and swimming parties, club nights, social meetups and Girls' Night | During free time | The game can send guests dancing, bowling or to a shared meal. |
| Cahaya pool party, beach dining, private spa and barbecue | Customers, hosts and guests when free. The DJ, waiter, therapist and cook stay on duty. | The pool party has optional activities and no ordered sequence. The barbecue includes a request to the cook. |
| Sand art and Cahaya festivals | During free time | Sand art and the Sea and Full Haul festivals have no ordered actions. The Luck festival has a sequence that includes picking a fortune. |
| Awards after-party | Host, guest and attendee during free time. The bartender stays on duty. | The party has its own template. The awards ceremony and the separate Secret Date sequence keep their participants occupied. |
| Wedding and retirement celebration | Only a guest can step away, only on player direction, and only when free. | The wedding uses one ceremony phase for the procession, rings and dance. There is no separate reception phase. Retirement has a host, a retiree, three exchanges and a celebration. |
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
- Check before the conversation, again before venue movement and before
  playback. Recheck after partner selection and on retries. The NPC scan
  reads each eligible Zoi at most once per scan. A blocked pair consumes
  neither an opportunity roll nor the retry window.
- Date identity includes city, event ID and template. Use it for choosing
  the partner automatically and limiting repeat attempts by the couple.
  Direct invitations can cross date boundaries.
- Check both groups, including a partner without an event. Gameplay passes
  [`expected_group_id`](https://github.com/acepleiades/SceneZOI/blob/main/docs/addons.md#keep-a-shared-gameplay-group)
  with the shared ID (`preserve_gameplay_group`) or `"none"` for an ungrouped
  date invitation (`require_ungrouped`). If the host lacks the required
  capability, ask the player to update. If membership changes before startup,
  cancel the attempt and leave the native group intact.
- A new event action can still arrive mid-approach. Cancel only the mod's
  pending work, leave the event intact and skip refusal consequences.
  See [reading an invitation history](../CONTRIBUTING.md#reading-an-invitation-history).

## Regression checks

1. During a calendar date, try a venue while Scripted Actions are running.
   Verify a notice and no venue walks. Pause the sequence. If the couple
   shares a group, verify an invitation outside it stops before walking.
   Invite the date partner and check that the group ID and date ID survive
   Exit. With two ungrouped Zois, check that either can invite the other
   while only one is on a date. Repeat with autonomous invitations.
2. At a pool party, compare a free guest, the DJ and an unrelated resident.
   At a wedding, check a guest invitation against the officiant's duties.
3. Start a work event between the invitation and the walk. Check for
   no new venue movement, preserved native actions and no rejection.
4. For offline coverage run [the Lua fixtures](../prototype/queen-bed/README.md),
   including `test-social-events.lua`, `test.lua`, `test-npc-initiative.lua`
   and `test-npc-invitations.lua`.
