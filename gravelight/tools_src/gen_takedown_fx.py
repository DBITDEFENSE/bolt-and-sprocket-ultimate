"""Writes data/gravelight/takedown_fx.json (T-362). Run from the repo root."""
import json
import sys

OUT = "data/gravelight/takedown_fx.json"
# body.take: the zombie's reaction clip as the move begins. Every move takes the plain "stagger" react clip: the mocap
# clips (mco_chase_knockback, mco_on_fire) fling both arms straight out on these rigs and read as a T pose (lead's review).

# rig-space keys: [k, x, y, z, rx, ry, rz (degrees), anchor 0..1]
# rest poses (where the hands start and end)
K_REST = [0.21, -0.25, -0.4, 10, 14, -8]        # the knife held low on the right, tip forward
L_REST = [-0.24, -0.34, -0.36, 10, -20, -80]      # the off-hand by the gun
F_REST = [0.21, -0.27, -0.38, 0, 10, -60]         # the right fist low


def key(k, p, a=0.0):
    return [k] + list(p) + [a]


def kn(k, x, y, z, rx, ry, rz, a=0.0):
    return [k, x, y, z, rx, ry, rz, a]


MOVES = {
    # ------------------------------------------------------------------ knife
    "knife_front": {
        "item": "knife", "contact": "Chest", "contact_off": [0.13, 0.08, 0.0],
        "rh": [key(0.0, K_REST), kn(0.32, 0.27, -0.34, -0.16, 22, 22, -14), kn(0.55, 0.06, -0.2, -0.46, 8, 4, -78, 1.0),
               kn(0.7, 0.05, -0.19, -0.43, 4, 12, -104, 1.0), kn(0.86, 0.2, -0.27, -0.3, 14, 10, -40, 0.15), key(1.0, K_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, -0.04, -0.2], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.24, -0.16, -0.2, -0.42, 10, -20, -80, 1.0), kn(0.74, -0.16, -0.2, -0.42, 10, -20, -80, 1.0), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.55,
                 "lean": [[0.0, 0, 0], [0.5, -6, 0], [0.56, -20, 5]], "drive": 0.5,
                 "launch": [0.6, 0.2, 0.0], "spin": [-2.5, 0.0, 0.0]},
        "fx": {"sound": "takedown_knife", "whoosh": "knife_swing", "gore": "stab", "rumble": [0.25, 0.55, 0.16], "shake": [1.6, 0.0, 0.15, 0.0]},
    },
    "knife_back": {
        "item": "knife", "contact": "Neck", "contact_off": [0.05, 0.0, -0.08],
        "rh": [key(0.0, K_REST), kn(0.3, 0.3, -0.24, -0.2, 30, 40, 10), kn(0.55, 0.04, -0.06, -0.42, 20, 70, 20, 1.0),
               kn(0.72, -0.02, -0.07, -0.42, 18, 80, 24, 1.0), kn(0.88, 0.18, -0.2, -0.3, 20, 40, 0, 0.1), key(1.0, K_REST)],
        "lh_bone": "Head", "lh_off": [0.12, 0.0, 0.05], "lh_pose": "hold_body",
        "lh": [key(0.0, L_REST), kn(0.22, -0.1, -0.06, -0.44, 60, 0, -90, 1.0), kn(0.8, -0.1, -0.08, -0.4, 60, 0, -90, 1.0), key(1.0, L_REST)],
        "body": {"face": "away", "take": "stagger", "take_scale": 0.35,
                 "lean": [[0.0, 0, 0], [0.3, 14, 0], [0.56, 22, -4]], "drive": 0.5,
                 "launch": [0.2, -0.4, 0.0], "spin": [1.5, 0.0, 0.0]},
        "fx": {"sound": "takedown_knife", "whoosh": "takedown_cloth", "gore": "slash", "rumble": [0.3, 0.4, 0.2], "shake": [0.8, 1.2, 0.1, 0.0]},
    },
    "knife_low": {
        "item": "knife", "contact": "Chest", "contact_off": [0.0, 0.12, 0.0],
        "rh": [key(0.0, K_REST), kn(0.3, 0.2, -0.12, -0.24, -40, 10, -20), kn(0.55, 0.06, -0.3, -0.46, -70, 4, -30, 1.0),
               kn(0.74, 0.05, -0.3, -0.45, -72, 4, -40, 1.0), kn(0.9, 0.2, -0.24, -0.3, -20, 10, -20, 0.1), key(1.0, K_REST)],
        "lh_bone": "", "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.3, -0.16, -0.36, -0.36, 70, -10, -90), kn(0.8, -0.16, -0.38, -0.38, 70, -10, -90), key(1.0, L_REST)],
        "body": {"face": "keep", "take": "", "take_scale": 1.0, "lean": [], "drive": 0.3,
                 "launch": [0.0, -0.5, 0.0], "spin": [0.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_knife", "whoosh": "knife_swing", "gore": "stab", "rumble": [0.2, 0.5, 0.15], "shake": [2.4, 0.0, 0.1, 0.0]},
    },
    "knife_double": {
        "item": "knife", "contact": "Chest", "contact_off": [0.14, 0.12, 0.0],
        "rh": [key(0.0, K_REST), kn(0.18, 0.28, -0.3, -0.16, 22, 22, -14), kn(0.3, 0.06, -0.24, -0.46, 8, 4, -78, 1.0),
               kn(0.4, 0.22, -0.2, -0.24, 40, 30, 10, 0.2), kn(0.55, 0.0, -0.08, -0.46, 40, 10, -10, 1.0),
               kn(0.72, -0.02, -0.08, -0.44, 38, 16, -20, 1.0), kn(0.88, 0.2, -0.24, -0.3, 14, 10, -10, 0.1), key(1.0, K_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, -0.04, -0.2], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.16, -0.16, -0.18, -0.42, 10, -20, -80, 1.0), kn(0.76, -0.16, -0.18, -0.42, 10, -20, -80, 1.0), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5,
                 "lean": [[0.0, 0, 0], [0.3, -10, 0], [0.42, -4, 0], [0.56, -22, -6]], "drive": 0.5,
                 "launch": [0.8, 0.0, 0.0], "spin": [-2.0, 0.0, 1.0]},
        "fx": {"sound": "takedown_knife", "whoosh": "knife_swing", "gore": "stab", "rumble": [0.3, 0.7, 0.2], "shake": [2.0, 0.0, 0.2, 0.0],
               "hits": [0.3]},
    },
    # ------------------------------------------------------------------ guns (rh = the viewmodel's offset, the muzzle anchors)
    "gun_pistol": {   # (the hold keys put the arm out: the pistol at the head, not in the face)
        "item": "gun", "contact": "Head", "contact_off": [0.1, 0.02, 0.0],
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, -0.02, 0.02, -0.16, 2, 0, 0, 0.4), kn(0.52, -0.03, 0.02, -0.28, -2, 0, 0, 1.0),
               kn(0.56, -0.05, 0.02, -0.28, -2, 0, 0, 1.0), kn(0.64, -0.04, 0.05, -0.12, 14, 0, 4, 0.3), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh_bone": "Chest", "lh_off": [0.12, 0.1, 0.0], "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.25, -0.12, -0.16, -0.46, 80, -10, -90, 1.0), kn(0.55, -0.12, -0.16, -0.46, 80, -10, -90, 1.0), key(0.85, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5, "lean": [[0.0, 0, 0], [0.3, 8, 0]], "drive": 0.4,
                 "launch": [2.4, 0.6, 0.0], "spin": [4.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_gun", "fire": True, "gore": "shot_head", "rumble": [0.5, 0.8, 0.14], "shake": [3.0, 0.5, 0.3, 1.5]},
    },
    "gun_smg": {
        "item": "gun", "contact": "Chest", "contact_off": [0.12, 0.12, 0.0],
        # held on the right, no roll (the folded stock stays under the gun), raised a little so the jab is near level
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, -0.02, 0.02, -0.18, 0, 0, 0, 1.0), kn(0.5, -0.02, 0.02, -0.2, 0, 0, 0, 1.0),
               kn(0.6, -0.01, 0.04, -0.15, 4, 0, 0, 0.8), kn(0.68, -0.02, 0.03, -0.17, 1, 0, 0, 0.8), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.7, "lean": [[0.0, 0, 0], [0.4, 6, 0]], "drive": 0.4,
                 "launch": [3.0, 0.4, 0.0], "spin": [3.0, 0.0, 0.6]},
        "fx": {"sound": "takedown_gun", "fire": True, "burst": 3, "gore": "shot", "rumble": [0.5, 0.7, 0.3], "shake": [2.0, 0.6, 0.35, 1.0]},
    },
    "gun_rifle": {
        "item": "gun", "contact": "Chest", "contact_off": [0.12, 0.08, 0.0],
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, 0.0, -0.04, -0.16, -8, 0, 0, 0.8), kn(0.52, 0.0, -0.04, -0.2, -8, 0, 0, 1.0),
               kn(0.56, 0.0, -0.04, -0.2, -8, 0, 0, 1.0), kn(0.66, 0.0, 0.02, -0.06, 10, 0, 2, 0.2), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.6, "lean": [[0.0, 0, 0], [0.4, 8, 0]], "drive": 0.4,
                 "launch": [3.2, 0.8, 0.0], "spin": [3.5, 0.0, 0.0]},
        "fx": {"sound": "takedown_gun", "fire": True, "gore": "shot", "rumble": [0.6, 0.9, 0.18], "shake": [3.4, 0.4, 0.3, 1.5]},
    },
    "gun_shotgun": {
        "item": "gun", "contact": "Chest", "contact_off": [0.12, 0.1, 0.0],
        # held low on the right, pushed up into the chest: the stock stays under the bottom edge (higher, the aim turn
        # swings the wooden stock across the view)
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.32, 0.02, -0.1, -0.2, -4, 0, 0, 0.8), kn(0.52, 0.02, -0.1, -0.24, -4, 0, 0, 1.0),
               kn(0.56, 0.02, -0.1, -0.24, -4, 0, 0, 1.0), kn(0.68, 0.02, -0.02, -0.04, 12, 0, 0, 0.1), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5, "lean": [[0.0, 0, 0], [0.4, 6, 0]], "drive": 0.4,
                 "launch": [6.0, 1.6, 0.0], "spin": [5.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_gun", "fire": True, "gore": "blast", "rumble": [0.9, 1.0, 0.3], "shake": [5.0, 0.8, 0.5, 3.0]},
    },
    "gun_butt": {
        "item": "gun", "contact": "Head", "contact_off": [0.1, 0.0, 0.0], "tip_part": "stock",
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, 0.06, -0.06, 0.06, 20, -50, -40), kn(0.5, -0.02, 0.06, -0.14, -10, -80, -70, 0.6),
               kn(0.56, -0.04, 0.06, -0.16, -12, -84, -72, 0.6), kn(0.74, 0.02, -0.02, -0.04, 10, -40, -30), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5, "lean": [[0.0, 0, 0]], "drive": 0.4,
                 "launch": [1.6, 0.0, -1.4], "spin": [0.0, 3.0, 4.0]},
        "fx": {"sound": "takedown_hands", "whoosh": "shove_swing", "gore": "blunt", "rumble": [0.6, 0.8, 0.16], "shake": [1.5, 2.0, 0.25, 0.0]},
    },
    "gun_bayonet": {
        "item": "gun", "contact": "Chest", "contact_off": [0.12, 0.0, 0.0],
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, 0.0, -0.02, 0.08, 0, 0, 0), kn(0.55, 0.0, -0.04, -0.22, -6, 0, 0, 1.0), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5, "lean": [], "drive": 0.4, "launch": [1.0, 0.0, 0.0], "spin": [-2.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_knife", "gore": "stab", "rumble": [0.3, 0.6, 0.15], "shake": [1.5, 0.0, 0.1, 0.0]},
        "_doc": "off until a bayonet model exists (melee.json upgrade.bayonet.enabled): a plain thrust that never errors",
    },
    # ------------------------------------------------------------------ bare hands (the gun put away: fists)
    "hands_neck": {
        "item": "open", "contact": "Head", "contact_off": [0.08, 0.0, 0.06], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.28, 0.14, -0.08, -0.42, 30, 20, -100, 1.0), kn(0.5, 0.12, -0.06, -0.42, 30, 20, -100, 1.0),
               kn(0.56, 0.02, -0.02, -0.42, 10, 60, -150, 1.0), kn(0.8, 0.06, -0.1, -0.38, 10, 50, -130, 0.4), key(1.0, F_REST)],
        "lh_bone": "Head", "lh_off": [0.08, -0.04, -0.08], "lh_pose": "hold_body",
        "lh": [key(0.0, L_REST), kn(0.26, -0.12, -0.12, -0.42, 60, 0, -90, 1.0), kn(0.5, -0.12, -0.12, -0.42, 60, 0, -90, 1.0),
               kn(0.56, -0.06, -0.18, -0.42, 70, 30, -60, 1.0), kn(0.8, -0.12, -0.2, -0.4, 60, 0, -90, 0.5), key(1.0, L_REST)],
        "body": {"face": "away", "take": "stagger", "take_scale": 0.35, "lean": [[0.0, 0, 0], [0.3, 8, 0], [0.56, 6, 14]], "drive": 0.5,
                 "launch": [0.0, -0.6, 0.6], "spin": [0.0, 0.0, -2.5]},
        "fx": {"sound": "takedown_neck", "whoosh": "takedown_cloth", "gore": "none", "rumble": [0.5, 0.3, 0.12], "shake": [0.5, 2.5, 0.1, 0.0]},
    },
    "hands_hip_throw": {
        "item": "open", "contact": "Chest", "contact_off": [0.12, 0.12, -0.12], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.25, 0.12, -0.16, -0.42, 20, 10, -90, 1.0), kn(0.5, 0.12, -0.16, -0.42, 20, 10, -90, 1.0),
               kn(0.64, 0.0, -0.14, -0.5, -10, -20, -60, 0.4), kn(0.82, 0.08, -0.22, -0.44, -6, -10, -60), key(1.0, F_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, -0.04, -0.2], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.22, -0.16, -0.2, -0.42, 10, -20, -80, 1.0), kn(0.5, -0.16, -0.2, -0.42, 10, -20, -80, 1.0),
               kn(0.62, -0.28, -0.12, -0.3, 10, -40, -60, 0.3), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.4, "lean": [[0.0, 0, 0], [0.45, -10, 0], [0.56, -14, -10]], "drive": 0.4,
                 "launch": [1.8, 2.6, -2.2], "spin": [-2.0, 0.0, 4.0]},
        "fx": {"sound": "takedown_world", "whoosh": "shield_throw", "gore": "none", "rumble": [0.7, 0.9, 0.25], "shake": [2.0, 0.0, 0.3, 0.0]},
    },
    "hands_knee_elbow": {
        "item": "fist", "contact": "Head", "contact_off": [0.1, -0.02, 0.0], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.22, 0.26, -0.16, -0.18, 0, 60, -90), kn(0.34, 0.1, -0.12, -0.4, 0, 90, -90, 0.8),
               kn(0.48, 0.24, -0.14, -0.18, 0, 70, -90), kn(0.56, 0.02, -0.06, -0.42, 0, 100, -90, 1.0),
               kn(0.72, -0.08, -0.08, -0.36, 0, 110, -90, 0.3), key(1.0, F_REST)],
        "lh_bone": "Neck", "lh_off": [0.1, 0.0, 0.0], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.15, -0.14, -0.16, -0.42, 10, -20, -80, 1.0), kn(0.5, -0.14, -0.2, -0.42, 10, -20, -80, 1.0), key(0.85, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.5,
                 "lean": [[0.0, 0, 0], [0.25, -12, 0], [0.34, -24, 0], [0.48, -16, 0], [0.56, 4, 12]], "drive": 0.5,
                 "launch": [1.4, 0.4, -1.0], "spin": [2.0, 1.0, 4.0]},
        "fx": {"sound": "takedown_hands", "whoosh": "shove_swing", "gore": "blunt", "rumble": [0.6, 0.6, 0.12], "shake": [1.0, 2.0, 0.2, 0.0],
               "hits": [0.34]},
    },
    # ------------------------------------------------------------------ the world
    "world_wall": {
        "item": "open", "contact": "Head", "contact_off": [0.08, 0.0, 0.0], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.25, 0.12, -0.08, -0.42, 60, 0, -90, 1.0), kn(0.45, 0.12, -0.08, -0.42, 60, 0, -90, 1.0),
               kn(0.56, 0.2, -0.08, -0.46, 60, 30, -90, 0.6), kn(0.8, 0.22, -0.16, -0.36, 30, 20, -80), key(1.0, F_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, 0.08, 0.0], "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.25, -0.12, -0.2, -0.44, 80, -10, -90, 1.0), kn(0.56, -0.08, -0.2, -0.48, 80, -10, -90, 1.0), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.4, "lean": [[0.0, 0, 0]], "drive": 0.4, "to_spot": 0.45,
                 "launch": [0.0, 0.0, 0.0], "spin": [0.0, 0.0, 0.0], "spot_launch": 3.0},
        "fx": {"sound": "takedown_world", "whoosh": "takedown_cloth", "gore": "blunt_wall", "rumble": [0.8, 1.0, 0.25], "shake": [2.0, 1.0, 0.4, 0.0]},
    },
    "world_ledge": {
        "item": "open", "contact": "Chest", "contact_off": [0.12, 0.1, 0.0], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.28, 0.1, -0.16, -0.44, 80, 10, -90, 1.0), kn(0.5, 0.1, -0.16, -0.44, 80, 10, -90, 1.0),
               kn(0.62, 0.12, -0.12, -0.56, 80, 10, -90, 0.3), kn(0.85, 0.2, -0.2, -0.4, 40, 10, -80), key(1.0, F_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, 0.1, 0.14], "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.28, -0.12, -0.16, -0.44, 80, -10, -90, 1.0), kn(0.5, -0.12, -0.16, -0.44, 80, -10, -90, 1.0),
               kn(0.62, -0.12, -0.12, -0.56, 80, -10, -90, 0.3), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.6, "lean": [[0.0, 0, 0], [0.5, 10, 0]], "drive": 0.3,
                 "launch": [2.0, 1.0, 0.0], "spin": [4.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_world", "whoosh": "shove_swing", "gore": "none", "rumble": [0.6, 0.6, 0.2], "shake": [1.0, 0.0, 0.2, 0.0]},
    },
    "world_table": {
        "item": "open", "contact": "Head", "contact_off": [0.06, 0.0, 0.06], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.25, 0.1, -0.1, -0.44, 60, 0, -90, 1.0), kn(0.45, 0.1, -0.1, -0.44, 60, 0, -90, 1.0),
               kn(0.56, 0.12, -0.34, -0.48, 80, 0, -90, 0.6), kn(0.8, 0.2, -0.3, -0.36, 40, 10, -80), key(1.0, F_REST)],
        "lh_bone": "Neck", "lh_off": [0.06, 0.0, -0.1], "lh_pose": "hold_body",
        "lh": [key(0.0, L_REST), kn(0.25, -0.1, -0.12, -0.44, 60, 0, -90, 1.0), kn(0.56, -0.1, -0.34, -0.48, 60, 0, -90, 1.0), key(1.0, L_REST)],
        "body": {"face": "keep", "take": "stagger", "take_scale": 0.4, "lean": [[0.0, 0, 0], [0.45, -10, 0], [0.56, -20, 0]], "drive": 0.4, "to_spot": 0.35,
                 "launch": [0.0, 0.6, 0.0], "spin": [0.0, 0.0, 0.0], "spot_launch": 2.4},   # (onto the table, wherever it stands)
        "fx": {"sound": "takedown_world", "whoosh": "takedown_cloth", "gore": "blunt", "rumble": [0.8, 1.0, 0.25], "shake": [2.6, 0.0, 0.4, 0.0]},
    },
    "world_hazard": {
        "item": "open", "contact": "Chest", "contact_off": [0.12, 0.1, 0.0], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.28, 0.1, -0.16, -0.44, 80, 10, -90, 1.0), kn(0.5, 0.1, -0.16, -0.44, 80, 10, -90, 1.0),
               kn(0.62, 0.12, -0.12, -0.56, 80, 10, -90, 0.3), kn(0.85, 0.2, -0.2, -0.4, 40, 10, -80), key(1.0, F_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, 0.1, 0.14], "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.28, -0.12, -0.16, -0.44, 80, -10, -90, 1.0), kn(0.5, -0.12, -0.16, -0.44, 80, -10, -90, 1.0),
               kn(0.62, -0.12, -0.12, -0.56, 80, -10, -90, 0.3), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.6, "lean": [[0.0, 0, 0], [0.5, 10, 0]], "drive": 0.3,
                 "launch": [2.0, 0.8, 0.0], "spin": [3.0, 0.0, 0.0], "ignite": True},
        "fx": {"sound": "takedown_world", "whoosh": "shove_swing", "gore": "none", "rumble": [0.6, 0.6, 0.2], "shake": [1.0, 0.0, 0.2, 0.0]},
    },
    "world_window": {
        "item": "open", "contact": "Chest", "contact_off": [0.12, 0.1, 0.0], "tip": [0.0, 0.0, -0.06],
        "rh": [key(0.0, F_REST), kn(0.28, 0.1, -0.16, -0.44, 80, 10, -90, 1.0), kn(0.5, 0.1, -0.16, -0.44, 80, 10, -90, 1.0),
               kn(0.62, 0.12, -0.12, -0.58, 80, 10, -90, 0.3), kn(0.85, 0.2, -0.2, -0.4, 40, 10, -80), key(1.0, F_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, 0.1, 0.14], "lh_pose": "push",
        "lh": [key(0.0, L_REST), kn(0.28, -0.12, -0.16, -0.44, 80, -10, -90, 1.0), kn(0.5, -0.12, -0.16, -0.44, 80, -10, -90, 1.0),
               kn(0.62, -0.12, -0.12, -0.58, 80, -10, -90, 0.3), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.6, "lean": [[0.0, 0, 0], [0.5, 10, 0]], "drive": 0.3,
                 "launch": [3.0, 1.2, 0.0], "spin": [4.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_world", "whoosh": "shove_swing", "gore": "none", "rumble": [0.7, 0.8, 0.2], "shake": [1.4, 0.0, 0.3, 0.0], "splinters": True},
    },
    # ------------------------------------------------------------------ the shield, the flavour, the special, the boss
    "shield_finish": {
        "item": "knife", "contact": "Neck", "contact_off": [0.06, 0.0, -0.06],
        "rh": [key(0.0, K_REST), kn(0.3, 0.3, -0.22, -0.2, 30, 40, 10), kn(0.5, 0.04, -0.08, -0.42, 20, 70, 20, 1.0),
               kn(0.62, 0.0, -0.08, -0.42, 18, 80, 24, 1.0), kn(0.85, 0.2, -0.22, -0.3, 20, 30, 0, 0.1), key(1.0, K_REST)],
        "lh_bone": "Chest", "lh_off": [-0.12, 0.1, 0.0], "lh_pose": "hold_body",
        "lh": [kn(0.0, -0.14, -0.13, -0.36, 60, 0, -90, 1.0), kn(0.56, -0.14, -0.13, -0.36, 60, 0, -90, 1.0),
               kn(0.68, -0.06, -0.06, -0.6, 80, 0, -90, 0.2), key(1.0, L_REST)],
        "body": {"face": "away", "take": "stagger", "take_scale": 0.3, "lean": [[0.0, 0, 0], [0.5, 10, 0]], "drive": 0.4,
                 "launch": [0.0, 0.0, 0.0], "spin": [3.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_shield", "whoosh": "takedown_cloth", "gore": "slash", "rumble": [0.6, 0.8, 0.22], "shake": [1.2, 1.0, 0.25, 0.0]},
    },
    "flavour_wonder": {
        "item": "gun", "contact": "Chest", "contact_off": [0.12, 0.1, 0.0],
        "rh": [kn(0.0, 0, 0, 0, 0, 0, 0), kn(0.3, 0.0, 0.04, 0.08, 8, 0, 0), kn(0.52, 0.0, -0.04, -0.18, -8, 0, 0, 1.0),
               kn(0.56, 0.0, -0.04, -0.18, -8, 0, 0, 1.0), kn(0.7, 0.0, 0.04, -0.02, 14, 0, 6, 0.2), kn(1.0, 0, 0, 0, 0, 0, 0)],
        "lh": [],
        "body": {"face": "toward", "take": "stagger", "take_scale": 1.0, "lean": [[0.0, 0, 0], [0.5, -6, 0]], "drive": 0.4,
                 "launch": [2.0, 2.4, 0.0], "spin": [3.0, 2.0, 0.0]},
        "fx": {"sound": "takedown_special", "fire": True, "gore": "shot", "rumble": [0.8, 0.8, 0.35], "shake": [3.0, 1.0, 0.5, 2.0], "glow": True},
    },
    "special_glasshide": {
        "item": "knife", "contact": "Chest", "contact_off": [0.14, 0.14, 0.0],
        "rh": [key(0.0, K_REST), kn(0.2, 0.2, -0.04, -0.22, -60, 10, -10), kn(0.32, 0.06, -0.16, -0.44, -80, 0, -20, 1.0),
               kn(0.42, 0.2, -0.02, -0.22, -60, 10, -10, 0.2), kn(0.55, 0.04, -0.14, -0.44, 6, 4, -80, 1.0),
               kn(0.72, 0.04, -0.13, -0.42, 2, 10, -104, 1.0), kn(0.88, 0.2, -0.24, -0.3, 14, 10, -30, 0.1), key(1.0, K_REST)],
        "lh_bone": "Chest", "lh_off": [0.12, -0.04, -0.2], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.18, -0.16, -0.2, -0.42, 10, -20, -80, 1.0), kn(0.78, -0.16, -0.2, -0.42, 10, -20, -80, 1.0), key(1.0, L_REST)],
        "body": {"face": "toward", "take": "stagger", "take_scale": 0.3, "lean": [[0.0, 0, 0], [0.32, -8, 0], [0.42, -2, 0], [0.56, -20, 4]], "drive": 0.5,
                 "launch": [0.8, 0.0, 0.0], "spin": [-2.0, 0.0, 0.0]},
        "fx": {"sound": "takedown_special", "whoosh": "knife_swing", "gore": "glass", "rumble": [0.6, 0.6, 0.3], "shake": [2.0, 0.0, 0.3, 0.0],
               "hits": [0.32]},
    },
    "boss_takedown": {
        "item": "knife", "contact": "Chest", "contact_off": [0.3, 0.2, 0.0],
        "rh": [key(0.0, K_REST), kn(0.3, 0.3, -0.04, -0.14, -60, 20, -10), kn(0.55, 0.04, -0.12, -0.5, -84, 0, -20, 1.0),
               kn(0.7, 0.03, -0.14, -0.48, -86, 0, -24, 1.0), kn(0.88, 0.22, -0.22, -0.3, -10, 10, -10, 0.1), key(1.0, K_REST)],
        "lh_bone": "Chest", "lh_off": [0.3, 0.3, 0.2], "lh_pose": "take",
        "lh": [key(0.0, L_REST), kn(0.25, -0.14, -0.1, -0.46, 10, -20, -80, 1.0), kn(0.75, -0.14, -0.1, -0.46, 10, -20, -80, 1.0), key(1.0, L_REST)],
        "body": {"face": "keep", "take": "", "take_scale": 1.0, "lean": [], "drive": 0.0, "launch": [0.0, 0.0, 0.0], "spin": [0.0, 0.0, 0.0], "boss": True},
        "fx": {"sound": "takedown_boss", "whoosh": "shove_swing", "gore": "stab", "rumble": [1.0, 1.0, 0.4], "shake": [4.0, 1.0, 0.6, 2.0]},
    },
}

# the off-hand's working keys sit deeper and lower than first written (the captures: a hand at 0.42 m filled the
# screen): every lh key that is not the rest pose is pushed to LH_DEPTH and LH_DROP lower
LH_DEPTH = -0.54
LH_DROP = 0.05
for _row in MOVES.values():
    for _key in _row.get("lh", []):
        if _key[1:7] != L_REST:
            _key[3] = min(_key[3], LH_DEPTH)
            _key[2] -= LH_DROP

# the cinematic shots (T-361's camera decides when; these say where it stands per move): metres behind / beside / up of
# the mover, the height it looks at on the body, how far it swings round over the move (degrees), its fov
SHOTS = {
    "default": {"distance_m": 2.6, "side_m": 1.4, "height_m": 1.7, "look_h_m": 1.1, "orbit_deg": 10.0, "fov": 62.0},
    "world_wall": {"distance_m": 2.2, "side_m": -1.6, "height_m": 1.5, "look_h_m": 1.2, "orbit_deg": -14.0, "fov": 58.0},
    "world_ledge": {"distance_m": 2.8, "side_m": 1.8, "height_m": 2.2, "look_h_m": 0.6, "orbit_deg": 18.0, "fov": 64.0},
    "world_table": {"distance_m": 2.0, "side_m": 1.7, "height_m": 1.9, "look_h_m": 0.8, "orbit_deg": 8.0, "fov": 58.0},
    "world_hazard": {"distance_m": 2.8, "side_m": -1.6, "height_m": 1.8, "look_h_m": 0.9, "orbit_deg": -16.0, "fov": 64.0},
    "world_window": {"distance_m": 2.6, "side_m": 1.5, "height_m": 1.6, "look_h_m": 1.1, "orbit_deg": 12.0, "fov": 62.0},
    "shield_finish": {"distance_m": 2.0, "side_m": 1.2, "height_m": 1.6, "look_h_m": 1.3, "orbit_deg": 20.0, "fov": 56.0},
    "special_glasshide": {"distance_m": 2.2, "side_m": -1.3, "height_m": 1.5, "look_h_m": 1.2, "orbit_deg": -20.0, "fov": 56.0},
    "boss_takedown": {"distance_m": 4.2, "side_m": 2.2, "height_m": 2.4, "look_h_m": 1.8, "orbit_deg": 16.0, "fov": 66.0},
    "hands_hip_throw": {"distance_m": 2.6, "side_m": 1.8, "height_m": 1.4, "look_h_m": 0.9, "orbit_deg": 14.0, "fov": 62.0},
    "knife_double": {"distance_m": 2.4, "side_m": 1.5, "height_m": 1.8, "look_h_m": 1.4, "orbit_deg": 12.0, "fov": 60.0},
}

DOC = ("UPDATE 27 (T-362 owns this file): how takedowns look, sound and feel. The rules are takedowns.json (T-361); "
       "TakedownAnim reads this live. moves.<id>: the first-person hands and the body's reaction for one move. "
       "item: what the right hand does (knife: the melee model in the hand; gun: the held gun kept, its viewmodel moved; fist / open: the empty "
       "hand, the gun put away for the move). rh: keys [k, x, y, z, rx, ry, rz, anchor] in viewmodel (rig) space: k the move's clock 0..1, "
       "x right / y up / -z forward from the eye in metres, the item's turn in degrees (its -Z is where it points; a gun's keys are an offset "
       "laid over its pose, turned about the gun), anchor 0..1 how much this key is pulled onto the body: the item's tip (knife point, "
       "knuckles, muzzle) is moved along the eye's ray onto the contact point's screen spot at the key's own depth, so the hand lands on the "
       "body at every FOV. contact: the body's bone the blow lands on; contact_off: metres from that bone [toward the mover, up, to the "
       "mover's right]. tip: the item-frame point that meets the body (knife default [0,0,-0.2]; fists [0,0,-0.06]). lh: the off-hand's keys "
       "(the same shape; anchor pulls the hand onto lh_bone + lh_off, through WeaponHolder.set_offhand &\"takedown\" at offhand_priority); "
       "lh_pose: its hand shape (gunfeel.json offhand.poses). body: face (toward / away / keep: the body turns to it over face_k of the "
       "move), take (the reaction clip: a recorded mco_ take where loaded, else an anim.json react key) at take_scale, lean keys "
       "[k, back_deg, roll_deg] (the Pivot, presentation only), drive (0..1: how much of the gap between the contact and the hand's own "
       "ray the body itself closes, at most align.drive_max_m; the hand's anchor closes the rest), to_spot (metres the body is pushed toward "
       "its world spot by the impact), launch [forward, up, right] m/s and spin [x, y, z] rad/s in the mover's frame for the ragdoll at the "
       "kill. fx: sound (impact), whoosh (the start), fire (a gun move fires: the gun's own sound and flash; burst = shots), gore (gore.<kind>: "
       "blood by the Gore setting, never more than the game already shows), rumble [weak, strong, s], shake [pitch_deg, yaw_deg, shake, fov] "
       "(Player.kick_camera), hits (extra impact beats before the kill, k). shots: the cinematic camera per move (T-361 decides when it cuts). "
       "align.impact_hold: the right hand is held on the body round the impact whatever its keys say. "
       "highlight / prompt / meter: the open body's mark, the key prompt and the combo meter (TakedownHud). barks: the squad's lines on a chain. "
       "third_person: a remote mover's RemoteBody pose. slowmo: the last link's beat (never online).")

T = {
    "_doc": DOC,
    "enabled": True,
    "offhand_priority": 40,
    "offhand_blend_in_s": 0.06,
    "offhand_blend_out_s": 0.16,
    "knife_tip": [0.0, 0.0, -0.2],
    "stock_share": 0.6,
    "hand_tip": [0.0, 0.0, -0.06],
    "align": {
        "_doc": "the hand and the body meet: drive_max_m caps the body's own move (the Pivot), drive_up_share how much of it may be up or "
                "down (a body rising or sinking reads badly: the rest goes to the hand), face_k the share of the move the body turns in, "
                "reach_depth_min / max the depth band (rig metres) an anchored key may be pulled to (reach_depth_max_gun for a gun: a long gun's "
                "muzzle sits further out, and pulling it in to the knife's band brings the whole gun into the face), post_kill_drop_m how far "
                "below the kill point the hand may follow the falling body (further and it leaves the screen), gun_aim_share how far a gun "
                "turns to point its barrel at the contact (1: fully, by the anchor), at most gun_aim_max_deg (a barrel turned straight "
                "down at a body on the floor swings the stock up into the face)",
        "drive_max_m": 0.22,
        "drive_up_share": 0.4,
        "face_k": 0.3,
        "reach_depth_min": 0.3,
        "reach_depth_max": 0.66,
        "reach_depth_max_gun": 1.2,
        "post_kill_drop_m": 0.3,
        "gun_aim_share": 1.0,
        "gun_aim_max_deg": 30.0,
        "tolerance_px_at_720": 18.0,
        "impact_hold": [0.05, 0.03],
    },
    "moves": MOVES,
    "gore": {
        "_doc": "per gore kind: spray (GoreFx.spray with the weapon profile named, toward the body's far side), mist_k, chunks (GoreFx.chunks, "
                "Gore full only), spurt (the neck's artery, GoreFx.spurt), glass (the Glasshide's shards). Off: nothing; Low: the hit sound and "
                "a dust puff only (no blood, as ZombieGore.blood_allowed); Full: all of it. No new dismemberment",
        "stab": {"profile": "trench_knife", "chunks": 0},
        "slash": {"profile": "trench_knife", "chunks": 0, "spurt": True},
        "shot": {"profile": "", "chunks": 0, "through": True},
        "shot_head": {"profile": "", "chunks": 0, "through": True},
        "blast": {"profile": "", "chunks": 4, "through": True},
        "blunt": {"profile": "trench_knife", "chunks": 0, "small": True},
        "blunt_wall": {"profile": "trench_knife", "chunks": 0, "small": True, "wall_mark": True},
        "glass": {"profile": "", "chunks": 0, "glass": True},
        "none": {},
    },
    "sounds": {
        "_doc": "volumes per kind (dB) for the impact and the start's whoosh; the meter's rising note: meter_key at meter_db, its pitch "
                "1 + meter_step x (links - 2) up to meter_max_pitch; reward_key on x3 / x5 / x8",
        "impact_db": -2.0,
        "whoosh_db": -6.0,
        "fire_db": -2.0,
        "meter_key": "takedown_meter",
        "meter_db": -8.0,
        "meter_step": 0.06,
        "meter_max_pitch": 1.6,
        "reward_key": "takedown_reward",
        "reward_db": -6.0,
    },
    "slowmo": {"_doc": "the last link of a chain (min_links links or more, no other body in the chain radius): takedowns.json timing "
                       "last_link_slowmo for last_link_slowmo_s of real time (Totenglocke.hitstop: one machine only, never online, never stacked)",
               "min_links": 2},
    "highlight": {
        "_doc": "the mark on an open body (TakedownHud, with the takedown_prompt setting): the body the key would take gets corner brackets "
                "round its chest and head (shape + brightness: a light line on a dark outline, never hue alone); other open bodies in "
                "range get a small diamond. Only bodies the player can see (Takedowns' own line of sight: never through walls), at most "
                "max_marks, within range_m",
        "range_m": 6.0,
        "max_marks": 4,
        "probe_s": 0.1,
        "bracket_h_m": [0.9, 1.85],
        "bracket_w_m": 0.62,
        "bracket_len_frac": 0.28,
        "line_px": 2.0,
        "outline_px": 4.0,
        "color": "#fff4d6",
        "outline": "#000000c0",
        "diamond_px": 7.0,
        "diamond_h_m": 1.95,
        "pulse_hz": 1.6,
        "pulse_amp": 0.22,
    },
    "prompt": {
        "prompt_font_px": 15,
        "prompt_h_m": 2.05,
        "prompt_color": "#f0e6c8",
        "prompt_back": "#000000aa",
    },
    "meter": {
        "meter_y_frac": 0.62,
        "meter_font_px": 30,
        "meter_name_px": 15,
        "meter_hold_s": 1.4,
        "meter_fade_s": 0.4,
        "meter_color": "#f0e6c8",
        "meter_accent": "#e8a33c",
        "pop_scale": 1.35,
        "pop_s": 0.18,
        "reward_s": 1.4,
        "reward_px": 17,
        "reward_color": "#ffffff",
        "rewards": {"heal": "+25 Health", "instant_reload": "Reloaded", "shockwave": "Shockwave"},
        "bonus_fmt": "+%d",
    },
    "barks": {
        "_doc": "a short squad line now and then on a chain (GLVO.say_as, category TAKEDOWN_CHAIN; its chance and cooldown are "
                "vo/rules.json's): from min_links links, by the mover (a human or a bot)",
        "category": "TAKEDOWN_CHAIN",
        "min_links": 3,
    },
    "rumble_scale": 1.0,
    "third_person": {
        "_doc": "a remote mover's (or a bot's) RemoteBody: both hands reach the body's contact and grab points on the first-person "
                "anchor curves, the chest leans in by lean_deg, the gun goes on the back for knife / hands / world / shield moves",
        "lean_deg": 18.0,
        "rest_r": [0.2, 0.3, -0.3],
        "rest_l": [-0.2, 0.3, -0.3],
        "sling_kinds": ["knife", "hands", "world", "shield", "special", "boss"],
        "_doc_poses": "poses: the driven upper body per move id, else kind, else default (RemoteBody.takedown_pose): keys over the "
                      "move's clock k, eased between; twist / lean in degrees (chest yaw, + = to the left / forward), r / l the "
                      "hands' rest in chest space (sling kinds), reach how far they go on to the body's points (0..1), gun the "
                      "held gun's [pitch, yaw, push m] about its hold (gun kinds). The kinds differ: the knife thrusts, a gun "
                      "comes up to the body, the butt swings across, hands go both forward, a throw turns",
        "poses": {
            "default": [{"k": 0.0}],
            "knife": [{"k": 0.0, "r": [0.22, 0.12, -0.1], "l": [-0.2, 0.35, -0.3], "reach": 0.0},
                      {"k": 0.35, "r": [0.28, 0.3, 0.08], "l": [-0.15, 0.42, -0.5], "twist": -18.0, "reach": 0.0},
                      {"k": 0.55, "r": [0.05, 0.38, -0.62], "l": [-0.12, 0.42, -0.55], "twist": 22.0, "lean": 8.0, "reach": 1.0},
                      {"k": 0.75, "r": [0.1, 0.32, -0.5], "l": [-0.15, 0.4, -0.45], "twist": 10.0, "lean": 4.0, "reach": 1.0},
                      {"k": 1.0, "r": [0.22, 0.12, -0.1], "l": [-0.2, 0.3, -0.3], "reach": 0.0}],
            "hands": [{"k": 0.0, "reach": 0.0},
                      {"k": 0.4, "r": [0.2, 0.45, -0.45], "l": [-0.2, 0.45, -0.45], "lean": 6.0, "reach": 0.5},
                      {"k": 0.55, "r": [0.15, 0.42, -0.62], "l": [-0.15, 0.42, -0.62], "lean": 12.0, "reach": 1.0},
                      {"k": 0.8, "r": [0.18, 0.4, -0.5], "l": [-0.18, 0.4, -0.5], "lean": 6.0, "reach": 1.0},
                      {"k": 1.0, "reach": 0.0}],
            "world": [{"k": 0.0, "reach": 0.0},
                      {"k": 0.4, "r": [0.2, 0.45, -0.4], "l": [-0.2, 0.45, -0.4], "lean": 4.0, "reach": 0.5},
                      {"k": 0.6, "r": [0.15, 0.45, -0.65], "l": [-0.15, 0.45, -0.65], "lean": 16.0, "reach": 1.0},
                      {"k": 1.0, "reach": 0.0}],
            "hands_hip_throw": [{"k": 0.0, "reach": 0.0},
                                {"k": 0.35, "r": [0.2, 0.42, -0.45], "l": [-0.2, 0.42, -0.45], "twist": 25.0, "reach": 0.8},
                                {"k": 0.6, "r": [0.25, 0.3, -0.35], "l": [-0.1, 0.35, -0.5], "twist": -45.0, "lean": 10.0, "reach": 1.0},
                                {"k": 0.85, "twist": -20.0, "lean": 4.0, "reach": 0.3},
                                {"k": 1.0, "reach": 0.0}],
            "world_table": [{"k": 0.0, "reach": 0.0},
                            {"k": 0.35, "r": [0.2, 0.42, -0.45], "l": [-0.2, 0.42, -0.45], "twist": 20.0, "reach": 0.8},
                            {"k": 0.6, "r": [0.2, 0.3, -0.55], "l": [-0.2, 0.3, -0.55], "twist": -35.0, "lean": 14.0, "reach": 1.0},
                            {"k": 1.0, "reach": 0.0}],
            "gun": [{"k": 0.0}, {"k": 0.35, "gun": [-12.0, 0.0, 0.1]}, {"k": 0.55, "gun": [-25.0, 0.0, 0.25], "lean": 6.0},
                    {"k": 0.7, "gun": [-15.0, 0.0, 0.15]}, {"k": 1.0}],
            "gun_bayonet": [{"k": 0.0}, {"k": 0.35, "gun": [-10.0, 0.0, -0.05], "twist": -10.0},
                            {"k": 0.55, "gun": [-20.0, 0.0, 0.4], "twist": 10.0, "lean": 10.0}, {"k": 0.75, "gun": [-15.0, 0.0, 0.25]}, {"k": 1.0}],
            "gun_butt": [{"k": 0.0}, {"k": 0.3, "gun": [10.0, -40.0, 0.05], "twist": -30.0},
                         {"k": 0.55, "gun": [0.0, 60.0, 0.15], "twist": 30.0, "lean": 8.0},
                         {"k": 0.75, "gun": [0.0, 40.0, 0.1], "twist": 15.0}, {"k": 1.0}],
        },
    },
    "shots": SHOTS,
}

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    json.dump(T, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("wrote", OUT, len(MOVES), "moves")
