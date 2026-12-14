extends Node
## Standalone loopback benchmark. Never installed in gameplay.
const ROUNDS := [1, 15, 30]
const COUNTS := [6, 24, 24]
var seats := 1
var slot := 0
var port := 0
var seconds := 4.0
var maps := PackedStringArray()
var sweep := false
var sampling := false
var started := 0
var last := 0
var ticks := 0
var samples := PackedFloat64Array()
var sums := {}
var previous := {}
var rpc_counts := {}
var current_map := ""
var current_round := 0
var done := {}
var peer: ENetMultiplayerPeer
var phys_start := 0
var frame_start := 0
var load_retry := 0.0


func _ready() -> void:
	if name != "PassDriver":
		var driver: Node = get_script().new()
		driver.name = "PassDriver"
		get_tree().root.add_child.call_deferred(driver)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	process_priority = 1000
	get_tree().physics_frame.connect(func() -> void: phys_start = Time.get_ticks_usec())
	get_tree().process_frame.connect(func() -> void: frame_start = Time.get_ticks_usec())
	for arg in OS.get_cmdline_user_args():
		var val := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--maps": maps = val.split(",")
			"--seats": seats = int(val)
			"--slot": slot = int(val)
			"--port": port = int(val)
			"--secs": seconds = float(val)
			"--sweep": sweep = true
	var tag := "%d_%d" % [port,slot]
	ProfileSave.path = "user://_pass_%s.json" % tag
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_pass_%s.cfg" % tag
	GLSettings.values["graphics_preset"] = "medium"
	GLSettings.values.merge(GLSettings.PRESETS["medium"], true)
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["gfx_max_lines"] = 1080
	Engine.max_fps = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1920,1080))
		DisplayServer.window_set_position(Vector2i(-4000,-4000))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Campaign.reset()
	GameState.character_id = [&"dutch",&"peg",&"deacon",&"wren"][slot]
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	GameState.god_mode = true
	print("BENCH_START ", RenderingServer.get_video_adapter_name(), " ", get_viewport().size, " ", slot)
	_run.call_deferred()


func _run() -> void:
	# A headless peer can finish loading tens of seconds before the other
	# processes finish their first GPU pipeline compile on a shared PC.
	multiplayer.peer_connected.connect(_bench_link)
	if slot != 0:
		Net.joined.connect(func() -> void: Net.set_ready(true))
		if Net.join_game("127.0.0.1",port) != OK:
			get_tree().quit(2)
		peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
		return
	if seats > 1:
		if Net.host_game(port,"127.0.0.1") != OK:
			get_tree().quit(3)
			return
		peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
		print("BENCH_LOBBY")
		while Net.roster.size() < seats or not Net.all_ready():
			await get_tree().process_frame
	for key in maps:
		var path := Campaign.scene_for(StringName(key))
		print("BENCH_MAP ",key)
		seed(4711)
		QuestManager.pending_seed = 4711
		if seats == 1:
			get_tree().change_scene_to_file(path)
		else:
			Net.start_match(path)
		await get_tree().process_frame
		var map := get_tree().current_scene as MapRoot
		while not map or map.map_id != StringName(key) or not map.player or (seats > 1 and (not map.session or not map.session.begun)):
			await get_tree().process_frame
			map = get_tree().current_scene as MapRoot
		await get_tree().create_timer(1.6).timeout
		if seats > 1:
			print("BENCH_READY ",Net.roster.size()," ",multiplayer.get_peers())
		if sweep:
			await _sweep(map, key)
			continue
		for i in ROUNDS.size():
			if seats > 1 and multiplayer.get_peers().size() != seats - 1:
				get_tree().quit(4)
				return
			for z in map.director.active_zombies():
				z.recycle()
			RoundManager.debug_set_round(ROUNDS[i])
			RoundManager.advance_round()
			RoundManager.stop()
			map.director.debug_spawn(maxi(0,COUNTS[i]-map.director.active_zombies().size()))
			for z in map.director.active_zombies():
				z.hp = 1e9
			await get_tree().create_timer(1.8).timeout
			done.clear()
			if seats > 1:
				_sample.rpc(key, ROUNDS[i])
			_sample(key, ROUNDS[i])
			while sampling or done.size() != seats-1:
				await get_tree().process_frame
	if seats > 1:
		_exit_client.rpc()
		await get_tree().create_timer(0.4).timeout
		Net.leave("")
	get_tree().quit()


# Separate from timing. Exercise every round transition on the same map.
# Leave one network interval between retiring a pool and its next activation.
func _sweep(map: MapRoot, key: String) -> void:
	for number in range(1, 32):
		if seats > 1 and multiplayer.get_peers().size() != seats - 1:
			get_tree().quit(4)
			return
		for z in map.director.active_zombies():
			if not (z is HomageBoss or z is Foreman):
				z.recycle()
		for tick in 5:
			await get_tree().physics_frame
		RoundManager.debug_set_round(number)
		RoundManager.advance_round()
		RoundManager.stop()
		var desired := mini(24, 5 + number)
		map.director.debug_spawn(maxi(0, desired - map.director.active_zombies().size()))
		for z in map.director.active_zombies():
			z.hp = 1e9
		for tick in 20:
			await get_tree().physics_frame
		done.clear()
		if seats > 1:
			_check_wave.rpc(key, number)
		_check_wave(key, number)
		while done.size() != seats - 1:
			await get_tree().process_frame


@rpc("authority","call_remote","reliable")
func _check_wave(key: String, number: int) -> void:
	var map := get_tree().current_scene as MapRoot
	var issues: Array[String] = []
	var checked := 0
	var poses := 0
	for z: Zombie in map.director.active_zombies():
		if z is Foreman or z is HorseBoss or not z.has_rig():
			continue
		var sk := z.skeleton()
		if z._body == null or z._body.mesh == null or z._body.skin == null:
			issues.append("Missing skin on " + str(z.enemy_id))
			continue
		var body := z._body
		for i in body.mesh.get_surface_count():
			if body.get_active_material(i) == null:
				issues.append("No material on " + str(z.enemy_id))
			elif body.mesh.has_meta("cast_id") and body.get_active_material(i) is ShaderMaterial:
				var mat := body.get_active_material(i) as ShaderMaterial
				if mat.get_shader_parameter("cast_atlas") == true:
					var atlas := mat.get_shader_parameter("albedo_tex" if i == 0 else "cast_tex") as Texture2D
					if atlas == null or atlas.get_width() < 1:
						issues.append("Empty atlas on " + str(z.enemy_id))
		if z._hitboxes.size() < ZombieBody.HITBOXES.size():
			issues.append("Missing limb boxes on " + str(z.enemy_id))
		else:
			for site in ZombieBody.HITBOXES.size():
				var hb := z._hitboxes[site]
				var shape := (hb.get_child(0) as CollisionShape3D).shape as BoxShape3D
				if not hb.position.is_equal_approx(ZombieBody.HITBOXES[site][3]) or not shape.size.is_equal_approx(ZombieBody.HITBOXES[site][2]):
					issues.append("Changed hitbox on " + str(z.enemy_id))
		for arm in ["LeftUpperArm", "RightUpperArm"]:
			var idx := sk.find_bone(arm)
			if idx < 0:
				issues.append("Missing upper arm")
			elif not sk.get_bone_pose_rotation(idx).is_equal_approx(Quaternion.IDENTITY):
				poses += 1
		checked += 1
	print("WAVE_CHECK ", JSON.stringify({"map":key, "round":number, "slot":slot, "checked":checked, "arm_poses":poses, "issues":issues}))
	if slot != 0:
		_finished.rpc_id(1)


func _bench_link(id: int) -> void:
	if peer == null or (slot != 0 and id != 1):
		return
	var link := peer.get_peer(id)
	if link != null:
		link.set_timeout(32, 60000, 120000)


@rpc("authority","call_remote","reliable")
func _exit_client() -> void:
	get_tree().quit()


@rpc("any_peer","call_remote","reliable")
func _finished() -> void:
	done[multiplayer.get_remote_sender_id()] = true


func _traffic() -> Array:
	if not peer:
		return [0,0]
	return [peer.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA),
		peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)]


@rpc("authority","call_remote","reliable")
func _sample(key: String, round_id: int) -> void:
	current_map = key
	current_round = round_id
	samples.clear()
	sums = {"render_cpu_ms":0.0,"gpu_ms":0.0,"physics_ms":0.0,"process_ms":0.0,"draws":0.0,"triangles":0.0}
	ticks = 0
	rpc_counts = {"players":0,"state":0,"zombies":0}
	if seats > 1:
		previous = Net.session.sent_bytes.duplicate()
	_traffic()
	started = Time.get_ticks_usec()
	last = started
	sampling = true


func _physics_process(_delta: float) -> void:
	if not sampling:
		return
	ticks += 1
	if phys_start > 0:
		sums.physics_ms += (Time.get_ticks_usec()-phys_start)*0.001
	if seats > 1:
		if slot == 0:
			for k in previous:
				var v: int = Net.session.sent_bytes[k]
				if previous[k] != v:
					rpc_counts[k] += 1
					previous[k] = v
		elif Net.session._p_acc == 0.0:
			rpc_counts.players += 1


func _process(_delta: float) -> void:
	if name != "PassDriver":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.god_mode = true
	if slot > 0 and Net.session != null and not Net.session.begun:
		# A quick headless client can report before the host has attached
		# its session. Repeat the ready signal outside measured windows only.
		load_retry -= _delta
		if load_retry < 0.0 and not sampling:
			load_retry = 2.0
			Net.session.report_loaded()
	if get_tree().current_scene is LoadingScreen:
		get_tree().current_scene.set("_skip_min",true)
	if not sampling:
		return
	var now := Time.get_ticks_usec()
	var elapsed := (now-started)*0.000001
	if last == started:
		last = now
		return
	samples.append((now-last)*0.001)
	last = now
	var vp := get_viewport().get_viewport_rid()
	sums.render_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	sums.gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	sums.process_ms += (now-frame_start)*0.001
	sums.draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	sums.triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	if elapsed < seconds or samples.size() < 100:
		return
	sampling = false
	var bytes := _traffic()
	for k in sums:
		sums[k] /= samples.size()
	samples.sort()
	var worst := samples.slice(samples.size()-ceili(samples.size()*0.01))
	var frame := sum(samples)/samples.size()
	var map := get_tree().current_scene as MapRoot
	var row := {"map":current_map,"round":current_round,"seats":seats,"slot":slot,
		"fps":1000.0/frame,"ms":frame,"low":1000.0*worst.size()/sum(worst),
		"frames":samples.size(),"ticks":ticks/elapsed,"rpc":rpc_counts,"seconds":elapsed,
		"rx":bytes[0]/1024.0/elapsed,"tx":bytes[1]/1024.0/elapsed,
		"ram":OS.get_static_memory_usage()/1048576.0,"vram":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,
		"zombies":map.director.active_zombies().size(),"adapter":RenderingServer.get_video_adapter_name(),
		"resolution":str(get_viewport().size),"scale":get_viewport().scaling_3d_scale}
	row.merge(sums)
	print("BENCH_ROW ", JSON.stringify(row))
	if slot != 0:
		_finished.rpc_id(1)


func sum(data: PackedFloat64Array) -> float:
	var total := 0.0
	for v in data:
		total += v
	return total
