"""The Nachtmahr: the flying demon that hunts the Ho 229 in the air (T-295, the owner: "THEY WILL ALSO BE ATTACKED BY
FLYING DEMONS AND THEY WILL GET INTO DOG FIGHTS") and, since UPDATE 36 (T-420), snatches players off the ground.

    blender -b -P tools_src/blender/world/nachtmahr.py

Writes assets/ours/world/nachtmahr/model.glb. T-420 redesign (the owner: "the demon's design needs work"): a man's
proportions on a bat's build. An emaciated human body in its flying pose (lying level, belly down, head raised to look
forward toward -Z, the long legs trailing toward +Z): a ribcage you can count, a sunken belly, bony hips, a ridge of
spurs down the spine; long arms reaching forward and down, ending in hooked hands; long legs ending in hooked talons
(both read as able to grip: the snatch lifts a player by the shoulders); two bat wings of dark membrane stretched over
finger bones, with a thumb claw at each wrist, a scalloped, tattered trailing edge and V-shaped rents (the left wing
the worse torn).
The face is made for the close-up of the snatch (0.6 to 1 m from the camera): a gas mask of weathered rubberised canvas
fused into the skin (a raw seam and a lumpy welt of skin grow over its rim, tongues of flesh creep across it, its
straps have sunk into the scalp under bridges of skin, it has split low on both cheeks with grey skin bulging through).
STAUB was the airborne agent in the Lazarus lore (docs/LAZARUS.md), so this is the mask the thing was wearing when it
was still a man, and it never came off. Two round eyepieces in steel rims stand proud of the mask: the right glass is
cracked in a spider web from an impact by its rim, the left is shattered open; behind them sit pale, bloodshot human
eyes with red-glowing irises and pinprick pupils, lit from behind by a thin red rim. Below the mask the jaw has
unhinged: it hangs far open past the mask's torn lower edge, long crooked needle teeth above and below, a swollen
tongue in its trough, a black throat behind; and it took the mask's chin with it: the ribbed filter canister is fused
into the chin, skin grown round its neck (shut the jaw and the canister sits where a respirator's would).
No insignia, no lettering. Our own work, from primitives only.

Parts (flat children of the scene root; each node's origin is its pivot; gravelight/enemies/nachtmahr.gd):
  Body      torso, neck, head, the mask with its eyepiece rims, glass and cracks, the upper teeth and the throat,
            the arms to the wrists, the legs with their talons. Pivot (0, 0, 0).
  WingL     the left wing (x < 0), pivot at the left shoulder root (-0.24, 0.12, -0.05). The game flaps it about
            the body's Z axis (rotation.z; a positive angle on WingR / negative on WingL raises the tip).
  WingR     the right wing, pivot at the right shoulder root (0.24, 0.12, -0.05).
  Eyes      the red light behind the eyes: a thin glowing ring round the back of each eyeball (neon slot
            neon_ff3a12, as before; the irises use the same slot).
  EyeBallL  the left eye, pivot at the eyeball's centre (-0.059, 0.254, -0.804): it bulges through the broken glass
            and looks a little off to the side and down. Rotate an EyeBall node to roll the eye behind the glass.
  EyeBallR  the right eye, pivot at the eyeball's centre (0.056, 0.253, -0.796), behind the cracked glass.
  Jaw       the lower jaw with its teeth and tongue, the chin cup of the mask and the fused filter canister, pivot at
            the jaw hinge (0, 0.15, -0.62). It is modelled hanging open; rotation.x < 0 opens it wider, about
            +0.65 rad shuts it against the mask.
  HandL     the left hand, pivot at the left wrist (-0.27, -0.50, -0.76); long fingers curled into hooks.
  HandR     the right hand, pivot at the right wrist (0.27, -0.50, -0.76).
Frame: metres, +Y up, front -Z, origin = the body's centre. Wingspan about 4.45 m (to the claws), hands to toe claws
about 2.75 m (the old barbed tail is gone: a man's proportions; the jet's hit volume comes from jet.json, not the mesh).
LODs: about 11.9k triangles in all; the import has meshes/generate_lods on, so Godot builds the mesh LODs itself.
Materials are paint_/glass_/neon_ colour keys (gravelight/world/materials.gd): paint is opaque and culls back faces,
so the wing membrane is built two-sided and the throat is a hollow seen from within.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import wo_lib as W  # noqa: E402

SKIN = W.paint("5e554b")        # sickly grey-brown
SKIN_PALE = W.paint("8a7e6d")   # skin drawn tight over bone: knuckles, knees, spurs
RIB = W.paint("736859")         # the ribs under the skin
HIDE = W.paint("3a302a")        # the darker hide: shoulder blades, wing roots, wing arms
SCAR = W.paint("5c2a24")        # raw welts where the mask grew in
MAW = W.paint("220a0a")
GUM = W.paint("5e1d1d")
TONGUE = W.paint("44161c")
TEETH = W.paint("cbbd96")
CLAW = W.paint("2f2822")
MEMBRANE = W.paint("4c2620")    # dark red-brown wing skin
VEIN = W.paint("2a1310")
FINGER = W.paint("7a6c5c")      # the wing's finger bones under thin skin
MASK = W.paint("3c3b30")        # weathered rubberised canvas
MASK_DARK = W.paint("25241e")
MASK_WORN = W.paint("4f4c3e")   # rubbed thin and faded
METAL = W.paint("58554c")       # tarnished steel rims
CANISTER = W.paint("4a5040")
SOCKET = W.paint("140606")
GLASS = W.glass("3a4a44")
CRACK = W.paint("c3cbc4")
EYE_WHITE = W.paint("d9cfb4")
PUPIL = W.paint("0b0707")
EYE = "neon_ff3a12"

UP = Vector((0.0, 1.0, 0.0))


# ================================================================== helpers (Godot frame)

def mir(q, s):
    return Vector((q[0] * s, q[1], q[2]))


def basis_y(n, hint=(0.0, 0.0, -1.0)):
    """A rotation taking local +Y to n (local -Z leans toward hint)."""
    y = W.V(n).normalized()
    h = W.V(hint).normalized()
    if abs(h.dot(y)) > 0.95:
        h = Vector((1.0, 0.0, 0.0)) if abs(y.x) < 0.9 else Vector((0.0, 0.0, 1.0))
    x = h.cross(y).normalized()
    z = x.cross(y).normalized()
    return Matrix((x, y, z)).transposed().to_4x4()


def ell(p, c, size, m, segs=10, rings=6, M=None, inside=False):
    """An ellipsoid of the given full size, rotated by M (local Y = the second size); inside: a hollow seen from within."""
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=segs, v_segments=rings, radius=0.5)
    sz = Vector(size) if not isinstance(size, (int, float)) else Vector((size, size, size))
    bmesh.ops.scale(tmp, vec=sz, verts=tmp.verts)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(W.V(c)) @ (M if M is not None else Matrix.Identity(4)),
                        verts=tmp.verts)
    if inside:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces)
    p.add(tmp, m, True)


def ttube(p, pts, radii, m, segs=6, caps=True, flat=1.0):
    """A tube through pts with a radius per point (0 = a point: tips of teeth and claws); flat < 1 squashes it."""
    P = [W.V(q) for q in pts]
    R = list(radii) if isinstance(radii, (list, tuple)) else [radii] * len(P)
    tmp = bmesh.new()
    rings = []
    prev = None
    for i, q in enumerate(P):
        if i == 0:
            t = (P[1] - P[0]).normalized()
        elif i == len(P) - 1:
            t = (P[-1] - P[-2]).normalized()
        else:
            t = (P[i] - P[i - 1]).normalized() + (P[i + 1] - P[i]).normalized()
            t = t.normalized() if t.length > 1e-6 else (P[i + 1] - P[i]).normalized()
        if prev is None:
            up = UP if abs(t.y) < 0.9 else Vector((1.0, 0.0, 0.0))
            n1 = t.cross(up).normalized()
        else:
            n1 = prev - t * prev.dot(t)
            n1 = n1.normalized() if n1.length > 1e-6 else t.cross(UP).normalized()
        prev = n1
        n2 = t.cross(n1).normalized()
        if R[i] <= 1e-5:
            rings.append([tmp.verts.new(q)])
        else:
            rings.append([tmp.verts.new(q + (n1 * math.cos(a) + n2 * (math.sin(a) * flat)) * R[i])
                          for a in (math.tau * k / segs for k in range(segs))])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(segs):
            k1 = (k + 1) % segs
            if len(r0) == 1 and len(r1) == 1:
                continue
            if len(r0) == 1:
                tmp.faces.new((r0[0], r1[k], r1[k1]))
            elif len(r1) == 1:
                tmp.faces.new((r0[k], r0[k1], r1[0]))
            else:
                tmp.faces.new((r0[k], r0[k1], r1[k1], r1[k]))
    if caps:
        if len(rings[0]) > 2:
            tmp.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 2:
            tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    p.add(tmp, m, True)


def revolve(p, prof, m, c, axis, segs=12, closed=False, hint=(0.0, 0.0, -1.0)):
    """Revolves [(r, h), ...] about local Y, placed at c with local Y along axis (closed: the profile is a loop)."""
    tmp = bmesh.new()
    rings = []
    for (r, h) in prof:
        if r <= 1e-6:
            rings.append([tmp.verts.new((0.0, h, 0.0))])
        else:
            rings.append([tmp.verts.new((math.cos(a) * r, h, math.sin(a) * r))
                          for a in (math.tau * k / segs for k in range(segs))])
    pairs = [(i, i + 1) for i in range(len(rings) - 1)]
    if closed:
        pairs.append((len(rings) - 1, 0))
    for i0, i1 in pairs:
        r0, r1 = rings[i0], rings[i1]
        for k in range(segs):
            k1 = (k + 1) % segs
            if len(r0) == 1 and len(r1) == 1:
                continue
            if len(r0) == 1:
                tmp.faces.new((r0[0], r1[k1], r1[k]))
            elif len(r1) == 1:
                tmp.faces.new((r0[k], r0[k1], r1[0]))
            else:
                tmp.faces.new((r0[k], r0[k1], r1[k1], r1[k]))
    if not closed:
        if len(rings[0]) > 2:
            tmp.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 2:
            tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(W.V(c)) @ basis_y(axis, hint), verts=tmp.verts)
    p.add(tmp, m, True)


def ring_prof(R, r, h, n=5):
    return [(R + r * math.cos(math.tau * k / n), h + r * math.sin(math.tau * k / n)) for k in range(n)]


def turn(d, b, deg):
    """Rotates direction d toward the perpendicular b by deg; returns the new (d, b)."""
    a = math.radians(deg)
    return d * math.cos(a) + b * math.sin(a), b * math.cos(a) - d * math.sin(a)


def hook(p, base, d, bend, length, r, m, curl=80.0, n=5, segs=5):
    """A claw or a tooth: a cone that curls toward bend as it goes."""
    pos = W.V(base)
    dv = W.V(d).normalized()
    bn = W.V(bend)
    bn = (bn - dv * bn.dot(dv)).normalized()
    pts, rad = [pos.copy()], [r]
    for i in range(1, n + 1):
        dv, bn = turn(dv, bn, curl / n)
        pos = pos + dv * (length / n)
        pts.append(pos.copy())
        rad.append(0.0 if i == n else r * (1.0 - i / n) ** 0.8)
    ttube(p, pts, rad, m, segs)
    return pos


def digit(p, root, d, bend, lens, curls, r0, m, claw_len, claw_curl, segs=5):
    """A finger or a toe: bony phalanges with knuckles, each joint curling toward bend, a hooked claw at the end."""
    pos = W.V(root)
    dv = W.V(d).normalized()
    bn = W.V(bend)
    bn = (bn - dv * bn.dot(dv)).normalized()
    pts, rad = [pos.copy()], [r0 * 1.1]
    for k, (L, c) in enumerate(zip(lens, curls)):
        dv, bn = turn(dv, bn, c)
        rr = r0 * (1.0 - 0.16 * k)
        pts += [pos + dv * (L * 0.5), pos + dv * L]
        rad += [rr * 0.74, rr * (1.0 if k < len(lens) - 1 else 0.78)]
        pos = pos + dv * L
    ttube(p, pts, rad, m, segs)
    hook(p, pos - dv * 0.004, dv, bn, claw_len, rad[-1] * 0.95, CLAW, claw_curl, 4, segs)


def curve_at(P, t):
    """The point at arc-length fraction t along the polyline P."""
    L = [0.0]
    for i in range(1, len(P)):
        L.append(L[-1] + (P[i] - P[i - 1]).length)
    d = max(0.0, min(1.0, t)) * L[-1]
    for i in range(1, len(P)):
        if d <= L[i] or i == len(P) - 1:
            seg = L[i] - L[i - 1]
            f = 0.0 if seg < 1e-9 else (d - L[i - 1]) / seg
            return P[i - 1].lerp(P[i], max(0.0, min(1.0, f)))
    return P[-1].copy()


class Sheet:
    """A two-sided membrane between two edges A and B (both from the root to the trailing edge): the trailing edge is
    scalloped in by `scallop` and tattered by `tatter`, `notches` {column: depth} tear V-shaped rents into it, and the
    sheet billows by `billow` along its normal (oriented toward `up`)."""

    def __init__(self, A, B, scallop=0.12, billow=0.05, up=UP, tatter=0.0, seed=0, notches=None):
        self.A = [W.V(q) for q in A]
        self.B = [W.V(q) for q in B]
        self.scallop, self.billow, self.tatter, self.seed = scallop, billow, tatter, seed
        self.notches = notches or {}
        n = (self.A[-1] - self.A[0]).cross(self.B[-1] - self.B[0])
        if n.dot(W.V(up)) < 0.0:
            n = -n
        self.n = n.normalized()
        self.shared = (self.A[0] - self.B[0]).length < 1e-4

    def at(self, t, v, j=None, last=False):
        d = self.notches.get(j, 0.0)
        if d > 0.0:   # a rent: this column's outer half is drawn in toward the root (monotonic while d < 0.5)
            t = t - d * max(0.0, (t - 0.5) / 0.5)
        s = 1.0 - self.scallop * math.sin(math.pi * v)
        tt = t * s
        q = curve_at(self.A, tt).lerp(curve_at(self.B, tt), v)
        q = q + self.n * (self.billow * math.sin(math.pi * v) * (t ** 0.7))
        if last and self.tatter > 0.0 and 0.0 < v < 1.0:
            q = q.lerp(self.A[0].lerp(self.B[0], v), abs(W.jit(self.seed, j, self.tatter)))
        return q

    def build(self, p, m, m_under=None, rows=8, cols=5, th=0.004):
        for side, mm in ((1.0, m), (-1.0, m_under or m)):
            tmp = bmesh.new()
            G = []
            for i in range(rows + 1):
                if i == 0 and self.shared:
                    G.append([tmp.verts.new(self.A[0] + self.n * (th * side))] * (cols + 1))
                    continue
                G.append([tmp.verts.new(self.at(i / rows, j / cols, j, i == rows) + self.n * (th * side))
                          for j in range(cols + 1)])
            for i in range(rows):
                for j in range(cols):
                    if i == 0 and self.shared:
                        vs = [G[0][0], G[1][j], G[1][j + 1]]
                    else:
                        vs = [G[i][j], G[i][j + 1], G[i + 1][j + 1], G[i + 1][j]]
                    fn = (vs[1].co - vs[0].co).cross(vs[2].co - vs[0].co)
                    if fn.dot(self.n) * side < 0.0:
                        vs.reverse()
                    tmp.faces.new(vs)
            p.add(tmp, mm, True)

    def vein(self, p, v, t0=0.06, t1=0.82, r=0.0035, th=0.004, n=4):
        for side in (1.0, -1.0):
            pts = [self.at(t0 + (t1 - t0) * k / (n - 1), v) + self.n * ((th + 0.002) * side) for k in range(n)]
            ttube(p, pts, [r] * (n - 1) + [0.0], VEIN, 3, True)


def finish(p):
    """Builds the part with smooth normals throughout (wo_lib marks edges over 35 degrees sharp, which facets the
    low-poly limbs; flat-shaded faces stay flat)."""
    ob = p.build()
    a = ob.data.attributes.get("sharp_edge")
    if a is not None:
        ob.data.attributes.remove(a)
    return ob


# ================================================================== the torso

TORSO = [  # z, centre y, half width, half height above, half height below
    (-0.45, 0.05, 0.09, 0.07, 0.06),
    (-0.40, 0.04, 0.19, 0.12, 0.12),
    (-0.31, 0.03, 0.22, 0.14, 0.15),
    (-0.18, 0.03, 0.20, 0.145, 0.165),
    (-0.05, 0.04, 0.17, 0.135, 0.14),
    (0.06, 0.05, 0.125, 0.115, 0.075),
    (0.18, 0.05, 0.105, 0.10, 0.055),
    (0.30, 0.04, 0.145, 0.10, 0.08),
    (0.42, 0.03, 0.15, 0.10, 0.10),
    (0.52, 0.03, 0.11, 0.08, 0.08),
    (0.57, 0.03, 0.05, 0.04, 0.04),
]


def _tz(z):
    T = TORSO
    if z <= T[0][0]:
        return T[0][1:]
    for i in range(1, len(T)):
        if z <= T[i][0]:
            f = (z - T[i - 1][0]) / (T[i][0] - T[i - 1][0])
            return tuple(T[i - 1][k] + (T[i][k] - T[i - 1][k]) * f for k in range(1, 5))
    return T[-1][1:]


def surf(z, th, push=0.0):
    """The torso's skin at z, angle th (0 = the spine on top, pi/2 = the right flank, pi = the breastbone below)."""
    cy, hw, ht, hb = _tz(z)
    s, c = math.sin(th), math.cos(th)
    x = math.copysign(abs(s) ** 0.85, s) * (hw + push)
    y = cy + math.copysign(abs(c) ** 0.85, c) * ((ht if c > 0.0 else hb) + push)
    return Vector((x, y, z))


def torso(p):
    N = 14
    tmp = bmesh.new()
    R = [[tmp.verts.new(surf(z, math.tau * k / N)) for k in range(N)] for (z, _a, _b, _c, _d) in TORSO]
    for i in range(len(R) - 1):
        for k in range(N):
            k1 = (k + 1) % N
            tmp.faces.new((R[i][k], R[i][k1], R[i + 1][k1], R[i + 1][k]))
    c0 = tmp.verts.new((0.0, TORSO[0][1], TORSO[0][0] - 0.02))
    c1 = tmp.verts.new((0.0, TORSO[-1][1], TORSO[-1][0] + 0.03))
    for k in range(N):
        k1 = (k + 1) % N
        tmp.faces.new((c0, R[0][k1], R[0][k]))
        tmp.faces.new((c1, R[-1][k], R[-1][k1]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    p.add(tmp, SKIN, True)
    # the ribs: arcs from the spine round the flanks to the breastbone, sloping back as they go (the lower ones short)
    for k in range(6):
        z0 = -0.335 + k * 0.066
        th_end = 2.8 if k < 4 else (2.4 if k < 5 else 2.05)
        for s in (-1.0, 1.0):
            pts = []
            for i in range(6):
                th = 0.4 + (th_end - 0.4) * i / 5.0
                pts.append(surf(z0 + 0.075 * (th / math.pi) ** 1.3, th * s, 0.002))
            ttube(p, pts, [0.006, 0.011, 0.012, 0.011, 0.009, 0.005], RIB, 4)
    ttube(p, [surf(z, math.pi, 0.003) for z in (-0.42, -0.3, -0.18, -0.06)], [0.012, 0.016, 0.014, 0.008], RIB, 5)
    for s in (-1.0, 1.0):
        # the collarbones (under the throat), the hip bones, a shoulder blade, the wing root's mound of hide
        ttube(p, [surf(-0.42, math.pi - 0.3 * s, 0.006), (0.12 * s, -0.06, -0.41), (0.2 * s, -0.02, -0.36)],
              [0.012, 0.014, 0.016], SKIN_PALE, 5)
        ttube(p, [surf(0.27, (1.15 + 0.2 * i) * s, 0.006) for i in range(5)], [0.008, 0.014, 0.016, 0.014, 0.008],
              SKIN_PALE, 5)
        ell(p, (0.115 * s, 0.15, -0.21), (0.14, 0.04, 0.19), HIDE, 8, 4, Matrix.Rotation(math.radians(14.0 * s), 4, "Y"))
        ell(p, (0.21 * s, 0.11, -0.08), (0.1, 0.09, 0.2), HIDE, 8, 5, Matrix.Rotation(math.radians(-20.0 * s), 4, "Y"))
    # the spine: a knob per vertebra and a bone spur through the skin on the upper back
    for k in range(13):
        z = -0.4 + k * 0.074
        b = surf(z, 0.0, -0.006)
        ell(p, b, (0.035, 0.03, 0.045), SKIN_PALE, 5, 3)
        f = math.sin(math.pi * min(1.0, k / 9.0))
        if f > 0.15:
            hook(p, b + Vector((0.0, 0.01, 0.0)), (0.0, 1.0, 0.6), (0.0, 0.0, 1.0), 0.03 + 0.07 * f,
                 0.012 + 0.006 * f, SKIN_PALE, 25.0, 3, 4)


# ================================================================== the head and the mask

MC = Vector((0.0, 0.22, -0.67))     # the mask's ellipsoid
RX, RY, RZ = 0.108, 0.13, 0.135
CC = Vector((0.0, 0.255, -0.625))   # the skull
CRX, CRY, CRZ = 0.095, 0.1175, 0.135
PHI = 100.0


def mask_pt(phi, e, off=0.0):
    ph, ee = math.radians(phi), math.radians(e)
    d = Vector((RX * math.cos(ee) * math.sin(ph), RY * math.sin(ee), -RZ * math.cos(ee) * math.cos(ph)))
    n = Vector((d.x / RX ** 2, d.y / RY ** 2, d.z / RZ ** 2)).normalized()
    return MC + d + n * off, n


def e_hi(phi):
    return 58.0 - 16.0 * (phi / PHI) ** 2


def e_lo(phi):
    return -24.0 - 28.0 * (abs(phi) / PHI) ** 1.6


def skull_pt(d, off=0.0):
    d = W.V(d).normalized()
    t = 1.0 / math.sqrt((d.x / CRX) ** 2 + (d.y / CRY) ** 2 + (d.z / CRZ) ** 2)
    q = d * t
    n = Vector((q.x / CRX ** 2, q.y / CRY ** 2, q.z / CRZ ** 2)).normalized()
    return CC + q + n * off, n


def eyepiece(s):
    """Where the eyepiece on side s sits: the point on the mask, its facing (a little outward and up), two tangents."""
    S, n0 = mask_pt(30.0 * s, 14.0)
    n = (n0 + Vector((0.0, 0.0, -1.0))).normalized()
    t1 = UP.cross(n).normalized()
    t2 = n.cross(t1).normalized()
    return S, n, t1, t2


BROKEN = -1.0   # the left eyepiece is shattered open


def ribbon(p, pts, outs, w, t, m):
    """A flat strap along pts lying on a surface whose normals are outs."""
    tmp = bmesh.new()
    rings = []
    for i, q in enumerate(pts):
        tan = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        o = outs[i]
        sd = tan.cross(o).normalized()
        rings.append([tmp.verts.new(q + sd * (w * a) + o * (t * b)) for (a, b) in ((-0.5, 0.0), (0.5, 0.0), (0.5, 1.0), (-0.5, 1.0))])
    for i in range(len(rings) - 1):
        for k in range(4):
            k1 = (k + 1) % 4
            tmp.faces.new((rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]))
    tmp.faces.new(list(reversed(rings[0])))
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    p.add(tmp, m, False)


def head(p):
    # the skull (long, gaunt) and the maw under the mask (a hollow: you look into it)
    ell(p, CC, (2 * CRX, 2 * CRY, 2 * CRZ), SKIN, 12, 9)
    ell(p, (0.0, 0.1, -0.685), (0.16, 0.17, 0.19), MAW, 10, 7, inside=True)
    # the mask: a shell over the face from the brow to the torn lower edge, round to the jaw hinges
    cols, rows = 16, 7
    tmp = bmesh.new()
    outer, inner = [], []
    for i in range(rows + 1):
        ro, ri = [], []
        for j in range(cols + 1):
            ph = -PHI + 2.0 * PHI * j / cols
            lo = e_lo(ph) + (W.jit(j, 3, 6.0) if i == 0 and abs(ph) < 80.0 else 0.0)
            e = lo + (e_hi(ph) - lo) * i / rows
            q, n = mask_pt(ph, e)
            ro.append(tmp.verts.new(q))
            if i <= 2:
                ri.append(tmp.verts.new(q - n * 0.007))
        outer.append(ro)
        inner.append(ri)
    for i in range(rows):
        for j in range(cols):
            tmp.faces.new((outer[i][j], outer[i + 1][j], outer[i + 1][j + 1], outer[i][j + 1]))
            if i < 2:
                tmp.faces.new((inner[i][j], inner[i][j + 1], inner[i + 1][j + 1], inner[i + 1][j]))
    for j in range(cols):   # the torn edge's thickness (the winding above faces out; the inner layer faces in)
        tmp.faces.new((outer[0][j], outer[0][j + 1], inner[0][j + 1], inner[0][j]))
    p.add(tmp, MASK, True)
    # the rim of the mask, and the skin grown over it (a raw seam, then a lumpy welt of skin)
    rim = []
    for k in range(5):
        rim.append((-PHI, e_lo(-PHI) + (e_hi(-PHI) - e_lo(-PHI)) * k / 4.0))
    for k in range(1, 12):
        ph = -PHI + 2.0 * PHI * k / 12.0
        rim.append((ph, e_hi(ph)))
    for k in range(5):
        rim.append((PHI, e_hi(PHI) + (e_lo(PHI) - e_hi(PHI)) * k / 4.0))
    ttube(p, [mask_pt(ph, e, 0.001)[0] for (ph, e) in rim], 0.0065, SCAR, 4)
    welt = []
    for (ph, e) in rim:
        php = ph + (4.0 if ph >= PHI - 0.1 else (-4.0 if ph <= -PHI + 0.1 else 0.0))
        ep = e + (4.0 if abs(ph) < PHI - 0.1 else 0.0)
        welt.append(mask_pt(php, ep, 0.002)[0])
    ttube(p, welt, [0.009 + abs(W.jit(k, 11, 0.008)) for k in range(len(welt))], SKIN, 5)
    # where the skin has crept over the rubber: tongues of flesh across the rim
    for (ph, e) in ((-46.0, e_hi(-46.0) - 3.0), (18.0, e_hi(18.0) - 2.0), (PHI - 6.0, 30.0), (-PHI + 6.0, -8.0)):
        q, n = mask_pt(ph, e, 0.002)
        ell(p, q, (0.035, 0.014, 0.05), SKIN, 6, 4, basis_y(n, (0.0, 1.0, 0.0)))
    ttube(p, [mask_pt(0.0, e, 0.002)[0] for e in (e_hi(0.0) - 1.0, 44.0, 32.0, 22.0)], 0.0035, MASK_DARK, 4)
    # ragged splits low in the rubber, where the jaw tore loose: grey skin bulging through, the lips of the tear raw
    for k, (ph, e, ang, L) in enumerate(((-64.0, -10.0, 72.0, 0.075), (74.0, -26.0, 58.0, 0.055))):
        q, n = mask_pt(ph, e, -0.002)
        a1 = UP.cross(n).normalized()
        a2 = n.cross(a1).normalized()
        along = (a1 * math.cos(math.radians(ang)) + a2 * math.sin(math.radians(ang))).normalized()
        across = n.cross(along).normalized()
        ell(p, q + n * 0.005, (0.03, 0.024, L * 0.9), SKIN, 8, 5, basis_y(n, along))
        for sd in (-1.0, 1.0):
            lip = []
            for i, f in enumerate((-1.0, -0.55, -0.1, 0.35, 0.75, 1.0)):
                w = (0.012 * math.sin(math.pi * (f + 1.0) / 2.0) + abs(W.jit(k * 7 + i, 81 + int(sd > 0), 0.004)))
                lip.append(q + along * (f * L * 0.5) + across * (w * sd) + n * (0.006 + 0.004 * (1.0 - abs(f))))
            ttube(p, lip, [0.0015, 0.004, 0.005, 0.0045, 0.0035, 0.0015], SCAR, 4)
    for (ph, e, sz) in ((-30.0, 44.0, 0.05), (56.0, -16.0, 0.055)):   # scuffed, perished patches of the canvas
        q, n = mask_pt(ph, e, -0.0035)
        ell(p, q, (sz, 0.008, sz * 0.7), MASK_WORN, 8, 4, basis_y(n, (0.0, 1.0, 0.0)))
    # the straps, sunk into the scalp, to a pad at the back of the head: bridges of skin have grown over them
    pad = Vector((0.0, 0.25, 1.0))
    for (ph, e) in ((0.0, e_hi(0.0)), (-62.0, e_hi(-62.0)), (62.0, e_hi(62.0)), (-PHI, 4.0), (PHI, 4.0)):
        a, _n = mask_pt(ph, e)
        d0 = (a - CC).normalized()
        pts, outs = [], []
        for k in range(6):
            d = d0.lerp(pad.normalized(), k / 5.0)
            q, n = skull_pt(d, -0.001)
            pts.append(q)
            outs.append(n)
        ribbon(p, pts, outs, 0.022, 0.005, MASK_DARK)
        if abs(ph) < PHI - 1.0:
            tan = (pts[3] - pts[1]).normalized()
            ell(p, pts[2] + outs[2] * 0.002, (0.04, 0.014, 0.022), SKIN, 6, 4, basis_y(outs[2], tan))
    q, n = skull_pt(pad, 0.0)
    ell(p, q, (0.07, 0.012, 0.06), MASK_DARK, 8, 4, basis_y(n, (0.0, 1.0, 0.0)))
    # the eyepieces: a rubber collar, a steel rim, a dark socket, the glass (cracked / shattered)
    for s in (-1.0, 1.0):
        S, n, t1, t2 = eyepiece(s)
        revolve(p, [(0.035, -0.008), (0.046, -0.008), (0.047, 0.028), (0.035, 0.028)], MASK, S, n, 14, True)
        revolve(p, ring_prof(0.0405, 0.0065, 0.033, 4), METAL, S, n, 14, True)
        ell(p, S + n * 0.001, (0.074, 0.006, 0.074), SOCKET, 10, 3, basis_y(n))
        if s == BROKEN:
            shattered_glass(p, S, n, t1, t2)
        else:
            ell(p, S + n * 0.037, (0.072, 0.006, 0.072), GLASS, 14, 5, basis_y(n))
            cracks(p, S, n, t1, t2)
    # the upper teeth, erupting through the torn lower edge of the mask from raw gums (crooked, one broken off)
    ttube(p, [mask_pt(ph, e_lo(ph) + 3.0, -0.016)[0] for ph in range(-64, 65, 16)], 0.012, GUM, 6)
    for k, ph in enumerate((-55.0, -44.0, -35.0, -27.0, -16.0, -8.0, 1.0, 9.0, 19.0, 31.0, 40.0, 52.0)):
        b, _n = mask_pt(ph, e_lo(ph) + 2.0, -0.013)
        fang = k in (2, 9)
        L = 0.09 if fang else (0.018 if k == 6 else 0.035 + abs(W.jit(k, 21, 0.03)))
        d = Vector((W.jit(k, 22, 0.28), -1.0, -0.3 + W.jit(k, 23, 0.18)))
        hook(p, b, d, (0.0, 0.0, 1.0), L, 0.0085 if fang else 0.0055 + abs(W.jit(k, 24, 0.0015)), TEETH, 22.0, 3, 4)


def cracks(p, S, n, t1, t2):
    """A spider web of cracks (thin raised lines) on the dome of the glass."""
    def on_glass(u, v):
        r = math.sqrt(u * u + v * v)
        h = 0.037 + 0.0032 * math.sqrt(max(0.0, 1.0 - (r / 0.036) ** 2)) + 0.0008
        return S + t1 * u + t2 * v + n * h

    ix, iy = 0.017, 0.015   # the impact, up by the outer rim
    rad = []
    for k in range(7):
        a = math.tau * k / 7.0 + W.jit(k, 31, 0.35)
        dx, dy = math.cos(a), math.sin(a)
        b = ix * dx + iy * dy
        c = ix * ix + iy * iy - 0.034 ** 2
        L = -b + math.sqrt(b * b - c)
        pts = []
        for i in range(4):
            f = i / 3.0
            px = ix + dx * L * f - dy * (W.jit(k, 32 + i, 0.0025) if 0 < i < 3 else 0.0)
            py = iy + dy * L * f + dx * (W.jit(k, 32 + i, 0.0025) if 0 < i < 3 else 0.0)
            pts.append((px, py))
        rad.append(pts)
        ttube(p, [on_glass(u, v) for (u, v) in pts], 0.0008, CRACK, 3)
    for ringd in (0.0095,):
        for k in range(7):
            a0 = math.tau * k / 7.0 + W.jit(k, 31, 0.35)
            a1 = math.tau * (k + 1) / 7.0 + W.jit(k + 1, 31, 0.35)
            if k == 6:
                a1 = math.tau + W.jit(0, 31, 0.35)
            u0, v0 = ix + math.cos(a0) * ringd, iy + math.sin(a0) * ringd
            u1, v1 = ix + math.cos(a1) * ringd, iy + math.sin(a1) * ringd
            if math.hypot(u0, v0) < 0.033 and math.hypot(u1, v1) < 0.033:
                um, vm = (u0 + u1) * 0.5, (v0 + v1) * 0.5
                um, vm = ix + (um - ix) * 0.85, iy + (vm - iy) * 0.85
                ttube(p, [on_glass(u0, v0), on_glass(um, vm), on_glass(u1, v1)], 0.0007, CRACK, 3)


def shattered_glass(p, S, n, t1, t2):
    """What is left of the left glass: a ring of jagged shards round the rim, cracked."""
    tmp = bmesh.new()
    N = 18
    outer, inner = [], []
    for k in range(N):
        a = math.tau * k / N
        ri = 0.014 + abs(W.jit(k, 41, 0.017))
        outer.append(tmp.verts.new(S + n * 0.037 + (t1 * math.cos(a) + t2 * math.sin(a)) * 0.036))
        inner.append(tmp.verts.new(S + n * 0.0385 + (t1 * math.cos(a) + t2 * math.sin(a)) * ri))
    for k in range(N):
        k1 = (k + 1) % N
        vs = [outer[k], outer[k1], inner[k1], inner[k]]
        fn = (vs[1].co - vs[0].co).cross(vs[2].co - vs[0].co)
        if fn.dot(n) < 0.0:
            vs.reverse()
        tmp.faces.new(vs)
    p.add(tmp, GLASS, True)
    for k in (1, 5, 9, 14):
        a = math.tau * k / N
        ri = 0.014 + abs(W.jit(k, 41, 0.017))
        d = t1 * math.cos(a) + t2 * math.sin(a)
        e = t1 * -math.sin(a) + t2 * math.cos(a)
        ttube(p, [S + n * 0.0395 + d * ri, S + n * 0.039 + d * (ri + 0.6 * (0.034 - ri)) + e * 0.003,
                  S + n * 0.038 + d * 0.034], 0.0008, CRACK, 3)


# ================================================================== the limbs

def arms(p):
    for s in (-1.0, 1.0):
        sh = Vector((0.205 * s, -0.03, -0.33))
        el = Vector((0.36 * s, -0.34, -0.28))
        wr = Vector((0.27 * s, -0.50, -0.76))
        up_arm = (el - sh).normalized()
        ell(p, sh + up_arm * 0.04 + Vector((0.01 * s, 0.02, 0.0)), (0.09, 0.075, 0.16), SKIN, 8, 5,
            basis_y(Vector((s, 0.4, 0.0)), up_arm))
        ttube(p, [sh, (0.3 * s, -0.19, -0.31), el], [0.05, 0.036, 0.034], SKIN, 7)
        ell(p, el + Vector((0.012 * s, -0.005, 0.02)), (0.055, 0.05, 0.06), SKIN_PALE, 6, 4)
        ttube(p, [el, (0.335 * s, -0.44, -0.5), wr], [0.036, 0.029, 0.024], SKIN, 7)
        ttube(p, [el + Vector((0.0, 0.025, -0.02)), (0.33 * s, -0.42, -0.52), wr + Vector((0.0, 0.02, 0.03))],
              [0.008, 0.009, 0.006], SKIN_PALE, 4)


def legs(p):
    for s in (-1.0, 1.0):
        hip = Vector((0.11 * s, -0.05, 0.45))
        kn = Vector((0.17 * s, -0.17, 1.0))
        an = Vector((0.155 * s, -0.1, 1.55))
        ttube(p, [hip, (0.15 * s, -0.115, 0.72), kn], [0.072, 0.05, 0.044], SKIN, 7)
        ell(p, kn + Vector((0.0, -0.03, -0.005)), (0.065, 0.055, 0.075), SKIN_PALE, 6, 4)
        ttube(p, [kn, (0.165 * s, -0.15, 1.28), an], [0.044, 0.036, 0.028], SKIN, 7)
        ttube(p, [kn + Vector((0.0, -0.035, 0.03)), (0.165 * s, -0.185, 1.26), an + Vector((0.0, -0.025, -0.03))],
              [0.01, 0.011, 0.006], SKIN_PALE, 4)
        ell(p, an, (0.06, 0.06, 0.07), SKIN_PALE, 6, 4)
        ball = Vector((0.155 * s, -0.22, 1.71))
        ttube(p, [an, (0.155 * s, -0.16, 1.64), ball], [0.032, 0.03, 0.027], SKIN, 6)
        for k, o in enumerate((-1.0, 0.0, 1.0)):
            root = ball + Vector((0.02 * o * s, 0.0, 0.0))
            d = Vector((0.15 * o * s, -0.55, 0.6))
            sc = (0.9, 1.1, 0.9)[k]
            digit(p, root, d, (0.0, -0.5, -0.9), [0.065 * sc, 0.055 * sc, 0.045 * sc], [10.0, 38.0, 42.0], 0.0135,
                  SKIN, 0.065, 80.0, 4)


def hand(side):
    s = -1.0 if side == "L" else 1.0
    wr = Vector((0.27 * s, -0.50, -0.76))
    p = W.Part("Hand" + side, pivot=wr)
    fa = (wr - Vector((0.335 * s, -0.44, -0.5))).normalized()
    f = (fa + Vector((0.0, -0.3, 0.0))).normalized()
    dn = Vector((0.0, 1.0, 0.15))
    dn = (dn - f * dn.dot(f)).normalized()
    side_v = f.cross(dn).normalized()
    inner = side_v if side_v.x * s < 0.0 else -side_v
    ell(p, wr, (0.06, 0.055, 0.06), SKIN_PALE, 6, 4)
    ell(p, wr + f * 0.06, (0.085, 0.03, 0.12), SKIN, 8, 5, basis_y(dn, f))
    for k, o in enumerate((-1.5, -0.5, 0.5, 1.5)):
        kn = wr + f * 0.112 + side_v * (0.021 * o) + dn * 0.004
        ttube(p, [wr + f * 0.015 + side_v * (0.008 * o) + dn * 0.012, kn + dn * 0.006], [0.006, 0.007], SKIN_PALE, 4)
        d = (f + side_v * (0.1 * o)).normalized()
        sc = (1.0, 1.08, 1.0, 0.82)[k] if inner.dot(side_v) < 0.0 else (0.82, 1.0, 1.08, 1.0)[k]
        digit(p, kn, d, -dn, [0.085 * sc, 0.065 * sc, 0.05 * sc], [16.0, 40.0, 46.0], 0.0145, SKIN, 0.06, 75.0, 5)
    th_root = wr + f * 0.03 + inner * 0.035 - dn * 0.006
    digit(p, th_root, (f * 0.8 + inner * 0.6 - dn * 0.25), -dn, [0.06, 0.045], [8.0, 35.0], 0.015, SKIN, 0.05, 70.0, 4)
    finish(p)


# ================================================================== the parts

def body():
    p = W.Part("Body")
    torso(p)
    # the neck, its tendons standing out, a knot of throat, the spine going up into the skull
    neck = [Vector((0.0, 0.0, -0.40)), Vector((0.0, 0.06, -0.48)), Vector((0.0, 0.13, -0.55)), Vector((0.0, 0.19, -0.6))]
    ttube(p, neck, [0.072, 0.058, 0.052, 0.056], SKIN, 9)
    for s in (-1.0, 1.0):
        ttube(p, [(0.035 * s, -0.05, -0.42), (0.04 * s, 0.015, -0.49), (0.06 * s, 0.09, -0.56), (0.08 * s, 0.14, -0.6)],
              [0.01, 0.012, 0.011, 0.008], SKIN_PALE, 5)
    ell(p, (0.0, 0.035, -0.53), (0.035, 0.04, 0.045), SKIN_PALE, 6, 4)
    for q in neck[1:]:
        ell(p, q + Vector((0.0, 0.05, 0.02)), (0.03, 0.025, 0.035), SKIN_PALE, 6, 4)
    head(p)
    arms(p)
    legs(p)
    finish(p)


def jaw():
    hinge = Vector((0.0, 0.15, -0.62))
    p = W.Part("Jaw", pivot=hinge)
    half = [(0.085, 0.15, -0.62), (0.09, 0.08, -0.645), (0.08, 0.0, -0.70), (0.058, -0.06, -0.765), (0.03, -0.092, -0.815)]
    chin = Vector((0.0, -0.102, -0.835))
    L = [mir(q, -1.0) for q in half]
    R = [mir(q, 1.0) for q in half]
    U = L + [chin] + list(reversed(R))
    ttube(p, U, [0.026, 0.03, 0.028, 0.026, 0.027, 0.03, 0.027, 0.026, 0.028, 0.03, 0.026], SKIN, 7)
    for s in (-1.0, 1.0):
        ell(p, mir(half[0], s), (0.068, 0.068, 0.068), SKIN_PALE, 7, 5)
    n_in = Vector((0.0, 0.668, -0.744))
    n_out = -n_in
    Sheet([chin] + list(reversed(L[1:])), [chin] + list(reversed(R[1:])), 0.0, 0.035, n_out).build(
        p, SKIN, MAW, 4, 4, th=0.003)
    # the lower gums and teeth (up toward the mask; the front ones lean forward)
    gum = [q + n_in * 0.022 + Vector((-0.01 * math.copysign(1.0, q.x) if abs(q.x) > 0.01 else 0.0, 0.0, 0.0))
           for q in U[1:-1]]
    ttube(p, gum, 0.011, GUM, 6)
    for k in range(12):
        t = 0.06 + 0.88 * k / 11.0
        b = curve_at(gum, t)
        front = max(0.0, 1.0 - abs(b.x) / 0.07)
        fang = k in (3, 8)
        d = Vector((-0.2 * b.x / 0.09 + W.jit(k, 51, 0.12), 1.0, -0.2 - 0.45 * front + W.jit(k, 52, 0.12)))
        hook(p, b, d, (0.0, 0.0, 1.0), 0.08 if fang else 0.035 + abs(W.jit(k, 53, 0.02)),
             0.008 if fang else 0.0055, TEETH, 18.0, 3, 4)
    # the tongue, dark and swollen, lying in the trough of the jaw with its tip curled up
    back = (L[1] + R[1]) * 0.5
    tongue = [chin.lerp(back, t) + n_out * (0.035 * t ** 0.7) + n_in * (0.014 + curl)
              for (t, curl) in ((0.95, 0.0), (0.76, 0.0), (0.57, 0.0), (0.4, 0.002), (0.26, 0.01), (0.17, 0.024))]
    ttube(p, tongue, [0.024, 0.027, 0.024, 0.019, 0.013, 0.0], TONGUE, 7, True, 0.45)
    # the chin cup torn from the mask, the valve housing, the filter canister fused into the chin
    ell(p, chin + Vector((0.0, -0.012, -0.012)), (0.11, 0.075, 0.08), MASK, 10, 6)
    cd = Vector((0.0, -0.72, -0.69)).normalized()
    revolve(p, [(0.0, -0.012), (0.03, -0.012), (0.033, 0.02), (0.0, 0.02)], METAL, chin + cd * 0.03, cd, 10)
    base = chin + cd * 0.05
    revolve(p, [(0.0, 0.0), (0.03, 0.0), (0.045, 0.014), (0.047, 0.03), (0.052, 0.036), (0.047, 0.042),
                (0.047, 0.07), (0.052, 0.076), (0.047, 0.082), (0.047, 0.11), (0.042, 0.118), (0.0, 0.12)],
            CANISTER, base, cd, 10)
    ell(p, base + cd * 0.119, (0.05, 0.006, 0.05), SOCKET, 8, 3, basis_y(cd))
    a1 = UP.cross(cd).normalized()
    a2 = cd.cross(a1).normalized()
    ring = [base + cd * 0.004 + (a1 * math.cos(math.tau * k / 10) + a2 * math.sin(math.tau * k / 10)) * 0.04
            for k in range(11)]
    ttube(p, ring, [0.01 + abs(W.jit(k % 10, 61, 0.006)) for k in range(11)], SCAR, 5, False)
    # the cheeks, torn: strands of skin stretched from the mask's corners to the hanging jaw
    for s in (-1.0, 1.0):
        a, _n = mask_pt(58.0 * s, e_lo(58.0) + 2.0, -0.004)
        b = mir(half[2], s) + Vector((-0.012 * s, 0.01, 0.0))
        ttube(p, [a, a.lerp(b, 0.5) + Vector((0.008 * s, 0.0, 0.01)), b], [0.008, 0.0045, 0.008], SCAR, 4)
        a, _n = mask_pt(44.0 * s, e_lo(44.0) + 1.0, -0.004)
        b = mir(half[3], s) + Vector((-0.01 * s, 0.012, 0.0))
        ttube(p, [a, a.lerp(b, 0.5) + Vector((0.006 * s, 0.0, 0.012)), b], [0.006, 0.003, 0.006], SKIN, 4)
    finish(p)


def eyes():
    p = W.Part("Eyes", shadows=False)
    for s in (-1.0, 1.0):   # a thin rim of red light round the back of each eyeball (it is lit from inside the skull)
        S, n, _t1, _t2 = eyepiece(s)
        revolve(p, ring_prof(0.02, 0.0025, (0.022 if s == BROKEN else 0.013) - 0.01, 4), EYE, S, n, 12, True)
    finish(p)


def eyeball(side):
    s = -1.0 if side == "L" else 1.0
    S, n, t1, t2 = eyepiece(s)
    c = S + n * (0.022 if s == BROKEN else 0.013)
    p = W.Part("EyeBall" + side, pivot=c, shadows=False)
    g = n
    if s == BROKEN:   # it looks a little off to the side and down
        g = (n + t1 * (0.32 * (1.0 if t1.x * s > 0.0 else -1.0)) - t2 * 0.18).normalized()
    ell(p, c, (0.042, 0.042, 0.042), EYE_WHITE, 10, 7)
    ell(p, c + g * 0.0192, (0.017, 0.005, 0.017), EYE, 10, 4, basis_y(g))
    ell(p, c + g * 0.0215, (0.0042, 0.002, 0.0042), PUPIL, 6, 3, basis_y(g))
    a1 = UP.cross(g).normalized()
    a2 = g.cross(a1).normalized()
    for k in range(5):   # bloodshot
        a = math.tau * (k + 0.3) / 5.0 + W.jit(k, 71 + int(s > 0), 0.4)
        r = a1 * math.cos(a) + a2 * math.sin(a)
        pts = [c + (g * math.cos(math.radians(deg)) + r * math.sin(math.radians(deg))) * 0.0212
               for deg in (68.0, 48.0, 30.0)]
        ttube(p, pts, [0.0007, 0.0006, 0.0], GUM, 3)
    finish(p)


def wing(side):
    s = -1.0 if side == "L" else 1.0
    sh = Vector((0.24 * s, 0.12, -0.05))
    p = W.Part("Wing" + side, pivot=sh)
    el = mir((0.70, 0.2, 0.07), s)
    wr = mir((1.22, 0.32, -0.30), s)
    k3, t3 = mir((1.74, 0.30, -0.24), s), mir((2.20, 0.16, 0.0), s)
    k4, t4 = mir((1.62, 0.25, 0.06), s), mir((1.92, 0.11, 0.60), s)
    k5, t5 = mir((1.36, 0.20, 0.22), s), mir((1.28, 0.07, 0.86), s)
    fl = mir((0.27, 0.03, 0.60), s)
    # the arm of the wing (the M of a bat's wing: the elbow back, the wrist forward) and the root of hide
    ell(p, sh + mir((0.03, 0.0, 0.01), s), (0.12, 0.1, 0.13), HIDE, 8, 5)
    ttube(p, [sh, mir((0.47, 0.18, 0.02), s), el], [0.052, 0.038, 0.034], HIDE, 7)
    ell(p, el, (0.06, 0.055, 0.065), HIDE, 6, 4)
    ttube(p, [el, mir((0.96, 0.27, -0.12), s), wr], [0.032, 0.025, 0.028], HIDE, 7)
    ell(p, wr, (0.07, 0.065, 0.075), SKIN_PALE, 6, 4)
    # the finger bones, knuckled, a small hook at each end
    for (k, t) in ((k3, t3), (k4, t4), (k5, t5)):
        ttube(p, [wr, wr.lerp(k, 0.5), k, k.lerp(t, 0.5), t], [0.022, 0.015, 0.02, 0.012, 0.007], FINGER, 6)
        hook(p, t, (t - k).normalized(), (0.0, -1.0, 0.0), 0.075, 0.008, CLAW, 60.0, 4, 4)
    # the thumb, a hooked claw at the leading edge
    th = wr + mir((0.03, 0.045, -0.09), s)
    ttube(p, [wr, th], [0.024, 0.017], FINGER, 6)
    hook(p, th, mir((0.12, 0.3, -1.0), s), (0.0, -1.0, 0.0), 0.1, 0.017, CLAW, 95.0, 5, 5)
    # the membrane in three panels, billowing between the bones, scalloped and tattered at the trailing edge
    # (the left wing is the worse torn: a deep rent between its outer fingers and another by the body)
    pa = Sheet([wr, k3, t3], [wr, k4, t4], 0.10, 0.06, UP, 0.05, 1 + int(s > 0), {3: 0.3} if s > 0 else {})
    pb = Sheet([wr, k4, t4], [wr, k5, t5], 0.12, 0.05, UP, 0.06, 3 + int(s > 0), {2: 0.42} if s < 0 else {})
    pc = Sheet([wr, k5, t5], [sh + mir((0.02, -0.02, 0.0), s), mir((0.28, 0.07, 0.25), s), fl], 0.13, 0.07, UP, 0.05,
               5 + int(s > 0), {4: 0.3} if s < 0 else {})
    pa.build(p, MEMBRANE, rows=7, cols=5)
    pb.build(p, MEMBRANE, rows=7, cols=4)
    pc.build(p, MEMBRANE, rows=7, cols=6)
    for sheet, vs in ((pa, (0.5,)), (pb, (0.5,)), (pc, (0.3, 0.65))):
        for v in vs:
            sheet.vein(p, v)
    finish(p)


if __name__ == "__main__":
    W.reset()
    body()
    jaw()
    eyes()
    eyeball("L")
    eyeball("R")
    hand("L")
    hand("R")
    wing("L")
    wing("R")
    W.export("nachtmahr", "Nachtmahr (flying demon)",
             "the T-295 flying demon, redesigned in T-420: an emaciated man on bat wings, long arms ending in hooked "
             "hands, hooked talons, a gas mask fused into the skin (cracked and shattered eyepieces, eyes behind them), "
             "the jaw unhinged past the mask with the filter canister fused into the chin; parts Body, WingL, WingR, "
             "Eyes, EyeBallL, EyeBallR, Jaw, HandL, HandR",
             "nachtmahr.py")
