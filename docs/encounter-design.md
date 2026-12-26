# How HZoi Gameplay encounters work

HZoi Gameplay lets two Zois propose sex, find a place to go, and react to what
happens. Try **Have Sex Here** if you already have a spot in mind. Use **Have Sex**
from the Romance menu if you want the pair to find a place. A Zoi with autonomy
enabled can also make an invitation independently.

HZoi Gameplay handles the invitation, walk, privacy checks, and consequences.
SceneZOI chooses and plays compatible animations, tracks goals, and restores
the Zois when the session ends. A session can play several scenes in sequence.
Animation packs supply the scenes for each pair and venue.

| Question | Where to look |
| --- | --- |
| How do I invite someone? | [Player actions](#player-interaction) · [Eligibility and scores](#who-can-invite-whom) · [Invitation and answer](#content-check-and-invitation) |
| When do Zois take the initiative? | [Social events](#social-events-during-invitations) · [Autonomy and cooldowns](#npc-initiative) |
| What can I try in the local preview? | [Texts and invitation odds](#texting-before-an-encounter-local-preview) · [Speech, memories and follow-ups](#speech-and-memories-local-preview) |
| Where will the pair go? | [Venue selection](#automatic-venue-selection) · [Walking and waiting](#venue-arrival-and-pathfinding) · [Privacy](#arrival-privacy-check) |
| What happens if someone walks in? | [Witness behavior](#what-the-witness-does) · [Stop votes](#how-the-participants-react) · [Cheating](#native-cheating-reaction) |
| What carries over afterward? | [Playback and consequences](#playback-and-consequences) · [Moodlets](#outcome-moodlets-and-personality) |
| How do I check a result? | [Witness diagnostics](#tracing-a-walk-in) · [Session results](#scenezoi-failure-signals) · [Acceptance checks](#acceptance-checks) |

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
city. The initiator’s mood must allow the game’s `Positive_Talk` interactions.
The partner’s mood and the relationship affect the answer. See the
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

Both player invitations work during any social event. You can invite a
Zoi outside your group, even on a date. The picker and playback preserve
each group’s leader and membership. The invitation waits its turn in the
queue, even if you switch control. If the game keeps calling someone back
to a date, you can pause **Scripted Actions** yourself.

The NPC scan checks [both Zois' events and roles](social-events.md)
before rolling for an autonomous invitation. HZoi Gameplay rechecks
before the conversation, venue walk, retries and playback. Party guests
can act during free time. On-duty staff, wedding guests and Zois at work
wait. A Zoi on a date needs a break from scripted actions and hand-holding.
They can invite someone else autonomously if both Zois are free and
either ungrouped or in the same group.

Once the date couple starts playback together, even through a
player invitation, the pair won’t invite each other autonomously again on
that date. You can still invite manually. An encounter with someone else
doesn’t use up the date couple’s opportunity.

When inZOI interrupts an invitation for a social event, HZoi Gameplay
releases the invitation and stops its own pending walks. It leaves the
game's event action in place. This carries no refusal penalty. A player
invitation shows a notice once.
Autonomous attempts end quietly. This applies before handing the pair
to SceneZOI, including the approach to the conversation and the trip
to the venue. A bystander's event has no effect on the pair's eligibility.

## NPC initiative

Autonomous invitations use the same relationship rules, conversation and
playback as player invitations. Global autonomy and the initiator’s own
autonomy must both be on. You can be controlling the initiator. The partner
can answer with autonomy off.

Every five real-time seconds while the simulation runs, HZoi Gameplay
checks loaded Zois within 100 meters of **each other**. They can be far from
the controlled Zoi or on opposite sides of a property boundary.

1. Both Zois need to be present, available for interactions and free of
   other invitations, sessions, cooperative actions and queued orders. A
   finite autonomous task with at most five seconds left can qualify. The
   invitation waits for that task to finish.
2. Check each invitation direction separately, including the sender’s
   cooldown, mood and relationship score. Apply the event and group rules
   before rolling. Turning off the sender’s autonomy during preparation
   can still cancel the attempt.
3. By default, each eligible pair gets **one chance in 12** per scan, even when either
   Zoi could ask. If several pairs pass, pick one at random with equal
   odds. If both directions are allowed, flip a coin to choose the sender.

| When | Effect on future autonomous invitations |
| --- | --- |
| A pair is picked for an attempt | Both directions wait 15 in-game minutes before trying each other again, even after refusal or a failed start. Other pairs keep their chances. |
| An autonomous encounter starts playing | The sender waits 32–48 in-game hours before initiating again, with results clustered around 40 hours. Other Zois can still invite them. |
| **Have Sex** or **Have Sex Here** starts playing | Neither Zoi gets a new cooldown. Existing deadlines stay unchanged. The [shared date rule](#social-events-during-invitations) still applies. |

Player invitations never consume an autonomous roll and can still be made
during either cooldown. See [`NpcInitiative.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/NpcInitiative.lua).

### Texting before an encounter (local preview)

**Local preview only.** Stage with `--writing-preview` to read the
[722 pre-encounter messages](encounter-writing/en/before.csv),
[4,189 follow-up texts](encounter-writing/en/after.csv),
[1,653 additional replies and closings](encounter-writing/en/mutual.csv),
[8,526 participant speech lines](encounter-writing/en/speech.csv) and
[2,816 Relationship Log entries](encounter-writing/en/relationship-log.csv)
in English. Each line keeps its ID for diagnostics.
Use `--id-preview` for an entirely ID-based run. Use a test save because
inZOI can retain the messages and relationship records.
The [preview walkthrough](encounter-memories.md#play-the-id-preview) covers
the controls and the [writing catalog](encounter-writing/README.md).

Choose **More → Romance → Send a Flirty Text** on a partner. The manual
command uses the game's `IsLovable` condition and the sender's directional
relationship threshold. It has no independent growth stage, body, ghost,
mood, social event, venue, or city filter. The game handles phone availability.
Both Zois need each other's number. A block or a thread waiting
for a reply prevents another message. A pending follow-up takes priority
over a new opening message.

An autonomous sender can text an eligible partner while both are loaded
and awake, even during ordinary activities. The pair must be on different
properties or in separate rooms at least eight metres apart. A partner on
another property gets three times the selection weight. The first check
falls 5–60 in-game minutes after the sender enters the rotation. Later
checks are 45–120 minutes apart. An automatic opener gives that sender an
eight-hour wait. Any opener gives the pair a 24-hour wait before another
automatic opener.

The player answers for the controlled recipient in **Messages**. An
uncontrolled recipient with autonomy enabled can reply after 5–30 in-game
minutes. Personality, mood and the opening message influence the answer.
If busy, they can still reply automatically for up to six hours. The mod
tracks player replies for up to 24 hours, until another exchange replaces
the first, the pair starts an encounter or the game reloads.

The recipient’s voice supplies three choices. After any choice, the original
sender gets one short closing message in their own voice. Yes returns interest,
Later leaves the timing open and No closes the subject. Silence gets no
message. The phone creates that last bubble automatically, so each choice
needs a reply key or the player sees an empty bubble.

Only an answer matched to the original message in the recipient's thread
changes invitation odds. Sending a text never books a venue or starts a walk.
When the phone drops old messages, the original text can move to a different
position in the thread. HZoi Gameplay checks its timestamp, wording and reply
template before counting the answer directly after it. An earlier exchange
with the same wording cannot supply a new answer.

| Reply | Effect on this pair in either direction |
| --- | --- |
| Yes | For six in-game hours, roll once in four. Either sender can bypass their individual encounter cooldown for one shared encounter. |
| Later | Pause autonomous invitations between the pair for two in-game hours. |
| No | Pause them for 24 in-game hours. |
| Unanswered | Give them 30 in-game minutes from the opener to answer, then restore normal odds. |

**The first encounter that actually starts playing between these two Zois
uses up their boost.** Either partner can initiate. A refusal, failed walk
or failed start leaves the remaining time intact. Other partners never
inherit the boost. Autonomous invitations still respect the 15-minute
retry, shared date, event, availability, mood, relationship and privacy
rules. The player can invite manually after any reply.

For example, suppose Jaewoo has ten hours left on his autonomous cooldown
when Xinyu replies **Yes**. If the player starts **Have Sex Here** with
Xinyu an hour later, the boost ends and Jaewoo still has nine hours left.
If Jaewoo had no cooldown, he would still have none. If he initiates
autonomously instead, playback starts his usual 32–48 hour wait, keeping
the later deadline if he already had one.

## Automatic venue selection

For autonomous invitations and **Have Sex**, the pair searches reachable indoor
rooms. It checks vacant rooms first, then considers occupied rooms if no vacant
room works. The search draws one order of venue types and uses that same
order for both passes.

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
who stays in view is treated as already present. A brief obstruction while
they stand still won’t turn them into a new witness. Once they leave view
and move at least 80 cm from their arrival position, or unload and disappear
from the check, coming back can count as a walk-in. An official partner who
sees an intimate action can still trigger the cheating reaction even if they
were present from the start.

## Playback and consequences

Auto mode starts a SceneZOI session with an **Excitement** goal for each Zoi.
The first two stages favor opening activities. The last two favor intercourse.
Auto can select anal intercourse for any pairing with a compatible animation
and reachable goals. Only vaginal intercourse is the planned pregnancy contact.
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

### Speech and memories (local preview)

These features follow HZoi Gameplay encounters, including those started
autonomously. A SceneZOI debug start bypasses this system.

**During playback**, either partner can make a remark or start a brief
exchange, even when you control someone else. The first opportunity comes
after about three seconds on a supported activity. Further opportunities
come every 16–24 seconds of unpaused playback. In manual mode the pair can
keep talking while you stay on the same activity. Changing positions gives
the next activity at least three seconds to settle. A walk-in or protection
conversation takes priority and can interrupt a turn.

Each pair shuffles ten opportunities at a time, carrying the order across
encounters. The shuffle plans three remarks and two chances to lead an
exchange for each partner. Only a delivered first line advances it.

Each Zoi remembers their last three delivered lines, even when speaking to
another partner. A different reply cannot make a recent opening eligible
again. The same rule applies to replies and standalone remarks. If necessary,
the pair can change who speaks first, switch between a remark and an
exchange, or talk about another activity currently taking place. When
every compatible choice is recent, the oldest lines become available
first. A reply interrupted before delivery stays available.

The [selector](encounter-memories.md#characteristic-selection-for-live-speech)
prefers each Zoi’s own voice. Both lines must describe opposite sides of
the same moment. A question about how something feels needs a description.
A simple yes only answers a check for enjoyment. For
[reviewed moments](encounter-writing/README.md#match-live-openings-and-replies),
only approved opening and reply pairs can play.

If the scene-specific lines don’t fit, both Zois can speak about the
underlying action. Each of the 18 natures has three opening choices and
all five kinds of reply for either role. Each partner’s preferences
weight the draw. Fresh combinations come first. Later turns can also
draw on each Zoi’s characteristics. A canceled reply stays available.

Every personality pairing has a two-way exchange before wording review.
If a review leaves no matching lines, try one neutral voice, then a
standalone remark. Never play an exchange the reviewer rejected.

**In the Relationship Log**, each partner can remember the same moment
from a different perspective. The mod checks SceneZOI's playback history
after [outcomes qualify](#scenezoi-failure-signals). It favors an action
clearly linked to an Excitement completion, then total time spent on the
action, then the most recent qualifying visit. Each visit contributes at
most 30 seconds. Visits under two seconds need a linked completion.
Without a verified action for the pair, there is no entry or follow-up.

For directed actions, `actor` and `target` follow the pack’s declared
roles, regardless of who sent the invitation or drove the animation.
For example, if the pack assigns Xinyu the `actor` role after Jaewoo
invites her, Xinyu gets that perspective. Mutual actions use stable
viewpoints without implying a leader. Personality, outcome moodlets and
what each partner experienced can give them different accounts.

inZOI can decline an identical entry already in that partner's log. The
earlier entry can remain as the only copy even when the other partner gets
a new one. Each direction is recorded separately in diagnostics. A declined
entry leaves the encounter outcome and follow-up text intact.

The [larger-roster preview](encounter-memories.md#pair-evidence-in-a-larger-roster)
groups observed actions by pair. Each verified pair gets separate logs,
speech and phone history. Invitations still start with two Zois.

**Afterward**, either partner can send the pending follow-up through the
same Romance menu. Otherwise the invited partner can send it after 30–90
in-game minutes with autonomy enabled and at least three metres between
them. Temporary phone failures get another check after 15 minutes. The
draft expires after six hours. Dispatch starts a 24-hour wait for another
follow-up or automatic opener between these Zois. The phone can recall a
different verified action from the log. If a draft would repeat one of the
last three openings sent in either direction, the game first looks for a
fresher moment from that same encounter. All three reply options refer
to that action from the recipient’s perspective.

When the game confirms both partners finished, the recipient can praise,
tease or challenge the sender. If either completion is unconfirmed or the
opener is about a witness or low hygiene, they can share their own impression,
ask if their partner could tell what they felt or wanted, or close the
conversation. The sender responds once. Leaving the message unanswered
produces no closing or emotional effect.

### How a follow-up lands

The controlled recipient chooses their reply. For an uncontrolled recipient
with autonomy on, the same 5–30 minute delay and six-hour opportunity as
other texts apply. The recipient's nature, mood, partner and past replies
influence the choice. The phone still offers all three options to the player.

The sender can put on a brave face. A competitive Zoi may relish a challenge,
while a proud Zoi may reply confidently and privately feel hurt. The sender's
nature, characteristics, mood, relationship and the recipient's personality
inform the possible reactions when the message is sent. Only the verified
answer triggers a moodlet, once, on the **original sender**. This does not
pay encounter rewards again or change the pre-encounter invitation rules.

| Private response | Emotion for 90 in-game minutes | Relative weight of this partner for the sender's next automatic texts |
|---|---|---:|
| Worth Saving | Touched | ×1.5 |
| Heart Racing | Excited | ×1.5 |
| Mind Made Up | Convinced | ×2 |
| Still Grinning | Funny | ×1.5 |
| Reading Into It | Uneasy | ×0.5 |
| That Stung | Irritated | ×0.5 |

Weights last 72 game hours or until the simulation resets. They apply when
choosing among eligible contacts, alongside distance. They grant no cooldown
bypass. The other partner can feel differently.

The game stores the answer and closing on the phones. The next follow-up
checks up to 96 recent messages in that direction for completed exchanges.
Repeating a challenge can wear thin. The first closing uses the sender's
authored voice. Later replies rotate in direct or guarded alternatives,
avoiding the previous closing for that branch. The history can survive a
reload as long as the native messages remain. Reading it never awards old
moodlets again. Active timers and pending replies are simulation-local.

[Personality and reaction rules](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/PostText.lua) · [Reply tracking](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/TextAutonomy.lua)

A witness stop or a partner catching the pair can change their memories
and suppresses both the follow-up and future references to that encounter.
Otherwise, a later autonomous opener has a 35% chance to mention the
remembered action, unless the last opener already did. A new encounter
between these Zois clears the previous draft and memory used for texting.
Reloading clears pending drafts, reply effects and remembered actions.
Existing native phone and Relationship Log entries can remain in a save.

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

At arrival, seeing **either spot** can block an invitation. During playback,
a witness must see **both Zois at once** while they perform an intimate action
together. A Zoi who opens a door can qualify without stepping inside. Seeing
one participant, watching a solo action or walking past an idle pose won’t
trigger a reaction. Ghosts never count.

### What the witness does

An official partner follows the [cheating rules](#native-cheating-reaction).
For everyone else, take the **higher** of the witness’s two Romance scores
toward the participants. This decides the witness’s own behavior.

| Highest Romance | Speech pool | Movement |
| --- | --- | --- |
| Below 30 | Unfamiliar | Flinch and try to step away |
| 30 to below 60 | Familiar | Flinch and try to step away |
| 60 or higher | Close | Keep doing what they were doing, with no flinch or forced walk |

All three groups can get **Unexpected Company** on their first sighting.
A witness walking to a spare bed can stop in the doorway, turn toward one of
the participants, play inZOI’s bathroom surprise animation and step about
**1.8 meters** away. This can happen to the Zoi you control, whether you
ordered them to sleep or they chose the bed themselves.

**Give the order again if you want them to stay.** A new player order takes
priority during the flinch or the walk. The animation may finish before the
Zoi carries out your order. A Zoi with autonomy on can also choose the same
bed again. The reaction doesn’t make the room off limits.

- **Once per encounter.** Leaving and re-entering, changing positions and
  switching control won’t trigger a second ordinary reaction to that session.
- **60 seconds per witness across encounters.** A Zoi who just reacted gets
  a break from further interruptions while the simulation runs. Pausing stops
  the clock. Another witness can react immediately. In a second encounter
  during cooldown, the sighting, moodlet, speech and vote can still happen.
  There’s no delayed flinch when the timer runs out.
- **Only interruptible actions.** The flinch requires a standing witness.
  Ordinary player orders and autonomous actions can be interrupted. Cooperative
  actions, protected tasks and Zois already busy with an HZoi Gameplay
  invitation or encounter are left alone.
- **A short step, when possible.** The witness needs an empty queue and a
  reachable spot. HZoi Gameplay tries a spot directly away from the
  participant, then four angled directions. If none works, the witness stays put. An idle
  witness who can’t play the flinch can still try the step.

The witness needs the `Adult` body age to speak. A silent witness can
still react and prompt a vote. SceneZOI queues each reaction in the
encounter where it happened. Switching control leaves the conversation
running. A higher-priority decision can delay a line, and a change of
scene or stage can cancel it. Older hosts that restrict speech to the
focused encounter can skip background lines. Hosts without the speech
queue use five-second native bubbles.
[Witness speech details](gameplay-authoring.md#witness-conversations)

### How the participants react

The couple votes immediately, even if the witness is still reacting.
**Both Zois must vote to stop** in a two-Zoi encounter. A tie lets the
encounter continue. The general rule is a strict majority for one sighting.

1. A Rulebreaker (`Cooperator`) or a Zoi with `Flirt` always votes to
   continue, including when caught by an official partner.
2. For an official partner, everyone else votes to stop.
3. For an ordinary witness, check Romance **toward each participant
   separately**. A score of 30 or higher toward that participant suppresses
   their stop vote and negative reaction to that sighting.
4. Below 30, a participant votes to stop if they have at least one of the following traits
   (inZOI IDs) — `Perfectionist`, `Helper` (Recluse), `Risk-averse`, `Arrogant`,
   `Peacemaker`, `Introvert` or `Faithful`. Others continue.

For example, a witness has 65 Romance toward a Recluse and 10 toward a
Perfectionist. The witness stays because the higher score is 65. The
Recluse continues, the Perfectionist votes to stop, and the encounter
continues on a tie. With a stranger below 30 toward both, the same pair
would stop, assuming neither has a continue override.

If several Zois walk in together, the largest vote total for any **one**
ordinary sighting counts. Two separate one-vote sightings can’t force a
stop. A new official-partner incident takes priority over ordinary sightings.

Participants can speak even on a tie. Perfectionists have lines about
distraction, Recluses about embarrassment. Other ordinary stop voters can
use the general pool. Each participant speaks at most once per session.
See the [English speech lines](../prototype/queen-bed/speech-text.csv).

### Native cheating reaction

When a committed lover, fiancé or spouse catches their partner, HZoi Gameplay
records the witness, both involved Zois, and the session. After SceneZOI
confirms restoration, HZoi Gameplay checks that the witness is still a
living, eligible partner and has no pending confrontation. It can then
request inZOI's native affair reaction once per witness and involved
partner. The game handles the reaction and its relationship effects. See the
[vanilla cheating test findings](inzoi-romance.md#conclusions-from-the-tests).

An official incident still counts if the vote lets playback continue.
It suppresses the usual completion and Exit moodlets for both participants.
Their witness-specific reactions and the [relationship result](#romance-changes)
are evaluated separately.

### Tracing a walk-in

In [`history.cfg`](../CONTRIBUTING.md#reading-an-invitation-history), match
the session and witness IDs. A reaction can finish after the session ends.

| Entry | What it confirms |
| --- | --- |
| `witness_sighting` | Who saw the action, how many votes it drew and any stop reason. |
| `witness_surprised` | HZoi Gameplay requested **Unexpected Company**. Use `witness_shock` to check animation playback. |
| `witness_shock` | `queued` means the game accepted the request. `interrupt_requested` identifies an interrupted order. Look for `started` and `finished` for playback. `skipped` can mean `cooldown`, `posture`, `protected_action` or `not_cancelable`. |
| `witness_walk` | A separate step after the flinch or a fallback attempt. `busy` and `no_route` explain why a witness stayed put. `dropped` with `player_order` means a new instruction took priority. |
| `witness_native_reaction` | The result of attempting the official partner’s native reaction after cleanup. |

<details>
<summary>How the game detects a sighting and plays the bathroom reaction</summary>

[`EncounterWitness.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterWitness.lua)
requests at most one sample per second during unpaused playback. Replies
expire after two seconds and must still match the request and scene
revision. [`WitnessTrace.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B1/WitnessTrace.lua)
checks the nearest 24 potential observers within nine meters of either
participant, and tracks observers already present at arrival beyond that
limit. The [wall checks](gameplay-authoring.md#handle-witnesses-and-interruptions)
still apply when walls are lowered.

[`WitnessPolicy.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessPolicy.lua)
uses actions between distinct participants in the session. The action
definition’s `sexual_activity` must be `non_penetrative`,
`penetrative_non_coital` or `coital`. Both sightlines must be clear in
the same sample. Changing the name of a scene doesn’t change this test.

The ModKit rows below trace the reaction of the Zoi **entering** an
occupied bathroom.

| Table | Row | What it does |
| --- | --- | --- |
| `Howling` | `Howling_Use_Toilet_MoveAway` | Starts the bathroom witness response |
| `HowlingEffect` | `Effect_Howling_Use_Toilet_MoveAway` | Routes the reaction to the witness |
| `InteractionBag` | `Next_Self_Surprised_02` | Plays the surprise interaction, then chains to `Next_Self_MoveAway` |
| `Interaction` | `Next_Self_Surprised_02` | Runs `Next_Self_Surprised` |
| `Action_Interaction` | `Next_Self_Surprised` | `RotateTo`, then `PlayAnim` with `S1 = Self_Surprised` |
| `AnimCharacter_Interaction` | `Self_Surprised` | Standing, both hands. The two animation tracks use `ANIM_F_GetSurprised_Interaction_Montage` and `ANIM_M_GetSurprised_Interaction_Montage` |

[`HZoiGameplay_WitnessStartled`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/Content/JsonPatch/InteractionBag_patch.json)
calls the `Next_Self_Surprised_02` **interaction** directly. The stock
bag would also chain into `RunAway` with `F1 = 250`, and the bathroom
script would add `Emotion_Surprised_By_Toilet`. HZoi Gameplay supplies
its own moodlet and a separate `HZoiGameplay_WitnessWalk` using `ClickMove`.

[`WitnessReaction.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessReaction.lua)
records existing orders and queues the surprise first. Only after the
game accepts it can HZoi Gameplay cancel the original action by its exact
queue ID. A refused flinch leaves the original order intact. The handler
checks the witness, interaction bag, target for the flinch and available
queue IDs before acting on a callback. It leaves unrelated orders queued.

After the finish callback, [`WitnessNative.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessNative.lua)
checks the queue and path again. A new player order makes the handler
withdraw its own pending reaction. Each pending step times out after
15 seconds of running simulation. Reloading the world clears pending
reactions and cooldowns.

</details>

## Outcome moodlets and personality

HZoi Gameplay evaluates each participant separately after cleanup.

| Outcome | Default moodlet |
| --- | --- |
| Both finish | **In Sync** for both |
| Only one finishes | **Satisfied** for the Zoi who finished and **Out of Sync** for the other |
| Neither finishes before manual Exit | **Unfinished Moment** |
| Neither finishes before an ordinary walk-in stops the session | **Awkward Timing** for a participant unfamiliar to that witness, unless a witness moodlet replaces it |
| An official partner catches the pair | Only witness-specific moodlets can apply, even if the pair goes on to finish |

A participant can get one completion or Exit moodlet and one separate witness
moodlet. More specific triggers win within each category. Ties favor nature,
then characteristic, then aptitude, in the order listed in
[`TraitOutcomes.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/TraitOutcomes.lua).
When only one Zoi finishes, the [writing catalog](encounter-writing/README.md#how-the-list-is-sized)
shares action-specific log and follow-up lines across moodlets with the same
outcome. Each Zoi still gets the moodlet chosen by the personality rules.
For example, a Perfectionist can get **Out of Order** when only one Zoi
finishes. A Recluse can get **Nowhere to Hide** after a stranger walks in.
Charmer can strengthen **In Sync**, **Satisfied** and positive completion
replacements from a characteristic or aptitude.

[Outcome rules](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterConsequences.lua) ·
[English moodlet texts](../prototype/queen-bed/moodlet-text.csv) ·
[Locale catalogs](../prototype/queen-bed/localization/)

### SceneZOI failure signals

An accepted invitation, an accepted SceneZOI request and actual playback
are three different milestones. Look for `session_started` to confirm
playback. A request can still fail during preparation. HZoi Gameplay
settles the attempt from `session_start_failed` or `session_ended` and
can ask `get_session_result` if the end event goes missing.

[`EncounterLedger.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterLedger.lua)
keeps the highest confirmed completion count for each Zoi so repeated
updates don’t apply a need change twice. Final relationship rewards and
participant moodlets require all four conditions.

- Playback actually started.
- The framework finished normally or this HZoi Gameplay invitation
  requested a stop for `witness_sighting` or `caught_by_partner`.
- SceneZOI confirmed cleanup.
- Every participant’s final task count is known.

A missing result or technical stop leaves verified need changes in place.
A confirmed cheating incident can still reach inZOI after restoration.
Read the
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
5. Try a manual invitation on a date, then let the same pair resume
   autonomy. Check that the date group stays together and the pair does
   not repeat autonomously that date. Compare a manual venue choice
   with an automatic search after the same inviter last used a bed.

### ID preview regression cases

Use [the preview setup](encounter-memories.md#autonomous-texts-in-the-preview)
and compare the phones with `gameplay_runtime/history.cfg`.

| Try | Expected result |
| --- | --- |
| Switch control to the recipient before a reply is due, then repeat with an uncontrolled recipient and autonomy on. | The player keeps the three choices while in control. An automatic reply records `text_auto_reply`. Only a confirmed `text_reply` changes the pair's odds. |
| After **Yes**, fail an approach, then start the same pair through **Have Sex**. Repeat with **Have Sex Here** and reverse the inviter. | Only playback records `text_interest_used`. Neither manual route records a new `initiative_cooldown`. Existing cooldowns keep their deadlines. |
| Let a sender on cooldown try the same pair autonomously after **Yes**. Check another partner too. | Only the original pair can record `initiative_interest` with `cooldown_bypassed=true`. Successful autonomous playback records the sender's new deadline. |
| Compare **Later** and **No**. | `text_reply` records 120 or 1,440 minutes respectively. The original sender closes each thread once, in their own voice. Both partners can still invite manually. |
| Stay with a participant through two activities, then compare both logs and the follow-up. | Check `ambient_requested` against `ambient_status` for delivery. Both `memory_log` entries describe the same action. Compare `text_scheduled` with `text_dispatch` to distinguish a draft from a send attempt. |

### Walk-in regression cases

Use an active encounter and a spare bed in view of both participants.
Begin each interruption test with a fresh encounter and a witness outside
their cooldown, unless the case specifically tests a repeat.

| Test | Expected result |
| --- | --- |
| A stranger autonomously chooses the spare bed | They stop on approach, turn, flinch once and try to step away. They can choose the bed again without another flinch. |
| Order the controlled witness to sleep | The same interruption can occur. There is no toilet moodlet, second retreat or stuck task. |
| Repeat the order during the flinch, then in a separate run during the walk | The new order wins both times. Existing unrelated orders survive. Check `player_order` in the reaction history. |
| Compare highest Romance scores just below 30, at 30 and at 60 | The speech pool changes at 30. At 60 the witness stays without flinching. Check each participant’s vote separately. |
| Watch a second encounter within 60 running seconds, then a fresh one after cooldown | The second sighting can still draw a vote. Only the fresh one after cooldown can interrupt that witness again. Another witness has an independent timer. |
| Try a seated witness, a cooperative action and a blocked retreat | No standing flinch while seated, no canceled cooperative action and no forced movement through an obstruction. |
| Compare a ghost, a closed door and an official partner with a clear view | The first two produce no sighting. The official partner follows the cheating path once after restoration. |

For more cases, see the [in-game invitation tests](../prototype/queen-bed/README.md#test-in-game),
[venue test matrix](../prototype/queen-bed/npc-venues.md#test-the-venue-search),
and [release verification](release-build.md#verify-the-release-zip).
