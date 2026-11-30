class_name JetDamage
extends RefCounted
## T-333 (UPDATE 23 §3): the Ho 229's airframe damage by parts. The airframe's points (jet.json health.max, 100) are
## split into parts (jet.json damage.parts): the left and right engines, the left and right outer wings, the controls,
## the fuel tank and the gear. JetFlight.health is the sum left (the one number other code reads; at 0 the old end
## comes: bail if high, crash if low). Every hit goes through hit() with the part it takes; what each part's state
## does to the flight is written onto the flight model's own damage inputs (apply()):
##   engine_l / engine_r   fine, then smoke (under damage.engine_smoke of its points), then fire (under engine_fire),
##                         then out (0 points: State.eng_ok[i] = false: it winds down, the nose yaws toward it).
##                         A fire burns its own engine down (fire_dps) and scorches the wing beside it (fire_wing_dps)
##                         while fuel reaches it; the engines shut down (jet_engine) put it out after fire_out_s
##                         (the fuel cut off), the engine left as it was (smoke). A burnt-out engine is out.
##   wing_l / wing_r       State.wing_loss_l / _r = the share of its points gone x wing_loss_max: lift lost and a roll
##                         toward that wing (the §5 model tears panels off by the same number).
##   controls              State.control_loss = the share gone x control_loss_max: sluggish.
##   fuel                  State.fuel_leak = the share gone x leak_max units/s, from the first hit (a holed tank).
##   gear                  at 0 the gear is torn off (State.gear_broken), as FlightModel does when it is left down
##                         too fast.
## Which part a hit takes (part_for): a demon's claw from behind favours the engine on that side (claw_engine), else
## that side's wing; from ahead the wing or the controls; a bolt takes where it struck (outboard of wing_span_m: that
## wing; aft in the centre section: that side's engine; forward: the controls or the tank). The model's own damage
## (State.damage_pending) is put where it came from (part_for_model): over-G on the wings, overspeed on the
## controls, the gear down in too much wind on the gear, a hard landing on the gear. Damage past a part's last point
## spills onto the parts still standing (in proportion to what they have), so health always reaches 0.
## Pure (no scene): test_u23_jet_damage drives it. Numbers: data/gravelight/jet.json "damage".

const PARTS: Array[String] = ["engine_l", "engine_r", "wing_l", "wing_r", "controls", "fuel", "gear"]
const DEFAULT_PARTS: Dictionary = {"engine_l": 18.0, "engine_r": 18.0, "wing_l": 18.0, "wing_r": 18.0, "controls": 10.0, "fuel": 10.0, "gear": 8.0}

var cfg: Dictionary = {}
var max_pts: Dictionary = {}       # part -> its full points
var pts: Dictionary = {}           # part -> points left
var burning: Array = [false, false]   # [left, right] engine on fire
var _fire_out_t: Array = [0.0, 0.0]
var dirty: bool = true             # the State needs apply()


func _init(table: Dictionary = {}) -> void:
	configure(table)


## Loads the numbers (the jet table's "damage" and "health"; empty = GLData's jet table) and repairs everything.
func configure(table: Dictionary = {}) -> void:
	var t: Dictionary = table if not table.is_empty() else (GLData.table("jet") if GLData != null else {})
	cfg = t.get("damage", {})
	var parts: Dictionary = cfg.get("parts", DEFAULT_PARTS)
	var hp_max: float = float((t.get("health", {}) as Dictionary).get("max", 100.0))
	var sum: float = 0.0
	for p: String in PARTS:
		sum += float(parts.get(p, DEFAULT_PARTS[p]))
	max_pts.clear()
	for p: String in PARTS:
		max_pts[p] = float(parts.get(p, DEFAULT_PARTS[p])) * hp_max / maxf(1.0, sum)   # (scaled so they add up to health.max)
	repair()


func f(key: String, fallback: float) -> float:
	return float(cfg.get(key, fallback))


## Everything as new (the ground crew's turnaround; a fresh flight).
func repair() -> void:
	for p: String in PARTS:
		pts[p] = float(max_pts.get(p, 0.0))
	burning = [false, false]
	_fire_out_t = [0.0, 0.0]
	dirty = true


func total() -> float:
	var s: float = 0.0
	for p: String in PARTS:
		s += float(pts[p])
	return s


func max_total() -> float:
	var s: float = 0.0
	for p: String in PARTS:
		s += float(max_pts[p])
	return s


## The share of `part`'s points left, 0..1.
func frac(part: String) -> float:
	return clampf(float(pts.get(part, 0.0)) / maxf(0.001, float(max_pts.get(part, 1.0))), 0.0, 1.0)


## Sets `part` to `share` (0..1) of its points (captures, tests).
func set_frac(part: String, share: float) -> void:
	pts[part] = float(max_pts[part]) * clampf(share, 0.0, 1.0)
	var i: int = engine_index(part)
	if i >= 0:
		if pts[part] <= 0.0:
			burning[i] = false
		elif share > f("engine_fire", 0.3):
			burning[i] = false
	dirty = true


static func engine_index(part: String) -> int:
	return 0 if part == "engine_l" else (1 if part == "engine_r" else -1)


## `amount` points off `part` ("" or "all": spread over every part standing, by what each has). What a part cannot
## take spills onto the others. Returns the points actually taken.
func hit(amount: float, part: String = "") -> float:
	if amount <= 0.0:
		return 0.0
	var before: float = total()
	var left: float = amount
	if part != "" and part != "all" and pts.has(part):
		var take: float = minf(left, float(pts[part]))
		_take(part, take)
		left -= take
	if left > 0.0001:
		_spread(left)
	dirty = true
	return before - total()


## `amount` over the parts standing, in proportion to their points left.
func _spread(amount: float) -> void:
	var left: float = amount
	for _pass: int in 3:
		var standing: float = total()
		if standing <= 0.0001 or left <= 0.0001:
			return
		var used: float = 0.0
		for p: String in PARTS:
			var share: float = left * float(pts[p]) / standing
			var take: float = minf(share, float(pts[p]))
			_take(p, take)
			used += take
		left -= used


func _take(part: String, amount: float) -> void:
	pts[part] = maxf(0.0, float(pts[part]) - amount)
	var i: int = engine_index(part)
	if i >= 0:
		if pts[part] <= 0.0:
			burning[i] = false   # (burnt out / shot out: out, the fire with it)
		elif frac(part) <= f("engine_fire", 0.3):
			burning[i] = true    # (a hit into a damaged engine sets it alight, again too after it was put out)
			_fire_out_t[i] = 0.0


## The part a demon's hit takes. `local`: where it came from / struck, in the jet's own frame (-z the nose, +x the
## right wing); `kind`: &"claw" (the demon itself) or &"bolt" (where a bolt struck); `roll` 0..1 (random; the tests
## pass their own).
func part_for(local: Vector3, kind: StringName, roll: float) -> String:
	var side: String = "l" if local.x < 0.0 else "r"
	var span: float = f("wing_span_m", 3.2)
	if kind == &"claw":
		if local.z > f("behind_m", 1.0):
			return ("engine_" + side) if roll < f("claw_engine", 0.65) else ("wing_" + side)
		return ("wing_" + side) if roll < f("claw_front_wing", 0.6) else "controls"
	# a bolt: where it struck
	if absf(local.x) > span:
		return "wing_" + side
	if local.z > f("engine_z_m", 0.2):
		return "engine_" + side
	return "controls" if roll < 0.5 else "fuel"


## The part the flight model's own damage came from (State.damage_pending), judged from the state this tick.
func part_for_model(s: JetRules.State, c: FlightModel.Cfg) -> String:
	if s.on_ground:
		return "gear"                     # a hard landing, a bump
	if c != null and absf(s.g_load) > c.g_overstress:
		return "wings"
	if c != null and s.speed > c.vne:
		return "controls"
	if c != null and s.gear_pos > 0.05 and s.speed > c.gear_limit:
		return "gear"
	return ""


## Points off as the model asked (`part` "wings" splits over both wings).
func hit_model(amount: float, part: String) -> float:
	if part == "wings":
		return hit(amount * 0.5, "wing_l") + hit(amount * 0.5, "wing_r")
	return hit(amount, part)


## The engines' state for the model and the HUD: 0 fine, 1 smoke, 2 fire, 3 out.
func engine_level(i: int) -> int:
	var part: String = "engine_l" if i == 0 else "engine_r"
	if float(pts[part]) <= 0.0:
		return 3
	if bool(burning[i]):
		return 2
	if frac(part) <= f("engine_smoke", 0.65):
		return 1
	return 0


## A fire's tick: a burning engine eats itself and scorches its wing while fuel reaches it (`fuel_on`: the engines are
## running); with them shut down it goes out after fire_out_s. Returns the points it took this tick (for health).
func tick(dt: float, fuel_on: bool) -> float:
	var before: float = total()
	for i: int in 2:
		if not bool(burning[i]):
			continue
		var eng: String = "engine_l" if i == 0 else "engine_r"
		if fuel_on:
			_fire_out_t[i] = 0.0
			_take(eng, f("fire_dps", 1.5) * dt)
			var wing: String = "wing_l" if i == 0 else "wing_r"
			pts[wing] = maxf(0.0, float(pts[wing]) - f("fire_wing_dps", 0.25) * dt)
		else:
			_fire_out_t[i] = float(_fire_out_t[i]) + dt
			if float(_fire_out_t[i]) >= f("fire_out_s", 4.0):
				burning[i] = false
		dirty = true
	return before - total()


## Writes the parts onto the flight model's damage inputs.
func apply(s: JetRules.State) -> void:
	s.eng_ok = [float(pts["engine_l"]) > 0.0, float(pts["engine_r"]) > 0.0]
	s.wing_loss_l = (1.0 - frac("wing_l")) * f("wing_loss_max", 1.0)
	s.wing_loss_r = (1.0 - frac("wing_r")) * f("wing_loss_max", 1.0)
	s.control_loss = (1.0 - frac("controls")) * f("control_loss_max", 1.0)
	s.fuel_leak = (1.0 - frac("fuel")) * f("leak_max", 0.8)
	if float(pts["gear"]) <= 0.0 and not s.gear_broken and not s.on_ground:
		s.gear_broken = true             # (as FlightModel tears it off: gone, the bays empty)
		s.gear_pos = 0.0
		s.gear_down = false
	dirty = false


## What the model draws (Ho229Model.set_pose "dmg").
func model_state() -> Dictionary:
	return {"engine_l": engine_level(0), "engine_r": engine_level(1), "wing_l": 1.0 - frac("wing_l"), "wing_r": 1.0 - frac("wing_r"),
		"fuel_leak": frac("fuel") < 0.999}


## Every part's share left and state, for the HUD's damage plan.
func readout() -> Dictionary:
	var d: Dictionary = {}
	for p: String in PARTS:
		d[p] = frac(p)
	d["engine_l_level"] = engine_level(0)
	d["engine_r_level"] = engine_level(1)
	return d


## Brings the total to `v` (old code and the smokes set JetFlight.health directly): at or over the full points it is a
## repair; above the total now the missing points come back in proportion; below it the difference is spread.
func set_total(v: float) -> void:
	var cur: float = total()
	if v >= max_total() - 0.0001:
		repair()
		return
	if v > cur:
		var missing: float = max_total() - cur
		var give: float = v - cur
		for p: String in PARTS:
			var m: float = float(max_pts[p]) - float(pts[p])
			pts[p] = float(pts[p]) + give * m / maxf(0.0001, missing)
			var i: int = engine_index(p)
			if i >= 0 and frac(p) > f("engine_fire", 0.3):
				burning[i] = false
		dirty = true
	elif v < cur:
		hit(cur - v, "")
