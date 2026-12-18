extends Node
## UPDATE 29 (T-394; docs/u29/t394_flak_line.md): the flak line on Map 0, headless and seeded.
##
## 1. The times (a simulation: the airship and the emplacements at the table's own spots, stepped at 60 Hz with no map
##    round them; one human's scaling, no pilot, nobody on the free gun or the searchlights, which is exactly the
##    game then: unmanned stations do nothing): three guns bought before the siren, every pair, every single gun,
##    none; then at two and three humans' scaling (gun.damage_follows_ship_hp: a shell's damage follows the ship's
##    health scale) three guns, the pair and the single gun that came closest at one human. Asserted: three guns bring
##    it down in the air in 150..240 s without forced parts. Pairs take longer. A single gun allows a landing.
##    Adding humans must preserve the solo outcome and timing for each gun count.
## 2. Map 0 itself: the three emplacements stand on the ground at the table's spots with a stand on the navmesh; the
##    player buys one through the real Use (the held interact action through Player._probe_interactable): charged
##    once, the Tower says so once; too little Scrip is refused; a zombie sent across each emplacement comes round it
##    and reaches the player; the airship is called: the Tower counts the guns, all three fire, only turrets are hurt
##    in phase 1, and the damage after a minute matches the simulation's; the cost of a gun's tick.
## The fourth time (three guns and the scripted Easy pilot): smoke_totenvogel.tscn -- --flak-line=3.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_flak_line.tscn [-- --sim | --map]

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const DT: float = 1.0 / 60.0   # literal-ok: the physics tick
const SIM_LIMIT_S: float = 1100.0   # literal-ok: the smoke's own limit (past the ship's last fail-safe)
const MATCH_S: float = 60.0   # literal-ok: where the map and the simulation are compared
const ESCORT_SAMPLE_S := 40.0   # literal-ok: three crews finish the escort at about 53 s
const FULL_LINE_MIN_S := 150.0   # literal-ok: playtest pacing window
const FULL_LINE_MAX_S := 240.0   # literal-ok: playtest pacing window
const SCALE_DRIFT_S := 3.0   # literal-ok: at most a burst of timing drift under matched HP and shell scaling
const ALL: PackedStringArray = ["airfield", "inn", "east"]

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _enc: TotenvogelEncounter
var _fl: FlakLine
var _hits: int = 0
var _sim_only: bool = false
var _map_only: bool = false
var _sim_at_match: float = -1.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_flak_line_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a == "--sim":
			_sim_only = true
		elif a == "--map":
			_map_only = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _until(pred: Callable, seconds: float) -> bool:
	var n: int = 0
	while n < int(seconds / DT):
		if pred.call():
			return true
		await get_tree().physics_frame
		n += 1
	return pred.call()


func _check(cond: bool, what: String) -> void:
	print("[flakline] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_damaged(pid: int, _amount: float) -> void:
	if _p != null and pid == _p.player_id:
		_hits += 1


func _row(id: String) -> Dictionary:
	for row: Variant in FlakLine.rows():
		if str((row as Dictionary).get("id", "")) == id:
			return row
	return {}


func _clear_flags() -> void:
	for id: String in ALL:
		GameState.flags.erase(FlakLine.flag_of(id))


func _run() -> void:
	Campaign.reset()
	if not _map_only:
		_times()
	if not _sim_only:
		await _on_the_map()
	print("[flakline] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[flakline]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)


# ---------------------------------------------------------------- 1: the times

## One visit with the emplacements `ids` bought before it comes, `humans` humans' scaling.
func _sim(ids: PackedStringArray, humans: int) -> Dictionary:
	seed(394)   # literal-ok: the smoke's seed
	_clear_flags()
	var holder: Node3D = Node3D.new()
	holder.name = "Sim"
	add_child(holder)
	var guns: Array[FlakEmplacement] = []
	for id: String in ids:
		var e: FlakEmplacement = FlakEmplacement.new()
		e.spot = _row(id)
		e.fx_on = false
		holder.add_child(e)
		e.set_physics_process(false)
		e.buy(0)
		guns.append(e)
	var ship: TotenvogelShip = TotenvogelShip.new()
	ship.setup(null, humans, false)
	holder.add_child(ship)
	ship.set_physics_process(false)
	var phase_at: Dictionary = {}
	ship.phase_changed.connect(func(ph: int) -> void: phase_at[ph] = int(round(ship.t)))
	var leave_s: float = float(R.cfg().get("failsafe_seconds", 1020.0))
	var at_match: float = -1.0
	var left: bool = false
	while ship.phase < R.DOWN and ship.t < SIM_LIMIT_S:
		ship.step(DT)
		for g: FlakEmplacement in guns:
			g.step(DT)
		if at_match < 0.0 and ship.t >= MATCH_S:
			at_match = float(ship.hits_by_kind.get(&"flak", 0.0))
		if ship.phase < R.FALL and ship.t >= leave_s:
			left = true
			break
	var forced: int = 0
	var gondola_left: float = 0.0
	for p: TotenvogelPart in ship.parts:
		if p.forced:
			forced += 1
		if p.kind == &"gondola":
			gondola_left = p.hp_fraction()
	var shots: int = 0
	var on_part: int = 0
	for g2: FlakEmplacement in guns:
		shots += g2.shots
		on_part += g2.shell_hits
	var out: Dictionary = {"ids": ids, "humans": humans, "t": ship.t, "air": ship.air_kill, "phase": ship.phase, "left": left, "phase_at": phase_at,
		"forced": forced, "damage": float(ship.hits_by_kind.get(&"flak", 0.0)), "at_match": at_match, "shots": shots, "on_part": on_part, "gondola_left": gondola_left}
	holder.free()
	_clear_flags()
	var how: String = "DOWN IN THE AIR" if out["air"] else ("it turned away (the leave timer)" if left else ("it LANDED" if ship_down(out) else "not down in %.0f s" % SIM_LIMIT_S))
	print("[flakline]   %d gun%s (%s), %d human%s: %s at %.0f s; phases at %s; %d parts by fail-safe; %.0f damage, %d shells, %d on a part; the gondola had %.0f %% left" % [
		ids.size(), "" if ids.size() == 1 else "s", "+".join(ids) if not ids.is_empty() else "none", humans, "" if humans == 1 else "s", how, float(out["t"]), str(phase_at), forced,
		float(out["damage"]), shots, on_part, gondola_left * 100.0])
	return out


func ship_down(r: Dictionary) -> bool:
	return int(r["phase"]) >= R.DOWN


func _check_scaled(solo: Dictionary, scaled: Dictionary) -> void:
	var ids: PackedStringArray = solo.ids
	_check(ship_down(scaled) and scaled.air == solo.air and scaled.forced == solo.forced
		and absf(float(scaled.t) - float(solo.t)) <= SCALE_DRIFT_S,
		"%s at %d humans matches solo outcome, forced parts and timing (%.1f s vs %.1f s)" %
		["+".join(ids), int(scaled.humans), float(scaled.t), float(solo.t)])


func _times() -> void:
	print("[flakline] the times (simulation, seeded; from the visit's start, the siren is at %.1f s); one gun's nominal rate %.1f a second" % [R.f("arrival", "siren_at", 0.5), FlakLine.nominal_dps()])
	var t0: int = Time.get_ticks_msec()
	var none: Dictionary = _sim(PackedStringArray(), 1)
	_check(ship_down(none) and not bool(none["air"]), "no gun bought: it lands by its fail-safes (%.0f s)" % float(none["t"]))
	var three: Dictionary = _sim(ALL, 1)
	_sim_at_match = float(three["at_match"])
	_check(bool(three["air"]), "three guns, no pilot: it comes down in the air")
	_check(float(three.t) >= FULL_LINE_MIN_S and float(three.t) <= FULL_LINE_MAX_S,
		"three guns: in %.0f to %.0f s (%.0f s)" % [FULL_LINE_MIN_S, FULL_LINE_MAX_S, float(three.t)])
	_check(int(three["forced"]) == 0, "three guns: the guns did it, no fail-safe gave a part out (%d)" % int(three["forced"]))
	var pair_air: int = 0
	var pair_t: PackedStringArray = []
	var near_pair: Dictionary = {}
	var near_one: Dictionary = {}
	for skip: String in ALL:
		var ids: PackedStringArray = []
		for id: String in ALL:
			if id != skip:
				ids.append(id)
		var two: Dictionary = _sim(ids, 1)
		_check((two["phase_at"] as Dictionary).has(R.FALL), "two guns (%s): it reaches the fall" % "+".join(ids))
		if bool(two["air"]):
			pair_air += 1
		_check(ship_down(two) and float(two.t) > float(three.t) and float(two.t) < float(none.t),
			"two guns (%s) resolve between full fire and no cover" % "+".join(ids))
		if near_pair.is_empty() or float(two.gondola_left) < float(near_pair.gondola_left) or (
				is_equal_approx(float(two.gondola_left), float(near_pair.gondola_left)) and float(two.t) < float(near_pair.t)):
			near_pair = two
		pair_t.append("%s %s at %.0f s (the gondola at %.0f %%)" % ["+".join(ids), "air" if bool(two["air"]) else "landed", float(two["t"]), float(two["gondola_left"]) * 100.0])
		_check(bool(two["air"]) or float(two["gondola_left"]) < 0.35, "two guns (%s): close (%s, the gondola at %.0f %%)" % ["+".join(ids), "air" if bool(two["air"]) else "landed", float(two["gondola_left"]) * 100.0])   # literal-ok: 'close'
	print("[flakline]   two guns: %d of 3 pairs bring it down in the air: %s" % [pair_air, "; ".join(pair_t)])
	_check(pair_air > 0 and float(near_pair.t) > FULL_LINE_MAX_S, "the best pair can finish the airship after the full-line window")
	for id2: String in ALL:
		var one: Dictionary = _sim(PackedStringArray([id2]), 1)
		_check(ship_down(one) and not bool(one["air"]), "one gun (%s): it lands (%.0f s, the gondola at %.0f %%)" % [id2, float(one["t"]), float(one["gondola_left"]) * 100.0])
		if near_one.is_empty() or float(one.gondola_left) < float(near_one.gondola_left):
			near_one = one
	# round 2 (the lead's call): a shell's damage follows the ship's health scale, so the human count changes nothing
	for h: int in [2, 3]:
		print("[flakline]   %d humans: the ship's health x%.2f, a shell's damage x%.2f" % [h, R.part_hp(&"gondola", h) / R.part_hp(&"gondola", 1), FlakLine.damage_scale(h)])
		var more: Dictionary = _sim(ALL, h)
		_check(bool(more["air"]) and int(more["forced"]) == 0, "three guns at %d humans: it comes down in the air, no fail-safe (%.0f s)" % [h, float(more["t"])])
		_check(float(more.t) >= FULL_LINE_MIN_S and float(more.t) <= FULL_LINE_MAX_S,
			"three guns at %d humans stay in the full-line window" % h)
		_check_scaled(three, more)
		_check_scaled(near_pair, _sim(near_pair.ids, h))
		_check_scaled(near_one, _sim(near_one.ids, h))
	print("[flakline]   (the simulations took %.1f s of wall time)" % (float(Time.get_ticks_msec() - t0) / 1000.0))   # literal-ok: ms


# ---------------------------------------------------------------- 2: Map 0

func _place(at: Vector3, pt: Vector3) -> void:
	Input.action_release(&"interact")
	_p.global_position = at + Vector3(0.0, 0.05, 0.0)   # literal-ok: a hair over the floor
	_p.velocity = Vector3.ZERO
	var d: Vector3 = pt - at
	_p.rotation.y = atan2(-d.x, -d.z)
	await _frames(3)
	var dd: Vector3 = pt - _p.camera.global_position
	_p.set_look_pitch(atan2(dd.y, Vector2(dd.x, dd.z).length()))
	await _frames(3)


## How many polygons of this region's mesh still lie over an emplacement's middle (0: the hole is there).
func _polys_over_guns(region: NavigationRegion3D) -> int:
	var nm: NavigationMesh = region.navigation_mesh
	var verts: PackedVector3Array = nm.get_vertices()
	var inv: Transform3D = region.global_transform.affine_inverse()
	var tol: float = float(FlakLine.sec("model").get("nav_y_tol_m", 0.6))
	var n: int = 0
	for i: int in nm.get_polygon_count():
		var poly: PackedInt32Array = nm.get_polygon(i)
		var flat: PackedVector2Array = PackedVector2Array()
		var y: float = 0.0
		for vi: int in poly:
			flat.append(Vector2(verts[vi].x, verts[vi].z))
			y += verts[vi].y / float(poly.size())
		for g: FlakEmplacement in _fl.guns:
			var at: Vector3 = inv * g.global_position
			if absf(y - at.y) <= tol and Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), flat):
				n += 1
	return n


func _nav_gap(pos: Vector3) -> float:
	var near: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, pos)
	return Vector2(pos.x - near.x, pos.z - near.z).length()


## Holds the real interact action at `g`'s board until it is bought (or `seconds`).
func _hold_use(g: FlakEmplacement, seconds: float) -> bool:
	await _place(g.stand_point(), g.global_position + g.front() * float(FlakLine.sec("model").get("use_m", 3.05)) + Vector3.UP)
	var seen: Interactable = _p.call("_probe_interactable") as Interactable
	if seen != g:
		print("[flakline]   (Use at %s finds %s)" % [g.spot_id, str(seen)])
		return false
	Input.action_press(&"interact")
	await _until(func() -> bool: return g.bought, seconds)
	Input.action_release(&"interact")
	await _frames(4)
	return g.bought


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


func _on_the_map() -> void:
	_clear_flags()
	GameState.bot_count = 0
	GameState.god_mode = true
	GLBus.player_damaged.connect(_on_damaged)
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _until(func() -> bool: return _map.get_node_or_null("Player1") != null, 10.0)   # literal-ok: seconds
	await _frames(60)
	_p = _map.get_node("Player1") as Player
	_p.set_process_unhandled_input(false)
	RoundManager.stop()
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	(_map as MapRoot).director.kill_all(true)
	GLConsole.run("open_doors")
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	_enc = TotenvogelEncounter.find(get_tree())
	_fl = FlakLine.find(get_tree())
	_check(_fl != null and _enc != null, "Map 0 has the flak line and the airship's encounter")
	if _fl == null or _enc == null:
		return
	_check(_fl.guns.size() == 3 and get_tree().get_nodes_in_group(FlakEmplacement.GROUP).size() == 3, "three emplacements (%d)" % _fl.guns.size())
	var pid: int = _p.player_id
	var price: int = FlakLine.price()
	# ---- the navmesh hole is in every mesh of the map (the breach-open one is switched in in every long match)
	var holes: PackedStringArray = []
	var regions: int = 0
	var whole: int = 0
	for c: Node in _map.get_children():
		var region: NavigationRegion3D = c as NavigationRegion3D
		if region == null or region.navigation_mesh == null:
			continue
		regions += 1
		var over: int = _polys_over_guns(region)
		whole += over
		holes.append("%s: %d cut, %d polygons left over a ring%s" % [region.name, int(_fl.cut_by_region.get(String(region.name), 0)), over, "" if region.enabled else " (off now)"])
	print("[flakline]   the navmesh round the emplacements: %s" % "; ".join(holes))
	_check(regions >= 2 and whole == 0 and int(_fl.cut_by_region.get("Navigation", 0)) > 0 and int(_fl.cut_by_region.get("NavigationBreachOpen", 0)) > 0,
		"the footprints are cut out of every navmesh of the map, the breach-open one too (%d meshes, %d polygons left over a ring)" % [regions, whole])
	# ---- where they stand
	for g: FlakEmplacement in _fl.guns:
		var want: Vector2 = R.v2(g.spot["pos"])
		var solid: StaticBody3D = g.get_node_or_null("Solid") as StaticBody3D
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(g.global_position + Vector3.UP * 30.0, g.global_position + Vector3.DOWN * 5.0, 1)   # literal-ok: a ray through the spot
		if solid != null:
			q.exclude = [solid.get_rid()]
		var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(q)
		var floor_y: float = (hit["position"] as Vector3).y if not hit.is_empty() else INF
		_check(Vector2(g.global_position.x, g.global_position.z).distance_to(want) < 0.01 and absf(g.global_position.y - floor_y) < 0.15 and solid != null,   # literal-ok: tolerances
			"%s stands on the ground at the table's spot, solid (%s, the floor at %.2f)" % [g.spot_id, str(g.global_position), floor_y])
		_check(_nav_gap(g.stand_point()) < 0.4 and g.is_in_group(&"interactables") and not g.bought,   # literal-ok: on the navmesh
			"%s: unbought, an interactable, its stand on the navmesh (%.2f m off)" % [g.spot_id, _nav_gap(g.stand_point())])
		_check(g.marker_id >= 0, "%s is marked on the map" % g.spot_id)
		_check(g.model != null and (g.model.get_node("Tarpaulin") as Node3D).visible and not (g.model.get_node("Traverse") as Node3D).visible, "%s: under its tarpaulin" % g.spot_id)
	# ---- buying through the real Use
	var inn: FlakEmplacement = _fl.gun_by_id("inn")
	var east: FlakEmplacement = _fl.gun_by_id("east")
	var field: FlakEmplacement = _fl.gun_by_id("airfield")
	Economy._scrip[pid] = price + 500   # literal-ok: 500 left over
	await _place(inn.stand_point(), inn.global_position + inn.front() * float(FlakLine.sec("model").get("use_m", 3.05)) + Vector3.UP)
	await _frames(6)
	_check(_p.call("_probe_interactable") == inn and _p.prompt_text.contains(str(price)) and _p.prompt_text.contains("by itself"),
		"from its stand the player's Use finds it; the prompt: '%s'" % _p.prompt_text.replace("\n", " / "))
	var hold_s: float = inn.hold_time(_p) + 2.0   # literal-ok: the hold and a margin
	_check(await _hold_use(inn, hold_s) and Economy.get_scrip(pid) == 500 and inn.buyer_id == pid, "holding Use buys it: %d charged (%d left)" % [price, Economy.get_scrip(pid)])
	_check(GameState.has_flag(FlakLine.flag_of("inn")), "the host's flag is set")
	_check(_enc.lines_said.count("OPR_FL_CREWED") == 1, "the Tower says it is crewed")
	await _frames(10)
	_check(_p.call("_probe_interactable") != inn or not _p.prompt_text.contains(str(price)), "bought: it is no longer for sale ('%s')" % _p.prompt_text.replace("\n", " / "))
	var crew: Node = inn.model.get_node_or_null("Traverse/Crew")
	_check(not (inn.model.get_node("Tarpaulin") as Node3D).visible and (inn.model.get_node("Traverse") as Node3D).visible and (inn.model.get_node("WorkLamp") as Node3D).visible,
		"bought: the tarpaulin is off, the gun and the work lamp show")
	_check(crew != null and crew.find_children("Person", "", true, false).size() == 2, "two crew stand at it (%d)" % (crew.find_children("Person", "", true, false).size() if crew != null else -1))
	_check(not await _hold_use(east, hold_s) and Economy.get_scrip(pid) == 500 and not east.bought, "500 Scrip does not buy the next one, nothing is taken")
	Economy._scrip[pid] = price * 2
	_check(await _hold_use(east, hold_s) and await _hold_use(field, hold_s) and Economy.get_scrip(pid) == 0, "the other two are bought the same way (%d left)" % Economy.get_scrip(pid))
	_check(_enc.lines_said.count("OPR_FL_CREWED") == 1 and _fl.bought_count() == 3, "three on the line, the Tower said 'crewed' once")
	# ---- the tick without a ship
	var idle_us: float = _tick_cost()
	_check(field.shots + east.shots + inn.shots == 0, "no ship: no gun fires")
	# ---- the dead come round an emplacement
	for g2: FlakEmplacement in _fl.guns:
		await _zombie_round(g2)
	# ---- the airship
	(_map as MapRoot).director.kill_all(true)
	(_map as MapRoot).director.set_physics_process(false)
	TotenvogelEncounter.dev_start(get_tree())
	var came: bool = await _until(func() -> bool: return _enc.ship != null and is_instance_valid(_enc.ship), 5.0)   # literal-ok: seconds
	_check(came, "the airship is called")
	if not came:
		return
	var s: TotenvogelShip = _enc.ship
	_check(s.humans == 1 and is_equal_approx(s.parts[0].max_hp, R.part_hp(s.parts[0].kind, 1)), "one human's scaling (a %s has %.0f)" % [s.parts[0].kind, s.parts[0].max_hp])
	var line_at: float = float(FlakLine.sec("tell").get("siren_line_at", 16.0))
	await _until(func() -> bool: return _enc.t >= line_at + 0.5, line_at + 6.0)   # literal-ok: a margin
	_check(_enc.lines_said.has("OPR_FL_LINE_3"), "on the siren the Tower counts three guns (%s)" % str(_enc.lines_said))
	# By the one-minute damage comparison the crews have begun hitting engines.
	await _until(func() -> bool: return not is_instance_valid(s) or s.t >= ESCORT_SAMPLE_S, MATCH_S)
	if not is_instance_valid(s):
		_check(false, "the ship is still up during the escort")
		return
	var other: float = 0.0
	for p: TotenvogelPart in s.parts:
		if p.kind != &"flak":
			other += p.max_hp - p.hp
	_check(s.phase == R.ESCORT and s.hits_by_kind.size() == 1 and float(s.hits_by_kind.get(&"flak", 0.0)) > 0.0 and other < 0.01,
		"phase 1: only turrets are hurt by flak at %.0f s (%s)" % [s.t, str(s.hits_by_kind)])
	await _until(func() -> bool: return not is_instance_valid(s) or s.t >= MATCH_S, MATCH_S * 3.0)   # literal-ok: the game may run slow headless
	if not is_instance_valid(s):
		_check(false, "the ship is still up after a minute")
		return
	var dmg: float = float(s.hits_by_kind.get(&"flak", 0.0))
	var firing: int = 0
	for g3: FlakEmplacement in _fl.guns:
		print("[flakline]   %s: %d shells, %d on a part, %.0f damage; barrels at yaw %.0f, elevation %.0f" % [g3.spot_id, g3.shots, g3.shell_hits, g3.damage_done, rad_to_deg(g3.yaw), rad_to_deg(g3.pitch)])
		if g3.shots > 0 and g3.shell_hits > 0:
			firing += 1
	_check(firing == 3, "all three guns fire and burst on parts (%d)" % firing)
	if _sim_at_match > 0.0:
		_check(absf(dmg - _sim_at_match) <= _sim_at_match * 0.12, "after %.0f s the map and the simulation agree (%.0f and %.0f damage)" % [MATCH_S, dmg, _sim_at_match])   # literal-ok: 12 %
	var fire_us: float = _tick_cost()
	print("[flakline]   a gun's tick (headless, Time.get_ticks_usec): %.1f us with no ship, %.1f us tracking and firing (tracers, bursts and the flash on); three guns %.3f ms a frame" % [idle_us, fire_us, fire_us * 3.0 / 1000.0])   # literal-ok: us to ms
	_check(fire_us * 3.0 < 500.0, "three firing guns cost under half a millisecond a frame (%.0f us)" % (fire_us * 3.0))   # literal-ok: the budget
	for gun: FlakEmplacement in _fl.guns:
		await _manual_gun(gun, s)


## Use the same bought gun and the real input actions. No direct seating or damage calls.
func _manual_gun(g: FlakEmplacement, ship: TotenvogelShip) -> void:
	var at := g.stand_point()
	if g.spot_id == "inn":
		at = g.global_position + Vector3.RIGHT * at.distance_to(g.global_position)
	await _place(at, g.global_position + Vector3.UP * 1.3)
	var price_before := Economy.get_scrip(_p.player_id)
	_check(g._manual_marker.visible and _p.interact_target == g and _p.prompt_text.contains("man the flak gun"), "%s offers manual control" % g.spot_id)
	Input.action_press(&"interact")
	var seated := await _until(func() -> bool: return _p.carry == g.manual, 2.0)
	Input.action_release(&"interact")
	_check(seated and Economy.get_scrip(_p.player_id) == price_before, "%s seats the player without a second charge" % g.spot_id)
	if not seated:
		return
	var automatic := g.shots
	var hp_taken := float(ship.hits_by_kind.get(&"flak", 0.0))
	Input.action_press(&"fire")
	for i in 180:
		var part := FlakLine.pick(g.manual.aim_origin(), ship.parts, ship.phase) as TotenvogelPart
		if part != null:
			var aim := TotenvogelStation.aim_of(g.manual.aim_origin(), g.manual._lead(part))
			_p.rotation.y = aim.x
			_p.set_look_pitch(aim.y)
		await get_tree().physics_frame
		if g.manual.shell_hits > 0:
			break
	Input.action_release(&"fire")
	_check(g.shots == automatic and g.manual.shots > 0, "%s pauses its crew while the player fires" % g.spot_id)
	_check(g.manual.shell_hits > 0 and float(ship.hits_by_kind.get(&"flak", 0.0)) > hp_taken, "%s manual fire hits the airship" % g.spot_id)
	_check(g.manual._feedback_s > 0 and not g._manual_marker.visible, "%s confirms the hit to its operator" % g.spot_id)
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(_p.carry == null and _p.global_position.distance_to(at) < 0.5, "%s returns the player outside the ring" % g.spot_id)
	_check(await _until(func() -> bool: return g.shots > automatic, 12.0), "%s crew resumes firing" % g.spot_id)


## Microseconds one emplacement's step takes (the mean over the three guns and 240 steps).
func _tick_cost() -> float:
	var n: int = 240   # literal-ok: the sample
	var t0: int = Time.get_ticks_usec()
	for i: int in n:
		for g: FlakEmplacement in _fl.guns:
			g.step(DT)
	return float(Time.get_ticks_usec() - t0) / float(n * _fl.guns.size())


## A zombie raised on one side of `g`, the player on the other, the emplacement between them: it comes round.
## Across it both ways: side to side and front to back. Each end is 9 m from the centre, or where the walkable
## ground ends sooner (the east emplacement stands in the field's north-east corner: the navmesh ends 5.3 m and
## 7.3 m from its centre on those two sides, and 5.4 m from the airfield's on the fence side; before Map 0's second
## navmesh was rebaked the smoke put those ends on the stray navmesh beyond the fences and never noticed). An end
## nearer than END_MIN (a metre outside the navmesh hole) or off the line is no crossing: that way is skipped and
## said; every emplacement must have one.
const END_MIN: float = 4.5   # literal-ok: metres from the centre: the navmesh hole (3.45 m) and a metre
const END_OFF: float = 1.5   # literal-ok: metres off the line through the centre

func _zombie_round(g: FlakEmplacement) -> void:
	var side: Vector3 = g.front().cross(Vector3.UP).normalized()
	var ways: int = 0
	for way: Array in [["side to side", side], ["front to back", g.front()]]:
		var ends: Array = _ends(g, way[1])
		if ends.is_empty():
			continue
		ways += 1
		await _zombie_cross(g, str(way[0]), ends[0], ends[1])
	_check(ways > 0, "%s: two points across it on the navmesh (%d of 2 ways)" % [g.spot_id, ways])


## The two ends of a crossing of `c` along `dir`, on the navmesh ([] when the ground ends too near on one side).
func _ends(g: FlakEmplacement, dir: Vector3) -> Array:
	var c: Vector3 = g.global_position
	var reach: float = 9.0   # literal-ok: metres either side of the centre
	var out: Array = []
	for sgn: float in [1.0, -1.0]:   # literal-ok: both sides
		var e: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, c + dir * reach * sgn)
		var rel: Vector3 = Vector3(e.x - c.x, 0.0, e.z - c.z)
		var along: float = rel.dot(dir) * sgn
		var off: float = (rel - dir * rel.dot(dir)).length()
		if along < END_MIN or off > END_OFF:
			print("[flakline]   %s: no crossing along (%.0f, %.0f): on one side the ground ends %.1f m from the centre (%.1f m off the line)" % [g.spot_id, dir.x * sgn, dir.z * sgn, along, off])
			return []
		out.append(e)
	return out


func _zombie_cross(g: FlakEmplacement, way: String, a: Vector3, b: Vector3) -> void:
	var span: float = Vector2(a.x - b.x, a.z - b.z).length()
	var tag: String = "%s, %s (%.1f m and %.1f m from the centre)" % [g.spot_id, way, Vector2(a.x - g.global_position.x, a.z - g.global_position.z).length(), Vector2(b.x - g.global_position.x, b.z - g.global_position.z).length()]
	await _place(a, g.global_position + Vector3.UP)
	_hits = 0
	var z: Zombie = _raise(b)
	if z == null:
		_check(false, "%s: a zombie rises behind it" % tag)
		return
	var limit_s: float = 45.0   # literal-ok: seconds
	var n: int = 0
	# its longest stall: the most seconds it went without making half a metre (caught on the ring = a long one)
	var mark: Vector3 = z.global_position
	var mark_n: int = 0
	var stall_n: int = 0
	while _hits == 0 and n < int(limit_s / DT):
		await get_tree().physics_frame
		n += 1
		if not is_instance_valid(z):
			break
		if z.global_position.distance_to(mark) >= 0.5:   # literal-ok: half a metre of progress
			mark = z.global_position
			mark_n = n
		elif z.global_position.distance_to(_p.global_position) > 2.5:   # literal-ok: not yet at the player
			stall_n = maxi(stall_n, n - mark_n)
	var walked: float = float(n) * DT
	_check(_hits > 0, "%s: a zombie sent across it comes round and reaches the player (%.0f s for %.0f m, %.1f m/s; it is %.1f m away)" % [tag, walked, span, span / maxf(0.1, walked), z.global_position.distance_to(_p.global_position) if is_instance_valid(z) else -1.0])
	_check(float(stall_n) * DT < 5.0, "%s: it never hangs on the ring (longest stall %.1f s)" % [tag, float(stall_n) * DT])   # literal-ok: seconds
	(_map as MapRoot).director.kill_all(true)
	await _frames(20)
