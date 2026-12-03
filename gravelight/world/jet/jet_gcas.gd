class_name JetGcas
extends RefCounted
## UPDATE 27b (T-374): ground avoidance for the Ho 229 (the owner: "have a setting for ground avoidence system").
## The one thing that takes the stick to miss the ground (the contract: others ask JetControlsMod.gcas_of(flight)
## and never fight it). Made and ticked by JetControlsMod (jet_controls_mod.gd) in its jet_input, after the assist and
## the landing help have written the stick, so on the tick it acts it has the last word.
##
## How it decides (numbers: jet_controls.json `gcas`): predict() flies the recovery it would start now on paper: a
## reaction (react_s; the warning adds the pilot's warn_react_s) with the airframe unloaded and rolling its wings level
## at the model's roll rate, the sink growing meanwhile by g x (1 - cos bank), then a pull at g_share x the G it can
## pull at this speed (the level's instructor g_max, never past the critical angle less the instructor's margin) up to
## escape_deg of climb, then after_s more of that climb. The ground under that path comes from a short profile along
## the track: probes points out to the path's far end (one ray a tick round-robin, all of them every tick once the
## lowest predicted clearance is within close_band_m of the margin) and the height over the ground now. When the
## warning path's lowest clearance is under margin_m: PULL UP and the tone; on auto, when the auto path's is: it takes
## the stick (JetInstructor.fly_to toward escape_deg of climb on the track: wings level, the pull, full power) until it
## climbs with clearance, then hands back with the aim on the nose. A last-moment save, not a nanny: a dive the pilot
## can still pull out of, a strafing run at 30 m, the take-off, a landing with the gear down near the strip and the
## auto-land never see it act.
## Cost: two paths of `steps` points (a few trig calls each) and one ray a tick (probes rays near the ground); nothing
## allocated per tick (the arrays are kept).

enum { OFF, WARN, AUTO }
const MODES: Dictionary = {"off": OFF, "warn": WARN, "auto": AUTO}
const STEPS: int = 16                   # points along a predicted path (two integration steps each)

var gc: Dictionary = {}                 # jet_controls.json gcas
var mode: int = AUTO
var warning: bool = false               # PULL UP this tick
var acting: bool = false                # AUTO PULL-UP: it has the stick this tick
## Read-only: it is pulling up now (the same as `acting`; the name other sections ask, e.g. JetBotPilot._safety).
var active: bool:
	get:
		return acting
var acts: int = 0                       # times it took the stick this flight (tests, smokes)
var warns: int = 0                      # times the warning came on
var act_t: float = 0.0                  # seconds it has had the stick this time
var low_auto: float = INF               # the auto path's lowest predicted clearance this tick (m)
var low_warn: float = INF               # the warning path's
var guard: String = ""                  # why it stands aside this tick ("" = watching): ground / autoland / landing / off
var rays: int = 0                       # rays cast this flight (the cost)
var _gy: PackedFloat32Array = PackedFloat32Array()   # the profile: ground height at ...
var _gd: PackedFloat32Array = PackedFloat32Array()   # ... this distance along the track (when it was cast)
var _rr: int = 0
var _fine: bool = true
var _xa: PackedFloat32Array = PackedFloat32Array()   # the auto path (metres along the track, world height)
var _za: PackedFloat32Array = PackedFloat32Array()
var _xw: PackedFloat32Array = PackedFloat32Array()   # the warning path
var _zw: PackedFloat32Array = PackedFloat32Array()
var _mode_set: String = "(unset)"   # (the setting and the level the mode was worked out for; a start no setting matches)
var _mode_lvl: StringName = &""
var _lm: Object = null
var _lm_looked: bool = false


func _init(c: Dictionary = {}) -> void:
	gc = c
	var n: int = maxi(2, int(gc.get("probes", 6)))
	_gy.resize(n)
	_gd.resize(n)
	_gy.fill(-INF)
	_gd.fill(0.0)
	for a: PackedFloat32Array in [_xa, _za, _xw, _zw]:
		a.resize(STEPS + 1)


## The mode the settings give this flight: jet_ground_avoid (off / warn / auto, or level: gcas.level_modes by the
## flight's assist level).
static func mode_for(flight: Object) -> int:
	var tc: Dictionary = GLData.table("jet_controls")
	var setting: String = str(GLSettings.values.get("jet_ground_avoid", (tc.get("settings", {}) as Dictionary).get("jet_ground_avoid", "level")))
	if setting == "level":
		setting = str(JetAssist.pick(flight, (tc.get("gcas", {}) as Dictionary).get("level_modes", "auto"), "auto"))
	return int(MODES.get(setting, AUTO))


## One tick (JetControlsMod.jet_input): decide, and on auto with the ground too close fly the stick in `inp`.
func tick(f: JetFlight, inp: Dictionary, delta: float) -> void:
	var set_now: String = str(GLSettings.values.get("jet_ground_avoid", ""))
	var lvl_now: StringName = JetAssist.of(f)
	if set_now != _mode_set or lvl_now != _mode_lvl:
		_mode_set = set_now
		_mode_lvl = lvl_now
		mode = mode_for(f)
	var was_warn: bool = warning
	warning = false
	guard = "off" if mode == OFF else _guard(f, inp)
	if guard != "":
		_stand_down(f)
		low_auto = INF
		low_warn = INF
		_fine = true
		return
	var s: JetRules.State = f.s
	var engines: bool = s.engine and s.eng_on and s.fuel > 0.0
	var esc: float = deg_to_rad(float(gc.get("escape_deg", 22.0)) if engines else float(gc.get("escape_deg_dead", 2.0)))
	var react: float = float(gc.get("react_s", 0.35))
	var x_far: float = predict(s, f.fm, f._ic, gc, react + float(gc.get("warn_react_s", 1.0)), esc, _xw, _zw)
	if mode == AUTO:
		x_far = maxf(x_far, predict(s, f.fm, f._ic, gc, react, esc, _xa, _za))
	_probe(f, x_far)
	var ground0: float = s.pos.y - f.agl
	var spacing: float = maxf(4.0, x_far / float(_gy.size()))
	low_warn = _lowest(_xw, _zw, ground0, spacing)
	low_auto = _lowest(_xa, _za, ground0, spacing) if mode == AUTO else INF
	var margin: float = float(gc.get("margin_m", 12.0))
	_fine = minf(low_warn, low_auto) < margin + float(gc.get("close_band_m", 40.0))
	warning = low_warn < margin
	if warning and not was_warn:
		warns += 1
	if mode != AUTO:
		acting = false
		return
	if acting:
		act_t += delta
		var climb: float = asin(clampf(s.vel.y / maxf(1.0, s.vel.length()), -1.0, 1.0))
		if climb > deg_to_rad(float(gc.get("release_climb_deg", 4.0))) and low_auto > margin + float(gc.get("release_band_m", 20.0)) \
				and act_t >= float(gc.get("min_act_s", 0.6)):
			_hand_back(f)
	elif low_auto < margin:
		acting = true
		acts += 1
		act_t = 0.0
	if acting:
		_fly(f, inp, _climb_needed(s, esc, margin) if engines else esc, engines)


## The climb the save flies: escape_deg, or steeper (up to escape_max_deg) when the ground the profile saw ahead rises
## faster than that (a hillside steeper than the escape climb).
func _climb_needed(s: JetRules.State, esc: float, margin: float) -> float:
	var need: float = esc
	for k: int in _gy.size():
		if _gd[k] > 1.0 and _gy[k] > -INF:
			need = maxf(need, atan2(_gy[k] + margin - s.pos.y, _gd[k]))
	return minf(need, deg_to_rad(float(gc.get("escape_max_deg", 40.0))))


## Why it stands aside now ("" = it watches): on the ground or rolling, the auto-land flying, the gear down near the
## strip (a pointed landing: JetLandingMod's approach and the touchdown are the pilot's), a shallow near-level descent
## over the strip itself.
func _guard(f: JetFlight, inp: Dictionary) -> String:
	if f.phase != JetFlight.Phase.AIR or f.s.on_ground:
		return "ground"
	if f.agl <= 0.0:
		return "unmeasured"   # (the flight measures the height over the ground after the mods' input: the first tick in the air)
	if bool(inp.get("autoland", false)) or JetAssist.autoland(f):
		return "autoland"
	if not _lm_looked:
		_lm_looked = true
		_lm = JetMods.find(f, &"JetLandingMod")   # (once a flight: the mods are fixed at its start)
	if _lm != null and is_instance_valid(_lm) and bool(_lm.get(&"engaged")):
		return "autoland"
	if f.s.gear_pos > 0.5 and near_strip(f.s.pos, f.strip, float(gc.get("strip_guard_m", 1500.0))):
		return "landing"
	if not f.strip.is_empty() and JetRules.on_strip(f.s.pos, f.strip, float(gc.get("over_strip_lat_m", 40.0)), float(gc.get("over_strip_len_m", 120.0))) 			and f.s.vel.y > -sin(deg_to_rad(float(gc.get("over_strip_max_dive_deg", 8.0)))) * f.s.vel.length() 			and absf(JetRules.bank_angle(f.s.basis)) < deg_to_rad(float(gc.get("over_strip_max_bank_deg", 30.0))):
		return "strip"   # (a shallow, near-level descent over the strip itself, gear or no gear, is a touchdown and the pilot's: UPDATE 23's PULL UP kept quiet here too; a dive or a hard bank over it is still watched)
	return ""


## Is `pos` within `guard_m` (flat) of the strip's ends?
static func near_strip(pos: Vector3, strip: Dictionary, guard_m: float) -> bool:
	if strip.is_empty():
		return false
	var c: Vector3 = strip.get("center", pos)
	return Vector2(pos.x - c.x, pos.z - c.z).length() <= float(strip.get("length", 240.0)) * 0.5 + guard_m


## The load factor the wing can carry at `v` short of the critical angle less the instructor's margin, and the
## level's instructor g_max, whichever is less.
static func n_avail(s: JetRules.State, v: float, fm: FlightModel.Cfg, ic: Dictionary) -> float:
	var crit: float = FlightModel.crit_alpha(s.flap_pos, fm)
	var n_stall: float = fm.wing_k * v * v * FlightModel.cl(crit - float(ic.get("alpha_margin_deg", 2.0)), s.flap_pos, fm) * FlightModel.lift_mult(s, fm) / fm.g
	return maxf(0.3, minf(minf(float(ic.get("g_max", 6.0)), fm.g_limit), n_stall))


## The recovery flown on paper from state `s`: `react` s unloaded and rolling level (the sink grows by g x (1 - cos
## bank), or at the rate the load now gives if that is worse: a pilot pushing keeps pushing), then the pull at g_share x n_avail to `esc` rad of climb, then after_s on it, at constant speed. Fills `xs`
## (metres along the flat track from here) and `zs` (world height), STEPS + 1 points each, and returns the farthest x.
## Pure (tests call it).
static func predict(s: JetRules.State, fm: FlightModel.Cfg, ic: Dictionary, c: Dictionary, react: float, esc: float, xs: PackedFloat32Array, zs: PackedFloat32Array) -> float:
	var g: float = fm.g
	var v: float = maxf(5.0, s.vel.length())
	var bank: float = absf(JetRules.bank_angle(s.basis))
	var t_roll: float = 0.0
	if bank > deg_to_rad(5.0):
		t_roll = bank / maxf(0.4, FlightModel.roll_rate_max(v, fm)) + fm.roll_tau
	var t_d: float = react + t_roll
	var a_z: float = -g * clampf(1.0 - cos(bank), 0.0, 1.0)
	# (a pilot pushing now keeps pushing through the reaction: the sink grows at today's rate if that is worse)
	var gam0: float = asin(clampf(s.vel.y / v, -1.0, 1.0))
	a_z = minf(a_z, g * (s.g_load * cos(bank) * cos(gam0) - 1.0))
	var n_eff: float = maxf(1.3, float(c.get("g_share", 0.85)) * n_avail(s, v, fm, ic))
	var vz1: float = clampf(s.vel.y + a_z * t_d, -v, v)
	var gam1: float = asin(clampf(vz1 / v, -1.0, 1.0))
	var t_pull: float = maxf(0.0, (esc - gam1) * v / (g * maxf(0.3, n_eff - 1.0)))
	var horizon: float = t_d + t_pull + float(c.get("after_s", 1.2))
	var h: float = horizon / float(STEPS * 2)
	var x: float = 0.0
	var z: float = s.pos.y
	var vz: float = clampf(s.vel.y, -v, v)
	var gam: float = asin(clampf(vz / v, -1.0, 1.0))
	var t: float = 0.0
	xs[0] = 0.0
	zs[0] = z
	for i: int in STEPS:
		for k: int in 2:
			if t < t_d:
				var vz2: float = clampf(vz + a_z * h, -v, v)
				z += (vz + vz2) * 0.5 * h
				x += sqrt(maxf(0.0, v * v - vz * vz)) * h
				vz = vz2
				gam = asin(clampf(vz / v, -1.0, 1.0))
			else:
				var g2: float = minf(esc, gam + g * (n_eff - cos(gam)) / v * h) if gam < esc else esc
				var gm: float = (gam + g2) * 0.5
				z += v * sin(gm) * h
				x += v * cos(gm) * h
				gam = g2
			t += h
		xs[i + 1] = x
		zs[i + 1] = z
	return x


## The profile's rays: one a tick round-robin (all of them while close), out to `x_far` along the track.
func _probe(f: JetFlight, x_far: float) -> void:
	var s: JetRules.State = f.s
	var flat: Vector3 = Vector3(s.vel.x, 0.0, s.vel.z)
	flat = flat.normalized() if flat.length() > 1.0 else JetAssist.flat(s.fwd())
	var n: int = _gy.size()
	var rise: float = float(gc.get("probe_rise_m", 120.0))
	var from: int = 0 if _fine else _rr
	var to: int = n if _fine else _rr + 1
	for k: int in range(from, to):
		var d: float = maxf(4.0, x_far) * float(k + 1) / float(n)
		var p: Vector3 = s.pos + flat * d
		_gd[k] = d
		# (the ray starts probe_rise_m over the warning path's height there and reaches 400 m down: JetFlight._ground_y)
		_gy[k] = f.ground_at(Vector3(p.x, minf(s.pos.y, z_at(_xw, _zw, d)) + rise, p.z))
		rays += 1
	_rr = (_rr + 1) % n


## The path's height at `d` metres along it (linear between its points; past its end, its last).
static func z_at(xs: PackedFloat32Array, zs: PackedFloat32Array, d: float) -> float:
	for i: int in range(1, xs.size()):
		if xs[i] >= d:
			var span: float = xs[i] - xs[i - 1]
			return zs[i] if span < 0.001 else lerpf(zs[i - 1], zs[i], (d - xs[i - 1]) / span)
	return zs[zs.size() - 1]


## The lowest clearance along a path over the profile (the highest ground within `spacing` of each point).
func _lowest(xs: PackedFloat32Array, zs: PackedFloat32Array, ground0: float, spacing: float) -> float:
	var low: float = INF
	for i: int in xs.size():
		var x: float = xs[i]
		var gy: float = ground0 if x <= spacing else -INF
		for k: int in _gy.size():
			if absf(_gd[k] - x) <= spacing:
				gy = maxf(gy, _gy[k])
		if gy == -INF:
			gy = ground0
		low = minf(low, zs[i] - gy)
	return low


## The save: the instructor flies the aim escape_deg up on the track (wings level, then the pull, at most the level's
## G), full power with the engines; the airbrake in; the aim is left there so mouse-aim carries on from it.
func _fly(f: JetFlight, inp: Dictionary, esc: float, engines: bool) -> void:
	var s: JetRules.State = f.s
	var flat: Vector3 = Vector3(s.vel.x, 0.0, s.vel.z)
	flat = flat.normalized() if flat.length() > 1.0 else JetAssist.flat(s.fwd())
	var aim: Vector3 = (flat * cos(esc) + Vector3.UP * sin(esc)).normalized()
	var r: Dictionary = JetInstructor.fly_to(s, aim, f.fm, f._ic, {})
	inp["pitch"] = r["pitch"]
	inp["roll"] = r["roll"]
	inp["yaw"] = r["yaw"]
	if engines:
		inp["throttle_set"] = 1.0
	s.airbrake = false
	f.aim_dir = aim


## Climbing with clearance: the stick back to the pilot, the aim on the nose (mouse-aim does not dive again; Easy
## holds the height it has now).
func _hand_back(f: JetFlight) -> void:
	acting = false
	act_t = 0.0
	f.aim_dir = f.s.fwd()
	if f.easy != null:
		# Easy hands off: the height held is where this climb levels out gently (no push over the top)
		f.easy.takeoff = false
		f.easy.still_t = f.easy.n("hands_off_s", 1.5)
		f.easy.holding = true
		f.easy.hold_h = JetControlsMod.key_hold_h(f)


func _stand_down(f: JetFlight) -> void:
	if acting:
		_hand_back(f)
	acting = false
	act_t = 0.0
