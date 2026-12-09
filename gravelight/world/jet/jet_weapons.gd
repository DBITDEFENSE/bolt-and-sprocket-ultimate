class_name JetWeapons
extends Node
## UPDATE 27 (T-365): the Ho 229's missiles, rockets, lock-on, target keys and bomb sight: section 5's flight module
## (JetMods; data/gravelight/jet_weapons.json names it). One per flight, a child of it.
##
##   jet_start   the load (missile.count Irrlicht, rocket.count Hagel: rearmed with every fresh flight, i.e. when the
##               ground crew has turned the jet round after a landing, the moment the cannon and the bombs are),
##               the pool (JetMissiles, on the map so a missile in the air outlives a landing), the lock (JetLock),
##               the bomb sight (JetBombsight), and for the local pilot the target HUD (JetTargetHud) and the tones
##   jet_input   the keys: jet_missile (fires the weapon in hand), jet_weapon_mode (Irrlicht / Hagel),
##               jet_target_next, jet_target_nearest, jet_bomb_view; input_override carries the same as bools
##               ("missile", "weapon_mode", "target_next", "target_nearest", "bomb_view") and "weapon_set" (0 / 1)
##   jet_step    the selected target, the lock (Irrlicht in hand, some left, in the air), the launch, the salvo's
##               ripple, the bomb sight
## Other sections: selected(flight) is the target the pilot picked (else the one being locked), for T-363's look-at
## key and T-366's school; rearm() / add_missiles(n) for T-369's reward.

enum Mode { MISSILE, ROCKET }

var flight: JetFlight = null
var wc: Dictionary = {}
var missiles: int = 0
var rockets: int = 0
var mode: int = Mode.MISSILE
var missile_bonus: int = 0               # T-369's upgrade: more Irrlicht per load (add_missiles)
var lock: JetLock = null
var proj: JetMissiles = null
var sight: JetBombsight = null
var hud_node: Control = null
var fired_missiles: int = 0
var fired_rockets: int = 0
var guided_launches: int = 0
var rocket_impact: Vector3 = Vector3.INF  # with the Hagel in hand: where a rocket fired now strikes (the HUD's pip)
## (T-375) the scatter of the Hagel and of the cannon (JetGunnery reads it): its own source, so what else draws from
## the global one (demons, sounds, the flak) never moves where a salvo falls. Seeded at the flight's start from
## seed_next when a smoke or a test has set it (>= 0), else by one draw from the global source (random in the game,
## which randomizes it at boot; still repeatable for a harness that seeded the global source before the flight).
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
static var seed_next: int = -1
var pass_t: float = 0.0                  # T-392, the rearm pass: seconds inside the gate this time
var pass_cd: float = 0.0                 # ... seconds until the crew has the next load ready
var passes: int = 0                      # ... loads taken in the air this flight
var _pc: Dictionary = {}
var _dry_told: bool = false
var dry_switches: int = 0                # T-392, the dry switch: times the fire key went over to the loaded weapon
var _ds: Dictionary = {}                 # ... jet_weapons.json dry_switch
var _switched: bool = false              # ... the Hagel is in hand because the Irrlicht ran out
var _rocket_load: int = 24               # ... the Hagel's full load (read once: the pass asks every tick)
var _selected: Node = null
var _targets: Array = []
var _gap_t: float = 0.0
var _salvo_left: int = 0
var _salvo_t: float = 0.0
var _rail_m: int = 0
var _rail_r: int = 0
var _tone: AudioStreamPlayer = null
var _solid: AudioStreamPlayer = null


func _init() -> void:
	name = "JetWeapons"


# ================================================================== the hooks (JetMods)

func jet_start(f: Node) -> void:
	flight = f as JetFlight
	wc = GLData.table("jet_weapons")
	_pc = wc.get("rearm_pass", {})
	_ds = wc.get("dry_switch", {})
	_rocket_load = int((wc.get("rocket", {}) as Dictionary).get("count", 24))
	if seed_next >= 0:
		rng.seed = seed_next
	else:
		rng.seed = randi()
	rearm()
	lock = JetLock.new()
	proj = JetMissiles.new()
	proj.flight = flight
	proj.shooter_pid = _pid()
	var parent: Node = flight.get_parent() if flight.get_parent() != null else flight
	parent.add_child(proj)
	sight = JetBombsight.new()
	sight.weapons = self
	sight.flight = flight
	add_child(sight)
	if flight.hud != null and is_instance_valid(flight.hud):
		hud_node = JetTargetHud.new()
		hud_node.set(&"weapons", self)
		flight.hud.add_child(hud_node)
		flight.hud.set(&"targets_drawn_elsewhere", true)
		var sc: Dictionary = wc.get("sound", {})
		if AudioDirector.has_sound("jet_lock_tone"):
			_tone = AudioDirector.make_loop_2d("jet_lock_tone", self, float(sc.get("tone_db", -10.0)))
		if AudioDirector.has_sound("jet_lock_solid"):
			_solid = AudioDirector.make_loop_2d("jet_lock_solid", self, float(sc.get("solid_db", -9.0)))


func jet_input(f: Node, inp: Dictionary, _delta: float) -> void:
	var fl: JetFlight = f as JetFlight
	if fl.input_override is Dictionary:
		return   # (the override's own keys are already in inp)
	if fl.pilot == null or not is_instance_valid(fl.pilot) or not fl.pilot.is_local or GameState.input_blocked:
		return
	if GameState.phase != GameState.Phase.PLAYING:
		return
	inp["missile"] = _pressed(&"jet_missile")
	inp["weapon_mode"] = _pressed(&"jet_weapon_mode")
	inp["target_next"] = _pressed(&"jet_target_next")
	inp["target_nearest"] = _pressed(&"jet_target_nearest")
	inp["bomb_view"] = _pressed(&"jet_bomb_view")


func jet_step(f: Node, inp: Dictionary, delta: float) -> void:
	var fl: JetFlight = f as JetFlight
	var air: bool = fl.phase == JetFlight.Phase.AIR
	_targets = JetTargets.all(get_tree()) if is_inside_tree() else []
	if _selected != null and (not JetTargets.alive(_selected) or not _targets.has(_selected)):
		_selected = null
	if bool(inp.get("target_next", false)):
		select_next()
	if bool(inp.get("target_nearest", false)):
		select_nearest()
	if inp.has("weapon_set"):
		mode = clampi(int(inp["weapon_set"]), 0, 1)
	elif bool(inp.get("weapon_mode", false)):
		mode = Mode.ROCKET if mode == Mode.MISSILE else Mode.MISSILE
	# the lock
	if air and mode == Mode.MISSILE and missiles > 0:
		lock.step(fl, fl.xf_now(), _targets, _selected, delta, _sight_fn())
	elif lock.target != null:
		lock.reset()
	_tones()
	# the weapons
	_gap_t = maxf(0.0, _gap_t - delta)
	if air and bool(inp.get("missile", false)):
		_dry_switch(fl)
		if mode == Mode.MISSILE:
			fire_missile()
		else:
			fire_salvo()
	if _salvo_left > 0:
		_salvo_t -= delta
		while _salvo_left > 0 and _salvo_t <= 0.0 and air:
			_rocket_once()
			_salvo_left -= 1
			_salvo_t += float((wc.get("rocket", {}) as Dictionary).get("ripple_s", 0.06))
		if not air:
			_salvo_left = 0
	if bool(inp.get("bomb_view", false)) and air:
		sight.toggle_view()
	sight.step(delta)
	rocket_impact = rocket_point() if air and mode == Mode.ROCKET and rockets > 0 else Vector3.INF
	_rearm_pass(fl, air, delta)


## Where a Hagel fired now (no spread) strikes the world or the open country within its range: the bomb sight's sweep
## with the rocket's start, its gravity and no drag.
func rocket_point() -> Vector3:
	var rc: Dictionary = wc.get("rocket", {})
	var xf: Transform3D = flight.xf_now()
	var speed: float = float(rc.get("speed_mps", 300.0))
	var v0: Vector3 = flight.s.velocity() + (-xf.basis.z) * speed
	var excl: Array = [flight.pilot.get_rid()] if flight.pilot != null and is_instance_valid(flight.pilot) else []
	var h: JetHub = flight.hub if flight.hub != null and is_instance_valid(flight.hub) else null
	var bc: Dictionary = wc.get("bombsight", {})
	var got: Array = JetBombsight.predict(flight, xf.origin, v0, proj.gravity if proj != null else 9.8, 0.0,
		1.0 / maxf(1.0, float(Engine.physics_ticks_per_second)), float(bc.get("chunk_s", 0.25)),
		float(rc.get("range_m", 1300.0)) / maxf(1.0, speed), JetFlight.MASK_GROUND, excl, h != null and h.terrain)
	return got[0] if not got.is_empty() else Vector3.INF


func jet_end(_f: Node, _landed: bool) -> void:
	if proj != null and is_instance_valid(proj):
		proj.orphaned = true
		proj.flight = null
	if sight != null and is_instance_valid(sight):
		sight.close_view()
	if _tone != null:
		_tone.stop()
	if _solid != null:
		_solid.stop()
	if hud_node != null and is_instance_valid(hud_node):
		hud_node.queue_free()


static func _pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _pid() -> int:
	return flight.pilot.player_id if flight != null and flight.pilot != null and is_instance_valid(flight.pilot) else 0


func _sight_fn() -> Callable:
	var near: float = float((wc.get("lock", {}) as Dictionary).get("los_near_m", 4.0))
	var samples: int = int((wc.get("lock", {}) as Dictionary).get("los_samples", 8))
	var excl: Array = [flight.pilot.get_rid()] if flight.pilot != null and is_instance_valid(flight.pilot) else []
	return func(a: Vector3, b: Vector3) -> bool: return JetTargets.line_clear(flight, a, b, near, samples, excl)


# ================================================================== the load

func capacity() -> int:
	return int((wc.get("missile", {}) as Dictionary).get("count", 4)) + missile_bonus


## A full load (a fresh flight: the ground crew's turnaround after a landing).
func rearm() -> void:
	missiles = capacity()
	rockets = int((wc.get("rocket", {}) as Dictionary).get("count", 24))


## T-369's upgrade: `n` more Irrlicht per load, loaded now.
func add_missiles(n: int) -> void:
	missile_bonus += n
	missiles += n


# ================================================================== the dry switch (T-392)

## The fire key pressed with the weapon in hand empty and the other one loaded: the other one comes to hand (and
## fires, this same press). Easy and Assisted (jet_weapons.json dry_switch); Direct keeps its own switch key only.
## The Irrlicht come back to hand with the next load (take_load, or a fresh flight).
func _dry_switch(fl: JetFlight) -> void:
	if mode == Mode.MISSILE and missiles <= 0 and rockets > 0:
		if bool(JetAssist.pick(fl, _ds.get("on", false), false)):
			mode = Mode.ROCKET
			dry_switches += 1
			_switched = true
	elif mode == Mode.ROCKET and rockets <= 0 and _salvo_left <= 0 and missiles > 0:
		if bool(JetAssist.pick(fl, _ds.get("on", false), false)):
			mode = Mode.MISSILE
			dry_switches += 1
			_switched = false


# ================================================================== the rearm pass (T-392)

## Is a jet at `pos`, `agl` m over the ground, inside the rearm gate of `strip` ({center, dir, length})? The gate lies
## over the runway: within side_m of its centre line (the ends rounded) and no higher than max_agl_m. Pure.
static func in_gate(pos: Vector3, agl: float, strip: Dictionary, pc: Dictionary) -> bool:
	if strip.is_empty() or agl > float(pc.get("max_agl_m", 100.0)):
		return false
	return gate_dist(pos, strip) <= float(pc.get("side_m", 120.0))


## The flat distance from `pos` to the runway's centre line (a segment `length` long). Pure.
static func gate_dist(pos: Vector3, strip: Dictionary) -> float:
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var d: Vector3 = strip.get("dir", Vector3.FORWARD)
	var half: float = float(strip.get("length", 0.0)) * 0.5
	var rx: float = pos.x - c.x
	var rz: float = pos.z - c.z
	var along: float = clampf(rx * d.x + rz * d.z, -half, half)
	var ox: float = rx - d.x * along
	var oz: float = rz - d.z * along
	return sqrt(ox * ox + oz * oz)


## Any store under its full load (what a pass would fill).
func spent() -> bool:
	if flight == null or not is_instance_valid(flight):
		return false
	return missiles < capacity() or rockets < _rocket_load or flight.ammo < int(flight._cc.get("ammo", 360)) or flight.bombs < int(flight._bc.get("count", 6))


## The HUD's question: is the airfield worth pointing out now (a store is empty, the pass is on and the crew ready)?
func pass_wanted() -> bool:
	if not bool(_pc.get("on", false)) or flight == null or not is_instance_valid(flight) or flight.phase != JetFlight.Phase.AIR:
		return false
	return pass_cd <= 0.0 and (missiles <= 0 or flight.ammo <= 0)


## The rearm pass: low over the runway for hold_s with a store under its load, and the ground crew's load is aboard
## (the cannon, the Irrlicht, the Hagel, the bombs; no fuel and no repair: those are a landing's). The next one is
## cooldown_s later. Every level; nothing here flies the jet.
func _rearm_pass(fl: JetFlight, air: bool, delta: float) -> void:
	pass_cd = maxf(0.0, pass_cd - delta)
	if not bool(_pc.get("on", false)):
		return
	if not air:
		pass_t = 0.0
		return
	if not _dry_told and missiles <= 0 and pass_cd <= 0.0:
		_dry_told = true
		_toast(fl, str(_pc.get("dry_text", "")), float(_pc.get("dry_s", 4.0)))
	# (the cheap questions first: nearly every tick ends at the height)
	if pass_cd > 0.0 or fl.agl > float(_pc.get("max_agl_m", 100.0)) or not spent() or not in_gate(fl.s.pos, fl.agl, fl.strip, _pc):
		pass_t = 0.0
		return
	pass_t += delta
	if pass_t >= float(_pc.get("hold_s", 1.0)):
		take_load(fl)


## The load aboard now (the pass's end; tests).
func take_load(fl: JetFlight) -> void:
	rearm()
	fl.ammo = int(fl._cc.get("ammo", 360))
	fl.bombs = int(fl._bc.get("count", 6))
	passes += 1
	if _switched:
		mode = Mode.MISSILE   # (the dry switch took the Hagel to hand: the Irrlicht are back)
		_switched = false
	pass_t = 0.0
	pass_cd = float(_pc.get("cooldown_s", 30.0))
	_dry_told = false
	_toast(fl, str(_pc.get("done_text", "")))
	if fl.pilot != null and is_instance_valid(fl.pilot) and fl.pilot.is_local and fl.hud != null and AudioDirector.has_sound(str(_pc.get("sound", ""))):
		AudioDirector.play_2d(str(_pc.get("sound", "")), float(_pc.get("sound_db", -6.0)))


func _toast(fl: JetFlight, text: String, seconds: float = -1.0) -> void:
	if text == "" or fl.hud == null:
		return
	var h: JetKeyHints = JetKeyHints.of(fl)
	if h != null:
		h.toast(text, seconds)


# ================================================================== targets

## The target the pilot picked (jet_target_next / jet_target_nearest), else the one the lock is on; null if none.
func selected(_f: Node = null) -> Node:
	if _selected != null and JetTargets.alive(_selected):
		return _selected
	if lock != null and lock.target != null and JetTargets.alive(lock.target):
		return lock.target
	return null


func targets() -> Array:
	return _targets


func _hostiles_by_distance() -> Array:
	var mc: Dictionary = wc.get("marks", {})
	var reach: float = float(mc.get("max_range_m", 2600.0))
	var out: Array = []
	for n: Variant in _targets:
		var d: Dictionary = JetTargets.info(n)
		var dist: float = (d["pos"] as Vector3).distance_to(flight.s.pos)
		if bool(d["hostile"]) and dist <= reach:
			out.append([dist, n])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out


## jet_target_next: the hostiles nearest first, round and round.
func select_next() -> Node:
	var order: Array = _hostiles_by_distance()
	if order.is_empty():
		_selected = null
		return null
	var at: int = -1
	for k: int in order.size():
		if order[k][1] == _selected:
			at = k
			break
	_selected = order[(at + 1) % order.size()][1]
	return _selected


## jet_target_nearest: the hostile nearest the nose (inside marks.nearest_cone_deg), else the nearest of all.
func select_nearest() -> Node:
	var cone: float = deg_to_rad(float((wc.get("marks", {}) as Dictionary).get("nearest_cone_deg", 45.0)))
	var order: Array = _hostiles_by_distance()
	var best: Node = null
	var best_ang: float = INF
	var fwd: Vector3 = flight.s.fwd()
	for e: Array in order:
		var ang: float = fwd.angle_to((JetTargets.info(e[1])["pos"] as Vector3) - flight.s.pos)
		if ang <= cone and ang < best_ang:
			best_ang = ang
			best = e[1]
	if best == null and not order.is_empty():
		best = order[0][1]
	_selected = best
	return best


# ================================================================== firing

## One Irrlicht: guided to the locked target, else the dumb-fire straight along the nose. False if none left, too
## soon after the last, or not in the air.
func fire_missile() -> bool:
	var mc: Dictionary = wc.get("missile", {})
	if missiles <= 0 or _gap_t > 0.0 or flight.phase != JetFlight.Phase.AIR:
		return false
	missiles -= 1
	fired_missiles += 1
	_gap_t = float(mc.get("gap_s", 0.45))
	var rails: Array = mc.get("rails", [[0.0, 0.8, -1.0]])
	var r: Array = rails[_rail_m % rails.size()]
	_rail_m += 1
	var xf: Transform3D = flight.xf_now()
	var from: Vector3 = xf * Vector3(float(r[0]), float(r[1]), float(r[2]))
	var v0: Vector3 = flight.s.velocity() + (-xf.basis.z) * float(mc.get("launch_mps", 25.0))
	var tgt: Node = lock.target if lock.locked else null
	if tgt != null:
		guided_launches += 1
	var turn: float = deg_to_rad(float(JetAssist.f(flight, mc, "turn_deg_s", 40.0)))
	var id: int = proj.launch_missile(from, v0, tgt, turn, _pid())
	if flight.hub != null and is_instance_valid(flight.hub):
		flight.hub.send_launch(id, JetMissiles.MISSILE, from, v0, tgt, turn)
	if flight.pilot != null and is_instance_valid(flight.pilot) and flight.pilot.is_local and AudioDirector.has_sound("jet_missile_launch"):
		AudioDirector.play_3d("jet_missile_launch", from, float((wc.get("sound", {}) as Dictionary).get("launch_db", 2.0)), 0.05)
	return true


## A Hagel salvo: rocket.per_press rockets (or what is left), one each ripple_s.
func fire_salvo() -> bool:
	var rc: Dictionary = wc.get("rocket", {})
	if rockets <= 0 or _salvo_left > 0 or flight.phase != JetFlight.Phase.AIR:
		return false
	_salvo_left = mini(int(rc.get("per_press", 6)), rockets)
	_salvo_t = 0.0
	if flight.pilot != null and is_instance_valid(flight.pilot) and flight.pilot.is_local and AudioDirector.has_sound("jet_rocket_salvo"):
		AudioDirector.play_3d("jet_rocket_salvo", flight.s.pos, float((wc.get("sound", {}) as Dictionary).get("salvo_db", 1.0)), 0.05)
	return true


func _rocket_once() -> void:
	if rockets <= 0:
		return
	var rc: Dictionary = wc.get("rocket", {})
	rockets -= 1
	fired_rockets += 1
	var rails: Array = rc.get("rails", [[0.0, 0.8, -1.4]])
	var r: Array = rails[_rail_r % rails.size()]
	_rail_r += 1
	var xf: Transform3D = flight.xf_now()
	var from: Vector3 = xf * Vector3(float(r[0]), float(r[1]), float(r[2]))
	var spread: float = deg_to_rad(float(rc.get("spread_deg", 1.2)))
	var dir: Vector3 = -xf.basis.z
	if spread > 0.0:
		var ang: float = rng.randf() * TAU
		var off: float = spread * sqrt(rng.randf())
		dir = dir.rotated(xf.basis.y, off * cos(ang)).rotated(xf.basis.x, off * sin(ang)).normalized()
	var v0: Vector3 = flight.s.velocity() + dir * float(rc.get("speed_mps", 300.0))
	var id: int = proj.launch_rocket(from, v0, _pid())
	if flight.hub != null and is_instance_valid(flight.hub):
		flight.hub.send_launch(id, JetMissiles.ROCKET, from, v0, null, 0.0)


# ================================================================== the bombs (JetFlight.drop_bomb / JetBomb._burst)

func on_bomb_dropped() -> void:
	if sight != null:
		sight.on_drop()


func on_bomb_burst(at: Vector3, target_hits: Vector2i) -> void:
	if sight != null and is_instance_valid(sight):
		sight.on_burst(at, target_hits)


## Where a bomb dropped now lands (JetFlight.bomb_point: the sight's prediction this tick).
func bomb_point() -> Vector3:
	if sight == null:
		return Vector3.INF
	if not sight.is_current():
		sight.refresh()   # (the jet moved since the tick's point: placed, or asked after its step)
	return sight.impact


# ================================================================== the tones (the local pilot)

func _tones() -> void:
	if _tone == null and _solid == null:
		return
	var sc: Dictionary = wc.get("sound", {})
	var locking: bool = lock.target != null and not lock.locked
	if _tone != null:
		if locking:
			_tone.pitch_scale = lerpf(float(sc.get("tone_pitch_from", 0.85)), float(sc.get("tone_pitch_to", 1.5)), lock.progress)
			if not _tone.playing:
				_tone.play()
		elif _tone.playing:
			_tone.stop()
	if _solid != null:
		if lock.locked and not _solid.playing:
			_solid.play()
		elif not lock.locked and _solid.playing:
			_solid.stop()


# ================================================================== the HUD's readout

func readout() -> Dictionary:
	return {"mode": mode, "missiles": missiles, "rockets": rockets, "capacity": capacity(),
		"rockets_max": int((wc.get("rocket", {}) as Dictionary).get("count", 24)),
		"lock_target": lock.target if lock != null else null, "lock_progress": lock.progress if lock != null else 0.0,
		"locked": lock != null and lock.locked, "selected": selected()}
