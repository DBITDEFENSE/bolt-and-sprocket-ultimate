class_name TotenvogelJetMod
extends Node
## UPDATE 27 section 9 (T-369): the airship's flight module (JetMods; bosses/totenvogel.json "jet_mod"). One per
## flight, a child of it, on the pilot's own machine. It carries what the airship does TO the jet:
##   jet_start  the air kill's jet upgrade (rewards.jet_upgrade: missile_bonus more Irrlicht per load) when the match
##              has earned it
##   jet_step   the flak bursts and the debris that hit this jet (TotenvogelAttacks decides where they burst on the
##              host and mirrors them; the damage is applied here, on the machine that flies the jet)
## It never flies the jet; the only input it touches is the lever while the vent's dust chokes the engines.

var flight: JetFlight = null
var upgraded: bool = false
var damage_taken: float = 0.0          # tests and smokes
var hits_taken: int = 0
var dust_t: float = 0.0                # the vent's curtain: seconds of spool-down left
var dust_hits: int = 0                 # times the jet flew into a curtain (tests)
var fuel_mult: float = 1.0             # the fight's drop tanks: the burn x this (encounter.fuel_burn_mult)
var _fuel_was: float = -1.0
var _spool_throttle: float = 0.25
var _dim: float = 1.0
var _veil: ColorRect = null


func _init() -> void:
	name = "TotenvogelJetMod"


func jet_start(f: Node) -> void:
	flight = f as JetFlight
	fuel_mult = clampf(float(TotenvogelRules.sec("encounter").get("fuel_burn_mult", 1.0)), 0.0, 1.0)
	_fuel_was = -1.0
	var up: Dictionary = TotenvogelRules.sec("rewards").get("jet_upgrade", {})
	if bool(GameState.flags.get(StringName(str(up.get("flag", "totenvogel_upgrade"))), false)):
		var w: Object = JetMods.find(flight, &"JetWeapons")
		if w != null:
			upgrade(w)


## The upgrade on this flight's weapons (once per flight).
func upgrade(w: Object) -> void:
	if upgraded or w == null:
		return
	upgraded = true
	var up: Dictionary = TotenvogelRules.sec("rewards").get("jet_upgrade", {})
	if int(w.get(&"missile_bonus")) <= 0:
		w.call(&"add_missiles", int(up.get("missile_bonus", 2)))


func jet_input(_f: Node, inp: Dictionary, _delta: float) -> void:
	if dust_t > 0.0 and flight != null:
		inp["throttle_set"] = minf(float(inp.get("throttle_set", flight.s.throttle)), _spool_throttle)


func jet_step(_f: Node, _inp: Dictionary, delta: float) -> void:
	# the drop tanks the crew hang on for the airship: of what burnt this tick, (1 - fuel_mult) comes back (a leak too)
	if flight != null and fuel_mult < 1.0:
		if _fuel_was >= 0.0 and flight.s.fuel < _fuel_was and _ship_up():
			flight.s.fuel = minf(100.0, flight.s.fuel + (_fuel_was - flight.s.fuel) * (1.0 - fuel_mult))
		_fuel_was = flight.s.fuel
	if dust_t > 0.0:
		dust_t = maxf(0.0, dust_t - delta)
		# the engines choke on the dust: the lever held down while it lasts (the jet never takes damage from it)
		flight.s.throttle = minf(flight.s.throttle, _spool_throttle)
	if _veil != null:
		_veil.color.a = (1.0 - _dim) if dust_t > 0.0 else move_toward(_veil.color.a, 0.0, delta * 0.8)
		_veil.visible = _veil.color.a > 0.005


## Is the airship up (this flight's mod is on every flight; the drop tanks only for the fight)?
func _ship_up() -> bool:
	if flight == null or not flight.is_inside_tree():
		return false
	var e: TotenvogelEncounter = TotenvogelEncounter.find(flight.get_tree())
	return e != null and e.ship != null and is_instance_valid(e.ship)


## The vent's curtain (TotenvogelAttacks, every frame the jet is in it): the view dims, the engines spool down.
func in_dust(vc: Dictionary) -> void:
	if dust_t <= 0.0:
		dust_hits += 1
	dust_t = float(vc.get("spool_s", 2.0))
	_spool_throttle = float(vc.get("spool_throttle", 0.25))
	_dim = float(vc.get("dim", 0.55))
	if _veil == null and flight != null and flight.hud != null and is_instance_valid(flight.hud):
		_veil = ColorRect.new()
		_veil.name = "TotenvogelDust"
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.color = Color(0.42, 0.40, 0.36, 0.0)
		flight.hud.add_child(_veil)


## A hazard (a flak burst, a falling piece) at `at` with `radius`: the jet takes `damage` points (the level's
## numbers are the caller's) when it is inside. True when it was hit.
func hazard(at: Vector3, radius: float, damage: float) -> bool:
	if flight == null or not is_instance_valid(flight) or flight.phase != JetFlight.Phase.AIR:
		return false
	if flight.s.pos.distance_to(at) > radius:
		return false
	hits_taken += 1
	damage_taken += damage
	flight.hurt(damage, "all")
	return true


func jet_end(_f: Node, _landed: bool) -> void:
	if _veil != null and is_instance_valid(_veil):
		_veil.queue_free()
	_veil = null
