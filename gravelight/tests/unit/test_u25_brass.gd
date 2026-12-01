extends GutTest
## UPDATE 25 section 5 (T-354): the brass. Every weapon has a cartridge family or an explicit "none"; the sizes per
## family; the pool cap of 64 holds and the oldest go first (fewer on Low and on the web profile); a case thrown over a
## ledge lands on the lower floor and never ends below a floor; the same landing and settle time at 30, 60 and 144 Hz;
## it fades after its life; the landing sound is the surface's, within the tink budget and the listener's range; the
## Garand's clip leaves on the last round only; a bolt action ejects on its cycle, not on the shot; no phantom shell
## after an empty pump reload; a swap in the middle of a cycle does not lose the case.

var _brass: Dictionary
var _pool: CasingPool
var _vp: SubViewport
var _quality0: String
var _compat0: int


func before_all() -> void:
	_brass = GLData.table("gunfeel")["brass"]


func before_each() -> void:
	_quality0 = str(GLSettings.values.get("vfx_quality", "high"))
	_compat0 = GLSettings.compat_override
	GLSettings.compat_override = 0


func after_each() -> void:
	GLSettings.values["vfx_quality"] = _quality0
	GLSettings.compat_override = _compat0


## A world of its own with a pool in it, a camera (current) at `cam_at` and a floor box per entry of `floors`
## ({"x0", "x1", "top", "surface"}), 40 m deep in z.
func _world(floors: Array, cam_at: Vector3 = Vector3(0, 2, 6)) -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(64, 64)
	add_child_autofree(_vp)
	var root: Node3D = Node3D.new()
	_vp.add_child(root)
	for f: Dictionary in floors:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Floor"
		body.collision_layer = 1
		if f.has("surface"):
			body.set_meta("surface", str(f["surface"]))
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(float(f["x1"]) - float(f["x0"]), 100.0, 40.0)   # tall: a ledge is a cliff, nothing to roll under
		cs.shape = box
		body.add_child(cs)
		body.position = Vector3((float(f["x0"]) + float(f["x1"])) * 0.5, float(f["top"]) - 50.0, 0.0)
		root.add_child(body)
	var cam: Camera3D = Camera3D.new()
	cam.position = cam_at
	root.add_child(cam)
	cam.current = true
	_pool = CasingPool.new()
	_pool.setup(_brass)
	_pool.log_tinks = true
	_pool.rng.seed = 7
	root.add_child(_pool)
	_pool.set_process(false)   # after entering the tree: a script with _process turns it on again at ready
	await get_tree().physics_frame
	await get_tree().physics_frame


func _run(seconds: float, dt: float) -> void:
	var t: float = 0.0
	while t < seconds:
		_pool.advance(dt)
		t += dt


func _flat_floor(surface: String = "stone") -> Array:
	return [{"x0": -50.0, "x1": 50.0, "top": 0.0, "surface": surface}]


# ------------------------------------------------------------------------------------------ data

func test_every_weapon_has_a_family_or_an_explicit_none() -> void:
	var weapons: Dictionary = GLData.table("weapons")["weapons"]
	var map: Dictionary = _brass["weapons"]
	for id: String in weapons.keys():
		assert_true(map.has(id), id + " is mapped in brass.weapons")
		var fam: String = str(map.get(id, ""))
		assert_true(fam == "none" or (_brass["families"] as Dictionary).has(fam), id + " -> a declared family or none (" + fam + ")")
	for id: String in map.keys():
		assert_true(weapons.has(id), id + " in brass.weapons is a weapon")
	for id: String in ["panzerschreck", "flamethrower", "ashlight", "totenglocke", "elmsfeuer", "lodestone", "undertow"]:
		assert_eq(str(map[id]), "none", id + " ejects nothing")
	var by_name: Dictionary = {"mp40": "9mm", "sten": "9mm", "luger_p08": "9mm", "walther_p38": "9mm", "thompson": "45", "m1911": "45",
		"m1_carbine": "30carbine", "m1_garand": "3006", "bar": "3006", "springfield": "3006", "m1919": "3006", "kar98k": "792", "mg42": "792",
		"gewehr43": "792", "fg42": "792", "stg44": "792short", "ppsh41": "762x25", "mosin_nagant": "762x54r", "bren": "303",
		"trench_gun": "12ga_red", "sawed_off": "12ga_green", "ptrs41": "145"}
	for id: String in by_name.keys():
		assert_eq(str(map[id]), str(by_name[id]), id + "'s family")


func test_every_family_has_a_size_and_a_mesh() -> void:
	var fams: Dictionary = _brass["families"]
	for fname: String in fams.keys():
		var d: Dictionary = fams[fname]
		assert_gt(float(d["length_m"]), 0.01, fname + " has a length")
		assert_lt(float(d["length_m"]), 0.2, fname + " is not a bottle")
	assert_lt(float(fams["9mm"]["length_m"]), float(fams["45"]["length_m"]) + 0.0001)
	assert_lt(float(fams["45"]["length_m"]), float(fams["30carbine"]["length_m"]))
	assert_lt(float(fams["792short"]["length_m"]), float(fams["792"]["length_m"]))
	assert_gt(float(fams["3006"]["length_m"]), float(fams["792"]["length_m"]))
	assert_gt(float(fams["145"]["length_m"]), float(fams["3006"]["length_m"]) * 1.5, "the 14.5 is the big one")
	assert_eq(str(fams["12ga_red"]["kind"]), "hull", "a hull, not brass")
	assert_eq(str(fams["12ga_green"]["kind"]), "hull")
	await _world(_flat_floor())
	for fname: String in fams.keys():
		var info: Dictionary = _pool.family_info(fname)
		var mmi: MultiMeshInstance3D = _pool.get_node("Casings_" + fname) as MultiMeshInstance3D
		var aabb: AABB = mmi.multimesh.mesh.get_aabb()
		assert_almost_eq(aabb.size.z, float((fams[fname] as Dictionary)["length_m"]), float((fams[fname] as Dictionary)["length_m"]) * 0.1, fname + ": the mesh is as long as the data says")
		assert_gt(mmi.multimesh.mesh.get_surface_count(), 0, fname + " has surfaces")
		if str((fams[fname] as Dictionary)["kind"]) == "hull":
			assert_eq(mmi.multimesh.mesh.get_surface_count(), 2, fname + ": a brass head and a card tube")
		assert_false(info.is_empty())


func test_ports_throw_right_not_left() -> void:
	for id: String in (_brass["ports"] as Dictionary).keys():
		var port: Dictionary = _brass["ports"][id]
		assert_gte(float((port["right"] as Array)[0]), 0.0, id + " never throws to the left of its right-hand port")
	var e: Dictionary = _brass["eject"]
	assert_gte(float((e["right"] as Array)[0]), 0.0)
	var bren: Dictionary = _brass["ports"]["bren"]
	assert_lt(float((bren["up"] as Array)[1]), 0.0, "the Bren throws its brass down")


func test_vfx_json_casings_keeps_its_classic_numbers() -> void:
	var c: Dictionary = GLData.table("vfx")["casings"]
	assert_eq(float(c["life"]), 2.4)
	assert_eq(int(c["per_kind"]), 16)
	assert_eq(float(c["bounce"]), 0.3)
	assert_eq(float(c["tink_min_gap"]), 0.05)


# ------------------------------------------------------------------------------------------ the pool

func test_cap_of_64_holds_and_the_oldest_go_first() -> void:
	await _world(_flat_floor())
	assert_eq(_pool.cap(), 64)
	for i: int in 200:
		_pool.eject("9mm", Vector3(float(i) * 0.05 - 5.0, 1.0, 0.0), Vector3(0, 1, 0), Basis.IDENTITY)
	assert_eq(_pool.live_count(), 64, "200 thrown, 64 alive")
	var slots: Array = _pool.live_slots()
	assert_eq(slots.size(), 64)
	var oldest_alive: int = int(_pool.case_info(int(slots[0]))["seq"])
	assert_eq(oldest_alive, 200 - 64 + 1, "the survivors are the last 64 thrown")
	assert_eq(int(_pool.case_info(int(slots[63]))["seq"]), 200)


func test_low_quality_and_the_web_profile_cap_lower() -> void:
	await _world(_flat_floor())
	GLSettings.values["vfx_quality"] = "high"
	assert_eq(_pool.cap(), int((_brass["cap"] as Dictionary)["high"]))
	GLSettings.values["vfx_quality"] = "low"
	assert_eq(_pool.cap(), int((_brass["cap"] as Dictionary)["low"]))
	assert_lt(_pool.cap(), 64)
	GLSettings.values["vfx_quality"] = "high"
	GLSettings.compat_override = 1
	assert_eq(_pool.cap(), int((_brass["cap"] as Dictionary)["web"]), "the web profile takes its own row")
	assert_lt(_pool.cap(), 64)
	for i: int in 100:
		_pool.eject("9mm", Vector3(0, 1.0, 0.0), Vector3.ZERO, Basis.IDENTITY)
	assert_lte(_pool.live_count(), int((_brass["cap"] as Dictionary)["web"]))


func test_a_case_over_a_ledge_lands_on_the_lower_floor() -> void:
	await _world([{"x0": -20.0, "x1": 0.0, "top": 0.0, "surface": "stone"}, {"x0": 0.0, "x1": 20.0, "top": -3.0, "surface": "stone"}])
	var slot: int = _pool.eject("45", Vector3(-0.05, 0.3, 0.0), Vector3(2.5, 1.5, 0.0), Basis.IDENTITY, {"spin": Vector3(5, 3, 8)})
	_run(4.0, 1.0 / 60.0)
	var info: Dictionary = _pool.case_info(slot)
	assert_eq(info["state"], "lay", "it came to rest")
	var p: Vector3 = info["p"]
	assert_gt(p.x, 0.0, "past the edge")
	assert_lt(p.y, -2.9, "on the lower floor, not hanging at the upper floor's height")
	assert_gte(p.y, -3.0, "never below the floor")
	assert_lt(p.y, -3.0 + 0.02, "lying on it")


func test_a_case_never_ends_below_a_floor() -> void:
	await _world([{"x0": -20.0, "x1": 0.0, "top": 0.0}, {"x0": 0.0, "x1": 20.0, "top": -1.5}])
	_pool.rng.seed = 11
	var slots: Array = []
	for i: int in 60:
		var v: Vector3 = Vector3(_pool.rng.randf_range(-6.0, 6.0), _pool.rng.randf_range(-2.0, 6.0), _pool.rng.randf_range(-4.0, 4.0))
		slots.append(_pool.eject("3006", Vector3(_pool.rng.randf_range(-3.0, 3.0), 1.0, 0.0), v, Basis.IDENTITY))
	for step: int in 300:
		_pool.advance(1.0 / 60.0)
		for s: int in slots:
			var info: Dictionary = _pool.case_info(int(s))
			if info["state"] == "free":
				continue
			var p: Vector3 = info["p"]
			var top: float = 0.0 if p.x < 0.0 else -1.5
			if p.x > -0.05 and p.x < 0.05:
				continue   # on the edge itself either floor may be below it
			assert_gte(p.y, top - 0.0001, "case %d at step %d is not under the floor (%s)" % [s, step, str(p)])


func test_same_landing_and_settle_time_at_30_60_and_144_hz() -> void:
	var results: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		await _world([{"x0": -20.0, "x1": 0.0, "top": 0.0, "surface": "stone"}, {"x0": 0.0, "x1": 20.0, "top": -2.0, "surface": "wood"}])
		var slot: int = _pool.eject("792", Vector3(-0.4, 0.4, 0.0), Vector3(2.2, 1.7, 0.6), Basis.IDENTITY, {"spin": Vector3(12, 4, 20)})
		var t: float = 0.0
		var settled: float = -1.0
		var dt: float = 1.0 / hz
		while t < 6.0:
			_pool.advance(dt)
			t += dt
			if settled < 0.0 and _pool.case_info(slot)["state"] == "lay":
				settled = t
		var info: Dictionary = _pool.case_info(slot)
		assert_eq(info["state"], "lay", "%d Hz: at rest" % int(hz))
		results.append([info["p"], settled, (info["q"] as Quaternion)])
	for k: int in [1, 2]:
		assert_lt((results[0][0] as Vector3).distance_to(results[k][0] as Vector3), 0.002, "the same landing spot at %s" % str([30, 60, 144][k]))
		assert_almost_eq(float(results[0][1]), float(results[k][1]), 1.0 / 30.0 + 0.001, "the same settle time")
		assert_lt(absf(((results[0][2] as Quaternion).inverse() * (results[k][2] as Quaternion)).get_angle()), 0.05, "and the same pose")


func test_a_case_fades_after_its_life() -> void:
	await _world(_flat_floor())
	var life: float = float(_brass["life_s"])
	var slot: int = _pool.eject("9mm", Vector3(0, 0.5, 0), Vector3(1, 1, 0), Basis.IDENTITY)
	_run(life - 1.5, 1.0 / 30.0)
	assert_eq(_pool.case_info(slot)["state"], "lay", "still there before its time")
	assert_eq(_pool.live_count(), 1)
	_run(1.5 + 0.2, 1.0 / 30.0)
	assert_eq(_pool.live_count(), 0, "gone after %s s" % str(life))
	assert_gt(life, 8.0, "about ten seconds")


func test_pool_does_not_grow() -> void:
	await _world(_flat_floor())
	var before: int = _descendants(_pool)
	for i: int in 500:
		_pool.eject("9mm", Vector3(0, 1, 0), Vector3(1, 1, 0), Basis.IDENTITY)
		if i % 10 == 0:
			_pool.advance(1.0 / 60.0)
	assert_eq(_descendants(_pool), before, "500 casings add no node")


static func _descendants(n: Node) -> int:
	var c: int = 0
	for k: Node in n.get_children():
		c += 1 + _descendants(k)
	return c


# ------------------------------------------------------------------------------------------ the sound

func test_the_tink_is_the_surface_it_lands_on() -> void:
	await _world([{"x0": -20.0, "x1": 0.0, "top": 0.0, "surface": "wood"}, {"x0": 0.0, "x1": 20.0, "top": 0.0, "surface": "metal"}])
	_pool.eject("9mm", Vector3(-3.0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
	_run(0.8, 1.0 / 60.0)
	_pool.eject("9mm", Vector3(3.0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
	_run(0.8, 1.0 / 60.0)
	_pool.eject("12ga_red", Vector3(-6.0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
	_run(0.8, 1.0 / 60.0)
	_pool.eject("clip_enbloc", Vector3(6.0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
	_run(0.8, 1.0 / 60.0)
	var keys: Array = []
	for t: Dictionary in _pool.tink_log:
		keys.append(str(t["key"]))
	assert_true(keys.has("brass_tink_wood"), "brass on boards: " + str(keys))
	assert_true(keys.has("brass_tink_metal"), "brass on iron: " + str(keys))
	assert_true(keys.has("hull_tink_wood"), "a hull on boards has its own sound: " + str(keys))
	assert_true(keys.has("clip_land_metal"), "the clip on iron: " + str(keys))
	for k: String in keys:
		assert_true(AudioDirector.has_sound(k), k + " is in the bank")


func test_snow_water_and_hay_have_their_own_tink() -> void:
	for surface: String in ["snow", "water", "hay", "earth", "stone", "wood", "metal"]:
		await _world(_flat_floor(surface))
		_pool.eject("45", Vector3(0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
		_run(1.0, 1.0 / 60.0)
		assert_gt(_pool.tink_log.size(), 0, surface + ": it tinked")
		assert_eq(str((_pool.tink_log[0] as Dictionary)["key"]), "brass_tink_" + surface)
		assert_eq(str((_pool.tink_log[0] as Dictionary)["surface"]), surface)


func test_the_tink_budget_and_the_listener_range() -> void:
	await _world(_flat_floor())
	for i: int in 64:
		_pool.eject("9mm", Vector3(float(i % 8) * 0.4, 1.5 + float(i) * 0.01, float(i / 8) * 0.4), Vector3.ZERO, Basis.IDENTITY)
	_run(1.0, 1.0 / 60.0)
	var per_second: int = int((_brass["tink"] as Dictionary)["per_second"])
	assert_lte(_pool.tink_log.size(), per_second, "64 landing at once make at most %d sounds in a second" % per_second)
	assert_gt(_pool.tink_log.size(), 0)
	var gap: float = float((_brass["tink"] as Dictionary)["min_gap_s"])
	for i: int in range(1, _pool.tink_log.size()):
		assert_gte(float(_pool.tink_log[i]["t"]) - float(_pool.tink_log[i - 1]["t"]), gap - 0.0001, "never closer than the gap")
	# far from the listener: silent
	await _world(_flat_floor(), Vector3(300, 2, 0))
	_pool.eject("9mm", Vector3(0, 1.5, 0.0), Vector3.ZERO, Basis.IDENTITY)
	_run(1.0, 1.0 / 60.0)
	assert_eq(_pool.tink_log.size(), 0, "no sound for a case that lands far from the listener")


func test_remote_brass_has_a_small_budget() -> void:
	await _world(_flat_floor())
	var cap: int = int(_brass["remote_cap"])
	for i: int in cap + 10:
		_pool.eject("9mm", Vector3(0, 1.0, 0.0), Vector3.ZERO, Basis.IDENTITY, {"remote": true})
	assert_eq(_pool.live_count(), cap, "another player's guns share the smaller budget")
	assert_eq(_pool.eject("9mm", Vector3(500, 1.0, 0.0), Vector3.ZERO, Basis.IDENTITY, {"remote": true}), -1, "and nothing from far away")


# ------------------------------------------------------------------------------------------ the holder

var _p: Player


func _holder(id: StringName, mag: int, reserve: int) -> WeaponHolder:
	_p = Player.new()
	add_child_autofree(_p)
	_p.set_physics_process(false)
	_p.set_process_unhandled_input(false)
	var h: WeaponHolder = _p.weapons
	h.give_weapon(id)
	h.current_index = h.slots.find(h.find_weapon(id))
	h.call("_rebuild_gun")
	var w: WeaponInstance = h.current()
	w.mag = mag
	w.reserve = reserve
	h.set("_swap_t", 0.0)
	Effects.casings.clear_all()
	return h


func _hrun(h: WeaponHolder, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		h.tick(1.0 / 60.0, {})
		t += 1.0 / 60.0


func _thrown() -> int:
	return Effects.casings.ejected


func test_a_bolt_action_ejects_on_the_cycle_not_the_shot() -> void:
	for id: StringName in [&"kar98k", &"mosin_nagant", &"springfield"]:
		var h: WeaponHolder = _holder(id, 4, 20)
		var before: int = _thrown()
		h.call("_after_shot_anim", h.current())
		assert_eq(_thrown(), before, str(id) + ": nothing leaves on the shot")
		_hrun(h, 0.2)
		assert_eq(_thrown(), before, str(id) + ": nor while the handle comes up")
		_hrun(h, 1.2)
		assert_eq(_thrown(), before + 1, str(id) + ": the case leaves on the bolt's stroke")
		_p.queue_free()
		await get_tree().process_frame


func test_the_pump_ejects_on_its_stroke() -> void:
	var h: WeaponHolder = _holder(&"trench_gun", 5, 20)
	var before: int = _thrown()
	h.call("_after_shot_anim", h.current())
	assert_eq(_thrown(), before, "not on the shot")
	_hrun(h, 1.0)
	assert_eq(_thrown(), before + 1, "on the pump")


func test_a_self_loader_ejects_on_the_shot() -> void:
	var h: WeaponHolder = _holder(&"thompson", 20, 100)
	var before: int = _thrown()
	h.call("_after_shot_anim", h.current())
	assert_eq(_thrown(), before + 1)
	assert_eq(Effects.casings.live_count(), 1)


func test_no_phantom_shell_after_an_empty_pump_reload() -> void:
	var h: WeaponHolder = _holder(&"trench_gun", 0, 30)
	var w: WeaponInstance = h.current()
	h.start_reload()
	assert_true(h.is_reloading())
	_hrun(h, w.f("reload_empty") + 6.0)
	assert_false(h.is_reloading(), "the reload is done")
	assert_eq(_thrown(), 0, "the rack after an empty reload chambers a round: no case leaves")


func test_a_swap_in_the_middle_of_a_cycle_does_not_lose_the_case() -> void:
	var h: WeaponHolder = _holder(&"kar98k", 4, 20)
	h.call("_after_shot_anim", h.current())
	_hrun(h, 0.15)
	assert_eq(_thrown(), 0)
	h.give_weapon(&"mp40")
	h.current_index = h.slots.find(h.find_weapon(&"mp40"))
	h.call("_rebuild_gun")
	assert_eq(_thrown(), 1, "the chambered case left with the Kar98k")
	var info: Dictionary = Effects.casings.case_info(Effects.casings.live_slots()[0])
	assert_eq(info["family"], "792", "and it is a 7.92 case, not the new gun's 9 mm")
	_hrun(h, 1.5)
	assert_eq(_thrown(), 1, "and only once")


func test_the_garand_throws_its_clip_with_the_ping_on_the_last_round_only() -> void:
	var h: WeaponHolder = _holder(&"m1_garand", 8, 40)
	var w: WeaponInstance = h.current()
	w.mag = 3
	h.call("_after_shot_anim", w)
	assert_eq(_thrown(), 1, "a case, no clip, with rounds left")
	var clip_live: int = 0
	for s: int in Effects.casings.live_slots():
		clip_live += 1 if Effects.casings.case_info(s)["family"] == "clip_enbloc" else 0
	assert_eq(clip_live, 0)
	var mag: Node3D = (h.get("_parts") as Dictionary).get("Mag") as Node3D
	if mag != null:
		assert_true(mag.visible, "the clip is still in the rifle")
	w.mag = 0
	h.call("_after_shot_anim", w)
	assert_eq(_thrown(), 3, "a case and the clip")
	var clips: int = 0
	for s: int in Effects.casings.live_slots():
		clips += 1 if Effects.casings.case_info(s)["family"] == "clip_enbloc" else 0
	assert_eq(clips, 1, "the clip is in the pool")
	if mag != null:
		assert_false(mag.visible, "and out of the rifle until the reload ends")
	assert_true(AudioDirector.has_sound("reload_clip_ping"), "the ping is in the bank")


func test_a_break_open_reload_throws_the_data_count() -> void:
	var h: WeaponHolder = _holder(&"sawed_off", 0, 20)
	h.call("_eject_reload_cases")
	assert_eq(_thrown(), int(_brass["reload_eject"]["sawed_off"]), "the sawed-off throws its two hulls")
	Effects.casings.clear_all()
	var h2: WeaponHolder = _holder(&"webley", 0, 20)
	var before: int = _thrown()
	h2.call("_eject_casing")
	assert_eq(_thrown(), before, "a revolver throws nothing on a shot")
	h2.call("_eject_reload_cases")
	assert_eq(_thrown(), before + int(_brass["reload_eject"]["webley"]), "and six on the break-open reload")
