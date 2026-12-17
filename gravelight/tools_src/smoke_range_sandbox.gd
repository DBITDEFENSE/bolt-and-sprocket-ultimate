extends Node
## Exercise the real pause screen with a throwaway profile.
var failures := 0
var panel: MenuScreen

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ProfileSave.path = "user://_qa_range_panel.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_range_panel.cfg"
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("[sandbox] ", label, " PASS" if ok else " FAIL")
	if not ok:
		failures += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func press(id: String) -> void:
	var b := panel.find_child(id, true, false) as Button
	check(b != null and not b.disabled, id)
	if b != null and not b.disabled:
		b.pressed.emit()
	await frames(3)

func pick(id: String, value: String) -> void:
	var menu := panel.find_child(id, true, false) as OptionButton
	for i in menu.item_count:
		if str(menu.get_item_metadata(i)) == value:
			menu.select(i)
			menu.item_selected.emit(i)
			return
	check(false, id + " offers " + value)

func run() -> void:
	GameState.bot_count = 0
	Campaign.reset()
	var map: MapRoot = load("res://gravelight/maps/test_range/test_range.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await frames(35)
	var save := ProfileSave.profile.duplicate(true)
	var api := preload("res://gravelight/maps/test_range/range_controls.gd").new()
	check(ProfileSave.practice, "practice from first frame")
	var pause := map.pause_menu
	pause.toggle()
	pause.set_tab(PauseMenu.TAB_SETTINGS)
	await frames(5)
	var open := pause.find_child("OpenRangeSandbox", true, false) as Button
	check(open != null, "settings has sandbox")
	if open == null:
		get_tree().quit(1)
		return
	open.pressed.emit()
	await frames(12)
	panel = pause._settings
	check(panel != null and panel.visible, "panel opens")
	if panel == null:
		get_tree().quit(1)
		return
	check(get_viewport().gui_get_focus_owner() == panel.find_child("Character",true,false), "survivor picker focused")
	(panel.find_child("Damage",true,false) as Range).value = 2.5
	await press("SetDamage")
	check(is_equal_approx(GameState.range_damage,2.5), "damage")
	(panel.find_child("Money",true,false) as Range).value = 24500
	await press("SetMoney")
	check(Economy.get_scrip(1) == 24500, "exact balance")
	pick("Character","peg")
	await press("SetCharacter")
	check(GameState.character_of(1) == &"peg", "identity")
	pick("Ability","wren")
	await press("SetAbility")
	check(GameState.character_of(1) == &"peg" and GameState.player_has_trait(1,&"wren"), "independent trait")
	for tier in [1,3,2,0]:
		pick("Gun","mp40")
		pick("Tier",str(tier))
		await press("Equip")
		var gun := map.player.weapons.current()
		check(gun.tier == tier and gun.id == (&"mp40_up" if tier else &"mp40"), "exact tier " + str(tier))
	pick("Enemy","ganger")
	(panel.find_child("Count",true,false) as Range).value = 3
	await press("Spawn")
	await frames(12)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/sandbox.jpg",0.94)
	await press("ResumeRange")
	check(not get_tree().paused and not pause.visible, "resume range")
	await frames(20)
	var group := map.director.active_zombies()
	check(group.size() == 3, "three live enemies")
	if group.size() == 3:
		var z: Zombie = group[0]
		z._enter(Zombie.State.CHASE)
		z.hp = 1000
		z.take_damage(20.0,&"torso",&"mp40",1)
		check(is_equal_approx(z.hp,950.0),"multiplied damage on target")
		z.take_damage(10000.0,&"head",&"mp40",1)
		check(not z.is_active(),"actual kill")
	var options := api.options()
	for kind: StringName in options.enemies:
		var before := map.director.active_zombies().size()
		var feedback := api.spawn(kind,1)
		check(map.director.active_zombies().size() == before + 1, str(kind) + " " + feedback)
	api.spawn(&"ganger", int(options.max_count))
	check(map.director.active_zombies().size() <= int(options.max_count), "active cap")
	var equipped := 0
	for key: StringName in options.guns:
		for tier in range(4):
			api.equip(key,tier)
			var weapon := map.player.weapons.current()
			if weapon.base_id() == key and weapon.tier == tier:
				equipped += 1
			else:
				check(false,"equip %s %d" % [key,tier])
		await frames(1)
	check(equipped == options.guns.size()*4,"all %d loadouts" % equipped)
	ProfileSave.add_xp(500)
	ProfileSave.finish_match()
	check(save == ProfileSave.profile, "profile unchanged including challenges and stats")
	print("[sandbox] RESULT ", "PASS" if failures == 0 else "FAIL", " ", failures)
	get_tree().quit(int(failures != 0))
