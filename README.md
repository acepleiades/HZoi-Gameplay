# HZoi Gameplay

Invite another Zoi to have sex through inZOI's Romance menu, choose a bed,
sofa, shower booth or spot on the ground, or let your Zois find a place.
HZoi Gameplay uses SceneZOI to play the encounter and inZOI's systems for
invitations, messages, moodlets and relationship changes.

## For players

### Install

**[Download HZoi Gameplay and follow the install guide](https://acepleiades.github.io/HZoi-Gameplay/).**
Install the Windows ZIP with a compatible content pack and SceneZOI.
**SceneZOI 1.16.0 or later is recommended** so partners can keep talking
when you switch control. The minimum version is 1.13.0. For **Have Sex Here** on shower booths, use SceneZOI **1.15.2 or later** with
HZoi **1.9.0 or later** or another pack with compatible shower scenes.
Close inZOI, extract each ZIP to `Documents/inZOI/Mods`, and enable the mods
in the game.
[HZoi Gameplay releases](https://github.com/acepleiades/HZoi-Gameplay/releases/latest) ·
[Get SceneZOI](https://github.com/acepleiades/SceneZOI/releases/latest) ·
[Get HZoi](https://www.patreon.com/skyrimaceanimations/posts/hzoi-public-174452155)

Choose **Have Sex** under **Romance** to let the pair find a place, or click
supported furniture or clear ground and choose **Have Sex Here**.
SceneZOI keeps your Zoi selected and lets you choose one nearby partner.
Visitors at your current property and members of your group can appear
even at a distance. The list uses the same relationship scores as
**Have Sex**. Ghosts appear dimmed.
If nobody is selectable, a notice appears instead of an empty picker.
Both options check the pair's eligibility and require a route that lets
both Zois complete their Excitement goals. A solo animation alone won't work.
[Who can invite whom](docs/encounter-design.md#who-can-invite-whom) ·
[How Auto chooses scenes](docs/autonomous-scene-start.md#what-auto-mode-does)

**Where will they go?** **Have Sex** and autonomous invitations look for
an empty room first. Zois usually prefer a bed, especially their own.
After using one, the same inviter tries a sofa, a shower booth or, less
often, a standing spot. An empty bedroom can still win over a busy bathroom.

Single and double beds count as one type. The two invitation methods share
a memory of the last venue type for each inviter until you reload the world.
Only encounters that start count. **Have Sex Here** uses your chosen spot
and leaves that history alone.
[How venue selection works](docs/encounter-design.md#automatic-venue-selection)

**One Zoi got there first?** If their queue is free, they wait for their
partner. Cancel the wait or give the waiting Zoi a new command to end
the attempt. The new command stays in the queue.

**They need more privacy.** A nearby Zoi who can see either arrival spot can
stop the encounter before playback. Once it starts, a walk-in must see both
participants in an intimate action. Ghosts don't count in either check.
An unexpected walk-in can make a witness flinch and step away. If you send
them back into the room, the same encounter won't interrupt them again.
[Privacy rules](docs/encounter-design.md#arrival-privacy-check) ·
[Witness reactions](docs/encounter-design.md#witnesses-and-cheating)

**On a date or at a party?** You can invite any eligible Zoi through
**Romance** or **Have Sex Here**, even someone in a different group.
Each Zoi keeps their group. You can leave **Scripted Actions** on.
If inZOI calls a Zoi away and cancels the invitation, it doesn't count
as a refusal.

**When Zois take the initiative**, event duties still matter. A free guest
at a pool party might invite someone. The DJ stays on duty.
[When Zois can invite each other during events](docs/social-events.md)

### Texts, conversations and memories

- **Before an encounter**, Zois with autonomy enabled can send flirty
  texts to eligible partners once they’ve exchanged numbers. Keep them
  awake on different properties or in separate rooms at least eight metres
  apart. Open **Messages** as the recipient to reply. A positive reply
  makes a spontaneous invitation more likely for six in-game hours.
  A text alone never starts an encounter.
- **During an encounter**, Zois can comment on what they’re doing and
  answer each other. Personality shapes how they talk. They can keep
  talking in manual mode, even while you control someone else.
- **Afterward**, open **Relationships**, select the partner and check
  **Relationship Log**. Switch Zois to see how the other partner remembers
  the same moment. The invited partner may text you afterward. When
  both partners finish, you may get to praise, tease or challenge the
  sender. A confident reply can hide hurt feelings.

Zois start these conversations on their own. You can choose how to reply
in **Messages**. Texts and memories can include explicit sexual language.
SceneZOI debug starts skip HZoi Gameplay's encounter writing.
[Texting rules](docs/encounter-design.md#texting-before-an-encounter) ·
[When Zois speak and what they remember](docs/encounter-design.md#speech-and-memories) ·
[How replies affect mood and future texts](docs/encounter-design.md#how-a-follow-up-lands)

### Optional add-ons

- **SceneZOI Barrier Protection** adds visible condoms and per-pair protection
  controls in explicit scenes. It requires HZoi even if you use a different
  pack for the animations. [Requirements](https://github.com/acepleiades/SceneZOI-Barrier-Protection#installation) ·
  [Download Barrier Protection](https://acepleiades.github.io/SceneZOI-Barrier-Protection/)
- **SceneZOI Pregnancy** uses those protection choices and can use HZoi
  Gameplay 1.2.0 or newer to time conversations during staged encounters.
  Follow its requirements for SceneZOI, Barrier Protection and HZoi.
  [Download SceneZOI Pregnancy](https://acepleiades.github.io/SceneZOI-Pregnancy/) ·
  [Setup and requirements](https://github.com/acepleiades/SceneZOI-Pregnancy#install-and-play)

For help or to share what happens in your game, join the
[OStim/SceneZOI Community Discord](https://discord.gg/RECvhVaRcU).
If you enjoy my mods, you can [support my work on Patreon](https://www.patreon.com/skyrimaceanimations).

### Play in another language

Menus, notices and moodlets support all 15 inZOI languages.
**English, Japanese, Korean, Simplified Chinese, Traditional Chinese (Taiwan),
Russian, Brazilian Portuguese and European Portuguese** include all 17,906 lines of partner
dialogue, texts and Relationship Log entries.
Other languages use English for those lines. For translations in native
bubbles, the phone and the Relationship Log, select the corresponding
modded language entry in Game Options. For English, choose standard English.

## For mod authors

- **[Make your first SceneZOI gameplay add-on](https://github.com/acepleiades/SceneZOI/blob/main/docs/first-gameplay-addon.md).**
  Create a ModKit project, package it, and verify your first request in game.
- **[Read HZoi Gameplay's implementation](docs/gameplay-authoring.md).** Follow
  [an invitation](docs/gameplay-authoring.md#add-the-interaction-and-get-an-answer)
  to see how a session starts, or go straight to
  [witnesses and interruptions](docs/gameplay-authoring.md#handle-witnesses-and-interruptions)
  to see how the mod reacts during playback.
- **[Start a goal-driven session](docs/autonomous-scene-start.md).** Build the
  Lua request, choose stage preferences and handle packs with fewer scenes
  or no compatible route.
- **[Coordinate two gameplay add-ons](docs/gameplay-authoring.md#coordinate-with-other-add-ons).**
  Use the invitation origin and stage intent that Pregnancy reads, and the
  shared speech queue that gives important conversations time to finish.
- **[See how an HZoi Gameplay encounter works](docs/encounter-design.md).**
  Read the full flow from eligibility to cleanup, cooldowns and rewards.
- **[Look up inZOI's romance rules](docs/inzoi-romance.md).** See what
  **Set the Mood** checks, how the game distinguishes a score from a
  partnership, and which native rows handle cheating.

## For contributors

[**Writing and localization guide**](docs/encounter-writing/README.md) ·
[Dialogue design and test cases](docs/encounter-memories.md)

Want to improve this mod or its docs? Start with
[Contributing](CONTRIBUTING.md) and the [build and test guide](docs/release-build.md).
Fork the repository and open a pull request with what you changed and how you
checked it.

### Report a problem

Check the [existing issues](https://github.com/acepleiades/HZoi-Gameplay/issues)
and then [open an issue](https://github.com/acepleiades/HZoi-Gameplay/issues/new/choose).
Include your versions, what you clicked and how far the encounter got.
If both Zois arrive and the SceneZOI panel never opens, let the game
run for a few more seconds. Attach **HZoi Gameplay's `history.cfg`** from
the folder below and mention which Zoi you controlled.

    Documents\inZOI\Mods\InGame\HZoiGameplay_4BD2AC16\gameplay_runtime

This local file includes recent encounters, in-game IDs, positions and
relationship checks. Review it before sharing. Nothing is uploaded automatically.
Older builds may lack this file.
[What to include in a report](CONTRIBUTING.md#report-a-problem)

## License

HZoi Gameplay is licensed under [GPL-3.0-only](LICENSE). The player package
includes a separate license notice for the bundled SceneZOI SDK. The inZOI
game, ModKit and HZoi content pack retain their own terms.
