"""Run the complete configured GUT set in balanced headless workers, one file per assignment."""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import re
import os
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
ANSI = re.compile(r"\x1b\[[0-9;]*m")
GODOT = os.environ.get("GODOT", "tools/dl_godot/Godot_v4.7.2-stable_win64.exe")


def cases():
    config = json.loads(Path(".gutconfig.json").read_text("utf8"))
    pattern = config["prefix"] + "*" + config["suffix"]
    if config["include_subdirs"]:
        pattern = "**/" + pattern
    return sorted({"res://"+path.as_posix() for d in config["dirs"]
                   for path in Path(d.removeprefix("res://")).glob(pattern)})


def run(tag, count, reuse):
    directory = ROOT / ".smoke_logs" / tag
    directory.mkdir(parents=True, exist_ok=True)
    history = directory.parent / "test_seconds.json"
    weights = json.loads(history.read_text("utf8")) if history.exists() else {}
    files = cases()
    jobs = [[] for _ in range(count)]
    loads = [0.] * count
    estimates = {f: weights.get(f, 12 if "jet" in f or "u27" in f else 1) for f in files}
    # Reuse a previous distribution to keep suite order stable across phases.
    assigned = set()
    if reuse:
        for idx in range(count):
            old = (directory.parent / reuse / f"gut{idx}.log").read_text("utf8",errors="replace")
            for name in re.findall(r"^res://[^\r\n]+?\.gd\s*$",ANSI.sub("",old),re.M):
                path = name.strip()
                if path in estimates and path not in assigned:
                    jobs[idx].append(path)
                    loads[idx] += estimates[path]
                    assigned.add(path)
    for path in sorted(files, key=estimates.get, reverse=True):
        if path in assigned:
            continue
        idx = loads.index(min(loads))
        jobs[idx].append(path)
        loads[idx] += estimates[path]
    print(f"{len(files)} scripts across {count} processes",flush=True)
    children = []
    logs = []
    moments = defaultdict(dict)
    try:
        start = time.monotonic()
        for i, group in enumerate(jobs):
            log = directory / f"gut{i}.log"
            cmd = [GODOT, "--headless", "--audio-driver", "Dummy", "--path", ".",
                   "-s","addons/gut/gut_cmdln.gd","-gconfig=","-gtest="+",".join(sorted(group)),"-gexit"]
            with log.open("wb") as stream:
                children.append(subprocess.Popen(cmd,stdout=stream,stderr=subprocess.STDOUT,
                    creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0)))
            logs.append(log)
        while any(proc.poll() is None for proc in children):
            for i,log in enumerate(logs):
                now = time.monotonic()
                for path in re.findall(r"^res://[^\r\n]+?\.gd\s*$",ANSI.sub("",log.read_text("utf8",errors="replace")),re.M):
                    moments[i].setdefault(path.strip(),now)
            time.sleep(1)
        passed = tests = 0
        success = True
        seen = set()
        for i,proc in enumerate(children):
            raw = ANSI.sub("",logs[i].read_text("utf8",errors="replace"))
            found = re.findall(r"^res://[^\r\n]+?\.gd\s*$",raw,re.M)
            seen.update(line.strip() for line in found)
            totals = re.search(r"^Tests\s+(\d+)", raw, re.M)
            passes = re.search(r"^Passing Tests\s+(\d+)", raw,re.M)
            if totals and passes:
                tests += int(totals[1])
                passed += int(passes[1])
            if proc.returncode or "All tests passed!" not in raw or "SCRIPT ERROR:" in raw:
                success = False
                print("Review",logs[i],proc.returncode,flush=True)
            starts = list(moments[i].items())
            for (name,t),(_,u) in zip(starts,starts[1:]):
                weights[name] = max(.25,u-t)
        history.write_text(json.dumps(weights,indent=1),"utf8")
        missing = set(files)-seen
        if missing:
            print("Not listed by GUT:",sorted(missing))
        print(f"{passed}/{tests} passing, {len(set(files)&seen)}/{len(files)} scripts reported in {time.monotonic()-start:.1f}s")
        return int(not success or tests != passed or tests == 0 or bool(missing))
    finally:
        for proc in children:
            if proc.poll() is None:
                proc.terminate()
                proc.wait()


if __name__ == "__main__":
    os.chdir(ROOT)
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("tag")
    p.add_argument("--workers",type=int,default=4)
    p.add_argument("--reuse",help="Reuse worker assignments in an earlier log directory")
    args=p.parse_args()
    sys.exit(run(args.tag,args.workers,args.reuse))
