extends Node
## Run with -- --one-front. Check both normal starts and every rehearsal in
## one process. Only the bomber button loads a full map for the staging checks.
const Menu := preload("res://gravelight/ui/main_menu.tscn")
const Lesson := preload("res://gravelight/ui/front_practice.gd")
var errors := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_shortcuts.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shortcuts.cfg"
	GLSettings.values["egg_mode"] = "off"
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("[shortcuts] ", "PASS " if ok else "FAIL ", label)
	errors += int(not ok)


func wait_frames(ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame


func run() -> void:
	var menu = Menu.instantiate()
	# Batch smoke runners omit user arguments. In that case verify the batch
	# script's switch before reproducing its launch choice.
	if "--one-front" not in OS.get_cmdline_user_args():
		menu._shortcuts = FileAccess.get_file_as_string("res://Play.bat").contains(" -- --one-front")
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await wait_frames(3)
	check(menu.column == "One Front", "Play.bat column")
	if errors:
		get_tree().quit(1)
		return
	for i in 2:
		var key: String = MenuCharacter.FRONTS[i][0]
		menu._links.get_child(i + 2).pressed.emit()
		var page: MenuCharacter = menu._screen
		await wait_frames(4)
		page._pick("dutch")
		await wait_frames(4)
		var focus := get_viewport().gui_get_focus_owner()
		check(is_instance_valid(focus) and focus.name == key and page.start_on_front == key and ResourceLoader.exists(MenuCharacter.scene_of(key)),
			"survivor, squad and correct start " + key)
		page.close()
		await wait_frames(30)
	for selector: String in Lesson.LESSONS:
		menu.show_column(selector, false)
		await wait_frames(2)
		check(menu._links.get_child_count() == Lesson.LESSONS[selector].size() + 1, selector)
	check(ResourceLoader.exists(Lesson.BELL_MAP), "bell scene present")
	menu.show_column("Air travel test", false)
	await wait_frames(2)
	menu._links.get_child(0).pressed.emit()
	for i in 36000:
		await get_tree().process_frame
		if get_tree().current_scene is MapRoot:
			break
	var map := get_tree().current_scene as MapRoot
	check(map != null and map.has_node("PracticeSetup"), "practice map loaded")
	if map == null or not map.has_node("PracticeSetup"):
		get_tree().quit(1)
		return
	await wait_frames(25)
	var scene := map.get_node("PracticeSetup") as Lesson
	var p := map.player
	check(ProfileSave.practice and not ProfileSave.cur_match.active and not map.auto_rounds, "no profile progress")
	var bomber = map.get_node("FrontBomber")
	check(bomber.unlocked() and Economy.get_scrip(1) >= int(bomber.link.cost) and p._probe_interactable() == bomber.terminals[0], "live transport radio")
	Lesson.choice = "fighter"
	scene._air()
	await wait_frames(12)
	var jet: Ho229Airframe = JetHub.find(get_tree()).front.jet
	check(p._probe_interactable() == jet and jet.can_interact(p) and map.players.size() == 2, "flyable wing and escort")
	# The remaining lessons launch solo. Retire the escort before jumping
	# directly across locked shafts, as a new map load normally does.
	map.squad.process_mode = Node.PROCESS_MODE_DISABLED
	for brain: BotBrain in map.squad.brains:
		brain.set_physics_process(false)
	for i in 3:
		scene._bell(i)
		await wait_frames(12)
		var altar: Lesson.Bell = map.get_node("TheDeep").bells[i]
		check(altar.can_interact(p) and p._probe_interactable() == altar, "use ray at altar " + str(i))
	var tank = map.get_node("FrontArmour")
	for model in ["tiger","is2"]:
		scene._armour(model)
		check(tank.state == &"warning" and p.weapons.find_weapon_base(&"panzerschreck") != null, "approaching " + model)
		tank._finish(false)
	check(ProfileSave.practice and not ProfileSave.cur_match.active, "practice still isolated")
	map.queue_free()
	await wait_frames(10)
	print("[shortcuts] RESULT ", "PASS" if errors == 0 else "FAIL")
	get_tree().quit(errors)
