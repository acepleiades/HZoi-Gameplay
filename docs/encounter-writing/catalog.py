"""Build and check the proposed writing sheets. No game or network access."""
import argparse
import csv
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CHANNELS = {"log": "relationship-log", "live": "speech", "before": "before", "after": "after"}
FIELDS = "id turn moment view voice moodlet event text".split()


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        yield from csv.DictReader(f)


def index(name):
    result = {}
    for row in read_csv(ROOT / (name + ".csv")):
        key = next(iter(row.values()))
        if not key or key in result or None in row or None in row.values():
            raise ValueError(f"Invalid or duplicate {name} key {key}")
        result[key] = row
    return result


moments, actions, voices, turns, outcomes, events, spotlights = map(
    index, "moments actions voices turns outcomes events spotlights".split()
)
characteristics = index("characteristics")
mutual = {key for key, row in actions.items() if row["contact"] == "mutual"}
sides = ("actor", "target")
live_styles = {"live.ask": "live", "live.reply": "live_reply", "live.remark": "remark"}
characteristic_prefix = "characteristic_"
# Only skip a direction that would reverse the speaker's own role in the
# writing brief. Never test a partner's personality or a gameplay condition.
live_conflicts = {
    "Helper": {"Mean": list(live_styles)},
    "Leader": {"Lazy": ["live.ask"]},
    "Arrogant": {"Lazy": ["live.ask"]},
}
phone_replies = {"before.ack", "before.yes", "before.later", "before.no",
                 "after.echo", "after.ask", "after.end"}

# Preserve the gameplay moodlets. Writing for a partial ending shares one
# action-level entry per perspective, independent of venue or trait.
PARTIAL = {"self_partial": "Satisfied", "other_partial": "OutOfSync", "mismatch": "OutOfOrder"}
shared = {key: PARTIAL[row["trigger"]] for key, row in outcomes.items()
          if row["trigger"] in PARTIAL and key != PARTIAL[row["trigger"]]}
writing_outcomes = {key: row for key, row in outcomes.items() if key not in shared}


def slot(turn, moment, view, *, voice="", moodlet="", event=""):
    if sum(map(bool, (voice, moodlet, event))) != 1:
        raise ValueError("Each assignment needs one editorial focus")
    key = ".".join((turn, moment, view, voice or moodlet or event))
    return dict(zip(FIELDS, (key, turn, moment, view, voice, moodlet, event, "")))


def slots():
    for key, moment in moments.items():
        base = moment["example"] == "action"
        selected = writing_outcomes if base else spotlights[key]["outcomes"].split()
        if not base and any(outcomes[name]["trigger"] in PARTIAL for name in selected):
            raise ValueError(f"Partial endings use action-only writing in {key}")
        for view in sides:
            for voice in voices:
                for turn in ("log", "live.ask", "live.reply", "live.remark", "after.send"):
                    yield slot(turn, key, view, voice=voice)
                if base:
                    for turn in ("before.callback", "after.echo", "after.ask", "after.end"):
                        yield slot(turn, key, view, voice=voice)
            for moodlet in selected:
                trigger = outcomes[moodlet]["trigger"]
                yield slot("log", key, view, moodlet=moodlet)
                if trigger not in ("own_partner", "ordinary_stop", "ordinary_stop_none"):
                    yield slot("after.send", key, view, moodlet=moodlet)
            if base:
                for event in events:
                    yield slot("log", key, view, event=event)
                    if event == "return" or event.startswith("linked_"):
                        yield slot("after.send", key, view, event=event)
    # These are action-only alternatives for speech. Keep nature, memory,
    # outcome and phone namespaces unchanged.
    for action in actions:
        for view in sides:
            for turn in live_styles:
                for trait in characteristics:
                    yield slot(turn, action, view, voice=characteristic_prefix + trait)
    for turn in turns:
        if turn.startswith("before.") and turn != "before.callback":
            view = "recipient" if turn in ("before.yes", "before.later", "before.no") else "sender"
            for voice in voices:
                yield slot(turn, "free", view, voice=voice)


def inventory():
    for key, action in actions.items():
        base = moments.get(key)
        if not base or base["example"] != "action" or base["action"] != key:
            raise ValueError(f"Missing action-only moment for {key}")
        if action["contact"] not in ("directed", "mutual") or not all(
                action[side + "_role"] for side in sides):
            raise ValueError(f"Invalid contact roles for {key}")
        if key in mutual and action["actor_role"] != action["target_role"]:
            raise ValueError(f"Mutual contact needs interchangeable roles for {key}")
    for trigger, key in PARTIAL.items():
        if writing_outcomes[key]["trigger"] != trigger:
            raise ValueError(f"Invalid shared outcome for {trigger}")
    for nature, rules in live_conflicts.items():
        for trait, excluded in rules.items():
            if nature not in voices or trait not in characteristics or not set(excluded) <= live_styles.keys():
                raise ValueError(f"Unknown live writing rule for {nature} / {trait}")
    grouped = {channel: [] for channel in CHANNELS}
    ids = set()
    for row in slots():
        key, turn = row["id"], row["turn"]
        if key in ids or turn not in turns:
            raise ValueError(f"Invalid slot {key}")
        ids.add(key)
        if row["moment"] != "free":
            action = moments[row["moment"]]["action"]
            if action not in actions or row["view"] not in sides:
                raise ValueError(f"Invalid direction {key}")
        grouped[turn.split(".")[0]].append(row)
    return grouped


def check_sheets(grouped, create):
    for channel, rows in grouped.items():
        path = ROOT / (CHANNELS[channel] + ".csv")
        if create and not path.exists():
            with path.open("x", encoding="utf-8", newline="") as f:
                out = csv.DictWriter(f, FIELDS, lineterminator="\n")
                out.writeheader()
                out.writerows(rows)
        if rows != list(read_csv(path)):
            raise ValueError(f"Sheet drift or filled template in {path.name}. Preserve work separately.")
        print(path.name, len(rows), dict(Counter(row["turn"] for row in rows)))
    expected = {row["id"] for rows in grouped.values() for row in rows}
    pilot = index("pilot")
    if len(pilot) > 24 or not set(pilot) <= expected:
        raise ValueError("Pilot must fit one packet and use existing IDs")
    print("Total", len(expected))


def brief(row):
    turn, view, moment = row["turn"], row["view"], row["moment"]
    channel = turn.split(".")[0]
    request = {"id": row["id"], "view": view, **turns[turn]}
    if moment != "free":
        m = moments[moment]
        a = actions[m["action"]]
        request.update(action=m["action"], my_role=a[view + "_role"],
                       partner_role=a[("actor" if view == "target" else "target") + "_role"],
                       venue=m["venue"], detail=m[view + "_detail"])
        if m["action"] in mutual:
            request["assignment"] += (
                " Mutual contact. Either person can have this ID. Keep my perspective"
                " without inferring a pose, who led or which partner moved."
            )
    if row["voice"].startswith(characteristic_prefix):
        trait = row["voice"][len(characteristic_prefix):]
        v = characteristics[trait]
        if turn not in live_styles or moment not in actions:
            raise ValueError(f"Invalid characteristic assignment {row['id']}")
        request.update(source="characteristic", trait=trait, label=v["label"], style=v[live_styles[turn]])
    elif row["voice"]:
        v = voices[row["voice"]]
        style = "phone_reply" if turn in phone_replies else live_styles.get(turn, channel)
        request.update(voice=v["label"], style=v[style])
    elif row["moodlet"]:
        outcome = outcomes[row["moodlet"]]
        request.update(outcome)
        # The winning moodlet proves only its own trait. Do not infer a
        # second trait or restore a discarded partial-outcome distinction.
        source = {"nature": voices, "characteristic": characteristics}.get(outcome["source"])
        if source is not None:
            profile = source[outcome["trait"]]
            if profile["label"] != outcome["label"]:
                raise ValueError(f"Trait label mismatch for {row['moodlet']}")
            request["style"] = profile[channel]
    else:
        request.update(events[row["event"]])
    return request


def packets(grouped, dest):
    if dest.exists():
        raise FileExistsError("Choose a new folder so previous work stays intact.")
    # One small, self-contained assignment per channel, moment and turn.
    starter = {key: i for i, key in enumerate(index("pilot"))}
    batches = {}
    for channel, rows in grouped.items():
        for row in rows:
            key = channel, row["moment"], row["turn"].split(".")[-1]
            if row["id"] in starter:
                key = "starter", "sample", "pilot"
            batches.setdefault(key, []).append(brief(row))
    for (channel, moment, kind), items in batches.items():
        if channel == "starter":
            items.sort(key=lambda x: starter[x["id"]])
        folder = dest if channel == "starter" else dest / CHANNELS[channel] / moment
        folder.mkdir(parents=True, exist_ok=True)
        for i in range(0, len(items), 24):
            path = folder / f"{kind}-{i // 24 + 1:02}.md"
            with path.open("x", encoding="utf8", newline="\n") as f:
                f.write((ROOT / "instructions.md").read_text(encoding="utf8").strip())
                f.write("\n\n## Assignments\n\n```jsonl\n")
                for item in items[i:i+24]:
                    f.write(json.dumps(item, ensure_ascii=False) + "\n")
                f.write("```\n")
    print("Wrote assignment packets to", dest)


def review(grouped, paths):
    available = {row["id"]: row["turn"] for rows in grouped.values() for row in rows}
    found = set()
    for path in paths:
        count = 0
        for i, row in enumerate(read_csv(path), 2):
            key, text = row.get("id"), row.get("text")
            if (list(row) != ["id", "text"] or key not in available or key in found
                    or not text or not text.strip() or any(c in text for c in "\r\n\x00")):
                raise ValueError(f"{path.name} row {i}: invalid, duplicate or incomplete assignment {key!r}")
            found.add(key)
            count += 1
            if len(text) > int(turns[available[key]]["target_chars"]):
                print("Review length", key, len(text))
        if not count:
            raise ValueError(f"No answers in {path.name}")
    print("Valid IDs returned", len(found), "unfilled", len(available) - len(found))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--create-missing", action="store_true", help="Create only missing blank sheets")
    parser.add_argument("--packets", type=Path, help="Create a new folder of small writing assignments")
    parser.add_argument("--review", nargs="+", type=Path, help="Check one or more id,text response CSV files")
    args = parser.parse_args()
    groups = inventory()
    check_sheets(groups, args.create_missing)
    if args.packets:
        packets(groups, args.packets)
    if args.review:
        review(groups, args.review)
