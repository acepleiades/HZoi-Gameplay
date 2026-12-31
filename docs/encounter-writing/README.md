# Writing for HZoi Gameplay

The [design guide](../encounter-memories.md) explains when each line
can appear. The five assignment sheets list **17,906 IDs**. Keep their
text fields blank so regenerating the catalog cannot overwrite translations or English copy.

### What ships in the mod

The [Relationship Log](en/relationship-log.csv) has **2,816** English
entries. Of these, 1,330 reflect the owner's personality, 1,290 describe
an outcome and 196 recall an event. The two partners can remember the
same act differently. Keep each account in first person and refer to the
other Zoi as they, them or their.

[In-session speech](en/speech.csv) contains **8,526** lines across 35
moments. A Zoi can speak one of 1,834 standalone remarks or start an
exchange with one of 2,842 openings. The partner answers from 3,850
replies using [the matching rules](#match-live-openings-and-replies).

[Pre-encounter messages](en/before.csv) contains all **722** lines for
this channel. Each ID has one English line. The 608 opening texts include
76 fresh approaches and 532 callbacks to a verified act. The recipient
has three choices in each of 19 voices. Each answer gets a short final
message in the original sender’s voice. The game displays a blank bubble
when a branch has no closing line, even if the key is set to `None`.
Leave all three keys populated. Silence gets no acknowledgment.

[Post-encounter messages](en/after.csv) contains **4,189** lines.
The sender recalls one verified act in one of 2,536 opening messages.
The 1,596 replies cover 14 actions, both sides, 19 voices and three
choices. Each choice gets a short closing from the original sender.
The 57 closings work across actions because each branch has one purpose.
For example, every question asks if the sender could tell what their
partner felt or wanted. The sender can answer how much they sensed
without assuming a particular gesture, outcome or feeling.

[Mutual follow-ups](en/mutual.csv) add **1,653** lines to the same
`after.send` openers. When both partners finished, the recipient can
praise, tease or challenge the sender. An opener about a witness or low
hygiene keeps the original three choices even if both finished. Each
thread uses one set of three choices and its matching sender closings.

The [standard build](../release-build.md#stage-and-cook) includes the localized catalog.
Staging turns 3,144 openers into a Lua lookup and puts 3,249 choices
and 171 primary closings in the native phone table. An additional
[12 alternate closings](../../prototype/queen-bed/phone-closings.csv) cover
repeat follow-ups. They are separate from the 17,906 assignment IDs.
[Private reactions](../encounter-design.md#how-a-follow-up-lands) are also
separate from the dialogue catalog. The alternate closings, menu label,
phone notices and six private moodlets cover all 15 game locales.
The sender can sound confident in a closing and still feel hurt in private.

Every assignment ID has a matching
[Japanese translation](ja-JP/). Japanese uses the same role and outcome
as [English](en/). In Japanese logs, write from the owner's perspective
and omit pronouns when the subject is clear. For messages and speech,
keep the voice conversational and avoid implying a gender or pose
unless the assignment establishes it.

The game resolves speech, logs, reply options and closings in its native
tables. The phone saves the opening message as plain text in the current
language. Changing language leaves that message intact and the pending
reply usable. [English](en/), [Japanese](ja-JP/), [Korean](ko-KR/),
[Simplified Chinese](zh-CN/), [Traditional Chinese (Taiwan)](zh-TW/),
[Russian](ru-RU/), [Brazilian Portuguese](pt-BR/) and [European Portuguese](pt-PT/) each cover all 17,906
assignments across the four channels. The [Traditional Chinese](zh-TW/README.md),
[Brazilian Portuguese](pt-BR/README.md) and [European Portuguese](pt-PT/README.md) batch inventories record which
action and dialogue families were reviewed together.
The game uses English for untranslated assignments. A follow-up in
English can therefore end with a localized alternate closing.
Use casual speech in Korean texts. Put in honorifics or gendered forms of address only
when the assignment supports them. Korean logs use past tense and use
상대 for the other Zoi when the subject needs to be explicit.

Use the note writer’s perspective and 对方 for the other Zoi in Simplified
Chinese Relationship Logs. The phone can be casual and more direct. Keep
speech short enough to read in a bubble. Edit matching openings and replies
together, and keep each phone reply set and its closing lines intact.

Witness and arrival bubbles retain their translations. Saved records
and diagnostics keep their IDs. Use `--id-preview` to check routing with
IDs throughout on a test save.

When editing copy, keep the ID and the role it describes. Use UTF-8 CSV
with the header `id,text` and a single line per message. Run
`python -B test-preview-assets.py` from `prototype/queen-bed` after
editing. Check a spoken exchange, a new phone thread and both partners’ logs on a test save.
Existing messages can retain the text originally sent.

## Approved second pilot workflow

The edited second 24-line pilot is the quality reference for the eight
tasks below. Keep the two [spoken exchange tasks](#write-live-exchanges-in-two-stages)
on the openings-first sofa workflow. The [original mixed pilot](pilot.csv)
is an inventory fixture. It predates both reviews.

| Writing task | What to send and what to check |
| --- | --- |
| Private memory | Name the act and its direction. Use first-person past tense and singular *they* for the partner. Compare both owners’ accounts. |
| First approach | Give a hint, proposal, dare or request for closeness a real answer. Leave anatomy and past experience open. |
| Callback | State who did what in the memory. Keep the same roles in the invitation. |
| Three reply choices | Write one voice’s yes, later and no side by side. Check them against ordinary approaches and callbacks. |
| Acknowledgment | Give the sender the actual replies for one branch at a time. Match interest, accept a delay or close after a refusal. Leave plans open. |
| Standalone speech | Read a short reaction with no preceding line or answer. It must work on its own. |
| Follow-up | Say what the sender wants to admit about the verified act. Distinguish a whole-encounter outcome from a finish during that action. |
| Three follow-up choices | Give the recipient’s own reaction, a question about whether their partner could tell what they felt or wanted, and a closing thought. Test each under contrasting outcomes, including disappointment. Check the sender’s acknowledgment after each choice. |

1. **Send numbered assignments.** Keep the number-to-ID map locally.
   The internal ID for Visionary previously led to repeated painting
   metaphors. Describe behavior in the current channel. Spell out roles
   from the speaker’s side and include only known facts.
2. **Vary directness deliberately.** Use frank sexual language for
   bold voices. Let a reserved character say less. Some will type
   something much more explicit than they can bring themselves to say
   aloud. Keep phone messages brief and personal. Log entries stay factual.
3. **Select and edit.** Keep raw responses, request targeted alternatives
   for weak IDs, then compare the original and edited wording. Feed the
   selected openings to the reply writer. When the set is large, give
   contrasting examples and check the full range separately. Recheck
   dependent lines after an edit to either side.
4. **Verify with IDs first.** Use the preview to exercise routing and
   native UI. Keep the test copy separate from the sheets and game
   package. Repeat the layout check with final copy before release.

## Write live exchanges in two stages

Use the [sofa review](../encounter-memories.md#use-the-sofa-review-as-the-reference-for-live-exchanges)
as the model for future scenarios. A good exchange should still make
sense when you hide both personality labels and read the two bubbles
back to back.

1. **Gather one set.** Collect the matching IDs across the original,
   additional and pilot assignments. Group by moment, who speaks first
   and [what the opening invites](#match-live-openings-and-replies).
   Keep standalone remarks apart. Write the shared action once. Add
   scene-specific details only in their own set.
2. **Choose the openings.** Tell the writer who is doing what, which
   details the speaker knows and what kind of answer to invite. Read
   the alternatives across voices. Replace any that invite a different
   answer, repeat a stock phrase or assign movement to the wrong person.
   Save the chosen wording by ID.
3. **Write the answers.** Give the writer the opposite role, each reply
   voice and the **exact selected openings** for this set. Explain that
   the Zoi hears just one of them. Each reply must work immediately
   after any one of them. A reply that only makes sense after the last
   item in the list will fail when the game picks another.
4. **Listen to the combinations.** Keep the best take for each ID.
   Read all eligible pairings in both directions. If one fails, revise
   the line or decline that particular pairing. Recheck all combinations
   affected by a wording change, including late punctuation edits.
5. **Repeat the player’s test.** Try random pairs, swap who opens and
   listen for repetition over several encounters. Compare detailed
   scene cues enabled with the shared action alone. Check all 324
   personality pairs with either Zoi opening. Random sampling helps
   judge the writing. The [pair review](#match-live-openings-and-replies)
   records exactly which lines can play together.

## Give a batch to a writer

1. Run `python catalog.py --packets assignments` here with Python 3.10+
   and a new output folder. No dependencies or game files are required.
2. Treat `assignments/pilot-01.md` as the list of 24 test IDs. Split
   them into the [eight briefs](#approved-second-pilot-workflow) before
   sending any requests. Keep the ID map local and turn numbered answers
   back into ID rows for review. Each packet includes
   [the instructions](instructions.md) and up to 24 assignments.
   The 871 files include the pilot once. The other 870
   files group IDs by channel, moment and turn. Look for `ask-extra`
   and `reply-extra` in the 126 additional action packets. Gather
   complementary openings and replies across files by intent and
   direction, including any pilot rows. Keep standalone remarks separate.
3. Save answers as separate UTF-8 CSV files with the header `id,text`.
   Preserve the templates. Check the **returned answers** with
   the review command, for example
   `python catalog.py --review answers/pilot.csv answers/second.csv`.
   The check rejects unknown IDs, duplicates across the supplied files,
   missing copy, malformed rows and unpunctuated live dialogue. Give even
   a one-word bubble a period, exclamation mark, question mark or ellipsis.
   The check flags long lines. Partial deliveries
   are valid. Compare the returned IDs with the assignment for completeness.
4. Compare both accounts. Read every candidate exchange aloud in order.
   Check the action, speaker, tone and what each person can know. Keep
   approved responses by ID for import later. The check cannot judge the writing
   or establish that a line is true in context.

If you prefer working directly from the sheets, filter a channel below and
use the matching evidence and voice tables. The `text` column is blank
by design. Return just the ID and text in a separate file.

| Sheet | IDs | Editorial unit |
| --- | ---: | --- |
| [Relationship Log](relationship-log.csv) | 2,816 | One private account, with another selected independently for the partner |
| [Speech bubbles](speech.csv) | 8,526 | A standalone line or an opening and compatible reply in the same visit |
| [Before an encounter](before.csv) | 722 | A new opening or a verified callback, three reply options and one sender acknowledgment for the chosen branch |
| [After an encounter](after.csv) | 4,189 | One recollection, three possible replies from the opposite side and a closing for each choice |
| [Mutual follow-ups](mutual.csv) | 1,653 | Three alternative replies for the same act and a closing for each choice |

## Read a row

For `log.sofa_handjob.actor.PerfectImprovisation` the writer owns the
**actor’s** account. Find `sofa_handjob` in [moments](moments.csv).
The base action is `handjob`. `T>A:holding_waist` means the other Zoi
held the actor’s waist. [Outcomes](outcomes.csv) gives the Visionary’s
interpretation if that moodlet won. The tag `scene:eye_contact` in the
other column belongs to a different assignment. It might be absent at
runtime. The two Zoi IDs, genders, invitation direction and file names
are never part of a writing key.

| Field | How to use it |
| --- | --- |
| `id` | Stable identifier for one authored line. Never translate it or build player text by splitting it. |
| `turn` | [Assignment and soft length budget](turns.csv). The proposed budgets need an in-game layout test. |
| `moment` | [Evidence for this assignment](moments.csv). `free` uses no past action. `example` marks core HZoi, AAL or an action-only fallback. It never requires a particular pack. |
| `view` | `actor` and `target` identify the two sides of the [selected action](actions.csv). `sender` and `recipient` identify the people in a new, unanchored phone exchange. The reply writer always owns their own perspective. |
| `voice` | [Nature](voices.csv) or [characteristic](characteristics.csv) for this turn. `plain` assumes no trait. Openings use `live`, spoken replies use `live_reply`, remarks use `remark` and phone choices use `phone_reply`. |
| `moodlet` | [Selected result and perspective](outcomes.csv), using the same trait IDs as the game. This is an alternative to a voice-only line. |
| `event` | [Additional evidence](events.csv) needed for a timeline or interruption variant. |
| `text` | Reserved for the writer. Never dispatch a blank row. |

Exactly one of `voice`, `moodlet` or `event` supplies the point of view.
The writer always gets the base action unless `moment` is `free`.
Venue-specific assignments require **all** detail tokens in the speaker’s
column. Generic ones work on any venue and cannot mention a setting.
Map `A` and `T` again for every action. A Zoi can change sides during
an encounter or have a different role with another partner.

## Match live openings and replies

Write what someone might say in one breath, usually 2–8 words.
Some reactions need only one or two words.
Let a verified cue prompt the line without describing the animation.
Keep the speaker’s role clear and leave the partner’s feelings, earlier
words and unseen actions open. A trait can change what someone wants
or how directly they say it. Skip stereotypes and job metaphors.

- `live.remark` stands alone. A fragment or rhetorical question works
  if the line needs no answer.
- `live.ask` opens an exchange. Try a quick check, a direct statement,
  a dare or a tease. Yes/no questions are welcome. A question mark is
  optional. Avoid asking every partner to describe their preferences.
- `live.reply` answers the opening immediately from the opposite side
  of the same moment. End the exchange without asking a question back.

Each nature can lead in three ways and answer all five kinds of
opening for any action. For a detailed scene, the writer still has one
opening and one reply per nature and role. The selector can fall back
to the shared action when the scene lines do not fit.

Read `intent` as the job of this line and `fits` as the required intent
on the other side. The assignment packet supplies both. For a blank
sheet, use the `voice` column to find the row in [intents.csv](intents.csv).

- For an original ID use `open` and `reply` on an action, or `sceneOpen`
  and `sceneReply` on a detailed moment. Characteristics keep their
  existing action assignments.
- For an additional ID use the final suffix as the intent and the
  [action profile](action-voices.csv) for delivery. For example,
  `live.ask.fellatio.actor.Artist.tease` is the Visionary's third
  opening. An eligible Pacifist reply is
  `live.reply.fellatio.target.Peacemaker.play`. The preferred reply
  for affection keeps its original ID without a suffix.
- Keep both lines in the same moment. An action reply cannot assume
  any venue, pose or gesture from the detailed scene.

| Opening | Required reply | What to listen for |
| --- | --- | --- |
| `reaction` | `yes` | A check for enjoyment gets an affirmation. |
| `feeling` | `sensation` | A request to describe a feeling gets a description. |
| `pace` | `steady` | The partner agrees to keep the current movement going. |
| `tease` | `play` | The partner plays along with the tease. |
| `closeness` | `warm` | The partner returns the affection. |

For example, “Yes, I do” answers “Do you like that?” It leaves “How
does that feel?” unanswered. Even the neutral `plain` voice must match.

**Review the wording together.** Once the replies are ready, read every
combination the table allows. Check whether the answer makes sense
immediately after that opening, with the right Zoi doing the movement.
A rejected pairing can leave both lines available in other exchanges.

The release and ID preview use the table for moments without a review. To restrict
the combinations for a moment, use [speech_pairs.py](speech_pairs.py) to
create a review sheet for the moment. Mark each ordered pair `yes`
or `no` and save the complete sheet as `pair-reviews/<moment>.csv`.
The sheet contains the two IDs, a fingerprint of both lines and the decision.
Run `catalog.py --review` on the final copy to catch changed wording.
Recheck affected pairs before recompiling with `prepare-memory.py`.
Once a review is present, only explicitly approved pairs can play.

Run [the pairing test](../../prototype/queen-bed/test-dialogue-matrix.lua)
after compiling the reviews. If a personality pair has lost every
approved exchange for an action, revise a line and recheck its pairings.
A rejected scene exchange alone never blocks the underlying action.
Speech timing, Relationship Log entries and phone choices stay unchanged.

## Which partners does a line describe?

Write for **one pair and one verified action**. The invitation still
starts with two Zois. The same assignments also work when the playback
record contains more participants. Leave the size of the group open.

Suppose one visit records vaginal sex between A and B and vaginal
fingering between A and C. A can have a separate memory with each
partner. An opening to C and C’s reply must both concern their
fingering action. B and C have no shared action in this example.
A gesture between A and B cannot appear in A’s message to C. A
scene-wide eye contact tag alone cannot establish who looked at whom.
If A finishes while both activities overlap, the timing alone
cannot establish which action caused it.

The [action table](actions.csv) defines each side’s body role and a
`contact` column. Use these rules regardless of the partners’ genders.

- **Directed contact.** Write each side from its own role. If the partners
  perform the same act on each other, the two directions can support
  different exchanges. An `anal_sex` assignment establishes who penetrated
  whom. The penis role identifies a man for writing. The other role can be played by a man or a woman.
- **Mutual contact.** For `tribadism` and `penis_to_penis_rubbing`, either partner can
  occupy either view. Give each a personal perspective on the same
  contact. Mirrored entries count once. Leave the pose and who led
  unspecified. Tribadism can include scissoring. SceneZOI accepts
  `frot` as an alias for `penis_to_penis_rubbing`. Both spellings
  use the same writing IDs. `grinding_penis` describes different contact.
- **Shared wording.** `deep_throating` uses the `fellatio` assignments.
  `anal_licking` uses `anilingus`. Keep the language accurate for either
  action in each family. Avoid claims about depth or a particular technique.
- **Supporting details.** Kissing, holding and groping can supply a
  verified detail for a specific moment. They do not open a separate
  pool of dialogue. Check every detail against the pair, side and visit.
  If no supported action occurred for this pair, skip the recollection.

## How the list is sized

Each of the 14 action families has a full set of **956 assignments**,
478 per side. This includes the five additions `breast_job`, `tribadism`,
`penis_to_penis_rubbing`, `anal_fingering` and `anilingus`. A writing set can be ready
before a content pack provides a playable scene.

| Assignment type | Per action | All 14 actions |
| --- | ---: | ---: |
| Private memories | 136 | 1,904 |
| Live openings, replies and remarks | 438 | 6,132 |
| References to an earlier encounter | 38 | 532 |
| Follow-up messages and both sets of reply choices | 344 | 4,816 |
| **Action-only total** | **956** | **13,384** |

The 21 detailed situations add 4,218 assignments. Another 304 phone
lines are shared across actions, including 190 for pre-encounter
messages and 114 for follow-up closings. The pilot draws from this inventory.

- **Speech.** Each turn begins with 1,330 voice assignments across 35
  moments and both roles, plus 504 characteristic assignments. The 18
  named natures each get two more openings and four more replies on
  both sides of the 14 actions. That adds 1,008 openings and 2,016
  replies, for 2,842 openings, 3,850 replies and 1,834 remarks.
  Multiple pairings can reuse one line. The number of possible exchanges
  does not increase the number of strings to translate.
- **Outcomes and events.** Each action gets 42 outcome variants and seven
  event variants per side in the log. Another 57 [scene and outcome
  combinations](spotlights.csv) have both perspectives. Follow-ups omit
  witness-stop and own-partner assignments. Only returns and linked
  completions receive event-specific follow-ups. An ordinary sighting
  can feature in a message after an otherwise eligible normal ending.
- **Partial endings.** The log and first follow-up each have 84 lines
  across the 14 actions and two sides. Use `Satisfied` for my finish,
  `OutOfSync` for theirs and `OutOfOrder` for the Perfectionist’s account
  that leaves the finisher unspecified. Ten trait moodlets share the first
  two sets. These 168 assignments assume no particular venue or gesture.
  A completion verified during a specific action is separate from the
  outcome of the whole encounter.
- **Phones.** The pre-encounter choices cover all 19 voices. A callback
  requires an earlier verified action with this partner. Each follow-up
  has three alternative replies from the opposite perspective. Write them
  to fit any compatible opener about that action, even when the opener
  includes a detail the recipient’s assignment lacks. The sender’s
  closing uses their voice at dispatch, even when a moodlet or event
  determined the opener. An unanswered message gets no closing.

## Characteristic voices

All 1,512 characteristic speech assignments are in [speech.csv](speech.csv).
Each of the 18 [characteristics](characteristics.csv) has 84 assignments,
one opening, one reply and one standalone remark for each action and
side. The suffix `characteristic_<trait>` keeps these IDs separate
from natures. For example, `live.reply.handjob.target.characteristic_Needy`
belongs to the recipient of the action. Match it to an action-only
opening by the giver using the intent table above. Neither the venue nor
the giver’s voice is guaranteed.

The [selection rules](../encounter-memories.md#characteristic-selection-for-live-speech)
favor each speaker’s nature on first use. Later turns can draw on that
speaker’s characteristics. An interruption can leave an opening unheard
or cut off its reply. In a memory or follow-up, use the direction for
the actual outcome. Shared partial endings keep only the shared outcome.

## Review the writing

Use the [second-pass brief](editorial.md) after a draft exists. Keep
the original lines available beside proposed revisions. Compare two
speakers who want the same thing. The choice of words should tell you
who leads through praise, who gives an order and who wants direction.

For speech and messages, `my_gender` and `partner_gender` reflect each
person’s own role. A penis role indicates a man and a vulva or vagina
role indicates a woman. Use direct address when a field is absent.
Never infer one person’s gender from the other. The Relationship Log
always follows inZOI’s singular *they* convention. It gets no gender fields.

Malicious is dominant, taunting, occasionally insulting. The
`insult_turns` table in [catalog.py](catalog.py) puts 14 direct insults
among 84 live assignments, seven directed at women and seven at men.
Use the addressee’s role to choose the wording. Leave the other 70 as
taunts. Keep existing placements and IDs stable when adding an action.

## Maintain the catalog

Run `python catalog.py` to rebuild the expected ID list in memory and
compare it to the five blank sheets. To change the list, edit the source
tables or selection rules, move the affected **blank templates** aside and
run `python catalog.py --create-missing`. It leaves existing files alone.
Review the ID diff before accepting changes. Retire an ID if its meaning
changes. Do not reuse it for a different action, side or outcome.

[`TraitOutcomes.lua`](../../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/TraitOutcomes.lua)
and [`EncounterConsequences.lua`](../../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/EncounterConsequences.lua)
govern the actual results. The [reference scenes](https://github.com/acepleiades/HZoi-Reference/tree/main/packs/hzoi/scenes)
supply concrete examples. If a pack omits a cue, fall back to the same
action and perspective. Skip unsupported actions. This catalog adds no
content-pack fields, moodlets, autonomous behavior or game assets.
