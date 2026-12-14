extends Node
## T-385 (UPDATE 28 item 1, "hold 60 FPS and above, always"): the one-off hitch finder. Plays a real Map 0 match
## from round 1 (the rounds run on their own, the squad of 3 bots + Jakub fights, the player stands at the spawn in
## god mode), seeded, and keeps every frame's wall time with what happened in it. Every frame over 16.7 ms is
## printed with its events: a survivor's first shot of each weapon, the zombies spawned, a survivor going down and
## getting back up, voice lines, purchases, kills, rounds, the scenes and nodes that entered the tree, the engine's
## resource count change, BotProf's sections (the game's own timers: sounds and gun models loaded, the zombies'
## deaths, the bots' think and fight steps, and T-385's own sites), and the files that first came into the
## resource cache since the last look.
##
## Headless and silent (run it as tools/hitch_probe.sh does, with `--fixed-fps 60` before the `--`: every frame is
## then one physics tick and one process step with no sleep, so a frame's wall time is the CPU work of one 60 FPS
## frame without a renderer). A headless run has no renderer: shader compiles, texture uploads and first draws are
## not in these numbers (tools/gpu_bench.sh is the same round in a real window for that).
##
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/hitch_probe.tscn -- [flags]
## Flags: --secs=N (the measured window, 300), --seed=N (385), --bots=N (3), --map=<map id> (map00_crossroads),
## --preset=low|medium|high (high), --downs=a,b (window seconds at which bot 1, bot 2 .. are put down; 60,180),
## --player-down=s (the player is put down then, a bot gets them up; 120; -1 = never), --ab=t385_off (T-385's
## changes off: the "before" from the same build; no_deep: Map 0 without UPDATE 36's Deep; at_deep: the window spent in
## the Deep's Root Hall, the squad with you), --render (a real window: the GPU bench, see gpu_bench.sh; frame
## times then include the renderer and the report adds the engine's render times), --csv=<path> (every frame's row).
## The profile and settings it writes are its own `_qa_` files, never the owner's.

const SLOW_US: int = 16700
const SETTLE_S: float = 3.0   # from the map's first frame to the start of the window (the map's own warm-ups run)
const SWEEP_S: float = 1.0    # how often the resource cache is looked at outside slow frames
## Events whose frames are always printed (slow or not), with BotProf's sections in them.
const NOTABLE: Array[StringName] = [&"first shot (bot)", &"first shot (player)", &"first spawn of a kind", &"down",
	&"revive (getting back up)", &"purchase", &"player card composed", &"weapon acquired", &"round start", &"power-up", &"pipelines compiled (draw)"]
const CACHE_EXT: PackedStringArray = ["tscn", "scn", "tres", "res", "glb", "gltf", "ogg", "wav", "mp3", "png", "jpg",
	"webp", "gd", "gdshader", "obj", "mesh", "material", "anim"]

var _secs: float = 300.0
var _seed: int = 385
var _map_id: String = "map00_crossroads"
var _downs: PackedFloat32Array = [60.0, 180.0]
var _player_down: float = 120.0
var _render: bool = false
var _csv_path: String = ""
var _ab: PackedStringArray = []

var _map: MapRoot
var _t_load0: int = 0          # usec: before the map scene was loaded
var _t_inst: int = 0           # usec: the map's load + instantiate
var _first_frame_us: int = 0   # the map's first frame (its _ready and everything deferred into it)
var _t: float = 0.0            # game seconds since the map's first frame (physics ticks / 60: the same seconds in a
							   # slow software render, where a frame runs the engine's most physics steps and falls behind)
var _pf0: int = -1
var _t_prev: float = 0.0
var _cheap: bool = false
## --time-signals=a,b: every listener of those GLBus signals timed as a BotProf section "sig.<signal>.<who>.<method>"
var _time_signals: PackedStringArray = ["player_revived", "weapon_fired", "enemy_spawned", "player_downed", "purchase_made", "door_opened"]
var _frame: int = 0
var _wall_prev: int = 0
var _skip_us: int = 0
var _in_window: bool = false
var _win_t0: float = 0.0
var _done: bool = false
var _settle_frames: PackedInt32Array = []   # the settle's frames (the warm-ups' cost lands here)

## per frame of the window
var _wall: PackedInt32Array = []
var _rows: PackedStringArray = []   # --csv
var _ev: PackedStringArray = []
var _kinds: Dictionary = {}         # kind -> count in this frame
var _scenes: PackedStringArray = []
var _nodes_added: int = 0
var _res_prev: int = 0
var _calib: PackedInt32Array = []
## over the window
var _slow: Array = []               # [us, line]
var _kind_frames: Dictionary = {}   # kind -> PackedInt32Array of the wall us of every frame that had it
var _kind_first: Dictionary = {}    # kind -> [us, t] of its first frame
var _fired: Dictionary = {}         # "pid:weapon" -> true
var _spawned_ids: Dictionary = {}   # enemy id -> true
var _forced: PackedStringArray = []
var _revives: PackedStringArray = []
## the resource cache: files not cached when the window began, and what came in since
var _uncached: PackedStringArray = []
var _sweep_t: float = 0.0
var _first_loads: PackedStringArray = []
var _sweep_us: int = 0
var _sweeps: int = 0
## --render (the GPU bench): the renderer's own times per frame and the pipelines compiled while drawing
var _gpu: PackedFloat32Array = []
var _rcpu: PackedFloat32Array = []
var _compiles_prev: Vector4i = Vector4i.ZERO
var _compile_frames: int = 0
var _cards_prev: int = 0
## the frame split: stamps at the first and last physics script and the first process script (usec)
var _st_a: int = 0
var _st_b: int = 0
var _st_c: int = 0
var _split: String = ""
## --scripts: every scripted node's _process taken off the engine's loop and called by this tool, timed by script
## (as perf_marks --probe does; the scripts then run at one point of the process pass, so the order moves a little):
## a slow frame names the scripts that took its time
var _scripts: bool = false
var _sgroups: Dictionary = {}       # script file -> Array of nodes
var _sframe: Dictionary = {}        # script file -> usec in this frame
var _sscan_t: float = 0.0
var _prober: Node = null
var _compiles_total: Vector4i = Vector4i.ZERO


func _ready() -> void:
	ProfileSave.path = "user://_qa_hitch_probe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_hitch_probe_settings.cfg"
	var preset: String = "high"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			_secs = maxf(5.0, float(a.substr(7)))
		elif a.begins_with("--seed="):
			_seed = int(a.substr(7))
		elif a.begins_with("--map="):
			_map_id = a.substr(6)
		elif a.begins_with("--preset="):
			preset = a.substr(9)
		elif a.begins_with("--downs="):
			_downs = PackedFloat32Array()
			for v: String in a.substr(8).split(",", false):
				_downs.append(float(v))
		elif a.begins_with("--player-down="):
			_player_down = float(a.substr(14))
		elif a.begins_with("--ab="):
			_ab = a.substr(5).split(",", false)
		elif a.begins_with("--csv="):
			_csv_path = a.substr(6)
		elif a.begins_with("--time-signals="):
			_time_signals = a.substr(15).split(",", false)
		elif a == "--scripts":
			_scripts = true
		elif a == "--render":
			_render = true
		elif a == "--cheap":   # software rendering under WSL: cheap pixels, the same things drawn (perf_marks --cheap)
			_cheap = true
	GLSettings.values["graphics_preset"] = preset
	for k: Variant in (GLSettings.PRESETS.get(preset, {}) as Dictionary).keys():
		GLSettings.values[str(k)] = GLSettings.PRESETS[preset][k]
	GLSettings.values["classic_hud"] = false
	GLSettings.values["bot_local_ai"] = false   # no Ollama
	if "t385_off" in _ab:
		HitchWarm.on = false
	if "no_deep" in _ab:   # T-422: Map 0 without the Deep (UPDATE 36): the "before" from the same build
		MapRoot.skip_deep = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000   # last in the process pass: the frame is measured from here to here
	for i: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(i, true)
	if _render:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Campaign.reset()
	GameState.character_id = &"dutch"
	GameState.bot_count = 3
	GameState.bot_ai_mode = "off"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bots="):
			GameState.bot_count = clampi(int(a.substr(7)), 0, 3)
	GameState.god_mode = true
	BotProf.on = true
	BotProf.reset()
	GLVO.set("async_start", true)   # voice lines start when a loader thread has the file, as in the windowed game
	seed(_seed)
	_connect_events()
	get_tree().node_added.connect(_on_node_added)
	process_physics_priority = 100000
	var first: Node = Node.new()   # first in both passes: stamps the start of the physics and the process scripts
	first.name = "FirstStamp"
	first.process_priority = -100000
	first.process_physics_priority = -100000
	first.process_mode = Node.PROCESS_MODE_ALWAYS
	first.set_script(_stamp_script())
	first.set("probe", self)
	add_child(first)
	print("[hitch] map %s, preset %s, seed %d, window %.0f s, bots %d, renderer %s (%s), T-385 %s" % [_map_id, preset, _seed, _secs,
		GameState.bot_count, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), "on" if HitchWarm.on else "OFF"])
	_t_load0 = Time.get_ticks_usec()
	_map = (load(Campaign.scene_for(StringName(_map_id))) as PackedScene).instantiate() as MapRoot
	_t_inst = Time.get_ticks_usec() - _t_load0
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)


func _connect_events() -> void:
	GLBus.weapon_fired.connect(func(pid: int, wid: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void:
		var key: String = "%d:%s" % [pid, wid]
		if _fired.has(key):
			_kind(&"shot")
			return
		_fired[key] = true
		var bot: bool = GameState.bot_ids.has(pid) or JakubCompanion.is_companion_pid(pid) or MapCompanion.is_companion_pid(pid)
		_kind(&"first shot (bot)" if bot else &"first shot (player)")
		_ev.append("first shot %s %s" % [_who(pid), wid]))
	GLBus.enemy_spawned.connect(func(eid: StringName, _nid: int) -> void:
		_kind(&"spawn")
		if not _spawned_ids.has(eid):
			_spawned_ids[eid] = true
			_kind(&"first spawn of a kind")
			_ev.append("first %s" % eid))
	GLBus.enemy_killed.connect(func(_e: StringName, _l: StringName, _w: StringName, _b: int) -> void: _kind(&"kill"))
	GLBus.player_downed.connect(func(pid: int) -> void:
		_kind(&"down")
		_ev.append("down %s" % _who(pid)))
	GLBus.player_revived.connect(func(pid: int, by: int) -> void:
		_kind(&"revive (getting back up)")
		_ev.append("revive %s by %s" % [_who(pid), _who(by)])
		_revives.append("t=%.1f %s by %s" % [_t - _win_t0, _who(pid), _who(by)]))
	GLBus.self_revive.connect(func(pid: int, _u: int) -> void:
		_kind(&"revive (getting back up)")
		_ev.append("self revive %s" % _who(pid)))
	GLBus.vo_line_started.connect(func(line_id: StringName, speaker: StringName, _x: String, _d: float) -> void:
		_kind(&"voice line")
		_ev.append("vo %s:%s" % [speaker, line_id]))
	GLBus.purchase_made.connect(func(pid: int, item: StringName, _c: int) -> void:
		_kind(&"purchase")
		_ev.append("buy %s %s" % [_who(pid), item]))
	GLBus.weapon_acquired.connect(func(pid: int, wid: StringName, src: StringName) -> void:
		_kind(&"weapon acquired")
		_ev.append("weapon %s %s (%s)" % [_who(pid), wid, src]))
	GLBus.round_started.connect(func(n: int, _s: bool) -> void:
		_kind(&"round start")
		_ev.append("round %d" % n))
	GLBus.powerup_spawned.connect(func(id: StringName, _p: Vector3) -> void:
		_kind(&"power-up")
		_ev.append("powerup %s" % id))
	GLBus.explosion.connect(func(_p: Vector3, _r: float) -> void: _kind(&"explosion"))


func _kind(k: StringName) -> void:
	_kinds[k] = int(_kinds.get(k, 0)) + 1


func _who(pid: int) -> String:
	if pid == 1:
		return "player"
	var ch: Variant = GameState.characters.get(pid, null)
	if ch != null:
		return "%s(p%d)" % [str(ch), pid]
	if JakubCompanion.is_companion_pid(pid):
		return "jakub(p%d)" % pid
	return "p%d" % pid


func _on_node_added(n: Node) -> void:
	_nodes_added += 1
	if n.scene_file_path != "" and _scenes.size() < 8:
		_scenes.append(n.scene_file_path.get_file().get_basename())


func _physics_process(_delta: float) -> void:
	if _in_window and not _done:
		_forces()   # here, not in _process: what a forced down costs is the game's, inside the measured frame
	_st_b = Time.get_ticks_usec()


func stamp_physics() -> void:
	if _st_a == 0 or _st_a < _wall_prev:
		_st_a = Time.get_ticks_usec()   # the first physics step of this frame


func stamp_process() -> void:
	_st_c = Time.get_ticks_usec()


static func _prober_script() -> GDScript:
	var g: GDScript = GDScript.new()
	g.source_code = "extends Node
var probe: Node
func _process(d: float) -> void:
	probe.run_scripts(d)
"
	g.reload()
	return g


## --scripts: takes the processing scripted nodes of the tree (outside this tool) off the engine's process loop.
func _scan_scripts() -> void:
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		var s: Script = n.get_script() as Script
		if s == null or n == self or is_ancestor_of(n) or not n.is_processing() or not n.has_method(&"_process"):
			continue
		var key: String = s.resource_path.get_file()
		if key == "":
			key = n.get_class() + "(inline)"
		if not _sgroups.has(key):
			_sgroups[key] = []
		n.set_process(false)
		(_sgroups[key] as Array).append(n)


## --scripts: calls the taken nodes' _process, timed by script (the prober node calls it once a frame).
func run_scripts(delta: float) -> void:
	_sscan_t -= delta
	if _sscan_t <= 0.0:
		_sscan_t = 0.5
		var s0: int = Time.get_ticks_usec()
		_scan_scripts()
		_skip_us += Time.get_ticks_usec() - s0
	for key: String in _sgroups:
		var arr: Array = _sgroups[key]
		var t0: int = Time.get_ticks_usec()
		var i: int = 0
		while i < arr.size():
			var n: Variant = arr[i]
			if not is_instance_valid(n) or not (n as Node).is_inside_tree():
				arr.remove_at(i)
				continue
			if (n as Node).can_process():
				(n as Node).call(&"_process", delta)
			i += 1
		var el: int = Time.get_ticks_usec() - t0
		if el > 0:
			_sframe[key] = int(_sframe.get(key, 0)) + el


func _scripts_text(top: int) -> String:
	if _sframe.is_empty():
		return ""
	var keys: Array = _sframe.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(_sframe[a]) > int(_sframe[b]))
	var out: PackedStringArray = []
	for k: String in keys.slice(0, top):
		out.append("%s %.2f" % [k, int(_sframe[k]) / 1000.0])
	return " | scripts: " + ", ".join(out)


static func _stamp_script() -> GDScript:
	var g: GDScript = GDScript.new()
	g.source_code = "extends Node
var probe: Node
func _physics_process(_d: float) -> void:
	probe.stamp_physics()
func _process(_d: float) -> void:
	probe.stamp_process()
"
	g.reload()
	return g


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _done or _map == null or not _map.is_inside_tree():
		return
	var now: int = Time.get_ticks_usec()
	var wall: int = maxi(0, now - _wall_prev - _skip_us) if _wall_prev != 0 else 0
	# the split (ms): before the physics scripts (the last frame's drawing, the servers' sync), the physics scripts,
	# between them and the process scripts (the physics and navigation servers' step), the process scripts
	_split = "split %.1f/%.1f/%.1f/%.1f" % [maxi(0, _st_a - _wall_prev - _skip_us) / 1000.0, maxi(0, _st_b - _st_a) / 1000.0,
		maxi(0, _st_c - _st_b) / 1000.0, maxi(0, now - _st_c) / 1000.0] if _wall_prev != 0 and _st_a > _wall_prev else ""
	_st_a = 0
	if _frame == 0:
		_first_frame_us = now - _t_load0 - _t_inst
	_wall_prev = now
	_skip_us = 0
	_frame += 1
	if _pf0 < 0:
		_pf0 = Engine.get_physics_frames()
	_t_prev = _t
	_t = float(Engine.get_physics_frames() - _pf0) / float(Engine.physics_ticks_per_second)
	if _cheap and _frame % 30 == 1:
		_cheap_pixels()
	var s0: int = Time.get_ticks_usec()
	if not _in_window:
		if _frame > 1:
			_settle_frames.append(wall)
		if _t >= SETTLE_S and _map.player != null:
			_begin_window()
	else:
		_frame_done(wall)
		if _t - _win_t0 >= _secs:
			_finish()
			return
	_ev.clear()
	_sframe.clear()
	_kinds.clear()
	_scenes.clear()
	_nodes_added = 0
	BotProf.begin_tick()
	_skip_us += Time.get_ticks_usec() - s0


func _begin_window() -> void:
	_in_window = true
	_win_t0 = _t
	if "at_deep" in _ab and _map.has_node("TheDeep"):   # T-422: the window spent in the Deep's Galleries (Root Hall)
		_map.player.global_position = Vector3(10.0, -9.9, 11.0)
		for v: Variant in _map.players.values():
			if v != _map.player and v is Player:
				(v as Player).global_position = Vector3(9.0 + randf() * 2.0, -9.9, 12.5)
	var s0: int = Time.get_ticks_usec()
	var stack: PackedStringArray = ["res://gravelight", "res://core", "res://assets", "res://data", "res://addons"]
	while not stack.is_empty():
		var dir: String = stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		var da: DirAccess = DirAccess.open(dir)
		if da == null:
			continue
		for sub: String in da.get_directories():
			if not sub.begins_with(".") and not (dir == "res://addons" and sub == "gut"):
				stack.append(dir + "/" + sub)
		for f: String in da.get_files():
			if CACHE_EXT.has(f.get_extension()) and not ResourceLoader.has_cached(dir + "/" + f):
				_uncached.append(dir + "/" + f)
	_res_prev = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	_compiles_prev = _pipeline_compiles()
	_cards_prev = PlayerCard.composed
	for sname: String in _time_signals:
		_wrap_listeners(StringName(sname))
	if _scripts:
		_prober = Node.new()
		_prober.name = "ScriptProber"
		_prober.process_mode = Node.PROCESS_MODE_ALWAYS
		_prober.set_script(_prober_script())
		_prober.set("probe", self)
		add_child(_prober)
		_scan_scripts()
	var settle: Array = Array(_settle_frames)
	settle.sort()
	print("[hitch] load: scene load + instantiate %.0f ms, the map's first frame %.0f ms, the settle (%d frames, %.1f s): sum %.0f ms, worst %.1f ms; files not yet cached %d (listed in %.0f ms)" % [
		_t_inst / 1000.0, _first_frame_us / 1000.0, _settle_frames.size(), SETTLE_S, _sum(_settle_frames) / 1000.0,
		(int(settle[settle.size() - 1]) if not settle.is_empty() else 0) / 1000.0, _uncached.size(), (Time.get_ticks_usec() - s0) / 1000.0])
	print("[hitch] HitchWarm at load: %s" % str(HitchWarm.last_stats))
	print("[hitch] window begins: round %d, bots %d, brains %d" % [RoundManager.current_round, GameState.bot_ids.size(),
		_map.squad.brains.size() if _map.squad != null else 0])


## Puts a timer round every listener of the GLBus signal `sname` (taken off and put back in the same order, each
## wrapped in a lambda that adds its time to BotProf as "sig.<signal>.<script>.<method>"). This tool's own
## listeners are left alone. Measuring only: the listeners run as before, in the same order.
func _wrap_listeners(sname: StringName) -> void:
	if not GLBus.has_signal(sname):
		return
	var conns: Array = GLBus.get_signal_connection_list(sname)
	for c: Dictionary in conns:
		var cb: Callable = c["callable"]
		var obj: Object = cb.get_object()
		if obj == self or not cb.is_valid():
			continue
		var who: String = obj.get_script().resource_path.get_file().get_basename() if obj != null and obj.get_script() != null else (obj.get_class() if obj != null else "?")
		var sec: StringName = StringName("sig.%s.%s.%s" % [sname, who, cb.get_method()])
		GLBus.disconnect(sname, cb)
		var timed: Callable = func(a: Variant = null, b: Variant = null, c3: Variant = null, d: Variant = null, e: Variant = null) -> void:
			var pt: int = BotProf.t()
			var args: Array = [a, b, c3, d, e].slice(0, cb.get_argument_count())
			cb.callv(args)
			BotProf.add(sec, pt)
		GLBus.connect(sname, timed, int(c["flags"]))


## Newly cached files since the last look (cost kept out of the frame times).
func _sweep() -> PackedStringArray:
	var s0: int = Time.get_ticks_usec()
	var got: PackedStringArray = []
	var keep: PackedStringArray = []
	for p: String in _uncached:
		if ResourceLoader.has_cached(p):
			got.append(p.trim_prefix("res://"))
		else:
			keep.append(p)
	_uncached = keep
	_sweep_us += Time.get_ticks_usec() - s0
	_sweeps += 1
	return got


func _frame_done(wall: int) -> void:
	var c0: int = Time.get_ticks_usec()   # the machine's noise: a fixed loop of about 0.05 ms
	var acc: int = 0
	for ci: int in 2000:
		acc += ci * ci
	_calib.append(Time.get_ticks_usec() - c0)
	_wall.append(wall)
	var res: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var dres: int = res - _res_prev
	_res_prev = res
	var tw: float = _t - _win_t0
	if PlayerCard.composed != _cards_prev:   # a Player Card composed in this frame (T-385's first find)
		_kind(&"player card composed")
		_ev.append("cards composed %d" % (PlayerCard.composed - _cards_prev))
		_cards_prev = PlayerCard.composed
	var rtxt: String = ""
	if _render:
		var vp: RID = get_viewport().get_viewport_rid()
		var g: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var rc: float = RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		_gpu.append(g)
		_rcpu.append(rc)
		var comp: Vector4i = _pipeline_compiles()
		var dc: Vector4i = comp - _compiles_prev
		_compiles_prev = comp
		if dc != Vector4i.ZERO:
			_compile_frames += 1
			_compiles_total += dc
			_kind(&"pipelines compiled (draw)" if dc.z > 0 else &"pipelines compiled")
		rtxt = " gpu %.1f render-cpu %.1f compiles(mesh,surface,draw,spec) %s" % [g, rc, str(dc)]
	for k: StringName in _kinds:
		if not _kind_frames.has(k):
			_kind_frames[k] = PackedInt32Array()
			_kind_first[k] = [wall, tw]
		var kf: PackedInt32Array = _kind_frames[k]
		kf.append(wall)
		_kind_frames[k] = kf
	_sweep_t -= _t - _t_prev
	var slow: bool = wall > SLOW_US
	if slow or _sweep_t <= 0.0:
		_sweep_t = SWEEP_S
		var got: PackedStringArray = _sweep()
		for p: String in got:
			_first_loads.append("t=%.2f%s %s" % [tw, " SLOW" if slow else "", p])
		if slow:
			var kinds: PackedStringArray = []
			for k: StringName in _kinds:
				kinds.append("%s x%d" % [k, int(_kinds[k])])
			var line: String = "t=%.2f %.1f ms (%s)%s res %+d nodes +%d%s | %s | %s | %s%s%s" % [
				tw, wall / 1000.0, _split, rtxt, dres, _nodes_added, (" " + str(Array(_scenes))) if not _scenes.is_empty() else "",
				", ".join(kinds), "; ".join(_ev.slice(0, 10)), BotProf.tick_text(6), _scripts_text(5),
				(" | new in cache: " + ", ".join(got.slice(0, 8))) if not got.is_empty() else ""]
			_slow.append([wall, line])
			print("[hitch] SLOW " + line)
	if not slow:
		for k: StringName in NOTABLE:
			if _kinds.has(k):
				print("[hitch] EVENT t=%.2f %.1f ms (%s)%s | %s | %s%s" % [tw, wall / 1000.0, _split, rtxt, "; ".join(_ev.slice(0, 8)), BotProf.tick_text(6), _scripts_text(4)])
				break
	if _csv_path != "":
		_rows.append("%.3f,%d,%d,%d,\"%s\"" % [tw, wall, dres, _nodes_added, " ".join(PackedStringArray(_kinds.keys()))])


## The forced events: bots put down at --downs, the player at --player-down (a bot gets them back up).
func _forces() -> void:
	var tw: float = float(Engine.get_physics_frames() - _pf0) / float(Engine.physics_ticks_per_second) - _win_t0
	var tp: float = tw - 1.0 / float(Engine.physics_ticks_per_second)
	for i: int in _downs.size():
		if tp < _downs[i] and tw >= _downs[i]:
			var bots: Array = get_tree().get_nodes_in_group(&"bots")
			if i < bots.size():
				var b: Player = bots[i] as Player
				if b != null and not b.downed:
					b.down()
					_forced.append("t=%.1f down %s" % [tw, _who(b.player_id)])
	if _player_down >= 0.0 and tp < _player_down and tw >= _player_down and _map.player != null and not _map.player.downed:
		_map.player.down()
		_forced.append("t=%.1f down player" % tw)


func _finish() -> void:
	_done = true
	var w: Array = Array(_wall)
	w.sort()
	var n: int = w.size()
	var over: Array = [0, 0, 0, 0]
	for x: int in _wall:
		if x > SLOW_US:
			over[0] += 1
		if x > 20000:
			over[1] += 1
		if x > 33300:
			over[2] += 1
		if x > 50000:
			over[3] += 1
	print("[hitch] frames %d, mean %.2f ms, p50 %.2f, p95 %.2f, p99 %.2f, p99.9 %.2f, worst %.1f ms" % [n, _sum(_wall) / 1000.0 / maxf(1.0, n),
		_pct(w, 0.5), _pct(w, 0.95), _pct(w, 0.99), _pct(w, 0.999), _pct(w, 1.0)])
	print("[hitch] frames over 16.7 ms: %d, over 20: %d, over 33.3: %d, over 50: %d" % over)
	var c: Array = Array(_calib)
	c.sort()
	print("[hitch] noise (a fixed 2000-step loop): median %.3f ms, p99 %.3f, worst %.3f (0.03-0.04 = a quiet machine)" % [_pct(c, 0.5), _pct(c, 0.99), _pct(c, 1.0)])
	if _render:
		var g: Array = Array(_gpu)
		g.sort()
		var r: Array = Array(_rcpu)
		r.sort()
		print("[hitch] renderer: %s on %s; GPU ms p50 %.2f p99 %.2f worst %.1f; render CPU ms p50 %.2f p99 %.2f worst %.1f; frames that compiled pipelines %d (mesh %d, surface %d, draw %d, specialization %d)" % [
			RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), _pctf(g, 0.5), _pctf(g, 0.99), _pctf(g, 1.0),
			_pctf(r, 0.5), _pctf(r, 0.99), _pctf(r, 1.0), _compile_frames, _compiles_total.x, _compiles_total.y, _compiles_total.z, _compiles_total.w])
		print("[hitch] FPS from the frame times: mean %.1f, 1%% low %.1f" % [1000.0 / maxf(0.001, _sum(_wall) / 1000.0 / maxf(1.0, n)), 1000.0 / maxf(0.001, _pct(w, 0.99))])
	print("[hitch] by event (frames that had it: count, median ms, worst ms, over 16.7 ms, its first frame ms at t):")
	var ks: Array = _kind_frames.keys()
	ks.sort()
	for k: StringName in ks:
		var a: Array = Array(_kind_frames[k])
		a.sort()
		var o: int = 0
		for x: int in a:
			if x > SLOW_US:
				o += 1
		print("[hitch]   %-26s %5d  %6.2f  %6.1f  %4d   first %.1f ms at %.1f s" % [k, a.size(), _pct(a, 0.5), _pct(a, 1.0), o,
			int(_kind_first[k][0]) / 1000.0, float(_kind_first[k][1])])
	print("[hitch] forced: %s; revives: %s" % [str(Array(_forced)), str(Array(_revives))])
	_slow.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	print("[hitch] the worst frames:")
	for e: Array in _slow.slice(0, 25):
		print("[hitch]   " + str(e[1]))
	print("[hitch] files first cached in the window (%d; %d looks, %.1f ms each):" % [_first_loads.size(), _sweeps, _sweep_us / 1000.0 / maxf(1.0, _sweeps)])
	for s: String in _first_loads.slice(0, 120):
		print("[hitch]   " + s)
	print("[hitch] BotProf over the window:")
	for s: String in BotProf.report().slice(0, 60):
		print("[hitch]   " + s)
	print("[hitch] end: round %d, zombies up %d" % [RoundManager.current_round, _map.director.active_zombies().size() if _map.director != null else -1])
	if _csv_path != "":
		var f: FileAccess = FileAccess.open(_csv_path, FileAccess.WRITE)
		if f != null:
			f.store_line("t,wall_us,res_delta,nodes_added,events")
			for r: String in _rows:
				f.store_line(r)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	get_tree().quit()


## --cheap: cheap pixels for software rendering (3D at a quarter scale, no AA, no SDFGI / SSIL / SSAO / SSR /
## volumetric fog / glow, small shadow atlases); the same objects are drawn.
func _cheap_pixels() -> void:
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = 0.25
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	vp.positional_shadow_atlas_size = 256
	RenderingServer.directional_shadow_atlas_set_size(256, true)
	var we: WorldEnvironment = _map.find_child("WorldEnvironment", true, false) as WorldEnvironment if _map != null else null
	if we != null and we.environment != null:
		var env: Environment = we.environment
		env.sdfgi_enabled = false
		env.ssil_enabled = false
		env.ssao_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.glow_enabled = false


## Pipeline compilations so far (canvas + mesh, surface, draw, specialization): "draw" ones stall the frame.
static func _pipeline_compiles() -> Vector4i:
	return Vector4i(int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)), int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)))


static func _pctf(sorted: Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	return float(sorted[clampi(int(ceil(q * sorted.size())) - 1, 0, sorted.size() - 1)])


static func _sum(a: PackedInt32Array) -> float:
	var s: float = 0.0
	for x: int in a:
		s += x
	return s


static func _pct(sorted: Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	return int(sorted[clampi(int(ceil(q * sorted.size())) - 1, 0, sorted.size() - 1)]) / 1000.0
