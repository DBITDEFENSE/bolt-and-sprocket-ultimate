"""The Duesenlaeufer's rocket pack (T-295): a field-built WW2-era jump rig strapped to a zombie's back.

    blender -b -P tools_src/blender/world/jetpack.py

Writes assets/ours/world/jetpack/model.glb: two riveted propellant bottles in olive drab on a bent steel back frame,
banded with leather straps, a combustion pot and a scorched bell nozzle under each bottle, a bent intake pipe
climbing out of the left bottle over the shoulder to a funnel by the jaw, a hand-wheel valve and a pressure gauge
between the bottles, a riveted cross-brace, shoulder straps over to the chest and a webbing belt round the waist.
No markings, no insignia.

Frame (JetpackZombies.attach_pack): metres, +Y up; origin = the middle of the wearer's back at chest height; the
pack sits at +Z (behind the wearer) and the straps reach forward to -Z (over the chest). Anchors NozzleL / NozzleR sit
at each nozzle's mouth, pointing down: the game hangs the thruster flames there.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wo_lib as W  # noqa: E402

OD = "mats_olive_drab"
TANK_X = 0.09
TANK_Z = 0.115
TANK_R = 0.068
TANK_Y0, TANK_Y1 = -0.24, 0.24


def bottle(p, sx):
    x = sx * TANK_X
    # the bottle: a lathe with domed ends, olive paint
    prof = [(0.0, TANK_Y0 - 0.03), (TANK_R * 0.55, TANK_Y0 - 0.025), (TANK_R * 0.9, TANK_Y0 - 0.01), (TANK_R, TANK_Y0 + 0.02),
            (TANK_R, TANK_Y1 - 0.02), (TANK_R * 0.9, TANK_Y1 + 0.01), (TANK_R * 0.55, TANK_Y1 + 0.03), (0.0, TANK_Y1 + 0.035)]
    W.lathe(p, prof, OD, c=(x, 0.0, TANK_Z), segs=14)
    # a weld seam and two leather bands with steel buckles
    W.torus(p, (x, 0.02, TANK_Z), TANK_R + 0.002, 0.004, "mats_steel", segs=14, rsegs=4)
    for by in (-0.14, 0.15):
        W.torus(p, (x, by, TANK_Z), TANK_R + 0.006, 0.009, "lib_leather", segs=14, rsegs=4)
        W.obox(p, (x + sx * 0.05, by, TANK_Z + 0.045), (0.022, 0.03, 0.012), "mats_steel", (0, sx * 45, 0), 0.002)
    # the neck and a small cap on top
    W.cyl(p, (x, TANK_Y1 + 0.05, TANK_Z), 0.022, 0.03, "mats_brass", segs=10)
    W.cyl(p, (x, TANK_Y1 + 0.07, TANK_Z), 0.028, 0.012, "mats_steel", segs=10, bevel=0.003)
    # the combustion pot and the bell nozzle under it, scorched
    W.cyl(p, (x, TANK_Y0 - 0.06, TANK_Z), 0.034, 0.05, "mats_steel", segs=12, bevel=0.004)
    bell = [(0.022, TANK_Y0 - 0.085), (0.026, TANK_Y0 - 0.1), (0.036, TANK_Y0 - 0.13), (0.052, TANK_Y0 - 0.17), (0.058, TANK_Y0 - 0.185)]
    W.lathe(p, bell, "mats_char", c=(x, 0.0, TANK_Z), segs=14, cap_lo=False, cap_hi=False)
    W.torus(p, (x, TANK_Y0 - 0.185, TANK_Z), 0.058, 0.004, "mats_chrome_worn", segs=14, rsegs=4)
    # a feed pipe from the bottle's foot to the pot
    W.tube(p, [(x - sx * 0.04, TANK_Y0 + 0.01, TANK_Z - 0.03), (x - sx * 0.05, TANK_Y0 - 0.04, TANK_Z - 0.02),
               (x - sx * 0.02, TANK_Y0 - 0.06, TANK_Z)], 0.008, "mats_copper", segs=6)
    W.anchor("Nozzle" + ("L" if sx < 0 else "R"), (x, TANK_Y0 - 0.19, TANK_Z))


def build():
    p = W.Part("Body")
    # the back frame: two bent steel uprights and three rungs, a riveted brace across
    for sx in (-1.0, 1.0):
        W.tube(p, [(sx * 0.15, -0.26, 0.02), (sx * 0.16, 0.0, 0.03), (sx * 0.15, 0.24, 0.02), (sx * 0.12, 0.3, 0.0)],
               0.012, "mats_steel", segs=6)
    for ry in (-0.2, 0.05, 0.22):
        W.strut(p, (-0.15, ry, 0.025), (0.15, ry, 0.025), 0.018, "mats_steel", False)
    W.obox(p, (0.0, -0.06, 0.05), (0.2, 0.05, 0.012), "mats_steel", (0, 0, 12), 0.003)
    W.rivets(p, (-0.09, -0.07, 0.057), (0.09, -0.04, 0.057), 5, 0.006)
    # a canvas back pad against the wearer
    W.box(p, (-0.14, -0.22, -0.005), (0.14, 0.2, 0.018), "lib_canvas", 0.006)
    for sx in (-1.0, 1.0):
        bottle(p, sx)
    # between the bottles: the hand-wheel valve, a manifold and a pressure gauge
    W.tube(p, [(-TANK_X, TANK_Y1 + 0.06, TANK_Z), (0.0, TANK_Y1 + 0.09, TANK_Z + 0.01), (TANK_X, TANK_Y1 + 0.06, TANK_Z)],
           0.01, "mats_copper", segs=6)
    W.cyl(p, (0.0, TANK_Y1 + 0.11, TANK_Z + 0.01), 0.012, 0.04, "mats_brass", segs=8)
    W.torus(p, (0.0, TANK_Y1 + 0.135, TANK_Z + 0.01), 0.032, 0.005, "mats_red_paint", segs=12, rsegs=4)
    for k in range(3):
        a = math.tau * k / 3.0
        W.strut(p, (0.0, TANK_Y1 + 0.135, TANK_Z + 0.01),
                (math.cos(a) * 0.03, TANK_Y1 + 0.135, TANK_Z + 0.01 + math.sin(a) * 0.03), 0.004, "mats_red_paint", True, 4)
    W.cyl(p, (0.0, 0.0, TANK_Z + 0.075), 0.03, 0.018, "mats_steel", axis="z", segs=12, bevel=0.003)
    W.cyl(p, (0.0, 0.0, TANK_Z + 0.085), 0.024, 0.003, "mats_gauge_face", axis="z", segs=12)
    W.strut(p, (0.0, 0.0, TANK_Z + 0.088), (0.012, 0.012, TANK_Z + 0.088), 0.002, "mats_black_paint", True, 4)
    W.tube(p, [(0.0, 0.03, TANK_Z + 0.06), (0.0, 0.1, TANK_Z + 0.05), (0.0, TANK_Y1 + 0.08, TANK_Z + 0.02)], 0.006, "mats_copper", segs=5)
    # the bent intake: out of the left bottle, up over the shoulder, a funnel mouth by the jaw
    W.tube(p, [(-TANK_X - 0.02, TANK_Y1 - 0.02, TANK_Z + 0.04), (-0.13, TANK_Y1 + 0.08, 0.09), (-0.15, 0.36, 0.02),
               (-0.155, 0.38, -0.06), (-0.15, 0.33, -0.13)], 0.016, "mats_steel", segs=8)
    W.lathe(p, [(0.016, 0.0), (0.024, 0.03), (0.04, 0.06)], "mats_steel", c=(-0.15, 0.3, -0.15), segs=10,
            rot=(160, 0, 0), cap_lo=False, cap_hi=False)
    W.torus(p, (-0.15, 0.36, 0.02), 0.019, 0.004, "mats_brass", axis="z", rot=(0, 90, 0), segs=10, rsegs=4)
    # shoulder straps over to the chest, a buckle on each, a chest strap between them
    for sx in (-1.0, 1.0):
        W.tube(p, [(sx * 0.1, 0.22, 0.0), (sx * 0.11, 0.31, -0.04), (sx * 0.11, 0.3, -0.16), (sx * 0.1, 0.14, -0.26),
                   (sx * 0.09, -0.08, -0.27)], 0.018, "lib_leather", segs=6)
        W.obox(p, (sx * 0.1, 0.12, -0.272), (0.04, 0.034, 0.01), "mats_steel", None, 0.002)
    W.tube(p, [(-0.1, 0.08, -0.272), (0.0, 0.075, -0.279), (0.1, 0.08, -0.272)], 0.012, "lib_canvas", segs=5)
    # the webbing belt round the waist (behind and forward round the hips)
    belt = []
    for k in range(13):
        a = math.pi * (k / 12.0)
        belt.append((math.cos(a) * 0.18, -0.25, -0.13 + math.sin(a) * 0.13))
    W.tube(p, list(reversed(belt)), 0.02, "lib_canvas", segs=5)
    W.obox(p, (0.0, -0.25, -0.0), (0.06, 0.04, 0.012), "mats_brass", None, 0.002)
    p.build()


if __name__ == "__main__":
    W.reset()
    build()
    W.export("jetpack", "Duesenlaeufer rocket pack",
             "the jetpack zombie's field-built jump rig: twin olive bottles, bell nozzles, a bent intake, straps (T-295)",
             "jetpack.py")
