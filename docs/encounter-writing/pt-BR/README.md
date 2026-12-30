# Brazilian Portuguese encounter writing

All **17,906 English assignments** are available in Brazilian Portuguese. The five batches follow the Traditional Chinese dialogue-family boundaries.

## First batch

| Channel | Localized | Included families |
| --- | ---: | --- |
| Pre-encounter texts | 149 / 722 | Four sender voices, eight action callbacks in both roles, all 19 recipient voices and the Yes, Later and No acknowledgments for each included sender. |
| Relationship Log | 584 / 2,816 | Both viewpoints for handjobs, fellatio and vaginal sex, plus the sofa handjob, sofa kneeling, sofa rear and shower rear scenes. Includes their personalities, outcomes and witnessed events. |
| In-session speech | 1,692 / 8,526 | The generic vaginal-sex action and all 11 detailed scenes. Includes both speakers, standalone remarks, compatible openings and replies, and characteristic variants. |
| Post-encounter texts | 1,150 / 5,842 | Handjobs and fellatio across venues. Includes both viewpoints, all ordinary and mutual-climax response choices, and shared closings. The split is 865 rows in `after.csv` and 285 in `mutual.csv`. |

## Second batch

| Channel | Added | Total localized | Families added |
| --- | ---: | ---: | --- |
| Pre-encounter texts | 140 | 289 / 722 | Perfectionist, Individualist, Troublemaker and Pacifist. Each sender has four fresh approaches, both callback roles for 14 actions, and a closing for each of the three replies. |
| Relationship Log | 544 | 1,128 / 2,816 | Both perspectives on vulval rubbing, cunnilingus, vaginal fingering and vulval licking, including personality, outcome and witness entries. |
| In-session speech | 1,788 | 3,480 / 8,526 | Handjob and fellatio action pools plus their eight standing, sofa, shower and bed scenes. Includes both speakers, character traits and compatible reply variants. |
| Post-encounter texts | 1,164 | 2,314 / 5,842 | Vaginal sex and cunnilingus. Both viewpoints, venue-specific messages where available, ordinary replies and Praise, Tease and Challenge. The new rows comprise 936 in `after.csv` and 228 in `mutual.csv`. |

## Third batch

| Channel | Added | Total | Families added |
| --- | ---: | ---: | --- |
| Pre-encounter texts | 140 | 429 / 722 | Innovator, Go-Getter, Sentinel and Charmer. Each has all four fresh approaches, both callback roles for all 14 actions, and acknowledgments for Yes, Later and No. |
| Relationship Log | 576 | 1,704 / 2,816 | Vulva-to-vulva and penis-to-penis rubbing, standing handjob, standing/kneeling fellatio, standing rear sex, shower handjob and shower kneeling, bed handjob and bed fellatio. Each includes both partners' accounts and all applicable outcomes and events. |
| In-session speech | 1,752 | 5,232 / 8,526 | Cunnilingus, vaginal fingering, penile licking and vulval licking. Each has 438 openings, replies and standalone remarks combined, covering both roles. |
| Post-encounter texts | 1,120 | 3,434 / 5,842 | Clitoral rubbing (including both detailed bed moments), vaginal fingering and vulval licking. Both roles have all applicable opening, reply and acknowledgment branches. The new rows are 778 in `after.csv` and 342 in `mutual.csv`. |

## Fourth batch

| Channel | Added | Total | Families added |
| --- | ---: | ---: | --- |
| Pre-encounter texts | 153 | 582 / 722 | Socialite, Explorer and Intellectual have all four fresh approaches, both callback roles for every action, and all three acknowledgments. The remaining six callback actions are also complete for Neutral, Recluse, Visionary and Authoritarian. |
| Relationship Log | 544 | 2,248 / 2,816 | Penile licking, anal sex, breast jobs and anal fingering. All four include both perspectives and every applicable outcome and witness event. |
| In-session speech | 1,542 | 6,774 / 8,526 | Clitoral rubbing with both detailed bed moments, anal sex and breast jobs. Includes both speakers, compatible replies and standalone remarks. |
| Post-encounter texts | 1,376 | 4,810 / 5,842 | Penile licking, anal sex, breast jobs and anal fingering, including both senders' perspectives and every ordinary and mutual-climax reply branch. The batch adds 920 rows in `after.csv` and 456 in `mutual.csv`. |

## Fifth batch

The final batch added 3,492 strings.

| Channel | Added | Total | Families added |
| --- | ---: | ---: | --- |
| Pre-encounter texts | 140 | 722 / 722 | Rulebreaker, Adventurer, Leader and Idealist senders. Each has all four fresh approaches, both callback roles for all 14 actions and the three acknowledgments. |
| Relationship Log | 568 | 2,816 / 2,816 | Anilingus and ten specific bed moments cover both partners' accounts. The bed moments include mounted sex, clitoral rubbing while kissing or lying down, spooning, rear sex in three poses, missionary, prone and squatting. |
| In-session speech | 1,752 | 8,526 / 8,526 | Vulva-to-vulva rubbing, penis-to-penis rubbing, anal fingering and anilingus. Each has 438 lines across both roles. The four families contribute 584 openings, 872 compatible replies and 296 standalone remarks. |
| Post-encounter texts | 1,032 | 5,842 / 5,842 | Vulva-to-vulva rubbing, penis-to-penis rubbing and anilingus. Both participants have ordinary and mutual-climax branches. The batch adds 690 rows in `after.csv` and 342 in `mutual.csv`. |

The 12 alternate phone closings are localized separately in `prototype/queen-bed/phone-closings.csv`. Brazilian Portuguese is a complete locale for staging, so a missing writing ID fails the build.

## Editorial conventions

For texts and speech, check the speaker and recipient separately. Use gendered
wording when the assigned action establishes the role. If either partner can
take that role, use direct address or a natural verb phrase. Preserve the
character's tone and the explicit language of the original.

In Relationship Logs, write one or two short sentences in the past tense
from the owner's perspective. Use the first-person plural for shared events.
When the other Zoi's identity is clear, omit the subject. Use *quem estava
comigo* or *a outra pessoa* when the reader needs to distinguish the partners.
Keep the account clear about who performed the action and who finished.

## Offline verification

All 17,906 IDs resolved to Brazilian Portuguese. The exchange checks covered 34,656 pre-encounter text paths, 48,076 compatible speech pairs and 2,763,816 post-encounter text paths. The staging tests compared the localized phone openers, native replies, speech bubbles and Relationship Log entries with the catalogs. The gameplay tests exercised all 324 personality pairings in both directions.
