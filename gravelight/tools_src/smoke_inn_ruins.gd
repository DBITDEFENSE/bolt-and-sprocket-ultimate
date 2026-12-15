extends Node
## Restore the persistent collapse flag directly, without any launch,
## explosions or door mirrors. The regular evacuation smoke covers live play.
const Desk := preload("res://gravelight/world/rocket/launch_desk.gd")
const Ruins := preload("res://gravelight/world/rocket/inn_ruins.gd")
var map: MapRoot
var failures := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_inn_ruins.json"
	GLSettings.path = "user://_qa_inn_ruins.cfg"
	Campaign.reset()
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.bot_count = 0
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[ruins] ", what, "  ", "PASS" if ok else "FAIL")
	if not ok:
		failures += 1


func check_use(target: Interactable) -> void:
	var p := map.player
	p.global_position = Vector3(target.global_position.x, 0.025, target.global_position.z - 1.44)
	p.rotation.y = PI
	p.camera.look_at(target.global_position)
	for i in 3:
		await get_tree().physics_frame
	check(p._probe_interactable() == target, "can reach " + str(target.name) + " on the shelf")


func run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for i in 20:
		await get_tree().physics_frame
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	map.get_node("Gameplay/Door_Upstairs").open()
	var room := map.get_node("Gameplay/InnSurvivors") as InnSurvivors
	var guest: InnSurvivor = room.survivors.values()[0]
	var widow := map.get_node("Person_widow") as ExtraPerson
	widow.accept_favour()
	var lamp := widow.item.global_position
	var upstairs := widow.spot()
	widow._w_home = upstairs
	widow._w_goal = upstairs + Vector3.RIGHT
	widow.wander_on = true
	var old := map.get_node("Gameplay/AmmoBox_Taproom") as AmmoBox
	var taken := map.get_node("Gameplay/NoteA") as QuestNote
	taken._net_taken()
	var loft := map.get_node("Gameplay/NoteC") as QuestNote
	var loft_pos := loft.position
	map.player.interact_target = old
	map.player._set_hold_node(old)
	map.player._hold_t = 0.1
	var gift := SquadCrate.new()
	gift.position = upstairs + Vector3.RIGHT
	map.add_child(gift)
	var pouch := SquadPouch.new()
	pouch.position = upstairs + Vector3.BACK
	map.add_child(pouch)
	var desk := map.get_node("LaunchDesk") as Desk
	check(guest.visible and upstairs.y > 3.0 and old.is_in_group(&"ammo_boxes"), "occupied room before impact")
	GameState.set_flag(&"inn_destroyed")
	desk._ruin()
	check(map.player.interact_target == null and map.player._hold_node == null, "retired hold cleared")
	for i in 10:
		await get_tree().physics_frame
	check(map.get_node("BurnScar").find_children("*", "StaticBody3D", true, false).size() == Ruins.BLOCKS.size(), "one set of baked ruin blocks")
	check(not old.is_visible_in_tree() and not old.is_in_group(&"ammo_boxes") and not old.is_in_group(&"interactables")
			and old.area.collision_layer == 0 and old.get_node("Body").collision_layer == 0, "old buys, targets and blockers retired")
	for id: String in Desk.ROUTE:
		var d := map.get_node("Gameplay/" + id) as BuyDoor
		check(d.is_open and d.area.collision_layer == 0 and d._body.collision_layer == 0, id + " cleared from snapshot")
	for id: String in ["Bar", "Taproom"]:
		var shelf := map.get_node("Reactive/Glass_" + id) as ShatterSet
		var hits := 0
		for area: Area3D in shelf._areas:
			if area.collision_layer != 0:
				hits += 1
		check(shelf.broken_count() == shelf.items.size() and not shelf.visible and hits == 0, id + " glassware and decor hits gone")
	room._net_state(guest.sid, InnSurvivor.State.WALKING, upstairs, 0)
	check(not guest.visible and not guest.is_catchable() and guest.area.collision_layer == 0, "delayed guest state ignored")
	check(widow._w_goal == Vector3.INF and widow._w_home.y < 0.05 and widow.spot().y < 0.05, "widow has no upstairs destination")
	widow._w_picks = 2
	widow._w_goal = widow._wander_pick(widow._wander_cfg(), widow.bodies[0])
	for i in 120:
		widow._wander(0.05)
	check(widow.item.global_position == lamp and widow.bodies[0].global_position.is_equal_approx(widow.spot())
			and absf(widow.spot().y) < 0.1, "wandering, talk point and remote favour still valid")
	check(gift.position == Ruins.loot_position(0) and pouch.position == Ruins.loot_position(1)
			and gift.uses_left == 4 and gift.area.collision_layer != 0, "existing pickups kept on dry ground")
	var landed := SquadCrate.ground_point(map.get_world_3d(), Vector3(12, 0.26, 8))
	check(absf(landed.y) < 0.04, "new supply crate rests on physical floor")
	check(map.get_node("Gameplay/Crate_GuestBed").position == Ruins.CRATE_UP
			and map.get_node("Gameplay/Crate_Hearth").position == Ruins.CRATE_HEARTH, "both mystery spots on the new slab")
	check(map.get_node("Gameplay/AmmoBox_Cellar").is_in_group(&"ammo_boxes")
			and map.get_node("Gameplay/CellarTrapdoor/LeafBody").collision_layer == 1
			and map.get_node("Ladders/CellarHatch_Down").area.collision_layer != 0, "cellar shop, hatch and ladder survive")
	check(not map.get_node("AtticLamp").visible and not map.get_node("Hearthfire").visible
			and map.get_node("OCStairLamp").visible, "old lights removed and annex lit")
	var icicles := 0
	for row: Node in map.get_node("Landscape").get_children():
		if row.has_meta(&"eave") and row.visible:
			icicles += 1
	check(icicles == 2, "only the two stable eaves remain")
	check(taken._taken and not taken.visible and taken.area.collision_layer == 0, "spent quest note stays collected")
	check(loft.position == loft_pos and loft.visible, "hayloft note stays in the stable")
	map.player.process_mode = Node.PROCESS_MODE_DISABLED
	await check_use(map.get_node("Gameplay/NoteB") as QuestNote)
	await check_use(map.get_node("Gameplay/FieldRadio") as FieldRadio)
	print("RESULT smoke_inn_ruins ", "PASS" if failures == 0 else "FAIL " + str(failures))
	get_tree().quit(0 if failures == 0 else 1)
