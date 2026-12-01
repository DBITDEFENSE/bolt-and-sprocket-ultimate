extends Node
## T-355 (UPDATE 25 section 6): the body shield headless on a floor of its own with a real Player (its weapons, its
## take_hit) and the shared rules: grab a staggered risen with the shove key, absorb a swing from the front, fire the
## M1911 one-handed through it (the holder's own shot passes the held body and hits the zombie behind; a rifle is
## refused), throw it into two zombies (knockdowns), a break (no pay), a hit from behind (it drops, the hit lands).
## Then in the Gun Feel Gym (T-357's test_gym): the shove key grabs the dummy kept staggered, and the throw knocks
## down the idle dummy (Zombie.hold_still) standing behind it.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_body_shield.tscn

var _fails: PackedStringArray = []
var _notes: PackedStringArray = []
var _host: Node3D
var _dir: Node
var _p: Player


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile_shield.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print("[shield] %-70s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _zombie(at: Vector3, staggered: bool = false, hp: float = 3000.0) -> Zombie:
	var sp: ZombieSpawn = ZombieSpawn.new()
	sp.kind = &"ground"
	_host.add_child(sp)
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": hp, "variant": "soldier"}, sp, null)
	z.director = _dir
	z.global_position = at
	z._react_clip = str(GLData.table("anim")["clips"]["react"]["stagger"])
	z._react_len = 60.0 if staggered else 0.01
	z._enter(Zombie.State.STAGGER)
	if not staggered:
		z._react_clip = ""
		z._enter(Zombie.State.CHASE)
	z.set_physics_process(false)   # (the test moves them; no navmesh here)
	_dir.get("zs").append(z)
	return z


func _run() -> void:
	GameState.player_ids = [1]
	Economy.reset([1])
	GameState.phase = GameState.Phase.PLAYING
	RoundManager.current_round = 5
	_host = Node3D.new()
	add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.position = Vector3(0, -0.5, 0)
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node\nvar zs: Array = []\nfunc active_zombies() -> Array:\n\treturn zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and z.is_active())\nfunc free_count() -> int:\n\treturn 99\n"
	gs.reload()
	_dir = Node.new()
	_dir.set_script(gs)
	_dir.add_to_group(&"director")
	_host.add_child(_dir)
	_p = Player.new()
	_p.player_id = 1
	_p.bot_driven = true
	_host.add_child(_p)
	await _frames(5)
	_p.weapons.give_weapon(&"kar98k")
	await _frames(2)
	var st: CloseQuarters.State = CloseQuarters.state_of(_p)
	st.clock = 100.0
	# 1. the grab
	var held: Zombie = _zombie(Vector3(0, 0, -1.3), true)
	var behind_it: Zombie = _zombie(Vector3(0.0, 0, -4.0))
	await _frames(3)
	var got: StringName = CloseQuarters.press_local(_p, st)
	_check(got == &"grab" and held.state == Zombie.State.HELD, "the shove key on a staggered risen grabs it")
	_check(_p.weapons.carry_limited and _p.weapons.current() != null and WeaponHolder.carry_allows(_p.weapons.current()), "pistol only: the M1911 comes up (%s)" % (_p.weapons.current().id if _p.weapons.current() != null else "none"))
	_check(_p.weapons.offhand_busy(), "the left hand is asked for (set_offhand shield)")
	await _frames(3)
	_notes.append("held %.2f m in front at the holder's yaw" % held.global_position.distance_to(_p.global_position))
	# 2. absorb
	var hp0: float = _p.hp
	var front: Zombie = _zombie(Vector3(0.6, 0, -2.4))
	_p.take_hit(50.0, front)
	_check(_p.hp == hp0 and held.shield_frac() < 0.7, "a swing from the front lands on the shield (%.2f left)" % held.shield_frac())
	# 3. one-handed fire through the held body
	await _frames(3)
	var w: WeaponInstance = _p.weapons.current()
	var hits: Dictionary = {}
	var eye: Vector3 = _p.camera.global_position
	var aim: Vector3 = (behind_it.global_position + Vector3.UP * 1.3 - eye).normalized()
	_p.weapons.call("_trace", eye, aim, w, hits)
	_check(not hits.has(held) and hits.has(behind_it), "the holder's own shot passes the held body and hits the one behind")
	var rifle: WeaponInstance = _p.weapons.find_weapon_base(&"kar98k")
	_check(rifle != null and not WeaponHolder.carry_allows(rifle), "a rifle may not fire while holding")
	# 4. throw into the two in its line
	var c: Zombie = _zombie(Vector3(-0.2, 0, -3.2))
	var d: Zombie = _zombie(Vector3(0.3, 0, -3.9))
	behind_it.global_position = Vector3(5, 0, -4)
	await _frames(2)
	CloseQuarters.throw_local(_p)
	held.set_physics_process(true)
	await _frames(30)
	held.set_physics_process(false)   # (landed; no navmesh here to walk on)
	_check(c.state == Zombie.State.KNOCKDOWN and d.state == Zombie.State.KNOCKDOWN, "the throw knocks down the two behind it (%s, %s)" % [Zombie.State.keys()[c.state], Zombie.State.keys()[d.state]])
	_check(not CloseQuarters.holding(_p) and not _p.weapons.carry_limited, "the hand is free after the throw")
	# 5. the break: no pay
	st.clock += 100.0
	var h2: Zombie = _zombie(Vector3(1.0, 0, -1.0), true)
	_p.rotation.y = atan2(-1.0, 1.0)
	await _frames(2)
	got = CloseQuarters.press_local(_p, st)
	_check(got == &"grab", "a second grab after the cooldown")
	var scrip0: int = Economy.get_scrip(1)
	var f2: Zombie = _zombie(_p.global_position + (-_p.global_basis.z) * 2.5)
	for i: int in 4:
		if h2.state == Zombie.State.HELD:
			_p.take_hit(50.0, f2)
	_check(h2.state == Zombie.State.DEAD and Economy.get_scrip(1) == scrip0, "three swings break it: it dies in the arm, no pay")
	# 6. a hit from behind
	st.clock += 100.0
	_p.rotation.y = 0.0
	var h3: Zombie = _zombie(Vector3(-0.4, 0, -1.2), true)
	await _frames(2)
	got = CloseQuarters.press_local(_p, st)
	var back: Zombie = _zombie(Vector3(0, 0, 2.0))
	var hp1: float = _p.hp
	_p.take_hit(20.0, back)
	_check(got == &"grab" and h3.state == Zombie.State.STAGGER and _p.hp < hp1, "hit from behind: the body drops and the hit lands")
	_host.queue_free()
	await _frames(3)
	await _gym()
	for n: String in _notes:
		print("[shield] " + n)
	print("RESULT smoke_body_shield %s (%d checks failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _gym() -> void:
	var map: Node3D = (load("res://gravelight/maps/test_gym/test_gym.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	var g: GymDummies = null
	for i: int in 900:
		await get_tree().physics_frame
		g = get_tree().get_first_node_in_group(GymDummies.GROUP) as GymDummies
		if g != null and not g.is_pending() and g.dummy("idle") != null and g.dummy("stagger") != null and g.dummy("idle").hold_still:
			break
	var p: Player = (map as MapRoot).player if map is MapRoot else null
	_check(g != null and p != null and g.dummy("stagger") != null, "gym: the dummies are up")
	if g == null or p == null or g.dummy("stagger") == null:
		map.queue_free()
		get_tree().current_scene = self
		return
	var sz: Zombie = g.dummy("stagger")
	var idle: Zombie = g.dummy("idle")
	var st: CloseQuarters.State = CloseQuarters.state_of(p)
	var got: StringName = &""
	for i2: int in 240:
		p.global_position = sz.global_position + Vector3(0, 0.05, 1.2)
		p.rotation.y = 0.0
		st.grab_at = -1000.0
		st.shove_at = st.clock   # (no shove in between: only a grab counts here)
		await get_tree().physics_frame
		if sz.state == Zombie.State.STAGGER:
			got = CloseQuarters.press_local(p, st)
			if got == &"grab":
				break
	_check(got == &"grab" and sz.state == Zombie.State.HELD, "gym: the shove key grabs the dummy kept staggered (kit %s, may be a shield %s, last %s)" % [sz.kit_name(), BodyShield.can_shield(sz), got])
	if sz.state != Zombie.State.HELD:
		map.queue_free()
		get_tree().current_scene = self
		return
	idle.global_position = sz.global_position + Vector3(0, 0, -2.2)
	await _frames(5)
	CloseQuarters.throw_local(p)
	var down: bool = false
	for i3: int in 90:
		await get_tree().physics_frame
		if idle.state == Zombie.State.KNOCKDOWN:
			down = true
			break
	_check(down, "gym: the throw knocks the idle dummy down (%s)" % Zombie.State.keys()[idle.state])
	map.queue_free()
	get_tree().current_scene = self
	await _frames(5)
