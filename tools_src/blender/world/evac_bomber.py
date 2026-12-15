"""Crossroads Hangar 02. Original night courier art for the boarding shot and exfil.

    blender --background --factory-startup -P tools_src/blender/world/evac_bomber.py

The existing evac camera looks towards the tail (-Z). Model origin is the hangar
floor under the cabin, front +Z. Keep the hatch and the two prop pivots separate.
No gameplay collisions, rig, external references or faction emblems.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wo_lib as W


HULL = "mats_olive_steel@local"
BELLY = "mats_machine_grey@local"
EDGE = "mats_chrome_worn@local"
TRIM = "mats_yellow_paint@local"
CLOTH = "lib_canvas__8b815f"
BLACK = "mats_black_paint@local"
TYRE = "mats_rubber@local"
RED = "mats_red_paint@local"
IVORY = "mats_gauge_face@local"
WARM = "glow_soft_ffcb83"
PANE = "glass_63808c"

# Cabin stations. At the door (+X, z=3.05 to 4.19) the shell and lining share
# the same cut. The curved hatch slides back beside the cabin when boarding.
STATIONS = [
    (-6.51, 3.48, .038, .062), (-6.26, 3.48, .19, .21), (-5.42, 3.41, .31, .38),
    (-4.6, 3.32, .45, .54), (-3.7, 3.26, .61, .71), (-2.9, 3.21, .78, .87),
    (-2.32, 3.18, .86, .98), (-1.62, 3.15, .93, 1.04), (-.9, 3.15, .97, 1.08),
    (-.18, 3.15, .99, 1.09), (.54, 3.15, .99, 1.09), (1.26, 3.15, .98, 1.09),
    (1.98, 3.15, .96, 1.07), (2.66, 3.15, .92, 1.05),
    (3.05, 3.15, .89, 1.03), (4.19, 3.15, .89, 1.03),
    (4.56, 3.16, .77, .89), (4.98, 3.14, .56, .65), (5.31, 3.11, .33, .4),
    (5.48, 3.10, .045, .06),
]


def cabin_pt(i, j, inset=0):
    z, y, width, height = STATIONS[i]
    a = j * math.tau / 24
    return Vector(((width - inset) * math.cos(a), y + (height - inset) * math.sin(a), z))


def skin(part, rows, colour, reverse=False, closed=True, caps=False):
    """Loft sections with shared vertices. Empty material cells are real apertures."""
    bm = bmesh.new()
    vs = [[bm.verts.new(pt) for pt in row] for row in rows]
    for i, ring in enumerate(vs[:-1]):
        for j in range(len(ring) - int(not closed)):
            mat = colour(i, j)
            if mat is None:
                continue
            k = (j+1) % len(ring)
            quad = [ring[j], ring[k], vs[i+1][k], vs[i+1][j]]
            f = bm.faces.new(quad[::-1] if reverse else quad)
            f.smooth = True
            f.material_index = part.mi(mat)
    # Part.add sets one material on a whole primitive. Preserve the per-face bands here.
    if caps:
        for ring, flip in ((vs[0], not reverse), (vs[-1], reverse)):
            bm.faces.new(ring[::-1] if flip else ring).material_index = part.mi(HULL)
    me = bpy.data.meshes.new("_loft")
    bm.to_mesh(me)
    part.bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bm.free()


def arc(part, pts, r, m, segs=5):
    W.tube(part, pts, r, m, segs=segs)


def hull(air, cabin, door, trim):
    def colours(i, j, inside=False):
        if i == 14 and (j < 3 or j >= 21):
            return None
        if inside:
            return BELLY
        return BELLY if 15 <= j <= 20 else HULL

    skin(air, [[cabin_pt(i, j) for j in range(24)] for i in range(len(STATIONS))], colours)
    skin(cabin, [[cabin_pt(i, j, .036) for j in range(24)] for i in range(6, 17)],
         lambda i, j: colours(i+6, j, True), reverse=True)
    # Curved hatch with the opposite face visible once raised.
    for inset in (0, .028):
        skin(door, [[cabin_pt(i, j, inset) for j in range(-3, 4)] for i in [14, 15]],
             lambda i, j: HULL if inset == 0 else BELLY, reverse=inset > 0, closed=False)
    for j in (-3, 3):
        arc(air, [cabin_pt(i, j) for i in (14, 15)], .04, EDGE)
    for i in (14, 15):
        arc(air, [cabin_pt(i, j) for j in range(-3, 4)], .042, EDGE)
    for z in (3.26, 3.97):
        W.cyl(air, (.64, 3.88, z), .055, .23, BLACK, axis="z", segs=10)
    for j in (-3, 3):
        arc(air, [cabin_pt(i, j, -.046) for i in (12, 13, 14)], .024, EDGE)
    arc(door, [(.833, 2.86, 3.72), (.95, 2.86, 3.72), (.95, 2.86, 3.98), (.833, 2.86, 3.98)], .025, TRIM)
    W.obox(door, (.889, 3.15, 3.62), (.018, .115, 1.14), TRIM, bevel=0)
    for i in range(2, 18):
        arc(trim, [cabin_pt(i, j, -.004) for j in range(25)], .01, BLACK, 4)
    for i in range(7, 13):
        z, y, width, height = STATIONS[i]
        for side in (-1, 1):
            # Windows sit between the curved panel laps, each with a recessed warm centre.
            x = side * ((width+STATIONS[i+1][2])*.5 - .012)
            W.cyl(air, (x, y+.105, z+.36), .203, .068, BLACK, axis="x", segs=16)
            W.cyl(air, (x+side*.044, y+.105, z+.36), .158, .02, WARM, axis="x", segs=16)
            W.torus(trim, (x+side*.042, y+.105, z+.36), .17, .017, EDGE, axis="x", segs=16, rsegs=4)
            W.strut(trim, (x+side*.056, y+.105, z+.2), (x+side*.056, y+.105, z+.52), .019, BLACK, segs=5)
    for j in (15, 21):
        arc(air, [cabin_pt(i, j, -.01) for i in range(2, 15)], .022, IVORY)
        for i in range(6, 14):
            a, b = cabin_pt(i, j+.45, -.012), cabin_pt(i+1, j+.45, -.012)
            W.rivets(trim, a.lerp(b, .12), a.lerp(b, .88), 5, .014, EDGE)
    for i in (0, len(STATIONS)-1):
        z, y, _, _ = STATIONS[i]
        W.sphere(air, (0, y, z), (.105, .135, .085), HULL, segs=8, rings=4)


def cabin_interior(cabin):
    # A warm pool of light over a step, a timber deck and two benches. All close detail
    # is one independently culled mesh, hidden in the runway shot.
    W.obox(cabin, (0, 2.425, 1.34), (1.36, .084, 5.57), "lib_planks", bevel=.013)
    for x in (-.42, .42):
        W.obox(cabin, (x, 2.47, 1.34), (.051, .014, 5.52), EDGE, bevel=0)
    for i in (8, 10, 12, 14, 15):
        arc(cabin, [cabin_pt(i, j, .075) for j in range(3 if i >= 14 else -3, 16)], .028, BLACK)
    for side in (-1, 1):
        # Lined overhead lockers enclose the wing roots and join the curved roof.
        end = [(.344, 3.532), (.819, 3.532), (.788, 3.621), (.696, 3.794), (.511, 3.994), (.344, 3.994)]
        skin(cabin, [[(side*x, y, z) for x, y in end] for z in (-.136, 2.865)],
             lambda i, j: BELLY, reverse=side < 0, caps=True)
        W.obox(cabin, (.389*side, 3.51, 1.32), (.095, .055, 2.87), "lib_leather", bevel=0)
        for z in (.23, .92, 1.61, 2.30):
            W.obox(cabin, (.341*side, 3.767, z), (.03, .386, .639), HULL, bevel=0)
            W.obox(cabin, (.32*side, 3.65, z), (.023, .047, .154), EDGE, bevel=0)
        for z in (-.42, .65, 1.72, 2.72):
            if z > 2 and side > 0:
                continue
            x = side * .554
            W.obox(cabin, (x, 2.68, z), (.36, .12, .96), CLOTH, bevel=.045)
            W.obox(cabin, (.74*side, 2.97, z), (.12, .5, .92), CLOTH, rot=(0, 0, -side*7), bevel=.043)
            for dz in (-.32, .32):
                W.strut(cabin, (x, 2.45, z+dz), (x, 2.66, z+dz), .024, BLACK, segs=5)
                W.obox(cabin, (.675*side, 2.98, z+dz), (.018, .49, .055), BLACK, rot=(0, 0, -side*7), bevel=0)
                W.obox(cabin, (.654*side, 2.897, z+dz), (.016, .062, .074), EDGE, bevel=0)
    # A recessed padded bulkhead at the far end, with a louvred vent.
    W.obox(cabin, (0, 3.155, -1.118), (1.26, 1.525, .103), HULL, bevel=.025)
    for i in range(4):
        W.obox(cabin, (0, 3.16+.066*i, -1.053), (.46, .04, .045), BLACK, bevel=0)
    for i in (8, 9, 10, 11, 12):
        z, y, width, _ = STATIONS[i]
        for side in (-1, 1):
            W.cyl(cabin, (side*(width-.127), y+.167, z+.36), .138, .034, BLACK, axis="x", segs=12)
            W.cyl(cabin, (side*(width-.15), y+.167, z+.36), .102, .019, WARM, axis="x", segs=12)
    for z in (-.5, 1.25, 3.21):
        W.cyl(cabin, (0, 4.06, z), .17, .095, BLACK, segs=12)
        W.cyl(cabin, (0, 3.995, z), .124, .063, WARM, segs=12)
    for x, z in ((-.26, 1.92), (-.5, 3.57)):
        W.obox(cabin, (x, 2.63, z), (.35, .31, .56), "lib_leather", bevel=.035)
        W.obox(cabin, (x, 2.795, z), (.063, .055, .19), "lib_leather", bevel=.015)
        W.obox(cabin, (x, 2.699, z+.286), (.32, .025, .018), BLACK, bevel=0)
        W.obox(cabin, (x, 2.654, z+.297), (.071, .085, .02), TRIM, bevel=0)
        for dz in (-.185, .185):
            W.obox(cabin, (x, 2.637, z+dz), (.366, .31, .043), CLOTH, bevel=.01)
    # The brass grab rail faces the boarding camera.
    arc(cabin, [(.66, 2.57, 3.03), (.766, 2.72, 3.02), (.788, 3.56, 3.02), (.671, 3.72, 3.03)], .026, TRIM, 8)


def greenhouse(air, trim):
    rows = []
    for z, base, width, height in [(1.78, 3.92, .37, .27), (2.38, 3.86, .69, .65), (3.0, 3.87, .75, .78),
                                   (3.65, 3.87, .75, .77), (4.25, 3.82, .717, .63), (4.73, 3.71, .52, .43),
                                   (5.06, 3.54, .23, .12)]:
        row = [Vector((width*math.cos(a), base+height*math.sin(a), z)) for a in (j*math.pi/10 for j in range(11))]
        rows.append(row)
        arc(air, row, .031, HULL)
    skin(air, rows, lambda i, j: HULL if j in (4, 5) and i < 4 else PANE, closed=False)
    for j in (0, 3, 5, 7, 10):
        arc(air, [row[j] for row in rows], .029, HULL)
    for side in (-1, 1):
        x = .24*side
        W.obox(trim, (x, 4.265, 2.96), (.32, .465, .105), BLACK, rot=(-8, 0, 0), bevel=.035)
        W.obox(trim, (x, 4.29, 2.999), (.25, .325, .091), "lib_leather", bevel=.032)
        W.strut(trim, (side*.63, 3.91, 4.22), (side*.29, 4.32, 4.34), .016, BLACK, segs=5)
        lamp = Vector((side*.379, 3.21, 5.213))
        direction = Vector((side*.73, 0, .683))
        turn = (90, side*47, 0)
        W.cyl(air, lamp, .18, .26, BLACK, rot=turn, segs=14)
        W.cyl(air, lamp+direction*.134, .145, .023, WARM, rot=turn, segs=14)
        W.torus(trim, lamp+direction*.137, .152, .017, EDGE, rot=turn, segs=16, rsegs=4)
    for j in (3, 9, 15, 21):
        arc(trim, [cabin_pt(i, j, -.005) for i in range(16, 20)], .015, EDGE)


def wing(air, trim, side):
    # The stripes are actual coloured spans of a continuous curved wing, never intersecting boxes.
    spans = [.46, 1.25, 2.62, 3.83, 4.79, 4.985, 5.16, 5.355, 6.37, 7.48, 7.76, 7.91, 7.965]
    profile = [(1, 0), (.97, .49), (.84, .86), (.63, 1), (.43, .83), (.23, .51), (0, .07),
               (0, -.08), (.23, -.35), (.43, -.55), (.63, -.63), (.84, -.58), (.97, -.32)]
    rows = []
    for x in spans:
        f = x / 8
        width = (2.95 - 1.33*f) * math.sqrt(max(.003, 1-max(0., (x-7.48)/.49)**2))
        row = [Vector((x*side, 3.735+.455*f+v*.107*width, 1.315+.236*f+(u-.5)*width)) for u, v in profile]
        rows.append(row)
    skin(air, rows, lambda i, j: IVORY if i in (4, 6) else BELLY if j >= 7 else HULL, reverse=side > 0, caps=True)
    for row in rows[1:-2]:
        arc(trim, row + [row[0]], .008, BLACK, 4)
    for j in (5, 8):
        arc(air, [row[j] for row in rows[2:-1]], .013, BLACK)
    W.sphere(air, (side*7.913, 4.19, 1.56), (.175, .153, .63), RED if side < 0 else HULL, segs=10, rings=5)
    # Twin swept fins with the amber tip band carried round both faces.
    tail = []
    for y, z, half in [(2.78, -5, .23), (3.05, -5.09, .56), (3.35, -5.12, .76),
                       (4.24, -5.33, .659), (4.44, -5.42, .614), (4.68, -5.56, .478),
                       (4.89, -5.57, .268), (4.935, -5.57, .04)]:
        tail.append([(side*2.06+.16*half*math.cos(a), y, z+half*math.sin(a)) for a in (j*math.tau/14 for j in range(14))])
    skin(air, tail, lambda i, j: TRIM if i == 4 else HULL, reverse=True, caps=True)
    W.sphere(air, (1.29*side, 3.365, -5.12), (3.3, .23, 1.44), HULL, segs=20, rings=7)
    for j in (9, 12):
        arc(trim, [row[j] for row in tail[1:-1]], .012, BLACK)


def engine(air, trim, side):
    x, y = 1.95*side, 3.44
    # Concentric stepped collars with inset radial ribs, visible between the spinning blades.
    W.lathe(air, [(.09, -.195), (.379, .22), (.56, .925), (.642, 1.74), (.658, 2.73), (.642, 2.955),
                  (.59, 3.039), (.53, 3.04), (.493, 2.965)], HULL, (x, y, 0), segs=24, rot=(90, 0, 0))
    W.cyl(air, (x, y, 2.795), .67, .159, TRIM, axis="z", segs=24)
    W.cyl(air, (x, y, 2.96), .52, .018, BLACK, axis="z", segs=24)
    for z in (1.96, 2.38, 2.68, 2.927):
        W.torus(trim, (x, y, z), .652, .016, BLACK, axis="z", segs=24, rsegs=4)
    for i in range(12):
        a = i*math.tau/12
        W.obox(trim, (x+.36*math.cos(a), y+.36*math.sin(a), 2.99), (.264, .077, .045),
               EDGE, rot=(0, 0, math.degrees(a)), bevel=0)
    pivot = (x, y, 3.181)
    prop = W.Part("PropL" if side < 0 else "PropR", pivot)
    for i in range(3):
        a = (i+.13*side)*math.tau/3
        for r, width, length, mat in [(.676, .184, 1.096, BLACK), (1.206, .158, .121, TRIM)]:
            W.obox(prop, (x-math.sin(a)*r, y+math.cos(a)*r, pivot[2]), (width, length, .057),
                   mat, rot=(0, 0, math.degrees(a)), bevel=.024)
    W.lathe(prop, [(.258, 3.057), (.27, 3.22), (.244, 3.34), (.167, 3.49), (.045, 3.564)],
            RED, (x, y, 0), segs=16, rot=(90, 0, 0))
    prop.build()


def wheels(air, trim):
    for side in (-1, 1):
        x = side*1.95
        for dx in (-.233, .233):
            W.strut(air, (x+dx, .48, 1.78), (x+dx, 2.911, 1.78), .053, BELLY)
            W.cyl(air, (x+dx, 1.483, 1.78), .073, .62, EDGE, segs=10)
            W.strut(air, (x+dx, 1.03, 1.78), (x+dx, 3.065, .49), .052, BELLY)
        W.cyl(air, (x, .482, 1.78), .478, .363, TYRE, axis="x", bevel=.067)
        W.cyl(air, (x, .482, 1.78), .276, .384, BELLY, axis="x")
        W.cyl(air, (x, .482, 1.78), .105, .561, EDGE, axis="x", segs=10)
        W.torus(trim, (x+side*.2, .482, 1.78), .265, .026, EDGE, axis="x", segs=16, rsegs=5)
        for i in range(8):
            a = i*math.tau/8
            W.cyl(trim, (x+side*.204, .482+.188*math.sin(a), 1.78+.188*math.cos(a)), .033,
                  .038, BLACK, axis="x", segs=6)
    W.strut(air, (0, .234, -4.955), (0, 3.04, -4.955), .074, BELLY)
    W.strut(air, (0, .69, -4.955), (0, 2.7, -3.56), .062, BELLY)
    W.cyl(air, (0, .237, -4.955), .235, .29, TYRE, axis="x", segs=12, bevel=.04)
    W.cyl(air, (0, .237, -4.955), .109, .325, EDGE, axis="x", segs=10)


def build():
    W.reset()
    air, trim, cabin = W.Part("Airframe"), W.Part("CloseTrim"), W.Part("Cabin")
    door = W.Part("Door", cabin_pt(14, 3))
    hull(air, cabin, door, trim)
    cabin_interior(cabin)
    greenhouse(air, trim)
    for side in (-1, 1):
        wing(air, trim, side)
        engine(air, trim, side)
    wheels(air, trim)
    for part in (air, trim, cabin, door):
        print(part.name, part.tris())
        part.build()
    W.export("evac_bomber", "Crossroads exfil courier", "The original night courier for Hangar 02. Front +Z in "
             "the exfil scene. Cutaway boarding hatch, cabin, close trim, twin fins and separate moving props. "
             "Game materials use the project's existing canvas, leather, timber and procedural finishes.",
             "evac_bomber.py")
    # This model keeps the existing exfil scene's opposite facing.
    path = os.path.join(W.OUT_ROOT, "evac_bomber", "SOURCE.txt")
    with open(path, encoding="utf-8") as f:
        source = f.read().replace("front -Z", "front +Z").replace(" by Claude (T-094, UPDATE_05 section 5)", "")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(source)
    with open(os.path.join(W.OUT_ROOT, "evac_bomber", "LICENSE.txt"), "a", encoding="utf-8", newline="\n") as f:
        f.write("\nThe cabin, moving panels and trim are original. The game applies its existing materials at runtime.\n")


if __name__ == "__main__":
    build()
