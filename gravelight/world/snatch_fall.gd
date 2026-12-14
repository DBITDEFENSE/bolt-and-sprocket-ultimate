extends Node3D
## T-420 (Claude Zombies UPDATE 36 §7): the freefall after the snatching Nachtmahr lets go (shot high, or its time
## up and it drops you on purpose). A DEPLOY prompt and your heartbeat; deploy above deploy_min_agl_m and the game's
## own canopy (Parachute, T-295's, the plain one: no fall director) catches you, its first bite slowing you to
## chute_catch_mps; too late and the landing downs you, never an instant death (and never the end of the run: a
## landing that would leave nobody standing and no self-revive leaves you at 1 health on your back instead).
## Runs on the machine that owns the body (its human's, or the host for a bot): it carries the body
## (Player.begin_carry) like the canopy after it. Numbers: data/gravelight/snatch.json "fall".

const KEYS: Array[StringName] = [&"interact", &"jump"]

var player: Player = null
var vel: Vector3 = Vector3.ZERO
var manual: bool = false        # tests: step() by hand
var deployed: bool = false
var landed: bool = false
var outcome: String = ""        # chute | downed | spared (tests)
var deploy_press: bool = false  # tests / bots: a press of DEPLOY this step
var bot_open_agl: float = -1.0  # a bot opens at this height (picked once)
var chute: Node = null
var _c: Dictionary = {}
var _ground: float = -INF
var _probe_t: float = 0.0
var _hud: CanvasLayer
var _label: Label
var _beat: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _t: float = 0.0


static func start(p: Player, v: Vector3) -> Node3D:
	var f: Node3D = (load("res://gravelight/world/snatch_fall.gd") as GDScript).new() as Node3D
	f.set(&"player", p)
	f.set(&"vel", v)
	var host: Node = p.get_parent() if p.get_parent() != null else p.get_tree().current_scene
	host.add_child(f)
	f.global_position = p.global_position
	p.begin_carry(f)
	return f


## BoundsGuard's question (group play_space): a body in the freefall is coming down on purpose.
func play_space_has(p: Player) -> bool:
	return p != null and p == player and p.carry == self


func _ready() -> void:
	add_to_group(&"play_space")
	_c = (GLData.table("snatch") as Dictionary).get("fall", {})
	if player != null and player.is_bot:
		bot_open_agl = float(_c.deploy_min_agl_m) + randf_range(2.0, 7.0)
	if player != null and player.is_local and not player.is_bot:
		_build_hud()
		_beat = AudioDirector.make_loop_2d("heartbeat", self, float(_c.heartbeat_db))
		if _beat != null:
			_beat.play()
		_wind = AudioDirector.make_loop_2d("jet_fall_wind", self, -6.0)
		if _wind != null:
			_wind.play()
		AudioDirector.play_2d("player_gasp", 0.0)


func _physics_process(delta: float) -> void:
	if not manual:
		step(delta)


func agl() -> float:
	if _ground == -INF:
		_probe()
	return global_position.y - _ground


## Pure: may a DEPLOY at `agl_m` metres still open in time?
static func in_time(agl_m: float, c: Dictionary) -> bool:
	return agl_m >= float(c.deploy_min_agl_m)


func step(delta: float) -> void:
	if landed or player == null or not is_instance_valid(player) or player.carry != self:
		if not landed:
			queue_free()
		return
	_t += delta
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = 0.2
		_probe()
	var a: float = global_position.y - _ground
	var press: bool = deploy_press
	deploy_press = false
	if player.is_local and not player.is_bot and not player.bot_driven and not GameState.input_blocked:
		for k: StringName in KEYS:
			if InputMap.has_action(k) and Input.is_action_just_pressed(k):
				press = true
	if (player.is_bot or player.bot_driven) and bot_open_agl > 0.0 and a <= bot_open_agl:
		press = true
	if press and in_time(a, _c):
		_deploy()
		return
	vel.y = maxf(vel.y - float(_c.gravity) * delta, -float(_c.terminal_mps))
	vel.x = move_toward(vel.x, 0.0, 1.5 * delta)
	vel.z = move_toward(vel.z, 0.0, 1.5 * delta)
	var to: Vector3 = global_position + vel * delta
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, to + Vector3.DOWN * 0.1, 1, [player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else {}
	if not hit.is_empty() or to.y <= _ground:
		global_position = hit["position"] if not hit.is_empty() else Vector3(to.x, _ground, to.z)
		_hard_land()
		return
	global_position = to
	player.global_position = to
	player.velocity = vel
	_present(a, delta)


func _probe() -> void:
	if not is_inside_tree():
		return
	var at: Vector3 = global_position
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 400.0, 1)
	if player != null and is_instance_valid(player):
		q.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	_ground = (hit["position"] as Vector3).y if not hit.is_empty() else at.y - 400.0


func _deploy() -> void:
	deployed = true
	outcome = "chute"
	var p: Player = player
	var at: Vector3 = global_position
	var v: Vector3 = vel
	_finish()
	p.end_carry(self)
	var c: Parachute = Parachute.drop(p, at, Vector3(v.x, 0.0, v.z) / 0.35)
	c.open_s = float(_c.open_s)
	c.vel.y = maxf(v.y, -float(_c.get("chute_catch_mps", 8.0)))
	c.sink_base = float(_c.chute_sink)
	chute = c
	GLVO.say_as(p.player_id, "DEPLOY", 1.0)   # T-421
	c.tree_exiting.connect(GLVO.say_as.bind(p.player_id, "LANDED", 1.0))   # the line when the canopy sets you down
	if p.is_local and not p.is_bot:
		AudioDirector.play_2d("chute_deploy", 0.0)
	else:
		AudioDirector.play_3d("chute_deploy", at, 0.0)
	if p.is_local and not p.is_bot:
		p.kick_camera(-6.0 * p.camera_motion_scale(), 0.0, 0.0, 6.0, 0.35 * p.camera_motion_scale(), 0.0)
	queue_free()


## Too late: the ground. Downs them (never kills; never ends the run).
func _hard_land() -> void:
	landed = true
	var p: Player = player
	_finish()
	p.end_carry(self)
	p.land_dip(maxf(8.0, -vel.y))
	AudioDirector.play_3d("sprinter_slam", global_position, 2.0)
	var players: Array = p.get_tree().get_nodes_in_group(&"players") if p.is_inside_tree() else [p]
	if GameState.god_mode and p.is_local:
		outcome = "spared"
		GLVO.say_as(p.player_id, "LANDED", 1.0)
	elif SnatchRules.last_stand(SnatchRules.others_up(p, players), SnatchRules.self_revives(p)):
		outcome = "spared"
		p.hp = minf(p.hp, 1.0)
		p.apply_status(&"knockdown", 2.0)
		GLBus.player_damaged.emit(p.player_id, 0.0)
	else:
		outcome = "downed"
		p.hp = 0.0
		GLBus.player_damaged.emit(p.player_id, 0.0)
		p.down()
	queue_free()


func _finish() -> void:
	if _beat != null:
		_beat.stop()
	if _wind != null:
		_wind.stop()
	if _hud != null:
		_hud.queue_free()
		_hud = null


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 8
	add_child(_hud)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 44)
	_label.add_theme_constant_override("outline_size", 10)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label.position += Vector2(-260, 70)
	_label.custom_minimum_size = Vector2(520, 0)


func _present(a: float, _delta: float) -> void:
	if _label == null:
		return
	var ok: bool = in_time(a, _c)
	var key: String = Interactable.prompt_key(&"interact")
	_label.text = ("%s [%s]" % [str((GLData.table("snatch") as Dictionary).lines.deploy), key]) if ok else "TOO LOW"
	var flash: float = 0.5 + 0.5 * sin(_t * 18.0)
	_label.add_theme_color_override("font_color", Color(1.0, 0.85 * flash + 0.15, 0.2) if ok else Color(0.9, 0.15, 0.1))
	if _beat != null:
		_beat.pitch_scale = clampf(1.0 + (40.0 - a) / 40.0, 1.0, 1.9)
