# Writing for HZoi Gameplay

The [design proposal](../encounter-memories.md) explains when each line
could appear. All **13,134 English assignments** still have blank text
fields. The local preview displays their IDs. Keep proposed or approved
copy separate from these sheets.

Use the [pilot](pilot.csv) first. It covers one encounter
from both sides, a different ending, live exchanges, phone choices and
seven characteristic voices in rows 5–6 and 20–24.

## Give a batch to a writer

1. Run `python catalog.py --packets assignments` here with Python 3.10+
   and a new output folder. No dependencies or game files are required.
2. Send `assignments/pilot-01.md` as one document. Every file includes
   [the instructions](instructions.md) and at most 24 fully specified
   assignments. The 653 files include the pilot once. The other 652
   files are grouped by channel, moment and turn. Write them in any order.
3. Save answers as separate UTF-8 CSV files with the header `id,text`.
   Preserve the templates. Check the **returned answers** with
   the review command, for example
   `python catalog.py --review answers/pilot.csv answers/second.csv`.
   The check rejects unknown IDs, duplicates across the supplied files,
   missing copy and malformed rows. It flags long lines. Partial deliveries
   are valid. Compare the returned IDs with the assignment for completeness.
4. Review both accounts next to one another. Read each exchange aloud
   with another speaker’s answer. Check the action, speaker and tone,
   then check neutrality about facts the game cannot know. Keep approved
   responses by ID for import later. The check cannot judge the writing
   or establish that a line is true in context.

If you prefer working directly from the sheets, filter a channel below and
use the matching evidence and voice tables. The `text` column is blank
by design. Return just the ID and text in a separate file.

| Sheet | IDs | Editorial unit |
| --- | ---: | --- |
| [Relationship Log](relationship-log.csv) | 2,816 | One private account, with another selected independently for the partner |
| [Speech bubbles](speech.csv) | 5,502 | A standalone line or a question and reply in the same visit |
| [Before an encounter](before.csv) | 684 | A new opening or a verified callback, three reply options and an optional acknowledgment |
| [After an encounter](after.csv) | 4,132 | One recollection and three possible replies from the opposite side |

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
| `voice` | [Nature](voices.csv) or [characteristic](characteristics.csv) for this turn. `plain` assumes no trait. Questions use `live`, spoken answers use `live_reply`, remarks use `remark` and phone choices use `phone_reply`. |
| `moodlet` | [Selected result and perspective](outcomes.csv), using the same trait IDs as the game. This is an alternative to a voice-only line. |
| `event` | [Additional evidence](events.csv) needed for a timeline or interruption variant. |
| `text` | Reserved for the writer. Never dispatch a blank row. |

Exactly one of `voice`, `moodlet` or `event` supplies the point of view.
The writer always gets the base action unless `moment` is `free`.
Venue-specific assignments require **all** detail tokens in the speaker’s
column. Generic ones work on any venue and cannot mention a setting.
Map `A` and `T` again for every action. A Zoi can change sides during
an encounter or have a different role with another partner.

## Which partners does a line describe?

Write for **one pair and one verified action**. The invitation still
starts with two Zois. The same assignments also work when the playback
record contains more participants. Leave the size of the group open.

Suppose one visit records vaginal sex between A and B and vaginal
fingering between A and C. A can have a separate memory with each
partner. A question to C and C’s answer must both concern their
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
  whom. It leaves both partners’ genders open.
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

Each of the 14 action families has a full set of **626 assignments**,
313 per side. This includes the five additions `breast_job`, `tribadism`,
`penis_to_penis_rubbing`, `anal_fingering` and `anilingus`. A writing set can be ready
before a content pack provides a playable scene.

| Assignment type | Per action | All 14 actions |
| --- | ---: | ---: |
| Private memories | 136 | 1,904 |
| Live questions, replies and remarks | 222 | 3,108 |
| References to an earlier encounter | 38 | 532 |
| Follow-up messages and reply choices | 230 | 3,220 |
| **Action-only total** | **626** | **8,764** |

The 21 detailed situations add 4,218 assignments. Another 152 phone
assignments need no past action. The pilot draws from this inventory.

- **Speech.** The 35 situations and action families each have two sides
  and 19 voices including `plain`. Each turn has 1,330 of these variants
  plus 504 characteristic alternatives, giving 1,834 questions, 1,834
  answers and 1,834 standalone remarks.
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
  includes a detail the recipient’s assignment lacks. A player can also
  leave a thread unanswered.

## Characteristic voices

All 1,512 characteristic speech assignments are in [speech.csv](speech.csv).
Each of the 18 [characteristics](characteristics.csv) has 84 assignments,
one question, one reply and one standalone remark for each action and side. The suffix
`characteristic_<trait>` keeps these IDs separate from natures. For
example, `live.reply.handjob.target.characteristic_Needy` belongs to
the recipient of the action. It can follow any compatible question from
the giver. Neither the venue nor the questioner's voice is guaranteed.

The [selection rules](../encounter-memories.md#characteristic-selection-for-live-speech)
shuffle eligible combinations for the pair. Each speaker uses their own
voice. Review a question against multiple compatible answers. An interrupted
exchange can leave the question unanswered. In a memory or follow-up, use
the direction for the actual outcome. Shared partial endings keep only
the shared outcome.

## Maintain the catalog

Run `python catalog.py` to rebuild the expected ID list in memory and
compare it to the four blank sheets. To change the list, edit the source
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
