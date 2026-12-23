"""Stage reply labels for ID-only native phone previews. No effects or scheduled events."""

import csv
import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[2] / "docs/encounter-writing"
LOCALES = "en ko de-DE es-ES fr-FR it-IT ja-JP nl-NL pl-PL pt-BR pt-PT ru-RU tr-TR zh-CN zh-TW".split()
FIELDS = ("Positive", "Normal", "Negative")
BRANCHES = {"before": ("yes", "later", "no"), "after": ("echo", "ask", "end")}


def reply_sets():
    for phase, branches in BRANCHES.items():
        groups = {}
        acks = {}
        with (CATALOG / f"{phase}.csv").open(encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                turn = row["turn"].split(".")[1]
                if turn == "ack":
                    acks[row["voice"]] = row["id"]
                if turn not in branches:
                    continue
                key = (row["moment"], row["view"], row["voice"])
                group = groups.setdefault(key, {})
                if turn in group:
                    raise ValueError(f"Duplicate phone option {row['id']}")
                group[turn] = row["id"]
        for (moment, view, voice), responses in groups.items():
            template = f"HZoiGameplay_{phase}_{moment}_{view}_{voice}"
            yield (template, [responses[turn] for turn in branches],
                   acks[voice] if phase == "before" else None)


def stage(mod):
    content = Path(mod) / "Content"
    patches = content / "JsonPatch"
    output = content / "StringTableExport"
    output.mkdir(parents=True, exist_ok=True)
    base = json.loads((patches / "InteractionBag_patch.json").read_text(encoding="utf-8-sig"))
    table = {"Struct": "CustomMobileMessage", "BaseVersion": base["BaseVersion"],
             "SaveVersion": base["SaveVersion"], "PatchList": []}
    strings = {}
    # Only DtId and button labels require a row. The opening ID is passed to
    # SendCustomMessagePlainText, and the optional acknowledgment key is bound
    # separately from the original sender's voice by EncounterPhone.lua.
    for template, options, ack in reply_sets():
        prefix = f"mod_CustomMobileMessage_MessageData_{template}_"
        data = {"ListKey": "1"}
        row = {"Id": template, "MessageData": data, "ResponseTimeout": -1,
               "PositiveAnswerDeadlineTime": -1, "bNeedPhoneNumber": True,
               "MobileMessageRewardId": "None_0", "bIsCreateScheduleOnReply": False}
        for name, option in zip(FIELDS, options):
            button = f"mod_CustomMobileMessage_{template}_{name}AnswerButtonStrId"
            key = prefix + name + "AnswerStrId"
            row[name + "AnswerButtonStrId"] = button
            data[name + "AnswerStrId"] = key
            strings[button] = strings[key] = option
        if ack:
            strings[prefix + "PositiveAnswerReplyStrId"] = ack
        table["PatchList"].append({"Enabled": True, "Method": "Append", "Query": "CustomMobileMessage",
                                   "Value": row})
    texts = {"TableId": "ST_CustomMobileMessage_4BD2AC16", "Entries": strings,
             "Texts": {key: dict.fromkeys(LOCALES, text) for key, text in strings.items()}}
    for path, obj in ((patches / "CustomMobileMessage_patch.json", table),
                      (output / "RuntimeText_CustomMobileMessage.json", texts)):
        path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
