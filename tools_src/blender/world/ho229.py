"""The Ho 229 flying wing on Map 0's airfield: the jet the squad repairs in hangar one and flies (T-295; rebuilt for
UPDATE 23 section 5, T-335: the real shape read well up close, from the chase camera and from the cockpit).

    python -I tools_src/blender/world/gen_ho229_textures.py      (the textures, once or after a shape change)
    blender -b -P tools_src/blender/world/ho229.py

Writes assets/ours/world/ho229/model.glb (+ LICENSE.txt / SOURCE.txt, "Ours"); the GLB's textured materials point at
our own PNGs in assets/ours/world/ho229/textures/ (gen_ho229_textures.py). No insignia, no markings, no numbers, no
text on the airframe. Frame as wo_lib: Godot's (metres, +Y up, the NOSE toward -Z, +X the starboard wing), origin = the
floor under the wing's centre with the gear down (the wheels touch y = 0). Span 16.8 m. The shape: ho229_shape.py.

Node tree (the names are a contract: gravelight/world/airfield/ho229.gd PART_NODES, ho229_model.gd):
  Airframe              the centre section and the inner wings (skin, cockpit opening, intake cowls, engine blisters,
                        gun ports, the bays' wells, racks); always shown
    Airframe_LOD1 / _LOD2           the far views (no cut-outs)
    WingOuter_L / _R    the outer plywood panels from |x| 5.6 (the wreck tears the starboard one off), each with its
                        outer elevon, its drag rudders (an upper and a lower plate), its LODs and a Break_* cap
    Cockpit             the tub, seat, panel, consoles, pedals, the reflector sight; Stick, Throttle_L/_R, the needles
                        (Needle_ias, Needle_alt, Needle_alt_km, Needle_turn, Ball_slip, Needle_fuel, Needle_rpm_l/_r),
                        Reticle (the sight's glow)
    Elevon_I_L/_R, Flap_L/_R, Airbrake_L/_R, Door_N_L/_R, Door_M_LO/_LI/_RI/_RO, Break_R_stub
  Jacks                 the trestles of the stripped airframe
  engine_l / engine_r   each turbojet (casing, intake lip, nozzle), its LODs and Fan_L / Fan_R (spins about local Z)
  canopy                the canopy part: fixed windscreen + Canopy_Hood (hinged at its rear, lifts about local X) + LODs
  nose_gear             NoseLeg (retracts forward about local X) > NoseSteer (about local Y) > NoseWheel (spins, X)
  main_gear             MainLeg_L / MainLeg_R (forward about local X) > MainWheel_L / _R
Every hinge node's local X is its hinge axis, signed so that a positive angle lifts a trailing edge, opens a door or
plate outward, retracts a leg. Meshes named *_LOD1 / *_LOD2 are the far versions (Ho229Model sets visibility ranges).
Anchors (empties): Seat (the seat cushion), Eye (the pilot's eye), Gunsight (the reflector glass's centre), Gun_L / _R,
Exhaust_L / _R (nozzle exits, +Z aft), Hardpoint_L / _R, NoseTip, TailCentre, WingTip_L / _R, Wheel_N / _L / _R (the
tyres' contact points with the gear down).
"""
import json
import math
import os
import shutil
import struct
import sys
import tempfile

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ho229_shape as S  # noqa: E402
import wo_lib as W  # noqa: E402

OUT_DIR = os.path.join(W.OUT_ROOT, "ho229")
TEX_DIR = os.path.join(OUT_DIR, "textures")

SKIN = "ho229_skin"           # the textured atlas (planform UVs)
DIALS = "ho229_dials"
RETICLE = "ho229_reticle"
COVE = W.paint("2b2d29")      # the dark slots behind the control surfaces
WELL = W.paint("5f6a6e")      # the wheel wells (the underside's colour, dirtier)
INTERIOR = W.paint("3a3c39")  # the cockpit's dark grey
FRAME = W.paint("4a523f")     # the canopy frame (the top colour)
COWL_TOP = W.paint("55604a")
COWL_UNDER = W.paint("8b989f")
DUCT = W.paint("1c1d1b")
STEEL = "mats_steel"
DARK = "mats_char"
CHROME = "mats_chrome_worn"
RUBBER = "mats_rubber"
BLACK = "mats_black_paint"
GLASS = "mats_glass"
LEATHER = "lib_leather"
PLY = "lib_planks"

STATS = {}


# ================================================================== nodes

def _basis(xaxis, yaxis):
    x = Vector(xaxis).normalized()
    y0 = Vector(yaxis) if yaxis is not None else Vector((0.0, 1.0, 0.0))
    if abs(x.dot(y0.normalized())) > 0.98:
        y0 = Vector((0.0, 0.0, 1.0)) if abs(x.z) < 0.9 else Vector((1.0, 0.0, 0.0))
    z = x.cross(y0).normalized()
    y = z.cross(x).normalized()
    return x, y, z


class Node:
    """One node of the GLB. Geometry is added in MODEL space (Godot frame) and moved into the node's local frame at
    build time; the node's frame is origin + basis (local X = the hinge axis for the moving parts)."""

    def __init__(self, name, origin=(0.0, 0.0, 0.0), xaxis=(1.0, 0.0, 0.0), yaxis=None, parent=None, empty=False):
        self.name = name
        x, y, z = _basis(xaxis, yaxis)
        o = Vector(origin)
        self.xf = Matrix(((x.x, y.x, z.x, o.x), (x.y, y.y, z.y, o.y), (x.z, y.z, z.z, o.z), (0.0, 0.0, 0.0, 1.0)))
        self.parent = parent
        self.empty = empty
        self.bm = bmesh.new()
        self.mats = []
        self.obj = None
        self.children = []
        if parent is not None:
            parent.children.append(self)
        NODES.append(self)

    def mi(self, m):
        if m.startswith("mats_") and not m.endswith("@local"):
            m = m + "@local"      # procedural Mats are world-triplanar: every part of a jet moves
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _layers(self, tmp):
        for nm in ("uvr", "uvmode"):
            if tmp.faces.layers.int.get(nm) is None:
                tmp.faces.layers.int.new(nm)
        if tmp.loops.layers.uv.get("UVMap") is None:
            tmp.loops.layers.uv.new("UVMap")

    def add(self, tmp, m, smooth=False, uvrot=False, uvmode=0):
        """wo_lib's Part.add: every face of tmp gets material m (uvmode 0 = box-mapped metres, 3 = keep tmp's UVs)."""
        self._layers(tmp)
        idx = self.mi(m)
        lr = tmp.faces.layers.int["uvr"]
        lm = tmp.faces.layers.int["uvmode"]
        for f in tmp.faces:
            f.material_index = idx
            f.smooth = smooth
            f[lr] = 1 if uvrot else 0
            f[lm] = uvmode
        self._merge(tmp)

    def add_skin(self, tmp):
        """A skin bmesh (face layers side 1/2 and dark): the atlas on the skin, the cove paint on the slots."""
        self._layers(tmp)
        si = self.mi(SKIN)
        ci = self.mi(COVE)
        ls = tmp.faces.layers.int["side"]
        ld = tmp.faces.layers.int["dark"]
        lm = tmp.faces.layers.int["uvmode"]
        for f in tmp.faces:
            if f[ld]:
                f.material_index = ci
                f[lm] = 0
                f.smooth = False
            else:
                f.material_index = si
                f[lm] = 1 if f[ls] != 2 else 2
                f.smooth = True
        self._merge(tmp)

    def _merge(self, tmp):
        me = bpy.data.meshes.new("_tmp")
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def tris(self):
        return sum(len(f.verts) - 2 for f in self.bm.faces)

    def build(self):
        bm = self.bm
        if self.empty or len(bm.faces) == 0:
            ob = bpy.data.objects.new(self.name, None)
        else:
            bm.normal_update()
            uvl = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
            ou = W._hash01(self.name, "u") * 4.0
            ov = W._hash01(self.name, "v") * 4.0
            lr = bm.faces.layers.int.get("uvr")
            lm = bm.faces.layers.int.get("uvmode")
            for f in bm.faces:
                mode = f[lm] if lm is not None else 0
                if mode == 3:
                    continue
                if mode in (1, 2):
                    for lp in f.loops:
                        p = lp.vert.co
                        u, v = S.tex_uv(p.x, p.z, mode == 1)
                        lp[uvl].uv = (u, 1.0 - v)
                    continue
                n = f.normal
                ax = max(range(3), key=lambda k: abs(n[k]))
                rot = lr is not None and f[lr] == 1
                for lp in f.loops:
                    p = lp.vert.co
                    if ax == 0:
                        u, v = (-p.z if n.x > 0 else p.z), p.y
                    elif ax == 1:
                        u, v = p.x, (p.z if n.y > 0 else -p.z)
                    else:
                        u, v = (p.x if n.z > 0 else -p.x), p.y
                    if rot:
                        u, v = v, u
                    lp[uvl].uv = (u + ou, v + ov)
            for e in bm.edges:
                if len(e.link_faces) == 2:
                    a = e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0)
                    e.smooth = math.degrees(a) < W.SHARP_DEG
                else:
                    e.smooth = False
            STATS[self.name] = self.tris()
            bm.transform(self.xf.inverted())
            bm.transform(W.G2B)
            me = bpy.data.meshes.new(self.name)
            bm.to_mesh(me)
            for m in self.mats:
                me.materials.append(material(m))
            ob = bpy.data.objects.new(self.name, me)
        bm.free()
        bpy.context.scene.collection.objects.link(ob)
        rel = self.xf if self.parent is None else self.parent.xf.inverted() @ self.xf
        if self.parent is not None:
            ob.parent = self.parent.obj
            ob.matrix_parent_inverse = Matrix.Identity(4)
        ob.matrix_basis = W.G2B @ rel @ W.G2B.inverted()
        self.obj = ob
        for c in self.children:
            c.build()
        return ob


NODES = []


def anchor(name, pos):
    ob = bpy.data.objects.new(name, None)
    ob.location = W.G2B @ Vector(pos)
    bpy.context.scene.collection.objects.link(ob)
    ANCHORS[name] = [round(v, 3) for v in pos]
    return ob


ANCHORS = {}


# ================================================================== materials

def _img(name):
    path = os.path.join(TEX_DIR, name + ".png")
    im = bpy.data.images.load(path, check_existing=True)
    im.name = name
    return im


def material(name):
    if name == SKIN:
        return _tex_mat(SKIN, "ho229_skin_albedo", "ho229_skin_orm", "ho229_skin_normal")
    if name == DIALS:
        return _tex_mat(DIALS, "ho229_dials", None, None, rough=0.35)
    if name == RETICLE:
        return _tex_mat(RETICLE, "ho229_reticle", None, None, rough=0.2)
    return W.mat(name)


def _tex_mat(name, albedo, orm, normal, rough=0.6):
    m = bpy.data.materials.get(name)
    if m is not None:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = _img(albedo)
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    if name == RETICLE:
        nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    if orm:
        to = nt.nodes.new("ShaderNodeTexImage")
        to.image = _img(orm)
        to.image.colorspace_settings.name = "Non-Color"
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(to.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    if normal:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = _img(normal)
        tn.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 1.0
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


# ================================================================== the skin

def stations(level):
    if level == 0:
        xs = [i * 0.1 for i in range(13)]                                   # the nose, the hump, the cockpit
        xs += [1.2 + i * (6.4 / 20.0) for i in range(1, 21)]                # 1.2 .. 7.6
        xs += [7.6 + i * 0.1 for i in range(1, 9)]                          # the rounded tip
    elif level == 1:
        xs = [0.0, 0.25, 0.5, 0.8, 1.2, 1.7, 2.2, 3.0, 3.9, 4.8, 5.6, 6.4, 7.1, 7.7, 8.1, 8.4]
    else:
        xs = [0.0, 0.9, 2.2, 4.0, 5.6, 7.4, 8.4]
    xs = sorted(set(round(x, 4) for x in xs))
    return [-x for x in reversed(xs[1:])] + xs


def wing_bm(level):
    """The lofted wing: stations both sides, a cosine-spaced chord, top and bottom skins, closed tips. Face layers:
    side (1 upper / 2 lower), dark (0)."""
    nc = {0: 30, 1: 13, 2: 6}[level]
    bm = bmesh.new()
    ls = bm.faces.layers.int.new("side")
    bm.faces.layers.int.new("dark")
    ts = [0.5 * (1.0 - math.cos(math.pi * k / nc)) for k in range(nc + 1)]
    rings = []
    for x in stations(level):
        ring = []
        for t in reversed(ts):
            ring.append(bm.verts.new(S.surface(x, t, True)))
        for t in ts[1:-1]:
            ring.append(bm.verts.new(S.surface(x, t, False)))
        rings.append(ring)
    n = len(rings[0])
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(n):
            k1 = (k + 1) % n
            f = bm.faces.new((a[k], a[k1], b[k1], b[k]))
            f[ls] = 1 if k < nc else 2
    for r in (rings[0], rings[-1]):
        f = bm.faces.new(list(reversed(r)) if r is rings[0] else r)
        f[ls] = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _xz(v):
    return (v.co.x, v.co.z)


def _side(bm):
    return bm.faces.layers.int["side"]


def bisect(bm, faces, co, no):
    if not faces:
        return
    edges, verts = set(), set()
    for f in faces:
        edges.update(f.edges)
        verts.update(f.verts)
    bmesh.ops.bisect_plane(bm, geom=list(verts) + list(edges) + list(faces), dist=1e-6,
                           plane_co=Vector(co), plane_no=Vector(no))


def inside_planes(c, planes, eps=0.0):
    for (px, pz, nx, nz) in planes:
        if (c.x - px) * nx + (c.z - pz) * nz < eps:
            return False
    return True


def poly_planes(pts):
    """Inward half-planes of a convex polygon [(x, z), ...] (any winding): (px, pz, nx, nz)."""
    cx = sum(p[0] for p in pts) / len(pts)
    cz = sum(p[1] for p in pts) / len(pts)
    out = []
    for i in range(len(pts)):
        (x0, z0), (x1, z1) = pts[i], pts[(i + 1) % len(pts)]
        nx, nz = -(z1 - z0), (x1 - x0)
        L = math.hypot(nx, nz)
        nx, nz = nx / L, nz / L
        if (cx - x0) * nx + (cz - z0) * nz < 0:
            nx, nz = -nx, -nz
        out.append((x0, z0, nx, nz))
    return out


def cut(bm, planes, side, bbox):
    """Bisects the faces of `side` (1, 2 or 0 = both) inside bbox (x0, x1, z0, z1) along every plane and returns the
    faces inside all of them."""
    ls = _side(bm)

    def region():
        out = []
        for f in bm.faces:
            if side and f[ls] != side:
                continue
            c = f.calc_center_median()
            if bbox[0] <= c.x <= bbox[1] and bbox[2] <= c.z <= bbox[3]:
                out.append(f)
        return out
    for (px, pz, nx, nz) in planes:
        bisect(bm, region(), (px, 0.0, pz), (nx, 0.0, nz))
    return [f for f in region() if inside_planes(f.calc_center_median(), planes, 1e-5)]


def extract(bm, faces):
    """A new bmesh with copies of `faces` (all layers kept); the faces are deleted from bm."""
    bm.faces.index_update()
    keep = set(f.index for f in faces)
    nb = bm.copy()
    nb.faces.ensure_lookup_table()
    drop = [f for f in nb.faces if f.index not in keep]
    bmesh.ops.delete(nb, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=list(faces), context="FACES")
    return nb


def bbox_of(pts, pad=0.3):
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    return (min(xs) - pad, max(xs) + pad, min(zs) - pad, max(zs) + pad)


def boundary_verts(bm):
    return [v for v in bm.verts if any(len(e.link_faces) == 1 for e in v.link_edges)]


def close_slot(bm, h0, h1, x_ends, dark_tag=True):
    """Closes a slot cut out of both skins aft of a hinge line h0 -> h1 ((x, z) points) between the stations in x_ends:
    a strip between the upper and lower hinge chains, a cap at each end. Returns the new faces."""
    ls = _side(bm)
    ld = bm.faces.layers.int["dark"]
    hx, hz = h1[0] - h0[0], h1[1] - h0[1]
    L = math.hypot(hx, hz)
    nx, nz = -hz / L, hx / L      # the hinge line's normal (sign: toward the aft side)
    xmin, xmax = min(x_ends) - 1e-4, max(x_ends) + 1e-4
    if nz < 0:
        nx, nz = -nx, -nz
    bv = boundary_verts(bm)

    def hd(v):
        return (v.co.x - h0[0]) * nx + (v.co.z - h0[1]) * nz
    hinge = [v for v in bv if abs(hd(v)) < 2e-4 and xmin <= v.co.x <= xmax]
    up = sorted([v for v in hinge if v.co.y > S.mid_y(v.co.x)], key=lambda v: v.co.x)
    dn = sorted([v for v in hinge if v.co.y <= S.mid_y(v.co.x)], key=lambda v: v.co.x)
    new = []
    i = j = 0
    while i < len(up) - 1 or j < len(dn) - 1:
        if j >= len(dn) - 1 or (i < len(up) - 1 and up[i + 1].co.x <= dn[j + 1].co.x):
            tri = (up[i], up[i + 1], dn[j])
            i += 1
        else:
            tri = (up[i], dn[j + 1], dn[j])
            j += 1
        try:
            new.append(bm.faces.new(tri))
        except ValueError:
            pass
    for xe in x_ends:
        chain = [v for v in bv if abs(v.co.x - xe) < 2e-4 and hd(v) > -2e-4]
        top = sorted([v for v in chain if v.co.y > S.mid_y(xe) + 1e-4], key=lambda v: v.co.z)
        bot = sorted([v for v in chain if v.co.y <= S.mid_y(xe) + 1e-4], key=lambda v: -v.co.z)
        loop = top + bot
        if len(loop) >= 3:
            try:
                new.append(bm.faces.new(loop))
            except ValueError:
                pass
    for f in new:
        f[ls] = 1
        f[ld] = 1 if dark_tag else 0
    return new


def solidify(bm, thick):
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)


def mirror_pts(pts, s):
    return [(p[0] * s, p[1]) for p in pts]


def plate_pts(s, x0, x1, t0, t1):
    return [(s * x0, S.hinge_z(x0, t0)), (s * x1, S.hinge_z(x1, t0)), (s * x1, S.hinge_z(x1, t1)), (s * x0, S.hinge_z(x0, t1))]


def well(node, pts, side, depth, m, top=None):
    """An open box behind a hole in a skin (pts in xz, the hole's corners), `depth` into the wing (or up to `top`)."""
    tmp = bmesh.new()
    vs_o, vs_i = [], []
    for (x, z) in pts:
        y = S.upper_y(x, z) if side == 1 else S.lower_y(x, z)
        y_in = (y - depth) if side == 1 else (top if top is not None else y + depth)
        y_edge = y + (0.004 if side == 1 else -0.004)
        vs_o.append(tmp.verts.new((x, y_edge, z)))
        vs_i.append(tmp.verts.new((x, y_in, z)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new((vs_o[i], vs_o[j], vs_i[j], vs_i[i]))
    bottom = tmp.faces.new(vs_i)
    cx = sum(p[0] for p in pts) / n
    cz = sum(p[1] for p in pts) / n
    tmp.normal_update()
    for f in tmp.faces:      # we look into it: the walls face the middle, the bottom faces the opening
        c = f.calc_center_median()
        want = Vector((0.0, -1.0 if side == 2 else 1.0, 0.0)) if f is bottom else Vector((cx - c.x, 0.0, cz - c.z))
        if f.normal.dot(want) < 0:
            f.normal_flip()
    node.add(tmp, m, False)


def skin_build(level):
    """The skin with every cut-out (level 0), split into the centre and the two outer panels. Returns
    (centre_bm, outer {s: bm}, pieces {name: (bm, kind, data)})."""
    bm = wing_bm(level)
    pieces = {}
    if level == 0:
        for s in (-1.0, 1.0):
            sn = "R" if s > 0 else "L"
            # elevons: both skins aft of the hinge
            for nm, (x0, x1, th) in S.ELEVONS.items():
                h0 = (s * x0, S.hinge_z(x0, th))
                h1 = (s * x1, S.hinge_z(x1, th))
                hp = poly_planes([h0, h1, (s * x1, S.te_z(x1) + 0.4), (s * x0, S.te_z(x0) + 0.4)])
                faces = cut(bm, hp, 0, bbox_of([h0, h1, (s * x1, S.te_z(x1)), (s * x0, S.te_z(x0))]))
                pc = extract(bm, faces)
                close_slot(bm, h0, h1, [s * x0, s * x1], True)
                close_slot(pc, h0, h1, [s * x0, s * x1], False)
                bmesh.ops.recalc_face_normals(pc, faces=pc.faces)
                _shrink(pc, s * x0, s * x1, h0, h1)
                pieces["%s_%s" % (nm, sn)] = (pc, "elevon", (h0, h1))
            # plates: flaps and airbrakes (the lower skin), the drag rudders (both skins)
            for nm, spec, skins in (("Flap", S.FLAP, (2,)), ("Airbrake", S.AIRBRAKE, (2,)), ("DragRudder", S.DRAG_RUDDER + (None,), (1, 2))):
                x0, x1, t0, t1 = spec[:4]
                pts = plate_pts(s, x0, x1, t0, t1)
                for sk in skins:
                    faces = cut(bm, poly_planes(pts), sk, bbox_of(pts))
                    pc = extract(bm, faces)
                    _shrink_plate(pc, pts)
                    solidify(pc, 0.012)
                    tag = nm + ("_U" if sk == 1 and nm == "DragRudder" else "_D" if nm == "DragRudder" else "") + "_" + sn
                    pieces[tag] = (pc, "plate", (pts, sk))
            # the main gear's bay
            bx, bw, bz0, bz1, dz = S.MAIN_BAY
            pts = [(s * bx - bw, bz0), (s * bx + bw, bz0), (s * bx + bw, bz1), (s * bx - bw, bz1)]
            faces = cut(bm, poly_planes(pts), 2, bbox_of(pts))
            pc = extract(bm, faces)
            pieces["Bay_M_" + sn] = (pc, "bay", (pts, s * bx, bw, bz0, dz))
        bx, bw, bz0, bz1, dz = S.NOSE_BAY
        pts = [(bx - bw, bz0), (bx + bw, bz0), (bx + bw, bz1), (bx - bw, bz1)]
        faces = cut(bm, poly_planes(pts), 2, bbox_of(pts))
        pieces["Bay_N"] = (extract(bm, faces), "bay", (pts, bx, bw, bz0, dz))
        # the cockpit's opening (a 24-gon inside the canopy's foot)
        c = S.COCKPIT
        ell = [(math.sin(a) * c["a"], c["z"] + math.cos(a) * c["b"]) for a in [math.tau * k / 24 for k in range(24)]]
        faces = cut(bm, poly_planes(ell), 1, bbox_of(ell))
        extract(bm, faces).free()
        COCKPIT_POLY.extend(ell)
        # the ducts: the leading edge's skin inside each intake's cowl goes (else it shows down the intake)
        for sd in (-1.0, 1.0):
            ex = sd * S.ENGINE_X
            ey = S.mid_y(ex) - 0.05
            zl = S.le_z(ex) - 0.16
            inside = []
            for f in bm.faces:
                c = f.calc_center_median()
                if c.z < zl + 0.9 and ((c.x - ex) / (0.38 * 1.06)) ** 2 + ((c.y - ey) / (0.38 * 0.86)) ** 2 < 1.0:
                    inside.append(f)
            if inside:
                bmesh.ops.delete(bm, geom=inside, context="FACES")
    # split off the outer panels
    outer = {}
    ls = _side(bm)
    for s in (-1.0, 1.0):
        xs = s * S.OUTER_SPLIT
        bisect(bm, [f for f in bm.faces if abs(f.calc_center_median().x - xs) < 0.6], (xs, 0.0, 0.0), (1.0, 0.0, 0.0))
        faces = [f for f in bm.faces if f.calc_center_median().x * s > S.OUTER_SPLIT]
        outer[s] = extract(bm, faces)
    for b in [bm] + list(outer.values()):
        b.normal_update()
    _ = ls
    return bm, outer, pieces


COCKPIT_POLY = []


def _shrink(pc, xa, xb, h0, h1, gap=0.012):
    """Opens a seam round a cut piece: its ends move in by `gap`, its hinge edge back by `gap`."""
    hx, hz = h1[0] - h0[0], h1[1] - h0[1]
    L = math.hypot(hx, hz)
    nx, nz = -hz / L, hx / L
    if nz < 0:
        nx, nz = -nx, -nz
    lo, hi = min(xa, xb), max(xa, xb)
    for v in pc.verts:
        if abs(v.co.x - lo) < 2e-4:
            v.co.x += gap
        elif abs(v.co.x - hi) < 2e-4:
            v.co.x -= gap
        d = (v.co.x - h0[0]) * nx + (v.co.z - h0[1]) * nz
        if abs(d) < 3e-3:
            v.co.x += nx * gap
            v.co.z += nz * gap


def _shrink_plate(pc, pts, gap=0.01):
    cx = sum(p[0] for p in pts) / 4.0
    cz = sum(p[1] for p in pts) / 4.0
    planes = poly_planes(pts)
    for v in pc.verts:
        for (px, pz, nx, nz) in planes:
            d = (v.co.x - px) * nx + (v.co.z - pz) * nz
            if d < gap:
                v.co.x += nx * (gap - d) * 0.999
                v.co.z += nz * (gap - d) * 0.999
    _ = (cx, cz)


def hinge_axis(h0, h1, aft_up=True):
    """A hinge's local X: along the hinge line, signed so that a positive rotation lifts the aft side."""
    a = Vector((h1[0] - h0[0], 0.0, h1[1] - h0[1])).normalized()
    r = Vector((-a.z, 0.0, a.x))
    if r.z < 0:
        r = -r            # r: from the hinge toward the aft side
    want = r.cross(Vector((0.0, 1.0, 0.0)))   # axis x r = up
    if a.dot(want) < 0:
        a = -a
    return a if aft_up else -a


# ================================================================== pieces of the airframe

def intake_cowl(node, s, level=0):
    """The intake: one solid cowl rolled from the duct inside, round a thick lip, back over the outside into the wing
    root (no gap between lip and skin), the duct dark down to the fan's face, a dark wall behind the fan. Plain paint
    outside (the atlas's planform projection would smear down the cowl's sides): the top colour above, the
    underside's below; worn bare metal on the lip; the duct dark."""
    x = s * S.ENGINE_X
    y = S.mid_y(x) - 0.05
    zl = S.le_z(x) - 0.16
    # the profile (radius, depth behind the lip's front) from deep in the duct, round the lip, back along the outside
    full = [(0.300, 0.66), (0.310, 0.45), (0.322, 0.22), (0.335, 0.07), (0.350, 0.012), (0.372, -0.012), (0.398, -0.006),
            (0.418, 0.03), (0.436, 0.12), (0.452, 0.3), (0.468, 0.55), (0.48, 0.85)]
    lite = [(0.305, 0.6), (0.33, 0.1), (0.372, -0.012), (0.42, 0.04), (0.455, 0.35), (0.48, 0.85)]
    tiny = [(0.33, 0.3), (0.37, -0.01), (0.44, 0.1), (0.48, 0.8)]
    prof = full if level == 0 else (lite if level == 1 else tiny)
    lip_lo, lip_hi = 0.335, 0.418
    segs = {0: 32, 1: 14, 2: 8}[level]
    sx, sy = 1.06, 0.86
    tmp = bmesh.new()
    rings = []
    for (r, d) in prof:
        rings.append([tmp.verts.new((x + math.cos(math.tau * k / segs) * r * sx, y + math.sin(math.tau * k / segs) * r * sy, zl + d))
                      for k in range(segs)])
    kinds = {}
    for i in range(len(prof) - 1):
        (r0, d0), (r1, d1) = prof[i], prof[i + 1]
        nr, nd = (d1 - d0), -(r1 - r0)        # the profile's outward normal in (radius, depth)
        rm = 0.5 * (r0 + r1)
        kind = "duct" if rm < lip_lo else ("lip" if rm <= lip_hi else "out")
        for k in range(segs):
            k1 = (k + 1) % segs
            f = tmp.faces.new((rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]))
            c = f.calc_center_median()
            radial = Vector((c.x - x, c.y - y, 0.0))
            radial = radial.normalized() if radial.length > 1e-6 else Vector((1.0, 0.0, 0.0))
            want = radial * nr + Vector((0.0, 0.0, 1.0)) * nd
            f.normal_update()
            if f.normal.dot(want) < 0:
                f.normal_flip()
            kinds[f] = (kind, c.y <= y)
    groups = {"duct": [], "lip": [], "top": [], "under": []}
    for f, (kind, low) in kinds.items():
        groups[kind if kind != "out" else ("under" if low else "top")].append(f)
    mats = {"duct": DUCT, "lip": ("mats_steel" if level == 0 else COWL_TOP), "top": COWL_TOP, "under": COWL_UNDER}
    for g in ("duct", "lip", "under"):
        if groups[g]:
            node.add(extract(tmp, groups[g]), mats[g], True)
    node.add(tmp, COWL_TOP, True)
    # the wall behind the fan (seen down the intake with the engine out)
    W.cyl(node, (x, y, zl + prof[0][1] + 0.01), prof[0][0] * 1.02, 0.02, DUCT, axis="z", segs=segs, smooth=False)


def blister(node, s, upper, level=0):
    """The fairing over a turbojet's casing toward the trailing edge, on the top (upper) or the underside."""
    x = s * S.ENGINE_X
    y = S.mid_y(x) - 0.05
    z0 = 0.6 if upper else 1.0
    z1 = S.te_z(x) - 0.02
    nz = 9 if level == 0 else 4
    segs = 14 if level == 0 else 6
    tmp = bmesh.new()
    rings = []
    for i in range(nz + 1):
        z = z0 + (z1 - z0) * i / nz
        u = i / nz
        R = 0.4 * min(1.0, u * 2.2 + 0.15)
        ring = []
        for k in range(segs + 1):
            a = math.radians(15 + 150 * k / segs)
            if not upper:
                a = -a
            px = x + math.cos(a) * R * 1.05
            py = y + math.sin(a) * R
            sky = S.upper_y(px, z) if upper else S.lower_y(px, z)
            py = max(py, sky - 0.03) if upper else min(py, sky + 0.03)
            ring.append(tmp.verts.new((px, py, z)))
        rings.append(ring)
    for i in range(nz):
        for k in range(segs):
            tmp.faces.new((rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    for f in tmp.faces:
        if (f.normal.y < 0) == upper:
            f.normal_flip()
    ls = tmp.faces.layers.int.new("side")
    tmp.faces.layers.int.new("dark")
    for f in tmp.faces:
        f[ls] = 1 if upper else 2
    node.add_skin(tmp)


def guns(node):
    for s in (-1.0, 1.0):
        gx = s * S.GUN_X
        y = S.mid_y(gx) - 0.02
        z = S.le_z(gx)
        W.cyl(node, (gx, y, z - 0.01), 0.055, 0.12, DARK, axis="z", segs=12)
        W.cyl(node, (gx, y, z - 0.12), 0.03, 0.22, STEEL, axis="z", segs=10)
        W.cyl(node, (gx, y, z - 0.235), 0.036, 0.03, BLACK, axis="z", segs=10)
    # the pitot on the port leading edge
    W.cyl(node, (-6.2, S.mid_y(-6.2), S.le_z(-6.2) - 0.35), 0.011, 0.75, STEEL, axis="z", segs=6)
    W.cyl(node, (-6.2, S.mid_y(-6.2), S.le_z(-6.2) - 0.05), 0.022, 0.1, STEEL, axis="z", r2=0.012, segs=8)


def racks(node):
    """The bomb racks under the outer centre section, with their sway braces."""
    for s in (-1.0, 1.0):
        x, z = s * 3.2, 0.6
        y = S.lower_y(x, z)
        W.box(node, (x - 0.07, y - 0.13, z - 0.55), (x + 0.07, y + 0.02, z + 0.55), BLACK, 0.012)
        for dz in (-0.35, 0.35):
            for dx in (-0.12, 0.12):
                W.strut(node, (x + dx * 0.4, y - 0.1, z + dz), (x + dx, y - 0.2, z + dz), 0.025, STEEL)


def tub(node):
    """The cockpit tub under the opening: its walls down to the floor, the floor; interior grey."""
    tmp = bmesh.new()
    top, bot = [], []
    floor_y = 1.08
    for (x, z) in COCKPIT_POLY:
        top.append(tmp.verts.new((x, S.upper_y(x, z) + 0.01, z)))
        bot.append(tmp.verts.new((x * 0.86, floor_y, S.COCKPIT["z"] + (z - S.COCKPIT["z"]) * 0.9)))
    n = len(top)
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new((top[i], top[j], bot[j], bot[i]))
    floor = tmp.faces.new(bot)
    tmp.normal_update()
    for f in tmp.faces:
        c = f.calc_center_median()
        want = Vector((0.0, 1.0, 0.0)) if f is floor else Vector((-c.x, 0.0, S.COCKPIT["z"] - c.z))
        if f.normal.dot(want) < 0:
            f.normal_flip()
    node.add(tmp, INTERIOR, False)


# ================================================================== the cockpit

PANEL_TILT = math.radians(14.0)
PANEL_N = Vector((0.0, math.sin(PANEL_TILT), math.cos(PANEL_TILT)))     # the face's normal (toward the pilot, up)
PANEL_U = Vector((0.0, math.cos(PANEL_TILT), -math.sin(PANEL_TILT)))    # the face's "up"
PANEL_C = Vector((0.0, 2.115, -1.75))
# [name, atlas cell, x, row offset up, radius, needles]
DIAL_LAYOUT = [
    ("ias", 0, -0.2, 0.075, 0.043, ["Needle_ias"]),
    ("turn", 2, 0.0, 0.075, 0.043, ["Needle_turn", "Ball_slip"]),
    ("alt", 1, 0.2, 0.075, 0.043, ["Needle_alt", "Needle_alt_km"]),
    ("rpm_l", 4, -0.235, -0.03, 0.036, ["Needle_rpm_l"]),
    ("fuel", 3, -0.085, -0.03, 0.036, ["Needle_fuel"]),
    ("clock", 5, 0.085, -0.03, 0.036, []),
    ("rpm_r", 4, 0.235, -0.03, 0.036, ["Needle_rpm_r"]),
]
DIALS_OUT = {}


def panel_point(dx, du, dn=0.0):
    return PANEL_C + Vector((dx, 0.0, 0.0)) + PANEL_U * du + PANEL_N * dn


def disc_uv(node, centre, R, cell, segs=24):
    """A dial face: a disc in the panel plane with its UVs in the dial atlas's cell."""
    tmp = bmesh.new()
    uvl = tmp.loops.layers.uv.new("UVMap")
    col, row = cell % 4, cell // 4
    c = tmp.verts.new(centre)
    ring = []
    for k in range(segs):
        a = math.tau * k / segs
        p = centre + Vector((math.sin(a) * R, 0, 0)) + PANEL_U * (math.cos(a) * R)
        ring.append((tmp.verts.new(p), math.sin(a), math.cos(a)))
    for k in range(segs):
        v0, s0, c0 = ring[k]
        v1, s1, c1 = ring[(k + 1) % segs]
        f = tmp.faces.new((c, v1, v0))
        for lp in f.loops:
            if lp.vert is c:
                du, dv = 0.0, 0.0
            elif lp.vert is v0:
                du, dv = s0, c0
            else:
                du, dv = s1, c1
            u = (col + 0.5 + du * 0.49) / 4.0
            vi = (row + 0.5 - dv * 0.49) / 2.0
            lp[uvl].uv = (u, 1.0 - vi)
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    for f in tmp.faces:
        if f.normal.dot(PANEL_N) < 0:
            f.normal_flip()
    node.add(tmp, DIALS, False, uvmode=3)


def needle(parent, name, centre, length, width, m="mats_cream", tail=0.25):
    nd = Node(name, centre + PANEL_N * 0.006, (1.0, 0.0, 0.0), tuple(PANEL_U), parent)
    tmp = bmesh.new()
    pts = [(-width * 0.5, -length * tail), (width * 0.5, -length * tail), (width * 0.18, length), (-width * 0.18, length)]
    lo = [tmp.verts.new(centre + PANEL_N * 0.004 + Vector((px, 0, 0)) + PANEL_U * pu) for (px, pu) in pts]
    hi = [tmp.verts.new(centre + PANEL_N * 0.008 + Vector((px, 0, 0)) + PANEL_U * pu) for (px, pu) in pts]
    tmp.faces.new(lo)
    tmp.faces.new(list(reversed(hi)))
    for i in range(4):
        j = (i + 1) % 4
        tmp.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    nd.add(tmp, m, False)
    W.cyl(nd, centre + PANEL_N * 0.009, width * 0.9, 0.006, BLACK, rot=_panel_rot(), segs=10)
    return nd


def _panel_rot():
    """Godot euler (degrees) that turns a local-Y cylinder to the panel's normal."""
    return (90.0 - math.degrees(PANEL_TILT), 0.0, 0.0)


def cabin_trim(ck, top):
    """Close-up leather piping, worn dial bezels, trim screws and stitched harness fittings."""
    for _, _, x, u, radius, _ in DIAL_LAYOUT:
        # A raised machined lip with a rolled inner edge. Keep the glass clear for the moving hands.
        lip = bmesh.new()
        rings = []
        for r, h in ((radius + .008, .006), (radius + .006, .012), (radius + .001, .010)):
            rings.append([lip.verts.new(panel_point(x + r * math.cos(a), u + r * math.sin(a), h))
                          for a in (i * math.tau / 20 for i in range(20))])
        for outside, inside in zip(rings, rings[1:]):
            for i in range(len(outside)):
                lip.faces.new([outside[i-1], outside[i], inside[i], inside[i-1]])
        ck.add(lip, CHROME, True)
    for x in (-.28, -.10, .10, .28):
        for u in (-.097, .108):
            W.cyl(ck, panel_point(x, u, .003), .007, .007, STEEL, rot=_panel_rot(), segs=6)
    W.tube(ck, [(-.279, top.y + .021, top.z + .029), (-.25, top.y + .037, top.z + .033),
                (.25, top.y + .037, top.z + .033), (.279, top.y + .021, top.z + .029)], .006, LEATHER, segs=6)
    for s in (-1, 1):
        # Brace the headrest armour to the chair, behind each harness guide.
        W.obox(ck, (s*.095, 2.274, -.702), (.039, .185, .036), STEEL, rot=(-10, 0, 0), bevel=0)
        # A row of shallow slats catches the sky between the main dials.
        for i in range(5):
            W.obox(ck, panel_point(.10 * s, .035 + .013 * i, .005), (.055, .006, .01),
                   INTERIOR, rot=(-14, 0, 0), bevel=0)
        # Harness buckles follow the seat back. Padded bolsters are visible through the open hood.
        W.obox(ck, (s * .09, 2.09, -.803), (.067, .066, .013), STEEL, rot=(-10, 0, 0), bevel=0)
        W.obox(ck, (s * .09, 2.09, -.813), (.046, .04, .008), "lib_canvas", rot=(-10, 0, 0), bevel=0)
        W.obox(ck, (s * .158, 1.939, -.836), (.047, .485, .054), LEATHER, rot=(-10, 0, 0), bevel=.012)
        # Saddle leather around the upper side of the cockpit. Keep the eye and canopy path clear.
        W.tube(ck, [(s * .29, 2.12, -1.73), (s * .385, 2.13, -1.40), (s * .39, 2.13, -1.04),
                    (s * .353, 2.115, -.77)], .019, LEATHER, segs=6)
        for i in range(4):
            W.obox(ck, (s * .296, 1.36 + i * .061, -1.2), (.065, .017, .25), BLACK, bevel=0)
        # Feed insulated looms into the lower switch boxes and along the consoles.
        W.obox(ck, (s * .239, 1.912, -1.715), (.106, .18, .113), BLACK, bevel=.01)
        for k, wire in enumerate((RUBBER, "mats_copper", RUBBER)):
            dx = .014 * k
            W.tube(ck, [(s*(.135 + dx), 2.01, -1.745), (s*(.13 + dx), 1.91, -1.727),
                        (s*(.151 + dx), 1.872 + dx, -1.705), (s*.205, 1.872 + dx, -1.705)],
                   .0055, wire, segs=5, caps=False)
            W.tube(ck, [(s*.267, 1.86, -1.731 + dx), (s*.31, 1.846, -1.623 + dx),
                        (s*.351, 1.851 - dx, -1.434), (s*.379, 1.803 - dx, -1.241),
                        (s*.343, 1.73, -1.121 + dx), (s*.32, 1.594, -1.115 + dx)],
                   .007, wire, segs=5, caps=False)
            W.cyl(ck, (s*(.208 + k*.031), 1.94, -1.654), .011, .017,
                  ("mats_red_paint", "mats_brass", "mats_cream")[k], axis="z", segs=8)
            W.cyl(ck, (s*(.208 + k*.031), 1.885, -1.645), .005, .032, CHROME,
                  rot=(73 + k*13, 0, 0), segs=6)
        # Lap strap, shoulder strap extending over the headrest stay, and its guide.
        W.obox(ck, (s*.09, 2.224, -.776), (.05, .137, .009), "lib_canvas", rot=(-10, 0, 0), bevel=0)
        W.obox(ck, (s*.09, 2.244, -.785), (.064, .011, .015), CHROME, bevel=0)
        W.obox(ck, (s*.143, 1.736, -.974), (.053, .014, .206), "lib_canvas", rot=(0, s*25, 0), bevel=0)
        W.obox(ck, (s*.108, 1.749, -1.048), (.068, .018, .037), STEEL, rot=(0, s*25, 0), bevel=0)
    W.obox(ck, (0, 2.403, -.714), (.256, .225, .069), LEATHER, rot=(-8, 0, 0), bevel=.029)


def cockpit(air):
    ck = Node("Cockpit", PANEL_C, parent=air)
    tub(ck)
    zc = S.COCKPIT["z"]
    # the seat: pan, back, headrest armour, the harness's straps lying on it
    W.box(ck, (-0.21, 1.55, -1.12), (0.21, 1.66, -0.78), INTERIOR, 0.02)
    W.box(ck, (-0.19, 1.66, -1.08), (0.19, 1.72, -0.8), LEATHER, 0.02)
    W.obox(ck, (0.0, 1.98, -0.76), (0.42, 0.62, 0.05), INTERIOR, rot=(-10.0, 0, 0), bevel=0.012)
    W.obox(ck, (0.0, 1.95, -0.795), (0.34, 0.5, 0.04), LEATHER, rot=(-10.0, 0, 0), bevel=0.015)
    W.obox(ck, (0.0, 2.4, -0.68), (0.32, 0.3, 0.035), "mats_steel", rot=(-8.0, 0, 0), bevel=0.01)
    for sx in (-0.09, 0.09):
        W.obox(ck, (sx, 1.98, -0.818), (0.05, 0.58, 0.008), "lib_canvas", rot=(-10.0, 0, 0), bevel=0.0)
    W.box(ck, (-0.05, 1.42, -1.1), (0.05, 1.55, -0.95), INTERIOR, 0.01)
    # side consoles
    W.box(ck, (-0.4, 1.3, -1.95), (-0.27, 1.6, -0.82), INTERIOR, 0.015)
    W.box(ck, (0.27, 1.3, -1.95), (0.4, 1.6, -0.82), INTERIOR, 0.015)
    for k in range(4):
        W.cyl(ck, (0.335, 1.61, -1.7 + k * 0.17), 0.018, 0.03, BLACK, segs=10)
        W.cyl(ck, (0.3, 1.61, -1.62 + k * 0.17), 0.008, 0.05, "mats_chrome", segs=6)
    W.box(ck, (-0.39, 1.6, -1.6), (-0.28, 1.66, -1.05), BLACK, 0.01)   # the throttle quadrant's box
    # the pedals (the drag rudders')
    for sx in (-0.13, 0.13):
        W.obox(ck, (sx, 1.3, -1.83), (.099, .18, .03), STEEL, rot=(-25, 0, 0), bevel=.006)
        W.strut(ck, (sx, 1.085, -1.74), (sx, 1.26, -1.816), .025, STEEL)
        for y in (-.054, -.018, .018, .054):
            W.obox(ck, (sx, 1.308 + y, -1.813 - y*.466), (.094, .013, .01), RUBBER, rot=(-25, 0, 0), bevel=0)
    # the instrument panel: its slab, the coaming above it, the dials
    tmp = bmesh.new()
    w2, h0, h1 = 0.302, -0.115, 0.135
    corners = [(-w2, h0), (w2, h0), (w2, h1), (-w2, h1)]
    front = [tmp.verts.new(panel_point(x, u, 0.0)) for (x, u) in corners]
    back = [tmp.verts.new(panel_point(x, u, -0.03)) for (x, u) in corners]
    tmp.faces.new(front)
    tmp.faces.new(list(reversed(back)))
    for i in range(4):
        j = (i + 1) % 4
        tmp.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    ck.add(tmp, BLACK, False)
    top = panel_point(0.0, h1, 0.0)
    cabin_trim(ck, top)
    W.box(ck, (-.275, top.y - .005, top.z - .116), (.275, top.y + .045, top.z + .046), "lib_leather__3b3129", 0.02)
    for (nm, cell, x, du, R, needles) in DIAL_LAYOUT:
        c = panel_point(x, du, 0.002)
        disc_uv(ck, c, R, cell)
        DIALS_OUT[nm] = [round(v, 4) for v in c]
        for nn in needles:
            if nn == "Ball_slip":
                b = Node(nn, c + PANEL_N * 0.006, (1.0, 0.0, 0.0), tuple(PANEL_U), ck)
                W.sphere(b, c - PANEL_U * (R * 0.62) + PANEL_N * 0.01, 0.013, BLACK, segs=8, rings=5)
            elif nn == "Needle_alt_km":
                needle(ck, nn, c, R * 0.5, 0.008)
            else:
                needle(ck, nn, c, R * 0.82, 0.006)
    # the reflector sight on the coaming: its body, the reflector glass, the glow (Reticle)
    sy = top.y + 0.045
    sz = top.z - 0.06
    W.box(ck, (-0.045, sy, sz - 0.08), (0.045, sy + 0.07, sz + 0.06), BLACK, 0.01)
    W.cyl(ck, (0, sy + .035, sz + .065), .023, .022, CHROME, axis="z", segs=14)
    W.cyl(ck, (0, sy + .035, sz + .076), .02, .008, RUBBER, axis="z", segs=14)
    W.obox(ck, (0, sy + .048, sz + .080), (.002, .014, .001), "mats_cream", bevel=0)
    gy, gz = sy + 0.13, sz - 0.02
    W.obox(ck, (0.0, gy, gz), (0.1, 0.11, 0.004), GLASS, rot=(38.0, 0, 0), bevel=0.0)
    for sx in (-0.052, 0.052):
        W.obox(ck, (sx, gy - 0.02, gz - 0.01), (0.008, 0.14, 0.012), BLACK, rot=(38.0, 0, 0), bevel=0.0)
    ret = Node("Reticle", (0.0, gy, gz), parent=ck)
    rq = bmesh.new()
    uvr = rq.loops.layers.uv.new("UVMap")
    hw = 0.04
    rot = Matrix.Rotation(math.radians(38.0), 4, "X")
    corners = [(-hw, -hw, 0, 0), (hw, -hw, 1, 0), (hw, hw, 1, 1), (-hw, hw, 0, 1)]
    vs = [rq.verts.new(Vector((0.0, gy, gz + 0.004)) + (rot @ Vector((x, y, 0.0)))) for (x, y, _u, _v) in corners]
    f = rq.faces.new(vs)
    for lp, (_x, _y, u, v) in zip(f.loops, corners):
        lp[uvr].uv = (u, v)
    if f.normal.z < 0:
        f.normal_flip()
    ret.add(rq, RETICLE, False, uvmode=3)
    anchor("Gunsight", (0.0, gy, gz))
    # the stick (pivot in the floor) and the two throttle levers
    st = Node("Stick", (0.0, 1.13, -1.45), parent=ck)
    W.cyl(st, (0.0, 1.16, -1.45), 0.06, 0.07, "lib_leather", r2=0.03, segs=12)
    W.cyl(st, (0.0, 1.45, -1.45), 0.014, 0.6, STEEL, segs=8)
    W.obox(st, (0.0, 1.77, -1.45), (0.045, 0.11, 0.04), BLACK, bevel=0.012)
    W.cyl(st, (.009, 1.827, -1.453), .009, .018, "mats_red_paint", segs=8)
    W.cyl(st, (0, 1.792, -1.45), .024, .013, CHROME, segs=9)
    W.tube(st, [(0, 1.8, -1.46), (0, 1.779, -1.50), (0, 1.744, -1.49), (0, 1.736, -1.463)], .006, STEEL, segs=5)
    for i, nm in enumerate(("Throttle_L", "Throttle_R")):
        x = -0.36 + i * 0.05
        th = Node(nm, (x, 1.66, -1.33), parent=ck)
        W.box(th, (x - 0.008, 1.66, -1.342), (x + 0.008, 1.8, -1.318), STEEL, 0.003)
        W.sphere(th, (x, 1.81, -1.33), .024, BLACK if i == 0 else "mats_red_paint", segs=9, rings=6)
        W.cyl(th, (x, 1.812, -1.33), .025, .009, CHROME, segs=9, caps=False)
    _ = zc
    return ck


# ================================================================== the canopy

# The glazing and its landing surfaces share one longitudinal parameter t.
# The crown is forward of centre, with a longer taper behind the pilot.
def edge(t, side, expand=0.0, lift=0.0):
    arc = math.sqrt(max(0.0, 1.0 - t * t))
    x = side * (.493 + expand) * arc * (1.0 - .12 * t)
    z = S.COCKPIT["z"] + (1.015 + expand) * t
    return Vector((x, S.upper_y(x, z) + lift, z))


def bubble(t, angle):
    p = edge(t, math.cos(angle), lift=.041)
    p.y += .623 * math.sqrt(max(0, 1 - t * t)) * (1 - .29 * t) * math.sin(angle)
    return p


def screen_seam(angle):
    return -.55 + .28 * math.sin(angle)


def sill(node):
    """Flare a painted fairing into the wing, covering the polygonal tub edge."""
    band = bmesh.new()
    rows = []
    for i in range(52):
        a = math.tau * i / 52
        t, s = math.cos(a), (1 if i < 26 else -1)
        rows.append([band.verts.new(edge(t, s, ex, h)) for ex, h in
                     ((.095, -.018), (.062, .008), (.011, .031), (-.035, .031), (-.060, -.014))])
    for i, row in enumerate(rows):
        for j in range(4):
            f = band.faces.new((rows[i-1][j], row[j], row[j+1], rows[i-1][j+1]))
            f.normal_update()
            if f.normal.y < 0:
                f.normal_flip()
    # Project the original wing atlas across the join so every panel and paint mark continues onto the flare.
    node.add(band, SKIN, True, uvmode=1)


def rivet(node, p, normal, radius=.006):
    """Low, domed fastener on a painted rail, with a flush back."""
    normal = normal.normalized()
    tangent = normal.cross(Vector((0, 0, 1))).normalized()
    if tangent.length < .1:
        tangent = Vector((1, 0, 0))
    across = normal.cross(tangent)
    cap = bmesh.new()
    crown = cap.verts.new(p + normal * radius * .44)
    ring = [cap.verts.new(p + radius * (math.cos(a) * tangent + math.sin(a) * across))
            for a in [k * math.tau / 6 for k in range(6)]]
    for i in range(6):
        cap.faces.new((ring[i-1], ring[i], crown))
    node.add(cap, CHROME, True)


def pane(node, fixed, level):
    """Matching cross sections, with one shared cut through the sloping windscreen bow."""
    segs = (24, 8, 4)[level]
    steps = ((9, 16), (4, 6), (2, 3))[level][0 if fixed else 1]
    bm = bmesh.new()
    end = -1 if fixed else 1
    tip = bm.verts.new(bubble(end, 0))
    prev = None
    for i in range(steps):
        row = []
        for k in range(segs + 1):
            a = k * math.pi / segs
            angle = math.asin(screen_seam(a))
            t = math.sin(angle + (end * math.pi * .5 - angle) * i / steps)
            row.append(bm.verts.new(bubble(t, a)))
        if prev:
            for k in range(segs):
                bm.faces.new((prev[k], prev[k+1], row[k+1], row[k]))
        prev = row
    for k in range(segs):
        bm.faces.new((prev[k], prev[k+1], tip))
    bm.normal_update()
    for f in bm.faces:
        if (f.calc_center_median() - Vector((0, S.SILL_Y, S.COCKPIT["z"]))).dot(f.normal) < 0:
            f.normal_flip()
    node.add(bm, GLASS if level == 0 else W.glass("6d8290"), True)


def canopy(can, hood):
    # The windscreen stays on the aircraft. The seal is fixed to it so that
    # the moving pane clears the bow as soon as the latch is released.
    for fixed, root, name in [(True, can, "Windscreen"), (False, hood, "HoodGlass")]:
        for level, suffix in enumerate(("", "_LOD1", "_LOD2")):
            pane(Node(name + suffix, (0, S.SILL_Y, S.COCKPIT["z"]), parent=root), fixed, level)
    frame = Node("ScreenFrame", (0, S.SILL_Y, S.COCKPIT["z"]), parent=can)
    angles = [i * math.pi / 24 for i in range(25)]
    bow = [bubble(screen_seam(a), a) for a in angles]
    W.tube(frame, bow, .016, RUBBER, segs=6, caps=False)
    strip = []
    for k, a in enumerate(angles):
        out = Vector((math.cos(a), math.sin(a), -.22)).normalized()
        strip.append(bow[k] + out * .011)
        if k % 2:
            rivet(frame, bow[k] + out * .020, out, .0055)
            rivet(frame, bow[k] - out * .015, -out, .0045)
    W.tube(frame, strip, .0105, FRAME, segs=6)
    for side in (-1, 1):
        for fixed, root, n in [(True, frame, 9), (False, hood, 17)]:
            seam = math.asin(screen_seam(0.0))
            end = -math.pi*.5 if fixed else math.pi*.5
            ts = [math.sin(seam + (end - seam) * i/n) for i in range(n+1)]
            W.tube(root, [edge(t, side, lift=.038) for t in ts], .022, RUBBER, segs=5, caps=False)
            W.tube(root, [edge(t, side, .012, .042) for t in ts], .016, FRAME, segs=5, caps=False)
            for t in ts[:-1]:
                normal = Vector((side * math.sqrt(max(0, 1 - t*t)), .45, .56*t)).normalized()
                rivet(root, edge(t, side, .012, .042) + normal * .014, normal, .0065)
        # Aft roll bow and a polished pivot at the base of the rear spine.
        W.cyl(hood, (side*.056, hood.xf.translation.y, hood.xf.translation.z), .022, .065, STEEL, axis="x", segs=8)
    W.tube(hood, [bubble(.58, a) for a in angles[::2]], .016, FRAME, segs=6)
    W.tube(hood, [bubble(math.sin(math.asin(.58) + (math.pi*.5 - math.asin(.58))*k/8), math.pi*.5)
                   for k in range(9)], .014, FRAME, segs=5)
    # Port-side release handle with two feet.
    handle = [edge(t, -1, d, .046) for t, d in [(-.20, .02), (-.18, .06), (-.04, .06), (-.02, .02)]]
    W.tube(hood, handle, .013, STEEL, segs=6)


# ================================================================== engines

def engine(node, s, level):
    """A turbojet buried in the wing root: the intake lip ahead of the cowl (sweep-angled), the casing inside the wing
    (seen on the pickup's stand), the nozzle with its bullet over the trailing edge."""
    x = s * S.ENGINE_X
    y = S.mid_y(x) - 0.05
    zl = S.le_z(x) - 0.17
    ze = S.te_z(x) + 0.12
    if level == 2:
        W.cyl(node, (x, y, ze - 0.1), 0.29, 0.4, DARK, axis="z", segs=8)
        return
    seg = 32 if level == 0 else 14
    # the compressor casing's front flange, deep in the cowl's duct just behind the fan (the cowl's lip is the
    # airframe's: no ring hangs in front of the wing)
    W.torus(node, (x, y, S.le_z(x) + 0.36), 0.25, 0.014, CHROME, axis="z", segs=seg, rsegs=6 if level == 0 else 4)
    W.cyl(node, (x, y, S.le_z(x) + 0.37), 0.255, 0.01, DUCT, axis="z", segs=seg)     # the compressor's dark face
    W.cyl(node, (x, y, ze - 0.22), 0.3, 0.55, DARK, axis="z", r2=0.27, segs=seg)
    W.cyl(node, (x, y, ze + 0.02), 0.28, 0.06, CHROME, axis="z", segs=seg)
    if level == 1:
        W.cyl(node, (x, y, ze), 0.1, 0.3, CHROME, axis="z", r2=0.03, segs=8)
        return
    length = (ze - 0.4) - (zl + 0.6)
    W.cyl(node, (x, y, (zl + 0.6 + ze - 0.4) * 0.5), 0.36, length, STEEL, axis="z", segs=18)
    for k in range(6):
        zz = zl + 0.75 + k * length / 5.0
        W.cyl(node, (x, y, zz), .376, .04, CHROME, axis="z", segs=18, caps=False)
    W.obox(node, (x, y - 0.38, zl + 0.6 + length * 0.4), (0.3, 0.14, 0.9), STEEL, bevel=0.03)
    W.obox(node, (x + 0.3 * s, y + 0.1, zl + 0.6 + length * 0.55), (0.12, 0.16, 0.7), BLACK, bevel=0.02)
    W.tube(node, [(x - 0.25, y + 0.28, zl + 0.9), (x - 0.32, y + 0.2, zl + 1.6), (x - 0.3, y + 0.12, zl + 2.6)], 0.018, "mats_copper", segs=6)
    W.cyl(node, (x, y, zl + 0.55), 0.355, 0.12, STEEL, axis="z", segs=24, caps=False)
    # the nozzle's bullet (the adjustable cone)
    W.cyl(node, (x, y, ze - 0.05), 0.13, 0.42, CHROME, axis="z", r2=0.035, segs=14)


def fan(node, s):
    x = s * S.ENGINE_X
    y = S.mid_y(x) - 0.05
    z = S.le_z(x) + 0.3      # deep in the duct (the duct's narrowest is 0.27 m tall there)
    W.cyl(node, (x, y, z - 0.1), 0.095, 0.22, CHROME, axis="z", r2=0.02, segs=16)
    W.cyl(node, (x, y, z + 0.02), 0.11, 0.06, STEEL, axis="z", segs=16)
    for k in range(14):
        a = 360.0 * k / 14
        ar = math.radians(a)
        cx = x + math.cos(ar) * 0.172
        cy = y + math.sin(ar) * 0.172
        W.obox(node, (cx, cy, z + 0.02), (0.01, 0.14, 0.06), STEEL, rot=(0.0, 0.0, a - 90.0), bevel=0.0)


# ================================================================== the gear

def wheel(node, axle, r, w, segs=22, level=0):
    """A tyre (a lathe of a rounded profile about the axle, along X) and its hub."""
    x, y, z = axle
    if level >= 1:
        W.cyl(node, axle, r, w, RUBBER, axis="x", segs=10 if level == 1 else 6)
        return
    prof = []
    for k in range(9):
        a = math.radians(-90 + 180 * k / 8)
        prof.append((r - 0.06 + math.cos(a) * 0.06, math.sin(a) * w * 0.5))
    prof = [(r * 0.62, -w * 0.48)] + prof + [(r * 0.62, w * 0.48)]
    tmp = bmesh.new()
    rings = []
    for (rr, dx) in prof:
        ring = []
        for k in range(segs):
            a = math.tau * k / segs
            ring.append(tmp.verts.new((x + dx, y + math.cos(a) * rr, z + math.sin(a) * rr)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k1 = (k + 1) % segs
            tmp.faces.new((rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    node.add(tmp, RUBBER, True)
    W.cyl(node, axle, r * 0.63, w * 0.9, W.paint("4b5048"), axis="x", segs=segs)
    W.cyl(node, axle, r * 0.22, w + 0.04, STEEL, axis="x", segs=12)
    for k in range(6):
        a = math.radians(60 * k)
        W.cyl(node, (x + w * 0.46, y + math.cos(a) * r * 0.4, z + math.sin(a) * r * 0.4), 0.012, 0.02, STEEL, axis="x", segs=6)


def nose_gear(ng):
    g = S.NOSE_GEAR
    x, z, yt, r, w = g["x"], g["z"], g["y_trunnion"], g["wheel_r"], g["tyre_w"]
    leg = Node("NoseLeg", (x, yt, z), (1.0, 0.0, 0.0), parent=ng)
    W.cyl(leg, (x, yt - 0.03, z), 0.05, 0.16, STEEL, axis="x", segs=10)
    W.cyl(leg, (x, (yt + 0.62) * 0.5, z), 0.065, yt - 0.62, BLACK, segs=14)
    W.strut(leg, (x, yt - 0.1, z + 0.02), (x, yt - 0.25, z + 0.38), 0.035, STEEL)      # the drag brace
    # the slot door: inside the wing while down, it swings to close the leg's slot when up
    W.box(leg, (x - 0.15, yt - 0.03, z + 0.215), (x + 0.15, yt + 0.3, z + 0.235), WELL, 0.004)
    steer = Node("NoseSteer", (x, 0.62, z), (1.0, 0.0, 0.0), parent=leg)
    W.cyl(steer, (x, 0.62 - 0.12, z), 0.045, 0.3, "mats_chrome", segs=12)
    W.cyl(steer, (x, 0.64, z), 0.07, 0.06, STEEL, segs=12)
    for sx in (-1.0, 1.0):
        W.box(steer, (x + sx * (w * 0.5 + 0.03) - 0.012, r, z - 0.04), (x + sx * (w * 0.5 + 0.03) + 0.012, 0.55, z + 0.06), STEEL, 0.005)
    W.box(steer, (x - w * 0.5 - 0.04, 0.52, z - 0.05), (x + w * 0.5 + 0.04, 0.56, z + 0.07), STEEL, 0.006)
    W.strut(steer, (x, 0.6, z + 0.07), (x, 0.47, z + 0.13), 0.022, STEEL)               # the torque links
    W.strut(steer, (x, 0.47, z + 0.13), (x, 0.36, z + 0.05), 0.022, STEEL)
    wh = Node("NoseWheel", (x, r, z), (1.0, 0.0, 0.0), parent=steer)
    wheel(wh, (x, r, z), r, w)
    l1 = Node("NoseLeg_LOD1", (x, yt, z), parent=leg)
    W.cyl(l1, (x, (yt + r) * 0.5, z), 0.06, yt - r, BLACK, segs=6)
    wheel(l1, (x, r, z), r, w, level=1)
    l2 = Node("NoseLeg_LOD2", (x, yt, z), parent=leg)
    W.box(l2, (x - 0.05, r, z - 0.05), (x + 0.05, yt, z + 0.05), BLACK, 0.0)
    W.box(l2, (x - w * 0.5, 0.0, z - r), (x + w * 0.5, 2 * r, z + r), RUBBER, 0.0)
    anchor("Wheel_N", (x, 0.0, z))


def main_leg(mg, s):
    g = S.MAIN_GEAR
    x, z, yt, r, w = s * g["x"], g["z"], g["y_trunnion"], g["wheel_r"], g["tyre_w"]
    sn = "R" if s > 0 else "L"
    leg = Node("MainLeg_" + sn, (x, yt, z), (1.0, 0.0, 0.0), parent=mg)
    W.cyl(leg, (x, yt - 0.03, z), 0.06, 0.24, STEEL, axis="x", segs=10)
    W.cyl(leg, (x, (yt + 0.72) * 0.5, z), 0.075, yt - 0.72, BLACK, segs=14)
    W.cyl(leg, (x, 0.58, z), 0.055, 0.32, "mats_chrome", segs=12)
    W.strut(leg, (x, yt - 0.12, z + 0.02), (x, yt - 0.3, z + 0.42), 0.04, STEEL)
    W.strut(leg, (x, 0.72, z + 0.06), (x, 0.58, z + 0.14), 0.024, STEEL)
    W.strut(leg, (x, 0.58, z + 0.14), (x, 0.46, z + 0.06), 0.024, STEEL)
    # the half fork outboard of the wheel, the axle
    ox = x + s * (w * 0.5 + 0.035)
    W.box(leg, (ox - 0.015, r - 0.02, z - 0.05), (ox + 0.015, 0.47, z + 0.06), STEEL, 0.006)
    W.box(leg, (x - 0.06, 0.42, z - 0.05), (ox + 0.015, 0.47, z + 0.06), STEEL, 0.006)
    W.box(leg, (x - 0.16, yt - 0.03, z + 0.255), (x + 0.16, yt + 0.32, z + 0.275), WELL, 0.004)   # the slot door
    wh = Node("MainWheel_" + sn, (x, r, z), (1.0, 0.0, 0.0), parent=leg)
    wheel(wh, (x, r, z), r, w)
    l1 = Node("MainLeg_%s_LOD1" % sn, (x, yt, z), parent=leg)
    W.cyl(l1, (x, (yt + r) * 0.5, z), 0.07, yt - r, BLACK, segs=6)
    wheel(l1, (x, r, z), r, w, level=1)
    l2 = Node("MainLeg_%s_LOD2" % sn, (x, yt, z), parent=leg)
    W.box(l2, (x - 0.06, r, z - 0.06), (x + 0.06, yt, z + 0.06), BLACK, 0.0)
    W.box(l2, (x - w * 0.5, 0.0, z - r), (x + w * 0.5, 2 * r, z + r), RUBBER, 0.0)
    anchor("Wheel_" + sn, (x, 0.0, z))


def bay_parts(air, name, bm_piece, data):
    """A bay's well and its two doors (hinged on the bay's long outer edges, opening down)."""
    pts, bx, bw, bz0, dz = data
    top = min(S.upper_y(p[0], p[1]) for p in pts) - 0.05
    well(air, pts, 2, 0.0, WELL, top=top)
    doors = {}
    for sd in (-1, 1):
        faces = [f for f in bm_piece.faces if f.calc_center_median().z < dz and (f.calc_center_median().x - bx) * sd > 0]
        if not faces:
            continue
        nb = extract(bm_piece, faces)
        hx = bx + sd * bw
        # pull the free edge in a little (the seam between the doors) and the outer edge (the hinge's gap)
        for v in nb.verts:
            if abs(v.co.x - bx) < 2e-4:
                v.co.x += sd * 0.006
            if abs(v.co.z - dz) < 3e-3:
                v.co.z -= 0.006
        solidify(nb, 0.01)
        lsn = _side(nb)
        for f in nb.faces:
            f[lsn] = 2
        nm = name + ("_R" if sd > 0 else "_L") if name == "Door_N" else name + ("O" if sd * (1 if bx >= 0 else -1) > 0 else "I")
        zc = (bz0 + dz) * 0.5
        hy = S.lower_y(hx, zc)
        axis = (0.0, 0.0, -1.0) if sd < 0 else (0.0, 0.0, 1.0)
        d = Node(nm, (hx, hy, zc), axis, parent=air)
        d.add_skin(nb)
        doors[nm] = d
    bm_piece.free()
    return doors



# ================================================================== battle damage, the pilot

# where the wings show their wounds (starboard; mirrored to port): (x, z, radius); the third lies on the outer panel
DMG_SPOTS = [(3.3, 0.25, 0.36), (4.7, 1.15, 0.3), (6.05, 0.95, 0.26)]
HOLE = W.paint("141412")
TORN = W.paint("3f4636")


def _on_top(x, z, lift):
    return Vector((x, S.upper_y(x, z) + lift, z))


def skin_trim(air, outer):
    """Raised inspection panels, dark seals and worn metal trim on the near skin only."""
    for s in (-1.0, 1.0):
        # A series of inset covers along the wing. The outside pair travel with the wreck's wing tips.
        for node, x, z, rx, rz in [(air, 2.22, .72, .27, .34), (air, 4.50, .09, .23, .16),
                                   (outer[s], 6.36, 1.94, .17, .14)]:
            for scale, lift, mat in [(1.0, .013, COVE), (.87, .016, FRAME)]:
                bm = bmesh.new()
                ring = [bm.verts.new(_on_top(s*x + rx*scale*math.cos(a), z - rz*scale*math.sin(a), lift))
                        for a in (i*math.tau/14 for i in range(14))]
                centre = bm.verts.new(_on_top(s*x, z, lift))
                for i in range(len(ring)):
                    bm.faces.new((centre, ring[i-1], ring[i]))
                if mat == COVE:
                    base = [bm.verts.new(v.co - Vector((0, .036, 0))) for v in ring]
                    for i in range(len(ring)):
                        bm.faces.new((ring[i], ring[i-1], base[i-1], base[i]))
                node.add(bm, mat, True)
            W.obox(node, _on_top(s*x, z, .024), (.097, .018, .026), STEEL, bevel=0)
            for a in range(4):
                angle = math.tau * (a + .5) / 4
                W.cyl(node, _on_top(s*x + rx*.68*math.cos(angle), z + rz*.68*math.sin(angle), .026),
                      .013, .015, STEEL, segs=5)
        # Segmented non-slip strips at the cockpit. Follow its curvature so edges never hover above the wing.
        for n in range(6):
            z = .15 + n * .21
            pts = [_on_top(s * (.20 + .09*k), z, .012) for k in range(5)]
            W.tube(air, pts, .016, COVE, segs=4)


def damage_patch(node, cx, cz, R, seed, level=0):
    """A shot-away section of the top skin: the dark hole, its splintered plywood rim, the ribs and the spar across it,
    a few torn flaps of skin bent up round the edge (LOD1: a dark patch)."""
    tmp = bmesh.new()
    n = 14 if level == 0 else 8
    pts = []
    for k in range(n):
        a = math.tau * k / n
        r = R * ((0.55 + 0.45 * W._hash01(seed, k, "r")) if level == 0 else 0.9)
        pts.append((cx + math.cos(a) * r * 1.3, cz + math.sin(a) * r))
    c = tmp.verts.new(_on_top(cx, cz, 0.007 if level == 0 else 0.012))
    ring = [tmp.verts.new(_on_top(x, z, 0.007 if level == 0 else 0.012)) for (x, z) in pts]
    for k in range(n):
        tmp.faces.new((c, ring[(k + 1) % n], ring[k]))
    for f in tmp.faces:
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
    node.add(tmp, HOLE if level == 0 else W.paint("23251f"), False)
    if level != 0:
        return
    # the splintered rim (a ring of bare plywood just outside the hole)
    rim = bmesh.new()
    ri = [rim.verts.new(_on_top(x, z, 0.009)) for (x, z) in pts]
    ro = [rim.verts.new(_on_top(cx + (x - cx) * 1.12, cz + (z - cz) * 1.12, 0.006)) for (x, z) in pts]
    for k in range(n):
        k1 = (k + 1) % n
        rim.faces.new((ri[k], ri[k1], ro[k1], ro[k]))
    for f in rim.faces:
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
    node.add(rim, W.paint("5a4630"), False)      # the torn plywood, darkened
    # the ribs (chordwise) and the spar (spanwise) seen through it, a little below the skin's line
    for dx in (-0.45, 0.4):
        x = cx + dx * R * 1.3
        a, b = _on_top(x, cz - R * 0.6, 0.012), _on_top(x, cz + R * 0.6, 0.012)
        W.strut(node, a, b, 0.024, PLY, round_=False)
    W.strut(node, _on_top(cx - R * 0.85, cz + R * 0.1, 0.014), _on_top(cx + R * 0.85, cz + R * 0.1, 0.014), 0.03, PLY, round_=False)
    # torn flaps of skin bent up round the edge
    for k in range(0, n, 3):
        (x0, z0), (x1, z1) = pts[k], pts[(k + 1) % n]
        mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        ox, oz = (mx - cx), (mz - cz)
        L = math.hypot(ox, oz)
        ox, oz = ox / L, oz / L
        tip = _on_top(mx - ox * 0.07, mz - oz * 0.07, 0.05 + 0.03 * abs(math.sin(k + seed)))
        fl = bmesh.new()
        v = [fl.verts.new(_on_top(x0, z0, 0.01)), fl.verts.new(_on_top(x1, z1, 0.01)), fl.verts.new(tip)]
        fl.faces.new(v)
        fl.faces.new(list(reversed([fl.verts.new(q.co + Vector((0, -0.004, 0))) for q in v])))
        node.add(fl, TORN, False)


def damage(air, outer_nodes):
    for s in (-1.0, 1.0):
        sn = "R" if s > 0 else "L"
        for i, (x, z, R) in enumerate(DMG_SPOTS):
            xx = s * x
            par = outer_nodes[s] if x > S.OUTER_SPLIT else air
            d = Node("Dmg_%s_%d" % (sn, i + 1), (xx, S.upper_y(xx, z), z), parent=par)
            damage_patch(d, xx, z, R, i * 3 + (1 if s > 0 else 2))
            d1 = Node("Dmg_%s_%d_LOD1" % (sn, i + 1), (xx, S.upper_y(xx, z), z), parent=d)
            damage_patch(d1, xx, z, R * 1.1, 0, level=1)


def pilot(air):
    """The pilot, seated (seen from the chase camera; Ho229Model hides him in the cockpit view): a leather flying
    helmet with goggles pushed up, the head, a jacket over the shoulders, the arms to the stick and the throttle."""
    pl = Node("Pilot", (0.0, 1.72, -0.98), parent=air)
    jacket = "lib_leather__2c2620"
    W.obox(pl, (0.0, 1.96, -0.9), (0.38, 0.44, 0.24), jacket, rot=(-8.0, 0.0, 0.0), bevel=0.04, segs=1)
    W.cyl(pl, (0.0, 2.16, -0.94), 0.085, 0.46, jacket, axis="x", segs=10)
    W.cyl(pl, (0.0, 2.26, -0.98), 0.055, 0.1, W.paint("8f7360"), segs=10)
    W.sphere(pl, (0.0, 2.39, -1.03), (0.17, 0.2, 0.19), W.paint("a5826a"), segs=10, rings=6)
    W.sphere(pl, (0.0, 2.43, -1.0), (0.205, 0.2, 0.225), "lib_leather__3a2c20", segs=14, rings=7)
    W.box(pl, (-0.1, 2.33, -0.93), (0.1, 2.37, -0.88), "lib_leather__3a2c20", 0.01)
    for sx in (-0.045, 0.045):
        W.cyl(pl, (sx, 2.5, -1.1), 0.03, 0.025, "mats_chrome", axis="z", segs=10)
        W.cyl(pl, (sx, 2.5, -1.115), 0.024, 0.006, GLASS, axis="z", segs=10)
    W.torus(pl, (0.0, 2.49, -1.0), 0.105, 0.008, W.paint("2a2420"), rot=(0.0, 0.0, 0.0), segs=12, rsegs=3)
    W.box(pl, (-0.17, 1.66, -1.18), (0.17, 1.75, -0.86), W.paint("3b3d36"), 0.03)      # the thighs on the seat
    for sx, hand in ((0.2, (0.02, 1.78, -1.43)), (-0.2, (-0.32, 1.8, -1.33))):
        elbow = (sx * 0.85, 1.9, -1.2)
        W.strut(pl, (sx, 2.14, -0.96), elbow, 0.09, jacket, segs=6)
        W.strut(pl, elbow, hand, 0.075, jacket, segs=6)
        W.sphere(pl, hand, 0.06, W.paint("3a2f26"), segs=6, rings=4)


# ================================================================== the jacks, the breaks

def jacks(node):
    for (x, z) in ((-2.9, 0.4), (2.9, 0.4), (0.0, -2.6)):
        top = S.lower_y(x, z)
        W.box(node, (x - 0.55, 0.0, z - 0.35), (x + 0.55, 0.12, z + 0.35), "lib_planks", 0.01)
        for sx in (-0.4, 0.4):
            W.strut(node, (x + sx, 0.1, z), (x + sx * 0.4, top - 0.35, z), 0.07, "lib_planks")
        for sz in (-0.25, 0.25):
            W.strut(node, (x, 0.1, z + sz), (x, top - 0.35, z), 0.05, "lib_planks")
        W.box(node, (x - 0.3, top - 0.42, z - 0.25), (x + 0.3, top - 0.3, z + 0.25), "lib_planks", 0.01)
        W.cyl(node, (x, top - 0.16, z), 0.07, 0.28, STEEL, segs=10)
        W.box(node, (x - 0.12, top - 0.03, z - 0.12), (x + 0.12, top, z + 0.12), RUBBER, 0.005)


def break_cap(node, xs, facing, seed):
    """A torn plywood end where the starboard outer wing broke off (the wreck only): the section with splinters."""
    tmp = bmesh.new()
    ts = [0.5 * (1.0 - math.cos(math.pi * k / 14)) for k in range(15)]
    ring = [S.surface(xs, t, True) for t in reversed(ts)] + [S.surface(xs, t, False) for t in ts[1:-1]]
    cx = sum(p[0] for p in ring) / len(ring)
    cy = sum(p[1] for p in ring) / len(ring)
    cz = sum(p[2] for p in ring) / len(ring)
    c = tmp.verts.new((cx + facing * 0.05, cy, cz))
    vs = []
    for i, p in enumerate(ring):
        j = W.jit(i, seed, 0.18)
        vs.append(tmp.verts.new((p[0] + facing * abs(j), p[1], p[2])))
    for i in range(len(vs)):
        tmp.faces.new((c, vs[i], vs[(i + 1) % len(vs)]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    for f in tmp.faces:
        if f.normal.x * facing < 0:
            f.normal_flip()
    node.add(tmp, PLY, False)
    for k in range(7):
        t = 0.15 + 0.1 * k
        p = S.surface(xs, t, k % 2 == 0)
        W.strut(node, p, (p[0] + facing * (0.18 + W.jit(k, seed, 0.1)), p[1] + W.jit(k, seed + 1, 0.04), p[2] + W.jit(k, seed + 2, 0.08)), 0.03, PLY)


# ================================================================== build

def lod_skin(air, outer_nodes, level):
    bm, outer, _ = skin_build(level)
    n = Node("Airframe_LOD%d" % level, parent=air)
    n.add_skin(bm)
    if level == 2:
        for s in (-1.0, 1.0):
            intake_cowl(n, s, 2)
    if level == 1:
        for s in (-1.0, 1.0):
            intake_cowl(n, s, 1)
            blister(n, s, True, 1)
            blister(n, s, False, 1)
    for s, ob in outer.items():
        on = Node("WingOuter_%s_LOD%d" % ("R" if s > 0 else "L", level), parent=outer_nodes[s])
        on.add_skin(ob)
    return n


def build():
    W.reset()
    NODES.clear()
    COCKPIT_POLY.clear()
    air = Node("Airframe")
    bm, outer, pieces = skin_build(0)
    air.add_skin(bm)
    outer_nodes = {}
    for s, ob in outer.items():
        sn = "R" if s > 0 else "L"
        xs = s * S.OUTER_SPLIT
        on = Node("WingOuter_" + sn, (xs, S.mid_y(xs), S.le_z(xs) + 0.5 * S.chord(xs)), parent=air)
        on.add_skin(ob)
        outer_nodes[s] = on
    # the moving surfaces
    for nm, (pc, kind, data) in pieces.items():
        s = 1.0 if nm.endswith("_R") else -1.0
        if kind == "elevon":
            h0, h1 = data
            par = outer_nodes[s] if nm.startswith("Elevon_O") else air
            n = Node(nm, (h0[0], S.mid_y(h0[0]), h0[1]), tuple(hinge_axis(h0, h1)), parent=par)
            n.add_skin(pc)
        elif kind == "plate":
            pts, sk = data
            h0, h1 = pts[0], pts[1]
            up = sk == 1
            ax = hinge_axis(h0, h1, True)
            if not up:
                ax = -ax      # a lower plate opens downward for a positive angle
            hy = S.upper_y(*h0) if up else S.lower_y(*h0)
            par = outer_nodes[s] if nm.startswith("DragRudder") else air
            n = Node(nm, (h0[0], hy, h0[1]), tuple(ax), parent=par)
            n.add_skin(pc)
            well(par, pts, sk, 0.06, COVE)
    # the bays and their doors
    for nm, (pc, kind, data) in list(pieces.items()):
        if kind == "bay":
            bay_parts(air, "Door_N" if nm == "Bay_N" else ("Door_M_" + nm[-1]), pc, data)
    # the fixed details of the airframe
    for s in (-1.0, 1.0):
        intake_cowl(air, s)
        blister(air, s, True)
        blister(air, s, False)
    guns(air)
    racks(air)
    sill(air)
    skin_trim(air, outer_nodes)
    cockpit(air)
    # battle damage (shown by Ho229Model from dmg.wing_l / wing_r) and the pilot (shown in flight)
    damage(air, outer_nodes)
    pilot(air)
    # the far versions of the skin
    lod_skin(air, outer_nodes, 1)
    lod_skin(air, outer_nodes, 2)
    # the wreck's torn ends (hidden unless the jet is a wreck)
    bs = Node("Break_R_stub", (S.OUTER_SPLIT, S.mid_y(S.OUTER_SPLIT), 1.0), parent=air)
    break_cap(bs, S.OUTER_SPLIT, 1.0, 3)
    bt = Node("Break_R_tip", (S.OUTER_SPLIT, S.mid_y(S.OUTER_SPLIT), 1.0), parent=outer_nodes[1.0])
    break_cap(bt, S.OUTER_SPLIT, -1.0, 7)

    j = Node("Jacks")
    jacks(j)
    for s, name in ((-1.0, "engine_l"), (1.0, "engine_r")):
        x = s * S.ENGINE_X
        y = S.mid_y(x) - 0.05
        e = Node(name, (x, y, 0.0))
        engine(e, s, 0)
        f = Node("Fan_" + ("L" if s < 0 else "R"), (x, y, S.le_z(x)), (1.0, 0.0, 0.0), parent=e)
        fan(f, s)
        e1 = Node(name + "_LOD1", (x, y, 0.0), parent=e)
        engine(e1, s, 1)
        e2 = Node(name + "_LOD2", (x, y, 0.0), parent=e)
        engine(e2, s, 2)
    c = S.COCKPIT
    hinge_z = c["z"] + 1.015
    can = Node("canopy", (0.0, S.SILL_Y, c["z"]), empty=True)
    hood = Node("Canopy_Hood", (0.0, S.upper_y(0.0, hinge_z) + 0.04, hinge_z), (1.0, 0.0, 0.0), parent=can)
    canopy(can, hood)
    g = S.NOSE_GEAR
    ng = Node("nose_gear", (g["x"], g["y_trunnion"], g["z"]), empty=True)
    nose_gear(ng)
    m = S.MAIN_GEAR
    mg = Node("main_gear", (0.0, m["y_trunnion"], m["z"]), empty=True)
    main_leg(mg, -1.0)
    main_leg(mg, 1.0)

    # build every root node (children follow)
    for n in list(NODES):
        if n.parent is None:
            n.build()

    # anchors for the flight and the effects
    anchor("Seat", S.SEAT)
    anchor("Eye", S.EYE)
    for s, nm in ((-1.0, "L"), (1.0, "R")):
        gx = s * S.GUN_X
        anchor("Gun_" + nm, (gx, S.mid_y(gx) - 0.02, S.le_z(gx) - 0.25))
        ex = s * S.ENGINE_X
        anchor("Exhaust_" + nm, (ex, S.mid_y(ex) - 0.05, S.te_z(ex) + 0.3))
        hx = s * 3.2
        anchor("Hardpoint_" + nm, (hx, S.lower_y(hx, 0.6) - 0.2, 0.6))
        tx = s * (S.HALF_SPAN - 0.05)
        anchor("WingTip_" + nm, (tx, S.mid_y(tx), S.le_z(tx) + 0.5 * S.chord(tx)))
    anchor("NoseTip", (0.0, S.mid_y(0.0), S.NOSE_Z))
    anchor("TailCentre", (0.0, S.mid_y(0.0), S.te_z(0.0)))
    export()


def export():
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="ho229_")
    gltf = os.path.join(tmp, "model.gltf")
    bpy.ops.export_scene.gltf(filepath=gltf, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              export_image_format="AUTO", export_apply=True, export_yup=True, export_animations=False,
                              export_skins=False, export_morph=False, export_materials="EXPORT", export_extras=False,
                              use_selection=False, export_texcoords=True, export_normals=True, export_tangents=False,
                              export_cameras=False, export_lights=False)
    with open(gltf, "r", encoding="utf-8") as f:
        js = json.load(f)
    with open(os.path.join(tmp, js["buffers"][0]["uri"]), "rb") as f:
        bin_data = f.read()
    for im in js.get("images", []):
        base = os.path.splitext(os.path.basename(im.get("uri", "")))[0]
        if not os.path.exists(os.path.join(TEX_DIR, base + ".png")):
            raise SystemExit("unexpected image " + str(im))
        im["uri"] = "textures/" + base + ".png"
        im["mimeType"] = "image/png"
    js["buffers"] = [{"byteLength": len(bin_data)}]
    js.setdefault("asset", {})["generator"] = "GRAVELIGHT ho229.py (Blender %s)" % bpy.app.version_string
    jtxt = json.dumps(js, separators=(",", ":")).encode("utf-8")
    jtxt += b" " * ((4 - len(jtxt) % 4) % 4)
    bin_pad = bin_data + b"\0" * ((4 - len(bin_data) % 4) % 4)
    total = 12 + 8 + len(jtxt) + 8 + len(bin_pad)
    path = os.path.join(OUT_DIR, "model.glb")
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(jtxt), 0x4E4F534A))
        f.write(jtxt)
        f.write(struct.pack("<II", len(bin_pad), 0x004E4942))
        f.write(bin_pad)
    shutil.rmtree(tmp, ignore_errors=True)
    W._paperwork(OUT_DIR, "Ho 229 flying wing (T-295, rebuilt T-335)",
                 "The flying-wing jet in Map 0's airfield hangar, rebuilt for UPDATE 23 (T-335): the lofted wing with its "
                 "control surfaces, bays and doors cut out of the skin, the cockpit with working instruments, the engines, "
                 "canopy and gear as separate nodes (gravelight/world/airfield/ho229.gd, ho229_model.gd), LOD1/LOD2, the "
                 "flight anchors. Textures: our own (gen_ho229_textures.py: numerals from Pillow's bundled Aileron font, "
                 "CC0). Close trim uses our steel, canvas and leather for raised panels, dial bezels, buckles, "
                 "vent slats and piping. The fixed windscreen and hinged hood meet on a common seal. The rim shares "
                 "the wing atlas. The seat, cockpit wiring, switches and controls are original mesh work.", "ho229.py")
    with open(os.path.join(OUT_DIR, "LICENSE.txt"), "a", encoding="utf-8", newline="\n") as f:
        f.write("\nThis also covers the original cockpit trim and raised panels. The existing dial numerals use CC0 Aileron.\n")
    # the counts per LOD (the budget the unit test holds) and the anchors
    lod = {"lod0": 0, "lod1": 0, "lod2": 0, "jacks": 0}
    for nm, t in STATS.items():
        if nm == "Jacks":
            lod["jacks"] += t
        elif nm.endswith("_LOD1"):
            lod["lod1"] += t
        elif nm.endswith("_LOD2"):
            lod["lod2"] += t
        elif not nm.startswith("Break_"):
            lod["lod0"] += t
    rep = {"tris": lod, "nodes": STATS, "anchors": ANCHORS, "dials": DIALS_OUT}
    with open(os.path.join(OUT_DIR, "build_report.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(rep, f, indent=1, sort_keys=True)
    print("[world] ho229: LOD0 %d, LOD1 %d, LOD2 %d tris (jacks %d) -> %s" % (lod["lod0"], lod["lod1"], lod["lod2"], lod["jacks"],
                                                                         os.path.relpath(path, W.ROOT)))


build()
