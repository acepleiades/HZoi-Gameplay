# Build HZoi Gameplay

To test a source change in game, build a ZIP in an isolated Windows ModKit
project. Use the same SceneZOI checkout for the SDK and the framework build.
For integration checks, use a SceneZOI build with `preserve_groups_by_default`.
[`VenueInvite.lua`](../prototype/queen-bed/HZoiGameplay_4BD2AC16/lua/B2/Components/VenueInvite.lua)
checks the full `FEATURES` list against `get_version` for every invitation.
Autonomous invitations also require `background_sessions`. Test shared
witness dialogue with `session_speech` enabled.
[Installation instructions](../README.md#install)

## Stage and cook

From `prototype/queen-bed`, run the following. Set the SceneZOI checkout,
ModKit installation and isolated project paths. Use fresh paths for
`$staged`, `$exportRoot`, `$filteredExport` and the output ZIP. The website
looks for `HZoiGameplay-<version>.zip` on the matching `v<version>` release.

```powershell
$sceneZOI = "C:/repos/SceneZOI"
$modkitRoot = "C:/isolated-build/inZOIModKit"
$project = Join-Path $modkitRoot "inZOIModKit/inZOIModKit.uproject"
$exportRoot = "C:/isolated-build/HZoiGameplay-export"
$filteredExport = "C:/isolated-build/HZoiGameplay-filtered"
$modId = "HZoiGameplay_4BD2AC16"
$version = (Get-Content -Raw "$modId/$modId.uplugin" | ConvertFrom-Json).VersionName
$staged = Join-Path (Split-Path $project -Parent) "Mods/$modId"

python prepare-localization.py --check
if ($LASTEXITCODE -ne 0) { throw "Localization verification failed." }

python prepare-release.py stage --scenezoi $sceneZOI --project $project
if ($LASTEXITCODE -ne 0) { throw "Staging failed." }

& "$modkitRoot/Engine/Build/BatchFiles/RunUAT.bat" PackageUGC `
  "-Project=$project" "-StagingDirectory=$staged" "-ExportToGameMods=$exportRoot" `
  -TargetPlatform=Windows -ugc_cook -nocompile -nocompileuat -nop4 -NoSubmit `
  -unattended -noturnkeyvariables -ddc=NoZenLocalFallback
if ($LASTEXITCODE -ne 0) { throw "ModKit packaging failed." }

python prepare-release.py filter --modkit-root $modkitRoot --project $project `
  --exported (Join-Path $exportRoot $modId) --output $filteredExport
if ($LASTEXITCODE -ne 0) { throw "Container filtering failed." }

python prepare-release.py archive --scenezoi $sceneZOI --modkit-root $modkitRoot `
  --prepared $staged --exported $filteredExport --output "HZoiGameplay-$version.zip"
if ($LASTEXITCODE -ne 0) { throw "Package verification failed." }
```

The script stamps the staged diagnostics with the plugin version, copies
the matching SceneZOI SDK into the staged mod and regenerates
the invitation and localization files. Filter the cook before another cook
replaces its response files. The filter keeps the mod's StringTables and
omits base-game assets. The archive step lists the resulting containers again
and verifies the registry, 14 non-English translation files, protected Lua,
encoded UI, and native patches against the prepared inventory. It keeps the
native asset hash, updates checksums for the rebuilt containers, and declares
SceneZOI as the package dependency. It includes the
HZoi Gameplay GPLv3 license as `LICENSE.txt` and the SceneZOI SDK's separate license as
`LICENSE-SceneZOI-SDK.txt`, then prints the finished ZIP's SHA-256.

Use the default stage command for public releases. It includes participant
speech, phone messages and Relationship Log entries in English, Japanese,
Korean, Simplified Chinese, Traditional Chinese (Taiwan), Russian, Brazilian Portuguese and
European Portuguese. The build requires all 17,906 writing IDs in each of these eight
languages. Partial catalogs use translated lines wherever available and English
for the remaining IDs. To stage a new supported language, put its reviewed UTF-8
`id,text` rows in `docs/encounter-writing/<locale>/` using the same sheet names
as English. Omit pending rows and sheets. Both native strings and plain-text
phone openers use these files. When every sheet is complete, add its native
locale key to `COMPLETE_LOCALES` in `preview_assets.py` to enforce full coverage.
The phone command, notices, alternate closings and private moodlets cover all
15 game locales.

The existing flag `--writing-preview` is an alias for the default.
Use `--id-preview` to inspect routing by ID on a test save, or
`--without-writing` to compare with the earlier build without partner
dialogue. Keep those two diagnostic packages out of releases.
Run `python -B test-preview-assets.py` to verify the staging modes.

If you are changing text, update and reimport the source StringTables first. [Localization and source checks](../prototype/queen-bed/README.md#update-player-text)

## Verify the release ZIP

Install the exact ZIP with the matching SceneZOI build and the latest HZoi
player pack. Also check a compatible third-party pack with HZoi and its
dependent add-ons disabled, then a roster with no matching content.
Start a fresh inZOI process, load a disposable save at Normal speed, and use
ordinary interactions for these checks.

1. Confirm SceneZOI, HZoi Gameplay and the animation pack appear enabled.
   A compatible pair should see
   **Have Sex Here** with a burning heart on beds, sofas, shower booths and walkable ground. Confirm the
   action has no gold **MOD** badge and other mod actions keep their badges.
   Open the actual object menu on each shower booth and wait for the rows
   to settle. Sending the furniture ID directly skips the visibility filter.
   Confirm each opens SceneZOI's picker with the controlled Zoi locked in
   and one partner slot. Check score boundaries, dimmed ghosts and a notice
   if nobody is selectable. Repeat in a group and confirm that opening and
   cancelling leave the membership intact.
   Compare it with **Have Sex** under Romance. Check the score thresholds,
   native compatibility, remote-city status, and initiator mood restrictions.
   Verify that both Zois need the `Adult` body age and the pair must pass
   `IsLovable`. Change a partner's eligibility with the picker open and
   verify **Choose** rechecks it.
   Repeat with the clock paused, first with an empty queue and then with
   ordinary tasks before and after the invitation. Hover over the waiting
   burning-heart speech bubble and check for **Invite to Have Sex**. Verify
   the task can be canceled and runs in order when play resumes. Include
   **Move Here** in the queue. Switch away before each invitation reaches the
   front. The venue task should wait for its original Zoi's picker and open at
   the selected location when you switch back. On beds, check that an empty
   bed stays available while the picker is open. The queued task remembers
   the furniture without targeting it through the native action queue.
   Check that a bed in use by another Zoi still blocks the invitation.
   The Romance invitation should
   continue with the chosen partner while you control another Zoi. Queue
   several Romance invitations for the same partner while paused. On resume,
   one invitation should proceed. The overlapping requests should report that
   an invitation is already in progress and clear from their owners' queues.
   While the controlled Zoi is in a SceneZOI session, try another
   invitation from furniture, the ground, and the Romance menu. The existing
   session should continue and the new invitation should clear. On framework
   builds that emit `SceneZOI.InteractionBlocked`, also verify that the
   active-session toast appears. SceneZOI 1.7.5 clears the action silently.
2. Run one refusal and one acceptance. Make sure both queues clear after
   refusal. After acceptance, watch both Zois walk to the venue and verify
   **Exit** restores normal movement. Cancel the walk after acceptance and
   verify its toast is distinct from an unreachable venue. Repeat on a bed,
   sofa, shower booth and walkable ground. Check [history.cfg](../CONTRIBUTING.md#reading-an-invitation-history)
   for the packaged version and a distinct attempt for each invitation.
   For HZoi 1.9.0, start a shower activity without visiting the idle.
   Repeat with everyday clothes and then with swimwear and accessories.
   Both Zois should remove ordinary clothes and keep swimwear and accessories.
   Verify the booth effects stop and both outfits return on Exit.
   Switch control before arrival, then check focus or notice suppression.
   Restart inZOI and verify that earlier entries survive the next invitation.
   Run the [social event checks](social-events.md#regression-checks) with
   a date, a guest and a Zoi on duty. Compare both player entry points
   with autonomous invitations. Check both groups' IDs, leaders and members
   before selection, during playback and after Exit.
3. With autonomy enabled, run the [NPC venue checks](../prototype/queen-bed/npc-venues.md#test-the-venue-search).
   Verify a native bed assignment, the fallback without an assignment, both
   search passes, and independent claims. Test the controlled Zoi as both
   initiator and invited partner. Check that an available partner can respond
   with autonomy off and that a player-queued action takes priority during
   preparation. An uninvolved controlled Zoi can keep playing during a
   background session. With SceneZOI 1.15.0 or later, switch first to
   a nearby household member and then to one far enough away for the game
   to unload a participant. Expect continued playback nearby and a quiet
   end on unload.
4. Switch to a non-English modded language and repeat after a fresh launch.
   Check the menu and picker, one moodlet, an overhead line and the
   session-ending reason. Follow the [dialogue walkthrough](encounter-memories.md#try-texts-conversations-and-memories)
   to check both phones, participant speech after switching control,
   both partners’ Relationship Logs and a follow-up with its closing.
   Repeat in a locale with English dialogue fallback. Check for actual
   wording in each channel and verify all three reply choices are visible.
5. Check one ordinary witness exit and an interruption. The normal gameplay
   ending should count down to auto-dismiss. A technical ending should remain
   available to read.
   Check an observer within range across a solid wall and through a closed
   doorway. Before playback, an obstruction should let the pair start even
   when the observer's relationship scores are too low. During playback, the
   observer reacts once both Zois are visible. Repeat with the camera cutting
   away the wall.
   Run the doorway check again while a permitted Zoi walks through it and the
   door swings open. A sightline through the gap should count. Move the
   observer to an angle where the leaf or a wall farther back crosses the
   sightline and verify that the geometry blocks it again.
6. Let a married pair finish both goals. Verify the game receives one +10
   Family request after cleanup and no Romance reward. Check Family in both
   directions and account for inZOI's relationship limits.
7. Check the witness fixtures for the same `Adult` body-age requirement on
   bystander remarks at playback start and walk-in lines. Use a neutral
   movement test to verify a silent witness can still leave and clear the
   queue. Repeat the privacy check with a ghost as the only observer. Verify
   the ghost causes no denial, remark, stop vote or cheating reaction.
   A visible living observer with Friendship 50 toward the same-sex
   participant and Romance 0 toward both should fail the check. While
   controlling the initiator, expect the privacy toast, cleared queues and
   no playback. Check the sightline and scores in the
   [invitation log](../CONTRIBUTING.md#report-a-problem).
8. With Barrier Protection and SceneZOI Pregnancy enabled, try a player
   invitation and a native autonomous invitation. Confirm the original source
   and the planned lead-in reach Pregnancy even if control changes. On a
   visible session, queue an ordinary walk-in reaction alongside a protection
   conversation. Check that the bubbles take turns, task progress resumes
   after the protection exchange, and navigation discards a stale reaction.
   Repeat an ordinary witness reaction with Pregnancy disabled.
   [Pregnancy setup](https://github.com/acepleiades/SceneZOI-Pregnancy) ·
   [Speech priority](https://github.com/acepleiades/SceneZOI/blob/main/docs/session-speech.md)

Use the [encounter checks](encounter-design.md#acceptance-checks)
and the [full invitation test notes](../prototype/queen-bed/README.md#test-in-game)
for detailed cases. Record the exact package versions and hash alongside the
test results.
