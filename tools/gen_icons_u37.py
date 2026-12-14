"""UPDATE 37 (T-432): writes the game's one icon set, assets/ours/ui/icons/<id>.svg (and <id>_accent.svg for the
two-tone tonic glyphs), from the drawings below. Run from the repo root:  python -I tools/gen_icons_u37.py

The rules of the set (docs/u37/icons.md):
  - a 24 x 24 grid (viewBox 0 0 24 24); a silhouette fills the 1.5 .. 22.5 square; strokes are 2 px (rails, rims),
    stencil cuts 1.0 - 1.4 px; every icon reads as one bold shape at 16 px, details are cut-outs (negative space).
  - one colour: every shape is white (#fff) and the game tints it (data/gravelight/icons.json "tint", GLIcons). A cut
    is a hole (an SVG mask), so the enamel / the map / the paper shows through it, never a second ink.
  - the two-tone tonic glyphs keep their second tone in <id>_accent.svg (the gold coin, the copper bolt, the starburst
    behind the ram), drawn by the cap in its own colour (icons.json "accent").
  - the 14 tonic glyphs are PerkCap's T-183 glyphs, traced from the same unit geometry (g = 10.5 px), so the caps the
    owner approved keep their silhouettes.
"""
import math
import os
import sys

OUT = os.path.join("assets", "ours", "ui", "icons")
C = 12.0      # the grid's centre
G = 10.5      # a tonic glyph's unit (PerkCap's g) in grid px


def f(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


class Icon:
    """Shapes in grid px. ink: the silhouette; holes: cut out of the ink (a mask); over: ink drawn after the cuts
    (a pupil inside a cut eye); accent: the second tone (written to <id>_accent.svg)."""

    def __init__(self):
        self.ink = []
        self.holes = []
        self.over = []
        self.accent = []
        self._layer = self.ink

    def layer(self, name):
        self._layer = getattr(self, name)
        return self

    # ---- primitives (each appends one SVG element with the colour left as {c})
    def circle(self, x, y, r):
        self._layer.append('<circle cx="%s" cy="%s" r="%s" fill="{c}"/>' % (f(x), f(y), f(r)))

    def ring(self, x, y, r, w):
        self._layer.append('<circle cx="%s" cy="%s" r="%s" fill="none" stroke="{c}" stroke-width="%s"/>' % (f(x), f(y), f(r), f(w)))

    def poly(self, pts):
        self._layer.append('<polygon points="%s" fill="{c}"/>' % " ".join("%s,%s" % (f(x), f(y)) for x, y in pts))

    def path(self, d, stroke=0.0, cap="round", join="round"):
        if stroke > 0:
            self._layer.append('<path d="%s" fill="none" stroke="{c}" stroke-width="%s" stroke-linecap="%s" stroke-linejoin="%s"/>' % (d, f(stroke), cap, join))
        else:
            self._layer.append('<path d="%s" fill="{c}"/>' % d)

    def line(self, a, b, w, cap="butt"):
        self._layer.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="{c}" stroke-width="%s" stroke-linecap="%s"/>' % (f(a[0]), f(a[1]), f(b[0]), f(b[1]), f(w), cap))

    def polyline(self, pts, w, cap="round"):
        self._layer.append('<polyline points="%s" fill="none" stroke="{c}" stroke-width="%s" stroke-linecap="%s" stroke-linejoin="round"/>' % (" ".join("%s,%s" % (f(x), f(y)) for x, y in pts), f(w), cap))

    def rect(self, x0, y0, x1, y1, r=0.0):
        rr = (' rx="%s"' % f(r)) if r > 0 else ""
        self._layer.append('<rect x="%s" y="%s" width="%s" height="%s"%s fill="{c}"/>' % (f(x0), f(y0), f(x1 - x0), f(y1 - y0), rr))

    def ellipse(self, x, y, rx, ry, rot_deg=0.0):
        t = (' transform="rotate(%s %s %s)"' % (f(rot_deg), f(x), f(y))) if rot_deg else ""
        self._layer.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s"%s fill="{c}"/>' % (f(x), f(y), f(rx), f(ry), t))

    def arc(self, x, y, r, a0, a1, w):
        """A stroked arc from angle a0 to a1 (radians, canvas: 0 = +x, clockwise positive like Godot's draw_arc)."""
        p0 = (x + math.cos(a0) * r, y + math.sin(a0) * r)
        p1 = (x + math.cos(a1) * r, y + math.sin(a1) * r)
        large = 1 if abs(a1 - a0) > math.pi else 0
        sweep = 1 if a1 > a0 else 0
        self.path("M%s %s A%s %s 0 %d %d %s %s" % (f(p0[0]), f(p0[1]), f(r), f(r), large, sweep, f(p1[0]), f(p1[1])), stroke=w, cap="butt")

    # ---- PerkCap's unit helpers (unit coords * G about the centre)
    def U(self, p):
        return (C + p[0] * G, C + p[1] * G)

    def ucircle(self, o, r):
        x, y = self.U(o)
        self.circle(x, y, r * G)

    def upoly(self, pts):
        self.poly([self.U(p) for p in pts])

    def utri(self, a, b, d):
        self.upoly([a, b, d])

    def ucapsule(self, a, b, hw):
        self.line(self.U(a), self.U(b), hw * 2 * G, cap="round")

    def uellipse(self, o, rx, ry, rot):
        x, y = self.U(o)
        self.ellipse(x, y, rx * G, ry * G, math.degrees(rot))

    def uline(self, a, b, w):
        self.line(self.U(a), self.U(b), w)

    def uarc(self, o, r, a0, a1, w):
        x, y = self.U(o)
        self.arc(x, y, r * G, a0, a1, w)

    # ---- output
    def svg(self, which="base"):
        def fill(elems, c):
            return "".join("\n  " + e.replace("{c}", c) for e in elems)
        if which == "accent":
            return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">%s\n</svg>\n' % fill(self.accent, "#ffffff")
        body = ""
        if self.holes:
            body += '\n <defs>\n  <mask id="cut" maskUnits="userSpaceOnUse" x="0" y="0" width="24" height="24">\n  <rect x="0" y="0" width="24" height="24" fill="#ffffff"/>%s\n  </mask>\n </defs>' % fill(self.holes, "#000000").replace("\n  ", "\n   ")
            body += '\n <g mask="url(#cut)">%s\n </g>' % fill(self.ink, "#ffffff").replace("\n  ", "\n  ")
        else:
            body += fill(self.ink, "#ffffff")
        body += fill(self.over, "#ffffff")
        return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">%s\n</svg>\n' % body


ICONS = {}


def icon(name):
    def deco(fn):
        ICONS[name] = fn
        return fn
    return deco


def rot(p, deg, o=(C, C)):
    a = math.radians(deg)
    x, y = p[0] - o[0], p[1] - o[1]
    return (o[0] + x * math.cos(a) - y * math.sin(a), o[1] + x * math.sin(a) + y * math.cos(a))


def star(cx, cy, ro, ri, n, a0=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        a = a0 + math.pi * i / n
        r = ro if i % 2 == 0 else ri
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


# ====================================================================== the 14 tonics (PerkCap T-183 glyphs)

@icon("ironhide_stout")
def _(i):
    i.ucapsule((-0.82, 0.5), (0.22, 0.5), 0.25)
    i.uellipse((-0.28, 0.16), 0.46, 0.36, -0.15)
    i.ucapsule((0.22, 0.5), (0.44, -0.42), 0.22)
    i.ucircle((0.48, -0.62), 0.33)
    i.layer("holes")
    i.uline((0.05, 0.42), (0.2, 0.26), 0.11)
    i.uline((0.3, -0.72), (0.62, -0.78), 0.09)


@icon("second_wind")
def _(i):
    i.uellipse((0.0, 0.02), 0.2, 0.4, 0.0)
    i.ucircle((0.0, -0.42), 0.2)
    for s in (-1.0, 1.0):
        i.utri((0.0, -0.28), (s * 1.0, -0.42), (s * 0.12, 0.08))
        i.utri((s * 0.12, 0.08), (s * 1.0, -0.42), (s * 0.62, -0.06))
        i.utri((0.0, 0.3), (s * 0.42, 0.98), (s * 0.14, 0.32))
    i.layer("holes")
    i.ucircle((0.0, -0.32), 0.08)


@icon("trigger_tonic")
def _(i):
    i.ucircle((0.2, 0.32), 0.4)
    i.ucircle((0.58, 0.42), 0.24)
    i.utri((-0.25, 0.88), (0.58, 0.88), (0.2, 0.3))
    i.ucapsule((0.02, 0.0), (-0.36, -0.88), 0.15)
    i.ucapsule((0.26, -0.04), (0.2, -0.96), 0.14)
    w = 0.11 * G
    i.uline((-0.42, 0.2), (-0.96, 0.2), w)
    i.uline((-0.4, 0.62), (-0.9, 0.62), w)
    i.uline((-0.48, 0.41), (-0.82, 0.41), w)
    i.layer("holes")
    i.ucircle((0.32, 0.22), 0.075)


@icon("twin_barrel")
def _(i):
    i.ucapsule((-0.7, -0.78), (0.62, 0.3), 0.16)
    i.ucapsule((0.7, -0.78), (-0.62, 0.3), 0.16)
    i.ucircle((-0.7, -0.78), 0.24)
    i.ucircle((0.7, -0.78), 0.24)
    for s in (-1.0, 1.0):
        i.ucapsule((0.0, 0.58), (s * 0.42, 0.5), 0.13)
        i.ucapsule((s * 0.42, 0.5), (s * 0.74, 0.74), 0.09)
    i.layer("holes")
    i.ucircle((-0.7, -0.78), 0.1)
    i.ucircle((0.7, -0.78), 0.1)


@icon("marathon_malt")
def _(i):
    i.upoly([(-0.12, -0.82), (0.36, -0.82), (0.4, 0.3), (-0.14, 0.3)])
    i.upoly([(-0.14, 0.2), (0.4, 0.12), (0.86, 0.36), (0.92, 0.62), (-0.14, 0.62)])
    i.upoly([(-0.18, 0.62), (0.94, 0.62), (0.94, 0.76), (-0.18, 0.76)])
    for k in range(3):
        y0 = -0.5 + k * 0.28
        i.ucapsule((-0.16, y0), (-0.92 + k * 0.08, y0 - 0.42 + k * 0.1), 0.085 - k * 0.01)
    i.layer("holes")
    for k2 in range(3):
        y = -0.55 + k2 * 0.25
        i.uline((0.05, y), (0.3, y + 0.08), 0.8)


@icon("hawkeye_brandy")
def _(i):
    w = 0.12 * G
    x, y = i.U((0, 0))
    i.ring(x, y, 0.9 * G, w)
    for d in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        i.line(i.U((d[0] * 0.74, d[1] * 0.74)), i.U((d[0] * 1.08, d[1] * 1.08)), w)
    lens = []
    steps = 7
    for k in range(steps + 1):
        t = k / steps
        lens.append((-0.64 + 1.28 * t, -0.4 * math.sin(math.pi * t)))
    for k in range(steps - 1):
        t = 1.0 - (k + 1) / steps
        lens.append((-0.64 + 1.28 * t, 0.4 * math.sin(math.pi * t)))
    i.upoly(lens)
    i.layer("holes")
    i.ucircle((0, 0), 0.24)
    i.layer("over")
    i.ucircle((0, 0), 0.11)


@icon("packmule_porter")
def _(i):
    for x in (-0.62, 0.0, 0.62):
        i.uline((0.0, 0.2), (x, -1.0), 0.08 * G)
    i.upoly([(-0.34, -0.42), (0.34, -0.42), (0.27, 0.5), (-0.27, 0.5)])
    i.ucircle((0.0, -0.42), 0.34)
    i.uellipse((0.0, 0.58), 0.32, 0.26, 0.0)
    i.uellipse((-0.4, -0.78), 0.14, 0.34, -0.5)
    i.uellipse((0.4, -0.78), 0.14, 0.34, 0.5)
    i.layer("holes")
    i.ucircle((-0.16, -0.24), 0.075)
    i.ucircle((0.16, -0.24), 0.075)
    i.ucircle((-0.12, 0.62), 0.06)
    i.ucircle((0.12, 0.62), 0.06)


@icon("blastproof_bock")
def _(i):
    # the ram (ink) over the starburst (the accent, the other tone, drawn under it)
    i.upoly([(-0.3, -0.32), (0.3, -0.32), (0.24, 0.3), (0.0, 0.58), (-0.24, 0.3)])
    w = 0.17 * G
    i.uarc((-0.42, -0.2), 0.3, math.pi * 1.55, math.pi * 2.95, w)
    i.uarc((0.42, -0.2), 0.3, math.pi * 0.05, math.pi * 1.45, w)
    i.layer("holes")
    i.ucircle((-0.12, -0.06), 0.065)
    i.ucircle((0.12, -0.06), 0.065)
    i.layer("accent")
    i.ucircle((0, 0), 0.48)
    for k in range(8):
        a = math.tau * k / 8.0 + math.pi / 8.0
        d = (math.cos(a), math.sin(a))
        p = (-d[1] * 0.17, d[0] * 0.17)
        i.upoly([(d[0] * 0.3 + p[0], d[1] * 0.3 + p[1]), (d[0] * 1.02, d[1] * 1.02), (d[0] * 0.3 - p[0], d[1] * 0.3 - p[1])])


@icon("overclock_cordial")
def _(i):
    i.ucircle((0, 0), 0.74)
    for k in range(8):
        a = math.tau * k / 8.0
        half = math.tau / 8.0 * 0.2
        wide = half * 1.35
        i.upoly([(math.cos(a - half), math.sin(a - half)), (math.cos(a + half), math.sin(a + half)),
                 (math.cos(a + wide) * 0.7, math.sin(a + wide) * 0.7), (math.cos(a - wide) * 0.7, math.sin(a - wide) * 0.7)])
    i.layer("holes")
    i.ucircle((0, 0), 0.52)
    i.layer("accent")
    i.upoly([(0.12, -0.84), (0.42, -0.84), (0.08, -0.02), (-0.3, -0.02)])
    i.upoly([(-0.06, -0.12), (0.3, -0.12), (-0.12, 0.84), (-0.42, 0.84)])


@icon("skyhook_sekt")
def _(i):
    i.uellipse((-0.08, 0.12), 0.42, 0.17, -0.12)
    i.utri((-0.3, 0.06), (0.18, 0.02), (-0.52, -0.92))
    i.utri((-0.3, 0.06), (-0.52, -0.92), (-0.82, -0.72))
    i.utri((-0.2, 0.2), (0.14, 0.18), (-0.12, 0.72))
    i.ucapsule((0.26, 0.04), (0.66, -0.2), 0.08)
    i.ucircle((0.7, -0.22), 0.12)
    i.utri((0.76, -0.28), (1.02, -0.16), (0.76, -0.15))
    w = 0.07 * G
    i.uline((-0.46, 0.18), (-1.0, 0.36), w)
    i.uline((-0.42, 0.24), (-0.95, 0.48), w)
    i.layer("holes")
    i.ucircle((0.72, -0.25), 0.04)


@icon("magpie_mead")
def _(i):
    i.uellipse((-0.04, 0.08), 0.5, 0.31, -0.5)
    i.ucircle((0.32, -0.36), 0.26)
    i.utri((0.5, -0.47), (0.8, -0.36), (0.52, -0.26))
    i.upoly([(-0.3, 0.26), (-0.1, 0.4), (-0.72, 1.0), (-0.96, 0.84)])
    w = 0.07 * G
    i.uline((0.04, 0.36), (0.1, 0.66), w)
    i.uline((-0.3, 0.66), (0.5, 0.66), w)
    i.layer("holes")
    i.ucircle((0.38, -0.42), 0.05)
    i.uellipse((-0.12, 0.1), 0.24, 0.12, -0.5)
    i.layer("accent")
    i.ucircle((0.84, -0.3), 0.18)


@icon("ledger_lager")
def _(i):
    w = 0.15 * G
    for k in range(4):
        x = -0.5 + k * 0.33
        i.uline((x, -0.62), (x, 0.4), w)
    i.uline((-0.74, 0.28), (0.74, -0.5), w)
    i.layer("accent")
    i.uline((-0.84, 0.66), (0.84, 0.66), 0.07 * G)


@icon("rocket_man")
def _(i):
    r = 18.0

    def tp(pts):
        return [rot(i.U(p), r) for p in pts]
    i.poly(tp([(-0.2, 0.14), (-0.2, 0.52), (-0.44, 0.6), (-0.44, 0.38)]))
    i.poly(tp([(0.2, 0.14), (0.2, 0.52), (0.44, 0.6), (0.44, 0.38)]))
    i.poly(tp([(-0.2, -0.36), (0.2, -0.36), (0.2, 0.52), (-0.2, 0.52)]))
    i.poly(tp([(-0.2, -0.36), (-0.16, -0.62), (-0.07, -0.8), (0.0, -0.86), (0.07, -0.8), (0.16, -0.62), (0.2, -0.36)]))
    i.layer("holes")
    i.poly(tp([(-0.2, 0.08), (0.0, 0.08), (0.0, 0.5), (-0.2, 0.5)]))
    i.poly(tp([(0.0, -0.34), (0.2, -0.34), (0.2, 0.08), (0.0, 0.08)]))
    i.layer("accent")
    i.poly(tp([(-0.16, 0.5), (0.16, 0.5), (0.0, 0.98)]))


@icon("cutthroat_kirsch")
def _(i):
    r = -40.0
    off = (-0.02, -0.12)

    def tp(pts):
        out = []
        for p in pts:
            q = rot((p[0], p[1]), r, (0, 0))
            out.append(i.U((q[0] + off[0], q[1] + off[1])))
        return out
    i.poly(tp([(-0.25, -0.07), (0.38, -0.07), (0.38, 0.09), (-0.25, 0.09)]))
    i.poly(tp([(0.38, -0.07), (0.68, 0.01), (0.52, 0.08), (0.38, 0.09)]))
    i.poly(tp([(-0.31, -0.17), (-0.24, -0.17), (-0.24, 0.19), (-0.31, 0.19)]))
    i.poly(tp([(-0.64, -0.06), (-0.31, -0.06), (-0.31, 0.07), (-0.64, 0.07)]))
    pm = tp([(-0.66, 0.0)])[0]
    i.circle(pm[0], pm[1], 0.075 * G)
    joint = i.U((0.06, -0.12))
    i.layer("holes")
    a, b = tp([(-0.18, -0.005), (0.34, -0.005)])
    i.line(a, b, 0.035 * G * 1.6)
    for ch in ((-0.26, 0.44), (0.2, 0.52)):
        i.ucircle(ch, 0.27)
    i.layer("over")
    for ch in ((-0.26, 0.44), (0.2, 0.52)):
        at = i.U(ch)
        i.line(joint, (at[0], at[1] - 0.18 * G), 0.06 * G * 1.3, cap="round")
        i.ucircle(ch, 0.2)
    i.poly([joint, (joint[0] + 0.18 * G, joint[1] - 0.16 * G), (joint[0] + 0.36 * G, joint[1] - 0.1 * G), (joint[0] + 0.16 * G, joint[1])])


# ====================================================================== buyables and places

@icon("door")
def _(i):
    i.path("M5.5 21.5 V8.5 A6.5 6.5 0 0 1 18.5 8.5 V21.5 Z")
    i.layer("holes")
    i.line((9.8, 5.2), (9.8, 20.6), 1.1)
    i.line((14.2, 5.2), (14.2, 20.6), 1.1)
    i.circle(16.3, 13.8, 1.05)


@icon("wall_buy")
def _(i):
    # a rifle side-on, laid at 30 degrees, in a chalk frame's two corners
    a = -30.0

    def tp(pts):
        return [rot(p, a) for p in pts]
    i.poly(tp([(1.5, 12.2), (7.0, 10.9), (8.6, 10.9), (8.6, 14.0), (6.6, 14.2), (2.2, 16.6)]))
    i.poly(tp([(8.4, 10.5), (15.6, 10.5), (15.6, 13.2), (8.4, 13.4)]))
    i.poly(tp([(11.0, 13.0), (12.9, 13.0), (12.6, 16.2), (11.0, 16.2)]))
    i.poly(tp([(15.4, 10.9), (22.6, 10.9), (22.6, 12.3), (15.4, 12.3)]))
    i.poly(tp([(21.0, 9.7), (21.9, 9.7), (21.9, 11.0), (21.0, 11.0)]))
    i.polyline([(1.5, 6.5), (1.5, 1.5), (6.5, 1.5)], 1.6, cap="square")
    i.polyline([(22.5, 17.5), (22.5, 22.5), (17.5, 22.5)], 1.6, cap="square")


@icon("perk_spot")
def _(i):
    i.rect(10.0, 1.8, 14.0, 3.8, 0.4)
    i.rect(10.6, 3.4, 13.4, 8.0)
    i.path("M10.6 7.6 C8.2 8.6 6.6 10.4 6.6 13 V20 C6.6 21.1 7.4 22 8.5 22 H15.5 C16.6 22 17.4 21.1 17.4 20 V13 C17.4 10.4 15.8 8.6 13.4 7.6 Z")
    i.layer("holes")
    i.rect(8.6, 13.0, 15.4, 18.2, 0.6)
    i.layer("over")
    i.poly(star(12.0, 15.6, 2.1, 0.9, 5))


@icon("crate")
def _(i):
    i.rect(2.5, 5.0, 21.5, 20.5, 1.0)
    i.layer("holes")
    i.line((2.5, 8.8), (21.5, 8.8), 1.1)
    i.path("M9.6 12.3 C9.6 10.2 14.4 10.2 14.4 12.5 C14.4 14.0 12.0 14.2 12.0 15.9", stroke=2.0)
    i.circle(12.0, 18.1, 1.1)


@icon("crucible")
def _(i):
    i.rect(3.5, 2.8, 20.5, 5.2, 0.8)
    i.path("M5.2 5 H18.8 L17.6 13.2 C17.3 14.8 16.2 15.6 14.7 15.6 H9.3 C7.8 15.6 6.7 14.8 6.4 13.2 Z")
    for x in (7.5, 12.0, 16.5):
        i.path("M%s 22.4 C%s 21.6 %s 20.2 %s 17.0 C%s 19.0 %s 20.6 %s 22.4 Z" % (f(x - 1.6), f(x - 2.2), f(x - 1.2), f(x), f(x + 0.6), f(x + 2.0), f(x + 1.6)))
    i.layer("holes")
    i.line((7.0, 8.4), (17.0, 8.4), 1.1)


@icon("power")
def _(i):
    i.poly([(14.2, 1.6), (5.0, 13.6), (10.8, 13.6), (9.0, 22.4), (19.0, 9.6), (13.2, 9.6), (15.8, 1.6)])


@icon("quest")
def _(i):
    i.path("M12 2.3 C16.6 2.3 19.6 8.8 19.6 14 C19.6 18.6 16.3 21.7 12 21.7 C7.7 21.7 4.4 18.6 4.4 14 C4.4 8.8 7.4 2.3 12 2.3 Z")
    i.layer("holes")
    i.polyline([(5.6, 12.4), (8.4, 14.6), (10.6, 11.6), (13.2, 14.8), (15.6, 11.8), (18.6, 14.2)], 1.3, cap="butt")


@icon("objective")
def _(i):
    i.poly(star(12.0, 12.8, 10.6, 4.4, 5))


@icon("intel")
def _(i):
    i.poly([(4.0, 2.5), (14.8, 2.5), (20.0, 7.7), (20.0, 21.5), (4.0, 21.5)])
    i.layer("holes")
    i.polyline([(14.6, 2.0), (14.6, 7.9), (20.5, 7.9)], 1.1, cap="butt")
    for y in (11.0, 14.0, 17.0):
        i.line((7.0, y), (17.0 if y > 11 else 12.5, y), 1.2)


@icon("bank")
def _(i):
    i.poly([(1.8, 8.6), (12.0, 2.4), (22.2, 8.6)])
    i.rect(3.0, 9.4, 21.0, 11.0)
    for x in (5.0, 11.0, 17.0):
        i.rect(x, 11.8, x + 2.0, 18.0)
    i.rect(2.4, 18.8, 21.6, 21.4)


@icon("trap")
def _(i):
    i.path("M12 2.2 L22.6 20.6 H1.4 Z", stroke=0)
    i.layer("holes")
    i.rect(10.9, 8.0, 13.1, 14.6, 0.6)
    i.circle(12.0, 17.4, 1.25)


@icon("ladder")
def _(i):
    i.line((7.0, 1.5), (7.0, 22.5), 2.2)
    i.line((17.0, 1.5), (17.0, 22.5), 2.2)
    for y in (4.8, 9.4, 14.0, 18.6):
        i.line((7.0, y), (17.0, y), 2.0)


@icon("zip_line")
def _(i):
    i.line((1.5, 4.5), (22.5, 12.5), 1.5, cap="round")
    i.circle(11.6, 8.35, 2.3)
    i.line((11.6, 8.5), (11.6, 17.0), 1.8)
    i.line((7.8, 17.6), (15.4, 17.6), 2.4, cap="round")
    i.layer("holes")
    i.circle(11.6, 8.35, 0.8)


@icon("ammo")
def _(i):
    for x in (6.6, 12.0, 17.4):
        i.path("M%s 21.4 V10.2 C%s 7.0 %s 4.6 %s 3.0 C%s 4.6 %s 7.0 %s 10.2 V21.4 Z" % (f(x - 1.9), f(x - 1.9), f(x - 0.9), f(x), f(x + 0.9), f(x + 1.9), f(x + 1.9)))
    i.layer("holes")
    for x in (6.6, 12.0, 17.4):
        i.line((x - 2.2, 10.6), (x + 2.2, 10.6), 0.9)
        i.line((x - 2.2, 18.8), (x + 2.2, 18.8), 0.9)


@icon("workbench")
def _(i):
    # a spanner and a hammer, crossed
    i.line((4.6, 19.4), (14.4, 9.6), 2.6, cap="round")
    i.circle(16.6, 7.4, 4.0)
    i.line((19.4, 19.4), (9.0, 9.0), 2.2, cap="round")
    i.poly([rot(p, 45, (7.6, 7.6)) for p in [(3.4, 5.9), (11.8, 5.9), (11.8, 9.3), (3.4, 9.3)]])
    i.layer("holes")
    i.poly([rot(p, 45, (16.6, 7.4)) for p in [(15.6, 2.6), (17.6, 2.6), (17.6, 7.6), (15.6, 7.6)]])


@icon("lift")
def _(i):
    i.rect(3.2, 1.6, 20.8, 22.4, 1.2)
    i.layer("holes")
    i.rect(5.2, 3.6, 18.8, 20.4, 0.4)
    i.layer("over")
    i.poly([(12.0, 4.6), (16.8, 10.0), (7.2, 10.0)])
    i.poly([(12.0, 19.4), (16.8, 14.0), (7.2, 14.0)])


@icon("powerup")
def _(i):
    i.poly(star(12.0, 12.0, 10.8, 3.2, 4))


@icon("boss")
def _(i):
    i.circle(12.0, 10.0, 8.2)
    i.rect(7.8, 13.0, 16.2, 20.0, 1.6)
    i.layer("holes")
    i.circle(8.7, 10.4, 2.4)
    i.circle(15.3, 10.4, 2.4)
    i.poly([(12.0, 12.8), (10.8, 15.4), (13.2, 15.4)])
    for x in (10.3, 12.0, 13.7):
        i.line((x, 17.0), (x, 20.4), 0.9)


@icon("lock")
def _(i):
    i.path("M8.0 11.0 V8.0 A4.0 4.0 0 0 1 16.0 8.0 V11.0", stroke=2.4, cap="butt")
    i.rect(4.6, 10.4, 19.4, 21.6, 1.6)
    i.layer("holes")
    i.circle(12.0, 14.8, 1.7)
    i.rect(11.2, 15.2, 12.8, 18.8, 0.3)


@icon("check")
def _(i):
    i.polyline([(3.6, 12.6), (9.4, 18.4), (20.6, 5.8)], 3.4)


@icon("no_power")
def _(i):
    i.poly([(14.2, 1.6), (5.0, 13.6), (10.8, 13.6), (9.0, 22.4), (19.0, 9.6), (13.2, 9.6), (15.8, 1.6)])
    i.layer("holes")
    i.line((2.4, 2.4), (21.6, 21.6), 4.2)
    i.layer("over")
    i.line((3.2, 3.2), (20.8, 20.8), 1.8, cap="round")


# ====================================================================== vehicles

@icon("sherman")
def _(i):
    i.poly([(1.6, 15.2), (3.8, 12.0), (20.2, 12.0), (22.4, 15.2), (20.2, 19.6), (3.8, 19.6)])
    i.poly([(7.6, 7.8), (14.8, 7.8), (16.6, 12.2), (6.6, 12.2)])
    i.line((14.6, 9.4), (22.8, 9.4), 1.7)
    i.layer("holes")
    for x in (5.6, 9.2, 12.8, 16.4):
        i.circle(x + 0.8, 16.4, 1.25)


@icon("jet")
def _(i):
    i.poly([(12.0, 4.2), (22.6, 13.0), (22.0, 14.6), (16.0, 14.2), (14.2, 17.8), (12.0, 16.4), (9.8, 17.8), (8.0, 14.2), (2.0, 14.6), (1.4, 13.0)])
    i.layer("holes")
    i.ellipse(12.0, 9.4, 0.95, 1.8)
    i.line((9.6, 12.2), (9.6, 14.0), 1.0)
    i.line((14.4, 12.2), (14.4, 14.0), 1.0)


@icon("horse")
def _(i):
    i.poly([(15.4, 2.2), (17.2, 4.8), (19.2, 6.4), (20.2, 10.0), (21.2, 21.0), (11.0, 21.0), (11.8, 15.6), (9.6, 13.6),
            (5.4, 15.2), (3.2, 14.2), (2.8, 11.6), (6.8, 7.2), (10.8, 4.8), (13.6, 4.2)])
    i.layer("holes")
    i.circle(11.4, 8.2, 0.95)
    i.circle(4.6, 12.6, 0.6)


@icon("motorcycle")
def _(i):
    i.ring(5.6, 16.2, 3.6, 2.1)
    i.ring(18.4, 16.2, 3.6, 2.1)
    i.polyline([(5.6, 16.2), (9.4, 10.6), (15.4, 10.6), (18.4, 16.2)], 1.8)
    i.poly([(8.2, 9.4), (13.6, 8.4), (15.6, 10.6), (9.0, 11.4)])
    i.line((16.0, 7.0), (18.4, 16.2), 1.8, cap="round")
    i.line((14.8, 6.6), (18.0, 5.8), 1.7, cap="round")


# ====================================================================== people

@icon("player")
def _(i):
    i.poly([(12.0, 1.8), (20.2, 21.6), (12.0, 16.8), (3.8, 21.6)])


@icon("bot")
def _(i):
    i.path("M3.6 15.2 C3.6 8.4 7.4 4.2 12.0 4.2 C16.6 4.2 20.4 8.4 20.4 15.2 Z")
    i.rect(1.4, 14.6, 22.6, 17.4, 1.2)
    i.layer("holes")
    i.line((6.0, 11.6), (18.0, 11.6), 1.1)


@icon("jakub")
def _(i):
    i.path("M12 1.8 L20.6 5.0 V11.2 C20.6 16.6 16.8 20.2 12 22.2 C7.2 20.2 3.4 16.6 3.4 11.2 V5.0 Z")
    i.layer("holes")
    i.path("M12 5.0 L17.6 7.1 V11.3 C17.6 14.9 15.2 17.5 12 18.9 C8.8 17.5 6.4 14.9 6.4 11.3 V7.1 Z", stroke=1.2)


@icon("downed")
def _(i):
    i.ring(12.0, 12.0, 9.6, 2.0)
    i.rect(10.0, 5.8, 14.0, 18.2, 0.5)
    i.rect(5.8, 10.0, 18.2, 14.0, 0.5)


# ====================================================================== the mark types (the radial, the pins)

@icon("mark_pin")
def _(i):
    i.path("M12 22.8 C12 22.8 3.8 14.6 3.8 9.4 A8.2 8.2 0 0 1 20.2 9.4 C20.2 14.6 12 22.8 12 22.8 Z")


@icon("go_here")
def _(i):
    i.line((6.0, 2.0), (6.0, 22.4), 2.2)
    i.poly([(7.0, 2.6), (20.2, 6.8), (7.0, 11.0)])
    i.ellipse(6.0, 21.6, 3.6, 1.2)


@icon("defend")
def _(i):
    i.poly([(4.6, 21.6), (4.6, 7.4), (7.4, 7.4), (7.4, 3.6), (10.4, 3.6), (10.4, 7.4), (13.6, 7.4), (13.6, 3.6), (16.6, 3.6), (16.6, 7.4), (19.4, 7.4), (19.4, 21.6)])
    i.layer("holes")
    i.path("M9.6 21.8 V16.4 A2.4 2.4 0 0 1 14.4 16.4 V21.8 Z")
    i.rect(11.0, 9.6, 13.0, 12.6)


@icon("danger")
def _(i):
    i.poly([(12.0, 1.4), (22.6, 12.0), (12.0, 22.6), (1.4, 12.0)])
    i.layer("holes")
    i.rect(10.9, 6.4, 13.1, 13.6, 0.6)
    i.circle(12.0, 16.6, 1.3)


@icon("regroup")
def _(i):
    i.poly([(12.0, 9.2), (8.6, 3.4), (15.4, 3.4)])
    i.poly([(12.0, 14.8), (8.6, 20.6), (15.4, 20.6)])
    i.poly([(9.2, 12.0), (3.4, 8.6), (3.4, 15.4)])
    i.poly([(14.8, 12.0), (20.6, 8.6), (20.6, 15.4)])
    i.circle(12.0, 12.0, 1.9)


@icon("note")
def _(i):
    body = [(10.0, 1.8), (14.0, 1.8), (14.0, 16.6), (10.0, 16.6)]
    tip = [(10.0, 17.2), (14.0, 17.2), (12.0, 22.0)]
    i.poly([rot(p, 45) for p in body])
    i.poly([rot(p, 45) for p in tip])
    i.layer("holes")
    i.line(rot((9.6, 5.0), 45), rot((14.4, 5.0), 45), 1.1)


@icon("buy")
def _(i):
    i.circle(12.0, 12.0, 10.0)
    i.layer("holes")
    i.ring(12.0, 12.0, 7.8, 1.1)
    i.path("M15.4 8.4 C14.4 6.6 8.8 6.4 8.8 9.4 C8.8 12.4 15.3 11.6 15.3 14.8 C15.3 17.8 9.4 17.6 8.4 15.6", stroke=2.0)


@icon("collect")
def _(i):
    i.poly([(2.6, 11.4), (5.0, 11.4), (5.0, 19.4), (19.0, 19.4), (19.0, 11.4), (21.4, 11.4), (21.4, 21.8), (2.6, 21.8)])
    i.poly([(10.0, 2.0), (14.0, 2.0), (14.0, 9.4), (17.4, 9.4), (12.0, 16.0), (6.6, 9.4), (10.0, 9.4)])


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    n = 0
    for name, fn in ICONS.items():
        if only and name not in only:
            continue
        ic = Icon()
        fn(ic)
        with open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(ic.svg())
        acc = os.path.join(OUT, name + "_accent.svg")
        if ic.accent:
            with open(acc, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(ic.svg("accent"))
        elif os.path.exists(acc):
            os.remove(acc)
        n += 1
    print("wrote %d icons to %s" % (n, OUT))


if __name__ == "__main__":
    main()
