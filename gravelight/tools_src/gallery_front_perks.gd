extends Node3D
## One camera and the same lighting for the original and new cabinets.
## Run at a fixed 60 Hz. The third view catches the transaction in motion.
const DEST := "res://.smoke_logs/front_perks/"
const ROWS := [
	["ironhide_stout", "second_wind", "trigger_tonic"],
	["twin_barrel", "marathon_malt", "hawkeye_brandy"],
	["packmule_porter", "blastproof_bock", "overclock_cordial"],
	["skyhook_sekt", "magpie_mead", "ledger_lager"],
	["rocket_man", "cutthroat_kirsch", "mole_rat_rum"]]


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("263339")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bcc7d5")
	env.ambient_light_energy = .93
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.glow_enabled = true
	var camera := Camera3D.new()
	camera.environment = env
	camera.fov = 31.5
	add_child(camera)
	camera.make_current()
	camera.position = Vector3(0,1.57,-6.18)
	camera.look_at(Vector3(0,1.39,0))
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(180,180)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("394247")
	plane.material = floor_material
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	for side in [-1,1]:
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-43,148 if side == 1 else -54,0)
		key.light_energy = .69 if side < 0 else 1.04
		key.light_color = Color("cfe4ff") if side < 0 else Color("ffe9ce")
		key.shadow_enabled = side > 0
		add_child(key)
	for row in ROWS.size():
		for variant: String in ["classic","front"]:
			GameState.world_links = {} if variant == "classic" else GLData.load_json("res://data/gravelight/world_links.json")
			GameState.power_on = true
			var machines: Array[PerkMachine] = []
			for i in 3:
				var m := PerkMachine.new()
				m.perk_id = ROWS[row][i]
				m.position.x = (1.0 - i) * 1.925
				m.rotation.y = atan2(m.position.x,6.18) + .24
				add_child(m)
				machines.append(m)
				if variant == "front" and m.get("_front") == null:
					push_error("Missing front model " + str(m.perk_id))
					get_tree().quit(1)
					return
			await _photo(row,variant,8)
			if variant == "front":
				for m in machines:
					m.call("_cab_dispense")
				await _photo(row,"vend",21)
				GameState.power_on = false
				for m in machines:
					m.call("_refresh_power")
				await _photo(row,"off",70)
			for m in machines:
				m.queue_free()
			await get_tree().process_frame
	get_tree().quit()


func _photo(row: int, mode: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file := "%s%d_%s.jpg" % [DEST,row+1,mode]
	var img := get_viewport().get_texture().get_image()
	if img.save_jpg(file,.95) != OK:
		get_tree().quit(1)
	print("[front-perks] ",file)
