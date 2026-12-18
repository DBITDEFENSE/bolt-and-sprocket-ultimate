extends GutTest
## Host-side bot decisions use the boss's actual timed exposure and attack geometry.
const Combat := preload("res://gravelight/world/bell_combat.gd")


class Pilot extends Player:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED


class Guardian extends Zombie:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED


class FloorBrain extends BotBrain:
	var blocked := false
	var right_wall := false

	func step_spot(want: Vector3, _snap_m: float = 1.5, _dy: float = 1.2) -> Vector3:
		return Vector3.INF if blocked or (right_wall and want.x > 0) else want

	func in_danger(_at: Vector3) -> bool:
		return false


func _duel(stage: int) -> Combat:
	var z := Guardian.new()
	add_child_autofree(z)
	z.state = Zombie.State.CHASE
	z.set_meta(&"bell_stage", stage)
	var duel := Combat.new()
	duel.name = "BellCombat"
	z.add_child(duel)
	duel.actor = z
	duel.stage = stage
	duel._cfg = GLData.load_json("res://data/gravelight/bell_guardians.json").guardians[stage].combat
	duel._attack = duel._cfg.phases[0]
	duel.weak_limb = StringName(duel._cfg.weak_limb)
	duel._weak = Hitbox.new()
	duel._weak.setup(z, duel.weak_limb, Vector3.ONE * 0.25)
	z.add_child(duel._weak)
	duel.live = true
	duel.state = &"tell"
	return duel


func _actions() -> BotActions:
	var b := FloorBrain.new()
	autofree(b)
	b.player = Pilot.new()
	b.player.is_local = false
	add_child_autofree(b.player)
	var actions := BotActions.new()
	actions.setup(b)
	return actions


func test_only_live_weak_windows_change_aim() -> void:
	for stage in 3:
		var duel := _duel(stage)
		var z := duel.actor
		for state: StringName in [&"hunt", &"tell", &"strike", &"open"]:
			duel.state = state
			if state in [&"tell", &"open"]:
				assert_eq(BotAim.bell_socket(z), duel._weak, "%s in %s" % [duel.weak_limb, state])
			else:
				assert_null(BotAim.bell_socket(z))
		duel._weak.collision_layer = 0
		assert_null(BotAim.bell_socket(z), "collision removed")
		duel._weak.collision_layer = Hitbox.LAYER_HITBOX
		z.remove_meta(&"bell_stage")
		assert_null(BotAim.bell_socket(z), "pooled actor no longer guarding a bell")


func test_arrival_is_not_a_target() -> void:
	var z := _duel(1).actor
	z.visible = false
	assert_false(BotPerception.targetable(z))
	z.visible = true
	assert_true(BotPerception.targetable(z))


func test_both_lanes_and_dry_gap_have_reachable_dodges() -> void:
	var actions := _actions()
	var at := Vector3.FORWARD * 3.0
	for stage in 3:
		var duel := _duel(stage)
		if stage == Combat.Bell.TOLL:
			duel.direction = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(65.0))
		assert_true(duel.hazard(at))
		var dest := actions._bell_step(duel, at, duel.dodge_from(at))
		assert_true(dest.is_finite())
		assert_false(duel.hazard(dest), "stage %d destination clears the actual strike" % stage)
		assert_eq(duel.dodge_from(at + Vector3.UP * 9.0), Vector3.ZERO, "other storey")


func test_blocked_side_uses_other_exit_or_falls_back_to_combat() -> void:
	var actions := _actions()
	var floor_brain := actions.brain as FloorBrain
	var duel := _duel(1)
	var at := Vector3.FORWARD * 3.0
	floor_brain.right_wall = true
	var dest := actions._bell_step(duel, at, duel.dodge_from(at))
	assert_lt(dest.x, 0.0)
	assert_false(duel.hazard(dest))
	floor_brain.blocked = true
	assert_eq(actions._bell_step(duel, at, duel.dodge_from(at)), Vector3.INF)
