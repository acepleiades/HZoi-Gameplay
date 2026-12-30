# SPDX-License-Identifier: GPL-3.0-only
"""Stage plain-text openers and native phone choices from the same preview copy."""

import csv
import json
from pathlib import Path
import runpy

CATALOG = Path(__file__).resolve().parents[2] / "docs/encounter-writing"
LOCALES = "en ko de-DE es-ES fr-FR it-IT ja-JP nl-NL pl-PL pt-BR pt-PT ru-RU tr-TR zh-CN zh-TW".split()
FIELDS = ("Positive", "Normal", "Negative")
BRANCHES = {"before": ("yes", "later", "no"), "after": ("echo", "ask", "end"),
            "mutual": ("praise", "tease", "challenge")}
ACKS = ("ack", "ack_later", "ack_no")


def reply_sets():
    for phase, branches in BRANCHES.items():
        groups = {}
        acks = {}
        with (CATALOG / f"{phase}.csv").open(encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                turn = row["turn"].split(".")[1]
                if turn in ACKS:
                    acks[row["voice"], turn] = row["id"]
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
                   [acks[voice, turn] for turn in ACKS] if phase == "before" else None)


def after_closings():
    # Each action and viewpoint shares the sender's three final lines.
    # Derive the IDs from the voice catalog so a missing voice cannot be staged.
    with (CATALOG / "voices.csv").open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            voice = row["voice"]
            for phase in ("after", "mutual"):
                yield (f"HZoiGameplay_{phase}_free_sender_{voice}",
                       [f"{phase}.ack_{turn}.free.sender.{voice}" for turn in BRANCHES[phase]])


def stage(mod, lines=None):
    # Openers use the plain-text API. Choices and replies use native string IDs.
    writing_preview = lines is not None
    openers = dict(lines or {})
    content = Path(mod) / "Content"
    patches = content / "JsonPatch"
    output = content / "StringTableExport"
    output.mkdir(parents=True, exist_ok=True)
    base = json.loads((patches / "InteractionBag_patch.json").read_text(encoding="utf-8-sig"))
    table = {"Struct": "CustomMobileMessage", "BaseVersion": base["BaseVersion"],
             "SaveVersion": base["SaveVersion"], "PatchList": []}
    strings = {}
    translated = {}

    def bind(assignment, *tokens):
        variants = openers.pop(assignment) if writing_preview else {"en": assignment}
        texts = dict.fromkeys(LOCALES, variants["en"]) | variants
        for token in tokens:
            strings[token] = texts["en"]
            translated[token] = texts

    def add_closings(template, acknowledgments):
        for name, ack in zip(FIELDS, acknowledgments):
            key = f"mod_CustomMobileMessage_MessageData_{template}_{name}AnswerReplyStrId"
            bind(ack, key)

    # Only DtId and button labels require a row. Each acknowledgment key is bound
    # separately from the original sender's voice by EncounterPhone.lua.
    for template, options, acknowledgments in reply_sets():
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
            bind(option, button, key)
        if acknowledgments:
            add_closings(template, acknowledgments)
        table["PatchList"].append({"Enabled": True, "Method": "Append", "Query": "CustomMobileMessage",
                                   "Value": row})
    for template, acknowledgments in after_closings():
        add_closings(template, acknowledgments)
    # Keep the original voice keys intact for old threads. Repeat conversations
    # can use a more direct or a more guarded closing in the same branch.
    alternatives = set()
    with (Path(__file__).with_name("phone-closings.csv")).open(encoding="utf-8-sig", newline="") as f:
        rows = csv.DictReader(f, strict=True)
        fields = {"family", "variant", "branch", *LOCALES}
        if set(rows.fieldnames or []) != fields or len(rows.fieldnames) != len(fields):
            raise ValueError("Expected one phone closing column per game language")
        for row in rows:
            family, variant, branch = row["family"], row["variant"], row["branch"]
            if family not in ("after", "mutual") or variant not in ("bold", "soft"):
                raise ValueError(row)
            slot = FIELDS[BRANCHES[family].index(branch)]
            token = f"mod_CustomMobileMessage_MessageData_HZoiGameplay_{family}_alternate_{variant}_{slot}AnswerReplyStrId"
            if token in strings or None in row:
                raise ValueError(f"Invalid or duplicate phone closing: {token}")
            for locale in LOCALES:
                text = row[locale]
                if not text or text != text.strip() or not text.isprintable():
                    raise ValueError(f"Invalid {locale} closing: {family}/{branch}/{variant}")
            alternatives.add(token)
            if writing_preview:
                strings[token] = row["en"]
                translated[token] = {locale: row[locale] for locale in LOCALES}
            else:
                strings[token] = f"{family}.ack_{branch}.alternate.{variant}"
                translated[token] = dict.fromkeys(LOCALES, strings[token])
    if len(alternatives) != 12:
        raise ValueError("Missing follow-up closings")
    if writing_preview:
        # The remaining lines are approaches, callbacks and follow-up messages.
        # The Lua path uses catalog IDs internally.
        lua = runpy.run_path(str(Path(__file__).with_name("prepare-localization.py")))["lua"]
        by_locale = {}
        for locale in LOCALES:
            localized = {key: texts[locale] for key, texts in openers.items() if locale in texts}
            if localized:
                culture = "ko-kr" if locale == "ko" else locale.lower()
                by_locale[culture] = localized
        (Path(mod) / "lua/B2/PhoneOpeners.lua").write_text(
            "-- Generated from the encounter-writing opener catalogs.\nreturn "
            + lua(by_locale) + "\n",
            encoding="utf-8", newline="\n")
        print(f"Staged {len(openers)} localized openers and {len(lines) - len(openers)} native reply texts.")
    texts = {"TableId": "ST_CustomMobileMessage_4BD2AC16", "Entries": strings,
             "Texts": translated}
    for path, obj in ((patches / "CustomMobileMessage_patch.json", table),
                      (output / "RuntimeText_CustomMobileMessage.json", texts)):
        path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
