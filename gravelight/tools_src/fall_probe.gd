extends Node
## UPDATE 27b (T-376): the fall probe. Falls from `--h` m (400) on a flat 4 km floor, per level and seed, by a
## scripted defender (FallDefender: reacts to each tell after 0.35 s, 2 degrees of wander, the start loadout's
## pistol, the knife on a latch) and by a pilot who does nothing. One `[fallprobe]` line a fall, then a table per
## level and pilot: dives, dives beaten off, health at landing, canopy at landing, downs, the fall's length, and what
## the fall costs a physics frame (FallDemons.advance: the canopy, the director, the demons' brains), headless.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/fall_probe.tscn -- \
##       --seeds=10 --levels=easy,assisted,direct --pilots=defender,none --h=400
## RESULT is always PASS: it measures, it does not judge.

var seeds: int = 10
var h: float = 400.0
var levels: PackedStringArray = ["easy", "assisted", "direct"]
var pilots: PackedStringArray = ["defender", "none"]
var _host: Node3D
var _rows: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.trim_prefix("--seeds="))
		elif a.begins_with("--h="):
			h = float(a.trim_prefix("--h="))
		elif a.begins_with("--levels="):
			levels = a.trim_prefix("--levels=").split(",")
		elif a.begins_with("--pilots="):
			pilots = a.trim_prefix("--pilots=").split(",")
	_run.call_deferred()


func _run() -> void:
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.player_ids = [1]
	var ids: Array[int] = [1]
	Economy.reset(ids)
	GLSettings.values["gore"] = "off"
	_host = Node3D.new()
	add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(6000, 2, 6000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	await get_tree().physics_frame
	for lv: String in levels:
		for pl: String in pilots:
			for sd: int in range(1, seeds + 1):
				await _one(lv, pl, sd)
	_table()
	print("[fallprobe] RESULT PASS (measured %d falls)" % _rows.size())
	get_tree().quit(0)


func _one(lv: String, pl: String, sd: int) -> void:
	GLSettings.values["jet_assist_level"] = lv
	var p: Player = Player.new()
	p.player_id = 1
	p.bot_driven = true
	_host.add_child(p)
	await get_tree().physics_frame
	var c: Parachute = Parachute.drop(p, Vector3(0, h, 0), Vector3(0, 0, -20))
	FallDemons.seed_next = sd * 7919 + (0 if pl == "defender" else 1)
	var fd: FallDemons = FallDemons.begin(c, p, null)
	fd.manual = true
	var dfd: FallDefender = FallDefender.new(sd) if pl == "defender" else null
	var out: Array = [{}]
	fd.finished.connect(func(s: Dictionary) -> void: out[0] = s.duplicate())
	var frames: int = 0
	var us: int = 0
	var us_max: int = 0
	while (out[0] as Dictionary).is_empty() and frames < 60 * 300:
		await get_tree().physics_frame
		if not is_instance_valid(fd):
			break
		if dfd != null:
			dfd.tick(fd, 1.0 / 60.0)
		var t0: int = Time.get_ticks_usec()
		fd.advance(1.0 / 60.0)
		var dt_us: int = Time.get_ticks_usec() - t0
		us += dt_us
		us_max = maxi(us_max, dt_us)
		frames += 1
	var s: Dictionary = out[0]
	var row: Dictionary = {"level": lv, "pilot": pl, "seed": sd, "dives": int(s.get("dives", 0)), "beaten": int(s.get("beaten", 0)),
		"kills": int(s.get("kills", 0)), "claws": int(s.get("claws", 0)), "tears": int(s.get("tears", 0)), "latches": int(s.get("latches", 0)),
		"knifed": int(s.get("knifed", 0)), "bites": int(s.get("bites", 0)), "hp": float(s.get("hp_land", 0.0)) / maxf(1.0, p.max_hp),
		"canopy": float(s.get("canopy_land", 1.0)), "downed": bool(s.get("downed", false)) or p.downed, "length": float(s.get("length", 0.0)),
		"land_dmg": float(s.get("land_dmg", 0.0)), "us": float(us) / maxf(1.0, frames), "us_max": us_max, "shots": int(s.get("shots", 0)), "hits": int(s.get("hits", 0))}
	_rows.append(row)
	print("[fallprobe] %s %s seed %d: dives %d beaten %d (kills %d) claws %d tears %d latches %d (knifed %d, bites %d) hp %.0f%% canopy %.0f%% downed %s length %.1f s land %.0f shots %d hits %d cost %.0f us (max %d)" % [
		lv, pl, sd, row["dives"], row["beaten"], row["kills"], row["claws"], row["tears"], row["latches"], row["knifed"], row["bites"],
		float(row["hp"]) * 100.0, float(row["canopy"]) * 100.0, str(row["downed"]), row["length"], row["land_dmg"], row["shots"], row["hits"], row["us"], us_max])
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.queue_free()
	if is_instance_valid(c):
		c.queue_free()
	p.queue_free()
	await get_tree().physics_frame


func _table() -> void:
	print("[fallprobe] | level | pilot | falls | dives | beaten off | health at landing (mean / min) | canopy at landing | downs | length (s) | cost us/frame (mean / max) |")
	print("[fallprobe] |---|---|---|---|---|---|---|---|---|---|")
	for lv: String in levels:
		for pl: String in pilots:
			var rs: Array = _rows.filter(func(r: Dictionary) -> bool: return r["level"] == lv and r["pilot"] == pl)
			if rs.is_empty():
				continue
			var n: float = float(rs.size())
			var dv: float = 0.0
			var bt: float = 0.0
			var hp: float = 0.0
			var hpmin: float = 9.0
			var cn: float = 0.0
			var dn: int = 0
			var ln: float = 0.0
			var us: float = 0.0
			var usmax: int = 0
			for r: Dictionary in rs:
				dv += r["dives"]
				bt += r["beaten"]
				hp += r["hp"]
				hpmin = minf(hpmin, r["hp"])
				cn += r["canopy"]
				dn += 1 if r["downed"] else 0
				ln += r["length"]
				us += r["us"]
				usmax = maxi(usmax, r["us_max"])
			print("[fallprobe] | %s | %s | %d | %.1f | %.1f (%.0f %%) | %.0f %% / %.0f %% | %.0f %% | %d of %d | %.1f | %.0f / %d |" % [lv, pl, rs.size(), dv / n, bt / n,
				100.0 * bt / maxf(1.0, dv), 100.0 * hp / n, 100.0 * hpmin, 100.0 * cn / n, dn, rs.size(), ln / n, us / n, usmax])
