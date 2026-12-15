extends Node3D
## T-419 (Claude Zombies UPDATE 36 §6, "zombies will pop out of the roof and try to grab you"): one ambush spot in the
## Deep (data/gravelight/fear.json "spots"). The host arms it (GameState flag `deep_armed_<id>`, on every peer through
## the snapshot) and springs it when a player who can be caught walks under it; every peer plays the tell, the burst
## and the tremor for its own player. Kinds:
##  ceiling: a risen drops out of the roof onto you and holds you (the sprinter's clutch, longer: Zombie.ambush_grab).
##  wall:    one bursts out of the earth wall at your side and holds you.
##  floor:   a hand comes up through the floor and holds your ankle (rooted, the gun still up); the body follows.
##  waits:   a body lies under a sack. It does nothing the first passes. Then it gets up behind you.
## The FearDirector owns the fairness rules (one grab at a time, the per-player gap); this node asks it.

const ARMED_PREFIX := "deep_armed_"

var spec: Dictionary = {}
var deep: Node
var kind: StringName = &"ceiling"
var spot_id: String = ""
var asleep_until_round: int = 0
var passes: int = 0
var _inside: bool = false
var _tell_t: float = 0.0
var _tremor_t: float = 0.0
var _sack: Node3D
var heard_at: Dictionary = {}   # host: pid -> when they came inside the tell's range while armed (the tell comes first)
var _dust: GPUParticles3D
var _trickle: GPUParticles3D   # the visible tell: earth trickling from the crack while it is armed
var _shot_area: Area3D         # T-421: an armed roof or wall can be shot ("Shoot the ceiling!"): it springs early, no clutch
var _called: bool = false      # host: the squad has called this arming's tell


func setup(owner_deep: Node, row: Dictionary) -> void:
	deep = owner_deep
	spec = row
	spot_id = str(row.get("id", "spot"))
	kind = StringName(str(row.get("kind", "ceiling")))
	name = "Scare_" + spot_id
	var at: Array = row.get("pos", [0, 0, 0])
	position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	rotation.y = deg_to_rad(float(row.get("yaw", 0.0)))
	owner_deep.add_child(self)
	add_to_group(&"scare_spots")
	_build()
	if kind == &"ceiling" or kind == &"wall":
		_shot_area = (load("res://gravelight/world/scare_shot.gd") as GDScript).new() as Area3D
		_shot_area.name = "ShotArea"
		_shot_area.collision_layer = 0
		_shot_area.collision_mask = 0
		_shot_area.monitoring = false
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.3, 0.5, 1.0) if kind == &"ceiling" else Vector3(1.0, 1.6, 0.5)
		cs.shape = box
		_shot_area.add_child(cs)
		_shot_area.position = Vector3(0, 2.85, 0) if kind == &"ceiling" else Vector3(0, 1.1, 0.1)
		add_child(_shot_area)


func flag() -> StringName:
	return StringName(ARMED_PREFIX + spot_id)


func armed() -> bool:
	return GameState.has_flag(flag())


## Pure: the tell has had its time (its first play is the moment you came inside its range; a second to hear it).
static func tell_heard(since: float, now: float) -> bool:
	return now - since >= 1.0


## Pure: where the ambusher stands when it springs on a player at `player_at` (0.75 m from them toward the spot, on
## their floor), so the clutch's 2 m reach and its line of sight hold from the first frame.
static func strike_point(spot_at: Vector3, player_at: Vector3) -> Vector3:
	var d := spot_at - player_at
	d.y = 0.0
	if d.length() < 0.05:
		d = Vector3.FORWARD
	return player_at + d.normalized() * 0.75


# ---------------------------------------------------------------- the dressing

func _build() -> void:
	match kind:
		&"ceiling":
			# a sag in the roof: loose boards and a root mat with a dark gap behind
			Props.obox(self, Vector3(0, 2.98, 0), Vector3(1.2, 0.08, 0.9), "beam", Vector3(0, 0, 4))
			Props.obox(self, Vector3(0.2, 2.9, 0.3), Vector3(0.5, 0.06, 0.35), "dirt", Vector3(8, 20, 0))
		&"wall":
			# a bulge in the earth wall with fresh spoil at its foot
			Props.obox(self, Vector3(0, 1.1, 0.06), Vector3(0.9, 1.5, 0.22), "dirt")
			Props.cyl(self, Vector3(0, 0.05, 0.45), 0.45, 0.1, "dirt")
		&"floor":
			if spot_id == "brine":
				# Keep the ambush, but seat its broken intake under the water.
				var bed := -preload("res://gravelight/world/cistern.gd").DROP
				for s: float in [-1,1]:
					Props.obox(self,Vector3(.39*s,bed+.025,0),Vector3(.06,.05,.84),"rust")
				for i in 8:
					Props.obox(self,Vector3(0,bed+.025,(i-3.5)*.108),Vector3(.73,.04,.039),"iron",Vector3(0,0,8 if i==4 else 0))
			else:
				Props.cyl(self, Vector3.UP * 0.015, 0.6, 0.03, "dirt")
		&"waits":
			# a body under sacking, as the dead are left down here
			_sack = Node3D.new()
			add_child(_sack)
			Props.obox(_sack, Vector3(0, 0.14, 0), Vector3(0.5, 0.26, 1.7), "tarp", Vector3(0, 0, 3))
			Props.obox(_sack, Vector3(0, 0.2, -0.95), Vector3(0.3, 0.22, 0.28), "linen")
			Props.obox(_sack, Vector3(0.16, 0.06, 1.0), Vector3(0.12, 0.1, 0.28), "leather")
			Props.obox(_sack, Vector3(-0.16, 0.06, 1.0), Vector3(0.12, 0.1, 0.28), "leather")
	_dust = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.DOWN if kind == &"ceiling" else Vector3(0, 0.4, 1)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -6.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	pm.color = Color(.57,.78,.81,.63) if spot_id == "brine" else Color(0.36, 0.29, 0.22, 0.85)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.5, 0.1, 0.4)
	_dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	_dust.draw_pass_1 = q
	_dust.amount = 70
	_dust.lifetime = 1.3
	_dust.one_shot = true
	_dust.explosiveness = 0.85
	_dust.emitting = false
	_dust.position = Vector3(0, 2.9, 0) if kind == &"ceiling" else Vector3(0, 0.8, 0.3)
	add_child(_dust)
	if kind == &"ceiling" or kind == &"wall":
		_trickle = GPUParticles3D.new()
		var tm := ParticleProcessMaterial.new()
		tm.direction = Vector3.DOWN
		tm.spread = 8.0
		tm.initial_velocity_min = 0.1
		tm.initial_velocity_max = 0.4
		tm.gravity = Vector3(0, -7.0, 0)
		tm.scale_min = 0.4
		tm.scale_max = 0.9
		tm.color = Color(0.32, 0.26, 0.2, 0.9)
		tm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		tm.emission_box_extents = Vector3(0.25, 0.02, 0.15)
		_trickle.process_material = tm
		_trickle.draw_pass_1 = q
		_trickle.amount = 14
		_trickle.lifetime = 0.9
		_trickle.emitting = false
		_trickle.position = Vector3(0.1, 2.95, 0.1) if kind == &"ceiling" else Vector3(0, 1.75, 0.2)
		add_child(_trickle)


# ---------------------------------------------------------------- every peer: the warning

## Called by the Deep for the local player every 0.15 s: the tell when it is armed and you are near, the Mole Rat
## tremor (Ear to the Ground) for the roof and the floor, and the pass count for the one that waits.
func update_local(p: Player, dt: float) -> void:
	if p == null or not is_visible_in_tree():
		return
	var d: float = p.global_position.distance_to(global_position)
	var A: Dictionary = GLData.table("fear")["ambush"]
	if _sack != null and armed() and not _sack.visible:
		_sack.visible = true   # it has slept its rounds: the body is back under the sack
	if _trickle != null:
		_trickle.emitting = armed() and d < float(A.tell_m)
	if _shot_area != null:
		_shot_area.collision_layer = Hitbox.LAYER_HITBOX if armed() else 0
	if armed():
		_tell_t -= dt
		if d < float(A.tell_m) and _tell_t <= 0.0:
			_tell_t = float(A.tell_every_s) * randf_range(0.8, 1.3)
			AudioDirector.play_3d("ambush_tell", global_position + (Vector3.UP * 2.6 if kind == &"ceiling" else Vector3.UP * 0.5), -7.0)
		var tremor: float = float(PerkManager.stat(p.player_id, "tremor_m", 0.0))
		_tremor_t -= dt
		if tremor > 0.0 and (kind == &"ceiling" or kind == &"floor" or kind == &"waits") and d < tremor and _tremor_t <= 0.0:
			_tremor_t = float(A.tremor_every_s)
			AudioDirector.play_2d("deep_tremor", -8.0)
			p.kick_camera(0.0, 0.0, 0.0, 12.0, 0.12 * p.camera_motion_scale(), 0.0)


# ---------------------------------------------------------------- host: the trigger

## Host, every 0.15 s: springs on the first player inside the trigger that the director allows.
func update_host(players: Array) -> void:
	if not armed():
		return
	var A: Dictionary = GLData.table("fear")["ambush"]
	var reach: float = float(A.waits_m) if kind == &"waits" else float(A.trigger_m)
	var now: float = Time.get_ticks_msec() * 0.001
	var near: Player = null
	for p: Player in players:
		if p == null or not p.is_alive() or p.spectating or absf(p.global_position.y - global_position.y) > 1.6:
			heard_at.erase(p.player_id if p != null else -1)
			continue
		var d: float = p.global_position.distance_to(global_position)
		if d > float(A.tell_m):
			heard_at.erase(p.player_id)
			continue
		if not heard_at.has(p.player_id):
			heard_at[p.player_id] = now
			if not _called and (kind == &"ceiling" or kind == &"wall"):
				_called = true
				var caller: int = GLVO.pick_squad_pid("SQ_SHOOT_CEILING", -1)
				if caller > 0:
					Net.mirror(self, &"_net_call", [caller])
					_net_call(caller)
		if near == null and d < reach and tell_heard(float(heard_at[p.player_id]), now):
			near = p
	if kind == &"waits":
		# a pass is walking in and out of the ring; it gets up on the Nth
		if near != null and not _inside:
			_inside = true
			passes += 1
			if passes >= int(A.waits_passes):
				spring(near)
		elif near == null:
			_inside = false
		return
	if near != null and deep.fear != null and deep.fear.may_grab(near):
		spring(near)


## Host: the ambush itself. Spawns the ambusher (an extra of this round) and, for the roof and the wall, the clutch.
func spring(p: Player) -> void:
	if not Net.is_authority() or not armed():
		return
	GameState.set_flag(flag(), false)
	heard_at.clear()
	_called = false
	asleep_until_round = RoundManager.current_round + int(GLData.table("fear")["ambush"].rearm_rounds)
	passes = 0
	Net.mirror(self, &"_net_burst", [p.player_id])
	_net_burst(p.player_id)
	var A: Dictionary = GLData.table("fear")["ambush"]
	var director: Node = deep.map.director
	if director == null:
		return
	var at: Vector3 = global_position if kind == &"waits" else strike_point(global_position, p.global_position)
	var before: Array = director.active_zombies()
	if director.spawn_burst([at], 1) <= 0:
		return
	var z: Zombie = null
	for c: Zombie in director.active_zombies():
		if not before.has(c):
			z = c
			break
	if z == null:
		return
	z.target = p
	match kind:
		&"ceiling":
			z.global_position = at + Vector3.UP * 1.3   # it drops; the clutch's gravity brings it down on you
			if deep.fear.ambush_grab(z, p, self):
				return
		&"wall":
			z.global_position = at
			if deep.fear.ambush_grab(z, p, self):
				return
		&"floor":
			p.apply_status(&"ankle_grab", float(A.rooted_s))
			deep.fear.note_scare(p, &"ambush")
		&"waits":
			deep.fear.note_scare(p, &"ambush")
	# no clutch (a squadmate already held, the player mid-vault): it still came, and it chases
	z._enter(Zombie.State.CHASE)


## Every peer: a squadmate calls the tell ("Shoot the ceiling!").
func _net_call(caller: int) -> void:
	GLVO.say_as(caller, "SQ_SHOOT_CEILING")


## Host: shot while armed (ScareShot.on_shot; a client's shot reaches here through the shootable path). It springs
## now, on nobody: the ambusher drops or bursts out where it was and comes for the nearest, with no clutch.
func shot_early(by_player: int) -> void:
	if not Net.is_authority() or not armed():
		return
	GameState.set_flag(flag(), false)
	heard_at.clear()
	_called = false
	asleep_until_round = RoundManager.current_round + int(GLData.table("fear")["ambush"].rearm_rounds)
	Net.mirror(self, &"_net_burst", [0])
	_net_burst(0)
	var map: Node = deep.get(&"map") if deep != null else null
	var director: Node = map.director if map != null else null
	if director == null:
		return
	var floor_at: Vector3 = global_position + (global_basis.z * 0.8 if kind == &"wall" else Vector3.ZERO)
	var before: Array = director.active_zombies()
	if director.spawn_burst([floor_at], 1) <= 0:
		return
	for c: Zombie in director.active_zombies():
		if not before.has(c):
			c.global_position = floor_at
			var who: Player = map.players.get(by_player) as Player
			if who != null:
				c.target = who
			c._enter(Zombie.State.CHASE)
			break
	if deep.get(&"fear") != null:
		deep.fear.note("%s shot early by %d" % [spot_id, by_player])


## Every peer: the burst you see and hear (the roof giving way, the wall bursting, the floor opening, the sack).
func _net_burst(pid: int) -> void:
	if _dust != null:
		_dust.restart()
		_dust.emitting = true
	var key: String = {&"ceiling": "ambush_burst_ceiling", &"wall": "ambush_burst_wall", &"floor": "ambush_burst_floor",
			&"waits": "ambush_grab_snarl"}.get(kind, "ambush_burst_ceiling")
	AudioDirector.play_3d(key, global_position + Vector3.UP * (2.5 if kind == &"ceiling" else 0.6), -2.0)
	if _sack != null:
		_sack.visible = false
	var map: Node = deep.get(&"map") if deep != null else null
	var me: Player = map.player if map != null else null
	if me != null and me.player_id == pid:
		AudioDirector.play_2d("player_gasp", -4.0)
		me.kick_camera(-3.5 * me.camera_motion_scale(), 0.0, 0.0, 9.0, 0.35 * me.camera_motion_scale(), 0.0)
	if deep != null and deep.has_method("shock"):
		deep.shock(global_position, 1.2)


## Host, at round start: a spot that has slept its rounds may be armed again.
func rest_done(round_number: int) -> bool:
	return round_number >= asleep_until_round
