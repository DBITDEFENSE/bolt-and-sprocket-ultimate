extends Node
## The Krad (T-410) on the Inn (map00): it stands on its side stand in front of the inn; a player gets on (the body
## is carried into the saddle), opens it up along the crossroads road (faster than the horse's gallop, faster still
## with the boost; at speed the hands are on the bars until the weapon is wanted, then the gun comes up with a wider
## cone), brakes and rolls back, turns a tight loop in the west field (leaning into it, the view turning with it),
## enters the yard through the open gate, stops dead with a knock against the drums, bumps one zombie and rides
## through two others on the road, crashes, repairs, remounts, gets off on a free spot, follows a remote rider's body, goes back to its stand when left alone
## with nobody near, and puts a downed rider off. A bot never gets on, zombies and shots pass it. Headless, silent.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_motorcycle.tscn

var _fails: PackedStringArray = []
var _checks: int = 0
var _map: Node3D
var _p: Player


func _ready() -> void:
	ProfileSave.path = "user://_qa_krad_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_krad_settings.cfg"
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(cond: bool, what: String) -> void:
	_checks += 1
	print("[krad] %-70s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_nav(pos: Vector3, tol: float = 0.7) -> bool:
	var nav_map: RID = _p.get_world_3d().navigation_map
	return NavigationServer3D.map_get_closest_point(nav_map, pos).distance_to(pos) < tol


func _zone(at: Vector3) -> StringName:
	return ZoneVolume.zone_at(get_tree(), at + Vector3.UP * 0.6)


func _place(m: Motorcycle, at: Vector3, yaw_deg: float, spd: float = 0.0) -> void:
	m.global_position = at
	m.rotation.y = deg_to_rad(yaw_deg)
	m.speed = spd
	m.steer = 0.0
	m.set("_last_ok", at)
	m.set("_prev_pos", at)
	m.set("_prev_yaw", m.rotation.y)


## Rides with a fixed input for `seconds`. Returns [fastest speed, the turn made (radians), frames off the grounds].
func _ride(m: Motorcycle, steer: float, throttle: float, boost: bool, seconds: float, hold_speed: float = -1.0) -> Array:
	m.input_override = Vector3(steer, throttle, 1.0 if boost else 0.0)
	var top: float = 0.0
	var turned: float = 0.0
	var off: int = 0
	var prev: float = m.rotation.y
	for i: int in int(seconds * 60.0):
		if hold_speed >= 0.0:
			m.speed = hold_speed
		await get_tree().physics_frame
		top = maxf(top, absf(m.speed))
		turned += absf(wrapf(m.rotation.y - prev, -PI, PI))
		prev = m.rotation.y
		if _zone(m.global_position) != &"GROUNDS" or absf(m.global_position.y) > 0.5:
			off += 1
	m.input_override = Vector3.ZERO
	return [top, turned, off]


## Pin the approach so that this tests wheel contact rather than chase pathfinding.
## No artificial damage calls: every hit must come from the ridden motorcycle.
func _road_hits(m: Motorcycle, dir: ZombieDirector) -> void:
	dir.set_physics_process(false)
	dir.kill_all(true)
	RoundManager.state = RoundManager.State.ROUND
	RoundManager.to_spawn = 3
	RoundManager.round_total = 3
	var targets: Array[Zombie] = []
	for point: Vector3 in [Vector3(-7.6, 0, -7), Vector3(10, 0, -6.55), Vector3(10, 0, -7.45)]:
		var spec := RoundManager.take_spawn()
		spec["health"] = 500.0 if targets.is_empty() else 5000.0
		var z := dir.activate_reserved(spec, point)
		if z == null:
			break
		z._enter(Zombie.State.CHASE)
		z.global_position = point
		z.velocity = Vector3.ZERO
		z.set_physics_process(false)
		targets.append(z)
	_check(targets.size() == 3 and RoundManager.remaining() == 3 and dir.living_count() == 3, "three live road targets, none queued")
	if targets.size() == 3:
		var victim := targets[0]
		var initial_hits := m.tramples
		var initial_hp := victim.hp
		_place(m, Vector3(-10, 0, -7), -90.0, 3.0)
		m.input_override = Vector3.ZERO
		for i: int in 30:
			m.speed = 3.0
			await get_tree().physics_frame
			if m.tramples > initial_hits:
				break
		var loss := initial_hp - victim.hp
		_check(m.tramples == initial_hits + 1 and victim.is_active() and loss > 0.0 and loss < initial_hp * 0.2,
			"slow contact deals minor damage immediately (%.1f of %.1f HP)" % [loss, initial_hp])
		_check(victim.state == Zombie.State.STAGGER and victim.is_pushed(), "the bump staggers and pushes the zombie")
		_check(m.speed < 2.9 and m.speed > 0.0, "bump slows the bike (3.0 -> %.2f m/s)" % m.speed)
		await _frames(4)
		_check(m.tramples == initial_hits + 1 and is_equal_approx(initial_hp - victim.hp, loss), "same contact cannot repeatedly deal damage")

		# Keep the bumped zombie alive so end-of-round awards cannot mask a missing kill payout.
		var alive := RoundManager.alive
		var left := RoundManager.remaining()
		var score := Economy.get_scrip(_p.player_id)
		var reward := Economy.kill_value(&"torso", false, GLData.table("economy"))
		var hits := m.tramples
		_place(m, Vector3(7.5, 0, -7), -90.0, 15.5)
		var before_speed := m.speed
		for i: int in 16:
			before_speed = m.speed
			await get_tree().physics_frame
			if m.tramples > hits:
				break
		var earned := Economy.get_scrip(_p.player_id) - score
		_check(before_speed >= 14.0 and m.tramples == hits + 2 and not targets[1].is_active() and not targets[2].is_active(),
			"one fast pass kills both 5000 HP targets on contact (%d hits)" % (m.tramples - hits))
		_check(earned == 2 * reward, "rider gets both normal kill rewards (+%d Scrip)" % earned)
		_check(dir.living_count() == 1 and RoundManager.alive == alive - 2 and RoundManager.remaining() == left - 2,
			"road kills remove two real actors from the wave and HUD count")
		var keep := 1.0 - float(MotorcycleRules.block("trample")["slow"])
		_check(absf(m.speed - before_speed * keep * keep) < 0.2, "each impact costs speed (%.2f -> %.2f m/s)" % [before_speed, m.speed])
		# Leave and return after the contact cooldown. The last hit must end
		# this real wave without a cleanup kill, including the HUD source.
		_place(m, Vector3(-10, 0, -7), -90.0)
		await _secs(float(MotorcycleRules.block("trample")["cooldown"]) + 0.1)
		var endings := [0]
		var on_end := func(_round: int) -> void: endings[0] += 1
		GLBus.round_ended.connect(on_end)
		m.speed = 15.5
		await _frames(16)
		GLBus.round_ended.disconnect(on_end)
		_check(not victim.is_active() and dir.living_count() == 0 and RoundManager.remaining() == 0,
			"return pass kills the staggered survivor and clears the HUD count")
		_check(endings[0] == 1 and RoundManager.state == RoundManager.State.BREAK,
			"final road kill ends the wave exactly once")
	for z: Zombie in targets:
		z.set_physics_process(true)
	dir.kill_all(true)
	RoundManager.stop()
	dir.set_physics_process(true)


func _check_repair(m: Motorcycle, fast_damage: float) -> void:
	# Reuse the same open road for controlled impacts, away from the drums.
	_place(m, Vector3(-4.0, 0, -7.0), -90.0)
	await _frames(4)
	var hud := (_map as MapRoot).hud
	_check(hud._bike_bar.is_visible_in_tree() and is_equal_approx(hud._bike_bar.value, m.health / m.max_health), "rider sees current frame health")
	var before := m.health
	var request := ["Motorcycles/Krad", "net_by_crash", [8.5]]
	Net.session.on_quest_request(999, &"call", request)
	_check(m.health == before, "unrelated player cannot damage the bike")
	Net.session.on_quest_request(_p.player_id, &"call", request)
	var slow_damage := before - m.health
	_check(slow_damage > 0.0 and slow_damage < fast_damage,
		"gentler impact costs less health (%.1f vs %.1f)" % [slow_damage, fast_damage])
	await _secs(1.0)
	var previous_ejections := m.forced_off
	m.health = 1.0
	m._crash(19.0)
	await _frames(5)
	_check(is_zero_approx(m.health) and is_zero_approx(m.speed) and m.mode == Motorcycle.Mode.PARKED,
		"zero health disables the motorcycle and stops it")
	_check(m.forced_off == previous_ejections + 1 and m.rider == null and _p.carry == null and _p.is_alive(),
		"breakdown safely releases the rider")
	_check(not hud._bike_bar.is_visible_in_tree(), "frame meter hides on foot")
	_check(not m.engine_running() and not m.lamp_on(), "disabled bike has no engine or lamp")
	var prompt := m.use.get_prompt(_p)
	_check(not m.use.can_interact(_p) and prompt.to_lower().contains("garage"),
		"disabled motorcycle directs the rider to the garage (%s)" % prompt)
	var scrip := Economy.get_scrip(_p.player_id)
	var wreck := m.global_position
	_p.use_interactable(m.use)
	await _frames(2)
	_check(is_zero_approx(m.health) and m.global_position.distance_to(wreck) < 0.2 and _p.carry == null,
		"direct field use cannot repair or mount a disabled bike")
	var garage := _map.get_node("Motorcycles/Garage") as Interactable
	_check(not garage.can_interact(_p), "garage unavailable from the crash site")
	_p.use_interactable(garage)
	await _frames(2)
	_check(is_zero_approx(m.health) and m.global_position.distance_to(wreck) < 0.2,
		"a distant garage request cannot recover the bike")
	_p.global_position = garage.to_global(Vector3(0, 0.08, 1.9))
	_p.velocity = Vector3.ZERO
	_p.rotation.y = garage.global_rotation.y
	_p.reset_physics_interpolation()
	await _frames(8)
	var repair_s := float(MotorcycleRules.block("crash")["repair_s"])
	prompt = garage.get_prompt(_p)
	_check(_p.carry == null and _p.global_position.distance_to(garage.global_position) <= 2.0 and garage.can_interact(_p)
		and prompt.to_lower().contains("repair") and is_equal_approx(garage.hold_time(_p), repair_s)
		and prompt.contains("[%s]" % Interactable.prompt_key(&"interact"))
		and prompt.contains("%.1fs" % repair_s),
		"garage offers the configured %.1f s repair on foot (%s)" % [repair_s, prompt])
	_p.set_look_pitch(0.0)
	Input.action_press(&"interact")
	await _secs(repair_s * 0.5)
	_check(_p.interact_target == garage and _p.interact_progress > 0.0 and is_zero_approx(m.health),
		"half a hold is insufficient for a tow")
	Input.action_release(&"interact")
	await _frames(2)
	_check(is_zero_approx(_p.interact_progress) and is_zero_approx(m.health), "letting go cancels the tow")
	Input.action_press(&"interact")
	await _secs(repair_s + 0.15)
	Input.action_release(&"interact")
	await _frames(2)
	_check(is_equal_approx(m.health, m.max_health) and Economy.get_scrip(_p.player_id) == scrip,
		"repair restores all vehicle health for free")
	_check(m.global_position.distance_to(m.home_pos) < 0.2 and m.rider == null and _p.carry == null,
		"garage returns the repaired bike to its original stand without mounting")
	_p.global_position = Transform3D(Basis(Vector3.UP, m.home_yaw), m.home_pos) * Vector3(-1.2, 0.05, 0.1)
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	await _frames(4)
	_check(m.mode == Motorcycle.Mode.PARKED and _p.carry == null and m.use.get_prompt(_p).contains("ride the Krad"),
		"repair leaves the bike parked and restores the ride prompt")
	_p.use_interactable(m.use)
	await _secs(float(MotorcycleRules.block("ride")["mount_s"]) + 0.3)
	_check(m.seated() and m.rider == _p and _p.carry == m and m.engine_running(), "the repaired bike mounts and runs normally")


func _run() -> void:
	GameState.character_id = &"dutch"
	GameState.bot_count = 1
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(20)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	var dir: ZombieDirector = _map.get("director") as ZombieDirector
	var rescues0: int = BoundsGuard.rescues_total
	var r: Dictionary = MotorcycleRules.block("ride")

	# ---- it is there, on its stand in front of the inn
	var bikes: Array = get_tree().get_nodes_in_group(&"motorcycles")
	_check(bikes.size() == 1, "map00: one motorcycle in the scene (%d)" % bikes.size())
	if bikes.is_empty():
		_finish()
		return
	var m: Motorcycle = bikes[0] as Motorcycle
	_check(is_equal_approx(m.max_health, 100.0) and is_equal_approx(m.health, m.max_health), "the motorcycle starts with 100 health")
	_check(m.name == "Krad" and m.mode == Motorcycle.Mode.PARKED, "it stands parked (%s, mode %d)" % [m.name, m.mode])
	_check(_zone(m.global_position) == &"GROUNDS", "it stands on the grounds (%s)" % str(_zone(m.global_position)))
	_check(absf(m.global_position.y) < 0.15 and m.is_on_floor(), "its wheels are on the ground (y %.2f)" % m.global_position.y)
	_check(m.global_position.distance_to(Vector3(20.0, 0.0, 0.0)) < 12.0 and m.global_position.z < 0.0, "in front of the inn, by the front door (%.1f m)" % m.global_position.distance_to(Vector3(20.0, 0.0, 0.0)))
	_check((m.collision_layer & (Zombie.LAYER_WORLD | Zombie.LAYER_PLAYER | Zombie.LAYER_ZBODY | Zombie.LAYER_DOOR | Hitbox.LAYER_HITBOX)) == 0, "zombies and shots pass it (layer %d)" % m.collision_layer)
	_check((m.collision_layer & Player.MASK_MOVE) != 0, "players are stopped by it")
	_check(m.vis != null and m.vis.get_child_count() >= 4 and m.front_wheel != null and m.rear_wheel != null, "the model is built (%d parts)" % m.vis.get_child_count())
	_check(not m.lamp_on() and not m.engine_running(), "parked: the lamp is dark, the engine off")
	var space: PhysicsDirectSpaceState3D = _p.get_world_3d().direct_space_state
	var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(1.2, 1.6, 2.6)
	sq.shape = bs
	sq.transform = Transform3D(m.global_basis, m.global_position + Vector3.UP * 0.9)
	sq.collision_mask = 1 | (1 << 5) | (1 << 8)
	sq.exclude = [m.get_rid()]
	_check(space.intersect_shape(sq, 4).is_empty(), "nothing solid round it where it stands")

	# ---- bots never ride
	GameState.open_zone(&"GROUNDS")
	GameState.open_zone(&"YARD")
	var bot: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).is_bot:
			bot = n as Player
	_check(bot != null, "a squad bot is in the match")
	if bot != null:
		_check(not m.can_use(bot) and not m.use.can_interact(bot), "a bot may not get on")
		var in_bot_groups: bool = false
		for g: StringName in [&"doors", &"power_switch", &"buildable_parts", &"ladders", &"ziplines", &"wall_buys", &"perk_machines", &"crate_spots", &"ammo_boxes"]:
			if m.is_in_group(g) or m.use.is_in_group(g):
				in_bot_groups = true
		_check(not in_bot_groups, "it is in none of the groups the bots shop or interact from")
		# (the bot is held still in the yard from here: the rides below must not meet it on the road)
		bot.process_mode = Node.PROCESS_MODE_DISABLED
		bot.global_position = Vector3(30.0, 0.05, 42.0)

	# ---- getting on
	_p.global_position = Transform3D(Basis(Vector3.UP, m.rotation.y), m.global_position) * Vector3(-1.2, 0.05, 0.1)
	_p.rotation.y = m.rotation.y - PI * 0.5
	_p.velocity = Vector3.ZERO
	await _frames(4)
	_check(m.use.can_interact(_p) and m.use.get_prompt(_p).contains("ride the Krad"), "usable from beside it (\"%s\")" % m.use.get_prompt(_p))
	_p.use_interactable(m.use)
	await _frames(2)
	_check(m.rider == _p and m.mode == Motorcycle.Mode.MOUNTING and _p.carry == m, "Use starts the mount: the body is carried")
	_check(bot == null or (not m.use.can_interact(bot) and m.use.get_prompt(bot) == ""), "one rider: nobody else is offered it")
	await _secs(float(r["mount_s"]) + 0.3)
	_check(m.mode == Motorcycle.Mode.RIDDEN and m.seated(), "the swing ends in the saddle")
	var eye: float = _p.global_position.y + Player.EYE_STAND
	_check(eye > 1.45 and eye < 1.9, "the rider's eye is at a seated rider's height (%.2f m)" % eye)
	_check(Vector2(_p.global_position.x - m.global_position.x, _p.global_position.z - m.global_position.z).length() < 0.6, "the rider sits on it")
	_check(m.lamp_on() and m.engine_running(), "the engine runs and the headlamp is lit")
	_check(not m.headlight.shadow_enabled, "the headlamp casts no shadow (the owner's frame time)")
	await _frames(6)
	_check(_p.carry_fire and _p.weapons.hands_mode == &"", "standing, the gun is up and may fire (carry_fire %s, hands \"%s\")" % [str(_p.carry_fire), _p.weapons.hands_mode])

	# ---- the crossroads road, east: the throttle, the boost
	_place(m, Vector3(-12.0, 0, -7.0), -90.0)
	await _frames(3)
	var gallop: float = float(HorseRules.block("ride")["gallop_speed"])
	var a: Array = await _ride(m, 0.0, 1.0, false, 3.0)
	_check(float(a[0]) > gallop * 1.2, "three seconds of throttle: %.1f m/s (the horse gallops at %.1f)" % [float(a[0]), gallop])
	_check(int(a[2]) == 0, "it stayed on the road (%d frames off the grounds, now %s)" % [int(a[2]), str(m.global_position.snapped(Vector3.ONE * 0.1))])
	_check(not _p.carry_fire and _p.weapons.hands_mode == &"climb", "at speed, the gun idle, both hands are on the bars (carry_fire %s, hands \"%s\")" % [str(_p.carry_fire), _p.weapons.hands_mode])
	var g: Array[Vector3] = m.grips()
	_check(g[0].distance_to(g[1]) > 0.5 and g[0].y > m.global_position.y + 0.9, "the grips are where the bars are (%.2f m apart)" % g[0].distance_to(g[1]))
	_check(_p.carry_fov > 1.0, "the view opens with the speed (+%.1f deg)" % _p.carry_fov)
	var sp0: float = m.speed
	var a2: Array = await _ride(m, 0.0, 1.0, true, 1.5)
	_check(float(a2[0]) > float(r["top_speed"]) + 1.0 and float(a2[0]) > sp0, "the boost: %.1f m/s (top %.1f)" % [float(a2[0]), float(r["top_speed"])])
	_check(int(a2[2]) == 0, "still on the road (x %.1f)" % m.global_position.x)
	var spin0: float = m.rear_wheel.rotation.x
	m.speed = 10.0
	await get_tree().process_frame
	await get_tree().process_frame   # (the signal comes before the nodes' _process: one frame later it has run)
	_check(m.rear_wheel.rotation.x != spin0, "the wheels spin")
	# the weapon at speed: the gun comes up, the cone opens, a shot leaves it
	_place(m, Vector3(-12.0, 0, -7.0), -90.0, 14.0)
	m.input_override = Vector3(0, 1, 0)
	m.weapon_override = true
	await _frames(3)
	_check(_p.carry_fire and _p.weapons.hands_mode == &"", "the weapon wanted at speed: the gun comes up (carry_fire %s)" % str(_p.carry_fire))
	await _secs(0.5)
	_check(_p.carry_spread > 1.0, "the speed opens the cone (+%.2f deg at %.1f m/s)" % [_p.carry_spread, m.speed])
	var w: WeaponInstance = _p.weapons.current()
	var mag0: int = w.mag
	var shots: int = 0
	for i: int in 30:
		await get_tree().physics_frame
		if i % 8 == 0:
			var before: int = w.mag
			_p.weapons.tick(1.0 / 60.0, {"fire_pressed": true, "fire_held": true, "sprinting": false, "fire_block": not _p.carry_fire})
			if w.mag < before:
				shots += 1
	_check(shots >= 2, "shots leave the gun at speed (%d, mag %d -> %d)" % [shots, mag0, w.mag])
	m.weapon_override = null
	# the brake, then rolling back
	m.input_override = Vector3(0, -1, 0)
	await _secs(1.4)
	_check(absf(m.speed) < 1.0, "back brakes it to a stop (%.2f m/s)" % m.speed)
	await _secs(1.5)
	_check(m.speed < -0.5, "held, it rolls back (%.2f m/s)" % m.speed)
	m.input_override = Vector3.ZERO
	await _frames(30)

	# ---- a tight loop in the west field at 6 m/s: it turns, it leans, the view goes round with it
	_place(m, Vector3(-12.0, 0, 13.0), 90.0)
	await _frames(3)
	var view0: float = wrapf(_p.rotation.y - m.rotation.y, -PI, PI)
	var lean_max: float = 0.0
	m.input_override = Vector3(1.0, 0.0, 0.0)
	var turned: float = 0.0
	var prev: float = m.rotation.y
	var off: int = 0
	for i: int in 240:
		m.speed = 6.0
		await get_tree().physics_frame
		turned += absf(wrapf(m.rotation.y - prev, -PI, PI))
		prev = m.rotation.y
		lean_max = maxf(lean_max, m.lean)
		var pos: Vector3 = m.global_position
		if pos.x < -19.0 or pos.x > -5.0 or pos.z < 2.0 or pos.z > 20.0:
			off += 1
	m.input_override = Vector3.ZERO
	m.speed = 0.0
	_check(turned > TAU * 0.9, "it turned a full circle in the field (%.0f deg)" % rad_to_deg(turned))
	_check(off == 0, "inside a 12 m wide strip (%d frames out)" % off)
	_check(lean_max > deg_to_rad(15.0), "leaning into the turn (%.0f deg)" % rad_to_deg(lean_max))
	_check(absf(wrapf(_p.rotation.y - m.rotation.y, -PI, PI) - view0) < 0.3, "the rider's view turns with it")
	_check(m.refusals == 0 and m.crashes == 0, "nothing refused or hit on the way (%d, %d)" % [m.refusals, m.crashes])

	# ---- the open gate admits a rider
	var gate: Node = _map.get_node_or_null("Gameplay/Door_Gate")
	if gate != null and gate.has_method("open"):
		gate.call("open", 0)
	await _secs(1.5)
	_place(m, Vector3(18.0, 0, 55.0), 0.0)
	var b: Array = await _ride(m, 0.0, 0.6, false, 2.15)
	_check(m.global_position.z < 47.8 and _zone(m.global_position) == &"YARD", "through the open gate into the yard (z %.2f)" % m.global_position.z)
	# ---- a crash: the drums in the east field at speed
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(47.0, 0.5, 56.0), Vector3(47.0, 0.5, 40.0), 1))
	_check(not hit.is_empty(), "the drums stand in the east field (%s)" % str(hit.get("position", "nothing")))
	_place(m, Vector3(47.0, 0, 56.0), 0.0, 14.0)
	var cr0: int = m.crashes + m.refusals
	var health_before := m.health
	b = await _ride(m, 0.0, 1.0, false, 1.5)
	var fast_damage := health_before - m.health
	_check(fast_damage > 0.0 and m.health > 0.0, "collision with drums damages the motorcycle (%.1f -> %.1f)" % [health_before, m.health])
	_check(m.crashes + m.refusals > cr0 and absf(m.speed) < 1.0, "it stops dead against them (%d crashes, %.1f m/s)" % [m.crashes, m.speed])
	_check(not hit.is_empty() and m.global_position.z > (hit["position"] as Vector3).z, "and does not pass through (z %.1f)" % m.global_position.z)
	_check(BoundsGuard.rescues_total == rescues0, "the bounds guard never had to bring the rider back (%d)" % (BoundsGuard.rescues_total - rescues0))

	await _road_hits(m, dir)
	m.input_override = Vector3(0, -1, 0)
	await _secs(1.5)
	m.input_override = Vector3.ZERO
	await _check_repair(m, fast_damage)

	# ---- getting off
	_place(m, Vector3(-4.0, 0, -7.0), -90.0)
	await _frames(4)
	m.dismount_wanted = true
	await _secs(float(r["dismount_s"]) + 0.5)
	_check(m.rider == null and _p.carry == null and m.mode == Motorcycle.Mode.PARKED, "Use / jump again: the rider gets off, it stands parked")
	var dd: float = Vector2(_p.global_position.x - m.global_position.x, _p.global_position.z - m.global_position.z).length()
	_check(dd > 0.7 and dd < 2.2 and _p.global_position.y < 0.4, "set down on the ground beside it (%.2f m away)" % dd)
	_check(_on_nav(_p.global_position), "the spot is on the navmesh")
	_check(_p.weapons.hands_mode == &"" and not _p.carry_fire, "the gun is back, the saddle's fire rule is off")
	_check(not m.engine_running() and not m.lamp_on(), "the engine stops, the lamp goes dark")
	_p.set("_lunge_t", 0.0)
	await _frames(20)
	_check(_p.is_physics_processing(), "the player moves again")

	# ---- a peer that does not move it: it stays under the remote rider's body
	if bot != null:
		bot.global_position = m.seat_feet()
		m.net_mount(bot.player_id, m.global_position, m.rotation.y)
		await _secs(float(r["mount_s"]) + 0.3)
		_check(m.rider == bot and m.mode == Motorcycle.Mode.RIDDEN and bot.carry == null and not m.simulates(), "a remote rider: this peer does not move it or carry the body")
		# the remote body (as the network moves it) rides east along the road and bears left
		var worst: float = 0.0
		var moved: Vector3 = m.global_position
		for i: int in 90:
			var hdg: float = -PI * 0.5 + 0.6 * float(i) / 90.0
			bot.velocity = Vector3(-sin(hdg), 0, -cos(hdg)) * 8.0
			bot.global_position += bot.velocity / 60.0
			await get_tree().physics_frame
			if i > 0:   # (the first move is made before this step's physics: the machine follows it in the next)
				worst = maxf(worst, m.seat_feet().distance_to(bot.global_position))
		_check(m.global_position.distance_to(moved) > 8.0, "it went with the body (%.1f m)" % m.global_position.distance_to(moved))
		_check(worst < 0.05, "it stays under the remote rider's body (worst %.3f m)" % worst)
		_check(m.speed > 5.0 and m.lean != 0.0, "and its picture rides: %.1f m/s, leaning %.0f deg" % [m.speed, rad_to_deg(m.lean)])
		bot.velocity = Vector3.ZERO
		m.net_dismount(m.global_position, m.rotation.y)
		await _secs(float(r["dismount_s"]) + 0.3)
		_check(m.rider == null and m.mode == Motorcycle.Mode.PARKED, "the host's dismount frees the saddle")

	# ---- left alone, far from its stand: with a player near it stays, with nobody near it goes back
	_place(m, Vector3(-12.0, 0, 10.0), 0.0)
	m.set("_idle", 999.0)
	_p.global_position = Vector3(-10.0, 0.05, 10.0)
	_p.velocity = Vector3.ZERO
	if bot != null:
		bot.global_position = Vector3(30.0, 0.05, 42.0)
	await _secs(1.2)
	_check(m.parked_back == 1 and m.global_position.distance_to(Vector3(-12.0, 0, 10.0)) < 0.3, "with a player beside it, it stays where it was left")
	_p.global_position = Vector3(18.0, 0.05, 40.0)   # (the yard, far off)
	_p.velocity = Vector3.ZERO
	await _secs(1.2)
	_check(m.parked_back == 2 and m.global_position.distance_to(m.home_pos) < 0.2 and absf(wrapf(m.rotation.y - m.home_yaw, -PI, PI)) < 0.01, "with nobody near, it is back on its stand (%s)" % str(m.global_position.snapped(Vector3.ONE * 0.1)))

	# ---- a rider can be hit, and is put off when downed (last: the squad's bleed-out starts)
	_p.global_position = Transform3D(Basis(Vector3.UP, m.rotation.y), m.global_position) * Vector3(-1.2, 0.05, 0.1)
	_p.velocity = Vector3.ZERO
	await _frames(4)
	_p.use_interactable(m.use)
	await _secs(float(r["mount_s"]) + 0.4)
	_check(m.rider == _p and m.seated(), "on again")
	GameState.god_mode = false
	var forced_before := m.forced_off
	var hp1: float = _p.hp
	_p.take_hit(20.0, null)
	_check(_p.hp < hp1, "a rider can be hit (%.0f -> %.0f)" % [hp1, _p.hp])
	_p.take_hit(9999.0, null)
	await _frames(6)
	_check(_p.downed, "the rider goes down in the saddle")
	_check(m.rider == null and _p.carry == null and m.forced_off == forced_before + 1, "and is put off (rider %s, carry %s)" % [str(m.rider), str(_p.carry)])
	_check(_p.global_position.y < 0.6, "the body is left on the ground beside it (y %.2f)" % _p.global_position.y)
	GameState.god_mode = true
	_finish()


func _finish() -> void:
	print("[krad] RESULT %s (%d checks, %d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _checks, _fails.size()])
	for f: String in _fails:
		print("[krad]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
