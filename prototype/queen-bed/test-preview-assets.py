# SPDX-License-Identifier: GPL-3.0-only
"""Check the localized release, ID-only test build and baseline without cooking."""

import csv
import json
import re
import unicodedata
from pathlib import Path
import runpy
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest.mock import patch

import preview_assets
import preview_phone_assets

HERE = Path(__file__).resolve().parent
RELEASE = runpy.run_path(str(HERE / "prepare-release.py"))
MOD = RELEASE["MOD"]
CATALOG = HERE.parents[1] / "docs/encounter-writing"
FOLLOWUPS = {"after": ("echo", "ask", "end"), "mutual": ("praise", "tease", "challenge")}
LOCALES = preview_phone_assets.LOCALES


def read_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def check_korean_copy(korean):
    # A skipped group of lines can leave every ID populated but assign the next
    # speaker's question to a reply. Check the dialogue function as well as IDs.
    previous = {}
    window = []
    for key, text in korean.items():
        if key.startswith("live."):
            window = (window + [text])[-4:]
            if len(window) == 4:
                sequence = tuple(window)
                assert sequence not in previous, (previous.get(sequence), key)
                previous[sequence] = key
        if key.startswith("live.reply.") and key.endswith((".steady", ".sensation", ".warm")):
            assert not text.endswith("?"), key
        if key.startswith("after.ask."):
            assert text.endswith("?"), key
        if key.startswith(("after.end.", "after.echo.")):
            assert not text.endswith("?"), key
        if key.startswith("log."):
            assert text.endswith(".") and not re.search("당신|그녀|네가|너의|[?!]", text), key
            event = key.rsplit(".", 1)[-1]
            cue = {"linked_self": "내가 절정", "linked_partner": "상대[가는].*절정",
                   "linked_both": "둘 다 절정", "caught_self": "내 (파트너|연인)",
                   "caught_other": "상대의 (파트너|연인)", "seen_stop": "멈|그만|중단"}.get(event)
            if cue:
                assert re.search(cue, text), key
            # Only a linked event can place the outcome during a particular act.
            assert not re.search(r"(?:하다가?|핥다가|문지르다|삽입했다가|삽입할 때) (?:누군가|내 연인|내 파트너)", text), key


def writing_copy(*sheets):
    result = {}
    for locale in ("en", "ja-JP"):
        result[locale] = {r["id"]: r["text"] for sheet in sheets
                          for r in read_rows(CATALOG / locale / sheet)}
    assert result["en"].keys() == result["ja-JP"].keys()
    korean = {}
    for sheet in sheets:
        source = read_rows(CATALOG / "ko-KR" / sheet)
        for row in source:
            key, text = row["id"], row["text"]
            assert key in result["en"] and key not in korean, key
            assert re.search(r"[가-힣]", text) and unicodedata.normalize("NFC", text) == text, key
            if key.startswith("live."):
                assert text.endswith((".", "?", "!", "…")), key
            korean[key] = text
    assert korean.keys() == result["en"].keys()
    check_korean_copy(korean)
    result["ko"] = korean
    for locale in ("zh-CN", "zh-TW"):
        chinese = {}
        for sheet in sheets:
            path = CATALOG / locale / sheet
            if locale not in preview_assets.COMPLETE_LOCALES and not path.exists():
                continue
            for row in read_rows(path):
                key, text = row["id"], row["text"]
                assert key in result["en"] and key not in chinese, key
                assert re.search(r"[\u4e00-\u9fff]", text) and text != result["en"][key], key
                assert unicodedata.normalize("NFC", text) == text, key
                if key.startswith("log."):
                    assert text.endswith("。") and not re.search(r"[你妳?？!！]", text), key
                if key.startswith("after.ask."):
                    assert text.endswith("？"), key
                chinese[key] = text
        if locale in preview_assets.COMPLETE_LOCALES:
            assert chinese.keys() == result["en"].keys()
        if chinese:
            result[locale] = chinese
    russian = {}
    for sheet in sheets:
        source = read_rows(CATALOG / "ru-RU" / sheet)
        assert source, sheet
        for row in source:
            key, text = row["id"], row["text"]
            assert key in result["en"] and key not in russian, key
            assert re.search(r"[А-Яа-яЁё]", text) and text != result["en"][key], key
            assert unicodedata.normalize("NFC", text) == text, key
            if key.startswith("log."):
                assert text.endswith(".") and not re.search(r"\b(?:ты|теб[ея]|тобой|вы|вас)\b", text, re.I), key
            if key.startswith("after.ask."):
                assert text.endswith("?"), key
            russian[key] = text
    assert russian.keys() == result["en"].keys()
    result["ru-RU"] = russian
    for key, text in result["ja-JP"].items():
        assert re.search(r"[ぁ-んァ-ヶ一-龠]", text), key
        assert text != result["en"][key], key
        assert unicodedata.normalize("NFC", text) == text, key
        if key.startswith("live."):
            assert not text.endswith(("笑", "（笑）")), key
        if key.startswith("log."):
            assert text.endswith("。") and not re.search("あなた|お前|君|そっち|[？！]", text), key
            event = key.rsplit(".", 1)[-1]
            cue = {"linked_self": "私がイった", "linked_partner": "相手がイった",
                   "linked_both": "二人ともイった", "caught_self": "私のパートナー",
                   "caught_other": "相手のパートナー", "seen_stop": "途中でやめた"}.get(event)
            if cue:
                assert cue in text, key
    for locale in LOCALES:
        if locale in result:
            continue
        lines = {}
        for sheet in sheets:
            path = CATALOG / locale / sheet
            if path.exists():
                for row in read_rows(path):
                    key, text = row["id"], row["text"]
                    assert key in result["en"] and key not in lines, key
                    lines[key] = text
        if locale in preview_assets.COMPLETE_LOCALES:
            assert lines.keys() == result["en"].keys(), locale
        if lines:
            result[locale] = lines
    return result


def stage(folder, sdk, switch=None):
    project = folder / "inZOIModKit.uproject"
    project.parent.mkdir()
    project.write_text("{}", encoding="utf-8")
    command = [sys.executable, "-B", str(HERE / "prepare-release.py"), "stage",
               "--project", str(project), "--scenezoi", str(sdk)]
    enabled = switch != "--without-writing"
    if switch is not None:
        command.append(switch)
    subprocess.run(command, check=True)
    files = RELEASE["non_assets"](folder / "Mods" / MOD)
    flag = files["lua/B2/WritingPreviewEnabled.lua"].read_text(encoding="utf-8")
    assert ("enabled = true" in flag) == enabled
    assert ('require("EncounterWriting")' in flag) == enabled
    locale_flag = files["lua/B1/WritingLocaleEnabled.lua"].read_text(encoding="utf-8")
    assert locale_flag.strip().endswith("return true" if switch in (None, "--writing-preview") else "return false")
    # The game's Lua check scans imports before it evaluates conditions.
    imports = set()
    for key, path in files.items():
        if key.startswith("lua/") and key.endswith(".lua"):
            imports.update(re.findall(r"""\brequire\s*\(?\s*["']([^"']+)["']""",
                                      path.read_text(encoding="utf-8")))
    for name in ("EncounterWriting", "EncounterMemory", "EncounterPhone",
                 "MemoryCatalog", "DialogueSelection", "PhoneOpeners", "PostText", "TextAutonomy", "TextPersonality"):
        assert (f"lua/B2/{name}.lua" in files) == enabled, name
        assert (name in imports) == enabled, name
    menu = files["non_ufs/JsonPatch/Text_UI_patch.json"].read_text(encoding="utf-8")
    assert ("HZoiGameplay_TextPreview" in menu) == enabled
    return files


def check_table(files, table, sheet, data, field, original=(), copy=None):
    patch = RELEASE["load"](files[f"non_ufs/JsonPatch/{table}_patch.json"])["PatchList"]
    strings = RELEASE["load"](files[f"non_ufs/StringTableExport/RuntimeText_{table}.json"])
    assert strings["TableId"] == f"ST_{table}_4BD2AC16"
    assert strings["Entries"].keys() == strings["Texts"].keys()
    assert patch[:len(original)] == list(original)
    rows = {step["Value"]["Id"]: step["Value"] for step in patch[len(original):]}
    assignments = read_rows(CATALOG / sheet)
    assert len(rows) == len(patch) - len(original) == len(assignments)
    assert len({step["Value"]["Id"].casefold() for step in patch}) == len(patch)
    if table == "RelationshipRecord":
        assert len(strings["Entries"]) == len(assignments) == 2816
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
        expected = key if copy is None else copy["en"][key]
        assert strings["Entries"][text_id] == expected
        texts = {"en": key} if copy is None else dict.fromkeys(LOCALES, expected)
        if copy is not None:
            texts.update({locale: lines[key] for locale, lines in copy.items() if key in lines})
        assert strings["Texts"][text_id] == texts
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
    for sheet in ("speech", "relationship-log", "before", *FOLLOWUPS):
        for row in read_rows(CATALOG / f"{sheet}.csv"):
            assert not row["text"]
            if row["moment"] in actions:
                pool = slots[row["moment"], row["view"]]
                prefix = f"{row['turn']}.{row['moment']}.{row['view']}."
                assert row["id"].startswith(prefix)
                key = (row["turn"], row["id"][len(prefix):])
                assert key not in pool
                pool.add(key)
    reference = slots["handjob", "actor"]
    assert len(reference) == 313 + 18 * (2 + 4) + 19 * 3
    for side, assignments in slots.items():
        assert assignments == reference, side


def check_english_perspectives():
    """Catch high-confidence role reversals in English, independent of speaker order."""
    actions = {r["action"]: r for r in read_rows(CATALOG / "actions.csv")}
    moments = {r["moment"]: r["action"] for r in read_rows(CATALOG / "moments.csv")}
    # Only check direct possessives. A description such as "your favorite"
    # can refer to the speaker. Either participant can have a mutual role.
    anatomy = re.compile(r"\b(my|their|your) (cock|dick|penis|pussy|vulva|vagina|clit)\b")
    # Keep these specific to the action. "I pushed in" is valid for the
    # giver and "inside you" can also describe fingers in another context.
    reversed_phrases = {
        ("handjob", "actor"): r"your handjob technique|you gave me a handjob",
        ("handjob", "target"): r"my handjob technique|i gave you a handjob",
        ("vulval_rubbing", "target"): r"i came while you were fucking me|you came while fucking me",
        ("vaginal_fingering", "target"): r"while you licked me|while i rode you|my mouth on you",
    }
    for action in ("vaginal_sex", "anal_sex"):
        reversed_phrases[action, "target"] = (
            r"i (?:first )?(?:pushed|slid|went) in|(?:pussy|ass) (?:tight )?around me|"
            r"buried in you|stay inside you|(?:take|taking|took) (?:you|them) from behind"
        )
        reversed_phrases[action, "actor"] = r"you (?:first )?(?:pushed|slid|went) in|buried in me|stay inside me"

    # Scene-specific poses. Other scenes may legitimately use both hands.
    wrong_pose = {
        ("standing_rear", "actor"): (
            r"(?:both |my )hands (?:at|on|around) (?:their|your) waist|"
            r"(?:their|your) waist (?:fits )?in my hands"
        ),
        ("bed_handjob", "actor"): r"(?:your|their) leg (?:was |hooked )?over mine",
        ("bed_handjob", "target"): r"my leg (?:was |hooked )?over (?:yours|theirs)",
    }
    for sheet in ("speech", "relationship-log", "before", *FOLLOWUPS):
        english = {r["id"]: r["text"] for r in read_rows(CATALOG / "en" / f"{sheet}.csv")}
        for row in read_rows(CATALOG / f"{sheet}.csv"):
            key, view = row["id"], row["view"]
            text = english[key].lower().replace("’", "'")
            action = moments.get(row["moment"])
            roles = actions.get(action, {})
            for owner, word in anatomy.findall(text):
                side = view if owner == "my" else ("target" if view == "actor" else "actor")
                expected = ("penis",) if word in ("cock", "dick", "penis") else ("vulva", "vagina")
                assert roles.get(side + "_role") in expected, (key, owner, word)
            if action in ("tribadism", "penis_to_penis_rubbing"):
                # Neither side of a mutual contact establishes a top or a leader.
                assert not re.search(r"climb on you again|weight of you pressing down|"
                                     r"you kept up with my hips|i did most of the work with my hips", text), key
            pose = wrong_pose.get((row["moment"], view))
            if pose:
                assert not re.search(r"\b(?:" + pose + r")\b", text), (key, text)
            pattern = reversed_phrases.get((action, view))
            if pattern:
                assert not re.search(r"\b(?:" + pattern + r")\b", text), (key, text)


def check_bad_copy(folder, sheet):
    load = runpy.run_path(str(HERE / "preview_assets.py"))["writing_text"]
    path = folder / sheet
    first, *rest = read_rows(CATALOG / "en" / sheet)
    invalid = [[first, first], [dict(first, id="after.send.unknown")],
               [dict(first, text="")], [dict(first, text=first["id"])],
               [dict(first, text="Two\nlines")]]
    def write_test_rows(rows):
        with path.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.DictWriter(stream, ["id", "text"])
            writer.writeheader()
            writer.writerows(rows)

    write_test_rows([first])
    assert load(sheet, folder, partial=True) == {first["id"]: first["text"]}
    for rows in [[], *invalid]:
        write_test_rows(rows + rest)
        try:
            load(sheet, folder)
        except ValueError:
            pass
        else:
            raise AssertionError("Malformed or incomplete writing copy was accepted")

    for rows in invalid:
        write_test_rows(rows)
        try:
            load(sheet, folder, partial=True)
        except ValueError:
            pass
        else:
            raise AssertionError("Malformed partial writing copy was accepted")


def check_locale_staging(folder):
    # Stage one real reply set and its openers with independently identifiable text.
    # Exercise both a patchwork of available translations and 15 complete overlays.
    catalog = folder / "catalog"
    catalog.mkdir()
    rows = [r for r in read_rows(CATALOG / "before.csv")
            if r["voice"] == "plain" and r["moment"] == "free"]
    for phase in ("before", "after", "mutual"):
        with (catalog / f"{phase}.csv").open("w", encoding="utf-8", newline="") as f:
            writer = csv.DictWriter(f, rows[0].keys())
            writer.writeheader()
            if phase == "before":
                writer.writerows(rows)
    (catalog / "voices.csv").write_text("voice\n", encoding="utf-8")
    mod = folder / "staged"
    patches = mod / "Content/JsonPatch"
    patches.mkdir(parents=True)
    (patches / "InteractionBag_patch.json").write_text(
        '{"BaseVersion":"test","SaveVersion":"test"}', encoding="utf-8")
    (mod / "lua/B2").mkdir(parents=True)
    required = {"en", "ja-JP", "ko", "zh-CN", "zh-TW", "ru-RU"}
    assert required <= preview_assets.COMPLETE_LOCALES
    with patch.object(preview_assets, "CATALOG", catalog), patch.object(preview_phone_assets, "CATALOG", catalog), \
            patch.object(preview_assets, "COMPLETE_LOCALES", required):
        for full in (False, True):
            by_key = {r["id"]: {} for r in rows}
            openers = {}
            for locale in LOCALES:
                translated = rows
                if not full and locale not in required:
                    turns = {"fr-FR": {"before.hint", "before.yes", "before.ack"},
                             "de-DE": {"before.close", "before.later"}}.get(locale, set())
                    translated = [r for r in rows if r["turn"] in turns]
                if not translated:
                    continue
                directory = catalog / ("ko-KR" if locale == "ko" else locale)
                directory.mkdir(exist_ok=True)
                culture = "ko-kr" if locale == "ko" else locale.lower()
                with (directory / "before.csv").open("w", encoding="utf-8", newline="") as f:
                    writer = csv.writer(f)
                    writer.writerow(("id", "text"))
                    for row in translated:
                        key = row["id"]
                        text = f"{locale} {key}"
                        writer.writerow((key, text))
                        by_key[key][locale] = text
                        if row["view"] == "sender" and not row["turn"].startswith("before.ack"):
                            openers.setdefault(culture, {})[key] = text
            lines = preview_assets.localized_text("before.csv")
            assert lines == by_key
            preview_phone_assets.stage(mod, lines)
            module = (mod / "lua/B2/PhoneOpeners.lua").read_text(encoding="utf-8")
            lua = runpy.run_path(str(HERE / "prepare-localization.py"))["lua"]
            assert module.split("\nreturn ", 1)[1] == lua(openers) + "\n"
            output = RELEASE["load"](mod / "Content/StringTableExport/RuntimeText_CustomMobileMessage.json")
            for token, english in output["Entries"].items():
                if "_alternate_" in token:
                    continue
                key = english.removeprefix("en ")
                assert output["Texts"][token] == dict.fromkeys(LOCALES, english) | by_key[key]


def check_phone(files, copy=None):
    def check_string(token, key):
        expected = key if copy is None else copy["en"][key]
        assert strings["Entries"][token] == expected
        texts = dict.fromkeys(LOCALES, expected)
        if copy is not None:
            texts.update({locale: lines[key] for locale, lines in copy.items() if key in lines})
        assert strings["Texts"][token] == texts

    # Both types of openers use plain text. The phone resolves replies by key.
    acknowledgments = {"Positive": "ack", "Normal": "ack_later", "Negative": "ack_no"}
    approaches = {row["id"] for row in read_rows(CATALOG / "before.csv")
                  if row["view"] != "recipient" and not row["turn"].startswith("before.ack")}
    followups = {row["id"] for row in read_rows(CATALOG / "after.csv") if row["turn"] == "after.send"}
    assert len(approaches) == 608 and len(followups) == 2536
    openers = approaches | followups
    module = files["lua/B2/PhoneOpeners.lua"].read_text(encoding="utf-8")
    if copy is not None:
        lua = runpy.run_path(str(HERE / "prepare-localization.py"))["lua"]
        expected = {}
        for locale in LOCALES:
            lines = copy.get(locale, {})
            assert all(key != text for key, text in lines.items())
            if locale in preview_assets.COMPLETE_LOCALES:
                assert len(lines) == 722 + 4189 + 1653
            culture = "ko-kr" if locale == "ko" else locale.lower()
            translated = {key: lines[key] for key in copy["en"] if key in openers and key in lines}
            if translated:
                expected[culture] = translated
        assert module.split("\nreturn ", 1)[1] == lua(expected) + "\n"
    else:
        assert module.endswith("return {}\n")

    # Each native reply set must keep one action, one viewpoint and one voice.
    table = RELEASE["load"](files["non_ufs/JsonPatch/CustomMobileMessage_patch.json"])
    strings = RELEASE["load"](files["non_ufs/StringTableExport/RuntimeText_CustomMobileMessage.json"])
    rows = {p["Value"]["Id"]: p["Value"] for p in table["PatchList"]}
    assert len(rows) == len(table["PatchList"]) == 19 + 2 * 532
    expected = set()
    for phase, branches in {"before": ("yes", "later", "no"), **FOLLOWUPS}.items():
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
                    check_string(text_id, option)
                ack = f"mod_CustomMobileMessage_MessageData_{template}_{slot}AnswerReplyStrId"
                if phase == "before":
                    check_string(ack, f"before.{acknowledgments[slot]}.free.sender.{r['voice']}")
                else:
                    assert ack not in strings["Entries"]
    assert expected == rows.keys()
    # Shared sender keys must be present even for event or moodlet openers.
    voices = read_rows(CATALOG / "voices.csv")
    assert len(voices) == 19
    for voice in voices:
        sender = voice["voice"]
        for phase, branches in FOLLOWUPS.items():
            template = f"HZoiGameplay_{phase}_free_sender_{sender}"
            for slot, branch in zip(("Positive", "Normal", "Negative"), branches):
                token = f"mod_CustomMobileMessage_MessageData_{template}_{slot}AnswerReplyStrId"
                check_string(token, f"{phase}.ack_{branch}.free.sender.{sender}")
    alternate = {(r["family"], r["variant"], r["branch"]): r
                 for r in read_rows(HERE / "phone-closings.csv")}
    assert len(alternate) == 12 and len(LOCALES) == 15
    for phase, branches in FOLLOWUPS.items():
        for variant in ("bold", "soft"):
            for slot, branch in zip(("Positive", "Normal", "Negative"), branches):
                token = f"mod_CustomMobileMessage_MessageData_HZoiGameplay_{phase}_alternate_{variant}_{slot}AnswerReplyStrId"
                key = f"{phase}.ack_{branch}.alternate.{variant}"
                values = strings["Texts"][token]
                assert values["en"] == strings["Entries"][token] and all(values.values())
                assert (values["en"] == key) == (copy is None)
                row = alternate[phase, variant, branch]
                if copy:
                    assert values == {locale: row[locale] for locale in LOCALES}
                    for locale, text in values.items():
                        assert (text == values["en"]) == (locale == "en"), (key, locale)
                        if variant == "bold":
                            assert text != alternate[phase, "soft", branch][locale], (key, locale)
                else:
                    assert values == dict.fromkeys(LOCALES, key)
    assert len(strings["Entries"]) == len(rows) * 6 + len(voices) * 9 + 12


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
    invitation = lookup("InteractionBag", "Id", "HZoiGameplay_FindVenue")
    assert invitation["InteractionBagTags"] and "Not_FromRemoteCity_SelfTarget" in invitation["InteractionEnableConditionIds"]
    assert command["InteractionVisibleConditionIds"] == command["InteractionEnableConditionIds"] == [
        "HZoiGameplay_CanFindVenue"]
    assert not command.get("EnqueueConditionIds") and not command.get("InteractionBagTags")
    assert command["PostureGroupId"] == "AllGroup" and command["bGhostAvailable"]
    assert command["AgingConditionFlags"] == 511 and not command["bAddSameInteractionToGroupMember"]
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
    assert entry["menu"] == "talk" and entry["label"] == "Send a Flirty Text" and not entry.get("mood_locks")
    strings = RELEASE["load"](files["non_ufs/StringTableExport/RuntimeText_InteractionBag.json"])
    assert strings["TableId"] == "ST_InteractionBag_4BD2AC16"
    token = command["DisplayInfo"]["DisplayTextId"]
    assert token == command["DisplayInfo"]["OverrideQueueTextId"]
    assert strings["Entries"][token] == entry["label"]
    assert strings["Entries"][invitation["DisplayInfo"]["DisplayTextId"]] == "Invite to Have Sex"
    catalogs = runpy.run_path(str(HERE / "prepare-localization.py"))["load_catalogs"]()
    assert entry["translations"].keys() == {lang.lower() for lang in catalogs}
    for lang, catalog in catalogs.items():
        translation = entry["translations"][lang.lower()]
        assert translation == catalog["messages"][entry["label"]]
        assert (translation == entry["label"]) == (lang == "en-US")
        native = {"en-US": "en", "ko-KR": "ko"}.get(lang, lang)
        for key, title in strings["Entries"].items():
            assert strings["Texts"][key][native] == catalog["messages"][title]


def test():
    check_writing_sets()
    check_english_perspectives()
    with TemporaryDirectory(prefix="hzg-preview-test-") as tmp:
        base = Path(tmp)
        check_bad_copy(base, "before.csv")
        check_bad_copy(base, "after.csv")
        check_bad_copy(base, "mutual.csv")
        check_bad_copy(base, "relationship-log.csv")
        check_bad_copy(base, "speech.csv")
        check_locale_staging(base)
        # The stage step copies the SDK. This fixture never runs any Lua.
        sdk = base / "sdk-fixture"
        module = sdk / "sdk/lua/SceneZOIAddon"
        module.mkdir(parents=True)
        (module / "Json.lua").touch()
        (sdk / "LICENSE").touch()
        normal = stage(base / "baseline", sdk, "--without-writing")
        preview = stage(base / "preview", sdk, "--id-preview")
        written = stage(base / "release", sdk)
        alias = stage(base / "alias", sdk, "--writing-preview")
        assert written.keys() == alias.keys()
        assert all(written[key].read_bytes() == alias[key].read_bytes() for key in written)
        runpy.run_path(str(HERE / "test-preview-reactions.py"))["check_reactions"](normal, preview, written)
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
        check_menu(written)
        check_phone(written, writing_copy("before.csv", "after.csv", "mutual.csv"))
        live = writing_copy("speech.csv")
        for locale, lines in live.items():
            assert all(text and text not in lines for text in lines.values())
            if locale in preview_assets.COMPLETE_LOCALES:
                assert len(lines) == 8526
        check_table(written, "SpeechBubble", "speech.csv", "SpeechBubbleData", "MessageTextId",
                    original, copy=live)
        logs = writing_copy("relationship-log.csv")
        check_table(written, "RelationshipRecord", "relationship-log.csv", "DataList", "DescTextId", copy=logs)
        # Only display text and its locale switch may differ. Native row IDs, menu declarations,
        # history and Lua dispatch rules must be identical.
        assert written.keys() == preview.keys()
        changed = {name for name in written if written[name].read_bytes() != preview[name].read_bytes()}
        assert changed == {"lua/B1/WritingLocaleEnabled.lua", "lua/B2/PhoneOpeners.lua",
                           "non_ufs/StringTableExport/RuntimeText_SpeechBubble.json",
                           "non_ufs/StringTableExport/RuntimeText_CustomMobileMessage.json",
                           "non_ufs/StringTableExport/RuntimeText_RelationshipRecord.json"}


if __name__ == "__main__":
    test()
    print("Default localized release, compatibility alias, ID-only routing and baseline isolation passed.")
    print("Complete and partial catalogs passed with per-ID English fallback across all writing channels.")
    print("15 locales passed for the phone menu, queue label, alternate closings and six private reactions.")
