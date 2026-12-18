"""Run One Front smoke scenes from the checkout root on an imported project.

python tools/u39_smokes.py --godot PATH [--only bell_cantor front_online]
The network cases start real peers and must run serially with each other.
Logs are per scene and the summary survives an interruption.
"""
import argparse
import ctypes
import json
import os
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
QA = ROOT / "gravelight/tools_src"


def available():
    if os.name != "nt":
        return float("inf")
    stats = (ctypes.c_uint64 * 8)()
    stats[0] = ctypes.sizeof(stats)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(stats)):
        raise ctypes.WinError()
    return min(stats[2], stats[4]) / 2**30


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--port", type=int, default=29350)
    parser.add_argument("--only", nargs="+")
    parser.add_argument("--label", default="front")
    args = parser.parse_args()
    cases = sorted(p.stem[6:] for p in QA.glob("smoke_*.tscn")
                   if p.stem.startswith(("smoke_bell_", "smoke_front_")))
    if args.only:
        if not set(args.only) <= set(cases):
            parser.error("Unknown scene. Available " + " ".join(cases))
        cases = args.only
    if not re.fullmatch("[a-zA-Z0-9_-]+", args.label):
        parser.error("Invalid label")
    folder = ROOT / ".smoke_logs" / args.label
    folder.mkdir(parents=True, exist_ok=True)
    summary = {}
    for index, name in enumerate(cases):
        network = name.endswith("_online")
        while available() < (15 if network else 10):
            time.sleep(8)
        cmd = [args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(ROOT),
               "--log-file", str(folder / (name + ".log")), "--quit-after", "60000"]
        if not network:
            cmd += ["--fixed-fps", "60"]
        cmd.append("res://gravelight/tools_src/smoke_" + name + ".tscn")
        if network:
            cmd += ["--", "--port=" + str(args.port + index)]
        print(time.strftime("%H:%M:%S"), "Start", name, flush=True)
        t = time.monotonic()
        out = folder / (name + ".out")
        with out.open("wb") as log:
            code = subprocess.call(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        lines = out.read_text(encoding="utf-8", errors="replace").splitlines()
        status = [s for s in lines if "RESULT" in s]
        errors = [s for s in lines if "SCRIPT ERROR" in s or "Parse Error" in s]
        success = code == 0 and status and "PASS" in status[-1] and not errors
        summary[name] = dict(passed=bool(success), seconds=round(time.monotonic()-t, 1),
                             code=code, result=status[-1:] or lines[-1:], script_errors=errors[:4],
                             engine_errors=sum(s.startswith("ERROR:") for s in lines))
        print(name, summary[name], flush=True)
        (folder / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    return 0 if all(s["passed"] for s in summary.values()) else 1


if __name__ == "__main__":
    raise SystemExit(main())
