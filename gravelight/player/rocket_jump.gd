class_name RocketJump
extends RefCounted
## T-294: Rocket Man's rocket jump (perks.json rocket_man "rocket_jump_*"). The holder presses the `rocket_jump` action
## (default X on the keyboard, D-pad left on a pad; rebindable in Settings > Controls) and a charge at their feet throws
## them up and along the stick: on the ground, or once per airtime in the air. Each use spends a charge that comes
## back after rocket_jump_cooldown s (tier III holds two). The take-off is a small blast of their own (Explosion with
## by_player = them: Rocket Man's own immunity keeps it off them, the dead at their feet are hurt and reel). It is a
## chain move (T-292): a landing on a roof or in a shut zone goes back, so it never skips a paid door. The pure rules
## live here; the state and the tick are Player's (`rocket_jump_tick`, `try_rocket_jump`).

const ACTION: StringName = &"rocket_jump"
## How many uses (in the whole profile) before the "ready" reminder stops showing.
const READY_HINT_USES: int = 3
## How many "ready" reminders a match shows at most.
const READY_HINTS_PER_MATCH: int = 2

## The local human holds Rocket Man (Player sets it every tick): the minimap's zoom yields a pad button they share.
static var local_armed: bool = false


## The holder's numbers (merged tiers): {} when `pid` has no rocket jump.
static func numbers(pid: int) -> Dictionary:
	var up: float = float(PerkManager.stat(pid, "rocket_jump_up", 0.0))
	if up <= 0.0:
		return {}
	return {
		"up": up,
		"air_up": float(PerkManager.stat(pid, "rocket_jump_air_up", up * 0.8)),
		"push": float(PerkManager.stat(pid, "rocket_jump_push", 6.0)),
		"idle_push": float(PerkManager.stat(pid, "rocket_jump_idle_push", 1.5)),
		"cooldown": maxf(0.5, float(PerkManager.stat(pid, "rocket_jump_cooldown", 8.0))),
		"charges": maxi(1, int(PerkManager.stat(pid, "rocket_jump_charges", 1))),
		"radius": float(PerkManager.stat(pid, "rocket_jump_radius", 3.0)),
		"damage_frac": float(PerkManager.stat(pid, "rocket_jump_damage_frac", 0.5)),
		"damage_min": float(PerkManager.stat(pid, "rocket_jump_damage_min", 150.0)),
	}


## The launch velocity: `push` m/s along the stick (`wish`, world space, flat), `idle_push` m/s along the view's
## forward (`fwd`) when the stick is idle, and `up` m/s up (`air_up` in the air). Pure.
static func launch_velocity(wish: Vector3, fwd: Vector3, n: Dictionary, in_air: bool) -> Vector3:
	var flat: Vector3 = Vector3(wish.x, 0.0, wish.z)
	var h: Vector3
	if flat.length() > 0.2:
		h = flat.normalized() * float(n.get("push", 6.0))
	else:
		var f: Vector3 = Vector3(fwd.x, 0.0, fwd.z)
		h = (f.normalized() if f.length() > 0.01 else Vector3.ZERO) * float(n.get("idle_push", 1.5))
	return h + Vector3.UP * float(n.get("air_up" if in_air else "up", 8.0))


## The take-off blast's cfg for Explosion.detonate (`round_health`: a zombie's health this round).
static func blast_cfg(n: Dictionary, round_health: float) -> Dictionary:
	return {
		"damage": maxf(float(n.get("damage_min", 150.0)), float(n.get("damage_frac", 0.5)) * round_health),
		"radius": float(n.get("radius", 3.0)),
		"edge_mult": 0.5,
		"sound": "grenade_explode",
		"sound_db": -3.0,
		"no_blast_jump": true,   # (the take-off is the jump: the T-276 blast jump does not add a second throw)
	}


## The current binding's label for the device in use ("X", "D-pad left").
static func key_text(pad: bool) -> String:
	var raw: String = GLSettings.binding_label(ACTION, pad)
	return MenuSettings.pad_name(raw) if pad else raw


## The how-to shown when Rocket Man is bought.
static func howto_text(pad: bool) -> String:
	return "ROCKET MAN: press [%s] to ROCKET JUMP, on the ground or once in mid-air. %s to aim it. It blasts the dead at your feet, then recharges." % [
		key_text(pad), "Push the stick" if pad else "Hold a direction"]


## The reminder shown when a charge comes back (the first few times).
static func ready_text(pad: bool) -> String:
	return "Rocket jump ready: [%s]" % key_text(pad)


## The HUD line under the grenades: "" without the perk.
static func hud_text(charges: int, max_charges: int, cd_left: float, pad: bool) -> String:
	if max_charges <= 0:
		return ""
	if charges > 0:
		return ("ROCKET x%d [%s]" % [charges, key_text(pad)]) if max_charges > 1 else ("ROCKET [%s]" % key_text(pad))
	return "ROCKET %.1fs" % maxf(0.0, cd_left)


## Charges after `delta` s of recharging: [charges, cd_left]. A charge refills when cd_left runs out; the clock
## restarts while any charge is missing. Pure.
static func recharge(charges: int, max_charges: int, cd_left: float, cooldown: float, delta: float) -> Array:
	if charges >= max_charges:
		return [max_charges, 0.0]
	cd_left -= delta
	if cd_left <= 0.0:
		charges += 1
		cd_left = cooldown if charges < max_charges else 0.0
	return [charges, cd_left]


## Profile count of rocket jumps made (the ready reminder stops after READY_HINT_USES).
static func uses() -> int:
	return int((ProfileSave.profile.get("hints_seen", {}) as Dictionary).get("rocket_jump_uses", 0)) if ProfileSave.profile.get("hints_seen", null) is Dictionary else 0


static func count_use() -> void:
	if not (ProfileSave.profile.get("hints_seen", null) is Dictionary):
		ProfileSave.profile["hints_seen"] = {}
	var n: int = uses()
	if n >= READY_HINT_USES:
		return
	ProfileSave.profile["hints_seen"]["rocket_jump_uses"] = n + 1
	ProfileSave.save_profile()
