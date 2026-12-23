# Writing for HZoi Gameplay

The [design proposal](../encounter-memories.md) explains when each line
could appear. This directory is a writing inventory. No text here is loaded
by the game. Use the [pilot](pilot.csv) first. It covers one encounter
from both sides, a different ending, a witness, live exchanges, every
phone branch and four checks for incorrect assumptions.

## Give a batch to a writer

1. Run `python catalog.py --packets assignments` here with Python 3.10+
   and a new output folder. No dependencies or game files are required.
2. Send `assignments/pilot-01.md` as one document. Every file includes
   [the instructions](instructions.md) and at most 24 fully specified
   assignments. The pilot IDs appear only once. The other files are grouped
   by channel, moment and turn. They can be written in any order.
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
| [Relationship Log](relationship-log.csv) | 2,374 | One private account, with another selected independently for the partner |
| [Speech bubbles](speech.csv) | 3,420 | A standalone line or a question and reply in the same visit |
| [Before an encounter](before.csv) | 494 | A new opening or a verified callback, three reply options and an optional acknowledgment |
| [After an encounter](after.csv) | 3,220 | One recollection and three possible replies from the opposite side |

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
| `view` | `actor` and `target` refer to the [directed action](actions.csv). `sender` and `recipient` identify the people in a new, unanchored phone exchange. The reply writer always owns their own perspective. |
| `voice` | [Nature and writing direction](voices.csv) for this turn. `plain` assumes no trait. Reply turns use `reply`, standalone bubbles use `remark` and questions use `live`. |
| `moodlet` | [Selected result and perspective](outcomes.csv), using the same trait IDs as the game. This is an alternative to a voice-only line. |
| `event` | [Additional evidence](events.csv) needed for a timeline or interruption variant. |
| `text` | Reserved for the writer. Never dispatch a blank row. |

Exactly one of `voice`, `moodlet` or `event` supplies the point of view.
The writer always gets the base action unless `moment` is `free`.
Venue-specific assignments require **all** detail tokens in the speaker’s
column. Generic ones work on any venue and cannot mention a setting.
`A` and `T` identify roles within the action, not persistent people.
Map them anew when the directed action changes.

## How the list is sized

- The 21 detailed situations and nine action-only sets each have two sides
  and 19 possible voices. That gives 1,140 alternatives for each of the
  log, standalone bubble, question, reply and first follow-up text.
- The nine actions each get 52 outcome variants per side. Another 86
  [scene and outcome combinations](spotlights.csv) have both perspectives.
  Add seven event variants per action and side for the log. The after-text
  list omits witness-stop and own-partner assignments and keeps only
  return and linked-completion events. Ordinary sighting variants can only
  be used after an otherwise eligible normal ending.
- The pre-encounter choices cover all 19 voices. A callback uses a verified
  act from either direction. Phone replies after an encounter are keyed to
  the primary action, so a different detail in the opener cannot break them.
  The player can leave a thread unanswered.
- The first build can use a small approved subset. Prioritize both sides of
  all nine plain action sets, then distinct natures for common moments, then
  outcome-specific rows. A single well-tested, complete exchange is more
  useful than many openings without compatible replies.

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
directed action. Skip unsupported actions. This catalog adds no content-pack
fields, moodlets, autonomous behavior or game assets.
