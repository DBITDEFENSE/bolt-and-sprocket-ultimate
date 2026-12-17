"""CPU regression smoke. All variants are private temporary copies of a project cast member."""
import argparse
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest

HERE = Path(__file__).resolve().parent


def variants(source, directory):
    # Build an aligned static donor test and a broken bind without changing any
    # vertices, texture or file of the original actor.
    blob = source.read_bytes()
    size, = struct.unpack_from("<I", blob, 12)
    doc = json.loads(blob[20:20+size])

    def write(name):
        chunk = json.dumps(doc).encode()
        chunk += b' ' * (-len(chunk) % 4)
        dest = directory / name
        header = struct.pack("<4sIII4s", b"glTF", 2, len(blob)-size+len(chunk), len(chunk), b"JSON")
        dest.write_bytes(header + chunk + blob[20+size:])
        return dest

    hips = next(n for n in doc["nodes"] if n["name"] == "Hips")
    hips["translation"][1] += .2
    invalid = write("wrong_rest.glb")
    doc["nodes"] = [{"name": "Static", "mesh": 0}]
    doc["scenes"] = [{"nodes": [0]}]
    del doc["skins"]
    for field in ("JOINTS_0", "WEIGHTS_0"):
        del doc["meshes"][0]["primitives"][0]["attributes"][field]
    return invalid, write("static.glb")


class TestFinish(unittest.TestCase):
    def invoke(self, model, output, *extra, error=None):
        cmd = [args.blender, "--background", "--factory-startup", "--disable-autoexec",
               "--threads", "2", "--python-exit-code", "1", "-P", HERE / "finish_mz.py",
               "--", model, output, "--size", "256", "--limit", "9000", *extra]
        run = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                             timeout=150, encoding="utf8", errors="replace")
        if error:
            self.assertNotEqual(run.returncode, 0)
            self.assertIn(error, run.stdout)
            return
        self.assertEqual(run.returncode, 0, run.stdout)
        report = json.loads((output / "report.json").read_text())
        self.assertEqual(len(report["outputs"]), 3)
        self.assertGreater(report["source_triangles"], 9000)
        for level, entry in enumerate(report["outputs"]):
            self.assertTrue(((output / "review" if level else output) / entry["file"]).is_file())
            self.assertEqual(entry["joints"], 19)
            self.assertLessEqual(entry["triangles"], 9000 >> level)
        for channel in ["normal", "orm"]:
            image = (output / f"{model.stem}_{channel}.png").read_bytes()
            self.assertEqual(struct.unpack_from(">II", image, 16), (256, 256))
        self.assertIn("meshes/generate_lods=true", (output / (model.name + ".import")).read_text())

    def test_round_trip(self):
        logs = HERE.parents[2] / ".smoke_logs"
        logs.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=logs) as tmp:
            tmp = Path(tmp)
            invalid, static = variants(args.actor, tmp)
            self.invoke(invalid, tmp / "bad", error="Wrong MZ rest head")
            self.assertFalse((tmp / "bad").exists())
            self.invoke(args.actor, tmp / "cast")
            self.invoke(args.actor, tmp / "cast", error="Choose a fresh stage directory")
            self.invoke(static, tmp / "separate", "--unwrap", "--weights-from", args.actor)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("blender")
    parser.add_argument("actor", type=Path, help="Original project char_bellringer.glb")
    args = parser.parse_args()
    unittest.main(argv=["test_finish_mz"])
