"""T-417: merge written voice-line variants and squad conversations into data/gravelight/vo/lines.json.

The owner: "use ElevenLabs to add more variations to every voice over and then randomize it, I'm tired of hearing the
same things, have them have more emotion and have conversations when they are in the same room". The game already
draws a category's lines from a shuffle bag (GLVO._draw); this adds lines to the bags.

    python -I tools/voice/add_variants.py <writer files...> [--banter=<file>] [--dry-run]

Writer file: {"new": {"<CAT>": [lines]} | {"<SPK>": {"<CAT>": [lines]}}, "retag": {"<LINE_ID>": "[tag]"}}
(the speaker comes from the file name out_<SPK>.json when "new" is keyed by category).
Banter file: {"<SPK>_<SPK>[_<SPK>]": [{"exchange": [[spk, line], ...], "zones": [...]?, "rooms": [...]?}]}

New ids continue each speaker/category's numbering (<SPK>_<CAT>_<NN>, BNT_<CAT>_<NN>) and are inserted after the
category's last line. Retags put an emotion tag in front of an existing line's text (the subtitle drops it; the
ElevenLabs bake reads it). Every line is checked: only the tags the bake understands, no (parentheses), no names the
game must not say, a sane length. Prints what it would do; writes lines.json unless --dry-run.
"""
from __future__ import annotations

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LINES = os.path.join(ROOT, "data", "gravelight", "vo", "lines.json")

ALLOWED_TAGS = {
    "shouting", "whispers", "laughs", "chuckles", "sighs", "gasps", "breathing heavily", "crying", "exhausted",
    "pained", "scared", "terrified", "nervous", "angry", "excited", "sarcastic", "quietly", "calmly", "deadpan",
    "cheerfully", "panicked", "frantic", "desperate", "urgent", "grim", "relieved", "triumphant", "bitter", "amused",
    "wry", "fond", "tender", "shaky", "hoarse", "strained", "stern", "firm", "proud", "teasing", "mischievous",
    "determined", "annoyed", "frustrated", "gleeful", "worried", "shaken", "awed", "solemn", "resigned", "defeated",
    "dry", "gruff", "impatient", "horrified", "sheepish", "cocky", "weary", "warm", "cold", "curious", "sad",
    "wistful", "haunted",
}
FORBIDDEN = re.compile(r"\b(gravelight|claude zombies|terms (&|and) conditions|coca|pepsi|hershey|lucky strike|"
                       r"camel cigarettes|ford motor|jeep)\b", re.I)
SPEAKER_ORDER = ["DUT", "PEG", "DEA", "WRN", "JAK"]
NUM_RE = re.compile(r"^(.*)_(\d+)$")


def check_line(text: str, where: str, problems: list[str], glosses: bool = False, splices: bool = False) -> str:
    t = re.sub(r"\s+", " ", str(text)).strip()
    if not t:
        problems.append("%s: empty" % where)
        return t
    for m in re.finditer(r"\[([^\]]*)\]", t):
        if m.group(1).strip().lower() not in ALLOWED_TAGS:
            problems.append("%s: tag [%s] is not one the bake reads" % (where, m.group(1)))
    bad = "*" + ("" if splices else "{}") + ("" if glosses else "()")
    if re.search("[" + re.escape(bad) + "]", t):
        problems.append("%s: (parentheses), *markers* or {braces}" % where)
    if FORBIDDEN.search(t):
        problems.append("%s: says a name the game must not say: %s" % (where, t))
    if not re.search(r"\w", re.sub(r"\[[^\]]*\]", "", t)):
        problems.append("%s: no words besides tags" % where)
    return t


def next_number(lines: dict, prefix: str) -> int:
    hi = 0
    for k in lines:
        if k.startswith(prefix):
            m = NUM_RE.match(k)
            if m and m.group(1) + "_" == prefix:
                hi = max(hi, int(m.group(2)))
    return hi + 1


def insert_after(lines: dict, groups: dict) -> dict:
    """groups: (speaker, category) -> [(id, rec)]; each goes after that category's last line (else at the end)."""
    last: dict = {}
    for k, v in lines.items():
        last[(v.get("speaker"), v.get("category"))] = k
    after: dict = {}
    tail: list = []
    for key, recs in groups.items():
        anchor = last.get(key)
        if anchor:
            after.setdefault(anchor, []).extend(recs)
        else:
            tail.extend(recs)
    out: dict = {}
    for k, v in lines.items():
        out[k] = v
        for nid, rec in after.get(k, []):
            out[nid] = rec
    for nid, rec in tail:
        out[nid] = rec
    return out


def main(argv: list[str]) -> int:
    for st in (sys.stdout, sys.stderr):
        try:
            st.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    dry = "--dry-run" in argv
    banter_files = [a.split("=", 1)[1] for a in argv if a.startswith("--banter=")]
    writer_files = [a for a in argv if not a.startswith("--")]
    with open(LINES, encoding="utf-8") as f:
        lines = json.load(f)
    problems: list[str] = []
    groups: dict = {}
    reserved: dict = {}
    retagged = 0
    added = 0

    def new_id(prefix: str) -> str:
        n = reserved.get(prefix) or next_number(lines, prefix)
        reserved[prefix] = n + 1
        return "%s%02d" % (prefix, n)

    for path in writer_files:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
        m = re.match(r"out_([A-Z]{2,4})\.json$", os.path.basename(path))
        default_spk = m.group(1) if m else ""
        new = d.get("new", {})
        by_spk = new if new and all(isinstance(v, dict) for v in new.values()) else {default_spk: new}
        for spk, cats in by_spk.items():
            if not spk:
                problems.append("%s: no speaker for its 'new' block" % path)
                continue
            for cat, texts in cats.items():
                existing = [v for v in lines.values() if v.get("speaker") == spk and v.get("category") == cat]
                cat_known = bool(existing) or cat == "CMD_FREE"
                if not cat_known:
                    problems.append("%s %s:%s: no such category" % (path, spk, cat))
                    continue
                avg = (sum(len(re.sub(r"\[[^\]]*\]", "", str(v.get("speech") or v["text"]))) for v in existing)
                       / len(existing)) if existing else 30.0
                seen = {re.sub(r"\W+", " ", re.sub(r"\[[^\]]*\]", "", str(v["text"]))).strip().lower() for v in existing}
                # a category whose lines carry an English gloss in (parentheses) (the Bordwart's German) keeps them:
                # the bake does not say them, the subtitle shows them
                glosses = any("(" in str(v["text"]) for v in existing)
                # the Operator's {splice} marks (VO_SCRIPT 1.6): kept for a speaker whose lines use them
                splices = any("{" in str(v["text"]) for v in lines.values() if v.get("speaker") == spk)
                for i, text in enumerate(texts):
                    where = "%s:%s #%d" % (spk, cat, i + 1)
                    t = check_line(text, where, problems, glosses, splices)
                    words = re.sub(r"\W+", " ", re.sub(r"\[[^\]]*\]", "", t)).strip().lower()
                    if words in seen:
                        problems.append("%s: repeats a line it already has: %s" % (where, t))
                        continue
                    seen.add(words)
                    if len(re.sub(r"\[[^\]]*\]", "", t)) > max(60.0, avg * 2.6):
                        problems.append("%s: long for its category (%d chars, the category averages %d): %s"
                                        % (where, len(t), avg, t))
                    nid = new_id("%s_%s_" % (spk, cat))
                    groups.setdefault((spk, cat), []).append((nid, {"speaker": spk, "category": cat, "text": t}))
                    added += 1
        for lid, tag in d.get("retag", {}).items():
            if lid not in lines:
                problems.append("%s: retag of unknown line %s" % (path, lid))
                continue
            tg = str(tag).strip().strip("[]").strip().lower()
            if tg not in ALLOWED_TAGS:
                problems.append("%s: retag [%s] is not one the bake reads" % (lid, tg))
                continue
            rec = lines[lid]
            if re.match(r"\s*\[", str(rec["text"])) or rec.get("exchange"):
                continue
            rec["text"] = "[%s] %s" % (tg, str(rec["text"]).strip())
            retagged += 1

    banter_added = 0
    for path in banter_files:
        with open(path, encoding="utf-8") as f:
            b = json.load(f)
        for cat, items in b.items():
            spks = cat.split("_")
            if any(s not in SPEAKER_ORDER for s in spks) or len(set(spks)) != len(spks) or not 2 <= len(spks) <= 3:
                problems.append("banter %s: not two or three squad speakers" % cat)
                continue
            if spks != sorted(spks, key=SPEAKER_ORDER.index):
                problems.append("banter %s: speakers not in the order %s" % (cat, ", ".join(SPEAKER_ORDER)))
                continue
            for i, it in enumerate(items):
                ex = it.get("exchange", [])
                where = "BNT %s #%d" % (cat, i + 1)
                if len(ex) < 2:
                    problems.append("%s: fewer than two turns" % where)
                    continue
                turns = []
                ok = True
                for j, turn in enumerate(ex):
                    if len(turn) != 2 or turn[0] not in spks:
                        problems.append("%s turn %d: speaker %r is not one of %s" % (where, j + 1, turn[0] if turn else "", cat))
                        ok = False
                        break
                    turns.append([turn[0], check_line(turn[1], "%s turn %d" % (where, j + 1), problems)])
                if not ok:
                    continue
                if {t[0] for t in turns} != set(spks):
                    problems.append("%s: not everyone in %s speaks" % (where, cat))
                rec = {"speaker": "BNT", "category": cat, "text": turns[0][1], "exchange": turns}
                for fld in ("zones", "rooms"):
                    if it.get(fld):
                        rec[fld] = [str(z) for z in it[fld]]
                nid = new_id("BNT_%s_" % cat)
                groups.setdefault(("BNT", cat), []).append((nid, rec))
                banter_added += 1

    out = insert_after(lines, groups)
    print("new lines: %d, retagged: %d, new exchanges: %d, problems: %d" % (added, retagged, banter_added, len(problems)))
    for p in problems:
        print("  ! " + p)
    if not dry:
        with open(LINES, "w", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(out, ensure_ascii=False, indent=2) + "\n")
        print("wrote", os.path.relpath(LINES, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
