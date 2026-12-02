class_name JetAssistMod
extends Node
## UPDATE 27 (T-363): the assist levels' flight module (JetMods; jet_assist.json `jet_mod`). Every level: the cockpit
## key jet_assist_cycle (K) switches the level of the flight in the air with a HUD note; the camera's calm and the
## look-at-target key (jet_look_target, H held: the view turns to T-365's selected target, else the nearest hostile;
## the aim does not move); on Easy and Assisted the HUD's two reticles (JetAssistHud: the aim marker, a winged ring =
## where the jet is going; the gun marker, an open gold cross = where the rounds meet). On Easy (flight.easy):
##   the take-off  the engines start by themselves (Easy's Cfg: idle in 1.2 s, full 1.3 s later; the starter's sound
##                 as they catch); throttle up held, or the engines idling takeoff_wait_s with no throttle key, opens
##                 the throttle: it runs, rotates (JetAssist.easy_aim asks the nose up) and climbs away; throttle
##                 down held keeps it on its brakes
##   the band      in the air the throttle keys move a set speed inside band_min..band_max and the lever is worked to
##                 hold it (JetAssist.throttle_for); far over it with the lever closed the airbrake opens
##   gear, flaps   the take-off flap up past flaps_up_agl, the gear up once it climbs away (JetFlight's auto_gear);
##                 lined up on either end of the strip (JetAssist.approach_of) the gear and the landing flap come
##                 down and the set speed is the approach's; over the strip the set speed is flare_k x the stall and under flare_agl_m the lever closes
##   the auto-land (T-364) sets inp["autoland"] in its own jet_input: from the next tick all of the above stands down
## Frame-rate independent: the band moves at a rate x delta; the levers are set, not eased.

var flight: JetFlight = null
var hud: JetAssistHud = null
var look_node: Node3D = null      # what the view is turned to this tick (null: the aim)
var pulled: Object = null          # the hostile the aim was pulled toward this tick (tests)


func jet_start(f: JetFlight) -> void:
	flight = f
	JetAssist.camera_apply(f)
	if f.hud != null:
		hud = JetAssistHud.new()
		hud.flight = f
		hud.mod = self
		add_child(hud)


func jet_input(f: JetFlight, inp: Dictionary, delta: float) -> void:
	flight = f
	if _pressed(f, inp, "assist_cycle", &"jet_assist_cycle"):
		var lv: StringName = JetAssist.cycle(f)
		note("ASSIST: %s" % JetAssist.LABELS.get(lv, String(lv).to_upper()))
	var e: JetAssist.Easy = f.easy
	if e == null:
		return
	var ec: Dictionary = e.cfg
	var s: JetRules.State = f.s
	var thr_axis: float = clampf(float(inp.get("throttle", 0.0)), -1.0, 1.0)
	# the engines catching: the starter's sound
	if not e.started and s.spool(0) >= f.fm.idle_n * 0.98 and s.spool(1) >= f.fm.idle_n * 0.98:
		e.started = true
		if f.hud != null and f.pilot != null and is_instance_valid(f.pilot) and f.pilot.is_local:
			AudioDirector.play_2d(str(ec.get("start_sound", "jet_gear_thunk")), float(ec.get("start_db", -8.0)))
	match f.phase:
		JetFlight.Phase.ROLL:
			var idling: bool = e.started and s.speed < 1.0
			e.idle_t = e.idle_t + delta if idling and absf(thr_axis) < 0.5 else 0.0
			if thr_axis > 0.5 or e.idle_t >= float(ec.get("takeoff_wait_s", 2.0)):
				e.rolling = true
			if thr_axis < -0.5:
				e.rolling = false
			inp["throttle_set"] = 1.0 if e.rolling else 0.0
		JetFlight.Phase.ROLLOUT:
			inp["throttle_set"] = 1.0 if thr_axis > 0.5 else 0.0   # (throttle up held: a go-around; else the brakes)
		JetFlight.Phase.AIR:
			if e.autoland:
				return
			e.set_speed = JetAssist.band_step(e.set_speed, thr_axis, ec, delta)
			var ap: Dictionary = JetAssist.approach_of(s.pos, s.vel, f.agl, f.aim_dir, f.strip, ec, e.approach)
			# A pilot who is shooting is not landing (chasing a low rocket or a demon over the field put the gear and
			# flaps out at 460 km/h): any trigger holds the approach off for approach_combat_hold_s, except in the
			# flare over the strip, where the landing is already his.
			if bool(inp.get("fire", false)) or bool(inp.get("bomb", false)) or bool(inp.get("missile", false)):
				e.combat_t = float(ec.get("approach_combat_hold_s", 6.0))
			else:
				e.combat_t = maxf(0.0, e.combat_t - delta)
			var fighting: bool = e.combat_t > 0.0 and not (e.approach and bool(ap["over_strip"]))
			e.approach = bool(ap["on"]) and not e.takeoff and not fighting
			e.over_strip = bool(ap["over_strip"]) and e.approach
			e.glide_floor = float(ap["glide_floor"])
			var target: float = e.set_speed
			if e.approach:
				# the approach's speed, eased down to the flare's over the last slow_dist_m before the threshold
				var k_in: float = clampf(float(ap["along"]) / maxf(1.0, float(ec.get("slow_dist_m", 200.0))), 0.0, 1.0)
				target = FlightModel.stall_speed(1.0, f.fm) * lerpf(float(ec.get("flare_k", 1.1)), float(ec.get("approach_k", 1.3)), k_in)
			var lever: float = JetAssist.throttle_for(s, target, ec)
			if e.over_strip and f.agl < float(ec.get("flare_agl_m", 8.0)):
				lever = 0.0   # (the flare: the lever closed, it settles on)
			inp["throttle_set"] = lever
			var ab: bool = lever <= 0.01 and s.speed > target + float(ec.get("airbrake_over_approach" if e.approach else "airbrake_over", 15.0))
			if ab:
				s.airbrake = true
			elif e.airbrake_auto:
				s.airbrake = false
			e.airbrake_auto = ab
			# the gear and the flaps
			if e.approach:
				f.set_gear(true)
				f.set_flaps(2 if s.speed < f.fm.flap_limit * 0.92 else 1)
			else:
				# (the gear up once it climbs away, or at once off the approach: with the gear down the floor is off)
				if s.gear_down and f.agl > float((GLData.table("jet").get("gear", {}) as Dictionary).get("auto_retract_alt", 12.0)) and (s.vel.y > 0.5 or not e.takeoff):
					f.set_gear(false)
				if s.flap_detent > 0 and (f.agl > float(ec.get("flaps_up_agl", 25.0)) or s.speed > f.fm.flap_limit * 0.9):
					f.set_flaps(0)


func jet_step(f: JetFlight, inp: Dictionary, _delta: float) -> void:
	if f.easy != null:
		f.easy.autoland = bool(inp.get("autoland", false))   # (T-364's flag: the assist stands down from the next tick)
	# the look-at-target key: the view only
	look_node = null
	var held: bool = bool(inp.get("look_target", false))
	if not held and not (f.input_override is Dictionary) and f.pilot != null and is_instance_valid(f.pilot) and f.pilot.is_local \
			and not GameState.input_blocked and InputMap.has_action(&"jet_look_target"):
		held = Input.is_action_pressed(&"jet_look_target")
	if held and f.phase == JetFlight.Phase.AIR:
		look_node = JetAssist.look_target(f)
	if f.cam != null and is_instance_valid(f.cam):
		f.cam.look_target = look_node.global_position if look_node != null and is_instance_valid(look_node) else Vector3.INF


func jet_end(_f: JetFlight, _landed: bool) -> void:
	pass


## A short line on the HUD (the level, the turn home).
func note(text: String) -> void:
	if hud != null and is_instance_valid(hud):
		hud.show_note(text)


func _pressed(f: JetFlight, inp: Dictionary, key: String, action: StringName) -> bool:
	if bool(inp.get(key, false)):
		return true      # (an override sets the key for the one tick of the press)
	if f.input_override is Dictionary or f.pilot == null or not is_instance_valid(f.pilot) or not f.pilot.is_local:
		return false
	if GameState.input_blocked or not InputMap.has_action(action):
		return false
	return Input.is_action_just_pressed(action)
