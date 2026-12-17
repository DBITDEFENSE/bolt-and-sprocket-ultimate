extends Node
## --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_horde_paths.tscn
## Make a full field of chasers ask for the same work at the same instant.
## Advance the decision clocks manually to test call counts, not frame rate.
const DT := 1.0 / 60.0
var failures := 0
var horde: Array[Zombie] = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_horde_paths_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_horde_paths_settings.cfg"
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["homage_bosses"] = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("[horde-paths] %s %s" % ["PASS" if ok else "FAIL", label])


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	GameState.god_mode = true
	GameState.open_zone(&"FLUGFELD")
	map.player.global_position = Vector3(-210, 0.05, 66)
	for i in 20:
		await get_tree().physics_frame
	var dir := map.director
	dir.set_physics_process(false)
	var n := RoundManager.max_active()
	RoundManager.current_round = 32
	RoundManager.state = RoundManager.State.ROUND
	RoundManager.round_total = n
	RoundManager.to_spawn = n
	for j in n:
		var pos := Vector3(-232 - (j % 6) * 1.5, 0.05, 62 + floori(j / 6.0) * 2)
		var z := dir.activate_reserved(RoundManager.take_spawn(), pos)
		if not z:
			break
		z._enter(Zombie.State.CHASE)
		z.set_physics_process(false)
		z._roam_t = 0.0
		z.target = map.player
		horde.append(z)
	_check(horde.size() == n and RoundManager.alive == n, "%d live late-round enemies" % n)
	if horde.size() < n:
		get_tree().quit(1)
		return

	BotProf.on = true
	BotProf.reset()
	var peak := 0
	for i in n:
		await get_tree().physics_frame
		var before := int(BotProf._n.get(&"z.roam.path", 0))
		for z in horde:
			z._roam_fallback(DT)
		peak = maxi(peak, int(BotProf._n.get(&"z.roam.path", 0)) - before)
	var calls := int(BotProf._n.get(&"z.roam.path", 0))
	_check(peak == 1 and calls == n, "open-ground probes %d total, %d peak per tick" % [calls, peak])

	var goal := map.player.global_position
	for i in 5:
		dir._update_stranded(1.0)
	var waiting := 0
	for z in horde:
		if z._stall_repath and z._agent.target_position != goal:
			waiting += 1
	_check(waiting == n, "simultaneous retries wait for the movement budget")
	var budget := int(GLData.table("enemies")["repath"]["budget_per_frame"])
	var retargets := 0
	for i in ceili(float(n) / budget):
		await get_tree().physics_frame
		Zombie.repath_budget = budget
		for z in horde:
			z._nav_move(goal, 0.0, DT, 0.75)
		retargets += budget - Zombie.repath_budget
	var reused := 0
	for z in horde:
		if z._following_open_route(goal):
			reused += 1
		z._roam_t = 0.0
		z._roam_fallback(DT)
	_check(retargets == n and reused == n, "budgeted retries %d, reusable paths %d" % [retargets, reused])
	_check(BotProf._n.get(&"z.roam.path", 0) == calls, "fresh routes avoid duplicate outdoor searches")
	BotProf.on = false

	# Re-baseline the new paths, hold all 24 still and step through a
	# second timeout. The first body relocates now, the rest take turns.
	for z in horde:
		z.reset_progress()
	for i in 9:
		dir._update_stranded(1.0)
	_check(dir.stranded_relocations == 1 and dir._pending_stalls.size() == n - 1, "one recovery on the timeout tick")
	for i in n:
		await get_tree().physics_frame
		dir._update_stranded(DT)
	_check(dir.stranded_relocations == n and dir._pending_stalls.is_empty(), "all recoveries complete in %d ticks" % n)
	_check(RoundManager.remaining() == n, "recovery preserved the full wave")
	print("[horde-paths] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(failures)
