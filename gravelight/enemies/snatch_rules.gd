class_name SnatchRules
extends RefCounted
## T-420 (Claude Zombies UPDATE 36 §7): who the snatching Nachtmahr may take, and when. Pure where it can be
## (the tests call these with plain values). Numbers: data/gravelight/snatch.json.
##   - only on the surface under open sky (never indoors, never in the Deep): `open_sky`
##   - one at a time per squad and cooldown_s between two (the director's clock)
##   - never on a player snatched in the last spare_rounds rounds: `spared`
##   - never on the last one standing without a revive (no teammate up, no self-revive left): `last_stand`

static var _snatched: Dictionary = {}   # pid -> the round they were last snatched in


static func reset() -> void:
	_snatched.clear()


static func note_snatched(pid: int) -> void:
	_snatched[pid] = RoundManager.current_round


## Pure: snatched in round `last` (-1: never), may they be taken again in round `now`?
static func spared(last: int, now: int, c: Dictionary) -> bool:
	return last >= 0 and now - last <= int(c.caps.spare_rounds)


static func last_round_of(pid: int) -> int:
	return int(_snatched.get(pid, -1))


## Pure: `others_up` teammates still on their feet, `self_revives` uses left: would downing this one end the run?
static func last_stand(others_up: int, self_revives: int) -> bool:
	return others_up <= 0 and self_revives <= 0


static func others_up(p: Player, players: Array) -> int:
	var n: int = 0
	for o: Variant in players:
		if o is Player and o != p and is_instance_valid(o) and (o as Player).is_alive() and not (o as Player).spectating:
			n += 1
	return n


static func self_revives(p: Player) -> int:
	if not GameState.is_solo() or not PerkManager.has_perk(p.player_id, &"second_wind"):
		return 0
	return int(PerkManager.solo_self_revives_left)


## On the surface with sky_clear_m of open air over the head (a roof, a tree, the hangar: no).
static func open_sky(p: Player, c: Dictionary) -> bool:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return false
	var at: Vector3 = p.global_position
	if at.y < float(c.place.surface_min_y):
		return false
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.1, at + Vector3.UP * float(c.place.sky_clear_m), 1, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Pure: at the yard well (climbing out of the Deep) a player is the likelier pick.
static func well_weight(at: Vector3, c: Dictionary) -> float:
	var w: Array = c.place.well
	var well := Vector3(float(w[0]), float(w[1]), float(w[2]))
	var flat := Vector2(at.x - well.x, at.z - well.z).length()
	return float(c.place.well_bonus) if flat <= float(c.place.well_m) else 1.0


## Why `p` may not be taken now ("" = they may).
static func refusal(p: Player, players: Array, c: Dictionary, sky: bool) -> String:
	if p == null or not is_instance_valid(p) or not p.is_alive() or p.spectating:
		return "down"
	if p.carry != null or not p.can_be_caught():
		return "busy"
	if not sky:
		return "roof"
	if spared(last_round_of(p.player_id), RoundManager.current_round, c):
		return "spared"
	if last_stand(others_up(p, players), self_revives(p)):
		return "last_stand"
	return ""


## Pure: the chance of a snatch this round (0 before first_round; special rounds use special_chance; x the Fear mode).
static func round_chance(round_n: int, special: bool, mode: String, c: Dictionary) -> float:
	var r: Dictionary = c.rounds
	if round_n < int(r.first_round):
		return 0.0
	var ch: float = float(r.special_chance) if special else float(r.chance)
	return clampf(ch * float((r.fear_modes as Dictionary).get(mode, 1.0)), 0.0, 1.0)
