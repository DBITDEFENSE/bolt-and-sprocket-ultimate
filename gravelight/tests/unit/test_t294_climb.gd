extends GutTest
## T-294: the movement perks climb. Without one a human still stops at movement.json climb_max_h (2.0 m); Marathon
## Malt (3.0 m) and Skyhook Sekt (3.5 m, the higher one counts) climb walls and go over thin fences, but never into a
## shut zone and never over the map's own edge. A world of its own (SubViewport, own_world_3d: no navmesh left over
## from other tests), far from the origin so no stray zone volume overlaps; the body is a player in bot mode with
## pk_test on, as in test_parkour.

const DT: float = 1.0 / 60.0
const ZA: StringName = &"T294_NEAR"
const ZB: StringName = &"T294_FAR"
const O: Vector3 = Vector3(500, 0, 500)

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _mi: MoveIntent
var _zones_were: Dictionary


func before_each() -> void:
	GameState.gravity_scale = 1.0
	_zones_were = GameState.open_zones.duplicate()
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(-30, -1, -10), Vector3(30, 0, 30), 1)                 # the floor
	_box(Vector3(-12, 0, 10), Vector3(-8, 3.0, 14), 1)                 # lane x -10: a 3 m block (a wall with a top)
	_box(Vector3(-3, 0, 10), Vector3(3, 1.25, 10.1), 1)                # lane x 0: a thin yard fence, world to its rails,
	_box(Vector3(-3, 1.25, 10), Vector3(3, 2.3, 10.1), 1 << 10)        #   the map-edge layer above to 2.3 m (as Map 0's)
	_box(Vector3(7, 0, 10), Vector3(13, 2.3, 10.1), 1 << 10)           # lane x 10: a boundary fence, edge layer only
	_box(Vector3(17, 0, 10), Vector3(23, 3.4, 14), 1)                  # lane x 20: a 3.4 m block
	_zone(ZA, Vector3(0, 0, 0), Vector3(60, 6, 19.9))                  # z -10 .. 9.95
	_zone(ZB, Vector3(0, 0, 20.1), Vector3(60, 6, 19.8))               # z 10.2 .. 30
	GameState.open_zones[ZA] = true
	GameState.open_zones[ZB] = true
	_p = Player.new()
	_p.bot_driven = true
	_p.pk_test = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mi = MoveIntent.new()
	PerkManager.remove(_p.player_id, &"marathon_malt")
	PerkManager.remove(_p.player_id, &"skyhook_sekt")
	await _frames(3)


func after_each() -> void:
	if is_instance_valid(_p):
		PerkManager.remove(_p.player_id, &"marathon_malt")
		PerkManager.remove(_p.player_id, &"skyhook_sekt")
	GameState.open_zones = _zones_were
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(a: Vector3, b: Vector3, layer: int) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = O + (a + b) * 0.5


func _zone(id: StringName, centre_xz: Vector3, size: Vector3) -> void:
	var zv: ZoneVolume = ZoneVolume.new()
	zv.zone_id = id
	zv.size = size
	_host.add_child(zv)
	zv.global_position = O + Vector3(centre_xz.x, -0.2, centre_xz.z)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_p.drive_bot(DT, _mi)
		_mi.jump_pressed = false
		_mi.crouch_pressed = false


## Stand in `lane` (x) facing +z 0.6 m short of the faces at z 10, and press jump once.
func _jump_at(lane: float) -> void:
	_p.global_position = O + Vector3(lane, 0.02, 9.4)
	_p.velocity = Vector3.ZERO
	_p.rotation.y = PI
	_mi.clear()
	await _tick(10)
	_mi.jump_pressed = true
	await _tick()


func test_the_perks_carry_the_heights_and_the_higher_one_counts() -> void:
	var M: Dictionary = (GLData.table("movement") as Dictionary).get("mantle", {})
	var mm: float = float((PerkManager.effects_for(&"marathon_malt", 1) as Dictionary).get("climb_max_h", 0.0))
	var sk: float = float((PerkManager.effects_for(&"skyhook_sekt", 1) as Dictionary).get("climb_max_h", 0.0))
	assert_gt(mm, float(M.get("climb_max_h", 2.0)), "Marathon Malt climbs above the plain human climb")
	assert_gt(sk, mm, "Skyhook Sekt climbs higher still")
	assert_eq(_p.perk_climb_h(), 0.0, "no perk, no perk climb")
	PerkManager.grant(_p.player_id, &"skyhook_sekt", true)
	PerkManager.grant(_p.player_id, &"marathon_malt", true)    # bought last: stat() would take its 3.0
	assert_almost_eq(_p.perk_climb_h(), sk, 0.001, "the higher of the two, whatever the order")
	assert_string_contains(str(PerkManager.perk_data(&"marathon_malt").get("desc", "")), "climb")
	assert_string_contains(str(PerkManager.perk_data(&"skyhook_sekt").get("desc", "")), "climb")


func test_without_a_perk_a_3_m_wall_is_not_climbed() -> void:
	await _jump_at(-10.0)
	assert_false(_p.mantling, "2 m is the most a human climbs without a movement perk")


func test_marathon_malt_climbs_a_3_m_wall() -> void:
	PerkManager.grant(_p.player_id, &"marathon_malt", true)
	await _jump_at(-10.0)
	assert_true(_p.mantling, "climbing the 3 m wall")
	await _tick(120)
	assert_false(_p.mantling, "the climb ended")
	assert_almost_eq(_p.global_position.y, 3.0, 0.1, "standing on top")


func test_marathon_malt_does_not_reach_3_4_m_but_skyhook_does() -> void:
	PerkManager.grant(_p.player_id, &"marathon_malt", true)
	await _jump_at(20.0)
	assert_false(_p.mantling, "3.4 m is over Marathon Malt's 3 m")
	await _tick(60)
	PerkManager.grant(_p.player_id, &"skyhook_sekt", true)
	await _jump_at(20.0)
	assert_true(_p.mantling, "Skyhook climbs it")
	await _tick(120)
	assert_almost_eq(_p.global_position.y, 3.4, 0.1, "on top")


func test_a_perk_goes_over_a_thin_fence_into_an_open_zone() -> void:
	await _jump_at(0.0)
	assert_false(_p.mantling, "no perk: the 2.3 m fence stops you")
	await _tick(60)
	PerkManager.grant(_p.player_id, &"marathon_malt", true)
	await _jump_at(0.0)
	assert_true(_p.mantling, "over the fence")
	assert_true(bool(_p.get("_mantle_vault")), "a thin top is gone over, not stood on")
	await _tick(120)
	assert_false(_p.mantling)
	assert_gt(_p.global_position.z, O.z + 10.3, "down on the far side")
	assert_lt(_p.global_position.y, O.y + 0.3, "on the floor")
	assert_eq(ZoneVolume.zone_at(get_tree(), _p.global_position + Vector3.UP * 0.2), ZB)


func test_never_over_a_fence_into_a_shut_zone() -> void:
	GameState.open_zones.erase(ZB)
	PerkManager.grant(_p.player_id, &"skyhook_sekt", true)
	await _jump_at(0.0)
	assert_false(_p.mantling, "the far side is a shut zone: a paid door is never skipped")
	await _tick(30)
	assert_lt(_p.global_position.z, O.z + 10.0, "still on the near side")


func test_never_over_the_maps_edge() -> void:
	PerkManager.grant(_p.player_id, &"skyhook_sekt", true)
	await _jump_at(10.0)
	assert_false(_p.mantling, "a boundary fence (edge layer only) is never climbed")


func test_bots_never_climb_tall() -> void:
	PerkManager.grant(_p.player_id, &"skyhook_sekt", true)
	_p.pk_test = false
	await _jump_at(-10.0)
	assert_false(_p.mantling, "a bot keeps the old mantle")
