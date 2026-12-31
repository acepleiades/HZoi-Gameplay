# SPDX-License-Identifier: GPL-3.0-only
"""Build the localized encounter tables or an ID-only test set in staging."""

import argparse
import csv
import json
from pathlib import Path
import re
import runpy

SOURCE = Path(__file__).resolve().parent
CATALOG = SOURCE.parents[1] / "docs/encounter-writing"
MOD = "HZoiGameplay_4BD2AC16"
COMPLETE_LOCALES = {"en", "ja-JP", "ko", "zh-CN", "zh-TW", "ru-RU", "pt-BR", "pt-PT"}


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


def writing_text(sheet, folder, *, partial=False):
    """Read localized copy and reject missing IDs for complete locales."""
    path = folder / sheet
    if partial and not path.exists():
        return {}
    with (CATALOG / sheet).open(encoding="utf-8-sig", newline="") as stream:
        expected = {row["id"] for row in csv.DictReader(stream)}
    lines = {}
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.reader(stream, strict=True)
        if next(reader, None) != ["id", "text"]:
            raise ValueError(f"{path} must have an id,text header")
        for number, row in enumerate(reader, 2):
            if len(row) != 2:
                raise ValueError(f"{path} row {number} must have exactly two fields")
            key, text = row
            if key not in expected or key in lines:
                raise ValueError(f"{path} row {number}: unexpected or duplicate ID {key!r}")
            if (not text or text != text.strip() or text in expected
                    or any(ord(c) < 32 or 127 <= ord(c) <= 159 or c in "\u2028\u2029" for c in text)):
                raise ValueError(f"{path} row {number}: invalid plain text for {key}")
            lines[key] = text
    missing = expected - lines.keys()
    if missing and not partial:
        raise ValueError(f"{path} missing {len(missing)} IDs, including {min(missing)}")
    return lines


def localized_text(sheet):
    from preview_phone_assets import LOCALES

    translations = {}
    for locale in LOCALES:
        folder = CATALOG / ("ko-KR" if locale == "ko" else locale)
        lines = writing_text(sheet, folder, partial=locale not in COMPLETE_LOCALES)
        for key, text in lines.items():
            translations.setdefault(key, {})[locale] = text
    return translations


def save(path, payload):
    path.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
                    encoding="utf-8", newline="\n")


def stage_records(mod, logs=None, live=None):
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
    invitations = localization["read_csv"]("interaction-text.csv")
    translated = {
        key: {native_names.get(culture, culture): texts["messages"][english]
              for culture, texts in locales.items()}
        for key, english in (bubbles | invitations).items()
    }
    cultures = [native_names.get(culture, culture) for culture in locales]
    existing = len(bubbles)
    for row, key in entries("speech.csv", "live"):
        token = f"mod_SpeechBubble_SpeechBubbleData_1_{row}_MessageTextId"
        if token in bubbles:
            raise ValueError(f"Preview shadows existing speech: {token}")
        bubbles[token] = live[key]["en"] if live is not None else key
        if live is not None:
            translated[token] = dict.fromkeys(cultures, bubbles[token]) | live[key]
        speech["PatchList"].append({
            "Method": "Append", "Query": "SpeechBubble", "Enabled": True,
            "Value": {"Id": row, "SpeechBubbleData": [{
                "ListKey": "1", "MessageTextId": token, "Icon": "None",
                "SpeechBubbleOption": "Basic", "IntervalSec": 0.2,
                "LifeTime": 121, "bOverride": True, "Probability": 1,
            }]},
        })
    live_count = len(bubbles) - existing
    memories = {}
    for row, key in entries("relationship-log.csv", "log"):
        token = f"mod_RelationshipRecord_{row}_1"
        # Only the displayed text changes. Saved records and history use the same IDs.
        memories[token] = logs[key]["en"] if logs is not None else key
        if logs is not None:
            translated[token] = dict.fromkeys(cultures, memories[token]) | logs[key]
        records["PatchList"].append({
            "Method": "Append", "Query": "RelationshipRecord", "Enabled": True,
            "Value": {"Id": row, "bIsImportant": False, "Icon": "None",
                      "TooltipTextId": "", "RelationshipRecordTags": [],
                      "DataList": [{"ListKey": "1", "DescTextId": token}]},
        })
    save(speech_path, speech)
    save(patches / "RelationshipRecord_patch.json", records)
    for name, values in (("SpeechBubble", bubbles), ("RelationshipRecord", memories), ("InteractionBag", invitations)):
        # Entries supplies the native fallback for untranslated IDs.
        save(strings / f"RuntimeText_{name}.json", {
            "TableId": f"ST_{name}_4BD2AC16", "Entries": values,
            "Texts": {k: translated.get(k, {"en": v}) for k, v in values.items()},
        })
    kind = "localized Relationship Log entries" if logs is not None else "Relationship Log IDs"
    speech_kind = "localized speech bubbles" if live is not None else "live IDs"
    print(f"Staged {live_count} {speech_kind} and {len(memories)} {kind}.")


def stage(mod, writing_preview=False):
    import preview_phone_assets
    import preview_reactions

    mod = mod.resolve()
    if mod.name != MOD or mod.is_relative_to(SOURCE) or mod.parent.name != "Mods":
        raise ValueError("Supply the isolated staged mod, never the source tree.")
    logs = localized_text("relationship-log.csv") if writing_preview else None
    live = localized_text("speech.csv") if writing_preview else None
    phone = None
    if writing_preview:
        phone = {}
        for phase in preview_phone_assets.BRANCHES:
            phone.update(localized_text(f"{phase}.csv"))
    stage_records(mod, logs, live)
    preview_phone_assets.stage(mod, phone)
    preview_reactions.stage(mod)
    if writing_preview:
        (mod / "lua/B1/WritingLocaleEnabled.lua").write_text(
            "return true\n", encoding="utf-8", newline="\n")
    (mod / "lua/B2/WritingPreviewEnabled.lua").write_text(
        'return {enabled = true, writing = require("EncounterWriting")}\n',
        encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mod", type=Path)
    parser.add_argument("--writing-preview", action="store_true")
    args = parser.parse_args()
    stage(args.mod, args.writing_preview)
