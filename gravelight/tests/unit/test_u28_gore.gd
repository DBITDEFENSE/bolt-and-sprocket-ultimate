extends GutTest
## T-386, gore second pass (docs/u28/t386_gore.md): the look a mark takes is chosen by the ground under it (the
## footsteps' SurfaceTable: snow, dark wood, stone); boot prints are laid at real footfalls, left and right, facing
## the body, fading step by step (longer on snow); plain prints in bare snow; the weapon in hand takes blood from
## close kills, melee and takedowns and wears it off by time, shots and reloads, frame-rate independently; the
## overlay is off a clean weapon; every gun and melee weapon has meshes for it; the caps hold; Gore off means off.

var _gore0: String
var _map0: StringName
var _alive0: int
var _world: Node3D


func before_each() -> void:
	_gore0 = str(GLSettings.values.get("gore", "full"))
	_map0 = GameState.map_id
	_alive0 = RoundManager.alive
	GLSettings.values["gore"] = "full"
	GLSettings.values["vfx_quality"] = "high"
	GLSettings.compat_override = 0
	RoundManager.alive = 0
	GameState.map_id = &"map00_crossroads"
	Effects.clear_marks()
	for k: String in Effects.gore.stats.keys():
		Effects.gore.stats[k] = 0
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	GLSettings.values["gore"] = _gore0
	GLSettings.compat_override = -1
	GameState.map_id = _map0
	RoundManager.alive = _alive0
	Effects.clear_marks()


func _box(name: String, at: Vector3, size: Vector3, surface: String = "") -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	if surface != "":
		body.set_meta("surface", surface)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	_world.add_child(body)
	body.global_position = at
	return body


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	Effects.gore.new_frame()


func test_the_look_is_chosen_by_the_ground_under_the_mark() -> void:
	var g: GoreFx = Effects.gore
	# three floors at y = 300 (top), well apart: one says snow, one is boards by name, one is stone by meta
	_box("SnowField", Vector3(-20, 299.5, 0), Vector3(8, 1, 8), "snow")
	_box("TaproomPlanks", Vector3(0, 299.5, 0), Vector3(8, 1, 8))
	_box("CellarFloor", Vector3(20, 299.5, 0), Vector3(8, 1, 8), "stone")
	await _settle()
	assert_true(g.pool_under(Vector3(-20, 300.5, 0)), "a pool on the snow")
	assert_eq(g.last_ground(), GoreFx.G_SNOW, "snow by its surface meta")
	g.new_frame()
	assert_true(g.pool_under(Vector3(0, 300.5, 0)), "a pool on the boards")
	assert_eq(g.last_ground(), GoreFx.G_WOOD, "dark wood by SurfaceTable's name rule ('plank')")
	g.new_frame()
	assert_true(g.pool_under(Vector3(20, 300.5, 0)), "a pool on the stone")
	assert_eq(g.last_ground(), GoreFx.G_STONE, "stone as the first pass drew it")
	assert_gt(int(g.stats["snow"]), 0, "the pool and its cast-off spatter on the snow are snow marks")
	assert_gt(int(g.stats["wood"]), 0)
	# the same answer the footsteps give for each
	for b: Node in _world.get_children():
		var want: int = g.look_of(SurfaceTable.classify(b))
		assert_ne(want, GoreFx.G_OPEN)


func test_open_ground_is_settled_by_the_sky_as_a_footstep_is() -> void:
	var g: GoreFx = Effects.gore
	_box("Ground_open", Vector3(-30, 299.5, 30), Vector3(6, 1, 6))
	_box("Ground_roofed", Vector3(30, 299.5, 30), Vector3(6, 1, 6))
	_box("Roof", Vector3(30, 304.0, 30), Vector3(6, 0.3, 6))
	await _settle()
	assert_true(g.pool_under(Vector3(-30, 300.5, 30)))
	assert_eq(g.last_ground(), GoreFx.G_SNOW, "Map 0's open ground under the sky is snow")
	g.new_frame()
	assert_true(g.pool_under(Vector3(30, 300.5, 30)))
	assert_eq(g.last_ground(), GoreFx.G_WOOD, "Map 0's roofed ground is its boards")


func test_the_looks_read_on_their_ground() -> void:
	var gd: Dictionary = Effects.vfx["gore"]
	var looks: Dictionary = gd["looks"]
	var stone_wet: Array = gd["wet_color"]
	var stone_dry: Array = gd["dry_color"]
	var sn: Dictionary = looks["snow"]
	var wd: Dictionary = looks["wood"]
	# round two: deep, lit by the scene, not bright; on snow a purer red than on stone (red against green)
	assert_gt(float(sn["wet"][0]) / float(sn["wet"][1]), float(stone_wet[0]) / float(stone_wet[1]) * 1.2,
		"on snow it is a purer red than on stone")
	assert_lt(float(sn["wet"][0]), 0.45, "and deep, not paint: the scene's light makes the highlight")
	assert_gt(float(sn["dry"][0]), float(stone_dry[0]) * 1.5, "and it stays red as it soaks in")
	assert_gt(float(sn["halo"][1]), float(sn["wet"][1]) * 4.0, "the edge is pink, not grey")
	assert_gt(float(sn["pit"]), 0.0, "it melts a pit")
	assert_gt(float(wd["dry"][0]), float(stone_dry[0]) * 1.25, "on dark wood it never dries near-black")
	assert_lte(float(wd["alpha"]), 0.95, "a film the grain shows through (stippled), not a darker dark")
	assert_true((load(GoreFx.SHADER) as Shader).code.contains("ALPHA_SCISSOR_THRESHOLD"), "stippled: opaque pipeline, alpha blend only behind gore.stipple")
	assert_gt(float(wd["clearcoat"][0]), 0.5, "the wet film catches the lamps")
	assert_lt(float(wd["roughness"][0]), 0.1)
	assert_gt(float(wd["specular"][1]), 0.3, "dried, it keeps a sheen")
	var sh: Shader = load(GoreFx.SHADER) as Shader
	assert_not_null(sh)
	assert_true(sh.code.contains("CLEARCOAT") and sh.code.contains("NORMAL_MAP"), "the wood's coat and the snow's pit are in the shader")
	assert_eq(GoreFx.encode_w(1.0, GoreFx.G_WOOD), 4.999, "strength and ground share one float")
	assert_almost_eq(floorf(GoreFx.encode_w(0.999, GoreFx.G_SNOW) * 0.5), 1.0, 0.0)
	assert_almost_eq(floorf(GoreFx.encode_w(0.0, GoreFx.G_STONE) * 0.5), 0.0, 0.0)


func test_prints_lie_at_the_footfalls_left_and_right_facing_the_body_and_fade() -> void:
	var g: GoreFx = Effects.gore
	_box("CellarFloor", Vector3(0, 299.5, -40), Vector3(30, 1, 30), "stone")
	await _settle()
	var who: Node3D = Node3D.new()
	add_child_autofree(who)
	who.global_position = Vector3(0, 300.0, -40)
	g.track(who, GoreFx.PRINT, int(Effects.vfx["gore"]["tracks"]["print_steps"]))
	assert_eq(g.tracked(), 1)
	assert_eq(g.live(GoreFx.PRINT), 0, "no print before a foot comes down")
	# moving the body lays nothing: only footfalls do
	for i: int in 20:
		g.new_frame()
		who.global_position += Vector3(0.3, 0, 0)
		g._tick_walkers()
	assert_eq(g.live(GoreFx.PRINT), 0, "not a trail behind the capsule")
	var tr: Dictionary = Effects.vfx["gore"]["tracks"]
	var side: float = float(tr["foot_side_m"])
	var facing: Vector3 = Vector3(1, 0, 1).normalized()
	var right: Vector3 = facing.cross(Vector3.UP).normalized()
	var strengths: Array[float] = []
	var steps: int = int(tr["print_steps"])
	for i: int in steps + 4:
		g.new_frame()
		var at: Vector3 = Vector3(float(i) * 0.5, 300.0, -40.0 + float(i) * 0.5)
		var left: int = i % 2
		var before: int = int(g.stats["prints"])
		g.footfall(who, at, facing, left)
		if int(g.stats["prints"]) == before:
			continue
		var xf: Transform3D = g.last_xf
		var want: Vector3 = at + right * (side * (-1.0 if left == 1 else 1.0))
		assert_almost_eq(Vector2(xf.origin.x, xf.origin.z).distance_to(Vector2(want.x, want.z)), 0.0, 0.01,
			"print %d under the %s foot" % [i, "left" if left == 1 else "right"])
		assert_gt(xf.basis.y.normalized().dot(facing), 0.99, "the toe points where the body faces")
		strengths.append(g.last_strength())
	assert_eq(strengths.size(), steps, "print_steps prints on stone, then clean boots")
	assert_eq(g.tracked(), 0)
	for i: int in strengths.size() - 1:
		assert_gt(strengths[i], strengths[i + 1], "each print fainter than the last")


func test_snow_takes_more_and_stronger_prints_and_bare_snow_takes_plain_ones() -> void:
	var g: GoreFx = Effects.gore
	_box("SnowField", Vector3(0, 299.5, 40), Vector3(40, 1, 40), "snow")
	_box("TaproomPlanks", Vector3(60, 299.5, 40), Vector3(10, 1, 10))
	await _settle()
	var tr: Dictionary = Effects.vfx["gore"]["tracks"]
	var who: Node3D = Node3D.new()
	add_child_autofree(who)
	g.track(who, GoreFx.PRINT, int(tr["print_steps"]))
	var n: int = 0
	for i: int in 40:
		g.new_frame()
		var before: int = int(g.stats["prints"])
		g.footfall(who, Vector3(float(i) * 0.4 - 10.0, 300.0, 40.0), Vector3.RIGHT)
		n += int(g.stats["prints"]) - before
	assert_eq(n, int(tr["snow_print_steps"]), "snow keeps the prints longer (the table)")
	assert_gt(int(tr["snow_print_steps"]), int(tr["print_steps"]))
	assert_eq(g.last_ground(), GoreFx.G_SNOW)
	# a player with clean boots: plain prints in the snow, none on the boards, none for a zombie-like body
	var p: Node3D = Node3D.new()
	p.add_to_group(&"players")
	add_child_autofree(p)
	for i: int in 6:
		g.new_frame()
		g.footfall(p, Vector3(float(i) * 0.6, 300.0, 50.0), Vector3.RIGHT, i % 2, "snow")
	assert_eq(g.live(GoreFx.SNOW), 6, "six plain prints in bare snow")
	for i: int in 6:
		g.new_frame()
		g.footfall(p, Vector3(60.0 + float(i) * 0.6, 300.0, 40.0), Vector3.RIGHT, i % 2)
	assert_eq(g.live(GoreFx.SNOW), 6, "none on the boards")
	var stranger: Node3D = Node3D.new()
	add_child_autofree(stranger)
	g.new_frame()
	g.footfall(stranger, Vector3(5, 300, 45), Vector3.RIGHT)
	assert_eq(g.live(GoreFx.SNOW), 6, "only players and squad bots press plain prints")


func test_prints_respect_the_caps_and_the_frame_allowance() -> void:
	var g: GoreFx = Effects.gore
	_box("SnowField", Vector3(0, 299.5, 80), Vector3(60, 1, 60), "snow")
	await _settle()
	var count: int = g._mm.instance_count
	var p: Node3D = Node3D.new()
	p.add_to_group(&"players")
	add_child_autofree(p)
	# one physics frame, fifty footfalls: the frame's mark allowance is all that lands
	for i: int in 50:
		g.footfall(p, Vector3(float(i % 25) - 12.0, 300.0, 80.0 + float(i / 25)), Vector3.FORWARD, i % 2, "snow")
	assert_lte(g.live(GoreFx.SNOW), int(Effects.vfx["gore"]["per_frame"]["marks"]))
	for i: int in 600:
		g.new_frame()
		g.footfall(p, Vector3(float(i % 50) * 0.5 - 12.0, 300.0, 70.0 + float(i / 50)), Vector3.FORWARD, i % 2, "snow")
	assert_eq(g.live(GoreFx.SNOW), g.cap(GoreFx.SNOW), "the plain print ring filled and stays at its cap")
	assert_eq(g._mm.instance_count, count, "the MultiMesh never grew")
	for k: int in GoreFx.KINDS:
		assert_lte(g.live(k), g.cap(k))


func test_gore_off_means_no_bloody_prints_and_no_weapon_blood() -> void:
	var g: GoreFx = Effects.gore
	_box("CellarFloor", Vector3(0, 299.5, -80), Vector3(20, 1, 20), "stone")
	await _settle()
	GLSettings.values["gore"] = "off"
	var who: Node3D = Node3D.new()
	add_child_autofree(who)
	g.track(who, GoreFx.PRINT, 9)
	for i: int in 5:
		g.new_frame()
		g.footfall(who, Vector3(float(i) * 0.5, 300.0, -80.0), Vector3.RIGHT)
	assert_eq(g.live(GoreFx.PRINT), 0)
	var gb: GunBlood = _gun_blood()
	gb.kill_at(Vector3(0, 1.6, -1.0), Vector3(0, 1.6, 0))
	gb.melee(true)
	gb.takedown()
	assert_eq(gb.amount(GunBlood.GUN), 0.0, "off means off")
	assert_eq(gb.amount(GunBlood.MELEE), 0.0)
	assert_false(gb.shown(GunBlood.GUN))
	GLSettings.values["gore"] = "low"
	gb.kill_at(Vector3(0, 1.6, -1.0), Vector3(0, 1.6, 0))
	assert_eq(gb.amount(GunBlood.GUN), 0.0, "low: none either (only full bleeds, as the first pass)")
	# blood on, then the setting goes off: wiped at once
	GLSettings.values["gore"] = "full"
	gb.kill_at(Vector3(0, 1.6, -1.0), Vector3(0, 1.6, 0))
	assert_gt(gb.amount(GunBlood.GUN), 0.0)
	GLSettings.values["gore"] = "off"
	gb.advance(1.0 / 60.0)
	assert_eq(gb.amount(GunBlood.GUN), 0.0)
	assert_false(gb.shown(GunBlood.GUN))


# ================================================================== the weapon in hand

var _gun_root: Node3D
var _knife_root: Node3D


func _gun_blood() -> GunBlood:
	var gb: GunBlood = GunBlood.new()
	var c: Dictionary = (Effects.vfx["gore"]["weapon"] as Dictionary).duplicate()
	c["warm_frames"] = 0
	gb.setup(c)
	add_child_autofree(gb)
	_gun_root = Node3D.new()
	add_child_autofree(_gun_root)
	for i: int in 3:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		_gun_root.add_child(mi)
	_knife_root = Node3D.new()
	add_child_autofree(_knife_root)
	var km: MeshInstance3D = MeshInstance3D.new()
	km.mesh = BoxMesh.new()
	_knife_root.add_child(km)
	gb.dress(_gun_root, &"m1911", GunBlood.GUN)
	gb.dress(_knife_root, &"trench_knife", GunBlood.MELEE)
	return gb


func test_close_kills_mark_the_gun_more_with_each_and_far_ones_do_not() -> void:
	var gb: GunBlood = _gun_blood()
	var C: Dictionary = gb.cfg
	var eye: Vector3 = Vector3(0, 1.6, 0)
	assert_false(gb.shown(GunBlood.GUN), "clean: no overlay on the meshes, no cost")
	for mi: Node in _gun_root.get_children():
		assert_null((mi as GeometryInstance3D).material_overlay)
	gb.kill_at(eye + Vector3(0, 0, -float(C["close_m"]) - 0.5), eye)
	assert_eq(gb.amount(GunBlood.GUN), 0.0, "a kill beyond close_m leaves the gun clean")
	var last: float = 0.0
	for k: int in 3:
		gb.kill_at(eye + Vector3(0, 0, -1.0), eye)
		assert_gt(gb.amount(GunBlood.GUN), last, "more with each close kill")
		last = gb.amount(GunBlood.GUN)
	assert_lte(last, 1.0)
	assert_gt(last, 0.6, "three close kills: a bloody gun")
	assert_true(gb.shown(GunBlood.GUN))
	for mi: Node in _gun_root.get_children():
		assert_eq((mi as GeometryInstance3D).material_overlay, gb.mats[GunBlood.GUN], "the overlay on every mesh of the gun")
	assert_eq(gb.amount(GunBlood.MELEE), 0.0, "a gun kill does not bloody the knife")
	assert_eq(gb.dryness_of(&"m1911"), 0.0, "fresh")
	assert_gt(Effects.gore.hands_amount(), 0.0, "and the hands")


func test_melee_and_takedowns_mark_the_melee_weapon_and_the_gun() -> void:
	var gb: GunBlood = _gun_blood()
	gb.melee(false)
	var hit: float = gb.amount(GunBlood.MELEE)
	assert_gt(hit, 0.0)
	gb.melee(true)
	assert_gt(gb.amount(GunBlood.MELEE) - hit, hit, "a killing blow leaves more than a hit")
	assert_eq(gb.amount(GunBlood.GUN), 0.0)
	assert_true(gb.shown(GunBlood.MELEE))
	gb.takedown()
	assert_gt(gb.amount(GunBlood.GUN), 0.0, "a takedown marks the gun")
	assert_true(gb.shown(GunBlood.GUN))


func test_it_wears_off_with_time_shots_and_reloads_and_dries() -> void:
	var gb: GunBlood = _gun_blood()
	var C: Dictionary = gb.cfg
	var eye: Vector3 = Vector3(0, 1.6, 0)
	for k: int in 3:
		gb.kill_at(eye + Vector3(0, 0, -0.8), eye)
	var a0: float = gb.amount(GunBlood.GUN)
	gb.fired()
	assert_almost_eq(gb.amount(GunBlood.GUN), a0 - float(C["per_shot"]), 1e-5, "a shot shakes a little off")
	var a1: float = gb.amount(GunBlood.GUN)
	gb.reload()
	assert_almost_eq(gb.amount(GunBlood.GUN), a1 * float(C["reload_keep"]), 1e-5, "a reload wipes some off")
	var a2: float = gb.amount(GunBlood.GUN)
	gb.advance(float(C["wear_seconds"]))
	assert_almost_eq(gb.amount(GunBlood.GUN), a2 * exp(-1.0), 1e-4, "it wears off as exp(-t / wear_seconds)")
	assert_eq(gb.dryness_of(&"m1911"), 1.0, "dried long since")
	# switching guns keeps each gun's own blood
	gb.dress(_gun_root, &"kar98k", GunBlood.GUN)
	assert_eq(gb.amount(GunBlood.GUN), 0.0, "the rifle is clean")
	assert_gt(gb.amount_of(&"m1911"), 0.0, "the holstered pistol keeps its blood")
	# worn below the threshold: the overlay comes off
	gb.dress(_gun_root, &"m1911", GunBlood.GUN)
	gb.advance(float(C["wear_seconds"]) * 8.0)
	assert_false(gb.shown(GunBlood.GUN), "worn off: the overlay is off the meshes")


func test_weapon_wear_is_frame_rate_independent() -> void:
	var results: Array[Vector2] = []
	for hz: float in [30.0, 60.0, 144.0]:
		var gb: GunBlood = _gun_blood()
		gb.kill_at(Vector3(0, 1.6, -0.8), Vector3(0, 1.6, 0))
		gb.kill_at(Vector3(0, 1.6, -0.8), Vector3(0, 1.6, 0))
		var steps: int = int(round(20.0 * hz))
		for i: int in steps:
			gb.advance(1.0 / hz)
		results.append(Vector2(gb.amount(GunBlood.GUN), gb.dryness_of(&"m1911")))
	assert_almost_eq(results[0].x, results[1].x, 1e-4, "30 Hz = 60 Hz (amount)")
	assert_almost_eq(results[2].x, results[1].x, 1e-4, "144 Hz = 60 Hz (amount)")
	assert_almost_eq(results[0].y, results[1].y, 1e-4, "30 Hz = 60 Hz (drying)")
	assert_almost_eq(results[2].y, results[1].y, 1e-4, "144 Hz = 60 Hz (drying)")


func test_every_gun_and_melee_weapon_has_meshes_for_the_overlay() -> void:
	var gb: GunBlood = _gun_blood()
	var none: PackedStringArray = PackedStringArray()
	var ids: Array = (GLData.table("weapons")["weapons"] as Dictionary).keys()
	ids.append_array((GLData.table("weapons")["melee"] as Dictionary).keys())
	for id: Variant in ids:
		var model: Node3D = WeaponModels.build(StringName(str(id)))
		add_child_autofree(model)
		gb.dress(model, StringName(str(id)), GunBlood.GUN)
		if (gb._meshes[GunBlood.GUN] as Array).is_empty():
			none.append(str(id))
	assert_eq(none.size(), 0, "weapons with no mesh to carry the blood: " + ", ".join(none))


func test_the_weapon_shader_keeps_the_sights_clear() -> void:
	var sh: Shader = load(GunBlood.SHADER) as Shader
	assert_not_null(sh)
	assert_true(sh.code.contains("clear_radius") and sh.code.contains("SCREEN_UV"), "the middle of the screen is masked")
	assert_gt(float(Effects.vfx["gore"]["weapon"]["clear_radius"]), 0.05)
	assert_false(sh.code.contains("EMISSION"), "blood never glows")
