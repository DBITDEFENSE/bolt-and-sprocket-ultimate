class_name KnifeGore
extends RefCounted
## T-412 (the owner, 2026-12-10: "more gore with knife take downs"): what a knife leaves on a body, by the Gore
## setting (ZombieGore.level), from vfx.json gore.knife (its _doc has the numbers):
##   off   nothing
##   low   mild: the body's flat wound decal (Zombie._wound lays it for any knife hit, as before) and nothing flying
##         (T-041: Low shows no thrown blood; Effects.blood and the takedowns keep to that too)
##   full  a slash wound opened where the blade crossed the body (Zombie.knife_wound: the T-407 crater stretched along
##         the cut), a short spray; on a kill an artery from the neck (GoreFx.spurt), drops falling off the wound, and
##         blood on the lens when it happened close; the takedown's pull-out a gush and more on the lens
## The blade's own blood is GunBlood's (melee / takedown hits; it wears and dries). Called by WeaponHolder._melee_strike
## and TakedownAnim's knife beats, on the machine that swung (presentation only: every peer's own player).

## What drew on the last call (tests): a set of the names below.
const WOUND: String = "wound"
const SPRAY: String = "spray"
const DROPS: String = "drops"
const DECAL: String = "decal"
const SPURT: String = "spurt"
const SCREEN: String = "screen"
const GUSH: String = "gush"
static var last: PackedStringArray = []


static func cfg() -> Dictionary:
	return (Effects.vfx.get("gore", {}) as Dictionary).get("knife", {}) as Dictionary


static func _set_k(weapon_id: StringName, key: String) -> float:
	var sets: Dictionary = cfg().get("sets", {})
	return float((sets.get(KnifeAnim.set_for(weapon_id), {}) as Dictionary).get(key, 1.0))


## A knife hit by `p` on `z` (killed: the blow that killed it). `fwd` the swinger's facing, `variant` the swing
## (KnifeAnim: slash / backhand / stab). Returns what it drew (also in `last`).
static func on_hit(z: Zombie, killed: bool, p: Node3D, fwd: Vector3, weapon_id: StringName, variant: int) -> PackedStringArray:
	last = PackedStringArray()
	var lvl: String = ZombieGore.level()
	if lvl == "off" or z == null or not is_instance_valid(z) or not z.is_inside_tree():
		return last
	var c: Dictionary = cfg()
	var flat: Vector3 = Vector3(fwd.x, 0.0, fwd.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else -z.global_basis.z
	var at: Vector3 = wound_point(z, flat)
	var fx: ImpactFx = Effects.impact_fx
	if lvl != "full":
		last.append(DECAL)   # (Zombie._wound's, laid by the hit itself)
		return last
	# Full: the cut opens where the blade crossed the body
	var right: Vector3 = Vector3.UP.cross(-flat).normalized()
	var along: Vector3 = right if variant == KnifeAnim.SLASH else (-right if variant == KnifeAnim.BACKHAND else Vector3.DOWN)
	var r: float = float(c.get("r_m", 0.05)) * _set_k(weapon_id, "r_mult")
	var stretch: float = float(c.get("stab_stretch", 1.5)) if variant == KnifeAnim.STAB else float(c.get("stretch", 2.8))
	# each kind of cut lands at its own height (a slash high across the chest, a backhand lower, a stab in the belly)
	# and a little to one side, so a run of cuts does not stack on one spot
	var dy: float = float((c.get("height_m", {}) as Dictionary).get(_variant_key(variant), 0.0))
	var side: float = Effects.gore._rng.randf_range(-1.0, 1.0) * float(c.get("side_m", 0.05)) if Effects.gore != null else 0.0
	var cut_at: Vector3 = at + Vector3.UP * dy + right * side
	if z.knife_wound(cut_at, -flat, along, r, stretch, float(c.get("across", 0.42)), float(c.get("sink_m", 0.01))):
		last.append(WOUND)
	var k: float = Effects.particles_k() * (Effects.gore.horde_k() if Effects.gore != null else 1.0)
	if fx != null:
		fx.blood_mist(at, along + flat * 0.5, maxi(1, int(round(float(c.get("mist", 6)) * k))))
		fx.blood_drops(at, along + flat * 0.3, maxi(2, int(round(float(c.get("drops", 10)) * k))))
		last.append(SPRAY)
	AudioDirector.play_3d("knife_slash", at, float(c.get("slash_db", -8.0)), 0.08)
	if killed:
		var neck: Node3D = z.bone_attachment("Neck")
		if Effects.gore != null and neck != null:
			Effects.gore.spurt(neck)
			last.append(SPURT)
		if fx != null:
			fx.blood_drops(at, Vector3.DOWN, maxi(3, int(round(float(c.get("kill_drops", 14)) * k))))
			last.append(DROPS)
		if lens(p, at, float(c.get("screen_kill", 0.22)) * _set_k(weapon_id, "screen_mult")):
			last.append(SCREEN)
	elif float(c.get("screen_hit", 0.0)) > 0.0 and lens(p, at, float(c.get("screen_hit", 0.0)) * _set_k(weapon_id, "screen_mult")):
		last.append(SCREEN)
	return last


## The takedown's pull-out (TakedownAnim's last knife beat, Full only): a gush off the wound, blood on the lens.
static func pull_out(z: Zombie, p: Node3D, weapon_id: StringName) -> PackedStringArray:
	last = PackedStringArray()
	if not ZombieGore.blood_allowed() or z == null or not is_instance_valid(z) or not z.is_inside_tree():
		return last
	var c: Dictionary = cfg()
	var flat: Vector3 = Vector3.FORWARD
	if p != null:
		flat = z.global_position - p.global_position
		flat.y = 0.0
		flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	var at: Vector3 = wound_point(z, flat)
	var k: float = Effects.particles_k() * (Effects.gore.horde_k() if Effects.gore != null else 1.0)
	if Effects.impact_fx != null:
		Effects.impact_fx.blood_drops(at, -flat + Vector3.DOWN * 0.4, maxi(4, int(round(float(c.get("kill_drops", 14)) * k))))
		Effects.impact_fx.blood_mist(at, -flat, maxi(1, int(round(float(c.get("mist", 6)) * k))))
	last.append(GUSH)
	AudioDirector.play_3d("knife_gush", at, float(c.get("gush_db", -5.0)), 0.06)
	if lens(p, at, float(c.get("screen_pull", 0.38)) * _set_k(weapon_id, "screen_mult")):
		last.append(SCREEN)
	return last


## Blood on the lens of `p` (a local human only) when `at` is within the screen's near distance.
static func lens(p: Node3D, at: Vector3, amount: float) -> bool:
	if amount <= 0.0 or Effects.gore == null or Effects.gore.screen == null or p == null or not is_instance_valid(p):
		return false
	var pl: Player = p as Player
	if pl == null or not pl.is_local or pl.is_bot:
		return false
	var near: float = float(((Effects.vfx.get("gore", {}) as Dictionary).get("screen", {}) as Dictionary).get("near_m", 2.0))
	if pl.camera.global_position.distance_to(at) > near + 0.5:
		return false
	Effects.gore.screen.add(amount)
	Effects.gore.hands(amount * 0.5)
	return true


static func _variant_key(variant: int) -> String:
	return "stab" if variant == KnifeAnim.STAB else ("backhand" if variant == KnifeAnim.BACKHAND else "slash")


## Where the blade meets `z`: the chest bone (the body's middle without a rig), on the side facing back along `fwd`.
static func wound_point(z: Zombie, fwd: Vector3) -> Vector3:
	var chest: Node3D = z.bone_attachment("Chest")
	var base: Vector3 = chest.global_position if chest != null else z.global_position + Vector3.UP * 1.25
	return base - fwd * 0.14
