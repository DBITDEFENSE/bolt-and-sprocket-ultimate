"""Check the actual serialized GLB, including inverse binds. Requires NumPy."""
import json
import struct
from pathlib import Path

import numpy as np


def need(condition, message):
    if not condition:
        raise ValueError(message)


def check(path: Path, rig, budget=None, cast=True):
    data = path.read_bytes()
    magic, version, size, length, kind = struct.unpack_from("<4sIII4s", data)
    need((magic, version, size, kind) == (b"glTF", 2, len(data), b"JSON"), "Expected GLB 2")
    doc = json.loads(data[20:20 + length])
    offset = 28 + length
    need(data[offset-4:offset] == b"BIN\0" and len(doc["buffers"]) == 1, "Embed GLB buffers")

    def array(i):
        a = doc["accessors"][i]
        view = doc["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        dt = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]])
        start = offset + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        need("sparse" not in a and view["buffer"] == 0, "Use uncompressed, dense attributes")
        result = np.ndarray((a["count"], n), dt, data, start,
                            (view.get("byteStride", n * dt.itemsize), dt.itemsize))
        if a.get("normalized", False):
            result = result / np.iinfo(dt).max
        need(np.isfinite(result).all(), "Non-finite attribute")
        return result

    need(not doc.get("animations"), "Supply a rest-pose model without embedded clips")
    need(len(doc["meshes"]) == len(doc.get("skins", [])) == 1, "Use one MZ skin and mesh")
    nodes, skin = doc["nodes"], doc["skins"][0]
    instances = [n for n in nodes if "mesh" in n]
    need(len(instances) == 1 and instances[0].get("skin") == 0, "Expected one skinned instance")
    joints = skin["joints"]
    names = {i: nodes[i]["name"] for i in joints}
    need(len(joints) == len(rig.bones) and set(names.values()) == set(rig.bones),
         "Fit the complete MZ bone set before cleanup")
    parents = {k: i for i, node in enumerate(nodes) for k in node.get("children", [])}
    binds = array(skin["inverseBindMatrices"])
    need(len(binds) == len(joints), "Missing inverse binds")
    for i, node in enumerate(nodes):
        # CastMesh reads the untransformed vertex arrays in model space.
        name = names.get(i)
        rot = node.get("rotation", [0, 0, 0, 1])
        need("matrix" not in node and np.allclose(node.get("scale", [1]*3), 1)
             and np.allclose(rot[:3], 0, atol=1e-6) and abs(abs(rot[3]) - 1) < 1e-6,
             f"Apply transforms and align rest axes at {node.get('name')}")
        parent = names.get(parents.get(i), "")
        expected = np.zeros(3)
        if name:
            need(parent == rig.parent[name], f"Wrong MZ parent at {name}")
            expected = rig.head[name] - rig.head.get(parent, np.zeros(3))
            inverse = np.eye(4)
            inverse[:3, 3] = -rig.head[name]
            need(np.allclose(binds[joints.index(i)].reshape(4, 4).T, inverse, atol=1e-5),
                 f"Wrong inverse bind at {name}")
        need(np.allclose(node.get("translation", [0]*3), expected, atol=1e-5),
             f"Wrong MZ rest head or nonzero object translation at {node.get('name')}")

    prims = doc["meshes"][0]["primitives"]
    need(len(prims) == 1 and prims[0].get("mode", 4) == 4, "Use one triangle surface")
    prim = prims[0]
    need(not prim.get("targets"), "Do not collapse shape-key geometry")
    material = doc["materials"][prim["material"]]
    need(material.get("alphaMode", "OPAQUE") == "OPAQUE", "Supply an opaque actor")
    mat = material["pbrMetallicRoughness"]
    atlas = doc["textures"][mat["baseColorTexture"]["index"]]["source"]
    need("bufferView" in doc["images"][atlas], "Embed the color atlas")
    attr = prim["attributes"]
    need("JOINTS_1" not in attr and "WEIGHTS_1" not in attr, "Keep at most four weights")
    p, n, uv, j, w = [array(attr[k]) for k in
                      ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")]
    need(len(p) == len(n) == len(uv) == len(j) == len(w) and len(p) > 0, "Incomplete skin")
    need(j.shape[1] == w.shape[1] == 4 and j.max() < len(joints)
         and w.min() >= 0 and np.allclose(w.sum(axis=1), 1, atol=1e-4), "Invalid skin weights")
    need(np.allclose(np.linalg.norm(n, axis=1), 1, atol=.002), "Invalid normals")
    idx = array(prim["indices"]).reshape(-1, 3)
    need(len(idx) and idx.max() < len(p), "Missing or invalid faces")
    need(np.all(np.diff(np.sort(idx.astype(np.int64), axis=1), axis=1) > 0), "Repeated face indices")
    need(budget is None or len(idx) <= budget, f"{len(idx)} triangles exceeds {budget}")
    u, v = uv.T
    need(uv.min() >= -.0001 and uv.max() <= 1.0001, "Atlas UVs outside 0..1")
    a, b, c = uv[idx].transpose(1, 0, 2)
    area = abs((b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1]) - (c[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1])) / 2
    need(area.sum() > .01, "Collapsed UV layout")
    if cast:
        head = ((u < .64) & (v < .319)) | ((u > .883) & (v > .635) & (v < .815))
        need(head.any() and not head.all(), "Missing cast head or kit UV region")
    return dict(file=path.name, triangles=len(idx), vertices=len(p), joints=len(joints),
                uv_area=float(area.sum()), tiny_uv_faces=int((area < 1e-10).sum()))
