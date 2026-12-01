"""UPDATE 25 (T-350, T-358): turn a folder of soak run CSVs into the before/after markdown tables.
Usage: python -I tools/u25_soak_table.py docs/u25/baseline/raw/before [docs/u25/baseline/raw/after]
One folder: per-run table and per-scenario means. Two folders: before / after side by side with the change.
Columns: round reached, game minutes, downs per round (bots + the scripted player), Scrip earned per round (every
player, positive deltas after go-live, starting Scrip not counted), plus the bots' downs and kills."""
import csv, glob, os, re, sys
from collections import defaultdict


def load_run(path):
    d = {"rounds": defaultdict(dict)}
    with open(path, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["section"] == "run":
                d[r["key"]] = r["value"]
            elif r["section"] == "round" and r["key"] in ("downs", "kills") and r["pid"]:
                rr = d["rounds"][int(r["round"])]
                rr[r["key"]] = rr.get(r["key"], 0) + int(float(r["value"]))
    return d


def num(d, k, default=0.0):
    try:
        return float(d.get(k, default))
    except ValueError:
        return default


def by_scenario(folder):
    out = defaultdict(list)
    for p in sorted(glob.glob(os.path.join(folder, "*_s[0-9]*.csv"))):
        d = load_run(p)
        out[d.get("scenario", "?")].append(d)
    return out


def row(d):
    rounds = max(1, int(num(d, "round_reached", 1)))
    all_downs = num(d, "bot_downs") + num(d, "human_downs")
    return {
        "seed": d.get("seed", "?"), "end": d.get("end", "?"), "round": rounds, "min": num(d, "minutes"),
        "downs": all_downs, "downs_pr": all_downs / rounds, "bot_downs": num(d, "bot_downs"), "human_downs": num(d, "human_downs"),
        "scrip": num(d, "team_scrip_earned"), "scrip_pr": num(d, "scrip_per_round"), "p1_scrip_pr": num(d, "p1_scrip_per_round"),
        "kills": num(d, "bot_kills"), "wall": num(d, "wall_s"),
    }


def mean(rows, k):
    return sum(r[k] for r in rows) / max(1, len(rows))


HEAD = "| scenario | seed | ended | round reached | game min | downs (all) | **downs / round** | bot downs | scripted-player downs | team Scrip earned | **Scrip / round** | P1 Scrip / round | bot kills |\n|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"


def fmt_row(sc, r):
    return "| %s | %s | %s | %d | %.1f | %d | %.2f | %d | %d | %d | %.0f | %.0f | %d |" % (
        sc, r["seed"], r["end"], r["round"], r["min"], r["downs"], r["downs_pr"], r["bot_downs"], r["human_downs"],
        r["scrip"], r["scrip_pr"], r["p1_scrip_pr"], r["kills"])


def one(folder):
    sc = by_scenario(folder)
    lines = [HEAD]
    for name in ("bots3", "player3", "kaltenbrunn"):
        rows = [row(d) for d in sc.get(name, [])]
        for r in rows:
            lines.append(fmt_row(name, r))
        if rows:
            m = {k: mean(rows, k) for k in rows[0] if isinstance(rows[0][k], float) or isinstance(rows[0][k], int)}
            m.update({"seed": "mean of %d" % len(rows), "end": ""})
            lines.append("| **%s** | %s | | %.1f | %.1f | %.1f | **%.2f** | %.1f | %.1f | %.0f | **%.0f** | %.0f | %.0f |" % (
                name, m["seed"], m["round"], m["min"], m["downs"], m["downs_pr"], m["bot_downs"], m["human_downs"],
                m["scrip"], m["scrip_pr"], m["p1_scrip_pr"], m["kills"]))
    # per round, averaged over the runs of a scenario
    lines.append("")
    lines.append("Per round, mean over the runs of the scenario (downs: every player; Scrip: team, earned in that round):")
    for name in ("bots3", "player3", "kaltenbrunn"):
        runs = sc.get(name, [])
        if not runs:
            continue
        top = max(int(num(d, "round_reached", 1)) for d in runs)
        lines.append("")
        lines.append("%s (runs reaching the round in brackets)" % name)
        lines.append("| round | " + " | ".join(str(r) for r in range(1, top + 1)) + " |")
        lines.append("|---|" + "---:|" * top)
        dr, sr, nr = [], [], []
        for r in range(1, top + 1):
            dsum, ssum, n = 0, 0, 0
            for d in runs:
                if int(num(d, "round_reached", 1)) < r:
                    continue
                n += 1
                dsum += d["rounds"].get(r, {}).get("downs", 0)
                te = {}
                m_ = re.findall(r"(\d+): (\d+)", d.get("team_earned_by_round", ""))
                for a, b in m_:
                    te[int(a)] = int(b)
                if r in te:
                    ssum += te[r] - te.get(r - 1, 0)
            dr.append("%.2f" % (dsum / n) if n else "-")
            sr.append("%.0f" % (ssum / n) if n else "-")
            nr.append(str(n))
        lines.append("| runs | " + " | ".join(nr) + " |")
        lines.append("| downs | " + " | ".join(dr) + " |")
        lines.append("| team Scrip | " + " | ".join(sr) + " |")
    return "\n".join(lines)


def two(fa, fb):
    a, b = by_scenario(fa), by_scenario(fb)
    lines = ["| scenario | metric | before | after | change |", "|---|---|---:|---:|---:|"]
    for name in ("bots3", "player3", "kaltenbrunn"):
        ra = [row(d) for d in a.get(name, [])]
        rb = [row(d) for d in b.get(name, [])]
        if not ra or not rb:
            continue
        for k, label in (("round", "round reached"), ("downs_pr", "downs / round"), ("scrip_pr", "Scrip / round"), ("min", "game minutes"), ("kills", "bot kills")):
            x, y = mean(ra, k), mean(rb, k)
            lines.append("| %s | %s | %.2f | %.2f | %+.1f %% |" % (name, label, x, y, 100.0 * (y - x) / x if x else 0.0))
    return "\n".join(lines)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        print(one(sys.argv[1]))
    else:
        print(two(sys.argv[1], sys.argv[2]))
