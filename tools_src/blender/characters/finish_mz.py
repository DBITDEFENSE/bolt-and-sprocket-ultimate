"""Blender 5.1 headless cleanup of a fitted, textured MZ actor. See docs/u39/MODELS.md."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile

import bpy
import bmesh
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
import common as C
from check_mz import check, need

LIMITS = json.loads((HERE.parents[2] / "data/gravelight/art/characters.json").read_text("utf8"))
RIG = C.Rig()
PRESET = """[remap]

importer="scene"
type="PackedScene"

[params]

gltf/embedded_image_handling=3
meshes/light_baking=0
meshes/ensure_tangents=true
meshes/generate_lods=true
skins/use_named_skins=true
animation/import=false
"""


def load(path, *, allow_static=False):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path), import_pack_images=True)
    # The glTF importer also adds hidden armature widgets to glTF_not_exported.
    mesh, = [ob for ob in bpy.context.selected_objects if ob not in before and ob.type == 'MESH']
    need(len(mesh.data.materials) == 1 and len(mesh.data.uv_layers) == 1,
         "Expected one Principled material and UV0")
    need(not mesh.data.shape_keys, "Cannot decimate a face morph")
    need(mesh.find_armature() or allow_static, "Supply an MZ armature or a fitted reference")
    need(not mesh.animation_data, "Apply the rest pose before export")
    need(mesh.data.materials[0].surface_render_method != "BLENDED", "Use an opaque atlas")
    world = mesh.matrix_world.copy()
    mesh.modifiers.clear()
    mesh.parent = None
    mesh.matrix_world = world.Identity(4)
    mesh.data.transform(world)
    return mesh


def transfer(mesh, donor):
    # Both meshes must already face -Z in the arms-down MZ rest pose, in metres.
    mesh.vertex_groups.clear()
    for name in RIG.bones:
        mesh.vertex_groups.new(name=name)
    mod = mesh.modifiers.new("Fitted MZ reference", "DATA_TRANSFER")
    mod.object = donor
    mod.use_vert_data = True
    mod.data_types_verts = {'VGROUP_WEIGHTS'}
    mod.vert_mapping = 'POLYINTERP_NEAREST'
    mod.layers_vgroup_select_src = 'ALL'
    mod.layers_vgroup_select_dst = 'NAME'
    mod.use_max_distance = True
    mod.max_distance = .12
    C.apply_modifiers(mesh)
    donor.hide_render = True


def normalize(mesh):
    need(all(g.name in RIG.index for g in mesh.vertex_groups), "Unexpected deform group")
    joints, weights = C.get_weights(mesh, RIG)
    missing = np.count_nonzero(weights.sum(axis=1) < .999)
    need(missing == 0, f"{missing} unweighted vertices. Correct the armature fit first.")
    C.set_weights(mesh, RIG, joints, weights)


def simplify(source, limit):
    obj = C.link(source.copy())
    obj.data = source.data.copy()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-7, edges=list(bm.edges))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.to_mesh(obj.data)
    bm.free()
    # Collapse carries per-corner UVs and interpolates deform groups. Never weld
    # nearby pieces of cloth, jaw, fingers or layered equipment by distance.
    count = C.tri_count(obj)
    if count > limit:
        mod = obj.modifiers.new("Triangle budget", "DECIMATE")
        mod.ratio = (limit - 2) / count
        mod.use_collapse_triangulate = True
        C.apply_modifiers(obj)
    need(0 < C.tri_count(obj) <= limit, "Could not simplify to the requested budget")
    normalize(obj)
    return obj


def bake(high, low, path, size, unwrap):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 1
    layers = low.data.uv_layers
    source_uv = layers[0].name
    if unwrap:
        layers.new(name="Repacked")
        layers.active_index = 1
        C.smart_uv(low, margin=.004)
        layers[1].active_render = True

    # Bake color and material channels on the low mesh, sampling the original
    # UV layer explicitly. Only the tangent normal pass needs projection rays.
    mat = low.data.materials[0].copy()
    low.data.materials[0] = mat
    nt = mat.node_tree
    node, link = nt.nodes.new, nt.links.new
    base, = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED']
    uv = node("ShaderNodeUVMap")
    uv.uv_map = source_uv
    for n in nt.nodes:
        if n.type == 'TEX_IMAGE' and not n.inputs["Vector"].is_linked:
            link(uv.outputs[0], n.inputs["Vector"])
    target = node("ShaderNodeTexImage")
    output = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    emission = node("ShaderNodeEmission")
    link(emission.outputs[0], output.inputs["Surface"])

    def copy_channel(name, dst):
        src = base.inputs[name]
        if src.is_linked:
            link(src.links[0].from_socket, dst)
        else:
            dst.default_value = src.default_value

    def render(kind, label):
        im = bpy.data.images.new(label, size, size, alpha=False)
        if label != 'Albedo':
            im.colorspace_settings.name = 'Non-Color'
        target.image = im
        nt.nodes.active = target
        C.select_only(low)
        project = kind == 'NORMAL'
        high.hide_render = not project
        if project:
            high.select_set(True)
        scene.cycles.samples = 16 if kind == "AO" else 1
        result = bpy.ops.object.bake(type=kind, margin=max(2, size // 256), margin_type='EXTEND',
                                     use_selected_to_active=project, cage_extrusion=.003,
                                     max_ray_distance=.02, normal_space='TANGENT', normal_g='POS_Y')
        need('FINISHED' in result and im.has_data, f"Bake failed for {label}")
        im.file_format = 'PNG'
        return im

    copy_channel("Base Color", emission.inputs[0])
    color = render("EMIT", "Albedo")
    color.pack()
    combine = node("ShaderNodeCombineColor")
    copy_channel("Roughness", combine.inputs[1])
    copy_channel("Metallic", combine.inputs[2])
    link(combine.outputs[0], emission.inputs[0])
    orm = render("EMIT", "ORM")
    ao = render("AO", "Occlusion")
    normal = render("NORMAL", "Normal")
    high.hide_render = True
    pixels = np.empty(size * size * 4, dtype=np.float32)
    temp = np.empty_like(pixels)
    orm.pixels.foreach_get(pixels)
    ao.pixels.foreach_get(temp)
    pixels[::4] = temp[::4]
    orm.pixels.foreach_set(pixels)
    orm.update()
    # Short rays through fingers and overlapping garments can hit a back face.
    # Keep the low mesh normal there instead of reversing that pixel's lighting.
    normal.pixels.foreach_get(temp)
    rgb = temp.reshape(-1, 4)[:, :3]
    rejected = rgb[:, 2] < .5
    rgb[rejected] = (.5, .5, 1.)
    normal.pixels.foreach_set(temp)
    normal.update()
    for im, name in [(orm, "orm"), (normal, "normal")]:
        im.filepath_raw = str(path.with_name(path.stem + "_" + name + ".png"))
        im.save()

    if unwrap:
        layers.remove(layers[source_uv])
    nt.nodes.clear()
    image = node("ShaderNodeTexImage")
    image.image = color
    bsdf = node("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = .74
    link(image.outputs[0], bsdf.inputs["Base Color"])
    link(bsdf.outputs[0], node("ShaderNodeOutputMaterial").inputs["Surface"])
    return int(rejected.sum())


def finish(args, directory):
    C.reset_scene()
    donor = args.weights_from
    log = dict(blender=bpy.app.version_string, source=args.source.name,
               sha256=hashlib.sha256(args.source.read_bytes()).hexdigest(),
               atlas_size=args.size, layout="standalone" if args.unwrap else "cast",
               weights_from=donor.name if donor else "original", outputs=[])
    if donor:
        check(donor, RIG)
    else:
        check(args.source, RIG, cast=not args.unwrap)
    high = load(args.source, allow_static=bool(donor))
    if donor:
        transfer(high, load(donor))
    log["source_triangles"] = C.tri_count(high)
    low = simplify(high, args.limit)
    path = directory / args.source.name
    log["backface_pixels_rejected"] = bake(high, low, path, args.size, args.unwrap)
    # Godot requires one skin and one surface. Keep both review reductions
    # outside the candidate folder and let Godot generate its runtime indices.
    review = directory / "review"
    review.mkdir()
    arm = C.build_armature(RIG)
    bpy.ops.object.mode_set(mode='EDIT')
    for bone in arm.data.edit_bones:
        bone.tail = bone.head.copy()
        bone.tail.z += .06
        bone.roll = 0
    bpy.ops.object.mode_set(mode='OBJECT')
    levels = [(low, path, args.limit)]
    for level in (1, 2):
        limit = int(C.tri_count(low) * LIMITS["lod"][f"lod{level}_ratio"])
        levels.append((simplify(low, limit), review / f"{path.stem}_LOD{level}.glb", limit))
    for obj, dest, limit in levels:
        C.bind(obj, arm)
        C.select_only(obj)
        arm.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(dest), export_format="GLB", use_selection=True,
                                  export_yup=True, export_texcoords=True, export_normals=True,
                                  export_materials="EXPORT", export_skins=True, export_animations=False,
                                  export_morph=False, export_all_influences=False)
        report = check(dest, RIG, limit, cast=not args.unwrap)
        report["budget"] = limit
        log["outputs"].append(report)
    path.with_suffix(".glb.import").write_text(PRESET, encoding="utf8")
    (directory / "report.json").write_text(json.dumps(log, indent=2) + "\n", encoding="utf8")
    print("MZ CHECK PASS", json.dumps(log), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("out", type=Path, help="New output directory, never an existing game folder")
    parser.add_argument("--limit", type=int, default=sum(LIMITS["budget"].values()))
    parser.add_argument("--size", type=int, default=1024, choices=(256, 512, 1024))
    parser.add_argument("--weights-from", type=Path, help="Transfer weights from this fitted MZ GLB")
    parser.add_argument("--unwrap", action="store_true", help="Standalone actors only, breaks cast UV regions")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    need(args.source.suffix.lower() == ".glb", "Provide a GLB")
    need(1000 <= args.limit <= 16000, "Use a 1k–16k budget")
    need(not args.out.exists(), "Choose a fresh stage directory")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.out.parent) as staging:
        candidate = Path(staging) / "candidate"
        candidate.mkdir()
        finish(args, candidate)
        candidate.rename(args.out)
