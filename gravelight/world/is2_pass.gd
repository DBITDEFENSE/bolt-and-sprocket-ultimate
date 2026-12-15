extends Node3D
## Crossroads ambush. Host picks one round and all targets. Peers play the
## same drive and warning cues, including the current cue after a late join.
const Art := preload("res://gravelight/world/is2_art.gd")
const FROM := Vector3(-37,0,-7.75)
const TO := Vector3(78,0,-7.75)
const SPEED := 3.2
const WARNING := 1.55
const RADIUS := 3.2
const SIGHT := 1 | (1 << 8)
var map: MapRoot
var arrival := -1
var spent := false
var elapsed := 0.0
var body: AnimatableBody3D
var art: Art
var mark := Vector3.INF
var rings: Node3D
var countdown := 0.0
var cooldown := 0.0
var want_player := true
var sync_in := 0.0
const BARRIERS := {&"is2_west":-19.2,&"is2_east":59.0}
var barriers := BARRIERS.duplicate()
var aim_yaw := 0.0


func _ready() -> void:
	map = get_parent() as MapRoot
	set_physics_process(false)
	GLBus.flag_changed.connect(_barrier_changed)
	if Net.is_authority():
		arrival = randi_range(10,20)
		GLBus.round_started.connect(_round)


func _round(number: int, _special: bool) -> void:
	if spent or number != arrival:
		return
	spent = true
	net_drive(0)
	Net.mirror(self,&"net_drive",[0.0])


func net_drive(seconds: float, target := Vector3.INF, time_left := 0.0) -> void:
	elapsed = seconds
	if body == null:
		spent = true
		body = AnimatableBody3D.new()
		body.name = "BlackStar"
		body.sync_to_physics = false
		body.collision_layer = 1 << 10
		body.collision_mask = 0
		body.rotation.y = -PI*.5
		body.position = FROM + Vector3.RIGHT*SPEED*elapsed
		var hit := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.2,1.73,6.11)
		hit.position.y = .9
		hit.shape = box
		body.add_child(hit)
		add_child(body)
		if DisplayServer.get_name() != "headless":
			art = Art.new()
			body.add_child(art)
			var engine := AudioDirector.make_loop_3d("sherman_engine",body,-2)
			if engine != null:
				engine.play()
		map.hud.show_banner("IS-2   /   HOSTILE PATROL ON THE INN ROAD",3.8)
		sync_in = 1.0
		set_physics_process(true)
	if target.is_finite() and not mark.is_finite() and time_left > 0:
		net_warning(target)
		countdown = time_left


func _physics_process(delta: float) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	elapsed += delta
	body.position = FROM + Vector3.RIGHT*SPEED*elapsed
	if Net.is_authority():
		for key: StringName in barriers.keys():
			if body.position.x+3.2 >= barriers[key]:
				GameState.set_flag(key)
	if body.position.x >= TO.x:
		net_depart()
		if Net.is_authority():
			Net.mirror(self,&"net_depart")
		return
	if mark.is_finite():
		countdown = maxf(0,countdown-delta)
		var local := body.to_local(mark)
		aim_yaw = atan2(-local.x,-local.z)
		if rings != null:
			rings.get_child(1).scale = Vector3.ONE*maxf(.04,countdown/WARNING)
			rings.rotation.y += delta*1.8
	else:
		aim_yaw = rotate_toward(aim_yaw,0,delta*.91)
	if art != null:
		art.pose(elapsed,elapsed*SPEED,aim_yaw,1.0-countdown/WARNING if mark.is_finite() else 0.0,delta)
	if not Net.is_authority():
		return
	if Net.replicating():
		sync_in -= delta
		if sync_in <= 0:
			sync_in = 1.0
			Net.mirror(self,&"net_drive",[elapsed,mark,countdown])
	if mark.is_finite():
		if countdown <= 0:
			var point := mark
			_damage(point)
			net_impact(point)
			Net.mirror(self,&"net_impact",[point])
			cooldown = 2.55
		return
	cooldown -= delta
	if cooldown > 0 or body.position.x < -18 or body.position.x > 54:
		return
	var victim := _choose_target()
	if victim == null:
		cooldown = .32
		return
	want_player = not (victim is Player)
	var at := victim.global_position
	# Fix the warning to solid ground. A jumping survivor can run out
	# of the marked area and a roof never paints a ring on the floor below.
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.26,at-Vector3.UP*3.5,SIGHT)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.position.y < -.38:
		cooldown = .32
		return
	var point: Vector3 = floor_hit.position
	net_warning(point)
	Net.mirror(self,&"net_warning",[point])


func _barrier_changed(key: StringName, value: Variant) -> void:
	if not barriers.has(key) or not bool(value):
		return
	var x: float = barriers[key]
	barriers.erase(key)
	var at := Vector3(x,0,FROM.z)
	_flatten_batches(at)
	var group := "BarrierBoom*" if x < 0 else "Sawhorse*"
	for n: Node3D in map.find_children(group,"Node3D",true,false):
		if n.global_position.distance_to(at)<.85:
			n.visible = false
	# The barrier is down. Keep the separate outer map boundary.
	var wall := map.get_node_or_null("Navigation/Geometry/BarrierW" if x<0 else "Navigation/Geometry/BarrierE") as StaticBody3D
	if wall:
		wall.collision_layer = 0
	if body != null and DisplayServer.get_name() != "headless":
		BossFx.burst("chips",at+Vector3.UP*.36,get_tree(),1,2)
		AudioDirector.play_3d("a1_collapse",at,-6)


# The road signs are merged by material and cell at bake time. Their
# support posts share a mesh with other props. Change only sign vertices
# on private copies, including their low-detail shadow geometry.
func _flatten_batches(at: Vector3) -> void:
	var region := AABB(at-Vector3(.42,.03,2.33),Vector3(.84,1.16,4.66))
	for child in map.get_node("StaticBatches").get_children():
		var mi := child as MeshInstance3D
		if mi == null or not mi.mesh is ArrayMesh or mi.mesh.get_surface_count()!=1:
			continue
		var world := mi.global_transform
		if not region.intersects(world*mi.get_aabb()):
			continue
		var data := mi.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var changed := false
		for i in vertices.size():
			var p := world*vertices[i]-at
			var post := absf(absf(p.z)-2.0)<.05 and absf(p.x)<.41
			if p.y<-.03 or p.y>1.12 or absf(p.z)>2.32 or (absf(p.x)>.11 and not post):
				continue
			p.x += p.y*(.38 + .14*sin(p.z*2))
			p.y = .024+p.y*.066
			vertices[i] = (at+p)*world
			changed = true
		if changed:
			data[Mesh.ARRAY_VERTEX] = vertices
			var replacement := ArrayMesh.new()
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			replacement.surface_set_material(0,mi.mesh.surface_get_material(0))
			mi.mesh = replacement


func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,SIGHT)).is_empty()


func _choose_target() -> Node3D:
	var eye := body.global_position+Vector3.UP*2.22
	for players: bool in [want_player,not want_player]:
		var best: Node3D
		var closest := 36.0*36.0
		var candidates: Array = map.players.values() if players else map.director.active_zombies()
		for n: Node3D in candidates:
			if not is_instance_valid(n):
				continue
			if n is Player and (not n.is_alive() or n.spectating):
				continue
			if n is Zombie and not n.is_active():
				continue
			var feet := n.global_position
			var d := eye.distance_squared_to(feet)
			if feet.y < -.38 or feet.y > 6 or d >= closest or not _clear(eye,feet+Vector3.UP*.91):
				continue
			closest = d
			best = n
		if best != null:
			return best
	return null


func _exposed(point: Vector3, feet: Vector3) -> bool:
	return feet.y >= -.38 and absf(feet.y-point.y)<2.15 and point.distance_squared_to(feet) <= RADIUS*RADIUS and _clear(point+Vector3.UP*.78,feet+Vector3.UP*.81)


func _damage(point: Vector3) -> void:
	if not Net.is_authority():
		return
	for p: Player in map.players.values():
		if is_instance_valid(p) and p.is_alive() and not p.spectating and _exposed(point,p.global_position):
			p.take_hit(32.0,null)
	for z: Zombie in map.director.active_zombies():
		if is_instance_valid(z) and z.is_active() and _exposed(point,z.global_position):
			z.take_damage(float(RoundManager.current_health())*1.2,&"torso",&"is2",0,&"explosive")


func net_warning(point: Vector3) -> void:
	mark = point
	countdown = WARNING
	if map.player.global_position.distance_to(point) < RADIUS+.7:
		map.hud.show_banner("IS-2   /   MOVE OUT OF THE RING",1.35)
	if DisplayServer.get_name() == "headless":
		return
	AudioDirector.play_3d("a1_bomb_whistle",point+Vector3.UP*2,2)
	rings = Props.group(self,"Warning",point+Vector3.UP*.11)
	for key: String in ["emergency_red","sodium"]:
		var mesh := TorusMesh.new()
		mesh.inner_radius = RADIUS-.09
		mesh.outer_radius = RADIUS+.03
		mesh.rings = 64
		mesh.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Mats.get_mat(key)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rings.add_child(mi)
	for i in 12:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		Props.strut(rings,dir*RADIUS,dir*(RADIUS-.36),.076,"sodium")


func _clear_warning() -> void:
	mark = Vector3.INF
	countdown = 0.0
	if rings != null:
		rings.queue_free()
		rings = null


func net_impact(point: Vector3) -> void:
	_clear_warning()
	if art != null:
		art.jolt = 1.0
		AudioDirector.play_3d("explosion_large",point,-2)
		Effects.explosion(point+Vector3.UP*.33,5,"bomb")
		ShermanEvent.shake_players(get_tree(),point,.63,25)


func net_depart() -> void:
	_clear_warning()
	set_physics_process(false)
	if body != null:
		body.queue_free()
		body = null
		art = null
