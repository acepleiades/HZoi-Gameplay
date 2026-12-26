# SPDX-License-Identifier: GPL-3.0-only
"""Add the player-only text command to the staged writing and ID builds."""
import copy
import json
from pathlib import Path
import runpy

BAG = "HZoiGameplay_TextPreview"
QUEUE_TEXT = f"mod_InteractionBag_DisplayInfo_{BAG}_OverrideQueueTextId"


def stage_menu(mod):
    patches = mod / "Content" / "JsonPatch"

    def load(name):
        path = patches / (name + "_patch.json")
        return path, json.loads(path.read_text(encoding="utf-8-sig"))

    def save(path, obj):
        path.write_bytes((json.dumps(obj, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))

    def clone(table, source, field, update):
        path, data = load(table)
        rows = data["PatchList"]
        if any(row["Value"].get(field) == BAG for row in rows):
            raise ValueError(f"Duplicate {table} text preview")
        row = copy.deepcopy(next(r for r in rows if r["Value"].get(field) == source))
        value = row["Value"]
        value[field] = BAG
        update(value)
        rows.append(row)
        save(path, data)

    def short_delay(row):
        # Use a short self-only delay that finishes by itself even if Lua is missing.
        row["actions"][0]["f1"] = 0.1

    def interaction(row):
        row["ActionIdList"] = [BAG]

    def visible(row):
        # CanFindVenue is the shared IsLovable + directional score condition.
        # A text needs no conversation posture, invitation mood or local city.
        row["PostureGroupId"] = "AllGroup"
        row["bGhostAvailable"] = True
        row["bAddSameInteractionToGroupMember"] = False
        row["InteractionBagTags"] = []
        row["InteractionVisibleConditionIds"] = ["HZoiGameplay_CanFindVenue"]
        row["InteractionEnableConditionIds"] = ["HZoiGameplay_CanFindVenue"]
        row["InteractionSequence"][0]["InteractionInfos"][0]["InteractionId"] = BAG
        row["DisplayInfo"].update(bHideUI=False, DisplayTextId=QUEUE_TEXT, OverrideQueueTextId=QUEUE_TEXT)

    clone("Action_Interaction", "HZoiGameplay_WaitForClock", "id", short_delay)
    clone("Interaction", "HZoiGameplay_SelectVenue", "ID", interaction)
    clone("InteractionBag", "HZoiGameplay_FindVenue", "Id", visible)
    path, data = load("TalkSelection")
    romance = next(r for r in data["PatchList"] if r["Query"] == "TalkSelection[Id=Romance].InteractionBagList")
    # The packaged patch reader only appends the first item of each step.
    # Keep the invitation and the text command in independent steps.
    data["PatchList"].append({**romance, "Value": [BAG]})
    save(path, data)

    path, data = load("Text_UI")
    row = next(r["Value"] for r in data["PatchList"]
               if r["Value"]["Id"] == "SceneZOI_Declaration_hzoi-gameplay__interaction_menu__invitations")
    declaration = json.loads(row["Text"])
    entries = declaration["data"]["entries"]
    localization = runpy.run_path(str(Path(__file__).with_name("prepare-localization.py")))
    catalogs = localization["load_catalogs"]()
    label = localization["PHONE_LABEL"]
    entries.append({"id": BAG, "menu": "talk", "label": label,
                    "translations": {lang.lower(): c["messages"][label] for lang, c in catalogs.items()}})
    row["Text"] = json.dumps(declaration, ensure_ascii=False, separators=(",", ":"))
    save(path, data)

    # The native task queue reads the InteractionBag table, independently of
    # the SceneZOI menu. Preserve the existing invitation in the runtime table.
    titles = localization["read_csv"]("interaction-text.csv")
    titles[QUEUE_TEXT] = label
    native = {"en-US": "en", "ko-KR": "ko"}
    strings = mod / "Content" / "StringTableExport"
    strings.mkdir(exist_ok=True)
    save(strings / "RuntimeText_InteractionBag.json", {
        "TableId": "ST_InteractionBag_4BD2AC16",
        "Entries": titles,
        "Texts": {key: {native.get(lang, lang): c["messages"][title] for lang, c in catalogs.items()}
                  for key, title in titles.items()},
    })
