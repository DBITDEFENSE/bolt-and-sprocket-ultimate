extends GutTest
## MultiMesh capacities stay preallocated. The visible prefixes must never reveal an unused,
## recycled or stale transform. The simulation ring remains in its original order.


func _new_pool() -> CasingPool:
	var cfg: Dictionary = (GLData.table("gunfeel")["brass"] as Dictionary).duplicate(true)
	cfg["slots"] = 8
	for key: String in cfg["cap"]:
		cfg["cap"][key] = 4
	var pool: CasingPool = CasingPool.new()
	pool.setup(cfg)
	add_child_autofree(pool)
	pool.set_process(false)
	pool.rng.seed = 7
	return pool


func _put(pool: CasingPool, family: String, x: float) -> int:
	return pool.eject(family, Vector3(x, 2.0, 0.0), Vector3.ZERO, Basis.IDENTITY, {"spin": Vector3.ZERO})


func _check_indices(pool: CasingPool) -> void:
	var drawn: int = 0
	for f: Dictionary in pool._fams:
		var mm: MultiMesh = f["mm"]
		var count: int = int(f["live"])
		assert_eq(mm.instance_count, pool.slots)
		assert_eq(mm.visible_instance_count, count)
		assert_eq((f["mmi"] as MultiMeshInstance3D).visible, count > 0)
		for index: int in count:
			var slot: int = int(f["owners"][index])
			assert_eq(pool._cases[slot].draw_index, index)
			assert_eq(pool.case_info(slot)["family"], f["id"])
		drawn += count
	assert_eq(drawn, pool.live_count())


func test_family_buffers_close_holes_without_moving_simulation_slots() -> void:
	var pool: CasingPool = _new_pool()
	var a: String = pool.family_names()[0]
	var b: String = pool.family_names()[1]
	_check_indices(pool)
	var first: int = _put(pool, a, 1.0)
	var second: int = _put(pool, b, 2.0)
	var third: int = _put(pool, a, 3.0)
	pool.advance(0.0)
	_check_indices(pool)
	var saved: Transform3D = pool._cases[third].last_draw
	assert_eq(saved.origin, Vector3(3.0, 2.0, 0.0))
	pool._free(first)
	_check_indices(pool)
	assert_eq(pool._cases[third].draw_index, 0)
	assert_eq(pool._cases[third].last_draw, saved)
	assert_eq(pool.live_slots(), [second, third])
	assert_eq(pool._scan_end, third + 1)
	pool._free(third)
	assert_eq(pool._scan_end, second + 1)
	pool.clear_all()
	assert_eq(pool._scan_end, 0)
	_check_indices(pool)


func test_recycling_keeps_the_original_order_and_cap() -> void:
	var pool: CasingPool = _new_pool()
	var names: Array = pool.family_names()
	for i: int in 37:
		var slot: int = _put(pool, str(names[i % 3]), float(i))
		assert_eq(slot, i % 4)
		pool.advance(0.0)
	_check_indices(pool)
	assert_eq(pool.live_count(), 4)
	assert_eq(pool.live_slots(), [1, 2, 3, 0])
	assert_eq(pool.case_info(0)["seq"], 37)
	pool.advance(float(pool.cfg["life_s"]) + 1.0)
	_check_indices(pool)
	assert_eq(pool._scan_end, 0)


func _stamp(gore: GoreFx, kind: int) -> void:
	gore.new_frame()
	assert_true(gore._mark(kind, Vector3.ZERO, Vector3.UP, Vector3.RIGHT, 0.2, 0.2, 0.1, 1.0, GoreFx.G_STONE, false))


func test_decal_rings_share_a_dense_prefix_and_clear_in_place() -> void:
	var gore: GoreFx = Effects.gore
	gore.clear()
	var reserved: int = gore._mm.instance_count
	assert_eq(gore._mm.visible_instance_count, 0)
	_stamp(gore, GoreFx.SNOW)
	_stamp(gore, GoreFx.SPLAT)
	assert_eq(gore._mm.visible_instance_count, 2)
	assert_eq(gore._draw_index[gore._start[GoreFx.SNOW]], 0)
	assert_eq(gore._draw_index[gore._start[GoreFx.SPLAT]], 1)
	var n: int = gore.cap(GoreFx.POOL)
	for i: int in n + 3:
		_stamp(gore, GoreFx.POOL)
	assert_eq(gore._mm.visible_instance_count, n + 2)
	assert_eq(gore._mm.visible_instance_count, gore.live_total())
	assert_true(gore._in_wet_pool(Vector3.ZERO))
	gore._clock += gore._wet_seconds + 1.0
	assert_false(gore._in_wet_pool(Vector3.ZERO))
	_stamp(gore, GoreFx.POOL)
	assert_true(gore._in_wet_pool(Vector3.ZERO))
	assert_almost_eq(gore._latest_pool_birth, gore._clock, 0.001)
	gore.clear()
	assert_eq(gore._mm.visible_instance_count, 0)
	assert_eq(gore._mm.instance_count, reserved)
	assert_false(gore._in_wet_pool(Vector3.ZERO))
	gore.new_frame()


func test_snow_restarts_only_after_the_newest_print_fades() -> void:
	var snow: SnowFootprints = SnowFootprints.new()
	snow.max_prints = 4
	snow.life = 2.0
	add_child_autofree(snow)
	snow.set_process(false)
	snow._scan = 999.0
	assert_eq(snow._mm.visible_instance_count, 0)
	for i: int in 7:
		snow.place(Vector3(i, 0, 0), 0.0, SnowFootprints.KIND_TIRE)
		assert_eq(snow._mm.visible_instance_count, mini(i + 1, 4))
	snow._process(1.9)
	assert_eq(snow._mm.visible_instance_count, 4)
	snow.place(Vector3.ZERO, 0.0, SnowFootprints.KIND_TIRE)
	snow._process(0.2)
	assert_eq(snow._mm.visible_instance_count, 4)
	snow._process(2.0)
	assert_eq(snow._mm.visible_instance_count, 0)
	snow.place(Vector3.ZERO, 0.0, SnowFootprints.KIND_TIRE)
	assert_eq(snow._mm.visible_instance_count, 1)
	assert_eq(snow.made, 9)


func test_idle_flash_pool_wakes_releases_lights_and_sleeps_again() -> void:
	var pool: FlashPool = FlashPool.new()
	pool.setup(Effects.vfx["flash"], 1)
	add_child_autofree(pool)
	assert_false(pool.is_processing())
	for i: int in 2:
		pool.fire(Vector3.ZERO, Vector3.FORWARD, "rifle", false, 1.0, {"flash_lights": 1, "smoke": false})
		assert_true(pool.is_processing())
		assert_eq(pool.live_count(), 1)
		pool._process(2.0)
		assert_false(pool.is_processing())
		assert_eq(pool.live_count(), 0)
		assert_eq(pool.live_lights(), 0)


func test_warmup_uses_disposable_views_without_exposing_the_real_buffers() -> void:
	var map: Node3D = Node3D.new()
	var snow: SnowFootprints = SnowFootprints.new()
	snow.name = "SnowFootprints"
	map.add_child(snow)
	add_child_autofree(map)
	var warm: RenderWarm = RenderWarm.new()
	var before: int = Effects.gore._mm.visible_instance_count
	var count: int = HitchWarm.warm_pools(map, warm)
	assert_eq(warm.get_child_count(), count)
	assert_gte(count, 3)
	assert_eq(Effects.gore._mm.visible_instance_count, before)
	assert_eq(snow._mm.visible_instance_count, 0)
	for item: MultiMeshInstance3D in warm.get_children():
		assert_eq(item.multimesh.instance_count, 1)
		assert_ne(item.multimesh, snow._mm)
		assert_ne(item.multimesh, Effects.gore._mm)
	warm.free()
