"""Shared hard-surface authoring for GRAVELIGHT, Blender 5.1 background mode.

Call export_lods(directory, config, build) from a generator. config is a row
from the asset's JSON table. Required keys are size_m [width, height, depth]
and paint (six hex digits). Optional lod_tris and lod_surfaces are three
descending limits. size_m bounds the complete silhouette including hardware.

build(assembly) runs in a clean scene for each LOD. Use assembly.lod and
assembly.size, assemble named parts, and call world/wo_lib primitives on the
returned parts for additional shapes. All centres, anchors, pivots and normals
are in the same Godot asset frame, including the children of moving parts.
Y is up, the front faces -Z, the footprint centre is at the origin. The
existing WorldArt material loader supplies the tiled PBR maps in game.

model.glb is WorldArt's normal entry point. model_lod1.glb and model_lod2.glb
are separate, swappable scenes. Bind them in the owning visual script. Do not
draw all three at once. See test_front_metal.py for a complete build callback.
"""

import json
import math
from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent / "world"))
import wo_lib as W

STEEL = "lib_iron"
EMITTERS = ("neon", "backlight", "lamp_glass")


def _xyz(v):
    if len(v) != 3 or not all(math.isfinite(x) for x in v):
        raise ValueError(f"Expected a finite XYZ vector, got {v}")
    return Vector(v)


def _limits(config, key, defaults):
    limits = config.get(key, defaults)
    if (len(limits) != 3 or not all(type(n) is int and n > 0 for n in limits)
            or not limits[0] >= limits[1] >= limits[2]):
        raise ValueError(f"{key} needs three non-increasing positive integers")
    return limits


def _materials(paint, lamps):
    # The GLB still reads sensibly in viewers that don't run WorldArt.
    # Preserve runtime slot names so the owner can replace lit/unlit surfaces.
    if bpy.data.materials.get(paint):
        bsdf = W.mat(paint).node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Metallic"].default_value = 0.18
        bsdf.inputs["Roughness"].default_value = 0.48
    for slot in lamps:
        material = W.mat(slot)
        bsdf = material.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Emission Color"].default_value = material.diffuse_color
        bsdf.inputs["Emission Strength"].default_value = 1.0


class Assembly:
    """A set of rigid parts. Fasteners batch into the panel's mesh."""

    def __init__(self, config, lod):
        self.config, self.lod = config, lod
        self.size = _xyz(config["size_m"])
        if min(self.size) <= 0:
            raise ValueError("Expected positive size_m")
        color = config["paint"].removeprefix("#").lower()
        if not re.fullmatch("[0-9a-f]{6}", color):
            raise ValueError("paint must be an RGB hex colour")
        self.paint = "lib_iron__" + color
        self.parts = {}
        self.parents = {}
        self.pivots = {}
        self.lamps = {}

    def _register(self, name, pivot, parent):
        if not re.fullmatch("[A-Za-z_][A-Za-z_0-9]{0,62}", name) or name in self.pivots:
            raise ValueError(f"Duplicate or unsafe node name {name}")
        if parent is not None and parent not in self.pivots:
            raise ValueError(f"Define parent {parent} before {name}")
        self.pivots[name] = _xyz(pivot)
        self.parents[name] = parent

    def part(self, name, pivot=(0, 0, 0), *, parent=None):
        self._register(name, pivot, parent)
        self.parts[name] = W.Part(name, pivot)
        return self.parts[name]

    def anchor(self, name, pos, *, parent=None):
        """An empty Node3D for runtime text, lights or weapon sockets."""
        self._register(name, pos, parent)

    def plate(self, part, center, size, *, rot=None, mat=None, bevel=None, wear=True):
        """Rolled edges, worn through to iron on the exposed outer corners."""
        center, size = _xyz(center), _xyz(size)
        edge = self.config.get("edge_m", 0.006) if bevel is None else bevel
        if min(size) < 0.0005 or not math.isfinite(edge) or edge < 0:
            raise ValueError("Panel dimensions or edge radius out of range")
        first = len(part.bm.faces)
        radius = min(edge, min(size) * 0.35) if self.lod < 2 else 0
        W.obox(part, center, size, mat or self.paint, rot, radius, segs=2 if self.lod == 0 else 1)
        if wear and radius:
            # Identify the chamfers in panel space even for sloped armour.
            to_panel = W.rot_matrix(rot).to_3x3().transposed()
            part.bm.faces.ensure_lookup_table()
            for i in range(first, len(part.bm.faces)):
                face = part.bm.faces[i]
                face.normal_update()
                n = to_panel @ face.normal
                if max(abs(v) for v in n) < 0.999 and n.y > -0.80:
                    face.material_index = part.mi(STEEL)

    def sign(self, name, center, size, *, slot="neon", parent=None, rot=None):
        """A single emissive surface slot for the runtime power controller."""
        if slot not in EMITTERS:
            raise ValueError(f"Unsupported WorldArt lamp slot {slot}")
        panel = self.part(name, center, parent=parent)
        self.plate(panel, center, size, rot=rot, mat=slot, wear=False, bevel=0.001)
        self.lamps[slot] = True
        return panel

    def fasteners(self, part, start, end, count, radius, *, normal=(0, 0, -1),
                  kind="bolt", mat=STEEL):
        """Mount a row of flanged hex bolts or domed rivets along a face.

        start and end are surface contact points. Use count=1 for one stud.
        LOD1 keeps end heads and alternate studs. LOD2 drops the row.
        """
        a, b, axis = _xyz(start), _xyz(end), _xyz(normal)
        if (kind not in ("bolt", "rivet") or type(count) is not int or count < 1
                or not math.isfinite(radius) or radius <= 0 or axis.length < 1e-6):
            raise ValueError("Invalid fastener row")
        axis.normalize()
        if count > 1 and ((b - a).length < (count - 1) * radius * 2.6 or abs((b - a).dot(axis)) > 1e-4):
            raise ValueError("Overlapping or off-plane fasteners")
        if self.lod >= 2:
            return
        rotation = Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
        batch = bmesh.new()
        for i in range(count):
            if self.lod and i % 2 and i != count - 1:
                continue
            p = a.lerp(b, i / max(count - 1, 1))
            # Embed the fastener base slightly to avoid coplanar caps.
            if kind == "bolt" and not self.lod:
                bmesh.ops.create_cone(batch, cap_ends=True, cap_tris=False, segments=10,
                    radius1=1.24*radius, radius2=1.2*radius, depth=0.26*radius,
                    matrix=Matrix.Translation(p + axis * (0.09*radius)) @ rotation)
            if kind == "bolt" or self.lod:
                bmesh.ops.create_cone(batch, cap_ends=True, cap_tris=False, segments=6,
                    radius1=radius, radius2=radius*0.91, depth=0.84*radius,
                    matrix=Matrix.Translation(p + axis * (0.38*radius)) @ rotation)
            else:
                scale = Matrix.Diagonal((radius, radius, radius*0.74, 1))
                bmesh.ops.create_uvsphere(batch, u_segments=8, v_segments=4, radius=1,
                    matrix=Matrix.Translation(p) @ rotation @ scale)
        part.add(batch, mat, smooth=kind == "rivet" and self.lod == 0)

    def finish(self):
        objects = {}
        points = []
        triangles = surfaces = 0
        nodes = {}
        for name, pivot in self.pivots.items():
            part = self.parts.get(name)
            if part is not None:
                if not part.tris():
                    raise ValueError(f"Empty moving part {name} at LOD{self.lod}")
                points.extend(v.co.copy() for v in part.bm.verts)
                ob = part.build()
                ob.data.calc_loop_triangles()
                triangles += len(ob.data.loop_triangles)
                surfaces += len(ob.data.materials)
            else:
                ob = W.anchor(name, pivot)
            parent = self.parents[name]
            if parent:
                ob.parent = objects[parent]
                ob.location = W.G2B @ (pivot - self.pivots[parent])
            objects[name] = ob
            nodes[name] = {"parent": parent, "pivot_m": list(pivot), "mesh": part is not None}
        if not points or not all(math.isfinite(c) for v in points for c in v):
            raise ValueError("Empty or non-finite geometry")
        low = [min(v[i] for v in points) for i in range(3)]
        high = [max(v[i] for v in points) for i in range(3)]
        width, height, depth = self.size
        if (abs(low[1]) > 0.001 or high[1] > height + 0.001
                or max(-low[0], high[0]) > width * 0.5 + 0.001
                or max(-low[2], high[2]) > depth * 0.5 + 0.001):
            raise ValueError(f"Floor or envelope violation at LOD{self.lod}: {low} .. {high}")
        _materials(self.paint, self.lamps)
        return {"nodes": nodes, "triangles": triangles, "surfaces": surfaces, "min": low, "max": high}


def export_lods(directory, config, build):
    """Validate the entire set before publishing any of it. Sources and
    licences belong to the calling generator, which knows the inputs.
    """
    if not bpy.app.background:
        raise RuntimeError("Use a dedicated background Blender process")
    triangles = _limits(config, "lod_tris", (3000, 1500, 600))
    surfaces = _limits(config, "lod_surfaces", (12, 10, 8))
    out = Path(directory).resolve()
    out.mkdir(exist_ok=True, parents=True)
    report = {"config": config, "lods": []}
    with TemporaryDirectory(dir=out) as staging:
        for lod, file in enumerate(("model.glb", "model_lod1.glb", "model_lod2.glb")):
            W.reset()
            assembly = Assembly(config, lod)
            build(assembly)
            detail = assembly.finish()
            if detail["triangles"] > triangles[lod] or detail["surfaces"] > surfaces[lod]:
                raise ValueError(f"{file} over budget: {detail['triangles']} tris, {detail['surfaces']} surfaces")
            if lod and (detail["nodes"] != report["lods"][0]["nodes"]
                        or detail["triangles"] > report["lods"][-1]["triangles"]):
                raise ValueError(f"{file} changed a part, pivot or increased triangle count")
            status = bpy.ops.export_scene.gltf(
                filepath=str(Path(staging) / file), export_format="GLB", export_yup=True,
                export_apply=True, export_texcoords=True, export_normals=True,
                export_materials="EXPORT", export_cameras=False, export_lights=False,
                export_animations=False, export_skins=False, export_morph=False)
            if "FINISHED" not in status:
                raise RuntimeError(f"Could not export {file}")
            report["lods"].append(dict(detail, file=file))
        (Path(staging) / "front_metal.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8")
        for path in Path(staging).iterdir():
            path.replace(out / path.name)
    return report
