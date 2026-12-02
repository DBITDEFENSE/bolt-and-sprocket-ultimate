extends GutTest
## UPDATE 27 section 1 (T-361): the takedown tests' world (a SubViewport of its own, a floor, a fake director, a
## Player whose own physics is off so the tests drive Takedowns.tick at the rate they choose, zombies that do not
## think on their own). The test_u27_takedown*.gd files extend it.

const PID: int = 1
const DT: float = 1.0 / 60.0

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn
var _dir: Node
var _round_before: int
var _phase_before: GameState.Phase
var _map_before: StringName


func before_each() -> void:
	seed(11)
	GLSettings.values["gore"] = "off"
	GLSettings.values["takedowns"] = "auto"
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["takedown_camera"] = "first_person"
	_round_before = RoundManager.current_round
	_phase_before = GameState.phase
	_map_before = GameState.map_id
	RoundManager.current_round = 5
	GameState.phase = GameState.Phase.PLAYING
	GameState.player_ids = [PID]
	GameState.map_id = &"test_u27"
	Takedowns.set_map_spots(&"test_u27", [])
	Economy.reset([PID])
	PerkManager.reset_match()
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"ground"
	_host.add_child(_spawn)
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node\nvar zs: Array = []\nfunc active_zombies() -> Array:\n\treturn zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and z.is_active())\nfunc free_count() -> int:\n\treturn 99\n"
	gs.reload()
	_dir = Node.new()
	_dir.set_script(gs)
	_dir.add_to_group(&"director")
	_host.add_child(_dir)
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	GameState.map_id = _map_before
	GLSettings.values["takedowns"] = "auto"
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["takedown_camera"] = "first_person"
	Takedowns.set_map_spots(&"", null)
	BodyShield.clear_all()


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


## A zombie at `at`; `facing_player` turns it toward the origin (else it faces -Z, away from a player at the origin).
func _zombie(at: Vector3, facing_player: bool = true, hp: float = 400.0, enemy: String = "ganger") -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": enemy, "tier": "walk", "health": hp, "variant": "soldier"}, _spawn, null)
	z.director = null
	z.set_physics_process(false)
	z.global_position = at
	if facing_player:
		var to: Vector3 = Vector3(-at.x, 0.0, -at.z)
		if to.length_squared() > 0.0001:
			z.look_at(z.global_position + to, Vector3.UP)
	z._enter(Zombie.State.CHASE)
	_dir.get("zs").append(z)
	return z


func _staggered(at: Vector3, hp: float = 400.0) -> Zombie:
	var z: Zombie = _zombie(at, true, hp)
	z._react_len = 5.0
	z._enter(Zombie.State.STAGGER)
	return z


func _player() -> Player:
	var p: Player = Player.new()
	p.player_id = PID
	p.bot_driven = true
	_host.add_child(p)
	p.global_position = Vector3.ZERO
	await get_tree().physics_frame
	p.set_physics_process(false)   # the tests tick the takedowns themselves
	return p


## The intent a quiet tick gives (nothing pressed, no direction); `extra` presses keys.
func _intent(extra: Dictionary = {}) -> Dictionary:
	var i: Dictionary = {"takedown": false, "melee": false, "melee_held": false, "move_dir": Vector2.ZERO,
		"fire_pressed": false, "fire_held": false, "reload": false, "shove": false, "ads": false}
	i.merge(extra, true)
	return i


## Ticks `p`'s takedowns `seconds` at `dt` with a quiet intent; returns the ticks run.
func _run(p: Player, seconds: float, dt: float = DT) -> int:
	var n: int = int(ceil(seconds / dt - 0.0001))
	for i: int in n:
		Takedowns.tick(p, dt, _intent())
	return n


## Ticks until `p`'s move is over (at most `max_s`); returns the seconds it took.
func _run_out(p: Player, dt: float = DT, max_s: float = 5.0) -> float:
	var t: float = 0.0
	while Takedowns.state(p).active and t < max_s:
		Takedowns.tick(p, dt, _intent())
		t += dt
	return t


## Plays move `mv` on `z` (claim and begin, as try_start does once it has picked).
func _play(p: Player, z: Zombie, mv: StringName) -> bool:
	if not z.begin_takedown(p, mv):
		return false
	Takedowns._begin(p, Takedowns.state_of(p), z, mv)
	return true
