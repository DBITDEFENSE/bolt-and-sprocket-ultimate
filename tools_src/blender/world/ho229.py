"""The Ho 229 flying wing on Map 0's airfield (T-295): a jet fighter-bomber prototype of the winter of 1944, damaged and
stripped in hangar one, repaired from five parts the squad finds and then flown (the FLIGHT worker's JetFlight).

    blender -b -P tools_src/blender/world/ho229.py

Writes assets/ours/world/ho229/model.glb (+ LICENSE.txt / SOURCE.txt, "Ours"). Our own model from primitives and a
lofted wing: no insignia, no markings, no numbers, no text. Frame as wo_lib: Godot's (metres, +Y up, the NOSE toward
-Z, +X the starboard wing), origin = the floor under the wing's centre with the gear down (the wheels touch y = 0).

Nodes (flat children of the root; gravelight/world/airfield/ho229.gd shows and hides them):
  Airframe   the wing (centre section, both outer panels, the fin-less trailing edge), the cockpit tub and rim, the
             gun ports, the intakes' dark throats, the patched damage; always shown
  Jacks      the trestles the stripped airframe sits on; shown while either gear part is missing
  engine_l   the port turbojet (+X is starboard, so port is -X): the whole engine, its intake lip and its nozzle;
  engine_r   the starboard one. Each is also the pickup's look (Ho229Part shows this node on its stand)
  canopy     the bubble canopy and its frame
  nose_gear  the nose leg, its fork and wheel
  main_gear  both main legs with their wheels and doors
Anchors (empties): Seat (the pilot's eye), Gun_L / Gun_R (the cannon muzzles), Exhaust_L / Exhaust_R (the nozzle
exits, pointing +Z), Hardpoint_L / Hardpoint_R (bomb racks under the wing), NoseTip, TailCentre.
"""
import math
import os
import sys

import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wo_lib as W  # noqa: E402

HALF_SPAN = 8.4
SWEEP = math.radians(34.0)
NOSE_Z = -3.7
TOP_GREEN = W.paint("4f5a43")     # a dark grey-green over plywood and steel
TOP_GREEN2 = W.paint("5d6650")    # the lighter tone of the splinter pattern
UNDER = W.paint("8d9aa1")         # light blue-grey under the wing
PRIMER = W.paint("8a5a38")        # the red-brown primer where panels were replaced
PLY = "lib_planks"                # bare plywood where the skin is torn
DARK = "mats_char"
STEEL = "mats_steel"
RUBBER = "mats_rubber"
GLASS = W.glass("9fb4c0")
FRAME = W.paint("3d4436")


# ================================================================== the wing's shape

def le_z(x):
    """The leading edge's z at span station x (the nose a blunt point, then the swept edge)."""
    ax = abs(x)
    if ax < 0.9:
        return NOSE_Z + ax * ax * 0.55   # a rounded nose
    return NOSE_Z + 0.9 * 0.9 * 0.55 + (ax - 0.9) * math.tan(SWEEP)


def te_z(x):
    """The trailing edge: a shallow W, the nozzles' notch at 1.0..2.2 m out, the tips swept with the leading edge."""
    ax = abs(x)
    if ax < 1.0:
        return 3.25 - ax * 0.25
    if ax < 2.2:
        return 3.0 - (ax - 1.0) * 0.35
    return 2.58 + (ax - 2.2) * (math.tan(SWEEP) * 0.62)


def chord(x):
    return te_z(x) - le_z(x)


def mid_y(x):
    """The chord plane's height (a little dihedral: the tips 0.35 m higher than the root)."""
    return 1.42 + (abs(x) / HALF_SPAN) ** 1.3 * 0.35


def thick(x):
    """The wing's depth at station x: the cockpit's hump, the engines' bays, thinning to the tip."""
    ax = abs(x)
    if ax < 0.7:
        return 1.28 - ax * 0.12
    if ax < 2.4:
        return 1.2 - (ax - 0.7) * 0.12
    return max(0.12, 1.0 - (ax - 2.4) / (HALF_SPAN - 2.4) * 0.86)


def foil(t):
    """A symmetric section's half-thickness at chord fraction t (0 = leading edge), as a fraction of the depth."""
    t = max(0.0, min(1.0, t))
    return 5.0 * 0.2 * (0.2969 * math.sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t ** 3 - 0.1036 * t ** 4) / 0.1


def surface(x, t, upper):
    """A point on the wing at station x, chord fraction t, on the upper or lower skin (Godot frame)."""
    z = le_z(x) + t * chord(x)
    h = foil(t) * thick(x) * 0.5
    y = mid_y(x) + (h * 1.05 if upper else -h * 0.78)
    return (x, y, z)


def wing_mesh():
    """The lofted wing: span stations both sides, a cosine-spaced chord, top and bottom skins, closed tips."""
    tmp = bmesh.new()
    xs = []
    n_half = 22
    for i in range(n_half + 1):
        u = i / n_half
        xs.append(HALF_SPAN * (1.0 - math.cos(u * math.pi * 0.5)))
    stations = [-v for v in reversed(xs[1:])] + xs
    nc = 26
    ts = [0.5 * (1.0 - math.cos(math.pi * k / nc)) for k in range(nc + 1)]
    rings = []
    for x in stations:
        ring = []
        # upper from the trailing edge to the leading edge, then lower back (a closed loop round the section)
        for t in reversed(ts):
            ring.append(tmp.verts.new(surface(x, t, True)))
        for t in ts[1:-1]:
            ring.append(tmp.verts.new(surface(x, t, False)))
        rings.append(ring)
    n = len(rings[0])
    top_faces = []
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(n):
            k1 = (k + 1) % n
            f = tmp.faces.new((a[k], a[k1], b[k1], b[k]))
            top_faces.append((f, k < nc))
    tmp.faces.new(list(reversed(rings[0])))
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    return tmp


def split_by_normal(src):
    """Two bmeshes from one: the faces whose normal points up (the top skin) and the rest (the underside)."""
    up = src.copy()
    dn = src.copy()
    bmesh.ops.delete(up, geom=[f for f in up.faces if f.calc_center_median().y < 0 or f.normal.y < -0.05], context="FACES")
    bmesh.ops.delete(dn, geom=[f for f in dn.faces if not (f.normal.y < -0.05)], context="FACES")
    src.free()
    return up, dn


def add_bm(part, tmp, m, smooth=True):
    part.add(tmp, m, smooth)


# ================================================================== pieces

def engine(part, side):
    """A turbojet buried in the wing root: the casing (inside the skin), the intake lip ahead of the leading edge with
    its spinner, the nozzle out of the upper trailing edge. side -1 = port (-X)."""
    x = side * 1.05
    zi = le_z(x) - 0.12
    ze = te_z(x) + 0.12
    y = mid_y(x) - 0.04
    length = ze - zi
    W.cyl(part, (x, y, (zi + ze) * 0.5), 0.36, length - 0.5, STEEL, axis="z", segs=20)
    # the intake lip and the dark throat with the spinner
    W.torus(part, (x, y, zi), 0.36, 0.06, "mats_steel", axis="z", segs=24, rsegs=8)
    W.cyl(part, (x, y, zi + 0.12), 0.33, 0.06, DARK, axis="z", segs=20)
    W.cyl(part, (x, y, zi + 0.02), 0.12, 0.22, "mats_chrome_worn", axis="z", r2=0.02, segs=14)
    # accessory bulges and the casing's rings (seen on the pickup's stand)
    for k in range(5):
        zz = zi + 0.6 + k * (length - 1.4) / 4.0
        W.torus(part, (x, y, zz), 0.37, 0.025, "mats_chrome_worn", axis="z", segs=20, rsegs=6)
    W.obox(part, (x, y - 0.36, zi + length * 0.45), (0.3, 0.16, 0.9), STEEL, bevel=0.03)
    # the nozzle with its bullet
    W.cyl(part, (x, y + 0.02, ze - 0.2), 0.3, 0.5, "mats_char", axis="z", r2=0.26, segs=18)
    W.cyl(part, (x, y + 0.02, ze), 0.1, 0.3, "mats_chrome_worn", axis="z", r2=0.03, segs=12)
    W.torus(part, (x, y + 0.02, ze + 0.05), 0.27, 0.025, "mats_chrome_worn", axis="z", segs=18, rsegs=6)
    # the heat plate on the upper skin over the nozzle (bare steel, scorched)
    for k in range(4):
        t = 0.62 + k * 0.08
        p0 = surface(x, t, True)
        W.obox(part, (x, p0[1] + 0.012, p0[2]), (0.9, 0.012, 0.5), "mats_chrome_worn" if k % 2 == 0 else "mats_char", bevel=0.0)


def canopy(part):
    """The bubble: a squashed half-ellipsoid of glass, its frame bows, the rail round its foot."""
    c = (0.0, mid_y(0.0) + 0.55, -1.15)
    prof = []
    for k in range(9):
        a = math.radians(90.0 * k / 8.0)
        prof.append((math.cos(a) * 0.5, math.sin(a) * 0.5))
    W.lathe(part, prof, GLASS, c=c, segs=24, sx=1.05, sz=2.3, cap_lo=False)
    for k in (-0.55, 0.0, 0.55):
        W.torus(part, (0.0, c[1], c[2] + k * 1.5), 0.47 * math.cos(abs(k) * 1.1), 0.02, FRAME, axis="z", segs=20, rsegs=5, arc=180.0,
                rot=(0, 0, -90))
    W.torus(part, (0.0, c[1] + 0.005, c[2]), 1.0, 0.025, FRAME, axis="y", segs=32, rsegs=5)


def cockpit(part):
    """The open cockpit under the canopy: a dark rim on the hump, the tub, the seat's back, the stick, the panel."""
    y = mid_y(0.0) + 0.52
    W.cyl(part, (0.0, y, -1.15), 0.5, 0.04, DARK, segs=24, rot=(0, 0, 0))
    W.torus(part, (0.0, y + 0.02, -1.15), 0.5, 0.03, FRAME, axis="y", segs=28, rsegs=5)
    W.box(part, (-0.28, y - 0.1, -0.55), (0.28, y + 0.42, -0.42), "lib_leather", 0.02)       # the seat's back
    W.box(part, (-0.36, y + 0.0, -2.0), (0.36, y + 0.22, -1.88), "mats_black_paint", 0.01)   # the panel
    for k in range(4):
        W.cyl(part, (-0.24 + k * 0.16, y + 0.12, -1.875), 0.04, 0.01, "mats_cream", axis="z", segs=10)
    W.strut(part, (0.0, y - 0.05, -1.2), (0.0, y + 0.32, -1.3), 0.025, "mats_black_paint")


def gear_leg(part, x, z, wheel_r, top_y, tyre_w):
    """A leg from the underside (top_y) to the axle, the oleo, a fork, the wheel and its hub."""
    axle = (x, wheel_r, z)
    W.cyl(part, (x, (top_y + wheel_r) * 0.5 + 0.08, z), 0.065, top_y - wheel_r - 0.05, STEEL, segs=12)
    W.cyl(part, (x, top_y - 0.25, z), 0.09, 0.4, "mats_black_paint", segs=12)
    W.strut(part, (x - 0.08, wheel_r + 0.12, z - 0.1), (x - 0.08, wheel_r, z), 0.035, STEEL)
    W.strut(part, (x + 0.08, wheel_r + 0.12, z - 0.1), (x + 0.08, wheel_r, z), 0.035, STEEL)
    W.cyl(part, axle, wheel_r, tyre_w, RUBBER, axis="x", segs=22, bevel=0.03)
    W.cyl(part, axle, wheel_r * 0.55, tyre_w + 0.02, W.paint("4a4f45"), axis="x", segs=16)
    W.cyl(part, axle, wheel_r * 0.18, tyre_w + 0.06, STEEL, axis="x", segs=10)


def underside_y(x, z):
    """The lower skin's height at (x, z), for the gear legs' tops."""
    t = (z - le_z(x)) / max(0.1, chord(x))
    return surface(x, t, False)[1]


def jacks(part):
    """Three timber trestles with steel screw-jack heads under the stripped airframe."""
    for (x, z) in ((-2.6, 0.4), (2.6, 0.4), (0.0, -2.4)):
        top = underside_y(x, z)
        W.box(part, (x - 0.55, 0.0, z - 0.35), (x + 0.55, 0.12, z + 0.35), "lib_planks", 0.01)
        for sx in (-0.4, 0.4):
            W.strut(part, (x + sx, 0.1, z), (x + sx * 0.4, top - 0.35, z), 0.07, "lib_planks")
        W.box(part, (x - 0.3, top - 0.42, z - 0.25), (x + 0.3, top - 0.3, z + 0.25), "lib_planks", 0.01)
        W.cyl(part, (x, top - 0.15, z), 0.07, 0.3, STEEL, segs=10)
        W.box(part, (x - 0.12, top - 0.03, z - 0.12), (x + 0.12, top, z + 0.12), "lib_rubber" if False else RUBBER, 0.005)


def airframe(part):
    """The wing with its paint (top green, underside blue-grey), the patched panels, torn plywood at the port tip,
    the gun ports, the pitot, the intakes' surrounds, the cockpit."""
    up, dn = split_by_normal(wing_mesh())
    add_bm(part, up, TOP_GREEN)
    add_bm(part, dn, UNDER)
    # the splinter pattern's lighter tone: thin plates a few mm over the top skin
    for (x0, x1, t0, t1) in ((-6.5, -3.0, 0.15, 0.55), (2.5, 5.6, 0.3, 0.75), (-2.0, -0.9, 0.45, 0.9), (0.9, 2.2, 0.1, 0.4)):
        _skin_patch(part, x0, x1, t0, t1, TOP_GREEN2, 0.006)
    # replaced panels in red-brown primer, and torn plywood near the port tip
    for (x0, x1, t0, t1) in ((3.6, 4.6, 0.35, 0.6), (-1.6, -1.1, 0.2, 0.38), (5.8, 6.6, 0.55, 0.8)):
        _skin_patch(part, x0, x1, t0, t1, PRIMER, 0.01)
    _skin_patch(part, -7.6, -6.9, 0.3, 0.7, PLY, 0.012)
    # the cannon ports in the leading edge outboard of the intakes, the pitot on the port wing
    for s in (-1.0, 1.0):
        gx = s * 1.75
        W.cyl(part, (gx, mid_y(gx), le_z(gx) - 0.02), 0.05, 0.25, DARK, axis="z", segs=10)
        W.cyl(part, (gx, mid_y(gx), le_z(gx) - 0.12), 0.035, 0.18, STEEL, axis="z", segs=8)
    W.cyl(part, (-6.2, mid_y(-6.2), le_z(-6.2) - 0.35), 0.012, 0.7, STEEL, axis="z", segs=6)
    # the intakes' dark throats inside the leading edge (seen when an engine is out)
    for s in (-1.0, 1.0):
        x = s * 1.05
        W.cyl(part, (x, mid_y(x) - 0.04, le_z(x) + 0.12), 0.34, 0.3, DARK, axis="z", segs=20)
        W.cyl(part, (x, mid_y(x) - 0.02, te_z(x) - 0.05), 0.3, 0.3, DARK, axis="z", segs=16)
    cockpit(part)


def _skin_patch(part, x0, x1, t0, t1, m, lift):
    """A thin plate following the top skin between stations x0..x1 and chord fractions t0..t1."""
    tmp = bmesh.new()
    nx, nt = 4, 4
    grid = []
    for i in range(nx + 1):
        x = x0 + (x1 - x0) * i / nx
        row = []
        for k in range(nt + 1):
            t = t0 + (t1 - t0) * k / nt
            p = surface(x, t, True)
            row.append(tmp.verts.new((p[0], p[1] + lift, p[2])))
        grid.append(row)
    for i in range(nx):
        for k in range(nt):
            tmp.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    for f in tmp.faces:
        if f.normal.y < 0:
            f.normal_flip()
    part.add(tmp, m, True)


# ================================================================== build

def build():
    W.reset()
    a = W.Part("Airframe")
    airframe(a)
    a.build()
    j = W.Part("Jacks")
    jacks(j)
    j.build()
    for side, name in ((-1, "engine_l"), (1, "engine_r")):
        x = side * 1.05
        e = W.Part(name, pivot=(x, mid_y(x) - 0.04, 0.0))
        engine(e, side)
        e.build()
    c = W.Part("canopy", pivot=(0.0, mid_y(0.0) + 0.55, -1.15))
    canopy(c)
    c.build()
    ng = W.Part("nose_gear", pivot=(0.0, 0.0, -2.35))
    gear_leg(ng, 0.0, -2.35, 0.3, underside_y(0.0, -2.35), 0.16)
    ng.build()
    mg = W.Part("main_gear", pivot=(0.0, 0.0, 0.45))
    for s in (-1.0, 1.0):
        x = s * 1.75
        gear_leg(mg, x, 0.45, 0.4, underside_y(x, 0.45), 0.2)
        W.obox(mg, (x + s * 0.32, (underside_y(x, 0.45) + 0.4) * 0.5 + 0.2, 0.45), (0.04, 0.9, 0.7), UNDER, bevel=0.01)
    mg.build()
    # anchors for the flying jet (JetFlight)
    W.anchor("Seat", (0.0, mid_y(0.0) + 0.95, -1.05))
    for s, nm in ((-1.0, "L"), (1.0, "R")):
        gx = s * 1.75
        W.anchor("Gun_" + nm, (gx, mid_y(gx), le_z(gx) - 0.25))
        ex = s * 1.05
        W.anchor("Exhaust_" + nm, (ex, mid_y(ex) - 0.02, te_z(ex) + 0.3))
        hx = s * 3.2
        W.anchor("Hardpoint_" + nm, (hx, underside_y(hx, 0.6) - 0.15, 0.6))
    W.anchor("NoseTip", (0.0, mid_y(0.0), NOSE_Z))
    W.anchor("TailCentre", (0.0, mid_y(0.0), te_z(0.0)))
    W.export("ho229", "Ho 229 flying wing (T-295)",
             "The flying-wing jet in Map 0's airfield hangar: the wing, jacks, two engines, the canopy, the nose and main "
             "gear as separate nodes (gravelight/world/airfield/ho229.gd), plus the flight anchors. No markings.",
             "ho229.py")


build()
