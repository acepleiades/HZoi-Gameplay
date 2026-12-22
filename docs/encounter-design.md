# How HZoi Gameplay encounters work

HZoi Gameplay lets two Zois propose sex, find a place to go, and react to what
happens. Try **Have Sex Here** if you already have a spot in mind. Use **Have Sex**
from the Romance menu if you want the pair to find a place. A Zoi with autonomy
enabled can also make an invitation independently.

HZoi Gameplay handles the invitation, walk, privacy checks, and consequences.
SceneZOI chooses and plays compatible animations, tracks goals, and restores
the Zois when the session ends. A session can play several scenes in sequence.
Animation packs supply the scenes for each pair and venue.

## Player interaction

Click a supported bed, sofa, shower booth or clear spot on the ground and
choose **Have Sex Here**. Your Zoi stays selected in SceneZOI's picker. Select one partner
and click **Choose**. The picker uses the same proximity rule as SceneZOI's
debug picker. It includes nearby Zois, visitors at the current property and
members of your current group. The same relationship score thresholds as
**Have Sex** apply to everyone on the list. Qualifying ghosts appear
dimmed. With no selectable partner, a notice appears and the picker stays
closed. Confirming a choice checks the pair's current invitation rules.
If a venue is occupied or an invitation cannot start, the keyboard returns to
gameplay without another click.

To invite a specific Zoi and let the pair choose the location, click that Zoi
and choose **Romance → Have Sex**. This uses the same venue search as an
autonomous invitation. Both menu options use the burning heart icon.

Both options add a cancellable **Invite to Have Sex** task to the Zoi's
action queue, even while the game clock is paused. The task waits for earlier
actions to finish and for play to resume. Hover over the task to see its
name. **Have Sex Here** keeps the original spot and waits to open the picker
until you control the Zoi who queued it. **Have Sex** keeps the partner
selected in the Romance menu. Once the partner is known, the invitation and
walk to the venue can continue while you control another Zoi. Autonomous
invitations already have a partner and use the same conversation.
Tasks added afterward stay behind the invitation. SceneZOI clears remaining
actions when it takes over for playback. A Zoi already in a SceneZOI session
cannot start another invitation.

### Who can invite whom

Both Zois must have the game's `Adult` body age and pass inZOI's
`IsLovable` check as a pair. Body age and growth stage are separate game
fields. A scene can have its own role requirements, including specific
growth stages. SceneZOI checks those when it looks for a playable route.

HZoi Gameplay uses **Set the Mood** relationship and mood rules. The score
is read from the initiator toward the partner.

| Relationship | Minimum score |
| --- | --- |
| Spouses | Family −30 |
| Committed lovers (`Youth_Lover`) or fiancés (`engagement`) | Romance −30 |
| Other eligible non-family pairs | Romance 30 |

The lower Romance threshold depends on a named partnership. A high score
or a **Sweetheart** score label alone doesn't establish one. Spouses are
the only eligible family relationship. Neither Zoi can be from a remote
city. The initiator's mood can block the invitation, and the partner's mood
and the relationship affect the answer. See the
[native Set the Mood rules](inzoi-romance.md#set-the-mood-next-to-bed-menu-rules)
and [the invitation checks](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/InvitationEligibility.lua).

### Content check and invitation

Before the Zois talk, SceneZOI checks that the installed packs can play scenes
for this pair at this venue and give both Zois a path to completing
**Excitement**. The same check handles mixed-sex and same-sex pairs. A pack can
add support for a pair by supplying a compatible route. The player gets a
message if SceneZOI can't find one. See the
[request and animation requirements](autonomous-scene-start.md).

1. The initiator walks up to the partner and asks using the native **Set the
   Mood** conversation. During the invitation, the action queue shows
   **Invite to Have Sex**.
2. A confirmed refusal ends the attempt and applies the
   [relationship loss](#romance-changes). If the conversation is canceled
   before the answer, the relationship score stays as it was.
3. On acceptance, both Zois walk to separate spots near the venue. HZoi
   Gameplay rechecks the pair, venue, and arrival points, then checks
   [who can see them](#arrival-privacy-check) before asking SceneZOI to play.
   Canceling the walk shows a cancellation message. If the game cannot find
   a route, the message explains that the Zois need a clear path.

Switching the controlled Zoi during the conversation or walk lets the pair
carry on. A temporary path blockage can trigger a short, native walk to a
nearby reachable spot and another invitation attempt. An explicit player
action can take priority during recovery.

### Venue arrival and pathfinding

The single bed in a narrow aisle is the benchmark for every venue. Both Zois
need separate reachable spots near the selected furniture or standing anchor.
They can approach a bed from the same side or use the aisle between two beds.
For player-directed attempts, HZoi Gameplay can try nearby points or send a
Zoi back after being displaced while waiting for a partner. Arrival checks
keep the pair on the intended floor and, indoors, in the intended room.
When one Zoi arrives first and their queue is free, they wait at the venue
until their partner arrives. Cancelling that wait or giving the waiting Zoi
a new command ends the attempt and leaves the new command in the queue.
If both arrive together, they can proceed immediately.

SceneZOI reserves the selected sofa seat pair and leaves spare seats out of
that reservation. A shower uses the whole booth. The pair tries to meet
near the entrance. A blocked or occupied booth never sends a **Have Sex
Here** invitation elsewhere. See the [invitation and arrival tests](../prototype/queen-bed/README.md#test-in-game).

### Social events during invitations

Both player invitations work across events and native groups. HZoi
Gameplay leaves **Scripted Actions** alone. An invitation waits its turn
in the queue, even if you switch control to a different Zoi.

The NPC scan checks [both Zois' events and roles](social-events.md)
before rolling for an autonomous invitation. HZoi Gameplay rechecks
before the conversation, venue walk, retries and playback. A free
Zoi on a date can invite someone else if both Zois are ungrouped or share
a group. Only the date couple counts toward the limit on repeat
autonomous invitations for that date.

When inZOI interrupts an invitation for a social event, HZoi Gameplay
releases the invitation and stops its own pending walks. It leaves the
game's event action in place. A player invitation shows a notice once.
Autonomous attempts end quietly. This applies before handing the pair
to SceneZOI, including the approach to the conversation and the trip
to the venue. A bystander's event has no effect on the pair's eligibility.

## NPC initiative

An autonomous invitation uses the same relationship rules, native conversation,
and playback as a player invitation. A Zoi can initiate while under player
control if their effective autonomy setting is enabled. An available partner
can answer with autonomy disabled. These rules apply to loaded Zois within
100 meters of each other. The pair can be away from the controlled Zoi and
across a lot boundary.

The scheduler checks every five real-time seconds while the simulation runs.
Each eligible pair has a 1 in 12 chance per check, with up to one invitation
started per check. A Zoi near the end of a routine autonomous task can be
considered, and the invitation waits for that task to finish. Existing player
actions, conversations, invitations, and sessions take priority. Turning off
the initiator's autonomy during preparation can cancel the attempt.

An attempted invitation starts a 15-minute in-game retry window for the pair.
Once an autonomous encounter actually starts playing, the sender gets a
randomized 32–48 in-game-hour cooldown, weighted toward 40 hours. That Zoi can
still receive invitations from other eligible Zois. A refusal or failed start
uses the short retry window. Player-directed invitations follow the normal
eligibility rules throughout.

## Automatic venue selection

For autonomous invitations and **Have Sex**, the pair searches reachable indoor
rooms. It checks vacant rooms first, then considers occupied rooms if no vacant
room works. Within each pass, the inviter tries to vary the venue.

1. Set aside the last type this Zoi used as the inviter. Single and double
   beds count as one type. The other types are sofas, shower booths and standing.
2. If beds are in the running, try the inviter's assigned bed, then double
   beds, then single beds. Prefer the nearest suitable option in each tier.
3. Draw among the remaining types. With all three available, a sofa has a
   **45%** chance, a shower booth **45%** and standing **10%**. The odds
   scale with the types available. Three sofas count the same as one.
   Try the nearest suitable furniture of the chosen type. For standing,
   favor open space near the center of the room.
4. If the type has no compatible spot, move to the next type. Repeat the
   last type only when every other option in this pass fails. For example,
   a pair can use the same empty bedroom twice if the bathroom is occupied.

The two invitation methods share a history for each inviter until the world
reloads. Only confirmed playback updates it. Changing partners or switching
control keeps it intact. **Have Sex Here** uses the clicked venue and leaves
this history alone.

A vacant room with standing space can win over a free bed in an occupied room.
Residential rooms can have any purpose. At commercial sites, the search needs
a native accommodation booking for both Zois that identifies the room. Both
Zois need permission and a walkable route to the selected spots. The room is
claimed until the attempt is canceled or the session ends. Other pairs can use
their own rooms at the same time. When no venue qualifies, a player-directed
invitation reports the problem. See the [venue rules and test cases](../prototype/queen-bed/npc-venues.md).

## Arrival privacy check

Right before playback, HZoi Gameplay checks who can see **either** arrival
spot from within nine meters. It checks the view at head height. A solid wall
or closed door can protect the room even when the camera cuts the wall away.
An open doorway can expose the spot if the door panel and other objects
leave a clear view.

**Ghosts don't count.** HZoi Gameplay skips them in the arrival check,
walk-in reactions and cheating reports. If it can't verify a living
observer's view or relationship, it retries the check up to twice before
calling off the encounter. [How to report an unexpected result](../CONTRIBUTING.md#report-a-problem)

Every visible observer must pass one of these checks. The scores run from the
observer toward each participant.

- **Romance 30 or higher with every participant.**
- **Romance 30 or higher with every opposite-sex participant and Friendship 30
  or higher with every same-sex participant.** This route requires at least
  one opposite-sex participant. For a pair of the observer's own sex, only the
  first route applies.

For example, a woman with Friendship 50 toward the woman in a mixed-sex pair
also needs Romance 30 with the man to qualify through the second route. If
anyone fails the check, the encounter is called off before playback and the
venue is released. **They need more privacy.** appears only when the player is
controlling the initiator. The relationship score stays as it was.

### Bystander speech at playback start

A bystander who passed the privacy check and still has a clear view when
playback begins can make one short comment. Both here and during a walk-in,
the witness needs the `Adult` body age to speak. An official partner skips
this opening remark. The Troublemaker, Charmer, and Recluse
have their own pools of five lines. Other Zois use the general pool. A bystander
who stays in view is treated as already present. If they move away and come
back into view, the walk-in rules apply. An official partner who sees an
intimate action can still trigger the cheating reaction.

## Playback and consequences

Auto mode starts a SceneZOI session with an **Excitement** goal for each Zoi.
The first two stages favor opening activities. The last two favor intercourse.
As the leading Zoi reaches 25%, 50%, and 75%, SceneZOI considers the next stage.
The four playback speeds are 1×, 1×, 1.5×, and 2×. The planner can keep an
eligible loop or use fewer scenes when the pack has fewer choices. It follows
authored transition clips between scenes and switches directly when the route
has none. See the [full Auto action policy](autonomous-scene-start.md#automatic-action-policy).

With Auto on, the session normally ends six seconds after both goals are
complete at Normal simulation speed, once any active completion effects
settle. Turn Auto off to choose scenes and speed manually. Use **Exit**
to finish a manual session. If the last goal completes in manual mode,
turning Auto back on skips the six-second stay once active effects settle.
SceneZOI restores both Zois to their arrival positions.

SceneZOI Pregnancy can follow player and NPC invitations in HZoi Gameplay
1.2.0 or newer. It uses the planned stages to time protection conversations
and reads the affected pair's protection from Barrier Protection. The
optional add-ons handle their own decisions and outcomes.
[Install the companion add-ons](../README.md#optional-add-ons) ·
[Invitation origin and stage data](autonomous-scene-start.md#read-the-invitations-origin)

### Romance changes

HZoi Gameplay uses the native relationship command. It requests changes to
Romance for unmarried pairs and to Family for spouses. The normal inZOI score
limits still apply.

| What happened | Requested change |
| --- | ---: |
| The partner refuses | −5 when the refusal is confirmed |
| The invitation is accepted, canceled, or fails to start | 0 |
| The session ends normally and neither Zoi completes the goal | 0 |
| The session ends normally and one Zoi completes the goal | +5 after cleanup |
| The session ends normally and both Zois complete the goal | +10 after cleanup |

Normal endings include manual Exit and a walk-in stop requested by HZoi
Gameplay. Two completions by one Zoi still count as a partial outcome. A
technical stop or an unknown ending result earns no final relationship bonus.
See the [native relationship effects](inzoi-romance.md#set-the-mood-romance-effects).

### Needs on each Excitement completion

Each time a Zoi completes Excitement, that Zoi loses 12.5 Hunger, Hygiene, and
Energy points and gains 5 Fun and Social points. HZoi's costs stop at 33% of
the need's range. A need already below that point stays where it is when the
cost is applied. Natural decay can continue, and gains stop at the normal
maximum. These changes take effect during playback, even when the encounter
ends early or the other Zoi hasn't finished.

### Player feedback when a session ends

Switching control to another Zoi leaves a background encounter running
while the participants and venue stay loaded. If inZOI unloads a participant
or the furniture, [SceneZOI 1.15.0](https://github.com/acepleiades/SceneZOI/blob/main/docs/playing.md)
ends that session quietly. Switching back won't resume it.

If a walk-in ends the session, SceneZOI can show **Session ended** with a short
localized explanation. The player must control a participant both when HZoi
requests the stop and when cleanup finishes. **Dismiss** counts down from ten
real-time seconds. Switching to an uninvolved Zoi closes the notice and
switching back leaves it closed. Technical error panels stay up for manual
dismissal. See [SceneZOI's session outcome API](https://github.com/acepleiades/SceneZOI/blob/main/docs/addon-controls.md#observation-and-outcomes)
and the [in-game language instructions](../README.md#play-in-another-language).

## Witnesses and cheating

During playback, a walk-in needs a clear view of **both** Zois in the same
intimate action. Opening a door can be enough. A ghost never triggers a
witness reaction.

### What the witness does

An official partner's cheating reaction takes priority. For other witnesses,
use the highest Romance score from the witness toward either participant.

| Witness's highest Romance | Reaction |
| --- | --- |
| Below 30 | Surprised and prefers to leave |
| 30 to below 60 | Surprised, comments with more familiarity, and prefers to leave |
| 60 or higher | Surprised, makes a familiar remark, and can carry on in the room |

A walk-away action is queued for an idle NPC with a reachable place to go.
The currently controlled Zoi and busy Zois keep their actions. The body-age
check controls the witness's own speech. A silent witness can still react,
walk away and prompt the pair to stop. With SceneZOI 1.9.0 or newer, HZoi
Gameplay 1.2.0 and later queue dialogue for the focused session. An
offscreen session can still register the sighting and its consequences.
A pending reaction can wait for another add-on's higher-priority
conversation. A reaction that no longer
fits the scene or stage is dropped. Older compatible hosts use five-second
native speech bubbles.
[Witness speech details](gameplay-authoring.md#witness-conversations)

### How the participants react

Each participant reacts to an ordinary walk-in according to personality. A
witness with Romance 30 or higher toward a particular participant suppresses
that participant's stop vote and their negative reaction to being seen. For
example, if a stranger walks in on a Perfectionist and a Recluse, both normally
vote to stop. If the witness has Romance 30 with the Recluse, only the
Perfectionist votes to stop. The Perfectionist can still say a line about the
distraction and the session continues after the tied vote.

The session stops if more than half the participants vote to stop over the
same sighting. Each sighting gets its own vote. A Zoi who has a relevant speech
line can say it even when the session continues. Perfectionists express
distraction, Recluses express embarrassment, and the general pool expresses
awkwardness. Each participant speaks at most once per session. See the
[English speech lines](../prototype/queen-bed/speech-text.csv).

An official-partner sighting normally makes each participant vote to stop.
A Rulebreaker or a Zoi with the Flirt characteristic prefers to continue.
The cheating incident still counts even if the vote lets playback continue.

### Native cheating reaction

When a lover, fiancé, or spouse catches their official partner, HZoi Gameplay
records the witness, both involved Zois, and the session. After SceneZOI
confirms restoration, HZoi Gameplay checks that the witness is still a
living, eligible partner and has no pending confrontation. It can then
request inZOI's native affair reaction once per witness and involved
partner. The game handles the reaction and its relationship effects. See the
[vanilla cheating test findings](inzoi-romance.md#conclusions-from-the-tests).

## Outcome moodlets and personality

Both Zois reaching their goals can earn **In Sync**. If only one finishes, that
Zoi can get **Satisfied** while the other gets **Out of Sync**. When nobody
finishes, a walk-in stop can lead to **Awkward Timing**, and a manual exit can
lead to **Unfinished Moment**.

Personality, characteristics, and aptitudes can change the moodlet. A
Perfectionist can get **Out of Order** when only one Zoi finishes. A Recluse
can get **Nowhere to Hide** after a stranger walks in. A Zoi can receive a
completion moodlet and a separate witness moodlet from the same session. For
the complete rules, see [`TraitOutcomes.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/TraitOutcomes.lua)
and [`EncounterConsequences.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterConsequences.lua).
The [English moodlet texts](../prototype/queen-bed/moodlet-text.csv) and
[locale catalogs](../prototype/queen-bed/localization/) contain the wording.

### SceneZOI failure signals

Use `session_started` to confirm playback. A request can be accepted and
still fail during preparation. HZoi Gameplay settles an encounter from
`session_start_failed` or `session_ended`. If it misses the end event, it can
ask `get_session_result`. A missing result leaves unverified outcomes unknown.
A technical stop grants no new outcome moodlet or relationship bonus. Verified
need changes remain, and confirmed sightings can still be handled after
restoration. Read the
[SceneZOI outcomes and cleanup fields](https://github.com/acepleiades/SceneZOI/blob/main/docs/addon-controls.md#observation-and-outcomes)
for the event fields and stop reasons.

## Acceptance checks

Use a disposable save and start with one ordinary invitation. Then vary one
condition at a time so you can tell what caused the result.

1. Try acceptance and refusal from the venue picker and the Romance menu.
   Test a wall-side bed, a narrow single-bed aisle, a sofa with a spare seat,
   a shower booth in a small bathroom and standing on clear ground. Switch
   control during the conversation and again during the walk. Try a pair
   that has no compatible animation route.
2. Compare a private room with an occupied room, a closed door with an open
   one, and a familiar witness with a stranger. Check a tied walk-in vote
   and confirm that the participant can speak while playback continues.
   Try a verified official-partner sighting and check the native reaction.
3. End an encounter with zero, one, and two completed goals. Check the
   relationship change, needs, moodlets, and return to normal gameplay. For
   a walk-in stop, check the countdown while controlling a participant and
   switch away to verify the notice closes.
4. Let a controlled Zoi with autonomy on invite an available partner. Check
   that the partner can answer with autonomy off. Compare the short retry
   after refusal with the sender cooldown after playback actually starts.

For more cases, see the [in-game invitation tests](../prototype/queen-bed/README.md#test-in-game),
[venue test matrix](../prototype/queen-bed/npc-venues.md#test-the-venue-search),
and [release verification](release-build.md#verify-the-release-zip).
