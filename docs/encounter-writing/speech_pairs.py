"""Shared interchange between the dialogue reader, catalog and Lua compiler."""
import csv
import hashlib
import io
import json
from itertools import product
from pathlib import Path

HEAD = ("opening", "reply", "wording", "decision")


def pairs(rows):
    """The same two roles, same pool and matching turn purposes."""
    rows = list(rows)
    for a, b in product((r for r in rows if r["turn"] == "live.ask"),
                        (r for r in rows if r["turn"] == "live.reply")):
        if (a["view"] != b["view"] and a["id"].split(".")[2] == b["id"].split(".")[2]
                and b["intent"] in a["fits"].split() and a["intent"] in b["fits"].split()):
            yield a["id"], b["id"]


def stamp(key, text):
    data = json.dumps([(i, text[i]) for i in key], ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(data.encode("utf-8")).hexdigest()


def load(path, rows, text=None, *, partial=False):
    expected = set(pairs(rows))
    decisions = {}
    with Path(path).open(encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != list(HEAD):
            raise ValueError(f"Wrong pair review header in {path}")
        for row in reader:
            key = row["opening"], row["reply"]
            if key in decisions or key not in expected or None in row or None in row.values():
                raise ValueError(f"Duplicate or incompatible exchange {key}")
            digest, vote = row["wording"], row["decision"]
            if len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
                raise ValueError(f"Missing wording fingerprint for {key}")
            if vote not in ("yes", "no") and not (partial and vote == ""):
                raise ValueError(f"Review required for {key}")
            if text is not None and digest != stamp(key, text):
                if not partial:
                    raise ValueError(f"Recheck edited exchange {key}")
                vote = ""
            decisions[key] = vote
    if set(decisions) != expected or not expected:
        raise ValueError(f"Incomplete review in {path}")
    return decisions


def sheet(rows, text, previous=None):
    votes = load(previous, rows, text, partial=True) if previous else {}
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow(HEAD)
    for key in pairs(rows):
        w.writerow((*key, stamp(key, text), votes.get(key, "")))
    return buf.getvalue()
