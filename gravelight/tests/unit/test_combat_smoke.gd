extends GutTest


func test_shared_limit_stops_real_particles_and_releases_pool_slots() -> void:
	var old := Effects.smoke_budget
	var quality: Variant = GLSettings.values.get("vfx_quality", "high")
	GLSettings.values["vfx_quality"] = "high"
	var budget := preload("res://gravelight/world/vfx/smoke_budget.gd").new()
	Effects.smoke_budget = budget
	var source := Node3D.new()
	add_child_autofree(source)
	var plumes: Array[GPUParticles3D] = []
	for i in 24:
		Props.smoke(source, Vector3.RIGHT*i, 0.3, 1.5, 74)
		plumes.append(source.get_child(-1))
	assert_eq(budget.active.size(), 10)
	assert_eq(budget.waiting.size(), 14)
	var p := plumes[-1]
	assert_lte(p.amount, 24)
	assert_lte(p.lifetime, 3.0)
	var mat := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	assert_eq(mat.distance_fade_mode, BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA)
	assert_gte(mat.distance_fade_min_distance, 16.0)
	var stopped := plumes[0]
	budget.stop(stopped)
	Effects.explosion(Vector3.UP, 4.5, "shell")
	var blast := Effects.blast._em[int(Effects.blast.last.slot)].Smoke as GPUParticles3D
	assert_true(budget.active.has(blast))
	assert_lte(blast.lifetime, 2.5)
	assert_lte(blast.amount, 18)
	Effects.muzzle_smoke(Vector3.UP, Vector3.FORWARD)
	var muzzle := budget.active.back() as CPUParticles3D
	assert_not_null(muzzle)
	var total := 0
	for emitter: Node3D in plumes + [blast, muzzle]:
		if emitter.emitting:
			total += 1
	assert_lte(total, 10, "active plumes, blast and muzzle combined")
	budget.tick(4.0, 5)
	assert_false(blast.emitting)
	assert_false(muzzle.emitting)
	assert_eq(budget.active.size(), 5)
	budget.tick(0.0, 8)
	assert_eq(budget.active.size(), 8)
	assert_false(stopped.emitting)
	source.free()
	budget.tick(0.0, 10)
	assert_true(budget.active.is_empty())
	assert_true(budget.waiting.is_empty())
	Effects.blast.clear()
	Effects.smoke_budget = old
	GLSettings.values["vfx_quality"] = quality


func test_damage_trails_survive_contrail_displacement() -> void:
	var old := Effects.smoke_budget
	var budget := preload("res://gravelight/world/vfx/smoke_budget.gd").new()
	Effects.smoke_budget = budget
	budget.limit = 5
	var model := Ho229Model.new()
	model._emit("Left", "", "smoke", true)
	model._emit("Right", "", "smoke_dark", true)
	model._emit("Tip", "", "vapour", true)
	var tip := model._fx.Tip as GPUParticles3D
	assert_true(budget.active.has(tip))
	assert_lte(tip.amount, 48)
	assert_lte(tip.lifetime, 0.5)
	for i in 8:
		model._emit("Start%d" % i, "", "start", true)
	model._emit("Tip", "", "vapour", true)
	assert_eq(budget.active.size(), 5)
	assert_false(tip.emitting)
	assert_true(budget.waiting.has(tip))
	for side in ["Left", "Right"]:
		var damage := model._fx[side] as GPUParticles3D
		assert_true(damage.emitting)
		assert_true(damage.visible)
		assert_true(budget.active.has(damage))
		var mat := (damage.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		assert_lte(mat.distance_fade_max_distance, 5.0, "visible to the chase camera")
	model._emit("Tip", "", "vapour", false)
	assert_false(budget.waiting.has(tip))
	model._fx_off(["Left", "Right"])
	assert_eq(budget.active.size(), 3)
	model.free()
	Effects.smoke_budget = old


func test_warning_cancellation_and_horde_use_current_room_density() -> void:
	var env := Environment.new()
	env.fog_density = 0.013
	env.volumetric_fog_density = 0.016
	var zones := LookZones.new()
	zones.setup(env, LookGrade.data("map00_crossroads").zones, null)
	var outside := zones.read_env()
	var dir := ZombieDirector.new()
	dir.puppet_mode = true
	dir._env = env
	dir._fog = zones.combat
	dir.terror = ZombieTerror.new()
	dir.terror._in_horde = true
	dir.update_combat_fog(0.0)
	assert_almost_eq(env.fog_density, 0.0143, 0.00001)
	for i in 3:
		dir._on_special_warning(&"bellringer")
		zones._write(zones.target("ore_line", outside))
		assert_almost_eq(env.fog_density, 0.00625, 0.00001, "no stacked horde boost")
		assert_almost_eq(env.volumetric_fog_density, 0.0075, 0.00001)
		dir.terror._in_horde = false
		if i == 0:
			dir._on_round_started(5, false)
		else:
			dir._on_round_ended(5)
		assert_false(dir._special_fx)
		assert_almost_eq(env.fog_density, 0.005, 0.00001)
		zones._write(outside)
		assert_almost_eq(env.fog_density, 0.013, 0.00001)
		assert_almost_eq(env.volumetric_fog_density, 0.016, 0.00001)
	dir.terror.free()
	dir.free()
	zones.free()


func test_combat_fog_cap_and_flight_depth() -> void:
	var env := Environment.new()
	env.fog_density = 0.022
	env.volumetric_fog_density = 0.03
	var fog := preload("res://gravelight/world/look/combat_fog.gd").new()
	fog.transition(self, env, Vector2(3,3), 0)
	assert_almost_eq(env.fog_density, 0.025, 0.00001)
	assert_almost_eq(env.volumetric_fog_density, 0.032, 0.00001)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	fog.transition(self, env, Vector2.ONE, 0)
	assert_eq(env.fog_density, 1.0)


func test_canceled_practice_round_never_warns() -> void:
	var phase := GameState.phase
	var egg := GameState.egg_mode
	GameState.phase = GameState.Phase.PLAYING
	var rounds := preload("res://gravelight/autoload/round_manager.gd").new()
	rounds._cfg = GLData.table("rounds")
	rounds.state = rounds.State.BREAK
	rounds.next_special = rounds.current_round + 1
	rounds.break_left = 2.0
	for mode: String in ["none", "sparse", "off"]:
		GameState.egg_mode = mode
		rounds._process(0.01)
		assert_eq(rounds._warned, mode == "off", mode)
	rounds.free()
	GameState.egg_mode = egg
	GameState.phase = phase
