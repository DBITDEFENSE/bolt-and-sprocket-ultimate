"""The Ho 229's own textures (T-335, UPDATE 23 section 5): generated, no third-party image.

    python -I tools_src/blender/world/gen_ho229_textures.py

Writes assets/ours/world/ho229/textures/:
  ho229_skin_albedo.png  2048 x 2048: the wing's paint seen from above (upper half of the atlas: the top skin; lower
                         half: the underside, also seen from above). Late-war two-tone grey-green splinter on top, light
                         blue-grey below; the steel-tube centre section skinned in riveted metal panels, the outer wings
                         plywood (grain under the paint, a torn patch near the port tip, primer on replaced panels),
                         leading-edge chipping, walkway scuffs by the cockpit, exhaust soot on the heat plates, oil and
                         mud underneath. No markings, numbers, text or insignia (docs/ART_FACTIONS.md).
  ho229_skin_normal.png  the same atlas's normal map (OpenGL / +Y up, Godot's): panel seams, rivets, plywood grain, dents
  ho229_skin_orm.png     glTF's packing: R occlusion, G roughness, B metallic
  ho229_dials.png        1024 x 512: the instrument faces (airspeed km/h, altimeter m, turn and slip, fuel, RPM U/min,
                         a clock), white on black; numerals drawn with Pillow's bundled default font (Aileron, CC0)
  ho229_reticle.png      256 x 256 RGBA: the reflector sight's ring and pip (an additive glow on the sight's glass)
The UV projection and every outline come from ho229_shape.py, so the seams line up with the model's cut lines.
Deterministic (fixed seeds).
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ho229_shape as S  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "ours", "world", "ho229", "textures")
W = 2048
H = 1024            # each half of the skin atlas
RNG = np.random.default_rng(229)


def hexc(s):
    s = s.strip("#")
    return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


DARK = hexc("2b2c22")      # the splinter: a dark green-brown
LIGHT = hexc("404a3b")     # the ground colour: a worn grey-green
UNDER = hexc("8b989f")     # light blue-grey below
PRIMER = hexc("6a4532")    # dull red-brown primer on a replaced panel
PLY = hexc("9c7c54")       # bare plywood
PLY_DARK = hexc("5e4429")
METAL = hexc("8e9193")     # bare steel / dural
SOOT = hexc("161412")


# ================================================================== helpers

def coords():
    """x (metres) per column and z per row of one atlas half."""
    xs = S.TEX_X0 + (np.arange(W) + 0.5) / W * (S.TEX_X1 - S.TEX_X0)
    zs = S.TEX_Z0 + (np.arange(H) + 0.5) / H * (S.TEX_Z1 - S.TEX_Z0)
    return np.meshgrid(xs, zs)


def px_x(x):
    return (x - S.TEX_X0) / (S.TEX_X1 - S.TEX_X0) * W


def px_z(z):
    return (z - S.TEX_Z0) / (S.TEX_Z1 - S.TEX_Z0) * H


def value_noise(shape, cell, seed, octaves=4):
    """Fractal value noise in 0..1 (cell = the first octave's size in pixels)."""
    rng = np.random.default_rng(seed)
    h, w = shape
    out = np.zeros(shape, dtype=np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = max(2, int(cell / (2 ** o)))
        gh, gw = h // c + 3, w // c + 3
        g = rng.random((gh, gw)).astype(np.float32)
        yy = np.arange(h) / c
        xx = np.arange(w) / c
        y0 = yy.astype(int)
        x0 = xx.astype(int)
        fy = (yy - y0)[:, None]
        fx = (xx - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy)
        fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]
        b = g[y0][:, x0 + 1]
        c_ = g[y0 + 1][:, x0]
        d = g[y0 + 1][:, x0 + 1]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c_ * (1 - fx) + d * fx) * fy)
        tot += amp
        amp *= 0.5
    return out / tot


def streak_noise(shape, sx, sz, seed):
    """Noise stretched along z (rows): streaks that run aft."""
    small = value_noise((max(4, shape[0] // sz), max(4, shape[1] // sx)), 3, seed, 3)
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((shape[1], shape[0]), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255.0


def blur(a, r):
    im = Image.fromarray(np.clip(a * 255.0, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255.0


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def line_mask(lines, width=1.6, closed=False):
    """A 0..1 mask of polylines given in metres [(x, z), ...] (antialiased via a supersampled draw)."""
    ss = 2
    im = Image.new("L", (W * ss, H * ss), 0)
    dr = ImageDraw.Draw(im)
    for pts, cl in lines:
        p = [(px_x(x) * ss, px_z(z) * ss) for (x, z) in pts]
        if cl:
            p = p + [p[0]]
        dr.line(p, fill=255, width=max(1, int(round(width * ss))))
    im = im.resize((W, H), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def dot_mask(points, r_px):
    ss = 2
    im = Image.new("L", (W * ss, H * ss), 0)
    dr = ImageDraw.Draw(im)
    rr = r_px * ss
    for (x, z) in points:
        cx, cz = px_x(x) * ss, px_z(z) * ss
        dr.ellipse((cx - rr, cz - rr, cx + rr, cz + rr), fill=255)
    im = im.resize((W, H), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def rivets_along(pts, spacing=0.055, offset=0.018):
    """Rivet centres in two rows either side of a polyline."""
    out = []
    for i in range(len(pts) - 1):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        L = math.hypot(x1 - x0, z1 - z0)
        if L < 1e-4:
            continue
        nx, nz = -(z1 - z0) / L, (x1 - x0) / L
        n = int(L / spacing)
        for k in range(n + 1):
            t = k / max(1, n)
            px, pz = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
            for s in (-1.0, 1.0):
                out.append((px + nx * offset * s, pz + nz * offset * s))
    return out


# ================================================================== the panel layout

def panel_lines():
    """[(upper?, [(x, z), ...], closed?, metal?)]: the seams of the skin."""
    out = []
    for s in (-1.0, 1.0):
        # the root joint between the steel centre section and the plywood wing
        xr = S.CENTRE_HALF * s
        out.append((None, [(xr, S.le_z(xr) + 0.02), (xr, S.te_z(xr) - 0.02)], False, True))
        # centre-section stringers (spanwise stations) and frames (chordwise)
        for xs in (0.52, 1.6):
            x = xs * s
            out.append((None, [(x, S.le_z(x) + 0.25), (x, S.te_z(x) - 0.05)], False, True))
        for zf in (-2.6, -1.95, -0.25, 0.55, 1.35, 2.15):
            x0, x1 = 0.52 * s, S.CENTRE_HALF * s
            if S.le_z(x1) < zf < S.te_z(x1) - 0.05 or S.le_z(x0) < zf < S.te_z(x0):
                xa = x0
                xb = x1
                out.append((None, [(xa, zf), (xb, zf)], False, True))
        # the engine access doors on top (over each turbojet) and the gun bay hatch
        ex = S.ENGINE_X * s
        out.append((True, [(ex - 0.42, -2.55), (ex + 0.42, -2.55), (ex + 0.42, -0.35), (ex - 0.42, -0.35)], True, True))
        out.append((True, [(ex - 0.42, -0.25), (ex + 0.42, -0.25), (ex + 0.42, 1.25), (ex - 0.42, 1.25)], True, True))
        gx = S.GUN_X * s
        out.append((True, [(gx - 0.2, -2.25), (gx + 0.2, -2.25), (gx + 0.2, -1.2), (gx - 0.2, -1.2)], True, True))
        out.append((False, [(ex - 0.38, -2.4), (ex + 0.38, -2.4), (ex + 0.38, 0.9), (ex - 0.38, 0.9)], True, True))
        # outer wing: the leading-edge strip's seam, an inspection hatch, the fuel tank's cover
        xs = np.linspace(S.CENTRE_HALF + 0.05, S.HALF_SPAN - 0.35, 24) * s
        out.append((None, [(x, S.le_z(x) + 0.16) for x in xs], False, False))
        for (hx, hz, hw, hl) in ((3.3, -0.55, 0.22, 0.3), (5.2, 0.6, 0.18, 0.24)):
            x = hx * s
            out.append((None, [(x - hw, hz - hl), (x + hw, hz - hl), (x + hw, hz + hl), (x - hw, hz + hl)], True, False))
        fx = 2.85 * s
        out.append((True, [(fx - 0.38, -1.35), (fx + 0.38, -1.35), (fx + 0.38, -0.6), (fx - 0.38, -0.6)], True, False))
        # the outer panel's joint (the model's split between the centre and the outer wing nodes)
        xo = S.OUTER_SPLIT * s
        out.append((None, [(xo, S.le_z(xo) + 0.01), (xo, S.te_z(xo) - 0.01)], False, False))
    # the nose cap and the cockpit's surround
    xs = np.linspace(-0.85, 0.85, 17)
    out.append((None, [(x, S.le_z(x) + 0.55) for x in xs], False, True))
    c = S.COCKPIT
    ell = [(math.sin(a) * (c["a"] + 0.14), c["z"] + math.cos(a) * (c["b"] + 0.16)) for a in np.linspace(0, math.tau, 40)]
    out.append((True, ell, True, True))
    # the heat plates behind the nozzles (top)
    for s in (-1.0, 1.0):
        ex = S.ENGINE_X * s
        out.append((True, [(ex - 0.5, 1.45), (ex + 0.5, 1.45), (ex + 0.5, S.te_z(ex) - 0.03), (ex - 0.5, S.te_z(ex) - 0.03)], True, True))
    # the moving surfaces and the bays (ho229_shape's cut lines)
    for upper, pts in S.all_cut_outlines():
        out.append((upper, pts, True, False))
    return out


# ================================================================== the skin

def skin_half(upper):
    X, Z = coords()
    ax = np.abs(X)
    le = np.vectorize(S.le_z)(X[0])[None, :]
    te = np.vectorize(S.te_z)(X[0])[None, :]
    inside = (Z >= le - 0.03) & (Z <= te + 0.03) & (ax <= S.HALF_SPAN + 0.02)
    d_le = np.clip(Z - le, 0.0, 9.0)          # metres behind the leading edge
    d_te = np.clip(te - Z, 0.0, 9.0)
    metal = ax < S.CENTRE_HALF
    seed = 11 if upper else 23
    big = value_noise((H, W), 220, seed, 5)
    mid = value_noise((H, W), 40, seed + 1, 4)
    fine = value_noise((H, W), 6, seed + 2, 2)

    # ---- the paint
    if upper:
        # the splinter pattern: straight-edged patches (sides of random lines, XORed), slightly oversprayed edges
        # (a Voronoi partition: straight-edged polygons, each cell one of the two tones; mirrored left/right like a
        # factory pattern would not be, so it is not)
        rng = np.random.default_rng(81)
        n = 34
        sx = rng.uniform(-8.8, 8.8, n)
        sz = rng.uniform(-3.8, 3.6, n) * 0.55   # cells stretched along the span
        tone = rng.random(n) > 0.4    # (True = the grey-green ground: about 60 %)
        best = np.full((H, W), 1e9, dtype=np.float32)
        par = np.zeros((H, W), dtype=bool)
        for i in range(n):
            d = (X - sx[i]) ** 2 + ((Z * 0.55) - sz[i]) ** 2 * 1.0
            closer = d < best
            best = np.where(closer, d, best)
            par = np.where(closer, tone[i], par)
        mask = blur(par.astype(np.float32), 1.4)
        base = DARK[None, None, :] * (1 - mask[..., None]) + LIGHT[None, None, :] * mask[..., None]
    else:
        base = np.broadcast_to(UNDER, (H, W, 3)).copy()
    # sun-faded and dirty, low frequency
    base *= (0.9 + 0.1 * big)[..., None]
    base *= (0.97 + 0.05 * mid)[..., None]
    rough = 0.7 + 0.1 * mid + 0.05 * fine     # late-war paint is matte
    metallic = np.zeros((H, W), dtype=np.float32)
    height = np.zeros((H, W), dtype=np.float32)

    # ---- plywood grain under the paint on the outer wings (bands along the span)
    gr = value_noise((H, W // 16), 3, seed + 6, 2)
    gr = np.asarray(Image.fromarray((gr * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(np.float32) / 255.0
    ply_w = (~metal).astype(np.float32)
    base *= (1.0 + (gr - 0.5) * 0.06 * ply_w)[..., None]
    height += (gr - 0.5) * 0.25 * ply_w

    # ---- seams, rivets
    lines = panel_lines()
    seam_lines = [(pts, cl) for (u, pts, cl, mt) in lines if u is None or u == upper]
    seams = line_mask(seam_lines, 1.7)
    rv = []
    for (u, pts, cl, mt) in lines:
        if mt and (u is None or u == upper):
            p = pts + [pts[0]] if cl else pts
            rv.extend(rivets_along(p))
    rivets = dot_mask([(x, z) for (x, z) in rv if abs(x) < S.CENTRE_HALF + 0.05], 1.05)
    height -= seams * 1.0
    height += rivets * 0.55
    # grime in the seams and streaking aft of them (the airflow drags dirt back)
    grime = np.maximum(seams, blur(seams, 2.0) * 0.6)
    streak = blur(seams, 1.0)
    for k in range(1, 18):
        streak = np.maximum(streak, np.roll(seams, k * 2, axis=0) * (1.0 - k / 18.0) * 0.35)
    streak *= streak_noise((H, W), 3, 60, seed + 8)
    base *= (1.0 - 0.38 * grime - 0.16 * streak)[..., None]
    base *= (1.0 - 0.12 * rivets)[..., None]

    # ---- replaced panels in primer, the torn plywood patch near the port tip (top)
    if upper:
        for (x0, x1, z0, z1) in ((3.78, 4.32, -0.58, -0.12),):
            m = ((X > x0) & (X < x1) & (Z > z0) & (Z < z1)).astype(np.float32)
            m = blur(m, 0.6)
            base = base * (1 - m[..., None]) + (PRIMER * (0.9 + 0.15 * mid[..., None])) * m[..., None]
            rough = rough * (1 - m) + 0.72 * m
        # torn plywood: a jagged hole in the paint with splintered edges
        tn = value_noise((H, W), 18, 77, 3)
        cx, cz = -7.25, 1.75
        r = np.sqrt(((X - cx) / 0.42) ** 2 + ((Z - cz) / 0.28) ** 2) + (tn - 0.5) * 0.6
        tear = smooth(1.0, 0.85, r)
        edge = smooth(1.12, 0.98, r) - tear
        base = base * (1 - tear[..., None]) + (PLY * (0.85 + 0.25 * gr[..., None])) * tear[..., None]
        base = base * (1 - 0.5 * edge[..., None]) + PLY_DARK * 0.5 * edge[..., None]
        rough = rough * (1 - tear) + 0.82 * tear
        height -= tear * 0.6 + edge * 0.3

    # ---- leading-edge wear: chips to bare metal (centre) or plywood (outer)
    chipn = value_noise((H, W), 10, seed + 9, 3)
    wear = smooth(0.07, 0.0, d_le) * 0.8 + smooth(0.04, 0.0, d_te) * 0.25
    wear *= 0.55 + 0.45 * smooth(0.35, 0.75, big)     # worn in places, not along the whole edge
    chip = (chipn > 0.84 - wear * 0.35).astype(np.float32) * np.clip(wear * 2.0, 0, 1)
    chip = blur(chip, 0.5)
    under_col = np.where(metal[..., None], METAL[None, None, :], PLY[None, None, :])
    base = base * (1 - chip[..., None]) + under_col * chip[..., None]
    metallic = np.maximum(metallic, chip * metal.astype(np.float32))
    rough = rough * (1 - chip) + np.where(metal, 0.38, 0.75) * chip
    height -= chip * 0.25

    if upper:
        # ---- walkway scuffs by the cockpit (both roots) and the boarding step
        for s in (-1.0, 1.0):
            m = smooth(0.55, 0.15, np.sqrt(((X - 0.85 * s) / 0.6) ** 2 + ((Z + 0.9) / 0.9) ** 2))
            sc = m * (0.45 + 0.55 * mid)
            base *= (1.0 - 0.22 * sc)[..., None]
            rough = rough * (1 - sc) + 0.48 * sc
            ch = (chipn > 0.86 - 0.25 * m).astype(np.float32) * m
            base = base * (1 - ch[..., None]) + METAL * 0.8 * ch[..., None]
            metallic = np.maximum(metallic, ch * 0.9)
        # ---- the heat plates (bare steel, blued and sooted) and the exhaust soot that runs aft over them
        for s in (-1.0, 1.0):
            ex = S.ENGINE_X * s
            plate = ((np.abs(X - ex) < 0.5) & (Z > 1.45) & (Z < te - 0.03)).astype(np.float32)
            plate = blur(plate, 0.6)
            heat = METAL * (0.55 + 0.25 * mid[..., None]) + np.array([0.04, 0.02, 0.06], np.float32) * big[..., None]
            base = base * (1 - plate[..., None]) + heat * plate[..., None]
            metallic = np.maximum(metallic, plate * 0.85)
            rough = rough * (1 - plate) + 0.42 * plate
            # soot: from the nozzle's exit back, widening, streaky
            wz = np.clip((Z - 1.2) / 2.0, 0.0, 1.0)
            spread = 0.32 + 0.35 * wz
            st = smooth(1.0, 0.0, np.abs(X - ex) / spread) * smooth(1.1, 1.6, Z) * (0.55 + 0.45 * streak_noise((H, W), 2, 40, 31 + int(s)))
            st = np.clip(st * 1.1, 0, 1)
            base = base * (1 - 0.85 * st[..., None]) + SOOT * 0.85 * st[..., None]
            rough = rough * (1 - st) + 0.88 * st
            metallic *= (1 - 0.7 * st)
    else:
        # ---- the underside: oil from the engines and the gear bays, mud behind the nose wheel, grime aft
        for s in (-1.0, 1.0):
            for (sx, z0, w, k) in ((S.ENGINE_X, -1.0, 0.28, 0.5), (S.MAIN_BAY[0], 0.45, 0.2, 0.45)):
                x = sx * s
                st = smooth(1.0, 0.0, np.abs(X - x) / (w + 0.25 * np.clip(Z - z0, 0, 3))) * smooth(z0 - 0.1, z0 + 0.3, Z)
                st *= streak_noise((H, W), 2, 30, 51 + int(s * 3) + int(sx * 10))
                st *= smooth(3.2, 1.0, Z - z0)
                base *= (1.0 - k * st)[..., None]
                rough = rough * (1 - st * 0.6) + 0.3 * st * 0.6   # oil is glossier
        mud = smooth(1.0, 0.0, np.abs(X) / (0.5 + 0.3 * np.clip(Z + 1.9, 0, 3))) * smooth(-2.0, -1.6, Z) * smooth(1.8, 0.2, Z + 1.9)
        mud *= (value_noise((H, W), 4, 61, 2) > 0.66).astype(np.float32) * 0.7
        base = base * (1 - 0.6 * mud[..., None]) + hexc("4a3d2d") * 0.6 * mud[..., None]
        rough = np.maximum(rough, mud * 0.9)
        aft = smooth(0.9, 0.0, d_te) * 0.25
        base *= (1.0 - aft)[..., None]

    # outside the planform: a neutral fill (never seen; keeps the mip edges clean)
    fill = UNDER if not upper else DARK
    edge_k = inside.astype(np.float32)
    base = base * edge_k[..., None] + fill * (1 - edge_k[..., None])
    ao = np.clip(1.0 - 0.55 * blur(seams, 1.5) - 0.3 * seams, 0.0, 1.0)
    return base, np.clip(rough, 0.05, 1.0), np.clip(metallic, 0.0, 1.0), height, ao


def normal_from_height(h, strength):
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -gx * strength
    ny = gy * strength     # OpenGL convention (+Y up in tangent space: v grows downward in the image)
    nz = np.ones_like(h)
    L = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / L, ny / L, nz / L], axis=-1)


def save_rgb(a, name):
    im = Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB")
    im.save(os.path.join(OUT, name), optimize=True)


def skin():
    halves = [skin_half(True), skin_half(False)]
    albedo = np.concatenate([halves[0][0], halves[1][0]], axis=0)
    rough = np.concatenate([halves[0][1], halves[1][1]], axis=0)
    metal = np.concatenate([halves[0][2], halves[1][2]], axis=0)
    height = np.concatenate([halves[0][3], halves[1][3]], axis=0)
    ao = np.concatenate([halves[0][4], halves[1][4]], axis=0)
    save_rgb(albedo, "ho229_skin_albedo.png")
    save_rgb(normal_from_height(height, 1.6) * 0.5 + 0.5, "ho229_skin_normal.png")
    save_rgb(np.stack([ao, rough, metal], axis=-1), "ho229_skin_orm.png")


# ================================================================== the instruments

FACE = (20, 20, 19)
INK = (232, 226, 206)
CELL = 256


def _font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def _text(dr, xy, s, size, fill=INK):
    f = _font(size)
    box = dr.textbbox((0, 0), s, font=f)
    w, h = box[2] - box[0], box[3] - box[1]
    dr.text((xy[0] - w / 2 - box[0], xy[1] - h / 2 - box[1]), s, font=f, fill=fill)


def _dial(dr, ox, oy, a0, a1, majors, minors, labels, unit, sub=""):
    """A dial in the cell at (ox, oy): ticks from angle a0 to a1 (degrees clockwise from 12 o'clock)."""
    cx, cy, R = ox + CELL / 2, oy + CELL / 2, CELL / 2 - 6
    dr.ellipse((cx - R - 4, cy - R - 4, cx + R + 4, cy + R + 4), fill=(52, 52, 50))
    dr.ellipse((cx - R, cy - R, cx + R, cy + R), fill=FACE)
    n = (majors - 1) * minors
    for k in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * k / n)
        major = k % minors == 0
        r0 = R - (24 if major else 13)
        w = 4 if major else 2
        dr.line((cx + math.sin(a) * r0, cy - math.cos(a) * r0, cx + math.sin(a) * (R - 4), cy - math.cos(a) * (R - 4)), fill=INK, width=w)
    for i, lab in enumerate(labels):
        if lab == "":
            continue
        a = math.radians(a0 + (a1 - a0) * i / (len(labels) - 1))
        rr = R - 44
        _text(dr, (cx + math.sin(a) * rr, cy - math.cos(a) * rr), lab, 26)
    _text(dr, (cx, cy + R * 0.42), unit, 18)
    if sub:
        _text(dr, (cx, cy - R * 0.36), sub, 15)


def dials():
    im = Image.new("RGB", (CELL * 4, CELL * 2), (30, 30, 29))
    dr = ImageDraw.Draw(im)
    # 0 airspeed: 0..1000 km/h over -160..+160
    _dial(dr, 0, 0, -160, 160, 11, 5, [str(i) for i in range(11)], "km/h", "x100")
    # 1 altimeter: 0..1000 m per turn
    _dial(dr, CELL, 0, 0, 360, 11, 5, [str(i) for i in range(10)] + [""], "m", "x100")
    # 2 turn and slip: index marks and the ball's tube
    ox, oy = CELL * 2, 0
    cx, cy, R = ox + CELL / 2, oy + CELL / 2, CELL / 2 - 6
    dr.ellipse((cx - R - 4, cy - R - 4, cx + R + 4, cy + R + 4), fill=(52, 52, 50))
    dr.ellipse((cx - R, cy - R, cx + R, cy + R), fill=FACE)
    for a in (-40, -20, 0, 20, 40):
        ar = math.radians(a)
        L = 30 if a == 0 else (24 if abs(a) == 40 else 16)
        dr.line((cx + math.sin(ar) * (R - L), cy - math.cos(ar) * (R - L), cx + math.sin(ar) * (R - 4), cy - math.cos(ar) * (R - 4)), fill=INK, width=5 if a == 0 else 3)
    tube_r = R * 0.62
    dr.arc((cx - tube_r - 13, cy - tube_r - 13, cx + tube_r + 13, cy + tube_r + 13), 90 - 32, 90 + 32, fill=(150, 150, 140), width=26)
    for a in (-7, 7):
        ar = math.radians(180 + a)
        dr.line((cx + math.sin(ar) * (tube_r - 14), cy - math.cos(ar) * (tube_r - 14), cx + math.sin(ar) * (tube_r + 14), cy - math.cos(ar) * (tube_r + 14)), fill=(20, 20, 20), width=3)
    _text(dr, (cx - R * 0.5, cy - R * 0.05), "L", 22)
    _text(dr, (cx + R * 0.5, cy - R * 0.05), "R", 22)
    # 3 fuel: 0..1 over -120..+120
    _dial(dr, CELL * 3, 0, -120, 120, 5, 2, ["0", "1/4", "1/2", "3/4", "1/1"], "l", "")
    # 4 RPM: 0..10 (x1000 U/min) over -150..+150
    _dial(dr, 0, CELL, -150, 150, 11, 2, [str(i) for i in range(11)], "U/min", "x1000")
    # 5 a clock (its hands painted: it is not wired)
    ox, oy = CELL, CELL
    _dial(dr, ox, oy, 0, 360, 13, 5, [str(i) for i in (12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)] + [""], "", "")
    cx, cy = ox + CELL / 2, oy + CELL / 2
    for (a, L, w) in ((304, 62, 6), (48, 92, 4)):
        ar = math.radians(a)
        dr.line((cx, cy, cx + math.sin(ar) * L, cy - math.cos(ar) * L), fill=INK, width=w)
    # 6 a blank black plate (the panel's face), 7 the stick grip's rubber (dark)
    dr.rectangle((CELL * 2, CELL, CELL * 3 - 1, CELL * 2 - 1), fill=(24, 24, 23))
    dr.rectangle((CELL * 3, CELL, CELL * 4 - 1, CELL * 2 - 1), fill=(14, 14, 14))
    im.save(os.path.join(OUT, "ho229_dials.png"), optimize=True)


def reticle():
    ss = 4
    S_ = 256 * ss
    im = Image.new("RGBA", (S_, S_), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    c = S_ / 2
    col = (255, 170, 70, 255)
    r = S_ * 0.36
    dr.ellipse((c - r, c - r, c + r, c + r), outline=col, width=6 * ss)
    for (dx, dy) in ((1, 0), (-1, 0), (0, 1)):
        dr.line((c + dx * r * 0.45, c + dy * r * 0.45, c + dx * r * 0.85, c + dy * r * 0.85), fill=col, width=5 * ss)
    pr = 9 * ss
    dr.ellipse((c - pr, c - pr, c + pr, c + pr), fill=col)
    im = im.resize((256, 256), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
    im.save(os.path.join(OUT, "ho229_reticle.png"), optimize=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    skin()
    dials()
    reticle()
    print("[gen_ho229_textures] wrote", ", ".join(sorted(os.listdir(OUT))))


if __name__ == "__main__":
    main()
