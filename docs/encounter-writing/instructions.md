# HZoi Gameplay writing assignment

Return UTF-8 CSV with exactly two columns, `id,text`, one complete English
line for every supplied ID. Preserve each ID exactly, quote CSV fields that
contain commas or quotes and double embedded quotes. No Markdown fences,
comments, line breaks inside fields or extra IDs. These are separate
alternatives, even where several assignments describe the same moment.

- Write for two adult partners. Use first person. A log is my private
  memory. Speech is addressed to my partner now. A text goes only to
  that partner. Keep names, gendered assumptions, tokens, debug IDs,
  game terms, personality labels and moodlet titles out of the text.
- `assignment` controls the type of line. `voice` and `style` govern how it
  sounds. `point_of_view` gives a personal interpretation. Treat each
  assignment independently. Vary what the speaker notices, what they want
  and what they leave unsaid. Changing a few adjectives is insufficient.
  `target_chars` is a soft budget including spaces.
- When given an `action`, explicitly identify it in natural language from
  the correct side. `A` means the action’s actor and `T` its target.
  `view` tells you which I am. `my_role` and `partner_role` clarify the
  direction only. Neither side implies who initiated or led the movement.
  Without an action, keep the message prospective or responsive. Never
  invent a prior encounter, an appointment or an accepted invitation.
- The only supporting evidence is in this assignment. `bed` covers either
  bed size, `sofa.pair` a sofa, `shower.booth` a booth and `ground` a
  ground placement. `any` forbids naming a place. Use the supplied
  venue when it fits. Include the specific detail when present. `A>T:x`
  means A does x to T, `T>A:x` reverses that. `A:x` and `T:x` are facts
  about just that person. `scene:x` describes both. Read multiple tokens
  together. Don't infer a hand, a side, clothing, past dialogue or feelings
  from the ID, posture or setting.
- An outcome concerns the whole encounter. `all_completed` means both
  finished by the end, `self_partial` only me, `other_partial` only them,
  `mismatch` one unspecified partner, `self_completed` me with the other
  outcome unknown. `low_hygiene` adds my discomfort to my own completion.
  `all_furniture` means both finished in a furniture encounter.
  `none_manual_exit` and `ordinary_stop_none` mean neither finished.
  Only a `linked_*` event with specific evidence ties a finish to this act.
  Never assume simultaneous timing.
- `seen` means someone saw us, `ordinary` a bystander, `ordinary_stop` a
  bystander caused a stop and `own_partner` my official partner saw us.
  `ordinary_stop_none` includes a bystander stop. Keep the witness anonymous.
  Don't assume they saw the chosen action or that being seen always led
  to a stop. Don't invent anyone else's reaction, enjoyment, protection,
  pregnancy, consent to future activity or a change in relationship status.
  A decline or deferral always stands. Reply style cannot override it.
