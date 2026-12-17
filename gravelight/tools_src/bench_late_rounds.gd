extends Node
## godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --fixed-fps 60 --path . res://gravelight/tools_src/bench_late_rounds.tscn
## Single rendered client, three-player wave sizing. No simulated network peers.
## All samples use the same camera. The full-horde samples replay the same
## approach with physics, pathfinding and animation live. Only the intervening
## replacement and cleanup passes create corpses, drops and death effects.
## Append -- --late-abba to measure the same clean runway with the surviving
## decals and blood batch shown, hidden twice, then restored. GPU reads are
## diagnostic only. Compare timings within this run, not against plain runs.

const ORIGIN := Vector3(-315, 0.04, 66)
const PLAYERS := 3
const LATE_ROUND := 30
const SEED := 612081
const SAMPLES := 150
const REPLACEMENTS := 20
const KILL_INTERVAL := 30
const KITS := ["villager", "soldier", "miner", "villager", "soldier", "labstaff"]
const TIERS := ["run", "jog", "run", "sprint"]

var map: MapRoot
var dir: ZombieDirector
var cap: int
var hp: int
var pool_size: int
var actors: Array[Zombie] = []
var deaths := 0
var failed := false
var _abba := false
var _horror: HorrorLayer
var _vp: RID
var _timings: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("bench_late_rounds needs a rendered viewport")
		get_tree().quit(1)
		return
	for bus: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(bus, true)
	ProfileSave.path = "user://_bench_late_rounds_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_bench_late_rounds_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["fov"] = 80.0
	_abba = "--late-abba" in OS.get_cmdline_user_args()
	if _abba:
		GLSettings.values["gore"] = "full"
	Campaign.reset()
	GameState.bot_count = 0
	GameState.bot_ai_mode = "off"
	GameState.character_id = &"dutch"
	_run.call_deferred()


func _run() -> void:
	seed(SEED)
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	if _abba:
		# MapAmbience randomizes its own generator before deferred setup.
		var ambience := get_tree().get_first_node_in_group(&"map_ambience") as MapAmbience
		if ambience != null:
			ambience._rng.seed = SEED
		_vp = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_vp, true)
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	dir = map.director
	RoundManager.rng.seed = SEED
	RoundManager.start_game(PLAYERS)
	RoundManager.stop()
	# Keep real pickup processing. A random Blackout kills the comparison group.
	PowerupManager.rng.seed = SEED
	PowerupManager._bag.assign([&"resupply", &"double_scrip", &"resupply", &"fortify"]) # fixed formations instead of the scheduled queue
	var rounds := GLData.table("rounds")
	cap = RoundManager.max_active()
	var early := mini(cap, RoundManager.zombie_count(1, PLAYERS, rounds))
	pool_size = int(GLData.table("enemies")["pool_size"])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _wait_frames(90)
	map.get_node("Gameplay/InnOpening").cancel()
	var p := map.player
	p.set_process_unhandled_input(false)
	p.set_smooth_view(false)
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.rotation.y = PI * 0.5
	p.head.rotation.x = -0.06
	p.weapons.hide()
	p.reset_physics_interpolation()
	await _wait_frames(120)
	if _abba:
		_horror = get_tree().get_first_node_in_group(&"horror_layer") as HorrorLayer
		var day := DayCycle.of(map)
		if day != null:
			day.hold_hour(day.hour)
		var flight := FlightView.of(get_tree())
		while flight != null and flight._builder != null and not flight._builder.done():
			await RenderingServer.frame_post_draw
	print("[late] GPU=", RenderingServer.get_video_adapter_name(), " resolution=", DisplayServer.window_get_size(),
		" preset=", GLSettings.values.get("graphics_preset"), " seats_equivalent=", PLAYERS, " early=", early,
		" late_total=", RoundManager.zombie_count(LATE_ROUND, PLAYERS, rounds), " cap=", cap, " pool=", pool_size)
	# Prime the rigs and shaders before comparing the empty scene against later idle samples.
	_form(cap, LATE_ROUND)
	await _wait_frames(55)
	_release_reference()
	await _wait_frames(50)
	await _measure("idle_0", SAMPLES)
	_form(early, 1)
	await _wait_frames(20)
	await _measure("early", SAMPLES)
	_release_reference()
	var rd: Dictionary = GLData.table("anim")["ragdoll"]
	var settle := ceili(60.0 * (float(rd["corpse_seconds"][1]) + float(rd["dissolve_seconds"]) + 0.6))
	for cycle: int in 3:
		_form(cap, LATE_ROUND)
		await _wait_frames(20)
		await _measure("full_%d" % cycle, SAMPLES)
		if cycle == 2 or failed:
			break
		await _measure("replace_%d" % cycle, KILL_INTERVAL * REPLACEMENTS, true)
		for z: Zombie in actors:
			_kill(z)
		actors.clear()
		# Wait for the actual ragdoll and dissolve timers. Never force free or
		# grow the pool to disguise retained actors or effects.
		await _wait_frames(settle)
		if dir.free_count() != pool_size or dir.living_count() != 0:
			failed = true
		await _measure("idle_%d" % (cycle + 1), SAMPLES)
		if failed:
			break
	# Wait out tags and drops before comparing the empty scene to idle_0.
	_release_reference()
	await _wait_frames(40 * 60)
	await _measure("clean", SAMPLES)
	if _abba and not failed:
		await _compare_marks()
	if not failed:
		_form(cap,LATE_ROUND)
		await _wait_frames(20)
		await _measure("full_clean", SAMPLES)
		_release_reference()
	print("[late] RESULT ", "FAIL" if failed else "PASS", " deaths=", deaths, " new_rigs=", ZombieRagdoll.built,
		" reused_rigs=", ZombieRagdoll.reused)
	get_tree().quit(1 if failed else 0)


func _compare_marks() -> void:
	# A1 is "clean". Hide the geometry only. Keep all pool slots and timers intact.
	var marks: Array[Node3D] = []
	if _horror != null:
		for decal: Decal in _horror._decals:
			if decal.is_visible_in_tree():
				marks.append(decal)
	var count := Effects.gore.live_total()
	if count > 0 and Effects.gore._mmi.is_visible_in_tree():
		marks.append(Effects.gore._mmi)
	if marks.is_empty():
		print("[late] FAIL no visible marks to compare")
		failed = true
		return
	var camera := map.player.camera.global_transform
	for label: String in ["hidden_1", "hidden_2", "restored"]:
		var show_marks := label == "restored"
		for mark: Node3D in marks:
			mark.visible = show_marks
		await _wait_frames(20)
		await _measure(label, SAMPLES)
		for mark: Node3D in marks:
			if mark.is_visible_in_tree() != show_marks:
				failed = true
		if count != Effects.gore.live_total() or not map.player.camera.global_transform.is_equal_approx(camera):
			print("[late] FAIL changed blood count or camera during ", label)
			failed = true
	var cost: float = (_timings["clean"] + _timings["restored"] - _timings["hidden_1"] - _timings["hidden_2"]) * 0.5
	print("[late] ABBA visible minus hidden p50 = %.3f ms, restored minus clean = %.3f ms" %
		[cost, _timings["restored"] - _timings["clean"]])


func _wait_frames(n: int) -> void:
	for i: int in n:
		await RenderingServer.frame_post_draw


func _form(count: int, number: int) -> void:
	RoundManager.current_round = number
	hp = RoundManager.zombie_health(number, GLData.table("rounds"))
	dir._rng.seed = SEED
	for i: int in count:
		var z := _spawn(i)
		if z == null:
			failed = true
			break
		actors.append(z)


func _spawn(slot: int) -> Zombie:
	seed(SEED + slot)
	var col := slot % 6
	var row := floori(slot / 6.0)
	var point := ORIGIN + Vector3(-16.5 - row * 2.1, 0, (col - 2.5) * 1.52)
	var tier: String = "shamble" if RoundManager.current_round == 1 else TIERS[slot % TIERS.size()]
	var spec := {"enemy_id": "ganger", "tier": tier, "health": hp, "variant": KITS[slot % KITS.size()]}
	var z := dir.activate_reserved(spec, point)
	if z != null:
		z._enter(Zombie.State.CHASE)
		z.target = map.player
		z.global_position = point
		z.look_at(Vector3(ORIGIN.x, point.y, ORIGIN.z))
		z.reset_physics_interpolation()
	return z


func _release_reference() -> void:
	# Reference formations are live. Return them without producing a death burst.
	for z: Zombie in actors:
		z.deactivate()
		dir.on_zombie_returned(z)
	actors.clear()


func _kill(z: Zombie) -> void:
	if z.take_damage(z.max_hp * 4.0, &"torso", &"kar98k", 1, &"bullet"):
		deaths += 1
	else:
		failed = true


func _measure(label: String, frames: int, replace: bool = false) -> void:
	var sample := PackedInt64Array()
	sample.resize(frames)
	var draws := 0.0
	var objects := 0.0
	var primitives := 0.0
	var visible_calls := 0
	var shadow_calls := 0
	var gpu := 0.0
	var cpu := 0.0
	var reads := 0
	var total_us := 0
	var start := Time.get_ticks_usec()
	for i: int in frames:
		if replace and i % KILL_INTERVAL == 0:
			var slot := floori(float(i) / KILL_INTERVAL) % cap
			_kill(actors[slot])
			var next := _spawn(slot)
			if next == null:
				print("[late] FAIL replacement pool exhausted at ", i)
				failed = true
				return
			actors[slot] = next
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		sample[i] = now - start
		total_us += sample[i]
		start = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if _abba and i % 10 == 0:
			reads += 1
			visible_calls += RenderingServer.viewport_get_render_info(_vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			shadow_calls += RenderingServer.viewport_get_render_info(_vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(_vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu()
	sample.sort()
	var visible := 0
	for z: Zombie in actors:
		if z.is_visible_in_tree() and map.player.camera.is_position_in_frustum(z.global_position + Vector3.UP):
			visible += 1
	if dir.living_count() != actors.size() or not map.player.camera.current or draws == 0.0:
		failed = true
	var record := {
		"stage":label, "frames":frames, "fps":snappedf(frames * 1e6 / total_us, 0.1),
		"p50_ms":_percentile(sample, 0.5), "p95_ms":_percentile(sample, 0.95),
		"p99_ms":_percentile(sample, 0.99), "max_ms":sample[-1] / 1000.0,
		"nodes":get_tree().get_node_count(), "orphan_nodes":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"heap_mib":snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
		"video_mib":snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"draws":roundi(draws / frames), "render_objects":roundi(objects / frames), "primitives":roundi(primitives / frames),
		"living":dir.living_count(), "in_view":visible, "free":dir.free_count(),
		"drops":PowerupManager._pickups.size(), "ragdolls":ZombieRagdoll.live_count(), "deaths":deaths,
	}
	if _abba:
		_timings[label] = record.p50_ms
		record.merge({
			"visible_draws":roundi(float(visible_calls) / reads), "shadow_draws":roundi(float(shadow_calls) / reads),
			"gpu_ms":snappedf(gpu / reads, 0.001), "render_cpu_ms":snappedf(cpu / reads, 0.001),
			"decals":_horror.decal_count() if _horror != null else 0,
			"blood":Effects.gore.live_total() if Effects.gore._mmi.is_visible_in_tree() else 0,
			"physics_pairs":int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)),
		})
		if label in ["clean", "hidden_1", "hidden_2", "restored"] and (record["free"] != pool_size \
				or record.living != 0 or record.drops != 0 or record.ragdolls != 0):
			print("[late] FAIL scene still active at ", label)
			failed = true
	print("[late] ", JSON.stringify(record))


static func _percentile(samples: PackedInt64Array, q: float) -> float:
	return samples[ceili(samples.size() * q) - 1] / 1000.0
