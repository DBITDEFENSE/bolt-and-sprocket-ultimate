class_name JetLanding
extends RefCounted
## UPDATE 27 section 4 (T-364): the touchdown rules by assist level, beside JetRules.touchdown_ok (which keeps its
## Direct meaning: a touchdown past a limit is a crash). Pure (no scene): test_u27_landing drives it, JetFlight calls it
## from _step_air. The numbers are data/gravelight/jet_landing.json `limits` and `bounce`; Direct has no row there and
## keeps jet.json `landing`.
##
## On easy and assisted a touchdown on the field that is past a soft limit (fast, sinking hard, banked, nose high or low)
## is not a crash: it is a bounce that costs health, at most `bounce_cap` a bounce. The jet is lost only when its health
## is gone, it is inverted, its gear is up, it is off the field, or it hits something solid above bump_speed on the
## rollout (JetFlight._ground_obstacle). The verdict says which, and how hard.


## The limits of a level: the row of jet_landing.json `limits` merged over jet.json `landing`; {} for a level without
## a row (Direct: use JetRules.touchdown_ok).
static func limits(level: StringName, lc: Dictionary, table: Dictionary = {}) -> Dictionary:
	var t: Dictionary = table if not table.is_empty() else GLData.table("jet_landing")
	var row: Variant = (t.get("limits", {}) as Dictionary).get(String(level), null)
	if not (row is Dictionary) or (row as Dictionary).is_empty():
		return {}
	var out: Dictionary = lc.duplicate()
	out.merge(row as Dictionary, true)
	return out


## The verdict on a touchdown: {kind: "land" | "bounce" | "crash", damage (health a bounce costs), why (the first thing
## wrong, "" when it is a clean landing), excess (the weighted amount past the limits)}. `on_field`: the touchdown is on the
## strip grown by the level's margins. `lim`: limits().
static func verdict(s: JetRules.State, on_field: bool, lim: Dictionary) -> Dictionary:
	if not on_field:
		return {"kind": "crash", "damage": 0.0, "why": "off the field", "excess": 0.0}
	if s.basis.y.y < 0.0:
		return {"kind": "crash", "damage": 0.0, "why": "upside down", "excess": 0.0}
	if s.gear_pos < 0.9:
		return {"kind": "crash", "damage": 0.0, "why": "gear up", "excess": 0.0}
	var spd: float = Vector2(s.vel.x, s.vel.z).length()
	var sink: float = -s.vel.y
	var pitch: float = rad_to_deg(JetRules.pitch_angle(s.basis))
	var roll: float = absf(rad_to_deg(JetRules.bank_angle(s.basis)))
	var e_sink: float = maxf(0.0, sink - float(lim.get("max_sink", 5.0)))
	var e_speed: float = maxf(0.0, spd - float(lim.get("max_speed", 60.0))) / 10.0
	var e_roll: float = maxf(0.0, roll - float(lim.get("max_roll_deg", 10.0))) / 5.0
	var e_pitch: float = maxf(maxf(0.0, pitch - float(lim.get("max_pitch_deg", 15.0))), maxf(0.0, float(lim.get("min_pitch_deg", -3.0)) - pitch)) / 5.0
	var excess: float = e_sink + e_speed + e_roll + e_pitch
	if excess <= 0.0:
		return {"kind": "land", "damage": 0.0, "why": "", "excess": 0.0}
	var why: String = "too much sink"
	var worst: float = e_sink
	for row: Array in [[e_speed, "too fast"], [e_roll, "banked"], [e_pitch, "nose angle"]]:
		if float(row[0]) > worst:
			worst = float(row[0])
			why = str(row[1])
	var dmg: float = minf(float(lim.get("bounce_cap", 25.0)), float(lim.get("base_damage", 8.0)) + float(lim.get("per_unit", 4.0)) * excess)
	return {"kind": "bounce", "damage": dmg, "why": why, "excess": excess}


## The hop after a bounce: the new vertical speed (up) from the sink it arrived with, from jet_landing.json `bounce`.
static func hop(sink: float, bc: Dictionary) -> float:
	return clampf(sink * float(bc.get("restitution", 0.3)), float(bc.get("hop_min", 1.5)), float(bc.get("hop_max", 4.5)))
