extends Interactable
## A bolted hatch at each end of the line, and one boarded-over service
## passage. The unlock belongs to the squad. Only the rider loses sight
## of a cover. The baked surface remains solid for everyone else.
const Shafts := preload("res://gravelight/world/deep_shafts.gd")
const SURFACE := {
	"airfield": [Vector3(-65,0,46), "the airfield shaft", "Door_Airfield", "airfield gate"],
	"rocket": [Vector3(96,0,46), "the rocket shaft", "Door_Rocket", "forest track gate"],
	"grounds": [Vector3(45,0,50), "the grounds shaft", "Door_Gate", "grounds gate or front door"],
}
const SECRET := Vector3(36.55,-4.4,46)
const PAD := Vector3(0,0,-1.65)
const PANEL := &"deep_dynamo"
var panel: StaticBody3D
var doors := {}
var bridge: NavigationLink3D
var dust: ColorRect


func install(deep: Node, cfg: Dictionary) -> void:
	var map: MapRoot = deep.map
	name = "BehindTheWall"
	position = Vector3(SECRET.x, SECRET.y, 42.55)
	interact_size = Vector3(1.84, 1.96, 0.44)
	interact_offset = Vector3(0, 1.13, 0)
	deep.add_child(self)
	for key: String in SURFACE:
		var row: Array = SURFACE[key]
		var door := map.get_node_or_null("Gameplay/" + row[2]) as BuyDoor
		if door == null:
			continue
		doors[key] = door
		var at: Vector3 = row[0]
		deep.build_route(key, [at + PAD, at + Vector3.DOWN * 10, int(cfg.shaft_cost), row[1], float(cfg.shaft_s)])
		# Get the closed planks clear of the existing snow. Cap the underside
		# too so a glance up the ladder sees timber instead of white terrain.
		var cover: Node3D = deep.gen.hatches[key]
		cover.position.y += 0.02
		Props.obox(cover, Vector3(0,-0.57,0), Vector3(1.6,0.08,1.6), "fl_planks")
	doors.front = map.get_node_or_null("Gameplay/Door_Front")
	# Older bakes (including the reference tour) still have a solid wall.
	# Never connect the line to a corridor that has no door to the cellar.
	panel = map.get_node_or_null("Navigation/Geometry/DynTunnelPanel") as StaticBody3D
	var dynamo := map.get_node_or_null("Gameplay/Door_Dynamo") as BuyDoor
	if panel != null and dynamo != null:
		doors.dynamo = dynamo
		_corridor(deep)
		deep.build_route("dynamo", [SECRET + PAD, Vector3(SECRET.x,-10,SECRET.z), 0, "the service shaft", float(cfg.secret_s)])
		GLBus.flag_changed.connect(_flag_changed)
		sync_panel()
	else:
		area.collision_layer = 0
		remove_from_group(&"interactables")
	dust = ColorRect.new()
	dust.name = "HatchDust"
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dust.color = Color("201a16")
	dust.hide()
	deep.veil.get_parent().add_child(dust)
	dust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func permitted(key: String) -> bool:
	if key == "grounds" and doors.front != null and not doors.front.blocks():
		return true
	return doors.get(key) != null and not doors[key].blocks()


func locked_text(key: String) -> String:
	if key == "dynamo":
		return "Sealed from the other side"
	return "Open the %s first" % SURFACE[key][3]


func get_prompt(_player: Player) -> String:
	if not permitted("dynamo") or GameState.has_flag(PANEL):
		return ""
	return "Hold [%s] to pry off the loose boards" % prompt_key(&"interact")


func can_interact(p: Player) -> bool:
	return p != null and p.can_be_caught() and permitted("dynamo") and not GameState.has_flag(PANEL)


func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p):
		return
	var offset := p.global_position - global_position
	if offset.length() > 3.15 or absf(offset.y) > 1.0 or offset.z > 0.32:
		return
	GameState.set_flag(PANEL)
	AudioDirector.play_3d("door_creak", global_position, -2)
	Net.sfx_all("door_creak", global_position, -2)


func _flag_changed(key: StringName, _value: Variant) -> void:
	if key == PANEL:
		sync_panel()


## Clients can also receive an entire snapshot of the match flags.
func sync_panel() -> void:
	if bridge == null:
		return
	var opened := GameState.has_flag(PANEL)
	if bridge.enabled != opened:
		bridge.enabled = opened
		panel.visible = not opened
		panel.collision_layer = 0 if opened else 1
		area.collision_layer = 0 if opened else LAYER_INTERACTABLE


## Never hide a static snow batch. Airfield and Rocket share those draws
## with the surrounding scenery. Fade only as the local eye crosses the
## 0.5 m slab. Clear immediately on jump, down or dismount in either direction.
func mask_crossing(key: String, eye_y: float, hatches: Dictionary) -> void:
	if not SURFACE.has(key):
		dust.hide()
		return
	var a := 1.0 - smoothstep(0.54, 1.15, absf(eye_y + 0.25))
	dust.visible = a > 0.0
	dust.modulate.a = a
	hatches[key].visible = a < 1.0


func _corridor(deep: Node) -> void:
	var shell := Node3D.new()
	shell.name = "DynamoPassage"
	shell.position = SECRET
	deep.add_child(shell)
	# Match the baked 2 x 2.45 m opening at z=43.15. Split only the visible
	# floor around the shaft and keep the footing for players walking over it.
	var centre := Vector3(0,0,-0.825)
	deep.gen.solid(shell, centre + Vector3.DOWN * 0.1, Vector3(2,0.2,4.05), "")
	Shafts.surround(shell, Vector3(-1,-0.2,-2.85), Vector3(1,0,1.2), Vector3.ZERO, "cellar_floor")
	deep.gen.solid(shell, centre + Vector3.UP * 2.55, Vector3(2,0.2,4.05), "brick_cellar")
	for side: float in [-1.0,1.0]:
		deep.gen.solid(shell, centre + Vector3(side*1.1,1.225,0), Vector3(0.2,2.45,4.05), "brick_cellar")
	deep.gen.solid(shell, Vector3(0,1.225,1.3), Vector3(2.4,2.45,0.2), "cellar_stone")
	Props.bake(shell)
	var nav := NavigationMesh.new()
	nav.vertices = PackedVector3Array([Vector3(-0.52,0,-2.6), Vector3(0.52,0,-2.6),
		Vector3(0.52,0,0.6), Vector3(-0.52,0,0.6)])
	nav.add_polygon(PackedInt32Array([0,1,2,3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	shell.add_child(region)
	# Join the baked navigation on the cellar side only once the player
	# removes the boards. This is an ordinary walk, not a scripted climb.
	bridge = NavigationLink3D.new()
	bridge.enabled = false
	bridge.start_position = Vector3(0,0.4,-4.35)
	bridge.end_position = Vector3(0,0,-2.2)
	shell.add_child(bridge)
