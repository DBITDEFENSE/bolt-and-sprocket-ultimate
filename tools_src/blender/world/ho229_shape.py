"""The Ho 229's shape, shared by the Blender model (ho229.py) and the texture generator (gen_ho229_textures.py)
(T-335, UPDATE 23 section 5). Pure Python: no bpy, no numpy.

Frame: Godot's (metres, +Y up, the nose toward -Z, +X the starboard wing), origin = the floor under the wing's centre
with the gear down (the wheels touch y = 0). Span 16.8 m.

The planform: a blunt rounded nose, the leading edge swept 33.5 degrees, the trailing edge a shallow W (a pointed
centre "tail", the nozzles' notches at |x| 1.0..2.2, then the outer panels swept back a little to rounded tips). The
section: a symmetric 4-digit foil, thick over the centre section (18.5 % of the chord at the root: the cockpit and the
two engines live in it) thinning to 10 % at the tips, a little dihedral, a cockpit hump on the top skin.
"""
import math

HALF_SPAN = 8.4
SWEEP = math.radians(33.5)
TAN_SWEEP = math.tan(SWEEP)
NOSE_Z = -3.75
NOSE_ROUND = 0.9     # the leading edge's apex is rounded over |x| < NOSE_ROUND
TIP_ROUND = 0.75     # the last metres of span close elliptically
CENTRE_HALF = 2.2    # the steel-tube centre section reaches |x| 2.2; outboard the plywood wings

# where things are (model space)
ENGINE_X = 1.05      # the turbojets' axes at x = +-ENGINE_X
ENGINE_R = 0.36
GUN_X = 1.72         # the cannon ports in the leading edge
NOSE_GEAR = {"x": 0.0, "z": -2.05, "y_trunnion": 1.42, "wheel_r": 0.27, "tyre_w": 0.15}
MAIN_GEAR = {"x": 2.0, "z": 0.25, "y_trunnion": 1.45, "wheel_r": 0.32, "tyre_w": 0.18}
# bays in the lower skin: (x centre, half width, z0, z1); the doors cover z0..door_z1 (the wheel well)
NOSE_BAY = (0.0, 0.17, -3.52, -1.9, -2.2)
MAIN_BAY = (2.0, 0.18, -1.27, 0.40, 0.11)
# the cockpit opening under the canopy: an ellipse (centre z, half width, half length)
COCKPIT = {"z": -1.15, "a": 0.43, "b": 0.93}
SILL_Y = 2.2         # the canopy's foot (on the hump)
EYE = (0.0, 2.47, -1.2)
SEAT = (0.0, 1.72, -0.98)

# moving surfaces: name -> (x0, x1, t_hinge[, t_end], skin) on the starboard side (mirrored for port)
#   elevons: both skins aft of the hinge; flaps / airbrake / drag rudders: plates out of one skin
ELEVONS = {"Elevon_I": (4.15, 5.5, 0.74), "Elevon_O": (5.7, 7.75, 0.72)}
OUTER_SPLIT = 5.6    # the outer wing panels are their own nodes from |x| 5.6 (the wreck tears the starboard one off)
FLAP = (2.5, 4.0, 0.72, 0.97, "lower")
AIRBRAKE = (2.85, 3.85, 0.30, 0.50, "lower")
DRAG_RUDDER = (6.55, 7.55, 0.30, 0.48)        # an upper and a lower plate

# texture projection (the skin atlas): u from x, v from z; top skin in the atlas's upper half, the underside in the
# lower half (mirrored in u so the starboard wing stays on the same side when seen from below)
TEX_X0, TEX_X1 = -8.6, 8.6
TEX_Z0, TEX_Z1 = -3.9, 3.9


def tex_uv(x, z, upper):
    u = (x - TEX_X0) / (TEX_X1 - TEX_X0)
    v = (z - TEX_Z0) / (TEX_Z1 - TEX_Z0)
    v = min(max(v, 0.0), 1.0)
    return (u, v * 0.5 if upper else 0.5 + v * 0.5)


def _le_raw(ax):
    if ax < NOSE_ROUND:
        return NOSE_Z + ax * ax / (2.0 * NOSE_ROUND) * TAN_SWEEP
    return NOSE_Z + NOSE_ROUND * 0.5 * TAN_SWEEP + (ax - NOSE_ROUND) * TAN_SWEEP


def _te_raw(ax):
    if ax < 1.0:
        return 3.3 - 0.35 * ax
    if ax < CENTRE_HALF:
        return 2.95 - (ax - 1.0) * 0.45
    return 2.41 + (ax - CENTRE_HALF) * 0.16


def _tip_shrink(ax):
    """The chord's lost share near the tip (0 inboard of the rounding, up to 0.72 at the tip)."""
    s = HALF_SPAN - TIP_ROUND
    if ax <= s:
        return 0.0
    u = min(1.0, (ax - s) / TIP_ROUND)
    return (1.0 - math.sqrt(max(0.0, 1.0 - u * u))) * 0.72


def le_z(x):
    ax = abs(x)
    le, te = _le_raw(ax), _te_raw(ax)
    return le + (te - le) * _tip_shrink(ax) * 0.75


def te_z(x):
    ax = abs(x)
    le, te = _le_raw(ax), _te_raw(ax)
    return te - (te - le) * _tip_shrink(ax) * 0.25


def chord(x):
    return te_z(x) - le_z(x)


def mid_y(x):
    """The chord plane's height (dihedral: the tips 0.35 m higher than the root)."""
    return 1.42 + (abs(x) / HALF_SPAN) ** 1.3 * 0.35


def ratio(x):
    ax = abs(x)
    if ax < CENTRE_HALF:
        return 0.185 - 0.01 * ax / CENTRE_HALF
    return 0.175 - (ax - CENTRE_HALF) / (HALF_SPAN - CENTRE_HALF) * 0.075


def thick(x):
    return ratio(x) * chord(x)


def foil(t):
    """A symmetric 4-digit section's half-thickness at chord fraction t, normalised to 1.0 at its thickest."""
    t = max(0.0, min(1.0, t))
    return 10.0 * (0.2969 * math.sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t ** 3 - 0.1036 * t ** 4)


def hump(x, z):
    """The cockpit hump on the top skin: up to 0.16 m over the cockpit, faired fore and aft."""
    ax = abs(x)
    wx = math.exp(-(ax / 0.5) ** 4)
    z0, z1 = -2.85, 1.0
    if z <= z0 or z >= z1:
        return 0.0
    u = (z - z0) / (z1 - z0)
    wz = math.sin(math.pi * u) ** 1.5
    return 0.16 * wx * wz


def surface(x, t, upper):
    """A point on the wing at station x, chord fraction t, on the upper or lower skin."""
    z = le_z(x) + t * chord(x)
    h = foil(t) * thick(x) * 0.5
    if upper:
        y = mid_y(x) + h * 1.05 + hump(x, z)
    else:
        y = mid_y(x) - h * 0.8
    return (x, y, z)


def t_at(x, z):
    return (z - le_z(x)) / max(0.05, chord(x))


def upper_y(x, z):
    return surface(x, t_at(x, z), True)[1]


def lower_y(x, z):
    return surface(x, t_at(x, z), False)[1]


def hinge_z(x, t):
    return le_z(x) + t * chord(x)


def all_cut_outlines():
    """Every line the texture should draw a panel seam along: [(upper?, [(x, z), ...]), ...] (both sides)."""
    out = []
    for s in (-1.0, 1.0):
        for nm, (x0, x1, th) in ELEVONS.items():
            pts = [(s * x0, hinge_z(x0, th)), (s * x1, hinge_z(x1, th)), (s * x1, te_z(x1)), (s * x0, te_z(x0))]
            out.append((True, pts))
            out.append((False, pts))
        for (x0, x1, t0, t1, skin) in (FLAP, AIRBRAKE):
            pts = [(s * x0, hinge_z(x0, t0)), (s * x1, hinge_z(x1, t0)), (s * x1, hinge_z(x1, t1)), (s * x0, hinge_z(x0, t1))]
            out.append((skin == "upper", pts))
        x0, x1, t0, t1 = DRAG_RUDDER
        pts = [(s * x0, hinge_z(x0, t0)), (s * x1, hinge_z(x1, t0)), (s * x1, hinge_z(x1, t1)), (s * x0, hinge_z(x0, t1))]
        out.append((True, pts))
        out.append((False, pts))
        bx, bw, bz0, bz1, _dz = MAIN_BAY
        out.append((False, [(s * bx - bw, bz0), (s * bx + bw, bz0), (s * bx + bw, bz1), (s * bx - bw, bz1)]))
    bx, bw, bz0, bz1, _dz = NOSE_BAY
    out.append((False, [(bx - bw, bz0), (bx + bw, bz0), (bx + bw, bz1), (bx - bw, bz1)]))
    return out
