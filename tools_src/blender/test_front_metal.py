"""blender -b --factory-startup --python-exit-code 1 -P tools_src/blender/test_front_metal.py

An optional -- <empty directory> retains the three metal test coupons for inspection.
No game model or third-party art is involved. The checks read the delivered GLBs.
"""
import json
import math
from pathlib import Path
import struct
import sys
from tempfile import TemporaryDirectory


def coupon(a):
    width, height, depth = a.size
    base = a.part("Body")
    a.plate(base, (0, .015, 0), (width, .03, depth))
    a.plate(base, (0, .09, -.06), (width*.68, .08, .035), rot=(14, 8, -5))
    a.fasteners(base, (-.16, .03, .06), (.16, .03, .06), 7, .008, normal=(0, 1, 0))
    hinge = a.part("Hinge", (.15, .03, .02), parent="Body")
    a.plate(hinge, (0, height*.5, .02), (.32, height-.06, .02))
    a.fasteners(hinge, (-.13, .15, .01), (.13, .15, .01), 5, .007, kind="rivet")
    a.sign("Neon", (0, .09, .008), (.20, .03, .004), parent="Hinge")
    a.anchor("LabelAnchor", (0, .09, .004), parent="Neon")


def inspect(path, expected, lod):
    blob = path.read_bytes()
    magic, version, total, length, kind = struct.unpack_from("<4sIII4s", blob)
    assert (magic, version, total, kind) == (b"glTF", 2, len(blob), b"JSON")
    gltf = json.loads(blob[20:20+length])
    assert blob[24+length:28+length] == b"BIN\x00"
    payload = memoryview(blob)[28+length:]

    def accessor(number):
        a = gltf["accessors"][number]
        view = gltf["bufferViews"][a["bufferView"]]
        count = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        fmt = struct.Struct("<" + {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[a["componentType"]] * count)
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = view.get("byteStride", fmt.size)
        return [fmt.unpack_from(payload, offset + i*step) for i in range(a["count"])]

    def almost(a, b):
        assert math.dist(a, b) < .00001, (a, b)

    nodes = gltf["nodes"]
    assert {n["name"] for n in nodes} == {"Body", "Hinge", "Neon", "LabelAnchor"}
    parents = {i: n["name"] for n in nodes for i in n.get("children", [])}
    slots = {m["name"]: m for m in gltf["materials"]}
    assert "lib_iron__577044" in slots
    assert ("lib_iron" in slots) == (lod < 2)
    assert max(slots["neon"]["emissiveFactor"]) > .5
    assert not gltf.get("images")  # PBR maps are supplied by WorldArt
    triangles, surfaces, positions = 0, 0, []
    for i, n in enumerate(nodes):
        spec = expected["nodes"][n["name"]]
        assert parents.get(i) == spec["parent"]
        origin = expected["nodes"][parents[i]]["pivot_m"] if i in parents else (0, 0, 0)
        almost(n.get("translation", (0, 0, 0)), [a-b for a, b in zip(spec["pivot_m"], origin)])
        almost(n.get("scale", (1, 1, 1)), (1, 1, 1))
        almost(n.get("rotation", (0, 0, 0, 1)), (0, 0, 0, 1))
        assert "matrix" not in n and ("mesh" in n) == spec["mesh"]
        if "mesh" not in n:
            continue
        for primitive in gltf["meshes"][n["mesh"]]["primitives"]:
            surfaces += 1
            attr = primitive["attributes"]
            xyz = accessor(attr["POSITION"])
            normals = accessor(attr["NORMAL"])
            uv = accessor(attr["TEXCOORD_0"])
            indices = [p[0] for p in accessor(primitive["indices"])]
            assert len(xyz) == len(uv) == len(normals)
            assert all(abs(math.hypot(*v)-1) < .001 for v in normals)
            assert all(math.isfinite(c) for v in xyz + uv for c in v)
            positions.extend(tuple(a+b for a,b in zip(v, spec["pivot_m"])) for v in xyz)
            for j in range(0, len(indices), 3):
                a, b, c = (uv[k] for k in indices[j:j+3])
                area = (b[0]-a[0])*(c[1]-a[1]) - (c[0]-a[0])*(b[1]-a[1])
                assert abs(area) > 1e-11, (n["name"], "collapsed UV triangle", j)
                triangles += 1
    almost([min(v[k] for v in positions) for k in range(3)], expected["min"])
    almost([max(v[k] for v in positions) for k in range(3)], expected["max"])
    assert triangles == expected["triangles"] and surfaces == expected["surfaces"]
    print(f"[metal] {path.name} {triangles} triangles, {surfaces} surfaces")


def run(out):
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import front_metal as metal
    config = {"size_m": [.45, .22, .26], "paint": "#577044", "edge_m": .004,
              "lod_tris": [1800, 650, 90], "lod_surfaces": [6, 6, 4]}
    if out.exists() and any(out.iterdir()):
        raise ValueError("Supply an empty test output directory")
    report = metal.export_lods(out, config, coupon)
    assert report == json.loads((out/"front_metal.json").read_text(encoding="utf8"))
    counts = [d["triangles"] for d in report["lods"]]
    assert counts[0] > counts[1] > counts[2]
    for i, detail in enumerate(report["lods"]):
        inspect(out/detail["file"], detail, i)
    # Check that a budget failure in the LAST file cannot ruin the good set.
    old = {f.name: f.read_bytes() for f in out.iterdir()}
    for delta, message in [({"lod_tris": [1800, 650, 1]}, "over budget"),
                           ({"size_m": [.1, .22, .26]}, "envelope")]:
        try:
            metal.export_lods(out, dict(config, **delta), coupon)
        except ValueError as err:
            assert message in str(err), err
        else:
            raise AssertionError(f"Missing {message} check")
        assert old == {f.name: f.read_bytes() for f in out.iterdir()}
    print("[metal] RESULT PASS")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if args:
        run(Path(args[0]))
    else:
        with TemporaryDirectory(prefix="gl-metal-") as temp:
            run(Path(temp))
