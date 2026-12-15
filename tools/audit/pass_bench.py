"""Run from the Godot project root. One process per player on loopback only."""
import argparse
import json
import os
from pathlib import Path
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]


def trial(args, seats):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1",0))
        port = sock.getsockname()[1]
    directory = ROOT / ".smoke_logs" / args.run
    directory.mkdir(parents=True,exist_ok=True)
    marker = "WAVE_CHECK " if args.sweep else "BENCH_ROW "
    children = []
    try:
        for slot in range(seats):
            path = directory / f"p{seats}_{slot}.log"
            flags = ["--headless"]
            if slot in args.render:
                flags = ["--windowed","--position","-4000,-4000","--resolution","1920x1080","--disable-vsync"]
            cmd = [args.godot,*flags,"--audio-driver","Dummy","--path",str(ROOT),
                   "res://tools/audit/pass_bench.tscn","--","--offscreen",f"--slot={slot}",f"--seats={seats}",
                   f"--port={port}",f"--maps={args.maps}",f"--secs={args.seconds}"]
            if args.sweep:
                cmd.append("--sweep")
            with path.open("wb") as log:
                proc = subprocess.Popen(cmd,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,
                                        creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
            children.append((proc,path))
            print("launch",path.name,proc.pid,flush=True)
            if slot == 0 and seats > 1:
                deadline = time.monotonic()+115
                while "BENCH_LOBBY" not in path.read_text("utf8",errors="replace"):
                    if time.monotonic() > deadline or proc.poll() is not None:
                        raise RuntimeError("Lobby failed, see "+str(path))
                    time.sleep(.5)
        last = time.monotonic()
        progress = 0
        while any(p.poll() is None for p,path in children):
            n = 0
            for p,path in children:
                data = path.read_text("utf8",errors="replace")
                if p.poll() not in (None,0) or ("SCRIPT ERROR" in data and "at: " in data and "pass_bench.gd:" in data):
                    raise RuntimeError(f"{path} failed, status {p.poll()}")
                n += data.count(marker)
            if progress < n:
                progress,last = n,time.monotonic()
                print("samples",n,flush=True)
            if time.monotonic()-last > 220:
                raise TimeoutError("No benchmark progress for 220 seconds")
            time.sleep(1)
        for p,path in children:
            rows = [json.loads(line.split(marker,1)[1]) for line in path.read_text("utf8",errors="replace").splitlines() if line.startswith(marker)]
            path.with_suffix(".json").write_text(json.dumps(rows,indent=2)+"\n","utf8")
            errors=path.read_text("utf8",errors="replace").count("SCRIPT ERROR")
            if errors:
                print(path,errors,"script errors during measurement",flush=True)
            if len(rows)!=len(args.maps.split(","))*(31 if args.sweep else 3) or p.returncode:
                raise RuntimeError(f"Incomplete measurements in {path}")
    finally:
        for proc,_ in children:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=15)


if __name__ == "__main__":
    os.chdir(ROOT)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",default=os.environ.get("GODOT","tools/dl_godot/Godot_v4.7.2-stable_win64.exe"))
    parser.add_argument("--maps",default=",".join(json.loads(Path("data/gravelight/campaign.json").read_text("utf8"))["chain"]))
    parser.add_argument("--seats",nargs="+",type=int,choices=range(1,5),default=[1,2,3,4])
    parser.add_argument("--render",nargs="*",type=int,default=[0],help="Rendered process slots, host is zero. Omit values to run all headless.")
    parser.add_argument("--seconds",type=float,default=4)
    parser.add_argument("--sweep",action="store_true",help="Exercise rounds 1 to 31 without measuring performance")
    parser.add_argument("--run",required=True)
    options = parser.parse_args()
    for size in options.seats:
        trial(options,size)
