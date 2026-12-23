"""Add a player-only text command to the isolated ID preview build."""
import copy
import json

BAG = "HZoiGameplay_TextPreview"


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
        row["InteractionSequence"][0]["InteractionInfos"][0]["InteractionId"] = BAG
        row["DisplayInfo"]["bHideUI"] = False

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
    base = next(r for r in entries if r["id"] == "HZoiGameplay_FindVenue")
    label = "Text (HZoi ID preview)"
    entries.append({"id": BAG, "menu": "talk", "label": label,
                    "translations": {lang: label for lang in base["translations"]}})
    row["Text"] = json.dumps(declaration, ensure_ascii=False, separators=(",", ":"))
    save(path, data)
