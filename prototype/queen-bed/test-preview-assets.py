# SPDX-License-Identifier: GPL-3.0-only
"""Check both staging modes and every native record and speech ID without cooking."""

import csv
import json
import re
from pathlib import Path
import runpy
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
RELEASE = runpy.run_path(str(HERE / "prepare-release.py"))
MOD = RELEASE["MOD"]
CATALOG = HERE.parents[1] / "docs/encounter-writing"


def read_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def stage(folder, sdk, preview):
    project = folder / "inZOIModKit.uproject"
    project.parent.mkdir()
    project.write_text("{}", encoding="utf-8")
    command = [sys.executable, "-B", str(HERE / "prepare-release.py"), "stage",
               "--project", str(project), "--scenezoi", str(sdk)]
    if preview:
        command.append("--id-preview")
    subprocess.run(command, check=True)
    files = RELEASE["non_assets"](folder / "Mods" / MOD)
    flag = files["lua/B2/WritingPreviewEnabled.lua"].read_text(encoding="utf-8")
    assert ("enabled = true" in flag) == preview
    assert ('require("EncounterWriting")' in flag) == preview
    # The game's Lua check scans imports before it evaluates conditions.
    imports = set()
    for key, path in files.items():
        if key.startswith("lua/") and key.endswith(".lua"):
            imports.update(re.findall(r"""\brequire\s*\(?\s*["']([^"']+)["']""",
                                      path.read_text(encoding="utf-8")))
    for name in ("EncounterWriting", "EncounterMemory", "EncounterPhone",
                 "MemoryCatalog", "DialogueSelection", "TextAutonomy", "TextPersonality"):
        assert (f"lua/B2/{name}.lua" in files) == preview, name
        assert (name in imports) == preview, name
    menu = files["non_ufs/JsonPatch/Text_UI_patch.json"].read_text(encoding="utf-8")
    assert ("HZoiGameplay_TextPreview" in menu) == preview
    return files


def check_table(files, table, sheet, data, field, original=()):
    patch = RELEASE["load"](files[f"non_ufs/JsonPatch/{table}_patch.json"])["PatchList"]
    strings = RELEASE["load"](files[f"non_ufs/StringTableExport/RuntimeText_{table}.json"])
    assert strings["TableId"] == f"ST_{table}_4BD2AC16"
    assert strings["Entries"].keys() == strings["Texts"].keys()
    assert patch[:len(original)] == list(original)
    rows = {step["Value"]["Id"]: step["Value"] for step in patch[len(original):]}
    assignments = read_rows(CATALOG / sheet)
    assert len(rows) == len(patch) - len(original) == len(assignments)
    assert len({step["Value"]["Id"].casefold() for step in patch}) == len(patch)
    for assignment in assignments:
        key = assignment["id"]
        row = rows["HZoiGameplay_" + key.replace(".", "_").replace("-", "_")]
        assert row.get("bIsImportant", False) is False
        entry, = row[data]
        assert entry["ListKey"] == "1"
        if table == "SpeechBubble":
            assert entry["IntervalSec"] == 0.2 and entry["LifeTime"] == 121
            assert entry["bOverride"] and entry["Probability"] == 1
        text_id = entry[field]
        assert strings["Entries"][text_id] == strings["Texts"][text_id]["en"] == key
    for step in original:
        token = step["Value"][data][0][field]
        assert len(strings["Texts"][token]) == 15
        assert strings["Entries"][token] == strings["Texts"][token]["en"]


def check_writing_sets():
    # Every family has the complete action-only set for each side, even
    # when actor and target describe the same kind of mutual contact.
    actions = {r["action"]: r for r in read_rows(CATALOG / "actions.csv")}
    assert {"breast_job", "tribadism", "penis_to_penis_rubbing", "anal_fingering", "anilingus"} <= actions.keys()
    assert {"tribadism", "penis_to_penis_rubbing"} <= {k for k, v in actions.items() if v["contact"] == "mutual"}
    assert set(actions).isdisjoint({"frot", "frottage"}), "Aliases must not create writing families"
    mutual = actions["penis_to_penis_rubbing"]
    assert mutual["actor_role"] == mutual["target_role"] == "penis"
    slots = {(key, side): set() for key in actions for side in ("actor", "target")}
    for sheet in ("speech", "relationship-log", "before", "after"):
        for row in read_rows(CATALOG / f"{sheet}.csv"):
            assert not row["text"]
            if row["moment"] in actions:
                pool = slots[row["moment"], row["view"]]
                key = (row["turn"], row["voice"], row["moodlet"], row["event"])
                assert key not in pool
                pool.add(key)
    reference = slots["handjob", "actor"]
    assert len(reference) == 313
    for side, assignments in slots.items():
        assert assignments == reference, side


def check_phone(files):
    # Each native reply set must keep one action, one viewpoint and one voice.
    table = RELEASE["load"](files["non_ufs/JsonPatch/CustomMobileMessage_patch.json"])
    strings = RELEASE["load"](files["non_ufs/StringTableExport/RuntimeText_CustomMobileMessage.json"])
    rows = {p["Value"]["Id"]: p["Value"] for p in table["PatchList"]}
    assert len(rows) == len(table["PatchList"])
    expected = set()
    for phase, branches in (("before", ("yes", "later", "no")), ("after", ("echo", "ask", "end"))):
        for r in read_rows(CATALOG / f"{phase}.csv"):
            if r["turn"] != f"{phase}.{branches[0]}":
                continue
            suffix = f"{r['moment']}.{r['view']}.{r['voice']}"
            template = "HZoiGameplay_" + phase + "_" + suffix.replace(".", "_")
            expected.add(template)
            row = rows[template]
            for slot, branch in zip(("Positive", "Normal", "Negative"), branches):
                option = f"{phase}.{branch}.{suffix}"
                label = row[f"{slot}AnswerButtonStrId"]
                key = row["MessageData"][f"{slot}AnswerStrId"]
                for text_id in (label, key):
                    assert strings["Entries"][text_id] == strings["Texts"][text_id]["en"] == option
    assert expected == rows.keys()


def check_menu(files):
    bag = "HZoiGameplay_TextPreview"

    def patch(name):
        return RELEASE["load"](files[f"non_ufs/JsonPatch/{name}_patch.json"])["PatchList"]

    def lookup(name, column, identifier=bag):
        row, = [step["Value"] for step in patch(name) if step["Value"].get(column) == identifier]
        return row

    romance = [step for step in patch("TalkSelection")
               if step["Query"] == "TalkSelection[Id=Romance].InteractionBagList"]
    assert all(step["Method"] == "Append" and step["Enabled"] for step in romance)
    assert [step["Value"] for step in romance] == [["HZoiGameplay_FindVenue"], [bag]]
    command = lookup("InteractionBag", "Id")
    sequence, = command["InteractionSequence"]
    action, = sequence["InteractionInfos"]
    assert action["InteractionId"] == bag and not command["DisplayInfo"]["bHideUI"]
    assert lookup("Interaction", "ID")["ActionIdList"] == [bag]
    delay, = lookup("Action_Interaction", "id")["actions"]
    assert delay["command"] == "Delay" and delay["baseObject"] == "Self"
    assert delay["f1"] == 0.1 and delay["bEnableInsertAutoMove"] is False
    assert lookup("Action_Interaction", "id", "HZoiGameplay_WaitForClock")["actions"][0]["f1"] == 1440
    ui = lookup("Text_UI", "Id", "SceneZOI_Declaration_hzoi-gameplay__interaction_menu__invitations")
    entry, = [v for v in json.loads(ui["Text"])["data"]["entries"] if v["id"] == bag]
    assert entry["menu"] == "talk" and entry["label"] and len(entry["translations"]) == 15


def test():
    check_writing_sets()
    with TemporaryDirectory(prefix="hzg-preview-test-") as tmp:
        base = Path(tmp)
        # The stage step copies the SDK. This fixture never runs any Lua.
        sdk = base / "sdk-fixture"
        module = sdk / "sdk/lua/SceneZOIAddon"
        module.mkdir(parents=True)
        (module / "Json.lua").touch()
        (sdk / "LICENSE").touch()
        normal = stage(base / "normal", sdk, False)
        preview = stage(base / "preview", sdk, True)
        assert not any(key.startswith("non_ufs/StringTableExport/") for key in normal)
        for name in ("RelationshipRecord", "CustomMobileMessage"):
            key = f"non_ufs/JsonPatch/{name}_patch.json"
            assert key not in normal and key in preview
        speech = "non_ufs/JsonPatch/SpeechBubble_patch.json"
        assert normal[speech].read_bytes() == (HERE / MOD / "Content/JsonPatch/SpeechBubble_patch.json").read_bytes()
        original = RELEASE["load"](normal[speech])["PatchList"]
        check_table(preview, "SpeechBubble", "speech.csv", "SpeechBubbleData", "MessageTextId", original)
        check_table(preview, "RelationshipRecord", "relationship-log.csv", "DataList", "DescTextId")
        check_phone(preview)
        check_menu(preview)


if __name__ == "__main__":
    test()
    print("Native writing preview IDs, witness speech and normal stage isolation passed.")
