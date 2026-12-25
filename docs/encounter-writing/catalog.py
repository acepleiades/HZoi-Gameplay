"""Build and check the proposed writing sheets. No game or network access."""
import argparse
import csv
import json
from collections import Counter
from pathlib import Path

from speech_punctuation import MESSAGE, missing_ending
import speech_pairs

ROOT = Path(__file__).resolve().parent
CHANNELS = {"log": "relationship-log", "live": "speech", "before": "before", "after": "after",
            "mutual": "mutual"}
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
action_voices = index("action-voices")
mutual = {key for key, row in actions.items() if row["contact"] == "mutual"}
sides = ("actor", "target")
live_styles = {"live.ask": "live", "live.reply": "live_reply", "live.remark": "remark"}
characteristic_prefix = "characteristic_"
live_intents = {focus: {k: v for k, v in row.items() if k != "focus" and v}
                for focus, row in index("intents").items()}
# A turn answers one conversational task. No catch-all question or reply.
live_fits = {
    "reaction": ("yes",),
    "feeling": ("sensation",),
    "pace": ("steady",),
    "tease": ("play",),
    "closeness": ("warm",),
}
live_replies = {value for choices in live_fits.values() for value in choices}


def alternatives(voice, turn):
    # The primary intent keeps its original, unsuffixed ID.
    if turn == "live.ask":
        row = action_voices[voice]
        return row["second"], row["third"]
    if turn == "live.reply":
        return tuple(reply for reply in sorted(live_replies)
                     if reply != live_intents[voice]["reply"])
    raise ValueError(f"No alternatives for {turn}")


def check_intents():
    expected = set(voices) | {characteristic_prefix + t for t in characteristics}
    if set(live_intents) != expected:
        raise ValueError("Missing or unknown voice in intents.csv")
    for focus, row in live_intents.items():
        keys = {"open", "reply"}
        if focus in voices:
            keys |= {"sceneOpen", "sceneReply"}
        if set(row) != keys:
            raise ValueError(f"Missing or inapplicable intent for {focus}")
        for key, value in row.items():
            allowed = live_fits if key.lower().endswith("open") else live_replies
            if value not in allowed:
                raise ValueError(f"Unknown intent for {focus} / {key}")
    if set(action_voices) != set(voices) - {"plain"}:
        raise ValueError("Each named nature needs one action profile")
    for voice, profile in action_voices.items():
        asks = {live_intents[voice]["open"], *alternatives(voice, "live.ask")}
        if len(asks) != 3 or not asks <= live_fits.keys() or not profile["delivery"].strip():
            raise ValueError(f"Invalid action openings or delivery for {voice}")
    for pool, ask, reply in (
        (voices, "open", "reply"), (voices, "sceneOpen", "sceneReply"),
        ([characteristic_prefix + t for t in characteristics], "open", "reply"),
    ):
        if ({live_intents[k][ask] for k in pool} != set(live_fits)
                or {live_intents[k][reply] for k in pool} != live_replies):
            raise ValueError("Missing opening or reply coverage")


# Only skip a direction that would reverse the speaker's own role in the
# writing brief. Never test a partner's personality or a gameplay condition.
live_conflicts = {
    "Helper": {"Mean": list(live_styles)},
    "Leader": {"Lazy": ["live.ask"]},
    "Arrogant": {"Lazy": ["live.ask"]},
}
# Writing conventions for speech and messages only. A blank role may be
# played by either sex. No role here affects animation or invitation eligibility.
role_gender = {"penis": "male", "vulva": "female", "vagina": "female"}

# One designated Malicious live turn per addressable role. Each mutual
# activity has two. Every insult has a known addressee, even after a role swap.
insult_turns = {
    ("handjob", "actor"): "live.remark",
    ("fellatio", "actor"): "live.reply",
    ("vulval_rubbing", "actor"): "live.ask",
    ("vaginal_sex", "actor"): "live.remark",
    ("cunnilingus", "actor"): "live.reply",
    ("vaginal_fingering", "actor"): "live.ask",
    ("penile_licking", "actor"): "live.remark",
    ("vulval_licking", "actor"): "live.reply",
    ("anal_sex", "target"): "live.ask",
    ("breast_job", "actor"): "live.remark",
    ("tribadism", "target"): "live.reply",
    ("penis_to_penis_rubbing", "actor"): "live.ask",
    ("tribadism", "actor"): "live.remark",
    ("penis_to_penis_rubbing", "target"): "live.reply",
}
phone_replies = {"before.ack", "before.ack_later", "before.ack_no",
                 "before.yes", "before.later", "before.no",
                 "after.echo", "after.ask", "after.end",
                 "after.ack_echo", "after.ack_ask", "after.ack_end"}
phone_replies.update(turn for turn in turns if turn.startswith("mutual."))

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
                    # Mutual satisfaction can follow any action, including directed contact.
                    for turn in ("mutual.praise", "mutual.tease", "mutual.challenge"):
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
    # Append new speech IDs so earlier sheets, pilots and reviews retain their keys.
    for action in actions:
        for view in sides:
            for voice in action_voices:
                for turn in ("live.ask", "live.reply"):
                    for intent in alternatives(voice, turn):
                        row = slot(turn, action, view, voice=voice)
                        row["id"] += "." + intent
                        yield row
    for turn in turns:
        if ((turn.startswith("before.") and turn != "before.callback")
                or turn.startswith(("after.ack_", "mutual.ack_"))):
            view = "recipient" if turn in ("before.yes", "before.later", "before.no") else "sender"
            for voice in voices:
                yield slot(turn, "free", view, voice=voice)


def inventory():
    check_intents()
    for (key, view), turn in insult_turns.items():
        if key not in actions or view not in sides or turn not in live_styles:
            raise ValueError(f"Invalid Malicious live turn for {key}")
        other = "actor" if view == "target" else "target"
        if actions[key][other + "_role"] not in role_gender:
            raise ValueError(f"Ambiguous addressee for {key} {view}")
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
        if turn != "log":
            for side in ("my", "partner"):
                gender = role_gender.get(request[side + "_role"])
                if gender:
                    request[side + "_gender"] = gender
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
        if trait == "Mean":
            if insult_turns.get((moment, view)) == turn:
                request["style"] += " Include one direct insult as part of the consensual taunt. Keep the assigned turn intact."
                if request["partner_gender"] == "female":
                    request["style"] += " Address the woman with a term such as slut, whore or hoe."
                else:
                    request["style"] += " Aim the insult at a man. Choose unmistakably male wording."
            else:
                request["style"] += " Use a taunt without a direct insult."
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
    if turn in ("live.ask", "live.reply"):
        opening = turn == "live.ask"
        field = "open" if opening else "reply"
        if moment not in actions:
            field = "scene" + field.title()
        intent = live_intents[row["voice"]][field]
        suffix = row["id"].split(".")[5:]
        if suffix:
            voice = row["voice"]
            if (len(suffix) != 1 or moment not in actions or voice not in action_voices
                    or suffix[0] not in alternatives(voice, turn)):
                raise ValueError(f"Invalid live alternative {row['id']}")
            intent = suffix[0]
            # Primary directions can themselves prescribe a different speech act.
            request["style"] = action_voices[voice]["delivery"]
        request["intent"] = intent
        request["fits"] = " ".join(live_fits[intent] if opening else
                                   (k for k, allowed in live_fits.items() if intent in allowed))
    return request


def reviewed_pairs(grouped, text=None, folder=ROOT / "pair-reviews"):
    # A complete review closes a moment to every exchange except explicit yeses.
    # Empty allowed maps intentionally suppress all its exchanges.
    reviewed = {}
    for path in sorted(folder.glob("*.csv")):
        moment = path.stem
        rows = [brief(r) for r in grouped["live"] if r["moment"] == moment]
        if not rows:
            raise ValueError(f"Unknown reviewed moment {moment}")
        if text is not None:
            needed = {r["id"] for r in rows if r["turn"] != "live.remark"}
            if not needed.intersection(text):
                continue
            if not needed.issubset(text):
                raise ValueError(f"Review all openings and replies together for {moment}")
        allowed = reviewed[moment] = {}
        for (a, b), vote in speech_pairs.load(path, rows, text).items():
            if vote == "yes":
                allowed.setdefault(a, {})[b] = True
    return reviewed


def packets(grouped, dest):
    if dest.exists():
        raise FileExistsError("Choose a new folder so previous work stays intact.")
    # One small, self-contained assignment per channel, moment and turn.
    starter = {key: i for i, key in enumerate(index("pilot"))}
    batches = {}
    for channel, rows in grouped.items():
        for row in rows:
            key = channel, row["moment"], row["turn"].split(".")[-1]
            if channel == "live" and row["id"].count(".") == 5:
                key = channel, row["moment"], key[2] + "-extra"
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
    found = {}
    for path in paths:
        count = 0
        for i, row in enumerate(read_csv(path), 2):
            key, text = row.get("id"), row.get("text")
            if (list(row) != ["id", "text"] or key not in available or key in found
                    or not text or not text.strip() or any(c in text for c in "\r\n\x00")):
                raise ValueError(f"{path.name} row {i}: invalid, duplicate or incomplete assignment {key!r}")
            if missing_ending(available[key], text):
                raise ValueError(f"{path.name} row {i} ({key}): {MESSAGE}")
            found[key] = text
            count += 1
            if len(text) > int(turns[available[key]]["target_chars"]):
                print("Review length", key, len(text))
        if not count:
            raise ValueError(f"No answers in {path.name}")
    reviewed_pairs(grouped, found)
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
