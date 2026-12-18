extends GutTest
const Budget := preload("res://gravelight/net/snapshot_budget.gd")


func _row(id: int, pos: Vector3, flag: int = 0) -> Array:
	var raw := PackedByteArray()
	raw.resize(Budget.RECORD)
	raw[0] = id
	raw.encode_float(1, pos.x)
	raw.encode_float(5, pos.y)
	raw.encode_float(9, pos.z)
	raw.encode_u32(15, flag)
	return [id, pos, raw, flag]


func test_world_packet_round_trips_and_caps_decode_size() -> void:
	var d := {"r":[2,30,1], "f":{&"metadata":"payload".repeat(500), &"a":true}}
	var packet := Budget.pack_world(d)
	assert_lt(var_to_bytes(packet).size(), var_to_bytes(d).size())
	assert_eq(Budget.unpack_world(packet), d)
	assert_eq(Budget.unpack_world({"packed":PackedByteArray([1]), "length":Budget.WORLD_MAX + 1}), {})
	assert_eq(Budget.unpack_world({"r":[1]}), {"r":[1]})


func test_joined_snapshots_keep_small_and_classic_packets_compatible() -> void:
	var d := {"r":[2,30,1], "f":{}}
	assert_eq(Budget.pack_world(d,true), d)
	for i in 240:
		d.f[StringName("district_barrier_%03d"%i)] = [i, i%5, i%7 == 0]
	var old := Budget.pack_world(d)
	var joined := Budget.pack_world(d,true)
	assert_false(old.has("z"))
	assert_true(joined.has("z"))
	assert_lt(var_to_bytes(joined).size(),var_to_bytes(old).size())
	assert_eq(Budget.unpack_world(old),d)
	assert_eq(Budget.unpack_world(joined),d)


func test_late_duplicate_load_report_never_resyncs_an_active_player() -> void:
	var session := NetMatch.new()
	session.on_client_loaded(2)
	session.begun = true
	session.on_client_loaded(2)
	assert_eq(session._loaded.size(), 1)
	session.free()


func test_metadata_is_preserved_without_triggering_boolean_listeners() -> void:
	var key := &"test_snapshot_meta"
	watch_signals(GLBus)
	NetMatch.apply_snapshot_flag(key, [1, Vector3(1,2,3), "text"])
	assert_eq(GameState.flags[key][2], "text")
	assert_signal_not_emitted(GLBus, "flag_changed")
	GameState.flags.erase(key)


func test_send_stationary_stop_then_skip_and_refresh_after_packet_loss() -> void:
	var b := Budget.new()
	var rows := [_row(1, Vector3.ZERO)]
	for i in 12:
		b.begin(PackedInt32Array([2]))
		var packet := b.select_for(2, Vector3.ZERO, Vector3.FORWARD, rows, i)
		assert_eq(packet.size(), 1 if i in [0,1,9] else 0, str(i))
	b.forget(1)
	assert_eq(b.select_for(2, Vector3.ZERO, Vector3.FORWARD, rows, 13).size(), 1)


func test_close_and_visible_get_priority_and_events_bypass_cadence() -> void:
	var b := Budget.new()
	for i in 2:
		b.begin(PackedInt32Array([2,3]))
		var rows := [_row(7, Vector3(0.001 * i,0,-20))]
		assert_eq(b.select_for(2, Vector3.ZERO, Vector3.FORWARD, rows, i).size(), 1)
		assert_eq(b.select_for(3, Vector3.ZERO, Vector3.BACK, rows, i).size(), 1 - i)
	var changed := [_row(7, Vector3(0,0,-20), 3)]
	assert_eq(b.select_for(3, Vector3.ZERO, Vector3.BACK, changed, 3).size(), 1)
	assert_eq(Budget.interval(Vector3(0,0,5), Vector3.FORWARD), 1)


func test_large_batches_fit_budget_without_losing_last_record() -> void:
	var rows := []
	for i in 150:
		rows.append(_row(i, Vector3(i, 0, 0)))
	var packets := Budget.new().select_for(2, Vector3.ZERO, Vector3.FORWARD, rows, 8)
	var seen := 0
	for p in packets:
		assert_lte(p.size(), Budget.PAYLOAD)
		assert_eq(p.size(), 5 + Budget.RECORD * p[4])
		assert_eq(p.decode_u32(0), 8)
		seen += p[4]
	assert_eq(seen, 150)


func test_inn_limits_only_reduce_medium_shadow_submissions() -> void:
	var lamps := ShadowBudget.map_limit(&"map00_crossroads", "medium", false)
	assert_lt(lamps[0], ShadowBudget.row("medium")[0])
	assert_gte(lamps[0], ShadowBudget.row("low")[0])
	var sun := ShadowBudget.map_limit(&"map00_crossroads", "medium", true)
	assert_lt(sun[1], ShadowBudget.sun_row("medium")[1])
	for q: String in ["low", "high", "ultra"]:
		assert_eq(ShadowBudget.map_limit(&"map00_crossroads", q, true), ShadowBudget.sun_row(q))
	assert_eq(ShadowBudget.map_limit(&"map01_kaltenbrunn", "medium", false), ShadowBudget.row("medium"))


func test_pool_activation_spreads_quarter_rate_animation_work() -> void:
	var z := Zombie.new()
	add_child_autofree(z)
	var bins := [0, 0, 0, 0]
	for i in 24:
		z.net_id = i
		z._reset_presentation()
		bins[z._anim_skip] += 1
		assert_eq(z._anim_elapsed, 0.0)
	assert_eq(bins, [6, 6, 6, 6])
