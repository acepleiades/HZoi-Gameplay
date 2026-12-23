# SPDX-License-Identifier: GPL-3.0-only
"""Build native IDs for the opt-in encounter writing preview, in staging only."""

import csv
import json
from pathlib import Path
import re
import runpy
import sys

SOURCE = Path(__file__).resolve().parent
CATALOG = SOURCE.parents[1] / "docs/encounter-writing"
MOD = "HZoiGameplay_4BD2AC16"


def row_id(key):
    # The runtime derives the same native row from each public writing ID.
    return "HZoiGameplay_" + re.sub(r"[.\-]", "_", key)


def entries(sheet, prefix):
    seen = set()
    with (CATALOG / sheet).open(encoding="utf-8-sig", newline="") as src:
        for line in csv.DictReader(src):
            key = line["id"]
            row = row_id(key)
            if not key.startswith(prefix + ".") or not re.fullmatch(r"[A-Za-z0-9_]+", row):
                raise ValueError(f"Invalid {sheet} ID: {key!r}")
            if row.casefold() in seen:
                raise ValueError(f"Duplicate native row: {row}")
            seen.add(row.casefold())
            yield row, key
    if not seen:
        raise ValueError(f"Empty preview inventory: {sheet}")


def save(path, payload):
    path.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
                    encoding="utf-8", newline="\n")


def stage_records(mod):
    patches = mod / "Content/JsonPatch"
    strings = mod / "Content/StringTableExport"
    strings.mkdir(exist_ok=True)
    speech_path = patches / "SpeechBubble_patch.json"
    speech = json.loads(speech_path.read_text(encoding="utf-8-sig"))
    records = {"Struct": "RelationshipRecord", "BaseVersion": speech["BaseVersion"],
               "SaveVersion": speech["SaveVersion"], "PatchList": []}

    # Keep witness/arrival rows and translations available under either the
    # original cooked table or the game's RuntimeText table for this type.
    localization = runpy.run_path(str(SOURCE / "prepare-localization.py"))
    locales = localization["load_catalogs"]()
    bubbles = localization["read_csv"]("speech-text.csv")
    native_names = {"en-US": "en", "ko-KR": "ko"}
    translated = {
        key: {native_names.get(culture, culture): texts["messages"][english]
              for culture, texts in locales.items()}
        for key, english in bubbles.items()
    }
    for row, key in entries("speech.csv", "live"):
        token = f"mod_SpeechBubble_SpeechBubbleData_1_{row}_MessageTextId"
        if token in bubbles:
            raise ValueError(f"Preview shadows existing speech: {token}")
        bubbles[token] = key
        speech["PatchList"].append({
            "Method": "Append", "Query": "SpeechBubble", "Enabled": True,
            "Value": {"Id": row, "SpeechBubbleData": [{
                "ListKey": "1", "MessageTextId": token, "Icon": "None",
                "SpeechBubbleOption": "Basic", "IntervalSec": 0.2,
                "LifeTime": 121, "bOverride": True, "Probability": 1,
            }]},
        })
    memories = {}
    for row, key in entries("relationship-log.csv", "log"):
        token = f"mod_RelationshipRecord_{row}_1"
        memories[token] = key
        records["PatchList"].append({
            "Method": "Append", "Query": "RelationshipRecord", "Enabled": True,
            "Value": {"Id": row, "bIsImportant": False, "Icon": "None",
                      "TooltipTextId": "", "RelationshipRecordTags": [],
                      "DataList": [{"ListKey": "1", "DescTextId": token}]},
        })
    save(speech_path, speech)
    save(patches / "RelationshipRecord_patch.json", records)
    for name, values in (("SpeechBubble", bubbles), ("RelationshipRecord", memories)):
        # IDs are language independent. Entries supplies the native fallback.
        save(strings / f"RuntimeText_{name}.json", {
            "TableId": f"ST_{name}_4BD2AC16", "Entries": values,
            "Texts": {k: translated.get(k, {"en": v}) for k, v in values.items()},
        })
    print(f"Staged {len(bubbles) - len(translated)} live and {len(memories)} Relationship Log IDs.")


def stage(mod):
    import preview_phone_assets
    import preview_text_menu

    mod = mod.resolve()
    if mod.name != MOD or mod.is_relative_to(SOURCE) or mod.parent.name != "Mods":
        raise ValueError("Supply the isolated staged mod, never the source tree.")
    stage_records(mod)
    preview_phone_assets.stage(mod)
    preview_text_menu.stage_menu(mod)
    (mod / "lua/B2/WritingPreviewEnabled.lua").write_text(
        'return {enabled = true, writing = require("EncounterWriting")}\n',
        encoding="utf-8", newline="\n")


if __name__ == "__main__":
    stage(Path(sys.argv[1]))
