# SPDX-License-Identifier: GPL-3.0-only
"""Stage private reactions to follow-up texts in both writing previews."""

from copy import deepcopy
import json
from pathlib import Path
import runpy


def stage(mod):
    content = mod / "Content"
    patch = content / "JsonPatch/Buff_patch.json"
    table = json.loads(patch.read_text(encoding="utf-8-sig"))
    rows = table["PatchList"]
    existing = {step["Value"]["Id"] for step in rows}

    # RuntimeText can take precedence over the cooked table. Preserve every
    # original title, cause and description in all native languages too.
    loc = runpy.run_path(str(Path(__file__).with_name("prepare-localization.py")))
    catalogs = loc["load_catalogs"]()
    original = loc["read_csv"]("moodlet-text.csv")
    causes = loc["validate"](catalogs, original, loc["read_csv"]("speech-text.csv"))
    native_names = {"en-US": "en", "ko-KR": "ko"}
    locales = {native_names.get(k, k): v for k, v in catalogs.items()}
    texts = {}

    def bind(name, language, title, reason, description):
        prefix = loc["PREFIX"] + name + "_"
        texts.setdefault(prefix + "DisplayTextId", {})[language] = title
        texts.setdefault(prefix + "ReasonTextId", {})[language] = reason + description
        texts.setdefault(prefix + "EmotionReasonDescTextId", {})[language] = description

    for lang, catalog in locales.items():
        for name, (title, body) in catalog["moodlets"].items():
            cause, separator = causes[name]
            bind(name, lang, title, catalog["causes"][cause] + separator, body)

    for suffix, (emotion, points) in loc["TEXT_REACTIONS"].items():
        name = "Text" + suffix
        row_id = "HZoiGameplay_" + name
        if row_id in existing or name in causes:
            raise ValueError(f"Duplicate preview moodlet: {row_id}")
        # Reuse a passive native row with the same emotion and tag icon.
        step = deepcopy(next(s for s in rows if s["Value"]["BuffBasicInfo"]["EmotionId"] == emotion))
        row = step["Value"]
        row["Id"] = row_id
        row["BuffBasicInfo"].update(Duration=90, EmotionValue=points)
        prefix = loc["PREFIX"] + name + "_"
        row["BuffDisplayInfo"].update(
            DisplayTextId=prefix + "DisplayTextId", ReasonTextId=prefix + "ReasonTextId",
            EmotionReasonTitleTextId=prefix + "DisplayTextId",
            EmotionReasonDescTextId=prefix + "EmotionReasonDescTextId",
        )
        rows.append(step)
        for lang, catalog in locales.items():
            reaction = catalog["textReactions"]
            title, body = reaction[suffix]
            bind(name, lang, title, reaction["cause"] + "\r\n", body)

    output = content / "StringTableExport"
    output.mkdir(exist_ok=True)
    strings = {"TableId": "ST_Buff_4BD2AC16", "Entries": {k: v["en"] for k, v in texts.items()},
               "Texts": texts}
    for path, payload in ((patch, table), (output / "RuntimeText_Buff.json", strings)):
        path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
                        encoding="utf-8", newline="\n")
