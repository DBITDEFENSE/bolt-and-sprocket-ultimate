extends GutTest
## T-337 (UPDATE 23 section 7, "it's way too dark at night"): the night table in data/gravelight/day_cycle.json
## (`night` per map) stays inside sane ranges on every map with a day; the night is lifted, never darkened; the
## night-visibility setting (Off / Low / High, default Low) saves, loads, reaches the post and does nothing by day;
## the dusk and dawn blend of every value the day drives is continuous and monotone.

const DAY_MAPS: PackedStringArray = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", "map04a_thalbach"]
const AIR_PROPS: PackedStringArray = ["ambient_light_energy", "tonemap_exposure"]

var _saved_vals: Dictionary = {}
var _saved_path: String = ""


func before_each() -> void:
	DayCycle.reset_cache()
	LookGrade.reset_cache()
	_saved_vals = GLSettings.values.duplicate(true)
	_saved_path = GLSettings.path


func after_each() -> void:
	GLSettings.values = _saved_vals
	GLSettings.path = _saved_path
	DayCycle.reset_cache()


# ------------------------------------------------------------------ the table

func test_every_day_map_has_a_night_table_inside_sane_ranges() -> void:
	for id: String in DAY_MAPS:
		var n: Dictionary = DayCycle.config_for(id).get("night", {})
		assert_false(n.is_empty(), id + " has a night table")
		var me: float = float(n.get("moon_energy", 1.0))
		assert_between(me, 1.0, 4.0, id + ": the moon is kept or made stronger, never weaker or a sun")
		if n.has("moon_elevation"):
			assert_between(float(n["moon_elevation"]), 10.0, 60.0, id + ": a moon low enough to give walls a side, never on the horizon")
		assert_between(float(n.get("moon_turn", 0.0)), -90.0, 90.0, id + ": the bearing turned, not reversed")
		assert_between(float(n.get("moon_tint_amount", 0.0)), 0.0, 0.6, id + ": the moon a little cooler, not repainted")
		assert_between(float(n.get("moon_fog", 1.0)), 0.5, 3.0, id + ": the moon's in-scatter")
		assert_between(float(n.get("ambient_scale", 1.0)), 1.0, 4.0, id + ": the ambient is lifted, never darkened")
		assert_between(float(n.get("ambient_floor", 0.0)), 0.0, 2.0, id + ": the ambient floor out of doors")
		for tier: String in ["indoor", "below"]:
			assert_between(DayCycle.tiered(n, "ambient_floor", 0.0, 1.0 if tier == "indoor" else 0.0, 1.0 if tier == "below" else 0.0), 0.0, 8.0, id + ": the %s floor" % tier)
			assert_between(DayCycle.tiered(n, "exposure_scale", 1.0, 1.0 if tier == "indoor" else 0.0, 1.0 if tier == "below" else 0.0), 1.0, 2.6, id + ": %s exposure (no moon in there: the lamps and the fill carry it)" % tier)
		assert_between(float(n.get("exposure_scale", 1.0)), 1.0, 1.8, id + ": exposure lifted at most 80 %")
		assert_between(float(n.get("zombie_rim", 0.0)), 0.0, 3.0, id + ": a little rim, not a glow")
		assert_lt(float(n.get("below_y", -0.5)), 0.0, id + ": the below-ground tier starts below the ground")
		assert_between(float(n.get("fog_scale", 1.0)), 1.0, 3.0, id + ": the fog's in-scatter")
		var fa: Color = DayCycle.col(n.get("fog_add", [0, 0, 0]), Color.BLACK)
		assert_lt(maxf(fa.r, maxf(fa.g, fa.b)), 0.08, id + ": the fog never turns grey (ART_BIBLE section 4)")
		var tint: Color = DayCycle.col(n.get("moon_tint", "#8099f2"), Color.WHITE)
		assert_gt(tint.b, tint.r, id + ": the moon tint is cool (blue over red)")


func test_the_night_is_only_ever_lifted() -> void:
	for id: String in DAY_MAPS:
		var n: Dictionary = DayCycle.config_for(id).get("night", {})
		for e: float in [0.05, 0.2, 0.6, 1.5]:
			assert_true(float(DayCycle.night_air("ambient_light_energy", e, n)) >= e - 0.0001, "%s ambient %.2f" % [id, e])
			assert_true(float(DayCycle.night_air("ambient_light_energy", e, n, 1.0)) >= e - 0.0001, "%s indoor ambient %.2f" % [id, e])
		assert_true(float(DayCycle.night_air("tonemap_exposure", 1.2, n)) >= 1.2 - 0.0001, id)
		var fog: Color = Color(0.06, 0.08, 0.12)
		var nf: Color = DayCycle.night_air("fog_light_color", fog, n)
		assert_true(nf.r >= fog.r and nf.g >= fog.g and nf.b >= fog.b, id + ": the fog's in-scatter lifted")
		var k: Array = DayCycle.night_key(0.5, Color(0.55, 0.6, 0.9), 0.4, n)
		assert_true(float(k[0]) >= 0.5, id + ": the moon at night")


func test_the_tiers_and_the_rim() -> void:
	var n: Dictionary = {"ambient_floor": 0.3, "ambient_floor_indoor": 1.0, "ambient_floor_below": 2.0}
	assert_almost_eq(DayCycle.tiered(n, "ambient_floor", 0.0, 0.0, 0.0), 0.3, 0.0001, "out of doors")
	assert_almost_eq(DayCycle.tiered(n, "ambient_floor", 0.0, 1.0, 0.0), 1.0, 0.0001, "under a roof")
	assert_almost_eq(DayCycle.tiered(n, "ambient_floor", 0.0, 1.0, 1.0), 2.0, 0.0001, "below ground")
	assert_almost_eq(DayCycle.tiered(n, "ambient_floor", 0.0, 0.5, 0.0), 0.65, 0.0001, "the roof share blends")
	assert_almost_eq(DayCycle.tiered({"exposure_scale": 1.2}, "exposure_scale", 1.0, 1.0, 1.0), 1.2, 0.0001, "a missing tier takes the one above")
	assert_almost_eq(DayCycle.night_rim({"zombie_rim": 2.0}, 0.0), 2.0, 0.0001, "the rim at night")
	assert_almost_eq(DayCycle.night_rim({"zombie_rim": 2.0}, 1.0), 0.0, 0.0001, "none by day")
	assert_almost_eq(DayCycle.night_rim({}, 0.0), 0.0, 0.0001)


func test_the_moon_can_be_lowered_and_turned() -> void:
	var authored: Basis = Basis.looking_at(-Vector3(0.0, sin(deg_to_rad(42.0)), cos(deg_to_rad(42.0))), Vector3.UP)
	assert_true(DayCycle.night_moon_basis(authored, {}).is_equal_approx(authored), "no key: the authored moon")
	var low: Basis = DayCycle.night_moon_basis(authored, {"moon_elevation": 20.0})
	assert_almost_eq(rad_to_deg(asin(low.z.y)), 20.0, 0.01, "lowered to 20 degrees")
	assert_almost_eq(atan2(low.z.x, low.z.z), 0.0, 0.001, "on the same bearing")
	var turned: Basis = DayCycle.night_moon_basis(authored, {"moon_turn": 30.0})
	assert_almost_eq(rad_to_deg(asin(turned.z.y)), 42.0, 0.01, "a turn alone keeps the height")
	assert_almost_eq(rad_to_deg(atan2(turned.z.x, turned.z.z)), 30.0, 0.01, "and turns the bearing")


func test_a_map_without_a_night_block_is_left_as_authored() -> void:
	assert_eq(DayCycle.night_air("ambient_light_energy", 0.3, {}), 0.3)
	assert_eq(DayCycle.night_air("tonemap_exposure", 1.7, {}), 1.7)
	var k: Array = DayCycle.night_key(0.42, Color(0.5, 0.6, 0.95), 0.35, {})
	assert_eq(float(k[0]), 0.42)
	assert_true((k[1] as Color).is_equal_approx(Color(0.5, 0.6, 0.95)))


func test_the_maps_without_a_day_say_how_much_night_they_are() -> void:
	assert_almost_eq(DayCycle.night_weight(null, "map04b_kranich"), 1.0, 0.001, "der Kranich flies at night")
	assert_almost_eq(DayCycle.night_weight(null, "map04c_groomlake"), 0.0, 0.001, "Groom Lake is authored at first light")
	assert_almost_eq(DayCycle.night_weight(null, "map04d_mondlicht"), 0.0, 0.001, "the Moon's black is the vacuum's, by design")
	assert_almost_eq(DayCycle.night_weight(null, "menu"), 0.0, 0.001, "the menu is not a map")
	assert_almost_eq(DayCycle.night_weight(null, ""), 0.0, 0.001)


# ------------------------------------------------------------------ dusk and dawn

## The values the day writes, sampled every 0.02 h across the whole day: no step anywhere, and over dawn (03..09 h)
## each moves one way only (toward the day), over dusk (15..21 h) the other.
func test_dusk_and_dawn_blend_continuously_and_monotonically() -> void:
	for id: String in DAY_MAPS:
		var c: Dictionary = DayCycle.config_for(id)
		var base: Dictionary = {"ambient_light_energy": 0.25, "tonemap_exposure": 1.2}
		var amb_mult: float = float(c.get("ambient_energy_day", 0.9)) / 0.25
		var expo_mult: float = float(c.get("exposure_day", 1.0)) / 1.2
		for inside: float in [0.0, 1.0]:
			for prop: String in AIR_PROPS:
				var prev: float = INF
				var worst: float = 0.0
				var dawn_dir: float = 0.0
				var dawn_ok: bool = true
				var h: float = 0.0
				while h <= 24.0001:
					var k: float = float(DayCycle.factors(h, c)["day"]) * DayCycle.air_share(inside, 0.0, c)
					var v: float = float(DayCycle.air_value(prop, base[prop], k, c, amb_mult, expo_mult, inside))
					if prev != INF:
						worst = maxf(worst, absf(v - prev))
						if h > 3.0 and h < 9.0:
							var dv: float = v - prev
							if absf(dv) > 1e-6:
								if dawn_dir == 0.0:
									dawn_dir = signf(dv)
								elif signf(dv) != dawn_dir:
									dawn_ok = false
					prev = v
					h += 0.02
				assert_lt(worst, 0.05, "%s %s (inside %.0f): no step over the day (worst %.4f per 0.02 h)" % [id, prop, inside, worst])
				assert_true(dawn_ok, "%s %s (inside %.0f): dawn moves one way" % [id, prop, inside])
		# the key light: the lifted moon fades with the moon factor, the sun takes over in the dark between
		var n: Dictionary = c.get("night", {})
		var prev_e: float = INF
		var worst_e: float = 0.0
		var h2: float = 0.0
		while h2 <= 24.0001:
			var f: Dictionary = DayCycle.factors(h2, c)
			var e: float = float(DayCycle.night_key(0.5, Color.WHITE, 1.0, n)[0]) * float(f["moon"])
			if float(f["sun"]) > 0.0 and float(f["moon"]) <= 0.0:
				e = float(c.get("sun_energy", 1.5)) * float(f["sun"])
			if prev_e != INF:
				worst_e = maxf(worst_e, absf(e - prev_e))
			prev_e = e
			h2 += 0.02
		assert_lt(worst_e, 0.08, "%s: the key light has no step (worst %.4f per 0.02 h)" % [id, worst_e])


func test_the_day_keeps_t259_numbers() -> void:
	var c: Dictionary = DayCycle.config_for("map00_crossroads")
	var amb_mult: float = float(c["ambient_energy_day"]) / 0.25
	assert_almost_eq(float(DayCycle.air_value("ambient_light_energy", 0.25, 1.0, c, amb_mult, 1.0)), float(c["ambient_energy_day"]), 0.0001,
		"at full daylight the ambient is T-259's day value, the night table gone")
	var col_day: Color = DayCycle.air_value("ambient_light_color", Color(0.2, 0.25, 0.4), 1.0, c)
	assert_true(col_day.is_equal_approx(DayCycle.col(c["ambient_day"])))


func test_a_running_day_cycle_writes_the_lifted_night_and_the_plain_day() -> void:
	var m: Node3D = Node3D.new()
	m.set_script(load("res://gravelight/tests/unit/day_cycle_map_stub.gd"))
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	we.environment.ambient_light_energy = 0.2
	we.environment.tonemap_exposure = 1.0
	we.environment.fog_light_color = Color(0.06, 0.08, 0.12)
	m.add_child(we)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_energy = 0.4
	m.add_child(moon)
	add_child_autofree(m)
	var d: DayCycle = DayCycle.attach(m)
	assert_not_null(d)
	var n: Dictionary = d.cfg.get("night", {})
	d.hold_hour(0.0)
	d._process(0.016)
	assert_almost_eq(we.environment.ambient_light_energy, float(DayCycle.night_air("ambient_light_energy", 0.2, n)), 0.0001)
	assert_gt(we.environment.ambient_light_energy, 0.2, "the night is lifted")
	assert_almost_eq(moon.light_energy, 0.4 * float(n.get("moon_energy", 1.0)), 0.0001)
	assert_almost_eq(float(d.night_value("ambient_light_energy")), 0.2, 0.0001, "LookZones still gets the authored night")
	d.hold_hour(12.0)
	d._process(0.016)
	assert_almost_eq(we.environment.ambient_light_energy, float(d.cfg["ambient_energy_day"]), 0.001, "noon is T-259's day")
	assert_almost_eq(moon.light_energy, float(d.cfg["sun_energy"]), 0.001)
	assert_almost_eq(DayCycle.night_weight(get_tree(), "map00_crossroads"), 1.0 - float(d.now["day"]), 0.001)


# ------------------------------------------------------------------ night visibility

func test_night_visibility_defaults_low_and_the_levels_rise() -> void:
	assert_eq(GLSettings.NIGHT_VISIBILITY, PackedStringArray(["off", "low", "high"]))
	var fresh: Node = load("res://gravelight/autoload/settings.gd").new()
	assert_eq(str(fresh.get("values")["night_visibility"]), "low", "Low is the default")
	fresh.free()
	var off: Dictionary = DayCycle.night_visibility("off")
	var low: Dictionary = DayCycle.night_visibility("low")
	var high: Dictionary = DayCycle.night_visibility("high")
	assert_eq(float(off["lift"]), 0.0, "Off is the tuned look of section 7")
	assert_gt(float(low["lift"]), 0.0)
	assert_gt(float(high["lift"]), float(low["lift"]))
	for lv: Dictionary in [low, high]:
		assert_lt(float(lv["lift"]), 0.12, "a toe lift, not a grey veil")
		assert_true(float(lv["lift"]) <= float(lv["knee"]) * 0.5 + 0.0001, "monotone: lift <= knee / 2")
		assert_lt(float(lv["knee"]), 0.5, "only the darkest values move")


func test_night_visibility_saves_and_loads() -> void:
	GLSettings.path = "user://_test_u23_nights_settings.cfg"
	GLSettings.values["night_visibility"] = "high"
	GLSettings.save_settings()
	GLSettings.values["night_visibility"] = "off"
	GLSettings.load_settings()
	assert_eq(str(GLSettings.values["night_visibility"]), "high", "saved and read back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GLSettings.path))


func test_the_post_takes_the_setting_on_map_grades_only() -> void:
	var low: Dictionary = DayCycle.night_visibility("low")
	var u: Dictionary = LookPost.compute("map00_crossroads", "", {"grain": false, "vignette": false, "edge_soft": false, "ca": false}, low)
	assert_true(bool(u["draws"]), "the night lift alone keeps the post drawing")
	assert_true(bool(u["night_only"]))
	assert_almost_eq(float(u["night_lift"]), float(low["lift"]), 0.0001)
	var none: Dictionary = LookPost.compute("map00_crossroads", "", {"grain": false, "vignette": false, "edge_soft": false, "ca": false}, {})
	assert_false(bool(none["draws"]), "Off with every piece off: nothing drawn")
	GLSettings.values["night_visibility"] = "high"
	assert_almost_eq(float(LookPost.night_settings("map01_kaltenbrunn")["lift"]), float(DayCycle.night_visibility("high")["lift"]), 0.0001)
	assert_true(LookPost.night_settings("menu").is_empty(), "the menu's archive black is left alone")
	assert_true(LookPost.night_settings("cinema_reel").is_empty(), "the reels too")


func test_the_post_applies_it_live_and_does_nothing_by_day() -> void:
	var m: Node3D = Node3D.new()
	m.set_script(load("res://gravelight/tests/unit/day_cycle_map_stub.gd"))
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	m.add_child(we)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "Moon"
	m.add_child(moon)
	add_child_autofree(m)
	var d: DayCycle = DayCycle.attach(m)
	GLSettings.values["night_visibility"] = "low"
	var lp: LookPost = LookPost.new()
	m.add_child(lp)
	var mat: ShaderMaterial = lp._mat
	d.hold_hour(0.0)
	d._process(0.016)
	lp._update_night()
	assert_almost_eq(float(mat.get_shader_parameter("night_lift")), float(DayCycle.night_visibility("low")["lift"]), 0.0001, "Low at launch")
	assert_almost_eq(float(mat.get_shader_parameter("night_w")), 1.0, 0.001, "midnight is full night")
	GLSettings.values["night_visibility"] = "high"
	lp.refresh()   # what GLSettings.apply_visuals does after a change
	assert_almost_eq(float(mat.get_shader_parameter("night_lift")), float(DayCycle.night_visibility("high")["lift"]), 0.0001, "live")
	d.hold_hour(12.0)
	d._process(0.016)
	lp._update_night()
	assert_almost_eq(float(mat.get_shader_parameter("night_w")), 0.0, 0.001, "by day the lift is weighted to nothing")
	GLSettings.values["night_visibility"] = "off"
	lp.refresh()
	assert_eq(float(mat.get_shader_parameter("night_lift")), 0.0, "Off")


## The shader's toe in numbers (the same curve as look_post.gdshader): a black pixel gains `lift`, the knee and
## everything above it nothing, and the curve never folds (a darker input never ends brighter).
func test_the_toe_lifts_only_the_darkest_and_stays_monotone() -> void:
	for lvname: String in ["low", "high"]:
		var lv: Dictionary = DayCycle.night_visibility(lvname)
		var lift: float = float(lv["lift"])
		var knee: float = float(lv["knee"])
		var prev: float = -1.0
		for i: int in 256:
			var y: float = float(i) / 255.0
			var t: float = clampf(1.0 - y / knee, 0.0, 1.0)
			var out: float = y + lift * t * t
			assert_true(out >= prev - 1e-6, "%s monotone at %d" % [lvname, i])
			prev = out
			if y >= knee:
				assert_almost_eq(out, y, 1e-6, "%s: nothing above the knee" % lvname)
		assert_almost_eq(0.0 + lift, lift, 1e-6)
