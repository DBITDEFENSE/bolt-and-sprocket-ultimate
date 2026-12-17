extends Node
## godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/smoke_objective_parts.tscn

const SOLIDS := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE
var failures := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_parts_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_parts_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	Campaign.reset()
	GameState.bot_count = 0
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("[parts] %s %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	var tree := get_tree()
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	tree.root.add_child(map)
	tree.current_scene = map
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.open_zone(&"GROUNDS")
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	await tree.create_timer(1.2).timeout
	var parts := {}
	for part: Node in tree.get_nodes_in_group(&"objective_parts"):
		if part is Ho229Part and part.is_live() and part.is_visible_in_tree():
			parts[part.part_id] = part
	_check(parts.size() == 5 and parts.has_all(Ho229Airframe.PARTS), "live Ho 229 objectives %s" % str(parts.keys()))
	var gear := parts.get(&"ho_main_gear") as Ho229Part
	var p := map.player
	var hud := map.hud
	if gear == null or p == null or hud == null:
		push_error("[parts] Missing main gear, player or HUD")
		tree.quit(1)
		return
	p.set_smooth_view(false)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	var found := _face_gear(p, gear)
	_check(found, "unobstructed main landing gear pickup at 2.5 m")
	if not found:
		tree.quit(1)
		return
	p._update_interaction(0.0)
	await tree.create_timer(0.6).timeout
	var prompt := hud._prompt.text
	_check(hud._prompt.is_visible_in_tree() and prompt == gear.get_prompt(p) and prompt.to_lower().contains("gear"), "pickup prompt: " + prompt)
	var line := hud._objective.text
	_check(hud._objective.is_visible_in_tree() and line.to_lower().contains("gear") and line.contains(Hud.JET_AREAS[gear.part_id]), "area objective: " + line)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
		_check(tree.root.get_texture().get_image().save_png("res://.smoke_logs/parts.png") == OK, "saved parts.png")
	for x: float in [-1.5, 1.5]:
		p.camera.look_at(gear.to_global(Vector3(x, 0.45, 0)))
		_check(p._probe_interactable() == gear, "can aim at wheel x=%s" % x)
	gear.interact(p)
	await tree.physics_frame
	p._update_interaction(0.0)
	_check(BuildablePart.has_part(gear.part_id) and not gear.is_live() and not gear.is_visible_in_tree(), "pickup grants and hides the part")
	_check(p._probe_interactable() != gear and gear.get_prompt(p).is_empty(), "taken part no longer targeted")
	await tree.create_timer(0.6).timeout
	_check(not hud._objective.text.is_empty() and hud._objective.text != line, "HUD advances after pickup")
	print("[parts] RESULT %s" % ["PASS" if failures == 0 else "FAIL"])
	tree.quit(0 if failures == 0 else 1)


func _face_gear(p: Player, gear: Ho229Part) -> bool:
	var space := p.get_world_3d().direct_space_state
	var target := gear.global_position + Vector3.UP * 0.8
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = shape
	body.collision_mask = SOLIDS
	for i: int in 16:
		var offset := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16.0) * 2.5
		var floor_ray := PhysicsRayQueryParameters3D.create(target + offset, target + offset - Vector3.UP * 2.0, Zombie.LAYER_WORLD)
		var floor_hit := space.intersect_ray(floor_ray)
		if floor_hit.is_empty():
			continue
		var feet: Vector3 = floor_hit.position + Vector3.UP * 0.03
		body.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.9)
		if not space.intersect_shape(body, 1).is_empty():
			continue
		p.global_position = feet
		p.velocity = Vector3.ZERO
		p.camera.look_at(target)
		p.reset_physics_interpolation()
		var sight := PhysicsRayQueryParameters3D.create(p.camera.global_position, target, SOLIDS)
		if space.intersect_ray(sight).is_empty() and p._probe_interactable() == gear:
			return true
	return false
