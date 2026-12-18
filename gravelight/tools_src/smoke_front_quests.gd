extends Node
## Join both authored maps in one match. Stage travel, pylon charges, the
## kill events and holdout clock. All items and sequences use the live quest
## objects. The classic smoke still covers combat, ballistics and real time.

const INN := &"map00_radio"
const MINE := &"map01_requiem"
const Ending := preload("res://gravelight/world/front_ending.gd")
var failed := false


func _ready() -> void:
	ProfileSave.path = "user://_qa_front_quests.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_front_quests.cfg"
	GLSettings.values["bot_local_ai"] = false
	Campaign.reset()
	GameState.bot_count = 1
	GameState.bot_ai_mode = "off"
	QuestManager.pending_seed = 4471
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	failed = failed or not ok
	print("[front quests] ", "PASS " if ok else "FAIL ", label)


func _run() -> void:
	var scene := (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate() as MapRoot
	scene.auto_rounds = false
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	scene.get_node("Gameplay/InnOpening").cancel()
	scene.squad.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.god_mode = true
	for i in 20:
		await get_tree().physics_frame
	var inn := scene.get_node("Gameplay")
	var mine := scene.valley.get_node("Gameplay")
	var p := scene.player
	var bot: BotBrain = scene.squad.brains[0]
	_check(QuestManager.has_quest(INN) and QuestManager.has_quest(MINE), "both quest graphs")
	_check(not bot.front.local_quest(MINE) and bot.economy._power_switch() == inn.get_node("Kellerschalter"), "Inn lever while split")
	bot.player.global_position = scene.valley.to_global(Vector3(20, 0.05, 8))
	_check(bot.front.local_quest(MINE) and bot.economy._power_switch() == mine.get_node("Hauptschalter"), "valley lever while split")
	for note in ["NoteA", "NoteB", "NoteC"]:
		(inn.get_node(note) as QuestNote).interact(p)
	var radio := inn.get_node("FieldRadio") as FieldRadio
	radio.lock_frequency("3.120")
	(mine.get_node("Hauptschalter") as PowerSwitch).interact(bot.player)
	_check(not (inn.get_node("Kellerschalter") as PowerSwitch).can_interact(p) and QuestManager.is_step_done(MINE, &"s0_power"), "shared grid")
	for node: Pylon in get_tree().get_nodes_in_group(&"pylons"):
		node.debug_attune()
	_check(QuestManager.is_step_done(MINE, &"s1_vault"), "Core Vault opens")
	for r: QuestRadio in get_tree().get_nodes_in_group(&"quest_radios"):
		if r.live:
			r.interact(bot.player)
	var board := mine.get_node("Switchboard") as Switchboard
	for digit in str(QuestManager.random_value(MINE, "code")):
		board.plug(int(digit))
	_check(QuestManager.is_step_done(MINE, &"s2b_switchboard"), "Kaltenbrunn radios and jacks")
	radio.lock_frequency("5.785")
	_check(radio.lock_frequency("7.440") == "done" and QuestManager.is_complete(INN), "Inn frequency retained across switchboard inputs")
	for part: BuildablePart in get_tree().get_nodes_in_group(&"buildable_parts"):
		if part.visible and scene.valley.is_ancestor_of(part):
			part.interact(bot.player)
	(mine.get_node("Workbench") as Workbench).interact(bot.player)
	_check(QuestManager.is_step_done(MINE, &"s3_build"), "Totenglocke")
	var notes := {}
	for bell: QuestBell in get_tree().get_nodes_in_group(&"quest_bells"):
		if bell.kind == &"chapel":
			bell.on_shot(&"m1911_up", true, 1)
		elif bell.visible:
			notes[String(bell.note)] = bell
	var altar := mine.get_node("Altar") as AltarReliquary
	GLBus.enemy_killed_at.emit(&"foreman", altar.global_position, 1)
	altar.interact(p)
	_check(QuestManager.has_item(&"music_box") and notes.size() == 4, "Chapel key, music box and four notes")
	for note in QuestManager.random_value(MINE, "melody"):
		if notes.has(str(note)):
			notes[str(note)].on_shot(&"m1911", false, 1)
	_check(QuestManager.is_step_done(MINE, &"s6_bells"), "four live bells")
	(mine.get_node("Crate_Boxcar") as MysteryCrate)._maybe_start_chase()
	var drummer := get_tree().get_first_node_in_group(&"quest_drummers") as QuestDrummer
	_check(drummer != null and drummer.global_position == scene.valley.to_global(Vector3(53.5, 0, 24)), "drummer uses Minehead route")
	if drummer != null:
		drummer.on_shot(&"m1911", false, 1)
		for node: Node in mine.get_children():
			if node is QuestPickup and node.item_id == &"nachtglas_shard":
				node.interact(p)
	var furnace := mine.get_node("Crucible") as Crucible
	_check((inn.get_node("Crucible") as Crucible)._quest_target() == &"" and furnace._quest_target() == &"crucible_shard", "only the Core accepts the shard")
	p.global_position = scene.valley.to_global(Vector3(42, -17.9, 124))
	p.velocity = Vector3.ZERO
	furnace.interact(p)
	var charge := &"s8b_charge"
	GLBus.enemy_killed.emit(&"ganger", &"torso", &"totenglocke", 1)
	GLBus.enemy_killed_at.emit(&"ganger", Vector3(34, -18, 116), 1)
	_check(not QuestManager.progress(MINE, charge), "no charge at old coordinates")
	for i in QuestManager.kill_target(QuestManager.step_def(MINE, charge)):
		GLBus.enemy_killed_at.emit(&"ganger", scene.valley.to_global(Vector3(34, -18, 116)), 1)
	_check(QuestManager.is_step_done(MINE, charge), "real Core accepts full kill count")
	furnace.interact(p)
	_check(not QuestManager.holdout_state(MINE, &"s9_heartstorm").is_empty(), "Heartstorm begins")
	QuestManager._process(120.1)
	for i in 4:
		await get_tree().physics_frame
	var heart := scene.valley.get_node("Geometry/Heart") as Node3D
	var ending: Ending
	for child: Node in scene.get_children():
		if child is Ending:
			ending = child
	_check(ending != null and ending._heart() == heart and ending._h == heart.global_position, "camera finds translated heart")
	if ending != null:
		var circuit := get_tree().get_nodes_in_group(&"power_lights")
		var spot: SpotLight3D
		for lamp: Node in circuit:
			if lamp is SpotLight3D:
				spot = lamp
		var energy := spot.light_energy if spot != null else -1.0
		ending._shot_ledger()
		ending._shot_train()
		var shot: Dictionary = ending._dir.shots.back().raw
		_check(ClimbLink._v3(shot.from) == scene.valley.to_global(Vector3(41.5, 7.5, 11)) and ClimbLink._v3(shot.look) == scene.valley.to_global(Vector3(56, 1.6, 26)), "rail yard reverse")
		ending._skip()
		_check(spot != null and spot.light_energy == energy and spot.is_in_group(&"power_lights") and get_tree().get_nodes_in_group(&"power_lights").size() == circuit.size(), "shared grid restored after Ledger and skip")
	_check(heart.scale.is_equal_approx(Vector3.ONE * 0.05), "collapse affects valley geometry")
	_check(QuestManager.is_complete(INN) and QuestManager.is_complete(MINE) and GameState.has_flag(&"requiem_complete"), "both quest endings in one match")
	print("RESULT front_quests ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
