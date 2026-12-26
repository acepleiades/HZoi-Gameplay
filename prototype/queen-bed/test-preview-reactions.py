# SPDX-License-Identifier: GPL-3.0-only
"""Verify the native Buff data staged by test-preview-assets.py."""

import csv
import json
from pathlib import Path
import re
import runpy


HERE = Path(__file__).resolve().parent
PATCH = "non_ufs/JsonPatch/Buff_patch.json"
STRINGS = "non_ufs/StringTableExport/RuntimeText_Buff.json"
EFFECTS = {
    "Cherished": ("Touched", 2), "Thrilled": ("Excited", 2),
    "Determined": ("Convinced", 2), "SecondGuessing": ("Uneasy", 1),
    "Stung": ("Irritated", 1), "Amused": ("Funny", 1),
}


def check_reactions(normal, preview, written):
    assert STRINGS not in normal
    assert normal[PATCH].read_bytes() == (HERE / "HZoiGameplay_4BD2AC16/Content/JsonPatch/Buff_patch.json").read_bytes()
    for filename in (PATCH, STRINGS):
        assert preview[filename].read_bytes() == written[filename].read_bytes()
    original = json.loads(normal[PATCH].read_bytes())["PatchList"]
    rows = json.loads(preview[PATCH].read_bytes())["PatchList"]
    assert rows[:len(original)] == original
    ids = {r["Value"]["Id"].casefold() for r in rows}
    assert len(rows) == len(ids) == len(original) + len(EFFECTS)

    table = json.loads(preview[STRINGS].read_bytes())
    assert table["TableId"] == "ST_Buff_4BD2AC16"
    texts = table["Texts"]
    assert table["Entries"] == {key: variants["en"] for key, variants in texts.items()}
    with (HERE / "moodlet-text.csv").open(encoding="utf-8-sig", newline="") as f:
        english = {r["Key"]: r["SourceString"] for r in csv.DictReader(f)}
    assert english.items() <= table["Entries"].items()

    # The runtime table must preserve the cooked translations, including
    # each cause's original line break and the text shared by variant rows.
    languages = {"en"}
    for filename, path in normal.items():
        if not filename.endswith("/Blue_Data.po"):
            continue
        culture = path.parent.name.removesuffix("_mod")
        language = "ko" if culture == "ko-KR" else culture
        languages.add(language)
        assert path.read_bytes() == preview[filename].read_bytes() == written[filename].read_bytes()
        pairs = re.findall(r'msgctxt "ST_Buff_4bd2ac16,([^"]+)"\nmsgid .*\nmsgstr (.*)',
                           path.read_text(encoding="utf-8-sig"))
        expected = {key: json.loads(value) for key, value in pairs}
        assert expected.keys() == english.keys()
        assert expected == {key: texts[key][language] for key in english}
    assert len(languages) == 15
    assert all(variants.keys() == languages for variants in texts.values())

    catalogs = runpy.run_path(str(HERE / "prepare-localization.py"))["load_catalogs"]()
    native = {"en-US": "en", "ko-KR": "ko"}
    expected_reactions = {native.get(k, k): v["textReactions"] for k, v in catalogs.items()}
    assert expected_reactions.keys() == languages
    new_keys = set()
    additions = {r["Value"]["Id"]: r for r in rows[len(original):]}
    for suffix, (emotion, points) in EFFECTS.items():
        identifier = "HZoiGameplay_Text" + suffix
        step = additions[identifier]
        assert step["Enabled"] and step["Method"] == "Append" and step["Query"] == "Buff"
        row = step["Value"]
        assert not any(v for k, v in row.items() if k.endswith("ScriptIdList"))
        basic, display = row["BuffBasicInfo"], row["BuffDisplayInfo"]
        assert (basic["EmotionId"], basic["EmotionValue"], basic["Duration"]) == (emotion, points, 90)
        assert display["HiddenFromUI"] is False and display["DisplayTextId"] == display["EmotionReasonTitleTextId"]
        for field in ("DisplayTextId", "EmotionReasonDescTextId", "ReasonTextId"):
            key = display[field]
            assert key == f"mod_Buff_BuffDisplayInfo_{identifier}_{field}"
            new_keys.add(key)
            variants = texts[key]
            for language, value in variants.items():
                assert value.strip() and value != key
                assert (value == variants["en"]) == (language == "en"), (key, language)
        for lang in languages:
            reason = texts[display["ReasonTextId"]][lang]
            cause, body = reason.split("\r\n")
            localized = expected_reactions[lang]
            assert cause == localized["cause"]
            assert (cause == expected_reactions["en"]["cause"]) == (lang == "en")
            assert [texts[display["DisplayTextId"]][lang], body] == localized[suffix]
            assert body == texts[display["EmotionReasonDescTextId"]][lang]
    assert texts.keys() - english.keys() == new_keys
