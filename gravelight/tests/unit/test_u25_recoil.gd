extends GutTest
## UPDATE 25 (T-353): the per-weapon recoil profile of the gun's own kick (the camera's aim pattern is T-352's).
## The schema: eight feel keys per weapon (vm_back, vm_lift, vm_climb, vm_side, vm_roll, vm_spring, vm_damp,
## vm_recover); rows without a key take the class value then gunfeel.json recoil, so Classic is unchanged; a profiled
## row carries all eight at today's values; Heavy's recovery time sets the stiffness and the kick settles in about
## that time at 30, 60 and 144 fps; the side jitter stays inside its share; the wonder weapons keep their character.

const PROFILE_KEYS: Array[String] = ["vm_back", "vm_lift", "vm_climb", "vm_side", "vm_roll", "vm_spring", "vm_damp", "vm_recover"]
const PATTERN: Array[String] = ["thompson", "m1_garand", "kar98k", "m1911", "mg42", "trench_gun",
	"walther_p38", "webley", "luger_p08", "gewehr43", "m1_carbine", "mp40", "stg44", "bar", "ppsh41", "m1919",
	"sawed_off", "type100", "fg42", "mosin_nagant", "bren", "sten", "ptrs41", "springfield"]
const WONDER: Array[String] = ["ashlight", "totenglocke", "elmsfeuer", "lodestone", "undertow"]

var _p: Player


func before_each() -> void:
	_p = Player.new()
	add_child_autofree(_p)
	_p.set_physics_process(false)
	_p.bot_driven = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_each() -> void:
	GLFeel.reset()


func _hold(id: String) -> WeaponHolder:
	var h: WeaponHolder = _p.weapons
	h.set_process(false)
	h.slots.clear()
	h.give_weapon(StringName(id))
	h.current_index = h.slots.find(h.find_weapon(StringName(id)))
	h.call("_rebuild_gun")
	h.set("_swap_t", 0.0)
	h.ads_t = 0.0
	return h


func _zero(h: WeaponHolder) -> void:
	for n: String in ["_vk_p", "_vk_pv", "_vk_r", "_vk_rv", "_jl_p", "_jl_pv", "_jl_r", "_jl_rv"]:
		h.set(n, Vector3.ZERO)
	for n2: String in ["_vk_p_acc", "_vk_r_acc", "_jl_p_acc", "_jl_r_acc"]:
		h.set(n2, 0.0)


## The kick's back travel after one shot at `fps`: [peak m, settle s (inside 5 % of the peak for good)].
func _kick(h: WeaponHolder, fps: float) -> Array:
	_zero(h)
	h._vm_kick(1.0)
	var dt: float = 1.0 / fps
	var vals: PackedFloat32Array = []
	for i: int in int(1.5 * fps):
		h.call("_animate", dt, false)
		vals.append((h.get("_vk_p_show") as Vector3).z)
	var peak: float = 0.0
	for v: float in vals:
		peak = maxf(peak, absf(v))
	var settle: float = 0.0
	for j: int in vals.size():
		if absf(vals[j]) > peak * 0.05:
			settle = float(j + 1) * dt
	return [peak, settle]


func test_the_pattern_rows_carry_the_whole_profile_at_todays_values() -> void:
	var t: Dictionary = GLData.table("weapons")
	for id: String in PATTERN:
		var f: Dictionary = t["weapons"][id]["feel"]
		for k: String in PROFILE_KEYS:
			assert_true(f.has(k), "%s feel has %s" % [id, k])
		assert_almost_eq(float(f["vm_recover"]), 0.0, 0.00001, "%s: Classic has no recovery time (the stiffness is vm_spring)" % id)
		assert_almost_eq(float(f["vm_side"]), GLFeel.f("gunfeel.recoil.side"), 0.00001, "%s: Classic side jitter is the old 0.15" % id)


func test_a_profile_reads_class_then_row_and_classic_is_unchanged() -> void:
	var h: WeaponHolder = _hold("mp40")   # a row with no vm_* keys: its class's
	var cls: Dictionary = GLData.table("weapons")["feel"]["classes"]["smg"]
	var prof: Dictionary = h.recoil_profile()
	assert_almost_eq(float(prof["back"]), float(cls["vm_back"]), 0.00001)
	assert_almost_eq(float(prof["spring"]), float(cls["vm_spring"]), 0.00001, "no recovery time: the stiffness is the class's vm_spring")
	assert_almost_eq(float(prof["side"]), 0.15, 0.00001, "side jitter default from gunfeel.json recoil")


func test_heavy_recovery_time_sets_the_settle_at_every_rate() -> void:
	GLFeel.apply_preset("heavy")
	for id: String in PATTERN:
		var h: WeaponHolder = _hold(id)
		var rec: float = float(h.recoil_profile()["recover"])
		assert_gt(rec, 0.0, "%s has a Heavy recovery time" % id)
		var r60: Array = _kick(h, 60.0)
		assert_almost_eq(float(r60[1]), rec, maxf(0.06, rec * 0.35), "%s settles in about its recovery time (%.3f s vs %.3f s)" % [id, float(r60[1]), rec])
		var share: float = float(r60[0]) / float(h.recoil_profile()["back"])
		assert_true(share > 0.2 and share < 1.2, "%s kicks back a share of vm_back (%.2f)" % [id, share])
		GLFeel.reset()
		var classic: Array = _kick(_hold(id), 60.0)
		GLFeel.apply_preset("heavy")
		h = _hold(id)
		assert_gt(float(r60[0]), float(classic[0]) * 0.99, "%s: Heavy's kick is at least as punchy as Classic's (%.1f vs %.1f mm)" % [id, float(r60[0]) * 1000.0, float(classic[0]) * 1000.0])
		assert_lt(float(r60[1]), float(classic[1]) + 0.05, "%s: and it is home no later" % id)
		for fps: float in [30.0, 144.0]:
			var r: Array = _kick(h, fps)
			assert_almost_eq(float(r[0]) / float(r60[0]), 1.0, 0.06, "%s kick at %d fps peaks as at 60" % [id, int(fps)])
			assert_almost_eq(float(r[1]), float(r60[1]), 1.0 / 30.0 + 0.02, "%s kick at %d fps settles as at 60" % [id, int(fps)])
		assert_lt(h.kick_w(), GLFeel.f("gunfeel.recoil.w_max") + 0.001, "%s: the stiffness stays on the accurate side of the 60 Hz grid" % id)


func test_side_jitter_stays_inside_its_share() -> void:
	GLFeel.apply_preset("heavy")
	var h: WeaponHolder = _hold("mg42")
	var prof: Dictionary = h.recoil_profile()
	var worst: float = 0.0
	for i: int in 60:
		_zero(h)
		h._vm_kick(1.0)
		worst = maxf(worst, absf((h.get("_vk_pv") as Vector3).x) / maxf(0.0001, (h.get("_vk_pv") as Vector3).z))
	assert_lt(worst, float(prof["side"]) + 0.0001, "the sideways impulse is at most vm_side of the kick back")
	assert_gt(worst, float(prof["side"]) * 0.3, "and it does move sideways")


func test_heavy_keeps_the_wonder_weapons_character() -> void:
	var t: Dictionary = GLData.table("weapons")
	var before: Dictionary = {}
	for id: String in WONDER:
		before[id] = (t["weapons"][id].get("feel", {}) as Dictionary).duplicate(true)
	GLFeel.apply_preset("heavy")
	for id2: String in WONDER:
		var now: Dictionary = t["weapons"][id2].get("feel", {})
		for k: String in ["vm_back", "vm_climb", "vm_spring", "vm_damp"]:
			if (before[id2] as Dictionary).has(k):
				assert_almost_eq(float(now.get(k, 0.0)), float(before[id2][k]), 0.00001, "%s keeps %s in Heavy" % [id2, k])


func test_the_wonder_weapons_kick_strengths_still_scale() -> void:
	# the Totenglocke, Lodestone and Undertow call _vm_kick(strength) themselves: its meaning is unchanged
	var h: WeaponHolder = _hold("totenglocke")
	_zero(h)
	h._vm_kick(1.0)
	var one: float = (h.get("_vk_pv") as Vector3).z
	_zero(h)
	h._vm_kick(4.5)
	assert_almost_eq((h.get("_vk_pv") as Vector3).z / one, 4.5, 0.001, "a 4.5 toll is 4.5 shots' kick")
