extends Interactable
## The stall belongs to the map. Match flags are the shared, replicated levels.
const ART := preload("res://gravelight/world/motorcycle/garage_art.gd")
const MENU := preload("res://gravelight/ui/krad_garage_ui.gd")
const COUNTER := Vector3(3.10, 1.05, 0.96)
const FLAG := "krad_upgrade_"
const TRACKS := ["ram", "engine", "armor", "brakes"]

var bike: Motorcycle
var ui
var levels: Dictionary = {}


static func attach(map: Node3D) -> void:
	var krad := map.get_node_or_null("Motorcycles/Krad") as Motorcycle
	if krad == null:
		return
	var stall := new()
	stall.name = "Garage"
	stall.bike = krad
	krad.service_station = stall
	stall.position = Vector3(33.4, 0.0, -2.4)
	stall.rotation.y = PI
	krad.get_parent().add_child(stall)
	stall._cut_counter(map)
	var ms := MapState.current()
	if ms != null and ms.data != null:
		ms.add_marker({"pos": stall.global_position, "label": "Krad garage", "kind": "note",
			"color": Color("ebc579"), "owner": 0, "target": "any"})


func _ready() -> void:
	interact_size = Vector3(3.1, 2.15, 1.12)
	interact_offset = Vector3(0, 1.075, 0.03)
	super()
	GLBus.flag_changed.connect(_on_flag)
	_apply_upgrades()


func build_greybox() -> void:
	ART.build(self)
	var solid := StaticBody3D.new()
	solid.name = "Counter"
	add_child(solid)
	_box(solid, COUNTER, Vector3.UP * COUNTER.y * 0.5)
	_box(solid, Vector3(3.06, 1.94, 0.16), Vector3(0, 2.02, -0.38))
	_box(solid, Vector3(4.06, 0.12, 2.29), Vector3(0, 3.105, 0.06), -7.0)
	_box(solid, Vector3(2.8, 0.57, 0.08), Vector3(0, 2.62, 1.085))


func _box(body: StaticBody3D, extent: Vector3, at: Vector3, tilt := 0.0) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	shape.shape = box
	shape.position = at
	shape.rotation_degrees.x = tilt
	body.add_child(shape)


func _cut_counter(map: Node3D) -> void:
	# Use the same clipping as the nearby flak guns, only at street level.
	var x := COUNTER.x * 0.5 + 0.44
	var z := COUNTER.z * 0.5 + 0.44
	for region in map.get_children():
		if not region is NavigationRegion3D or region.navigation_mesh == null:
			continue
		var mesh: NavigationMesh = region.navigation_mesh
		var at: Vector3 = region.to_local(global_position)
		var footprint := PackedVector2Array()
		for corner: Vector2 in [Vector2(x,z), Vector2(-x,z), Vector2(-x,-z), Vector2(x,-z)]:
			footprint.append(Vector2(at.x, at.z) + corner)
		var polys := []
		for i in mesh.get_polygon_count():
			polys.append(mesh.get_polygon(i))
		var cut := FlakLine.cut_polys(mesh.get_vertices(), polys, footprint, at.y, 0.65)
		if cut.cut == 0:
			continue
		var copy := mesh.duplicate() as NavigationMesh
		copy.clear_polygons()
		copy.set_vertices(cut.verts)
		for poly in cut.polys:
			copy.add_polygon(poly)
		region.navigation_mesh = copy


func _on_flag(key: StringName, _value: Variant) -> void:
	if String(key).begins_with(FLAG):
		_apply_upgrades()


func _apply_upgrades() -> void:
	for track in TRACKS:
		levels[track] = clampi(int(GameState.flags.get(StringName(FLAG + track), 0)), 0, 3)
	bike.fit_upgrades(levels)


func get_prompt(p: Player) -> String:
	if not can_interact(p):
		return ""
	if bike.health <= 0.0:
		return "Hold [%s] to tow and repair the Krad at its stand (%.1fs, free)" % [prompt_key(&"interact"), hold_time(p)]
	return "Hold [%s] for Krad garage upgrades" % prompt_key(&"interact")


func hold_time(p: Player) -> float:
	if bike.health <= 0.0:
		return float(MotorcycleRules.block("crash").repair_s)
	return super.hold_time(p)


func can_interact(p: Player) -> bool:
	if not is_instance_valid(p) or not p.is_alive() or p.downed or p.spectating or p.is_bot or p.carry != null:
		return false
	if p.global_position.distance_squared_to(global_position) > 3.5 * 3.5 or to_local(p.global_position).z <= 0.0:
		return false
	# Remote riders update their own carry state. The host owns the seats.
	if not p.is_local:
		if bike.rider == p:
			return false
		for horse in get_tree().get_nodes_in_group(&"horses"):
			if horse is Horse and horse.rider == p:
				return false
	return true


func net_local() -> bool:
	# Open the shop locally. Only the host can complete a disabled-bike tow
	# via the normal interaction request, with the same distance check.
	return bike.health > 0.0


func net_callable() -> Array:
	return ["net_by_upgrade"]


func interact(p: Player) -> void:
	if not can_interact(p) or GameState.phase != GameState.Phase.PLAYING:
		return
	if bike.health <= 0.0:
		bike.recover_at_garage()
		return
	if not p.is_local or is_instance_valid(ui):
		return
	ui = MENU.new()
	ui.garage = self
	ui.player = p
	add_child(ui)


func rows(p: Player) -> Array[Dictionary]:
	var shop := MotorcycleRules.block("garage")
	var result: Array[Dictionary] = []
	for id: String in TRACKS:
		var level := int(levels[id])
		var cfg: Dictionary = shop[id]
		var cost := 0 if level >= 3 else Economy.price_for(p.player_id, int(cfg.prices[level]))
		result.append({"id": id, "title": cfg.name, "level": level, "cost": cost,
			"effect": _effect(id, cfg, mini(level + 1, 3))})
	return result


func _effect(id: String, cfg: Dictionary, target: int) -> String:
	match id:
		"ram":
			return "+%d%% damage, lethal at %d m/s" % [roundi(target * float(cfg.damage) * 100),
				float(MotorcycleRules.block("trample").kill_speed) - target * float(cfg.kill_speed_reduction)]
		"engine":
			return "+%d%% speed, +%d%% acceleration" % [roundi(target * float(cfg.top) * 100), roundi(target * float(cfg.accel) * 100)]
		"armor":
			return "%d max HP" % (int(MotorcycleRules.block("crash").health) + target * int(cfg.hp))
	return "+%d%% braking power" % roundi(target * float(cfg.brake) * 100)


func purchase(p: Player, id: String, level: int) -> void:
	if not can_interact(p) or not p.is_local:
		return
	if Net.is_authority():
		net_by_upgrade(p.player_id, id, level)
	elif Net.session != null:
		Net.session.request_call(self, &"net_by_upgrade", [id, level])


func net_by_upgrade(pid: int, id: String, expected_level: int) -> void:
	if not Net.is_authority() or GameState.phase != GameState.Phase.PLAYING or bike.health <= 0.0 or not levels.has(id):
		return
	var p := bike._player(pid)
	var level := int(levels[id])
	# A teammate may have paid for this level while the request was in flight.
	if not can_interact(p) or expected_level != level or level >= 3:
		return
	var price := int(MotorcycleRules.block("garage")[id].prices[level])
	if try_purchase(p, StringName(FLAG + id), price):
		GameState.set_flag(StringName(FLAG + id), level + 1)
