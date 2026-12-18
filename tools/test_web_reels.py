"""Regression for One Front streaming. Requires the Godot editor binary."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import web_build

root = Path(__file__).resolve().parents[1]


def check_web_films(engine):
    # Use a separate tiny project. Never replace the real presets or import cache.
    with tempfile.TemporaryDirectory(prefix="gl_pack_", dir=root / ".smoke_logs") as path:
        folder = Path(path)
        project = folder / "test"
        project.mkdir()
        (project / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Cabinet film test"\n'
            'run/main_scene="res://main.tscn"\n', encoding="utf-8")
        for name in ("main", "district"):
            (project / (name + ".tscn")).write_text(
                '[gd_scene format=3]\n[node name="Zone" type="Node"]\n', encoding="utf-8")
        # The extension filter copies raw bytes. This sentinel needs no decoder.
        marker = b"one_front_raw_video_marker"
        (project / "reel.ogv").write_bytes(marker)
        manifest = folder / "list.json"
        manifest.write_text(json.dumps({"packs": {"east": ["res://district.tscn"]}}))
        web_build.presets(str(manifest), str(root / "export_presets.cfg"), str(project / "export_presets.cfg"))
        for name, pack, needed in [("Web Pack east", "zone", False), ("Web Main", "bootstrap", True)]:
            dest = folder / (pack + ".pck")
            subprocess.run([engine, "--headless", "--path", str(project), "--export-pack", name, str(dest)],
                           stdout=subprocess.DEVNULL, check=True,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            data = dest.read_bytes()
            if (marker in data) != needed or (b"district.tscn" in data) == needed:
                raise RuntimeError(f"{name} broke the reel or district boundary")
            print(name, "PASS", len(data), "bytes, film", marker in data)


if __name__ == "__main__":
    (root / ".smoke_logs").mkdir(exist_ok=True)
    check_web_films(sys.argv[1] if len(sys.argv) > 1 else "godot")
