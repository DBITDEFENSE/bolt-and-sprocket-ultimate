class_name Ho229Airframe
extends Interactable
## T-295: the Ho 229 flying wing in hangar one of Map 0's airfield (MapAirfieldGen). It stands stripped on jacks; the
## squad finds its five parts round the airfield and the map (Ho229Part, BuildablePart's "ho229" buildable: a part
## found is the shared flag part_<id>), and fits each one here (hold Use at the cockpit). With all five fitted it is
## flyable: Use then hands the jet to JetFlight (the FLIGHT worker's class) on the pilot's own machine.
##
## Model: assets/ours/world/ho229/model.glb (tools_src/blender/world/ho229.py), its nodes shown and hidden by state
## (PART_NODES; "Jacks" while a gear part is missing). Its own collider (a few boxes, layer 1) is set_solid()'s: a
## flying jet switches it off. The navmesh never sees it (the map bakes a hole for it from the generator's bake-only
## footprint, AIRFRAME_FOOTPRINT).
##
## State is all GameState flags (replicated in co-op by the state snapshot): part_<id> found (BuildablePart),
## ho229_fit_<id> fitted, ho229_found / ho229_fitted the counts (the OBJECTIVES side quest), ho229_flyable once
## every part is in, ho229_flown once somebody took off. Fitting runs on the host like any use; flying is net_local.
##
## Contract for FLIGHT (docs/u22/t295_airfield.md): is_flyable(), parts_installed(), install(part_id), the signal
## repaired, model_root() (the GLB's root under this node), anchor(name) (Seat, Gun_L/R, Exhaust_L/R,
## Hardpoint_L/R, NoseTip, TailCentre), set_solid(on), taxi_path() / takeoff_start() / takeoff_heading_deg().

signal repaired
signal part_fitted(part_id: StringName)

const BUILDABLE: StringName = &"ho229"
const PARTS: Array[StringName] = [&"ho_engine_l", &"ho_engine_r", &"ho_canopy", &"ho_nose_gear", &"ho_main_gear"]
const PART_NODES: Dictionary = {&"ho_engine_l": "engine_l", &"ho_engine_r": "engine_r", &"ho_canopy": "canopy",
	&"ho_nose_gear": "nose_gear", &"ho_main_gear": "main_gear"}
const FIT_SECONDS: float = 2.5
const FLY_HOLD_SECONDS: float = 1.0
## The model's footprint for the collider and the bake (local, the nose toward -Z): [centre, size].
const BODY_BOXES: Array = [
	[Vector3(0, 1.25, -0.2), Vector3(3.6, 2.5, 6.6)],     # the centre section, the cockpit, the engines
	[Vector3(-4.6, 1.45, 0.9), Vector3(5.6, 0.6, 4.0)],   # the port wing
	[Vector3(4.6, 1.45, 0.9), Vector3(5.6, 0.6, 4.0)],    # the starboard wing
]

## Where the jet leaves from, in the MAP's frame (set by the generator: the hangar door, the runway's start).
@export var taxi_points: PackedVector3Array = PackedVector3Array()
@export var takeoff_pos: Vector3 = Vector3.ZERO
@export var takeoff_yaw_deg: float = 0.0
@export var runway_length_m: float = 0.0
## T-364: the strip's width and the end of the concrete the take-off roll starts from (the generator's RUNWAY); the old
## fixed 116 x 14 m is the fallback when a map sets none.
@export var runway_width_m: float = 0.0
@export var runway_end: Vector3 = Vector3.ZERO

var _model: Node3D
var _body: StaticBody3D
var _parts_vis: Dictionary = {}   # part id -> its node in the model
var _jacks: Node3D


func _ready() -> void:
	interact_size = Vector3(5.0, 3.2, 7.0)
	interact_offset = Vector3(0, 1.6, -0.6)
	super._ready()
	add_to_group(&"ho229")
	_build_body()
	GLBus.flag_changed.connect(_on_flag)
	_refresh()


func build_greybox() -> void:
	_model = WorldArt.instance("ho229", "Ho229Model")
	if _model == null:
		# (no GLB imported: a grey stand-in the size of the wing so the hangar is not empty)
		_model = Node3D.new()
		_model.name = "Ho229Model"
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(16.8, 1.0, 6.5)
		mi.mesh = bm
		mi.position = Vector3(0, 1.4, 0)
		mi.material_override = Interactable.greybox_mat(Color(0.3, 0.34, 0.28))
		_model.add_child(mi)
	elif WorldArt.part(_model, "Airframe") != null:
		# T-335: the model's moving parts, instruments, effects, LODs and states (Ho229Model); parked in the hangar
		_model.set_script(Ho229Model)
		(_model as Ho229Model).state = &"parked"
	add_child(_model)
	for pid: StringName in PARTS:
		var n: Node3D = WorldArt.part(_model, str(PART_NODES[pid]))
		if n != null:
			_parts_vis[pid] = n
	_jacks = WorldArt.part(_model, "Jacks")


func _build_body() -> void:
	_body = StaticBody3D.new()
	_body.name = "Ho229Body"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.set_meta("no_mantle", true)
	for row: Array in BODY_BOXES:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = row[1]
		cs.shape = bs
		cs.position = row[0]
		_body.add_child(cs)
	add_child(_body)


# ------------------------------------------------------------------ state

static func fit_flag(pid: StringName) -> StringName:
	return StringName("ho229_fit_" + String(pid))


static func is_found(pid: StringName) -> bool:
	return BuildablePart.has_part(pid)


static func is_fitted(pid: StringName) -> bool:
	return GameState.has_flag(fit_flag(pid))


## The part ids fitted so far.
func parts_installed() -> Array[StringName]:
	var out: Array[StringName] = []
	for pid: StringName in PARTS:
		if is_fitted(pid):
			out.append(pid)
	return out


static func fitted_count() -> int:
	var n: int = 0
	for pid: StringName in PARTS:
		if is_fitted(pid):
			n += 1
	return n


## True once every part is in.
func is_flyable() -> bool:
	return fitted_count() == PARTS.size()


## Fits a part (host / offline; a found part only unless `force`). True when it went in now.
func install(pid: StringName, force: bool = false) -> bool:
	if not PARTS.has(pid) or is_fitted(pid) or (not force and not is_found(pid)):
		return false
	if force and not is_found(pid):
		GameState.set_flag(StringName("part_" + String(pid)), true)
	GameState.set_flag(fit_flag(pid), true)
	var n: int = fitted_count()
	GameState.set_flag(&"ho229_fitted", n)
	part_fitted.emit(pid)
	_fitted_fx(String(pid), n)
	Net.mirror(self, &"_fitted_fx", [String(pid), n])
	if n == PARTS.size():
		GameState.set_flag(&"ho229_flyable", true)
		repaired.emit()
	return true


## The first part found and not yet fitted (&"" for none).
func next_to_fit() -> StringName:
	for pid: StringName in PARTS:
		if is_found(pid) and not is_fitted(pid):
			return pid
	return &""


func missing_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for pid: StringName in PARTS:
		if not is_fitted(pid):
			out.append(str(BuildablePart.NAMES.get(pid, String(pid))))
	return out


func _on_flag(f: StringName, _v: Variant) -> void:
	var s: String = String(f)
	if s.begins_with("ho229_fit_") or s == "ho229_flyable":
		_refresh()


func _refresh() -> void:
	for pid: Variant in _parts_vis.keys():
		(_parts_vis[pid] as Node3D).visible = is_fitted(StringName(pid))
	if _jacks != null:
		_jacks.visible = not (is_fitted(&"ho_nose_gear") and is_fitted(&"ho_main_gear"))


## Every peer: the sound and the banner for a part going in.
func _fitted_fx(pid: String, n: int) -> void:
	AudioDirector.play_3d("build_part", global_position + Vector3.UP * 1.5, 0.0)
	if pid == "ho_canopy" and _model is Ho229Model:
		(_model as Ho229Model).cycle_hood(true)
	var hud: Node = get_tree().get_first_node_in_group(&"hud") if is_inside_tree() else null
	if hud == null:
		return
	if n >= PARTS.size():
		hud.call("show_banner", "THE HO 229 IS REPAIRED\nHold [%s] at the cockpit to fly it" % prompt_key(&"interact"), 5.0)
	else:
		hud.call("show_banner", "Fitted %s  (%d/%d)" % [BuildablePart.NAMES.get(StringName(pid), pid), n, PARTS.size()], 2.5)
	_refresh()


# ------------------------------------------------------------------ use

func get_prompt(_player: Player) -> String:
	if is_flyable():
		if flight_available():
			var wait: float = float(flight_script().call("ready_in", get_tree(), self)) if is_inside_tree() else 0.0
			if wait > 0.0:
				return "The ground crew is refuelling the Ho 229: %d s" % ceili(wait)
			var link := JetHub.find(get_tree()) if is_inside_tree() else null
			if link != null and link.front != null:
				if link.front.runway_busy(link.front.dock):
					return "Ho 229   /   Waiting for runway clearance"
				return "Hold [%s] to fly solo   /   %s runway available" % [prompt_key(&"interact"), link.front.strip(1 - link.front.dock).airport]
			return "Hold [%s] to fly the Ho 229" % prompt_key(&"interact")
		return "The Ho 229 is repaired. Not ready to fly yet"
	var nxt: StringName = next_to_fit()
	if nxt != &"":
		return "Hold [%s] to fit %s  (%d/%d)" % [prompt_key(&"interact"), BuildablePart.NAMES.get(nxt, "the part"), fitted_count(), PARTS.size()]
	return "Ho 229: missing %s" % ", ".join(missing_names())


func can_interact(_player: Player) -> bool:
	if is_flyable():
		var link := JetHub.find(get_tree()) if is_inside_tree() else null
		if link != null and link.front != null:
			return link.ready_in(self) <= 0.0 and not link.front.runway_busy(link.front.dock)
		return flight_available()
	return next_to_fit() != &""


func hold_time(_player: Player) -> float:
	return FLY_HOLD_SECONDS if is_flyable() else FIT_SECONDS


## Fitting and flying both run on the host (T-295 review): a client's use reaches the host, whose JetFlight.begin
## (through the map's JetHub) mirrors the start, so the pilot's own machine flies and every other draws the jet.
func net_local() -> bool:
	return false


func interact(player: Player) -> void:
	if is_flyable():
		_fly(player)
		return
	var nxt: StringName = next_to_fit()
	if nxt != &"":
		install(nxt)


## True when the FLIGHT worker's JetFlight class is in this build.
static func flight_available() -> bool:
	return flight_script() != null


static func flight_script() -> Script:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "JetFlight":
			return load(str(c["path"])) as Script
	return null


func _fly(player: Player) -> void:
	if not can_interact(player):
		return
	var s: Script = flight_script()
	if s == null:
		return
	GameState.set_flag(&"ho229_flown", true)
	s.call("begin", player, self)


# ------------------------------------------------------------------ for FLIGHT

## The GLB's root (the visual jet) under this node.
func model_root() -> Node3D:
	return _model


## An anchor empty of the model (Seat, Gun_L, Gun_R, Exhaust_L, Exhaust_R, Hardpoint_L, Hardpoint_R, NoseTip,
## TailCentre), or null.
func anchor(anchor_name: String) -> Node3D:
	return WorldArt.part(_model, anchor_name)


## The jet's own collider on or off (off while it taxis and flies, so it does not shove players about).
func set_solid(on: bool) -> void:
	if _body == null:
		return
	_body.collision_layer = 1 if on else 0
	if area != null:
		area.collision_layer = LAYER_INTERACTABLE if on else 0


## The taxi route in the map's frame, from the hangar to the runway's start (empty when the map set none).
func taxi_path() -> PackedVector3Array:
	return taxi_points


func takeoff_start() -> Vector3:
	return takeoff_pos


## The runway's heading as a yaw (degrees, Node3D.rotation.y: 0 = the nose toward -Z, 90 = toward -X).
func takeoff_heading_deg() -> float:
	return takeoff_yaw_deg


# ------------------------------------------------------------------ T-295 integration (JetFlight reads these)

## The runway as JetFlight's strip {center, dir, length, width}: from the end of the concrete the take-off starts at,
## along the take-off heading, the concrete's whole length and width (T-364: 340 x 16 m on Map 0; a map that sets
## none gets the old 116 x 14 m from the take-off point).
const RUNWAY_LENGTH_M: float = 116.0
const RUNWAY_WIDTH_M: float = 14.0
const RUNWAY_BACK_M: float = 6.0   # the strip starts this far behind the take-off point


func runway() -> Dictionary:
	if takeoff_pos == Vector3.ZERO:
		return {}
	var dir: Vector3 = runway_dir()
	var length: float = runway_length_m if runway_length_m > 0.0 else RUNWAY_LENGTH_M
	var width: float = runway_width_m if runway_width_m > 0.0 else RUNWAY_WIDTH_M
	var start: Vector3 = runway_end if runway_end != Vector3.ZERO else takeoff_pos - dir * RUNWAY_BACK_M
	return {"center": start + dir * (length * 0.5), "dir": dir, "length": length, "width": width}


## The take-off heading as a flat unit vector (takeoff_yaw_deg: 0 = toward -Z, 90 = toward -X).
func runway_dir() -> Vector3:
	var y: float = deg_to_rad(takeoff_yaw_deg)
	return Vector3(-sin(y), 0.0, -cos(y))


## Where a flight starts: the crew has towed the jet out to the runway's threshold, nose down the runway.
func flight_start_transform() -> Transform3D:
	var at: Vector3 = takeoff_pos if takeoff_pos != Vector3.ZERO else global_position
	return Transform3D(Basis(Vector3.UP, deg_to_rad(takeoff_yaw_deg)), at)


## A whole visual copy of the jet for the flight: every part shown, the jacks gone.
func build_flight_model() -> Node3D:
	if _model == null:
		return null
	var m: Node3D = _model.duplicate() as Node3D
	for pn: Variant in PART_NODES.values():
		var n: Node3D = WorldArt.part(m, str(pn))
		if n != null:
			n.visible = true
	var j: Node3D = WorldArt.part(m, "Jacks")
	if j != null:
		j.visible = false
	m.transform = Transform3D.IDENTITY
	if m is Ho229Model:
		(m as Ho229Model).state = &"flying"   # (its _ready applies it: canopy shut, no snow, the sight lit)
	return m


## JetHub puts the wing at its accepted apron after the rollout. On a
## classic map the ground crew still returns it to the original hangar.
func jet_returned(_xf: Transform3D) -> void:
	visible = true
	if _model is Ho229Model:
		(_model as Ho229Model).cycle_hood(true)


## Shot down or crashed: the crew patches a spare airframe together over the same turnaround (no parts to find again).
## T-335: and a burnt wreck lies where it came down (Ho229Model's "wreck" state: the starboard outer wing torn off,
## fire for model.wreck.fire_s, then smoke), cleared after model.wreck.linger_s or by the next loss.
func jet_lost(at: Vector3) -> void:
	visible = true
	spawn_wreck(at)


var _wreck: Node3D


func spawn_wreck(at: Vector3) -> Node3D:
	if _model == null or not is_inside_tree() or get_parent() == null:
		return null
	if _wreck != null and is_instance_valid(_wreck):
		_wreck.queue_free()
	var m: Node3D = build_flight_model()
	if m == null:
		return null
	_wreck = Node3D.new()
	_wreck.name = "Ho229Wreck"
	get_parent().add_child(_wreck)
	_wreck.global_position = at
	_wreck.rotation.y = fposmod(at.x * 0.37 + at.z * 0.61, TAU)
	if m is Ho229Model:
		(m as Ho229Model).state = &"wreck"
	_wreck.add_child(m)
	var w: Dictionary = ((GLData.table("jet").get("model", {}) as Dictionary).get("wreck", {}) as Dictionary)
	var holder: Node3D = _wreck
	get_tree().create_timer(float(w.get("linger_s", 180.0))).timeout.connect(func() -> void:
		if is_instance_valid(holder):
			holder.queue_free())
	return _wreck
