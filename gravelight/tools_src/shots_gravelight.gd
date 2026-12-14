extends "res://gravelight/tools_src/shots_zombie_look.gd"
## Crossroads gameplay reel. Run at --fixed-fps 24 with -- --out=<absolute folder> --scale=1.
## Select individual retakes with --only=lager,ambush.
## The director supplies the actors. The player camera and in-game controls
## drive the first-person sequences. No changes to the player's profile.

var _hero: Player
var _check_only := false


func _run() -> void:
	_check_only = DisplayServer.get_name() == "headless"
	await _skip(14.0)
	RoundManager.stop()
	_map.director.kill_all(true)
	_hero = _map.player
	GameState.god_mode = true
	for zone: StringName in [&"CELLAR",&"OLD_CELLAR",&"LAGERKELLER",&"MASCHINENRAUM",&"FLUGFELD",&"HALLE_EINS",&"HALLE_ZWEI"]:
		GameState.open_zone(zone)
	var day := DayCycle.of(_map)
	if day != null:
		day.hold_hour(17.3)
	_cam = Camera3D.new()
	_map.add_child(_cam)
	_hide_layers()
	await _travel("flight", Vector3(-75.4,1.11,30.5), Vector3(-72.5,1.47,26.8), Vector3(-71.4,1.66,18), 54, 59.0)
	await _travel("vault", Vector3(27.5,-1.88,21.0), Vector3(28.7,-1.62,24.55), Vector3(29.7,-1.63,28.4), 48, 70.0)
	await _travel("lager", Vector3(25.5,-1.75,32.05), Vector3(26.85,-1.89,35.31), Vector3(31.9,-2.03,34.4), 48, 65.0)
	await _travel("dynamo", Vector3(35.6,-1.82,37.7), Vector3(36.1,-1.51,34.9), Vector3(39.0,-1.79,31.5), 42, 64.0)
	GameState.set_flag(&"airfield_power")
	await _skip(3.1)
	await _travel("stores", Vector3(-106.1,1.5,26.9), Vector3(-108.0,1.15,22.1), Vector3(-112,1.73,18.9), 52, 63.0)
	await _encounter("wine",Vector3(8.9,-3.2,10.8), Vector3.LEFT, 6, 75, false)
	await _encounter("freight",Vector3(-106,0,26.8), Vector3(-0.35,0,-1).normalized(), 9, 82, true)
	await _encounter("yard",Vector3(5,0,-14),Vector3.RIGHT, 12, 76, true)
	await _encounter("ambush",Vector3(26,-3.2,32.1), Vector3.BACK, 1, 52, false)
	print("[reel] done")
	get_tree().quit()


func _capture(tag: String, frame: int) -> void:
	await get_tree().process_frame
	if not _check_only:
		await RenderingServer.frame_post_draw
		var path := _out.path_join("%s_%04d.jpg" % [tag,frame])
		var err := get_viewport().get_texture().get_image().save_jpg(path,0.974)
		if err != OK:
			push_error("Capture failed at " + path)
			get_tree().quit(1)


func _travel(tag: String, start: Vector3, finish: Vector3, aim: Vector3, frames: int, fov: float) -> void:
	if not _wants(tag):
		return
	_hero.visible = false
	_hero.process_mode = Node.PROCESS_MODE_DISABLED
	_hero.global_position = start - Vector3.UP * 1.42
	_look(start,aim,fov)
	_cam.reset_physics_interpolation()
	await _skip(0.4)
	for i: int in frames:
		var t := float(i)/float(frames-1)
		_look(start.lerp(finish,lerpf(t,smoothstep(0.0,1.0,t),0.35)),aim,fov-3.0*t)
		await _capture(tag,i)
	print("[reel] ",tag)


func _aim(at: Vector3) -> void:
	var d := at-(_hero.global_position+Vector3.UP*1.6)
	_hero.rotation.y = atan2(-d.x,-d.z)
	_hero.set_look_pitch(atan2(d.y,Vector2(d.x,d.z).length()))


func _encounter(tag: String, start: Vector3, fwd: Vector3, count: int, frames: int, fight: bool) -> void:
	if not _wants(tag):
		return
	_hero.process_mode = Node.PROCESS_MODE_INHERIT
	_hero.visible = true
	_hero.global_position = start+Vector3.UP*0.05
	_hero.velocity = Vector3.ZERO
	_aim(start+fwd*5.0+Vector3.UP*1.32)
	_hero.camera.make_current()
	_hero.reset_physics_interpolation()
	await _skip(0.45)
	_hide_layers()
	var side := fwd.cross(Vector3.UP)
	var actors: Array[Zombie] = []
	for i: int in count:
		var lane := [0.0,-1.0,1.0][i%3] as float
		var distance := 2.65 if count == 1 else (5.2 if fight else 4.35)+float(i/3)*1.09+absf(lane)*0.39
		var at := start+fwd*distance+side*lane*(1.3 if fight else 0.85)
		var actor: Zombie = _map.director.activate_reserved({"tier":"jog" if i%3 == 0 else "walk","health":65.0}, at)
		if actor == null:
			continue
		actor.rotation.y = atan2(fwd.x,fwd.z)
		actor.target = _hero
		actor._enter(Zombie.State.CHASE)
		actor.reset_physics_interpolation()
		actors.append(actor)
	var attacks := 0
	var fallen := 0
	var fired := 0
	for frame: int in frames:
		var closest: Zombie
		var best := INF
		fallen = 0
		for z: Zombie in actors:
			if z.state == Zombie.State.ATTACK:
				attacks += 1
			if not z.is_active() or z.state == Zombie.State.DEAD:
				fallen += 1
				continue
			var dist := z.global_position.distance_to(_hero.global_position)
			if dist < best:
				best = dist
				closest = z
		if closest != null:
			if count == 1 and closest.state == Zombie.State.ATTACK and not closest.has_meta("reel_take"):
				closest.set_meta("reel_take",true)
				closest._enter(Zombie.State.ATTACK,false,"swipe_rake_r")
			if fight or count == 1:
				_aim(closest.global_position + Vector3.UP*1.43)
		if fight and frame >= 10 and frame%9 == 1:
			Input.action_press(&"fire")
			fired += 1
		else:
			Input.action_release(&"fire")
		await _capture(tag,frame)
	Input.action_release(&"fire")
	print("[reel] ",tag," actors=",actors.size()," attacks=",attacks," fire=",fired," fallen=",fallen," player=",_hero.global_position)
	await _clear()
