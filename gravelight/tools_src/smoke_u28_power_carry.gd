extends Node
## T-384 (UPDATE 28, the owner's list item 10): "Lights that belong to the power can stay lit when a map loads after
## one where the power was on." The way the owner meets it: a map with the power thrown, then the next map loaded the
## way the game loads one (the old map freed, the new one made the current scene). On the fresh map every power light
## must be dark, the tonic machines' panels unlit, the powered doors' lamps red, the lever throwable and its AUS lamp
## burning; then its own lever still lights it. Two hops: Kaltenbrunn (on) -> Crossroads, Crossroads (on) -> Totenhafen,
## Fernflug act I (on) -> act II (der Kranich: its cabin lamps, the campaign's own hop).
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_u28_power_carry.tscn

const HOPS: Array = [
	["res://gravelight/maps/map01_kaltenbrunn/map01.tscn", "res://gravelight/maps/map00_crossroads/map00.tscn"],
	["res://gravelight/maps/map00_crossroads/map00.tscn", "res://gravelight/maps/map02_totenhafen/map02.tscn"],
	["res://gravelight/maps/map04_fernflug/map04a.tscn", "res://gravelight/maps/map04_fernflug/map04b.tscn"],
]
## Seconds after the lever for the sweep to reach every zone (the longest: 2.0 + 9 zones x 0.6 + a pen-hall run).
const SWEEP_WAIT_S: float = 14.0

var _map: Node3D = null
var _fails: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_u28_power_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print("[u28power] %-72s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(path: String) -> void:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()   # the old map goes first, as the loading screen does
		await _frames(3)
	_map = (load(path) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(12)
	RoundManager.stop()
	GameState.god_mode = true


static func power_lights(root: Node) -> Array[Light3D]:
	var out: Array[Light3D] = []
	for n: Node in root.get_tree().get_nodes_in_group(&"power_lights"):
		if n is Light3D and root.is_ancestor_of(n):
			out.append(n as Light3D)
	return out


static func is_dark(l: Light3D) -> bool:
	return not l.visible or l.light_energy <= 0.01


func _switch() -> PowerSwitch:
	for n: Node in get_tree().get_nodes_in_group(&"power_switch"):
		if _map.is_ancestor_of(n) and n is PowerSwitch:
			return n as PowerSwitch
	return null


func _read_fresh(tag: String) -> void:
	var lights: Array[Light3D] = power_lights(_map)
	var lit: PackedStringArray = []
	for l: Light3D in lights:
		if not is_dark(l):
			lit.append(str(_map.get_path_to(l)))
	print("[u28power] %s: %d power lights, %d lit %s" % [tag, lights.size(), lit.size(), str(lit.slice(0, 6))])
	_check(not lights.is_empty(), "%s: the map has power lights" % tag)
	_check(lit.is_empty(), "%s: every power light is dark on load" % tag)
	_check(not GameState.power_on and not GameState.has_flag(&"power_on"), "%s: GameState says the power is off" % tag)
	var sw: PowerSwitch = _switch()
	_check(sw != null, "%s: the map has its lever" % tag)
	if sw != null:
		_check(sw.get_prompt(null) != "", "%s: the lever offers its prompt (not thrown)" % tag)
		var lamps: Array = sw.get("_lamps")
		if lamps.size() == 2:
			_check((lamps[0] as MeshInstance3D).material_override == Mats.get_mat("emergency_red"), "%s: the lever's AUS lamp burns" % tag)
	var machines_lit: int = 0
	var machines_need: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"perk_machines"):
		var pm: PerkMachine = n as PerkMachine
		if pm == null or not _map.is_ancestor_of(pm) or not PerkManager.needs_power(pm.perk_id):
			continue
		machines_need += 1
		var mat: StandardMaterial3D = pm.get("_panel_mat") as StandardMaterial3D
		if pm.is_powered() or (mat != null and mat.emission_energy_multiplier > 1.0):
			machines_lit += 1
	print("[u28power] %s: %d machines need the power, %d show it" % [tag, machines_need, machines_lit])
	_check(machines_lit == 0, "%s: no tonic machine that needs the power shows it" % tag)
	var doors_green: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: BuyDoor = n as BuyDoor
		if d == null or not _map.is_ancestor_of(d) or not d.requires_power:
			continue
		var lamp: MeshInstance3D = d.get("_lock_lamp") as MeshInstance3D
		if d.can_interact(null) or (lamp != null and lamp.material_override == Mats.get_mat("lamp_green")):
			doors_green += 1
	_check(doors_green == 0, "%s: no powered door shows green or opens" % tag)
	# what else the power drives keeps its own `powered` (the Kranich's cabin lamps, the jukebox, the radar dish)
	var powered: PackedStringArray = []
	for n: Node in _map.find_children("*", "", true, false):
		if n is Light3D or n is MeshInstance3D:
			continue
		var v: Variant = n.get("powered")
		if v is bool and bool(v):
			powered.append(str(n.name))
	print("[u28power] %s: nodes that say powered: %s" % [tag, str(powered)])
	_check(powered.is_empty(), "%s: nothing the power drives says it is powered" % tag)
	await get_tree().create_timer(2.0).timeout   # the cabin lamps fade up over 1.5 s when powered
	var cabin_lit: int = 0
	var cabin: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"kranich_interior"):
		for e: Array in n.get("lamps"):
			cabin += 1   # unpowered a lamp burns at its kind's "off" energy (the emergency lamps, the impeller's glow)
			var off: float = KranichInterior.lamp_energy(e[1] as Dictionary, 0.0)
			if (e[0] as Light3D).visible and (e[0] as Light3D).light_energy > off * 1.05 + 0.02:
				cabin_lit += 1
	if cabin > 0:
		print("[u28power] %s: the cabin lamps %d / %d above their unpowered energy" % [tag, cabin_lit, cabin])
		_check(cabin_lit == 0, "%s: the Kranich's cabin lamps burn at their unpowered energy" % tag)


func _throw_and_read(tag: String) -> int:
	var sw: PowerSwitch = _switch()
	if sw == null:
		_check(false, "%s: a lever to throw" % tag)
		return 0
	sw.run_sequence(1)
	await get_tree().create_timer(SWEEP_WAIT_S).timeout
	var lit: int = 0
	var lights: Array[Light3D] = power_lights(_map)
	for l: Light3D in lights:
		if not is_dark(l):
			lit += 1
	print("[u28power] %s: after the lever %d / %d power lights lit" % [tag, lit, lights.size()])
	_check(GameState.power_on, "%s: the lever turns the power on" % tag)
	_check(lit * 2 > lights.size(), "%s: the lever lights most of its lights" % tag)
	return lit


func _run() -> void:
	for hop: Array in HOPS:
		var a: String = (hop[0] as String).get_file().get_basename()
		var b: String = (hop[1] as String).get_file().get_basename()
		await _load(hop[0])
		await _throw_and_read(a)
		await _load(hop[1])
		await _read_fresh("%s after %s" % [b, a])
	await _throw_and_read("map04b (its own aux bus)")
	if _map != null:
		_map.queue_free()
	await _frames(3)
	print("RESULT %s %s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else ", ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)
