extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_tv_landing.tscn
## Round 14 without a pilot or flak gunner. Compress the clock and wave sizes,
## but leave the landing pose, collision, weapons, boss health and rewards intact.

const R := preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const LIMIT := 1.5
const DESCENT := 2.0
const STAND := Vector3(-287, 0.05, 14)

var _map: MapRoot
var _enc: TotenvogelEncounter
var _ends: Array[int] = []
var _failed := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_tv_landing_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_tv_landing_settings.cfg"
	GLSettings.values["homage_bosses"] = true
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[tv-landing] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	_map.auto_rounds = false
	get_tree().root.add_child(_map)
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	(_map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	_map.player.global_position = STAND
	await _frames(20)
	_enc = TotenvogelEncounter.find(get_tree())
	_check(_enc != null and _map.player.is_on_floor(), "airship encounter ready, player standing on the airfield")
	if _enc != null:
		await _round()
	print("[tv-landing] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _round() -> void:
	_enc.cfg = _enc.cfg.duplicate(true)
	_enc.cfg.max_airborne_s = LIMIT
	_enc.cfg.ground_wave.crew = 1
	_enc.cfg.ground_wave.elites = 0
	_enc.cfg.arrival.card_at = 0.25
	_enc.cfg.horde_fraction = 0.0  # minimum of one regular zombie
	GLBus.round_ended.connect(func(n: int) -> void: _ends.append(n))
	GameState.set_flag(&"ho229_flown", true)
	RoundManager.debug_set_round(14)
	RoundManager.reserve_round(14)
	RoundManager.advance_round()
	var ship := _enc.ship
	_check(is_instance_valid(ship) and ship.phase == R.ESCORT, "round 14 began in escort phase")
	if not is_instance_valid(ship):
		return
	ship._c = ship._c.duplicate(true)
	ship._c.fall.seconds = DESCENT
	var burn: float = ship._c.ground_wave.burn_s
	ship._c.ground_wave.burn_s = 0.10
	_check(RoundManager.to_spawn == 1, "one regular spawn in shortened horde")
	if RoundManager.to_spawn > 0:
		var z := _map.director.activate_reserved(RoundManager.take_spawn(), STAND + Vector3.RIGHT * 10)
		_check(z != null and z.take_damage(z.hp * 4.0, &"torso", &"frag", 1, &"explosive"), "regular zombie killed")
	for i: int in ceili((LIMIT + 0.5) * Engine.physics_ticks_per_second):
		if ship.phase != R.ESCORT:
			break
		await get_tree().physics_frame
	var airborne := _enc.boss_seconds()
	_check(ship.phase == R.FALL and absf(airborne - LIMIT) < 0.05 and _ends.is_empty(),
		"airborne limit forced descent at %.2f s with nobody firing" % airborne)
	if ship.phase != R.FALL:
		return
	await _frames(ceili((DESCENT + 0.2) * Engine.physics_ticks_per_second))
	_check(is_instance_valid(ship), "unfinished fight outlasts the wreck removal timer")
	if not is_instance_valid(ship):
		return
	ship._c.ground_wave.burn_s = burn
	var g := ship.part_of(&"gondola", 0)
	_check(ship.phase == R.DOWN and not ship.air_kill and not g.dead and g.global_position.distance_to(Vector3(-300, 2.5, 14)) < 1.0,
		"gondola landed above ground at %s" % g.global_position)
	_check(_enc.hud != null and _enc.hud.has_bar("totenvogel") and ship.hp_fraction() > 0.0, "boss health bar stays live after landing")
	_check(_enc.crew.size() == 1, "ground crew spawned")
	for z: Zombie in _enc.crew:
		_check(z.take_damage(z.hp * 4.0, &"torso", &"frag", 1, &"explosive"), "ground crew killed")
	await _frames(6)
	_check(_enc.crew_killed == 1 and _enc.outcome == &"" and RoundManager.state == RoundManager.State.ROUND
		and _ends.is_empty(), "ground crew cleared, live gondola still holds the round")
	_shoot(g)
	await _frames(10)
	_check(_enc.outcome == &"ground" and not ship.air_kill, "ground victory awarded")
	_check(_ends == [14] and RoundManager.state == RoundManager.State.BREAK and RoundManager.remaining() == 0,
		"one round end, nothing remaining (ends %s, remaining %d)" % [str(_ends), RoundManager.remaining()])
	_check(not RoundManager.is_reserved(14) and _enc.next_round == R.after_visit(14, false, _enc.cfg),
		"round reservation released, next visit round %d" % _enc.next_round)


func _shoot(g: TotenvogelPart) -> void:
	var p := _map.player
	var eye := p.camera.global_position
	var aim := eye.direction_to(g.global_position)
	var q := PhysicsRayQueryParameters3D.create(eye, g.global_position, WeaponHolder.MASK_SHOT, [p.get_rid()])
	q.collide_with_areas = true
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	_check(p.carry == null and p.is_on_floor() and WeaponHolder.shootable_of(hit.get("collider")) != null,
		"on-foot shot reaches a shootable collider at %s" % str(hit.get("position", "miss")))
	var hp := g.hp
	var w := p.weapons.current()
	p.weapons._trace(eye, aim, w, {})
	_check(g.hp < hp and g.hp > 0 and g.damagers.has(p.player_id),
		"%s bullet damaged gondola (%.0f to %.0f)" % [w.id, hp, g.hp])
	if g.hp >= hp:
		return
	for i: int in 150:
		if g.dead:
			break
		p.weapons._trace(eye, aim, w, {})
	_check(g.dead and g.hp == 0.0, "gondola destroyed by %d bullet hits" % g.hits)
