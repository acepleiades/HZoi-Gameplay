# Encounter memories, dialogue and messages

**Design proposal and to-do list** · Based on HZoi Gameplay 1.7.0,
SceneZOI 1.15.2, HZoi 1.9.0 and inZOI ModKit build 17819.

**One shared moment, two different accounts.** Choose an action both partners
actually shared. Let each Zoi notice a different detail and interpret it
through their own personality. A remark during the encounter, a private
memory and a message to a partner should each serve a different purpose.

This is a writing and implementation plan. The [encounter guide](encounter-design.md)
describes current gameplay. The catalog below contains writing assignments.
The [2,816 English Relationship Log entries](encounter-writing/en/relationship-log.csv),
[722 pre-encounter texts](encounter-writing/en/before.csv),
[4,189 follow-up texts](encounter-writing/en/after.csv),
[1,653 additional replies and closings](encounter-writing/en/mutual.csv)
and [8,526 in-session speech lines](encounter-writing/en/speech.csv)
are ready for local review in English and [Japanese](encounter-writing/ja-JP/).

## Writing and personality decisions

**Keep these decisions when revising the prompt, catalog or translations.**
HZoi Gameplay adds intimate sexual encounters to inZOI. The in-game characters
(called Zois) simulate human beings. HZoi Gameplay currently features only
encounters between two consenting adults. Either Zoi can be controlled or
act autonomously. Lines are written ahead of time. Each ID has one fixed
text in each language. The game never sends gameplay data to a writer.

### Where each kind of writing belongs

- **Live speech** happens during an act both Zois have already agreed to.
  Let a reaction stand on its own or invite a brief response from the
  partner. Keep fresh invitations, stop votes and withdrawal decisions
  out of ambient speech.
- **Interruptions** already have owners. HZoi Gameplay handles a witness
  walking in and the participants deciding whether to stop. SceneZOI
  Pregnancy handles disagreement about going without a condom, including
  an end to the session when its rules call for one. Ambient lines yield
  to these systems. Never script an interruption, a condom decision or a
  continuation through a stop as part of the couple's chatter.
- **Before an encounter**, texts can be frank sexting between interested
  partners. Keep the actual interested, later and no buttons distinct.
  Each answer gets one brief acknowledgment from the sender. Only a callback
  can claim a past act. A text does not book a venue or replace the invitation.
- **After an encounter**, let a Zoi admit by text what they could barely
  say aloud. Pick a verified act and use the sender's side of it. The three
  replies come from one set. The original set works even if the sender
  felt differently. The mutual set offers praise, teasing or a challenge.
  The sender closes once in their own voice. In `after.ask`, the recipient
  asks if the sender could tell what they felt or wanted in that moment.
  This lets the sender answer how much they sensed without inventing facts.
- **Relationship Log** entries are private, brief descriptions for the
  player. Follow SceneZOI Pregnancy's English convention. Use past tense,
  first person for the owner, singular *they* for the partner and *we* for
  shared facts. Avoid *you* and *your*, direct quotations and dialogue.
  Aim for one or two sentences, usually 45–100 characters. Name the act
  plainly and keep any emotional interpretation on the owner's side.
  Personality belongs in what they remember. Keep the language factual
  even when the corresponding bubbles or texts are graphic.

### Approved writing method

Use the [second pilot workflow](encounter-writing/README.md#approved-second-pilot-workflow)
for the Relationship Log, pre-encounter texts, standalone remarks and
follow-up texts. Keep the [sofa method](#use-the-sofa-review-as-the-reference-for-live-exchanges)
for two-person speech. Together they cover ten writing tasks. The reference
is the edited selection. The role checks, alternate takes and reading
the choices under different openers are part of how we produce it.

A Zoi who can barely say something aloud may be quite explicit over
the phone. Compare the same personality across all three formats.
The log records the act, the spoken line catches a reaction and the
text can admit what they held back. Keep the register specific to
the character. The player should still be able to distinguish each
choice without seeing an internal label.

### How the Zois should sound

Use Venice for candid, sexually explicit speech and sexting. Write what
someone would actually say or type. Use contractions, abrupt requests,
fragments, ordinary dirty words and different sentence lengths. A live
bubble lasts about 4.5 seconds. Try saying the line in one breath,
usually 2–8 words. One or two words can be enough. The player can see
the action. Let a verified gesture shape the reaction without narrating it.
Cut explanations, generic declarations of intimacy and repeated openings.

**Why vary the openings?** In an unshipped draft of 110 live lines,
31 of the 36 openings contained *what*. Asking everyone to name a
preference made very different Zois sound like interviewers. The simile
“like butter on toast” also took the speaker out of the moment.
Give them an immediate reaction instead. A trait can shape who takes
the lead, how bluntly they speak or where they hesitate. Avoid acting
out a stereotype or turning a job into a metaphor.

Let the game’s existing personality information imply sexual tastes and
behavior. Make confident choices. A Recluse is submissive. A Zoi who
performs an act can still want the other person to direct it. A dominant
Zoi can be on the receiving end. Neither animation role nor invitation
direction assigns power. Use tenderness, restraint, eagerness, embarrassment
about admitting a desire, testing how bold to be, consensual power play,
dirty commands, teasing or sexual insults where the voice calls for them.
A line can express a wish or play a role without inventing a new action,
physical restraint, a partner's reaction, or a past conversation.

Use only existing natures and characteristics. No kink system, new traits,
likes, dislikes, persistent preference scores or extra player settings.
The interpretation is an authoring choice. It never changes eligibility,
autonomy, animation selection, moodlet scoring or how the encounter ends.

### Equal coverage for all personalities

The [nature directions](encounter-writing/voices.csv) give all 18 natures
their own voice, plus a neutral fallback. The [characteristic directions](encounter-writing/characteristics.csv)
cover all 18 characteristics represented in the encounter outcome rules.
These are two separate dimensions. No characteristic has automatic priority.

| Nature | What drives the voice |
| --- | --- |
| Perfectionist | Exacting about timing, pressure and technique |
| Innovator | Inventive variations on what the two are doing |
| Recluse | Submissive, intensely private, unexpectedly explicit in a few words |
| Socialite | Loves attention and knows how to draw a partner out |
| Go-Getter | Impatient, driven and intent on getting results |
| Visionary | Turns a particular touch into a spontaneous idea |
| Individualist | States desires on their own terms without seeking approval |
| Explorer | Curious about a specific sensation and what else feels good |
| Intellectual | Draws sharp distinctions and can be disarmingly blunt |
| Sentinel | Discreet, deliberate and excited by privacy |
| Rulebreaker | Enjoys impropriety, dares and testing verbal limits |
| Troublemaker | Irreverent jokes, cheeky provocation and fast comebacks |
| Adventurer | Hungry for intensity and willing to push the pace |
| Authoritarian | Dominant, gives orders and expects exact attention |
| Leader | Takes charge through confident guidance and praise |
| Pacifist | Tender, attentive and frank about mutual pleasure |
| Idealist | Loses composure over a particular personal detail |
| Charmer | Affectionate, seductive and sexually direct |

| Characteristic | What it brings to a line |
| --- | --- |
| Extroverted | Openly vocal enjoyment and an appetite for dirty answers |
| Introverted | Very private, startlingly frank admissions |
| Cheerful | Eager delight and shameless enthusiasm |
| Depressed | Understated wants and a dry, honest voice |
| Clumsy | Flustered wording and accidental candor |
| Bookworm | Precise words, double meanings and vivid recall |
| Emotionally Needy | Craves attention and reassurance, can sound possessive |
| Fitness Enthusiast | Physical challenge, endurance and competitive energy |
| Lively | Impulsive, impatient bursts of desire |
| Neat Freak | Fussy attention to the exact sensation of contact |
| Childish | Playful adult humor and mock impatience |
| Genius | Smug, incisive observations about what works |
| Slacker | Indulgent, wants to be spoiled and let the partner do the work |
| Materialistic | High standards, comfort and an appetite for luxury |
| Malicious | Dominant, taunting, occasionally insulting |
| Workaholic | Clipped urgency and pleasure that breaks concentration |
| Wandering Heart | Practiced flirting and the pleasure of being noticed |
| Devoted | Intense attention to the particular partner and their touch |

### Make each voice a choice

Write the defining behavior into the assignment. A Leader gives confident
praise, an Authoritarian issues a command and a Recluse asks to be led.
Even if all three want the same thing, their words should reveal who
is speaking. Encourage dirty talk and consensual verbal power play where
they express that character. Keep genuine tenderness in voices that
call for it. Cut generic reassurance and explanations of feelings from
live speech. Keep private log entries factual.

**Speech and messages.** Resolve each side from the action. A penis
role means a man and a vulva or vagina role means a woman for this
writing convention. A hand, mouth or receiving anal role leaves that
side open. Keep those lines in direct address. Never infer one role
from the other. In a reply, the original actor can be the addressee.
**Relationship Log entries always keep singular they**, including for
known roles. These choices affect English copy only.

For Malicious, assign **14 direct insults across 84 live alternatives**.
Seven address women and seven address men. The other 70 taunt through
demands, selfishness or wit. The [placement table](encounter-writing/catalog.py)
uses four openings, five replies and five remarks. Both mutual actions
have a placement on each side. Two actions with neither side specified
use only taunts. This describes the catalog. Playback frequency depends
on the scene, the selected voice and what the pair has already heard.
All characteristics retain the same coverage and selection priority.

### Use the sofa review as the reference for live exchanges

**Decision.** Use the [openings-first workflow](encounter-writing/README.md#write-live-exchanges-in-two-stages)
for future actions and scene variants. In the sofa fellatio review, the
author tried **Random pair** repeatedly and found the exchanges read well
across different personalities. Keep that reader as the quality reference.
This feedback covers the method and the sampled exchanges. Individual
pairings still need their own editorial decisions.

The earlier Visionary and Pacifist example showed why compatible labels
alone can produce a poor exchange. A reply can express affection yet
sound unrelated to what the partner just said. Choose the openings first.
Give the reply writer every opening the answer might follow, one direction
and conversational purpose at a time. The answer has to sound natural
after any **one** of those alternatives, in the answering Zoi’s own voice.

The reference combines a reusable action (`fellatio`) with a smaller
set of scene cues (`sofa_kneeling`). Use the same action lines at other
venues when the evidence matches. Keep each exchange entirely within
one set. If a specific pairing fails, reject that ordered pair of lines
and check that the two personalities can still talk through the action.

**Second editorial pass.** Follow the [editor’s brief](encounter-writing/editorial.md).
Compare voices side by side and read every candidate exchange in order.
After editing either line, recheck every pairing that uses it. Flag
repeated openings across batches. Preserve the first draft and the
reviewed pilot. Keep proposed revisions separate for comparison.
IDs, evidence and gameplay rules stay fixed.

### Characteristic selection for live speech

The [preview selector](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/DialogueSelection.lua)
tracks each pair separately. Two Zois who meet again can remember earlier
choices even after other sessions have played. World reload clears the
history. Speech keeps up to 64 pairs and uses a private random sequence
for each. Choosing live dialogue never consumes an invitation or witness roll.

1. Read each Zoi’s nature and existing characteristics once when the
   encounter starts. Keep the profile on the encounter record. A missing
   nature uses the neutral `plain` voice.
2. Consider only the current visit’s verified primary actions. Give the next
   turn to the pair that has waited longest, starting with pairs that have
   had no opportunity yet. Prefer a less recently discussed action.
   Pick both speakers and all their evidence from that one directed act.
   Keep the two directions of a reciprocal act distinct.
3. Shuffle **ten opportunities** at a time for this pair. Keep using the
   shuffle within a visit, after a scene change and across encounters.
   Plan three remarks and two chances to start an exchange for each Zoi.
   Avoid repeating the same planned lead and format back to back, even at
   a shuffle boundary.
4. Prefer each speaker’s own nature on their first line with this
   partner. Later turns can also use compatible characteristics.
   Apply the [voice exclusions](encounter-writing/catalog.py) to each
   speaker. A Recluse skips Malicious lines. A Leader or Authoritarian
   skips Slacker openings that hand over the lead.
5. Match the opening and reply **before** submitting either. Both must
   describe opposite sides of the same moment and have
   [complementary intents](encounter-writing/README.md#match-live-openings-and-replies).
   A reviewed moment also requires approval for those exact IDs in order.
   On first contact, prefer the detailed exchange when both Zois have its
   cues and the lines fit. Otherwise use the underlying action for both.
   Once both have spoken, detailed and action-only exchanges can compete.

   Every nature has **three action openings and all five kinds of reply**
   on each side of each of the 14 actions. A preference affects frequency.
   It never rules out a partner. Keep the preferred intents in
   [intents.csv](encounter-writing/intents.csv) and use
   [action-voices.csv](encounter-writing/action-voices.csv) for each
   speaker’s two other openings and delivery. The 21 detailed moments
   keep their existing, smaller sets.

   For example, the Visionary can ask about a sensation, express affection
   or tease. The Pacifist can answer all three in their own voice. If an
   editor rejects the sofa exchange #007 → #112 in batches 563–568, both Zois can still
   converse through the underlying action. The opening can still work
   with a different approved reply. Reversing who speaks first draws on
   the Pacifist’s own three openings.

   Exclude the last three delivered line IDs for **each Zoi**, including
   remarks and both parts of an exchange. This history follows the speaker
   across partners and encounters until the simulation resets. The cache
   holds up to 128 speakers. A recent reply rules out the whole exchange,
   even with a new opening. Among eligible combinations, prefer those
   outside the pair's last 32 selections. Break ties with a weighted draw
   using the product of the two weights.

   | Assignment | Relative weight |
   | --- | ---: |
   | Preferred or detailed opening | 4 |
   | Second opening or characteristic opening | 2 |
   | Third opening | 1 |
   | Preferred, detailed or characteristic reply | 2 |
   | Other action reply | 1 |

   For the Visionary and Pacifist, the three fresh action choices have
   weights 4, 4 and 1. The Pacifist’s preference for warmth doubles the
   weight of the second opening. Once every available exchange is in
   recent history, favor combinations outside the last three complete
   turns and give older lines priority. Standalone remarks retain their
   least-recent-first order. Track twelve recent directed actions.

   On a long loop, a speaker might have just one suitable remark. If
   the planned turn would repeat one of the last three, try changing
   format, then changing who leads. Check other verified activities for
   this pair before allowing a recent line. When no compatible turn
   remains, shorten the exclusion window one step at a time, oldest
   first. Two available remarks alternate and a single choice can repeat.
   A canceled reply never enters the history.

   If editorial decisions exhaust the available matches, try one neutral
   voice under the same rules, then a standalone remark by the original
   speaker. Never send an unanswered opening. Without a supported action,
   stay silent.
6. Submit the remark or both lines of an exchange on one ticket. Advance
   the shuffle only when the lead line reaches dispatch. Count a complete
   exchange only when the reply reaches dispatch. A canceled reply stays
   unheard for that speaker. Duplicate, stale and unrelated tickets cannot
   advance the history.

### Full writing sets and future packs

The [inventory](encounter-writing/README.md) keeps every original ID.
The five additions below brought the catalog to 13,134 assignments.
Expanding the action exchanges adds 3,024 blank assignments across all
14 families. With both sets of follow-up replies, each family now has
956 assignments across both roles. This includes the two mutual
activities. The optional 96 extra variations remain outside this version.

| New family | Evidence and use |
| --- | --- |
| `breast_job` | Most frequent gap in the OARE and OA3PP sample, present in 12 distinct sets, ten without idle tags. |
| `tribadism` | Mutual contact. Scissoring is one possible pose. The action alone does not establish the pose. |
| `penis_to_penis_rubbing` | Mutual penis-to-penis contact. SceneZOI resolves `frot` to this ID. Keep `grinding_penis` separate because its actor role requires a vulva. |
| `anal_fingering` | Keep the hand and receiving side in the declared direction. |
| `anilingus` | Share wording appropriate to both `anilingus` and `anal_licking`. |

The sample contained 233 distinct OARE and 243 OA3PP multi-person
animation sets after excluding solo scenes, automatic transitions and
one duplicate speed list. It measures the author’s catalog. The other
additions anticipate future content. Hand Placement still understands
all its regions. An unusual hold never requires another set of dialogue.

Use `fellatio` wording for `deep_throating` when the roles match. Keep
all other supported actions distinct. Auto may consider `anal_sex` for
any compatible pair. The pack still supplies the animation, compatible
role bindings and a path to both Excitement goals. Pregnancy’s vaginal
contact signal stays specific to vaginal intercourse.

### Pair evidence in a larger roster

Current invitations, walking and native relationship rewards remain
two-person features. The writing preview can process a verified,
HZoi Gameplay-owned roster with more participants. A debug start or
another add-on’s session cannot create these memories.

Suppose A and B have vaginal sex while A performs vaginal fingering
on C. Each activity establishes its own pair. The preview can write
A’s account with B, B’s with A, A’s with C and C’s with A. B and C
have no shared memory, pending message or conversation from this evidence.
The same rule applies if neither speaker sent the original invitation.

- Use the action’s actor and target. A second performer on the same
  action does not create a second act. Ignore a hold involving a different
  partner, a self-action or a spectator. A scene-wide tag such as eye
  contact cannot identify a specific pair in a larger roster. Keep
  individual poses such as kneeling and directed gestures. Skip poses
  such as `facing_partner` that leave the partner unnamed.
- For mutual actions bind the two existing viewpoints in stable ID order
  so a mirrored duplicate cannot count twice. Neither viewpoint implies
  physical leadership.
- Share one timer across all verified pairs in the session. If both
  actions continue, A–B and A–C take turns every 16–24 seconds. If only
  A–B remains active, that pair gets each opportunity until the actions
  change again.
- Rank log evidence independently per pair. An Excitement completion
  can be linked only if that Zoi had one unambiguous primary act at the
  time. In this example A’s completion is ambiguous. B’s can still be
  linked to A–B. Never project an overall group moodlet or a third Zoi’s
  completion onto a private entry. A change involving only another pair
  cannot establish a return to a previous act.
- Store a separate follow-up and callback per observed pair. A later
  message can remember a different qualifying act from the log. Keep
  the sender’s perspective and the recipient’s three replies on that
  same act. Only confirmed sends rotate the writing history. A witness
  stop or official incident still suppresses further messages. Clear
  older threads when the corresponding pair actually shares an act.

Dedicated group dialogue and invitations remain future work. The current
catalog makes no claim about an additional participant in a line.

**Review before generation.** Compare the same action across all voices.
Swap giver and receiver. Check a reserved and an assertive speaker in
both roles, two assertive partners, and two reserved partners. Vary one
characteristic on an otherwise identical Zoi. Test a person with multiple
characteristics and a person with none. Check each opening against
every candidate reply. Check that each log describes only what its
owner could know.
Review the 24-line pilot before commissioning the full batch.

## Play the writing preview

For a local review, stage with `prepare-release.py stage --writing-preview`.
Select Japanese, Korean or Simplified Chinese in the game to use the
corresponding [Japanese](encounter-writing/ja-JP/),
[Korean](encounter-writing/ko-KR/) or [Simplified Chinese](encounter-writing/zh-CN/)
catalog. Each catalog covers participant speech, Relationship Log entries,
phone messages, reply buttons and acknowledgments. Other game languages
use English. The same menu command sends either kind of text, with a
pending follow-up taking priority.

For a routing check, use `--id-preview` to display IDs throughout.
Standard builds leave both previews disabled. Use a test save.
The game can retain the original messages and Relationship Log records
even after you change builds.

1. Click an eligible partner and scroll to the bottom of **More → Romance**.
   Choose **Send a Flirty Text**.
   Each Zoi needs the other's number. Switch to the recipient and open
   **Messages** to try a reply. Each answer to an opener gets one
   acknowledgment in the original sender’s voice. Leave the recipient uncontrolled with autonomy on
   to try a delayed reply. Texting never books a venue or accepts an invitation.
2. Start a regular HZoi Gameplay encounter. Stay on a supported activity
   for three seconds, then leave it running in manual mode for a couple
   of minutes. Watch for remarks and exchanges about 16–24 seconds apart.
   Switch to a Zoi outside the encounter. The pair can keep talking.
   Pausing freezes the timer, and a witness or a higher-priority decision
   can interrupt a turn. SceneZOI debug starts bypass HZoi Gameplay.
3. After a normal ending, compare the pair's **Relationship Log** from both
   sides. The two IDs refer to one verified action. The action supplies
   the `actor` and `target` roles independently of who invited whom or
   who performs the motion. Mutual roles have equal standing.
   The last part can identify a personality, a moodlet or an event.
4. Use **Send a Flirty Text** again to try the pending follow-up right
   away. Otherwise the invited partner can send it after 30–90 game minutes
   if autonomy and phone availability allow, once the pair is at least
   three metres apart. When both partners belong to the active household,
   inZOI can decline NPC sends even when their phones work. The preview
   then checks that both phones can receive messages. It still requires
   sender autonomy, both numbers, no blocks and no pending replies.
   A temporarily unavailable phone gets another check every 15 game
   minutes until the draft expires six hours after the encounter. A block
   or pending conversation cancels automatic delivery. The pair gets a
   one-day wait after dispatch before the next follow-up or automatic
   opener. A subsequent opener can refer back to that moment. A witness
   stop or a partner catching the pair suppresses that follow-up and callback.
5. Switch to the recipient. Check their three reply options against their
   role in the remembered act and the [reply rules](#when-should-a-zoi-text).
   After answering, inspect both phones.
   The last message should come from the original sender and fit the
   chosen branch. A follow-up never earns an invitation cooldown bypass.

A callback keeps the verified action and the sender’s role from that pair’s
memory. Both the callback and its acknowledgment use the sender’s
current voice, including the fallback if a personality is unavailable.
A personality change leaves existing log entries alone.

The preview keeps draft and callback data in memory for this loaded game.
Reloading clears them. For troubleshooting, check `gameplay_runtime/history.cfg`
for `ambient_requested`, `ambient_status`, `memory_log`, `text_scheduled`,
`text_dispatch` and `text_preview`. The remaining checklist describes the
full design, including work for the eventual written version.

### Autonomous texts in the preview

Try two eligible partners with each other's numbers. Enable autonomy for
the sender and keep them apart. Both must be loaded and awake. Try
different properties or separate rooms at least eight metres apart. An
ordinary activity can continue through the exchange. A restricted event,
pending invitation, session, blocked number or unanswered thread can
prevent it. A pending follow-up takes priority.

- The first opportunity comes after 5–60 game minutes. Later checks are
  spaced 45–120 minutes apart. These are opportunities, not appointments.
  The scheduler uses the existing roster and checks at most four senders
  per pass, at least five game minutes apart. Candidates on another property
  get triple the weight of a candidate in another room.
- An automatic opener gives its sender eight hours before another one.
  An opener gives this pair 24 hours before another automatic opener.
  The sender's personality and mood influence the opening. With a verified
  memory there is a 35% chance of a callback unless the last opening
  already used one.
- The player chooses for the controlled recipient. After 5–30 game minutes,
  an uncontrolled recipient with autonomy can answer according to their
  personality, current mood and how the sender opened. The preview checks
  again when either partner is busy. Automatic replies expire after six
  hours. It watches for player replies for up to 24 hours, until a newer
  exchange, shared playback or a reload. This applies to pre-encounter
  texts only.
- See [the reply rules](encounter-design.md#texting-before-an-encounter-local-preview)
  for the one-use cooldown bypass and the two deferrals. Check
  `text_opener`, `text_auto_reply`, `text_reply`, `initiative_interest`
  and `text_interest_used` in the diagnostic history. Only a confirmed
  answer in the native phone thread changes the invitation odds.

## Writing inventory

Start with the [24-line pilot](encounter-writing/pilot.csv).
The [writer's guide](encounter-writing/README.md) explains the IDs, the
evidence behind each assignment and how to return a batch. The full list
contains **17,906 assignments** before translation. The pilot
uses IDs from this list and doesn't add another 24.

| Sheet | Assignments | Contents |
| --- | ---: | --- |
| [Relationship Log](encounter-writing/relationship-log.csv) | 2,816 | Private recollections from both sides, including different outcomes, interruptions and verified repeat visits |
| [Live speech](encounter-writing/speech.csv) | 8,526 | 1,834 standalone remarks, 2,842 openings and 3,850 replies about the current action |
| [Texts before](encounter-writing/before.csv) | 722 | 76 new openings, 532 references to a previous encounter, 57 replies and 57 acknowledgments |
| [Texts after](encounter-writing/after.csv) | 4,189 | 2,536 possible first messages, 1,596 action-specific replies and 57 sender closings |
| [Mutual follow-ups](encounter-writing/mutual.csv) | 1,653 | 1,596 action-specific replies and 57 sender closings for eligible first messages from `after.send` |

Each verified pair can produce two accounts, a short exchange during
play and, occasionally, **one** follow-up thread. The catalog keeps
the assignments separate from reviewed wording. Public releases omit
the writing preview.

## What should the Zois remember?

Two sexual partners have an HZoi Gameplay encounter in the sofa. One gives the other a handjob.
They change positions, then the player returns to HZoi Sofa Idle and
chooses **Exit**. If we write the Relationship Log entry using only the
last scene, both Zois will remember sitting on the sofa together.

The [HZoi sofa handjob scene][sofa] gives us a much better one. The
female Zoi gives the male Zoi a handjob (`handjob`), he holds her waist
(`holding_waist`), and they look each other in the eye (`eye_contact`).
In this example, she is the action’s **actor** and he’s its **target**.
Either one can invite the other, speak first or send the follow-up.

### Same scene, different perspectives

Keep the sofa scene and roles fixed. Vary one fact at a time.

| Evidence | Her writing assignment | His writing assignment |
| --- | --- | --- |
| Both finish by the end. She’s a Visionary and he’s an Idealist. | `log.sofa_handjob.actor.PerfectImprovisation` — the handjob, his hand at her waist and her sense of improvising together | `log.sofa_handjob.target.TheWorldWentQuiet` — the same handjob, eye contact and the quiet he remembers |
| Only he finishes. She’s Emotionally Needy and he’s a Perfectionist. | `log.handjob.actor.OutOfSync` — she wanted more time. She keeps the Stay Close moodlet | `log.handjob.target.OutOfOrder` — he focuses on the uneven ending without identifying who finished |
| An unfamiliar witness stops the encounter. She’s a Recluse. | `log.handjob.actor.NowhereToHide` — the act and her embarrassment at being seen | `log.handjob.target.seen_stop` — his account of the act and the interruption if he has no more specific witness response |
| Same act, but another pack omits the waist hold | Use an action-only ID such as `log.handjob.actor.PerfectImprovisation` if that result still applies | The eye-contact variant remains valid if the sofa and eye contact are confirmed |

The same evidence can lead to very different **kinds** of writing. While
the action is playing, `live.ask.sofa_handjob.actor.Artist` can prompt
`live.reply.sofa_handjob.target.Dreamer`. Her `closeness` opening fits
his `warm` reply. Neither side knows the ending.
Later, `after.send.sofa_handjob.actor.PerfectImprovisation` lets her bring up
the action with him. In the first row both finished, so he can choose
`mutual.praise.handjob.target.Dreamer`, `mutual.tease.handjob.target.Dreamer`
or `mutual.challenge.handjob.target.Dreamer`. If he teases her, her
closing uses `mutual.ack_tease.free.sender.Artist` if Artist is still her
personality when she sends the opener. No reply requires access to her
private log.

### What the catalog covers

- [Moments](encounter-writing/moments.csv) cover 33 paired HZoi 1.9.0
  activity scenes in 21 situations. Single and queen versions share the
  same writing when their action and detail evidence matches. Three
  situations use optional AAL animations. The 14 [action-only sets](encounter-writing/actions.csv)
  cover the opening and intercourse actions in the [Auto policy](autonomous-scene-start.md#automatic-action-policy),
  including ones other packs can supply. This list gives writers scope.
  It has no effect on eligibility, navigation or playback.
- [Voices](encounter-writing/voices.csv) give each of the 18 natures a
  distinct approach to memory, speech, initiating a text, following up and
  answering. A neutral voice handles missing personality information.
  Logs and action-based messages name the action from the speaker’s side.
  Live speech can rely on what both partners are doing right now.
- [Outcomes](encounter-writing/outcomes.csv) cover the five default moodlets
  and all 47 personality rules in [`TraitOutcomes.lua`][traits]. The same
  nature can produce very different memories depending on characteristics,
  aptitudes, who finished and whether someone walked in. [Selected combinations](encounter-writing/spotlights.csv)
  give particular scenes extra writing for those results. Other combinations
  have an action-only version. For a partial ending, ten trait moodlets
  share the writing for Satisfied or Out of Sync according to who finished.
  Out of Order keeps a separate account that leaves the finisher unspecified.
  Each of these three has both sides of 14 actions for the log and the
  follow-up, for 168 assignments in all.
- [Special cases](encounter-writing/events.csv) cover returning to an action,
  reliably timed completions and whose partner witnessed an encounter.
  A verified finish during an action is stronger evidence than a final tally.
  Never assign the final tally to the most memorable action by default.

### Choose a voice for each Zoi

1. **Bind the moment first.** Pick one directed action and one visit for
   both accounts. For each speaker, test the detail in that side’s column.
   On the sofa the waist hold runs in the reverse direction. Never borrow
   a gesture, a tag or a venue from another visit. A missing detail
   drops only that side to the action-only set for individual accounts.
2. **During play, match the two voices.** Apply the
   [selection rules](#characteristic-selection-for-live-speech) after
   the act and side are known. For a two-line exchange both speakers
   need their respective cues for the same moment. If either cue is
   missing, use action-only wording for both. Neither line can depend
   on an outcome, an invitation direction or a future stage.
3. **At cleanup, reuse the actual decisions.** Capture the two selections
   already made for each participant by [`EncounterConsequences.lua`][consequences].
   Keep the completion and witness results separate. Reuse the winning rule
   and default, including the suppression rules. Do not independently roll
   traits, re-evaluate needs later, or grant a second moodlet. The
   [outcome rules](encounter-design.md#outcome-moodlets-and-personality)
   resolve specificity first, then nature, characteristic and aptitude.
   Strip the `HZoiGameplay_` prefix and strength-only `_Romantic` suffix
   for lookup. Charmer (`Romantic`) still has a full voice of its own.
4. **Give a consequential interruption priority.** After an official incident
   use the applicable witness result or the correct `caught_self` or
   `caught_other` account. After an ordinary witness stop use the selected
   witness result, `AwkwardTiming` if applicable, or `seen_stop`. A sighting
   that let play continue can color a memory without implying it ended the
   encounter. Mention being seen during the selected act only with evidence
   from that visit. Suppress follow-up sexts after an official incident or
   witness stop, including when the official vote allowed play to continue.
5. **For other endings**, prefer a matching personality outcome over the
   default. Try its scene-specific row and then its action-only row. With
   no special reaction, rotate among eligible nature, default and verified
   [event](encounter-writing/events.csv) variants. Use a complete action-only
   neutral row as the last option. Omit a line if nothing fits. Never use
   another person’s trait, a different action or an unverified result to
   fill a gap. The two accounts can disagree about how it felt.
6. **Avoid repeating the same thought.** Use the last three selected log
   IDs and last three confirmed follow-ups per speaker and partner. Log
   ranking stays stable. After an initial follow-up, choose randomly
   among fresh, equally valid variants. If the selected activity would
   repeat a recent opening for either speaker, try the other verified
   activities for this pair before repeating. Keep both perspectives and
   all three answers on the chosen activity. An automatic pre-encounter text
   still uses mood and nature weights. Manual openers draw from all four
   styles before repeating. Keep all writing decisions separate from
   the encounter outcome and store one decision per draft.

**Test the distinction.** Add Materialistic (`Snob`) to the Visionary
in the first example. On furniture, `ALittleLuxury` outranks
`PerfectImprovisation`. Only her account changes. Swap the inviter and
neither action role changes. Remove the furniture evidence and the
furniture-specific choice disappears. In a separate run let each Zoi
finish in a different scene. Both can get a shared-success outcome, but
neither writer may place both completions in the sofa scene.

## Implementation order

| Order | Work item | What we already have | First proof |
| --- | --- | --- | --- |
| 1 | [Relationship Log](#1-write-one-memory-from-two-points-of-view) | SceneZOI playback history and Pregnancy's tested native writer | Two perspectives on one real action, still present after reload |
| 2 | [In-scene speech](#2-let-the-participants-speak) | SceneZOI’s speech queue and priority rules | One timely remark that yields to a protection conversation |
| 3 | [Texts and sexting](#3-send-messages-through-the-phone) | Native message bindings and branching post-date messages | A normal two-Zoi thread that still accepts ordinary messages |

Test phone delivery with the pilot before commissioning the whole catalog.
HZoi Gameplay can read the actions, roles and tags that SceneZOI already
exposes. Use the current scene for speech bubbles and the encounter’s
playback history for memories and texts. Other content packs can supply
the same actions. Pack authors can keep using existing scene fields.
The selector runs locally and reads registered actions from SceneZOI.
For example, a pack can declare `frot` or `penis_to_penis_rubbing`.
SceneZOI resolves both to `penis_to_penis_rubbing` before search or
playback. Auto treats it as an opening activity when a compatible
scene is available. The same 956 assignments cover both spellings.
A mirrored declaration gives the pair one shared moment and two
perspectives. An older framework without the definition skips this
option and can still offer other registered activities.

## 1. Write one memory from two points of view

### Collect facts once

- [x] Add a small `EncounterMemory.lua` module beside [EncounterLedger][ledger].
  In `observeSession`, consume only snapshots accepted by `Ledger.observe`.
  Scope the record to the current host instance, client, start request,
  session and verified pair. Include **Have Sex**, **Have Sex Here** and
  autonomous invitations. Switching the controlled Zoi changes neither role.
  A debug start or another mod's session is outside this first version.
- [x] On a current playing snapshot, use [Client.roles and Client.actions][sdk]
  to resolve roles to participant IDs. Keep the scene's `tags` and each
  role's `participant_tags` separately. Cache only useful details by node
  for the current encounter. The action history omits tags. An old reply
  must never replace the live scene used for speech.
- [x] When the encounter ends, read `snapshot.result_facts` before `release(attempt)`.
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
   Prefer a supported primary action over accompanying contact. For
   [Shower Rear Sex][shower-rear], retain `groping_breast` as a directed
   detail of `vaginal_sex`. Do not count two memories for the visit.
   An unsupported primary action with no matching row produces no line.
2. Count each combination of action type, actor and target once per visit.
   In [HZoi Sofa Rear Sex][rear], both Zois perform `vaginal_sex`. The
   two entries have the same actor and target but different performers.
   Keep both performers and count one act. Track who invited whom and who
   speaks separately. A waist hold or eye contact from a different scene
   cannot supply details for this one. In [Bed Mounted Sex and Kissing][mounted],
   the target is the performer. In [Standing/Kneeling Fellatio][standing],
   the thigh hold is self-directed. Neither changes who did the main act
   to whom.
3. Start with a two-second minimum per visit using `playing_seconds`, or
   a directly observed matching completion. Among eligible moments, prefer
   a reliably linked completion, then the longest total sampled time for
   the act, then the latest qualifying visit. Cap each visit's contribution
   at 30 seconds so one long manual loop needn't dominate. Break remaining
   ties by stable action ID and directed participant IDs. A `linked_*`
   assignment needs the relevant completion on a matching visit and an
   unambiguous action. If the completing Zoi is involved in two
   primary actions at once, omit that link.
   A `return` needs a confirmed intervening activity and intact history.
   Evaluate this history separately for each pair. Simultaneous actions
   in one visit count together, regardless of the order in the pack.
4. Select **once** for both viewpoints. Fall back from a specific act plus
   detail to the act alone. If `history_truncated` is true, use only the
   surviving, matched evidence. Skip an entry when there is no reliable
   match. Require a usable account for each side before starting the
   two writes. Choose complete translations by ID, never by concatenating
   fragments. An animation alone cannot tell us whether either Zoi had an
   orgasm, enjoyed the encounter, used a condom, became pregnant or
   changed their feelings about their partner.

**Example test.** Play HZoi Sofa Handjob for eight seconds, switch to
HZoi Sofa Rear Sex for half a second, then exit from HZoi Sofa Idle.
Both Relationship Log entries should describe the handjob. Repeat with
the other Zoi initiating the encounter. The same Zoi should still give
the handjob. If the player exits before either activity plays, neither
Zoi should get an entry.

### Commit the memory to inZOI

- [x] Use the existing `result.apply_outcome` branch after scoring
  and before release. The branch checks for a started encounter, complete
  task counts and cleanup. Require sampled playback separately. The branch
  also accepts Gameplay’s own witness stops. If a witness ended the
  encounter, use an entry that mentions the interruption when available
  and skip flirtatious follow-up texts. Skip failed starts, technical exits and unverified
  results. Keep this write independent of whether either Zoi earned points.
- [x] Follow Pregnancy's [NativeStory.remember][story] and
  [Aftermath][aftermath]. Create HZoi Gameplay's own
  `RelationshipRecord_patch.json` rows with `bIsImportant = false` and a
  single `DataList` entry with `ListKey = "1"` and a localized `DescTextId`
  per perspective. One row per meaning keeps the two accounts consistent.
  The record ID selects authored text. The call accepts no free-text
  argument.
- [x] Resolve the loaded owner and partner entity ID. Call
  `owner:GetComponent(inzoi.EB2ComponentType.Relationship)`, then call
  `relationship:TryAddRelationshipRecordData(partnerId, recordId)` once
  per direction under separate protected calls. Mark the session
  processed before dispatch. Record true, false or error separately.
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

## 2. Let the participants speak

The [pair’s shuffle](#characteristic-selection-for-live-speech) can select
a remark or an exchange each time the timer runs out.

- `live.remark` stands alone. A fragment, a sudden compliment or a
  rhetorical question can work if it needs no answer.
- `live.ask` opens an exchange. A quick check, a direct statement, a
  dare or a tease can all invite a reaction. A yes/no question is fine.
  No question mark is required.
- `live.reply` answers that opening from the opposite side of the same
  moment. A yes can answer “Do you like that?” but leaves “How does
  that feel?” unanswered. Match the [purpose of each line](encounter-writing/README.md#match-live-openings-and-replies)
  and check the wording of each proposed pair.

Let a quiet visit stay quiet. Drop pending lines if the scene changes
before dispatch. An eye-contact line from HZoi Sofa Handjob cannot carry
into HZoi Sofa Rear Sex. The handjob can still appear in the Relationship Log.

- [x] Submit participant speech from the preview tick in
  [VenueInvite][invite]. Keep the witness path at priority 50.
  Separate request IDs, keys and diagnostics let either path run
  independently, even when no witness is nearby.
- [x] Require `result.features.session_speech == 1` from `get_version`,
  a playing session, a running game clock and a matching live action.
  Use the existing observation stream regardless of focus. Wait three
  seconds after entering a visit. After every request, draw a new delay
  of 16–24 unpaused seconds from the pair’s private random sequence.
  Changing visits preserves any longer delay. Keep scheduling throughout
  playback, including a single manual loop. A missing delivery report
  leaves the history unchanged and the next opportunity on schedule.
- [x] Submit one `queue_speech` request with `session_id`, current
  `revision`, a stable occurrence `key`, `priority = 10`, `expires_in = 4`
  and one or two `lines`. Each line carries `speaker_id`, `target_id`,
  the native speech `row` and a display time of 4.5 seconds.
  Put a reply in the same request. Omit task holds and handoff. Skip the
  remark if the feature is missing or the queue rejects it.
- [x] Give ambient dialogue lower priority than witness speech (50) and
  Pregnancy decisions (100).
  [SceneZOI's speech queue][speech] can let an active ambient line finish
  up to 4.5 seconds before yielding. Avoid starting chatter during an
  observed decision or a walk-in. Never stall tasks, Auto or Exit.
- [x] Route `speech_changed` separately in the SDK event callback.
  Keep `speech_changed` in the event filter if replacing the default
  wildcard subscription. [Speech.lua][speech-code] sends a ticket update
  without the original start request ID. Route it before looking up the start request. Register the session and key before dispatch, then correlate by
  host, session, key and ticket. Keep the same client and carrier for
  `get_speech` or `cancel_speech`. Only `line_index` advancing establishes
  native dispatch. An accepted ticket alone does not.

**Acceptance test.** Leave HZoi Sofa Handjob running in manual mode.
Check the first line and several later turns. Switch to an unrelated Zoi
mid-exchange and verify that the reply still appears. Queue a witness and
a Pregnancy decision alongside an ambient turn. Check priority, pause and
fast-forward. Change stage and exit while a line is pending. No orphaned
reply, task hold or speech from a previous session should survive.
The [offline timing tests](../prototype/queen-bed/test-encounter-writing.lua)
cover long loops, skipped delivery reports and interrupted turns.

## 3. Send messages through the phone

### How the preview sends and confirms a message

[EncounterPhone.lua](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterPhone.lua)
calls `SendCustomMessagePlainText` on the sender’s B2 mobile message
component. It passes both entity IDs, the opener text and a
`FB1MobileMessageCustomResponse` with the three answers and closing keys.
The native reward `None_0` changes no relationship points. Leaving the
reward empty can stall the thread. Both Zois still need phone numbers.

The call returns no delivery result. Compare the newest message on
both phones with the previous entry. Match the text, direction and
evidence of a new entry. Report an unconfirmed send once. Never retry
it just because one phone updated later.

- [ ] **Verify both sides.** Compare `GetMessageList().MobileMessageListMap`
  before and after sending. Inspect the other Zoi's entry and its ordered
  `MobileMessageList`. Look for one new `MessageId` per thread, correct
  `bIsSend` direction, text, unread state and notification. Verify
  `bNeedResponse`, `bNeedResponseReply` and `bCanStartNewChat` in the UI.
  Open the phone, respond to an ordinary message, switch Zois, save and
  reload. No third-party or system conversation should change. If delivery
  is uncertain, record that and do not send again.

- [ ] **Interactive thread.** Use two eligible partners with each other’s
  numbers. Keep a third Zoi selected and check that only the intended
  pair receive messages. Repeat with an active date. Check each of the
  three answer buttons against its sent text and the sender’s closing.
  No appointment, reward or extra invitation should appear.

### When should a Zoi text?

A pre-encounter message can express interest without an earlier encounter.
A post-encounter message needs a verified action. Keep those two pools
separate, including their replies.

| Opportunity | First message | Response branches |
| --- | --- | --- |
| Before, without a memory | Player or autonomous `before.hint`, `before.suggest`, `before.play` or `before.close`. Autonomous openers require separation. | The sender closes Yes with `before.ack`, Later with `before.ack_later` and No with `before.ack_no`. Silence adds nothing. |
| Before, referring back | `before.callback` requires a retained, verified moment with this same partner and direction. | Use the same three choices. No assumption that the sender wants to repeat the same role. |
| After a normal ending | Once apart, let one sender revisit a verified act using `after.send`. Try 30–90 in-game minutes after the encounter, expiring after six hours. | The default choices are `after.echo`, `after.ask` and `after.end`. Each gets its matching `after.ack_echo`, `after.ack_ask` or `after.ack_end`. |
| Both partners finished | Use the same `after.send` opener. Messages about a witness or low hygiene keep the default choices. | Other eligible messages offer `mutual.praise`, `mutual.tease` and `mutual.challenge`. The sender closes with `mutual.ack_praise`, `mutual.ack_tease` or `mutual.ack_challenge`. |
| Caught or stopped by a witness | Keep the two private log entries when verified. | Do not schedule a follow-up or use that encounter for a flirtatious callback. |

Each partner needs a recorded Excitement completion for the mutual set.
In a larger roster, each partner needs at least one completion linked
to this pair. Those can occur on different visits. Neither has to
coincide with the act in the text. The opener can use a voice, a return
or linked event, or a moodlet for `all_completed`, `all_furniture` or
`self_completed`. A moodlet alone cannot establish that both finished.

Choose a sender once per pair and encounter. Carry the action, side, verified
details and personal outcome forward when scheduling the draft. Select the
recipient’s three choices by action, opposite role and current voice.
Use the same text for each button and its sent message. Bind all three
closing keys from the sender’s voice at dispatch, falling back to `plain`
if unavailable. Never read the voice from an opener’s final ID segment.
That segment can name a moodlet or event. An unanswered message gets
no closing. The game adds the closing after an answer, so there is no
separate scheduled send.

Follow-up answers now have [private reactions](encounter-design.md#how-a-follow-up-lands).
The original sender can sound confident while feeling uncertain. Read
previous completed replies in this direction from the phone, choose an
alternative closing on repeat branches and apply only the effect of the
answer actually received. Silence, stale threads and old messages never
pay a reward. Test both autonomous and controlled replies.

- [x] Keep texting separate from starting an encounter. A positive reply
  can continue the flirting. Later and No each get one closing acknowledgment.
  The native phone shows an empty bubble when the closing key is missing.
  Silence ends the exchange. Never accept an invitation,
  move either Zoi or spend an encounter cooldown on the player's behalf.
- [x] Use `IsLovable` and the directional relationship threshold for manual
  texts. Leave message delivery to the native phone. Keep automatic sender,
  distance, social event and cooldown rules separate. Check autonomy before
  automatic dispatch. Check `HasContact`, `IsBlockingContact` and
  `IsWaitingReply` on both sides, plus `CanSendMessage(senderId)` and
  `CanReceiveMobilMessage(receiverId)` (native spelling). Preserve any pending
  native response or appointment. Drop the send if the state is unknown.
  Test what happens if one Zoi blocks the other, leaves a date request
  unanswered or ends the relationship before the text is due. In each
  case, discard the scheduled sext.
- [x] Use [NpcInitiative's clock][initiative],
  `inzoi.FB2TimeManager.StaticGetCurrentTicks()` with 600,000,000 ticks per
  game minute. Keep a bounded list of due items keyed by the unordered
  pair, with explicit sender and recipient IDs. Use at most one pending
  message per pair and a 24-hour follow-up cooldown after a dispatch attempt.
  Check due items in `VenueInvite.tick` while the simulation runs. Never scan every contact
  each frame or retain live character objects after an encounter.
- [x] Replace stale drafts after a newer encounter. Drop unsent items on
  host change, clock rewind, world teardown or expiry. Keep the last
  verified moment per pair in a bounded cache for callbacks. Clear it
  on reload and omit “again” if that evidence is gone. For the first build
  only native records and delivered messages persist. Reloading must never
  reconstruct a draft from diagnostic logs. If neither route produces a
  safe native conversation, defer texting and ship the other features.

## Writing and release checklist

- [x] Test [all 324 personality pairings](../prototype/queen-bed/test-dialogue-matrix.lua)
  in both directions. Check all three opening choices for every action,
  full and partial scene evidence, weighted preferences and a rejected
  exchange. Repeat the coverage check as wording reviews arrive.
- [x] Stage all five additional full sets in the private ID preview.
- [x] Exercise [repeated encounters and interrupted exchanges](../prototype/queen-bed/test-encounter-writing.lua).
  Check [simultaneous actions](../prototype/queen-bed/test-group-writing.lua)
  with three participants, automatic and manual follow-ups, a fourth
  spectator and an ambiguous completion. Reverse the order of actions
  within one visit to verify that [return memories](../prototype/queen-bed/test-memory.lua)
  require intervening playback.
- [ ] Test actual group dialogue in game once group invitations are available.

- [x] Separate live delivery from phone choices and private recollections.
  Define writing directions for all 18 natures and 18 characteristics.
- [x] Add all 1,512 characteristic alternatives to the preview. Validate each ID against
  both action roles and all three live turns. Test partial speech delivery.

- [x] Give writers an [inventory](encounter-writing/README.md) with stable
  IDs for each channel, perspective, evidence requirement and voice.
  Keep the blank templates unchanged and collect separate `id,text` answers.
- [x] Stage 2,816 English Relationship Log entries while preserving the
  IDs of existing records and their diagnostic history.
- [ ] Compare both sides of new English entries on the in-game Relationship
  Log, including long entries and interruptions.
- [x] Load 8,526 participant speech lines into the English writing preview.
  Preserve the native row IDs and the translations for witness and arrival bubbles.
- [ ] Check English remarks and exchanges in game from each participant’s
  perspective. Confirm both bubbles fit and a higher-priority line can interrupt.
- [x] Stage 722 English pre-encounter lines in the writing preview. Verify
  the phone receives the text while dispatch receipts, delayed answers
  and diagnostics keep the original IDs. Check all 608 approaches against
  the 19 recipient voices and each of their three choices.
- [x] Check the longest English opener, buttons and closing on the in-game
  phone at 1920 × 1080. Verify that both phones show the sender's closing.
- [x] Exercise all 57 sender and answer combinations. Recheck a regular
  invitation when both phones already have 30 messages in the thread.
- [x] Stage the follow-up messages, native buttons and sender closings.
  Check all three branches in both directions, including openers
  selected by an event or moodlet.
- [ ] Check the longest follow-up texts on both phones in game. Try both
  reply sets, answer each branch, check the last bubble and leave one
  message unanswered.
- [ ] Check delayed answers and other UI scales before release.
- [ ] Review the pilot side by side. Change the speaker, actor, venue,
  outcome and invitation direction independently. Check that the pair can
  recognize the same action in the two accounts and still sound different.
  Test changing the wording without changing role selection, timing,
  cooldowns, native record IDs or gameplay outcomes.
- [ ] Give each approved source ID a stable mapping to its native row and
  translation key. Check actual file sizes, load time, repeated row IDs
  and phone behavior before expanding beyond the pilot. Generate game
  assets only for approved, nonempty rows. Ship logs in matched pairs
  and interactive messages with all required branches.
- [ ] Test a second pack using completely different node IDs. For
  [HZoi Shower Fellatio][shower], require `fellatio`, the actual booth
  venue and the chosen side’s cues for a `shower_kneeling` assignment.
  An unsupported action with the same menu title should produce no such
  memory. The selector must work independently of HZoi’s filenames.
- [x] Keep story IDs separate from the English keys in [prepare-localization.py][localize].
  Stage matching English and Japanese catalogs for all four channels.
  Resolve native tables by culture and keep phone opener language on
  the pending reply so an earlier message still matches after a switch.
- [ ] Localize the remaining languages and verify each one in a packaged
  build, including long lines, missing translations and English fallback.
- [ ] Isolate each optional handler with its own error boundary. The current
  invitation guard can turn an exception into a failed encounter. A failed
  story, phone or speech call must leave scores, moodlets, queue ownership,
  witness votes and cleanup unchanged. Never use the gameplay random stream
  for cosmetic variation.
- [ ] Use [GameplayDiagnostics][diagnostics] to log compact reason codes,
  occurrence IDs, selected template ID, dispatch state and skip reasons.
  Keep names, message bodies, full threads and raw errors out of
  [history.cfg][history]. Log changes of state only.
- [ ] Add offline fixtures alongside [the current tests][tests] for each
  acceptance case, plus missing APIs, reordered snapshots, repeated visits,
  late callbacks and simultaneous sessions. Run a packaged test for each
  native UI or speech change before marking it complete. Verify with
  Pregnancy both enabled and absent.

### Where to verify the native calls

Paths below are relative to the ModKit project. Table IDs above are searchable
in the ModKit data inspector. Generated Lua definitions document signatures.
Only the running game can confirm delivery, speech timing and persistence.

- `Content/Data/Lua/luals-defs/components/` contains
  `FB2RelationshipComponent.lua`, `FB2MobileMessageComponent.lua`
  and `FB2InteractionComponent.lua`.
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
[traits]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/TraitOutcomes.lua
[consequences]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterConsequences.lua
[shower-rear]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/17_shower_rear.json
[mounted]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/08_queen_bed_female_mounted_sex_kissing.json
[standing]: https://github.com/acepleiades/HZoi-Reference/blob/main/packs/hzoi/scenes/03_male_standing_female_kneeling_fellatio.json
[policy]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/WitnessPolicy.lua
[invite]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/Components/VenueInvite.lua
[ledger]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterLedger.lua
[sdk]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/sdk/lua/SceneZOIAddon/Client.lua
[facts]: https://github.com/acepleiades/SceneZOI/blob/v1.15.0/docs/addon-controls.md#observation-and-outcomes
[story]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/workspace/lua/B2/SceneZOIPregnancy/NativeStory.lua
[aftermath]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/workspace/lua/B2/SceneZOIPregnancy/Aftermath.lua
[preg-test]: https://github.com/acepleiades/SceneZOI-Pregnancy/blob/main/docs/development.md#native-protection-dialogue-and-memories
[witness]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterWitness.lua
[speech]: https://github.com/acepleiades/SceneZOI/blob/main/docs/session-speech.md
[speech-code]: https://github.com/acepleiades/SceneZOI/blob/main/modkit/SceneZOI_93C44199/workspace/lua/B1/SceneZOI/Speech.lua
[initiative]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/NpcInitiative.lua
[localize]: ../prototype/queen-bed/prepare-localization.py
[csv]: ../prototype/queen-bed/speech-text.csv
[release]: ../prototype/queen-bed/prepare-release.py
[diagnostics]: ../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/GameplayDiagnostics.lua
[history]: ../CONTRIBUTING.md#reading-an-invitation-history
[tests]: ../prototype/queen-bed/README.md#run-the-source-checks
