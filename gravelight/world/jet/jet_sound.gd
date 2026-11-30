class_name JetSound
extends Node3D
## T-333 (UPDATE 23 §3): the Ho 229's sound, one node on the flight (JetFlight._sound feeds it every tick) or on a
## co-op partner's JetHub.JetFollower (fed from what the follower sees: its own estimate of the speed, no network
## messages). All generated (gravelight/tools_src/gen_audio_jet.py, our own work; keys jet_*), mixed per
## docs/AUDIO_MIX.md: the SFX bus, one-shots at the vehicle level (the Sherman's), the beds under the footsteps.
##   engines    one whine per engine at its exhaust, its pitch and level following that engine's spool (not the
##              lever): an engine shot out winds down and goes quiet, heard on its side; a shared exhaust roar by thrust
##   wind       with speed (pitch and level); the buffet's rumble near the critical angle; an overspeed rattle past
##              sound.rattle_from x VNE; a creak in a hard pull (one-shot past creak_g, with a cooldown)
##   levers     the gear's and the flaps' motors while they travel, the gear's thunk as it locks up or down, the
##              airbrake's roar by its travel and the speed
##   wheels     the tyres' rumble on the ground by speed, the touchdown's chirp and thump (touchdown())
##   cannon     a thump per few rounds at the muzzle (cannon()), with a distant echo at the guns' line far out: the
##              ground under the burst hears it like a player there would
##   fire       an engine on fire crackles at its exhaust
##   follower   the engines and the wind from the follower's own speed estimate, pitch-shifted by the closing speed
##              to the listener (a Doppler pass-by), heard far (sound.far_m)
## Every level / pitch is computed by levels() (pure; test_u23_jet_damage checks an engine out goes quiet).

const LOOPS: Array[String] = ["whine_l", "whine_r", "roar", "wind", "buffet", "rattle", "gear_motor", "flap_motor", "brake", "tyres", "fire_l", "fire_r"]
const KEYS: Dictionary = {"whine_l": "jet_turbine", "whine_r": "jet_turbine", "roar": "jet_roar", "wind": "jet_wind",
	"buffet": "jet_buffet", "rattle": "jet_rattle", "gear_motor": "jet_gear_motor", "flap_motor": "jet_flap_motor",
	"brake": "jet_airbrake", "tyres": "jet_tyres", "fire_l": "jet_fire", "fire_r": "jet_fire"}
const SILENT: float = -80.0

var follower: bool = false
var cfg: Dictionary = {}
var exhaust_l: Vector3 = Vector3.INF     # the left exhaust in the jet's frame (the flight sets it from the model's anchor)
var players: Dictionary = {}             # loop name -> AudioStreamPlayer3D
var last: Dictionary = {}                # the last levels() (tests, the capture log)
var _prev_gear: float = -1.0
var _prev_flap: float = -1.0
var _prev_ground: bool = true
var _creak_cd: float = 0.0
var _shot_n: int = 0
var _prev_pos: Vector3 = Vector3.INF


func _init(as_follower: bool = false) -> void:
	follower = as_follower
	name = "JetSound"
	cfg = GLData.table("jet").get("sound", {})


func _ready() -> void:
	var exa: Array = cfg.get("exhaust_l", [-1.3, 1.5, 3.4])
	var ex: Vector3 = exhaust_l if exhaust_l.is_finite() else Vector3(float(exa[0]), float(exa[1]), float(exa[2]))
	for k: String in LOOPS:
		if follower and not (k in ["whine_l", "whine_r", "roar", "wind"]):
			continue
		var p: AudioStreamPlayer3D = AudioDirector.make_loop_3d(str(KEYS[k]), self, SILENT)
		if p == null:
			continue
		p.unit_size = float(cfg.get("unit_size", 12.0))
		p.max_distance = float(cfg.get("far_m" if follower or k in ["whine_l", "whine_r", "roar"] else "near_m", 900.0 if follower else 120.0))
		p.attenuation_filter_cutoff_hz = float(cfg.get("filter_hz", 7000.0))
		p.attenuation_filter_db = -18.0
		if k.ends_with("_l") or k.ends_with("_r"):
			var side: float = -1.0 if k.ends_with("_l") else 1.0
			p.position = Vector3(absf(ex.x) * side, ex.y, ex.z)
		players[k] = p


func f(key: String, fallback: float) -> float:
	return float(cfg.get(key, fallback))


## Each loop's [volume_db, pitch] for this state. `st`: spool_l, spool_r (0..1), fire_l, fire_r (bool), speed (m/s),
## buffet, stall (0..1), g, gear_moving, flap_moving (bool), brake (0..1), on_ground (bool), vne (m/s), idle (spool).
func levels(st: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var idle: float = float(st.get("idle", 0.3))
	var sp: float = float(st.get("speed", 0.0))
	var vne: float = maxf(1.0, float(st.get("vne", 165.0)))
	var thrust_k: float = 0.0
	for i: int in 2:
		var n: float = float(st.get("spool_l" if i == 0 else "spool_r", 0.0))
		# the whine: silent stopped, rising through the start to idle, its pitch with the spool
		var lvl: float = clampf(n / maxf(0.05, idle), 0.0, 1.0)
		var db: float = SILENT if n < 0.02 else lerpf(f("whine_min_db", -26.0), f("whine_db", -8.0), sqrt(lvl)) + f("whine_full_db", 3.0) * clampf((n - idle) / (1.0 - idle), 0.0, 1.0)
		out["whine_" + ("l" if i == 0 else "r")] = [db, f("whine_pitch_lo", 0.35) + n * (f("whine_pitch_hi", 1.25) - f("whine_pitch_lo", 0.35))]
		thrust_k += 0.5 * clampf((n - idle) / (1.0 - idle), 0.0, 1.0)
		var burning: bool = bool(st.get("fire_l" if i == 0 else "fire_r", false))
		out["fire_" + ("l" if i == 0 else "r")] = [f("fire_db", -10.0) if burning else SILENT, 1.0]
	var anyn: float = maxf(float(st.get("spool_l", 0.0)), float(st.get("spool_r", 0.0)))
	out["roar"] = [SILENT if anyn < idle * 0.8 else lerpf(f("roar_min_db", -24.0), f("roar_db", -6.0), thrust_k), 0.8 + 0.3 * thrust_k]
	var wk: float = clampf(sp / maxf(1.0, f("wind_full_mps", 150.0)), 0.0, 1.2)
	out["wind"] = [SILENT if sp < 3.0 else lerpf(f("wind_min_db", -34.0), f("wind_db", -6.0), sqrt(minf(wk, 1.0))), 0.7 + 0.5 * wk]
	var bk: float = clampf(maxf(float(st.get("buffet", 0.0)), float(st.get("stall", 0.0))), 0.0, 1.0)
	out["buffet"] = [SILENT if bk < 0.05 or bool(st.get("on_ground", false)) else lerpf(f("buffet_min_db", -24.0), f("buffet_db", -4.0), bk), 0.9 + 0.2 * bk]
	var rk: float = clampf((sp / vne - f("rattle_from", 0.88)) / maxf(0.01, 1.05 - f("rattle_from", 0.88)), 0.0, 1.0)
	out["rattle"] = [SILENT if rk <= 0.0 else lerpf(f("rattle_min_db", -20.0), f("rattle_db", -3.0), rk), 1.0 + 0.2 * rk]
	out["gear_motor"] = [f("gear_motor_db", -12.0) if bool(st.get("gear_moving", false)) else SILENT, 1.0]
	out["flap_motor"] = [f("flap_motor_db", -15.0) if bool(st.get("flap_moving", false)) else SILENT, 1.0]
	var brk: float = clampf(float(st.get("brake", 0.0)), 0.0, 1.0) * clampf(sp / 90.0, 0.0, 1.2)
	out["brake"] = [SILENT if brk < 0.03 else lerpf(f("brake_min_db", -22.0), f("brake_db", -5.0), minf(brk, 1.0)), 0.85 + 0.25 * minf(brk, 1.0)]
	var tk: float = clampf(sp / 40.0, 0.0, 1.0)
	out["tyres"] = [SILENT if not bool(st.get("on_ground", false)) or sp < 1.0 else lerpf(f("tyres_min_db", -24.0), f("tyres_db", -8.0), tk), 0.7 + 0.6 * tk]
	return out


func _apply(lv: Dictionary, pitch_mult: float = 1.0) -> void:
	last = lv
	for k: Variant in lv.keys():
		var p: AudioStreamPlayer3D = players.get(k)
		if p == null:
			continue
		var v: Array = lv[k]
		var db: float = float(v[0])
		if db <= SILENT + 1.0:
			if p.playing:
				p.stop()
			continue
		p.volume_db = db
		p.pitch_scale = clampf(float(v[1]) * pitch_mult, 0.05, 4.0)
		if not p.playing:
			p.play()


## The pilot's machine, every tick: the flight's state.
func update_flight(s: JetRules.State, fm: FlightModel.Cfg, fire: Array, delta: float) -> void:
	var gear_moving: bool = _prev_gear >= 0.0 and absf(s.gear_pos - _prev_gear) > 0.0001
	var flap_moving: bool = _prev_flap >= 0.0 and absf(s.flap_pos - _prev_flap) > 0.0001
	_prev_flap = s.flap_pos
	var st: Dictionary = {"spool_l": s.spool(0), "spool_r": s.spool(1), "fire_l": bool(fire[0]), "fire_r": bool(fire[1]),
		"speed": s.speed, "buffet": s.buffet, "stall": s.stall, "g": s.g_load, "gear_moving": gear_moving,
		"flap_moving": flap_moving, "brake": s.brake_pos, "on_ground": s.on_ground, "vne": fm.vne if fm != null else 165.0, "idle": fm.idle_n if fm != null else 0.3}
	_apply(levels(st))
	# the gear's thunk as it locks
	if _prev_gear >= 0.0 and ((s.gear_pos >= 0.999 and _prev_gear < 0.999) or (s.gear_pos <= 0.001 and _prev_gear > 0.001)):
		AudioDirector.play_3d("jet_gear_thunk", global_position, 0.0, 0.05)
	_prev_gear = s.gear_pos
	# a creak in a hard pull
	_creak_cd -= delta
	if absf(s.g_load) > f("creak_g", 5.0) and _creak_cd <= 0.0 and not s.on_ground:
		_creak_cd = f("creak_gap_s", 2.2)
		AudioDirector.play_3d("jet_creak", global_position, f("creak_db", -4.0) + 2.0 * clampf(absf(s.g_load) - f("creak_g", 5.0), 0.0, 3.0), 0.08)
	_prev_ground = s.on_ground


## A touchdown: the tyres' chirp and the thump, harder with the sink rate.
func touchdown(sink: float) -> void:
	AudioDirector.play_3d("jet_touchdown", global_position, clampf(-6.0 + sink * 2.0, -8.0, 4.0), 0.06)


## A round from the guns at `at` (every cannon.sound_every rounds a thump; a distant echo out along `dir`).
func cannon(at: Vector3, dir: Vector3) -> void:
	_shot_n += 1
	if _shot_n % maxi(1, int(f("cannon_every", 2.0))) != 0:
		return
	AudioDirector.play_3d("jet_cannon", at, f("cannon_db", 0.0), 0.06)
	if _shot_n % maxi(1, int(f("echo_every", 6.0))) == 0:
		AudioDirector.play_3d("jet_cannon_far", at + dir * f("echo_m", 160.0), f("echo_db", -2.0), 0.08)


## A hit on the airframe (a claw, a bolt).
func hit(at: Vector3) -> void:
	AudioDirector.play_3d("jet_hit", at, f("hit_db", -2.0), 0.08)


## A co-op partner's machine: the follower's estimate (its own speed from its moves); the pitch carries the Doppler
## shift of the closing speed to this machine's listener.
func update_follower(speed: float, vel: Vector3, delta: float) -> void:
	var n: float = clampf(f("follow_spool_min", 0.55) + speed / maxf(1.0, f("follow_spool_v", 120.0)) * (1.0 - f("follow_spool_min", 0.55)), 0.0, 1.0)
	var lv: Dictionary = levels({"spool_l": n, "spool_r": n, "speed": speed, "idle": 0.3})
	var mult: float = 1.0
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		mult = doppler(global_position, vel, cam.global_position, f("sound_mps", 340.0))
	_apply(lv, mult)
	_prev_pos = global_position


## The Doppler factor heard at `ear` from a source at `src` moving at `vel` (speed of sound `c`).
static func doppler(src: Vector3, vel: Vector3, ear: Vector3, c: float) -> float:
	var to_ear: Vector3 = ear - src
	if to_ear.length() < 0.5:
		return 1.0
	var closing: float = vel.dot(to_ear.normalized())
	return clampf(c / maxf(c * 0.3, c - closing), 0.6, 1.6)
