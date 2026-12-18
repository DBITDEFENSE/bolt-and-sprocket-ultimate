extends Node3D
## One Front, two coupled ore cars. Host validates every ticket. Structured
## world flags also restore an in-progress crossing to a reconnecting rider.
const FLAG := &"front_train"
const Art := preload("res://gravelight/world/front_train_art.gd")
const Raid := preload("res://gravelight/world/front_train_raid.gd")
const SEATS := 4

var map: MapRoot
# Surface and underground services have separate departures and tickets.
var flag_key: StringName = FLAG
var ticket_key: StringName = &"mine_train"
var link: Dictionary
var cfg: Dictionary
var platforms: Array[Vector3] = []
var terminals: Array[Interactable] = []
var path := Curve3D.new()
var art := Art.new()
var raid := Raid.new()
var dock := 0
var state := &"idle"
var elapsed := 0.0
var riders: Array[int] = []
var _aboard := {}
var _exits := {}
var _sync := 0.0
var _serial := 0
var _rumble: AudioStreamPlayer3D
var _last_distance := 0.0

class Terminal extends Interactable:
	var train
	var side: int

	func get_prompt(p: Player) -> String:
		return train.prompt(self, p)

	func can_interact(p: Player) -> bool:
		return train.can_use(self, p)

	func interact(p: Player) -> void:
		train.request(self, p)


static func build(root: Node3D, cfg_link: Dictionary) -> Node3D:
	var train := new()
	train.name = "FrontTrain"
	train.map = root as MapRoot
	train.link = cfg_link
	train.cfg = GLData.load_json("res://data/gravelight/front_train.json")
	root.add_child(train)
	train.install()
	return train


static func curve(points: Array) -> Curve3D:
	var track := Curve3D.new()
	track.bake_interval = 0.35
	var knots: Array[Vector3] = []
	for p: Array in points:
		knots.append(Vector3(p[0], p[1], p[2]))
	for i in knots.size():
		var a := knots[maxi(0, i - 1)]
		var b := knots[mini(i + 1, knots.size() - 1)]
		var tangent := (b - a).normalized()
		track.add_point(knots[i], -tangent * a.distance_to(knots[i]) / 3.0, tangent * b.distance_to(knots[i]) / 3.0)
	return track


func install() -> void:
	add_to_group(&"front_train")
	add_to_group(&"play_space")
	process_physics_priority = -1
	path = curve(link.points)
	for i in 2:
		var point := path.get_point_position(0 if i == 0 else path.point_count - 1)
		var off: Array = cfg.platform_offsets[i]
		var at := point + Vector3(off[0], off[1], off[2])
		platforms.append(at)
		var t := Terminal.new()
		t.name = "Galleries" if i == 0 else "Chapel"
		t.side = i
		t.train = self
		t.position = at + Vector3.RIGHT * (1.3 if i == 0 else -1.6)
		t.rotation.y = PI * 0.5 if i == 0 else -PI * 0.5
		t.interact_size = Vector3(2.6, 2.1, 0.8)
		t.interact_offset = Vector3.UP * 1.2
		art.station(t, cfg.names[1 - i])
		add_child(t)
		terminals.append(t)
	art.build(self)
	raid.train = self
	_rumble = AudioDirector.make_loop_3d("ore_cart_rumble", art.cars[0])
	_update_cars()
	if Net.is_authority():
		_publish()
	else:
		_read_host()


## The moving cars have no nav polygons. Host-assigned seats also cover remote
## proxies, whose local carry state belongs to their owning client.
func play_space_has(p: Player) -> bool:
	return state in [&"boarding", &"ride"] and p.player_id in riders


func unlocked() -> bool:
	for key: String in link.requires:
		if key == "power":
			if not GameState.power_on:
				return false
		elif not GameState.is_zone_open(StringName(key)):
			return false
	return true


func can_use(t: Terminal, p: Player) -> bool:
	if not is_instance_valid(p) or not p.is_alive() or p.downed or not p.can_be_caught() or not unlocked():
		return false
	if p.global_position.distance_to(t.global_position) > 3.25 or p.player_id in riders:
		return false
	return state == &"idle" or (state == &"boarding" and t.side == dock and riders.size() < SEATS)


func seconds() -> float:
	match state:
		&"boarding": return float(cfg.boarding_s)
		&"ride": return float(link.duration)
		&"call": return float(cfg.call_s)
		&"cooldown": return float(link.cooldown)
	return 0.0


func prompt(t: Terminal, p: Player) -> String:
	if not unlocked():
		return "Mine railway  /  Restore power and open Salt Chapel"
	var key := Interactable.prompt_key(&"interact")
	var left := maxi(0, ceili(seconds() - elapsed))
	if state == &"boarding" and t.side == dock:
		if p.player_id in riders or riders.size() == SEATS:
			return "Train leaves in %d s   •   %d/%d aboard" % [left, riders.size(), SEATS]
		return "Hold [%s] to board   •   Paid   •   %d s" % [key, left]
	if state != &"idle":
		return "Mine train   •   %s in %d s" % ["Ready" if state == &"cooldown" else "Arrives", left]
	if t.side != dock:
		return "Hold [%s] to call the mine train   •   Free" % key
	return "Hold [%s] to travel to %s   •   %s Scrip per train" % [key, cfg.names[1 - dock], t.price_str(p, int(link.cost))]


func request(t: Terminal, p: Player) -> void:
	if not Net.is_authority() or not can_use(t, p):
		return
	if t.side != dock:
		_set_state(&"call")
		return
	if state == &"idle":
		if not t.try_purchase(p, ticket_key, int(link.cost)):
			return
		_exits.clear()
		riders.append(p.player_id)
		_set_state(&"boarding")
	else:
		riders.append(p.player_id)
		_publish()
	_seat_riders()


func _set_state(next: StringName) -> void:
	state = next
	elapsed = 0.0
	_present()
	_publish()


func _present() -> void:
	art.signal_state(dock, state)
	if state in [&"call", &"ride"]:
		AudioDirector.play_3d("cart_bell", platforms[dock] + Vector3.UP)
		if _rumble != null:
			_rumble.play()
	elif state == &"cooldown" or state == &"idle":
		if _rumble != null and _rumble.playing:
			_rumble.stop()
			AudioDirector.play_3d("cart_bell", platforms[dock] + Vector3.UP)
	elif state == &"boarding":
		AudioDirector.play_3d("cart_bell", platforms[dock] + Vector3.UP)


func _publish() -> void:
	_serial += 1
	_sync = float(cfg.sync_s)
	GameState.flags[flag_key] = {"n":_serial, "d":dock, "s":state, "t":elapsed, "p":riders.duplicate(), "x":_exits.duplicate()}


func _read_host() -> void:
	var data: Dictionary = GameState.flags.get(flag_key, {})
	if data.is_empty() or int(data.n) <= _serial:
		return
	_serial = int(data.n)
	var changed := state != StringName(data.s) or dock != int(data.d)
	dock = int(data.d)
	state = StringName(data.s)
	elapsed = float(data.t)
	riders.assign(data.p)
	_exits = data.get("x", {})
	if changed:
		_present()
		if state != &"ride" and state != &"boarding":
			_release()
		_update_cars()


func _physics_process(dt: float) -> void:
	if not Net.is_authority():
		_read_host()
	if state == &"idle":
		return
	elapsed = minf(seconds(), elapsed + dt)
	if state == &"boarding":
		_seat_riders()
	elif state == &"ride" or state == &"call":
		_update_cars()
		if state == &"ride":
			_seat_riders()
			if Net.is_authority():
				raid.tick(dt)
	if not Net.is_authority():
		return
	if state == &"boarding":
		_invite_bots()
	if elapsed >= seconds():
		match state:
			&"boarding":
				raid.start()
				_set_state(&"ride")
				_update_cars()
				_seat_riders()
			&"ride", &"call":
				var paid := state == &"ride"
				raid.finish()
				dock = 1 - dock
				_plan_exits()
				_release()
				riders.clear()
				_set_state(&"cooldown" if paid else &"idle")
			&"cooldown":
				_set_state(&"idle")
	_sync -= dt
	if _sync <= 0.0 and Net.replicating() and state != &"idle":
		_publish()


func _invite_bots() -> void:
	if map.squad == null:
		return
	for b: BotBrain in map.squad.brains:
		var bot := b.player
		if not is_instance_valid(bot) or bot.player_id in riders or riders.size() >= SEATS or not bot.is_bot:
			continue
		var leader := b.squad.leader_for(b)
		if leader == null or leader.player_id not in riders or not bot.can_be_caught() or bot.downed:
			continue
		var d := bot.global_position.distance_to(platforms[dock])
		if d <= float(cfg.bot_board_m) and absf(bot.global_position.y - platforms[dock].y) < 1.4:
			riders.append(bot.player_id)
			bot.remove_meta(&"front_board")
			_seat_riders()
			_publish()
		elif d < float(cfg.bot_call_m):
			bot.set_meta(&"front_board", self)


func _update_cars() -> void:
	var length := path.get_baked_length()
	var u := 0.0
	if state == &"ride" or state == &"call":
		u = smoothstep(0.0, seconds(), elapsed)
	var centre := lerpf(float(cfg.clearance_m), length - float(cfg.clearance_m), u if dock == 0 else 1.0 - u)
	for i in 2:
		var at := centre + (0.5 - i) * float(cfg.car_spacing_m)
		art.cars[i].transform = Art.pose(path, at)
	art.turn_axles(centre - _last_distance)
	_last_distance = centre


func seat_position(i: int) -> Vector3:
	var car: Node3D = art.cars[i / 2]
	return car.to_global(Vector3(0.0, cfg.deck_m, 0.5 if i % 2 == 0 else -0.5))


func _seat_riders() -> void:
	for i in riders.size():
		var pid := riders[i]
		var p := map.players.get(pid) as Player
		if not is_instance_valid(p) or p.spectating or (not p.is_local and not p.is_bot):
			continue
		var car: Node3D = art.cars[i / 2]
		var at := seat_position(i)
		if _aboard.get(pid) != p:
			p.begin_carry(self)
			p.carry_fire = true
			p.rotation.y = atan2(-car.basis.x.x, -car.basis.x.z) + (PI if dock == 1 else 0.0)
			p.global_position = at
			p.reset_physics_interpolation()
			_aboard[pid] = p
		p.global_position = at


## Reserve all landing spots together on the host. Independently probing on
## each client would place the entire squad in the same free capsule.
func _plan_exits() -> void:
	_exits.clear()
	for pid in riders:
		var p := map.players.get(pid) as Player
		if is_instance_valid(p) and not p.spectating:
			_exits[pid] = _exit_spot(p)


func _release() -> void:
	for pid: int in _aboard:
		var p := _aboard[pid] as Player
		if is_instance_valid(p) and (p.carry == self or (p.downed and p.carry == null)):
			p.global_position = _exits[pid] if _exits.has(pid) else _exit_spot(p)
			p.end_carry(self)
			p.reset_physics_interpolation()
	_aboard.clear()


func _exit_spot(p: Player) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.height = 1.8
	body.radius = 0.36
	q.shape = body
	q.collision_mask = 1 | 2 | 4 | (1 << 8)
	q.exclude = [p.get_rid()]
	for x: float in [0.0, -1.0, 1.0, -2.0]:
		for z: float in [0.0, -1.15, 1.15, -2.1, 2.1]:
			var at := platforms[dock] + Vector3(x if dock == 0 else -x, 0, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, 1))
			if hit.is_empty():
				continue
			var foot: Vector3 = hit.position + Vector3.UP * 0.04
			var occupied := false
			for chosen: Vector3 in _exits.values():
				if chosen.distance_squared_to(foot) < 0.95 * 0.95:
					occupied = true
					break
			if occupied:
				continue
			q.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.9)
			if space.intersect_shape(q, 1).is_empty():
				return foot
	return platforms[dock] + Vector3.UP * 0.1
