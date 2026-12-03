class_name JetMods
extends RefCounted
## UPDATE 27 (T-360, the contract): how the sections of UPDATE 27 hang their code on a flight without all editing
## JetFlight's body. A **mod** is any Object made from a script; each data table in TABLES may name one under the key
## `jet_mod` (a res:// path). A flight makes one instance of each as it starts (in TABLES' order) and calls the hooks
## the instance has:
##
##   jet_start(flight: JetFlight) -> void                      once, at the end of JetFlight._start (flight.hud and
##                                                             flight.cam exist for the local pilot, else are null)
##   jet_input(flight, inp: Dictionary, delta: float) -> void  every tick, after the pilot's input was read (the keys,
##                                                             a pad, or input_override) and before the airframe is
##                                                             stepped: change `inp` in place (pitch, roll, yaw,
##                                                             throttle, throttle_set, brake, fire, bomb, ...)
##   jet_step(flight, inp: Dictionary, delta: float) -> void   every tick, after the airframe moved and the cannon and
##                                                             bombs were handled
##   jet_end(flight, landed: bool) -> void                     once, when the flight ends (landed, crashed, bailed)
##
## A mod that is a Node is added as a child of the flight (so it is freed with it and may draw or play sound); a
## RefCounted one is only kept in flight.mods. `JetMods.find(flight, script_class)` gives another section's mod.
## The order of TABLES is the order of the calls: the assist first (it shapes the stick), the landing help next (the
## auto-land may take the stick over), then the weapons, the school and the rest.

## UPDATE 27b (T-372): jet_controls sits after the landing help (its ground avoidance has the last word on the stick);
## the flak, the fall, bot mode and the flight-time performance switches come last.
const TABLES: PackedStringArray = ["jet_assist", "jet_landing", "jet_controls", "jet_weapons", "flight_school", "v2_intercept", "bosses/totenvogel", "jet_flak", "jet_bailout", "vehicle_bots", "jet_perf"]


static func attach(flight: Node) -> void:
	var mods: Array = []
	# T-380: one line BEFORE each step of a local pilot's start. The owner's game died natively (heap corruption) on
	# getting into the jet with nothing in the log after the hangar: with these the log's last line names the step.
	var crumbs: bool = flight.get(&"hud") != null
	for tn: String in TABLES:
		var path: String = str(GLData.table(tn).get("jet_mod", ""))
		if path == "" or not ResourceLoader.exists(path):
			continue
		if crumbs:
			print("[jet] start: module %s" % tn)
		var sc: Variant = load(path)
		if not (sc is Script) or not (sc as Script).can_instantiate():
			continue
		var m: Variant = (sc as Script).new()
		if m == null:
			continue
		if m is Node:
			flight.add_child(m as Node)
		mods.append(m)
	flight.set(&"mods", mods)
	for m: Variant in mods:
		if (m as Object).has_method(&"jet_start"):
			if crumbs:
				print("[jet] start: jet_start of %s" % str((m as Object).get_script().resource_path).get_file())
			(m as Object).call(&"jet_start", flight)
	if crumbs:
		print("[jet] start: modules up (%d)" % mods.size())


static func input(flight: Node, inp: Dictionary, delta: float) -> void:
	for m: Variant in _mods(flight):
		if (m as Object).has_method(&"jet_input"):
			(m as Object).call(&"jet_input", flight, inp, delta)


static func step(flight: Node, inp: Dictionary, delta: float) -> void:
	for m: Variant in _mods(flight):
		if (m as Object).has_method(&"jet_step"):
			(m as Object).call(&"jet_step", flight, inp, delta)


static func end(flight: Node, landed: bool) -> void:
	for m: Variant in _mods(flight):
		if (m as Object).has_method(&"jet_end"):
			(m as Object).call(&"jet_end", flight, landed)


## The flight's mod made from the script whose class_name is `cls` (null when that section is not in yet).
static func find(flight: Node, cls: StringName) -> Object:
	for m: Variant in _mods(flight):
		var sc: Script = (m as Object).get_script() as Script
		if sc != null and sc.get_global_name() == cls:
			return m as Object
	return null


static func _mods(flight: Node) -> Array:
	if flight == null or not is_instance_valid(flight):
		return []
	var v: Variant = flight.get(&"mods")
	var out: Array = []
	if v is Array:
		for m: Variant in (v as Array):
			if m != null and is_instance_valid(m):
				out.append(m)
	return out
