# HZoi Gameplay source and tests

This directory holds the shipped HZoi Gameplay project, including ground,
bed, sofa and shower booth invitations, the Romance menu and autonomous invitations.
The directory name comes from the first queen-bed test.

- [Follow an encounter through the source](../../docs/gameplay-authoring.md).
- [Build and verify the install ZIP](../../docs/release-build.md).
- [See what players should experience](../../docs/encounter-design.md).

## Where to edit

| Change | Files |
| --- | --- |
| Invitations, movement and SceneZOI requests | [B2 Lua](HZoiGameplay_4BD2AC16/lua/B2/) |
| Picker messages, toasts and visibility traces | [B1 Lua](HZoiGameplay_4BD2AC16/lua/B1/) |
| Native interactions, co-ops, moodlets and speech | [ModKit row patches](HZoiGameplay_4BD2AC16/Content/JsonPatch/) |
| Add-on text and its translations | [Language catalogs](localization/) and the source CSVs below |
| Prepare and verify a release | [`prepare-release.py`](prepare-release.py) and [`prepare-localization.py`](prepare-localization.py) |

## Update player text

Edit the [translation catalogs](localization/) together. Keep placeholders
such as `{partner}`, `{first}` and `{second}`. Translators can put names in
the order that fits their language. The catalogs generate the shared menus,
toasts, ending reasons and native translation files.

For partner speech, Relationship Log entries and texts, edit the
[language sheets](../../docs/encounter-writing/README.md). Staging includes
the reviewed writing automatically. Use `--id-preview` only for a local
routing test.

Edit `textReactions` in each language catalog for
the six follow-up moodlets and their shared cause. Keep the title first
and the description second. Edit [phone-closings.csv](phone-closings.csv)
for the original sender's alternate replies. Keep both the bold and soft
version for every branch. Staging reads these translations directly.
Run `python -B test-preview-assets.py` to check the native keys and languages.

For native text, update the matching source CSV and reimport it into the
StringTable in ModKit. The tables live in [`Content/String/`](HZoiGameplay_4BD2AC16/Content/String/).

| Text shown in game | English source |
| --- | --- |
| Moodlet name and description | [`moodlet-text.csv`](moodlet-text.csv) |
| Overhead speech | [`speech-text.csv`](speech-text.csv) |
| Invitation in the action queue | [`interaction-text.csv`](interaction-text.csv) |

Run `python prepare-localization.py` from this directory to regenerate the
files, then `python prepare-localization.py --check` to verify them. Before release, use the
[build steps](../../docs/release-build.md#stage-and-cook) to stage the mod
with the SDK and package the native StringTables.

Menus, toasts and the reason shown at session end follow the selected game
language. For translated native moodlets, overhead speech and the action queue
title, choose the corresponding modded language entry in Game Options. English
uses the source StringTables. Base-game dialogue keeps inZOI's translations.

## Run the source checks

From this directory, check the native interaction rows and witness movement patch.

```powershell
node test-invitation-rules.js
node test-witness-walk.js
python prepare-localization.py --check
```

The Lua fixtures need the mod's Lua folder and SceneZOI's `sdk/lua/` on the
Lua search path. With a Lua interpreter and a SceneZOI checkout at
`C:/repos/SceneZOI`, run all the Lua checks
from this directory. Run each fixture in its own process.

```powershell
$modLua = "./HZoiGameplay_4BD2AC16/lua"
$env:LUA_PATH = "$modLua/B2/?.lua;$modLua/B2/Components/?.lua;$modLua/B1/?.lua;$modLua/B1/Components/?.lua;C:/repos/SceneZOI/sdk/lua/?.lua;;"
$fixtures = Get-ChildItem -File -Filter 'test*.lua' | Sort-Object Name
foreach ($fixture in $fixtures) {
    lua $fixture.Name
    if ($LASTEXITCODE -ne 0) { throw "Failed $($fixture.Name)" }
}
```

Use the [authoring walkthrough](../../docs/gameplay-authoring.md#give-an-ai-agent-the-part-you-want-to-work-on)
to find a fixture for the code you're changing. For native behavior, repeat the
relevant case in the game.

## Test in game

Use a disposable household at Normal speed. Start at the actual interaction menu.
Try refusal and acceptance, then check movement after Exit. A good routing
check is a bed flush against a wall and a pair of single beds with only one
narrow aisle. For a sofa, take one of the selected seats while the Zois walk
over and confirm the invitation ends without leaving anyone stuck. Test a
booth in a small bathroom, then block the entrance or occupy it mid-walk.
With HZoi 1.9.0, compare the outfits when an activity starts directly
and when you enter through Shower Idle. Both paths should keep swimwear
and accessories. Exit should stop the water and restore both outfits.
Check [venue rotation](npc-venues.md#test-the-venue-search). Try switching
the controlled Zoi during a conversation and again while the pair walks
to the venue.

Choose a spot one Zoi can reach a few seconds before the other. Check for
one `partner_wait_queued` and a release when the partner arrives. Repeat
and cancel the wait. Expect `walk_cancelled` and no start, even if the
partner arrives later. A player command queued during the wait must survive.
If both arrive together or the first Zoi already has another action queued,
the game can skip the wait.

For an eligible refusal case, use an uncommitted pair with Romance 30–60 and
a target with a negative emotional tendency. The native branch refuses about
70% of the time. Check that the dialogue finishes and neither Zoi walks to
the venue. Use a qualifying pair with higher Romance for acceptance.
[Native answer rules](../../docs/inzoi-romance.md#set-the-mood-next-to-bed-menu-rules)

Check [HZoi Gameplay's history.cfg](../../CONTRIBUTING.md#report-a-problem).
If a native social event takes over during an approach or a venue walk,
check for `social_event_interrupted` with the correct participant and
action. Confirm the native event continues, the invitation ends once
and a later invitation can start when the pair is free.
`accepted` or `refused` records the finished conversation. For a successful
start, follow `both_arrived`, arrival validation, `arrival_privacy_confirmed`,
`start_accepted` and `session_started`. `session_ended` includes the SceneZOI cleanup result.
Record the two Zois, the venue and the last step that completed when reporting
a failure. [Reading the history](../../CONTRIBUTING.md#reading-an-invitation-history) ·
[Release checks](../../docs/release-build.md#verify-the-release-zip)
