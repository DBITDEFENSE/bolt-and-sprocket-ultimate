class_name KnifeAnim
extends RefCounted
## T-412 (the owner: "this is a good chance to work on knifing animation"): the first-person knife's swings, from
## melee.json "viewmodel" (its _doc has the key format). Presentation only: WeaponHolder keeps the swing's clock, the
## strike's moment, the reach and the lunge exactly as they were; this only says where the knife is at a point of it.
##   slash     right hand draws back up to the left (anticipation), cuts left to right through the middle about the
##             strike's moment, follows through low right past the body, and recovers
##   backhand  the return: drawn up to the right, cut right to left, follow-through low left
##   stab      a swing that lunged: drawn back by the cheek, thrust straight out, held a beat, pulled back
## The light set is the trench knife's; the Bowie and the E-Tool swing the heavy one (a longer draw, more turn, a
## deeper follow-through and a bigger camera nudge when it lands).

enum { SLASH, BACKHAND, STAB }
const VARIANTS: PackedStringArray = ["slash", "backhand", "stab"]

## A/B: CZ_T412_OFF=1 swings the old single sweep (WeaponHolder's pre-T-412 pose).
static var enabled: bool = OS.get_environment("CZ_T412_OFF") == ""


static func cfg() -> Dictionary:
	return GLData.table("melee").get("viewmodel", {}) as Dictionary


## The set `weapon_id` swings ("light" / "heavy").
static func set_for(weapon_id: StringName) -> String:
	var c: Dictionary = cfg()
	return str((c.get("weapon_set", {}) as Dictionary).get(String(weapon_id), c.get("default_set", "light")))


static func keys(set_name: String, variant: int) -> Array:
	var sets: Dictionary = cfg().get("sets", {})
	var s: Dictionary = sets.get(set_name, sets.get("light", {}))
	return s.get(VARIANTS[clampi(variant, 0, 2)], []) as Array


## The next swing's variant: a lunge is a stab; otherwise slash and backhand alternate, back to a slash after
## alternate_reset_s without a swing.
static func next_variant(prev: int, idle_s: float, lunged: bool) -> int:
	if lunged:
		return STAB
	if idle_s > float(cfg().get("alternate_reset_s", 1.2)) or prev != SLASH:
		return SLASH
	return BACKHAND


static func _cr(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2: float = t * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t2 * t)


## The six channels [x, y, z, rx, ry, rz] at clock `k` (0..1) over `ks` ([k, x, y, z, rx, ry, rz] rows, k rising):
## a Catmull-Rom curve through the keys (the ends held), so the knife eases into and out of every key.
static func sample(ks: Array, k: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0, 0])
	if ks.is_empty():
		return out
	k = clampf(k, 0.0, 1.0)
	var n: int = ks.size()
	var i: int = 0
	while i < n - 2 and k > float((ks[i + 1] as Array)[0]):
		i += 1
	var a: Array = ks[i]
	var b: Array = ks[mini(i + 1, n - 1)]
	var a0: Array = ks[maxi(i - 1, 0)]
	var b1: Array = ks[mini(i + 2, n - 1)]
	var span: float = float(b[0]) - float(a[0])
	var t: float = clampf((k - float(a[0])) / span, 0.0, 1.0) if span > 0.0001 else 1.0
	for c: int in 6:
		out[c] = _cr(float(a0[c + 1]), float(a[c + 1]), float(b[c + 1]), float(b1[c + 1]), t)
	return out


## The knife's transform in the viewmodel rig at clock `k` of a `variant` swing of `weapon_id`.
static func pose(weapon_id: StringName, variant: int, k: float) -> Transform3D:
	var v: PackedFloat32Array = sample(keys(set_for(weapon_id), variant), k)
	var b: Basis = Basis.from_euler(Vector3(deg_to_rad(v[3]), deg_to_rad(v[4]), deg_to_rad(v[5])))
	return Transform3D(b, Vector3(v[0], v[1], v[2]))


## The pre-T-412 single sweep (the A/B and a set with no keys).
static func old_pose(k: float) -> Transform3D:
	var bump: float = sin(clampf((k - 0.2) / 0.6, 0.0, 1.0) * PI)
	var p: Vector3 = Vector3(lerpf(0.32, -0.12, k), lerpf(-0.12, -0.2, k), lerpf(-0.32, -0.45, bump))
	return Transform3D(Basis.from_euler(Vector3(lerpf(-0.1, -0.35, k), lerpf(1.0, -1.1, k), lerpf(0.3, -0.5, k))), p)


## The camera nudge when a swing of `weapon_id` lands: [pitch deg, yaw deg, recover rad/s, shake].
static func hit_kick(weapon_id: StringName) -> Array:
	var hk: Dictionary = cfg().get("hit_kick", {})
	return hk.get(set_for(weapon_id), [0.7, 1.1, 10.0, 0.05]) as Array
