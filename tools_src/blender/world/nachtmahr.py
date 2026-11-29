"""The Nachtmahr: the flying demon that hunts the Ho 229 in the air (T-295, the owner: "THEY WILL ALSO BE ATTACKED BY
FLYING DEMONS AND THEY WILL GET INTO DOG FIGHTS").

    blender -b -P tools_src/blender/world/nachtmahr.py

Writes assets/ours/world/nachtmahr/model.glb: a gaunt, horned, long-armed thing in its flying pose (the body level,
head forward toward -Z, the legs and a barbed tail trailing toward +Z), on two bat wings of membrane stretched over
finger bones. Our own work, from primitives only.

Parts (the game animates them, gravelight/enemies/nachtmahr.gd):
  Body    torso, head, horns, jaw, arms with claws, legs with talons, tail, spine ridge
  WingL   the left wing, pivot at the left shoulder (it flaps about the body's Z axis)
  WingR   the right wing, pivot at the right shoulder
  Eyes    the two embers (a neon slot: they glow in the dark)
Frame: metres, +Y up, front -Z, origin = the body's centre. Wingspan about 4.4 m, nose to tail about 2.9 m.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wo_lib as W  # noqa: E402

SKIN = W.paint("2a201c")
HIDE = W.paint("3a2622")
MEMBRANE = W.paint("4a1c18")
BONE = W.paint("c4b392")
EYE = "neon_ff3a12"


def _ccw(pts):
    a = 0.0
    for i in range(len(pts)):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % len(pts)]
        a += x0 * y1 - x1 * y0
    return pts if a > 0.0 else list(reversed(pts))


def wing(side):
    s = -1.0 if side == "L" else 1.0
    sh = (0.24 * s, 0.12, -0.05)
    p = W.Part("Wing" + side, pivot=sh)
    wrist = (1.15 * s, 0.3, -0.38)
    tip = (2.2 * s, 0.14, 0.05)
    fingers = [(2.02 * s, 0.06, 0.62), (1.6 * s, 0.05, 0.9), (1.08 * s, 0.05, 0.98)]
    # the arm of the wing: shoulder -> wrist (thick), wrist -> tip and the fingers (thin bones)
    W.tube(p, [sh, ((sh[0] + wrist[0]) * 0.5, 0.26, -0.3), wrist], 0.055, HIDE, 8)
    W.tube(p, [wrist, ((wrist[0] + tip[0]) * 0.5, 0.26, -0.22), tip], 0.03, BONE, 6)
    for f in fingers:
        W.tube(p, [wrist, ((wrist[0] + f[0]) * 0.5, 0.16, (wrist[2] + f[2]) * 0.5), f], 0.02, BONE, 5)
    # the thumb claw at the wrist
    W.cyl(p, (wrist[0] + 0.03 * s, wrist[1] + 0.05, wrist[2] - 0.1), 0.03, 0.18, BONE, rot=(-70, 0, 0), r2=0.002, segs=6)
    # the membrane: shoulder, wrist, tip, the finger ends, the flank (x, z on the plane), a thin plate at y ~0.1
    pts = [(sh[0], sh[2]), (wrist[0], wrist[2]), (tip[0], tip[2])] + [(f[0], f[2]) for f in fingers] + [(0.26 * s, 0.55)]
    # scalloped trailing edge between the finger ends
    scal = []
    for i, q in enumerate(pts):
        scal.append(q)
        if 2 <= i < len(pts) - 1:
            n = pts[i + 1]
            scal.append(((q[0] + n[0]) * 0.5 - 0.05 * s, (q[1] + n[1]) * 0.5 - 0.12))
    W.prism(p, _ccw(scal), -0.012, 0.012, MEMBRANE, rot=(90, 0, 0), c=(0.0, 0.12, 0.0))
    p.build()


def body():
    p = W.Part("Body")
    # torso: a gaunt, ribbed barrel lying level
    W.sphere(p, (0.0, 0.08, 0.08), (0.46, 0.4, 1.05), SKIN, 14, 8)
    for k in range(5):
        z = -0.3 + k * 0.14
        W.torus(p, (0.0, 0.05, z), 0.2 - 0.012 * k, 0.018, HIDE, axis="z", segs=12, rsegs=4, arc=200.0, rot=(0, 0, 170))
    # neck and head
    W.tube(p, [(0.0, 0.12, -0.38), (0.0, 0.2, -0.52)], 0.09, SKIN, 8)
    W.sphere(p, (0.0, 0.22, -0.64), (0.27, 0.25, 0.33), SKIN, 12, 8)
    W.sphere(p, (0.0, 0.14, -0.76), (0.18, 0.12, 0.22), HIDE, 10, 6)   # the long jaw
    for i in range(6):   # teeth
        x = -0.06 + i * 0.024
        W.cyl(p, (x, 0.1, -0.85 + abs(x) * 0.6), 0.008, 0.05, BONE, r2=0.001, segs=4)
    # horns: two swept-back curves
    for s in (-1.0, 1.0):
        W.cyl(p, (0.09 * s, 0.34, -0.62), 0.045, 0.16, BONE, rot=(55, 0, -25 * s), r2=0.03, segs=8)
        W.cyl(p, (0.15 * s, 0.42, -0.5), 0.03, 0.2, BONE, rot=(85, 0, -35 * s), r2=0.004, segs=8)
    # arms: hanging forward and down, long fingers ending in claws
    for s in (-1.0, 1.0):
        sh = (0.2 * s, 0.04, -0.24)
        el = (0.3 * s, -0.24, -0.42)
        ha = (0.24 * s, -0.33, -0.78)
        W.tube(p, [sh, el], 0.05, SKIN, 7)
        W.tube(p, [el, ha], 0.04, SKIN, 7)
        for k in (-1, 0, 1):
            f0 = (ha[0] + 0.03 * k, ha[1] - 0.02, ha[2] - 0.04)
            f1 = (ha[0] + 0.05 * k, ha[1] - 0.09, ha[2] - 0.18)
            W.tube(p, [f0, f1], 0.012, HIDE, 5)
            W.cyl(p, (f1[0], f1[1] - 0.03, f1[2] - 0.03), 0.012, 0.08, BONE, rot=(-130, 0, 0), r2=0.001, segs=5)
    # legs: trailing behind, talons curled
    for s in (-1.0, 1.0):
        hip = (0.14 * s, 0.0, 0.5)
        kn = (0.2 * s, -0.16, 0.86)
        ft = (0.15 * s, -0.08, 1.24)
        W.tube(p, [hip, kn], 0.06, SKIN, 7)
        W.tube(p, [kn, ft], 0.04, SKIN, 7)
        for k in (-1, 0, 1):
            W.cyl(p, (ft[0] + 0.03 * k, ft[1] - 0.04, ft[2] + 0.06), 0.012, 0.09, BONE, rot=(120, 0, 0), r2=0.001, segs=5)
    # the tail and its barb
    tail = [(0.0, 0.06, 0.6), (0.0, -0.06, 1.1), (0.0, -0.08, 1.6), (0.0, 0.02, 2.0), (0.0, 0.1, 2.25)]
    W.tube(p, tail, 0.05, SKIN, 7)
    W.prism(p, [(0.0, 0.0), (0.12, 0.08), (0.0, 0.28), (-0.12, 0.08)], -0.012, 0.012, BONE, rot=(90, 0, 0), c=(0.0, 0.1, 2.22))
    # a ridge of spines down the back
    for k in range(7):
        z = -0.42 + k * 0.17
        W.cyl(p, (0.0, 0.27 - abs(z) * 0.06, z), 0.022, 0.12, BONE, rot=(20, 0, 0), r2=0.002, segs=5)
    p.build()


def eyes():
    p = W.Part("Eyes", shadows=False)
    for s in (-1.0, 1.0):
        W.dot(p, (0.075 * s, 0.25, -0.78), 0.033, EYE, 8)
    p.build()


if __name__ == "__main__":
    W.reset()
    body()
    wing("L")
    wing("R")
    eyes()
    W.export("nachtmahr", "Nachtmahr (flying demon)", "the T-295 flying demon in its flight pose: horned, long-armed, bat wings on finger bones, ember eyes; parts Body, WingL, WingR, Eyes",
             "nachtmahr.py")
