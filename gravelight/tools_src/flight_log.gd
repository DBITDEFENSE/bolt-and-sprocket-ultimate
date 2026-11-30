class_name FlightLog
extends Node
## T-330 (UPDATE 23): a flight recorder for the smokes and the test pilot. Samples the first live JetFlight every
## physics tick from what any flight model exposes (its State's pos, basis and velocity()) and writes a CSV line every
## `every` ticks: time, phase, true speed, height over the ground, vertical speed, angle of attack (the angle between
## the nose and the flight path, in the airframe's pitch plane), sideslip, G (the load factor: the acceleration that is
## not gravity, along the airframe's up, in g), pitch, bank, throttle, fuel. The same recorder ran on T-295's rate
## model for the BEFORE log (morning/screenshots/u23/before/flight_log_before.csv), so the two can be laid side by
## side.
##   add with FlightLog.attach(tree, "user://flight.csv") or the smoke's `-- --flight-log=<path>` argument.

var path: String = ""
var every: int = 6
var rows: Array = []            # [t, phase, speed, alt, vy, aoa_deg, slip_deg, g, pitch_deg, bank_deg, throttle, fuel]
var max_g: float = 0.0
var min_g: float = 0.0
var max_aoa: float = 0.0
var marks: Array = []           # [t, label]: the smoke's stage names
var _t: float = 0.0
var _n: int = 0
var _prev_v: Vector3 = Vector3.INF
var _prev_flight: Object = null


static func attach(tree: SceneTree, to_path: String, every_ticks: int = 6) -> FlightLog:
	var l: FlightLog = FlightLog.new()
	l.path = to_path
	l.every = maxi(1, every_ticks)
	l.name = "FlightLog"
	tree.root.add_child.call_deferred(l)   # (the root may be setting up its children: a smoke's _ready)
	return l


## The `--flight-log=<path>` user argument, or "".
static func arg_path() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--flight-log="):
			return a.trim_prefix("--flight-log=")
	return ""


func mark(label: String) -> void:
	marks.append([_t, label])


func _physics_process(delta: float) -> void:
	_t += delta
	var f: JetFlight = null
	for n: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		if n is JetFlight and is_instance_valid(n) and not n.is_queued_for_deletion():
			f = n
			break
	if f == null:
		_prev_v = Vector3.INF
		return
	var v: Vector3 = f.s.velocity()
	if f != _prev_flight:
		_prev_v = Vector3.INF
		_prev_flight = f
	var b: Basis = f.s.basis.orthonormalized()
	var sample: Array = sample_of(b, v, _prev_v, delta)
	_prev_v = v
	if f.phase == JetFlight.Phase.AIR:
		sample = [f.s.aoa, f.s.slip, f.s.g_load]      # (T-331: the flight model's own measure; sample_of made the BEFORE log)
	var g: float = float(sample[2])
	var aoa: float = float(sample[0])
	if f.phase == JetFlight.Phase.AIR:
		max_g = maxf(max_g, g)
		min_g = minf(min_g, g)
		max_aoa = maxf(max_aoa, aoa)
	_n += 1
	if _n % every != 0:
		return
	var alt: float = f.s.pos.y - f.ground_at(f.s.pos)
	rows.append([_t, f.phase, v.length(), alt, v.y, aoa, float(sample[1]), g, rad_to_deg(JetRules.pitch_angle(b)),
		rad_to_deg(JetRules.bank_angle(b)), f.s.throttle, f.s.fuel])


## [angle of attack in degrees, sideslip in degrees, load factor in g] of an airframe with basis `b` moving at `v`,
## whose velocity a tick of `dt` ago was `prev_v` (INF: no G yet, 1 is returned).
static func sample_of(b: Basis, v: Vector3, prev_v: Vector3, dt: float) -> Array:
	var aoa: float = 0.0
	var slip: float = 0.0
	if v.length() > 1.0:
		var local: Vector3 = b.inverse() * v       # x right, y up, -z the nose
		aoa = rad_to_deg(atan2(-local.y, -local.z))
		slip = rad_to_deg(asin(clampf(local.x / v.length(), -1.0, 1.0)))
	var g: float = 1.0
	if prev_v.is_finite() and dt > 0.0:
		var acc: Vector3 = (v - prev_v) / dt
		g = (acc + Vector3.UP * 9.8).dot(b.y) / 9.8
	return [aoa, slip, g]


## Writes what there is and starts a new log at `new_path` ("" = stop writing).
func restart(new_path: String) -> void:
	save()
	path = new_path
	rows.clear()
	marks.clear()
	max_g = 0.0
	min_g = 0.0
	max_aoa = 0.0
	_t = 0.0
	_n = 0
	_prev_v = Vector3.INF


func save() -> void:
	if path == "":
		return
	var out: String = path
	var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	if fa == null:
		push_warning("FlightLog: cannot write %s" % out)
		return
	fa.store_line("t,phase,speed_ms,alt_m,vy_ms,aoa_deg,slip_deg,g,pitch_deg,bank_deg,throttle,fuel")
	for r: Array in rows:
		fa.store_line("%.2f,%d,%.2f,%.1f,%.2f,%.2f,%.2f,%.2f,%.1f,%.1f,%.2f,%.1f" % r)
	for m: Array in marks:
		fa.store_line("# %.2f %s" % m)
	fa.store_line("# max_g %.2f min_g %.2f max_aoa_deg %.2f" % [max_g, min_g, max_aoa])
	fa.close()
	print("[flightlog] %d rows -> %s (max G %.2f, min G %.2f, max AoA %.1f deg)" % [rows.size(), out, max_g, min_g, max_aoa])
