extends GutTest
## UPDATE 27 section 9 (T-369): the airship TOTENVOGEL's rules (TotenvogelRules over bosses/totenvogel.json): the
## parts and their armour by phase, health by player count, the phase ends and the fail-safes, the path (inside the
## play space, continuous, away from the runway), the fall, the schedule, the boarding window, the reward plan.

const R := preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")


func _c() -> Dictionary:
	return GLData.table("bosses/totenvogel")


func _jw() -> Dictionary:
	return GLData.table("jet_weapons")


# ------------------------------------------------------------------ the parts

func test_parts_counts_and_positions() -> void:
	assert_eq(R.count(&"flak"), 6, "six flak turrets")
	assert_eq(R.count(&"engine"), 4, "four engine pods")
	assert_eq(R.count(&"gas_cell"), 5, "five gas cells")
	assert_eq(R.count(&"gondola"), 1, "one gondola")
	var len_half: float = float(R.sec("ship")["length_m"]) * 0.5
	for k: StringName in R.KINDS:
		var at: Array = R.part_cfg(k).get("at", [])
		assert_eq(at.size(), R.count(k), "%s: one position per part" % k)
		for i: int in at.size():
			assert_true(absf(R.part_at(k, i).z) <= len_half + 2.0, "%s %d lies on the hull" % [k, i])


func test_health_by_player_count() -> void:
	var solo: float = float(R.cfg().get("hp_solo_mult", 1.0))
	assert_almost_eq(R.part_hp(&"flak", 1), 1200.0 * solo, 0.01, "one human: the solo row")
	assert_almost_eq(R.part_hp(&"flak", 0), 1200.0 * solo, 0.01, "no human (bots alone): the solo row too")
	assert_lt(solo, 1.0, "the solo row is lighter than the base (T-369's second round)")
	assert_almost_eq(R.part_hp(&"flak", 2), 1800.0, 0.01, "two humans: x1.5")
	assert_almost_eq(R.part_hp(&"gondola", 4), 5200.0 * 2.5, 0.01, "four humans: x2.5")


func test_one_pilot_weapon_budget() -> void:
	var irr: float = float(_jw()["missile"]["target_damage"])
	var hagel: float = float(_jw()["rocket"]["target_damage"])
	var cannon: float = float(GLData.table("jet")["cannon"]["demon_damage"])
	var bomb_min: float = float(GLData.table("jet")["bombs"]["damage_min"])
	assert_true(R.damage(&"flak", 1, irr, &"missile", false) >= R.part_hp(&"flak", 1), "one Irrlicht kills a turret")
	# (T-369 second round: the solo row x0.6 lets one Irrlicht take an engine; two humans need two)
	assert_true(R.damage(&"engine", 2, irr, &"missile", false) >= R.part_hp(&"engine", 1), "one Irrlicht kills an engine (one pilot)")
	assert_true(R.damage(&"engine", 2, irr, &"missile", false) < R.part_hp(&"engine", 2), "... not with two pilots")
	assert_true(R.damage(&"engine", 2, hagel, &"rocket", false) * 8.0 >= R.part_hp(&"engine", 1), "eight Hagel kill an engine")
	assert_true(R.damage(&"gas_cell", 3, bomb_min, &"bomb", false) >= R.part_hp(&"gas_cell", 1), "one bomb kills a gas cell")
	var rounds_cell: float = R.part_hp(&"gas_cell", 1) / R.damage(&"gas_cell", 3, cannon, &"cannon", false)
	var rpm: float = float(GLData.table("jet")["cannon"]["rpm"])
	assert_between(rounds_cell / (rpm / 60.0), 0.6, 3.5, "a cell is about 1 to 3 s of cannon (%.1f s of hits)" % (rounds_cell / (rpm / 60.0)))
	# a sortie (4 Irrlicht, 24 Hagel) holds the engines with the cannon to spare
	var eng_total: float = R.part_hp(&"engine", 1) * 4.0
	var load_dmg: float = irr * 4.0 + hagel * 24.0
	assert_true(load_dmg >= eng_total * 0.95, "one sortie's rockets nearly take all four pods (%.0f of %.0f)" % [load_dmg, eng_total])


func test_armour_by_phase() -> void:
	assert_almost_eq(R.armour(&"engine", 1), 0.25, 0.001, "the pods are armoured in phase 1")
	assert_almost_eq(R.armour(&"engine", 0), 0.25, 0.001, "... and during the arrival")
	assert_almost_eq(R.armour(&"engine", 2), 1.0, 0.001, "their shutters open in phase 2")
	assert_true(R.armour(&"gondola", 3) < 0.1, "the gondola is armoured until the fall")
	assert_almost_eq(R.armour(&"gondola", 4), 1.0, 0.001, "and open in it")
	assert_false(R.exposed(&"gas_cell", 2), "the gas cells are hidden under the armour until phase 3")
	assert_true(R.exposed(&"gas_cell", 3), "... and a target from phase 3")
	assert_eq(R.damage(&"gas_cell", 2, 5000.0, &"bomb", false), 0.0, "a hidden cell takes nothing")
	assert_false(R.exposed(&"flak", R.DOWN), "nothing is a target once it is down")


func test_beam_and_kind_mult() -> void:
	var d: float = R.damage(&"flak", 1, 100.0, &"cannon", false)
	assert_almost_eq(R.damage(&"flak", 1, 100.0, &"cannon", true), d * 1.25, 0.001, "a part in a searchlight's beam takes 25 % more")
	assert_almost_eq(R.kind_mult(&"gas_cell", &"bomb"), 2.0, 0.001, "bombs count double on the cells")
	assert_almost_eq(R.kind_mult(&"engine", &"bomb"), 1.0, 0.001, "and plain on the rest")


# ------------------------------------------------------------------ phases and fail-safes

func test_phase_ends() -> void:
	assert_false(R.phase_done(1, {&"flak": 3}), "three turrets is not enough")
	assert_true(R.phase_done(1, {&"flak": 4}), "four of six end the escort")
	assert_false(R.phase_done(2, {&"engine": 3}), "three pods")
	assert_true(R.phase_done(2, {&"engine": 4}), "all four end phase 2")
	assert_true(R.phase_done(3, {&"gas_cell": 5}), "all five cells end the spine")
	assert_true(R.phase_done(4, {&"gondola": 1}), "the gondola ends the fall")
	assert_false(R.phase_done(0, {&"flak": 6}), "the arrival is not a phase to win")
	assert_eq(R.next_phase(4), R.DOWN)


func test_failsafes() -> void:
	assert_false(R.failsafe_due(1, 149.0, 0), "phase 1: not before 150 s")
	assert_true(R.failsafe_due(1, 150.0, 0), "phase 1: the first turret overheats at 150 s")
	assert_false(R.failsafe_due(1, 152.0, 1), "the next 3 s later")
	assert_true(R.failsafe_due(1, 153.0, 1), "...")
	assert_true(R.failsafe_due(2, 180.0, 0) and not R.failsafe_due(2, 199.0, 1) and R.failsafe_due(2, 200.0, 1), "phase 2: a pod at 180 s, then every 20 s")
	assert_true(R.failsafe_due(3, 200.0, 0) and R.failsafe_due(3, 225.0, 1), "phase 3: a cell at 200 s, then every 25 s")
	assert_false(R.failsafe_due(4, 9999.0, 0), "the fall has no fail-safe: it ends by itself")
	assert_eq(R.failsafe_kind(2), &"engine")
	assert_true(R.stall_due(240.0) and not R.stall_due(239.0), "nothing destroyed for 240 s: the fail-safe fires")
	# the worst case ends long before the leave timer
	var worst: float = 0.0
	for p: int in [1, 2, 3]:
		var pc: Dictionary = R.phase_cfg(p)
		worst += float(pc["failsafe_s"]) + float(pc["failsafe_every_s"]) * float(int(pc["end_dead"]) - 1)
	worst += float(R.sec("fall")["seconds"]) + R.arrive_len() / float(R.sec("path")["arrive_speed"])
	assert_true(worst < float(_c()["failsafe_seconds"]), "the fail-safes end it (%.0f s) before the leave timer (%.0f s)" % [worst, float(_c()["failsafe_seconds"])])


func test_speed_by_engines() -> void:
	assert_almost_eq(R.speed(0, 1), 14.0, 0.001, "14 m/s")
	assert_almost_eq(R.speed(1, 2), 10.5, 0.001, "each dead engine takes a quarter")
	assert_almost_eq(R.speed(4, 2), 3.0, 0.001, "never stopped dead")
	assert_almost_eq(R.speed(4, 3), 3.0, 0.001, "the spine: a 3 m/s drift")
	assert_almost_eq(R.cruise_height(1), 320.0, 0.001)
	assert_almost_eq(R.cruise_height(3), 220.0, 0.001, "it sinks to 220 m for the spine")
	assert_almost_eq(R.sunk_height(320.0, 220.0, 10.0), 280.0, 0.001, "at 4 m/s")
	assert_almost_eq(R.sunk_height(320.0, 220.0, 100.0), 220.0, 0.001, "and stops there")


# ------------------------------------------------------------------ the path

func test_path_continuous() -> void:
	var ll: float = R.loop_len()
	var prev: Vector3 = R.loop_point(0.0)[0]
	var n: int = 400
	for i: int in range(1, n + 1):
		var p: Vector3 = R.loop_point(ll * float(i) / float(n))[0]
		assert_true(p.distance_to(prev) < ll / float(n) * 1.2, "the loop has no jump at %d" % i)
		prev = p
	assert_true(R.loop_point(ll)[0].distance_to(R.loop_point(0.0)[0]) < 0.01, "the loop closes")
	# the arrival joins the loop
	var al: float = R.arrive_len()
	var a: Vector3 = R.path_point(al - 0.01)[0]
	var b: Vector3 = R.path_point(al + 0.01)[0]
	assert_true(Vector2(a.x - b.x, a.z - b.z).length() < 0.1, "the arrival joins the loop")
	assert_true(absf(a.y - b.y) < 0.1, "at the loop's height")


func test_path_inside_play_space() -> void:
	var bounds: Dictionary = GLData.table("jet")["bounds"]
	var cen: Vector2 = Vector2(float(bounds["center"][0]), float(bounds["center"][1]))
	var far: float = R.loop_max_dist(cen)
	assert_true(far <= float(bounds["warn_m"]) - 150.0, "the loop stays 150 m inside the warn ring (%.0f m out)" % far)
	assert_true(float(R.sec("path")["height"]) + 40.0 <= float(bounds["ceiling_soft"]) - 150.0, "room to fly over it under the ceiling")
	# it comes in from beyond the north-east edge
	var p0: Vector3 = R.path_point(0.0)[0]
	assert_true(Vector2(p0.x - cen.x, p0.y - cen.y).length() > 0.0 and p0.x > cen.x and p0.z < cen.y, "from the north-east")
	assert_true(Vector2(p0.x - cen.x, p0.z - cen.y).length() > float(bounds["warn_m"]), "from beyond the edge")


func test_fall_toward_the_field_never_the_runway() -> void:
	var crash: Vector3 = R.crash_point()
	var cabin := crash + R.fall_heading() * -float(R.sec("ship")["gondola_z"])
	var field := Rect2(-466, 5, 422, 72)
	assert_true(field.grow(-4.0).has_point(Vector2(cabin.x, cabin.z)), "gondola reachable inside perimeter")
	var floor_y := float(R.sec("fall")["land_y"]) + float(R.sec("ship")["gondola_y"]) - float(R.sec("ship")["gondola_h_m"]) * 0.5
	assert_almost_eq(floor_y, 0.0, 0.01, "gondola rests at ground level")
	var runway: Rect2 = Rect2(-400.0, 58.0, 340.0, 16.0)   # gen_map00_airfield.gd RUNWAY
	var hangars: Array[Rect2] = [Rect2(-84.0, 11.0, 24.0, 18.0), Rect2(-122.0, 11.0, 24.0, 18.0)]
	var half: float = float(R.sec("ship")["length_m"]) * 0.5
	var head: Vector3 = R.fall_heading()
	# the wreck's footprint: the axis from stern to bow along the final heading
	for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var p: Vector3 = crash + head * half * k
		assert_false(runway.grow(6.0).has_point(Vector2(p.x, p.z)), "the wreck is never on the runway (%.0f, %.0f)" % [p.x, p.z])
		for h: Rect2 in hangars:
			assert_false(h.grow(10.0).has_point(Vector2(p.x, p.z)), "nor on a hangar")
	assert_true(absf(head.dot(Vector3(1, 0, 0))) < 0.2, "the final heading crosses the strip's line (never lined up with its approach)")
	var p0: Vector3 = Vector3(400.0, 220.0, -300.0)
	var land_h: float = 9.0
	var a: Array = R.fall_point(p0, crash, land_h, 0.0)
	var z: Array = R.fall_point(p0, crash, land_h, 1.0)
	assert_true((a[0] as Vector3).distance_to(p0) < 0.01, "the fall starts where it is")
	assert_true(Vector2((z[0] as Vector3).x - crash.x, (z[0] as Vector3).z - crash.z).length() < 0.01 and absf((z[0] as Vector3).y - land_h) < 0.01, "and ends at the crash, on the ground")
	assert_true((z[1] as Vector3).dot(head) > 0.99, "on the final heading")
	var mid: Vector3 = R.fall_point(p0, crash, land_h, 0.5)[0]
	assert_almost_eq(mid.y, lerpf(220.0, land_h, 0.5), 0.01, "the height comes down evenly")


# ------------------------------------------------------------------ the schedule

func test_schedule() -> void:
	assert_false(R.due(20, false, 14), "never before the jet has flown")
	assert_false(R.due(13, true, 14), "not before round 14")
	assert_true(R.due(14, true, 14), "round 14 once the jet has flown")
	assert_true(R.due(17, true, 14), "a jet first flown later: the first round after")
	assert_eq(R.after_visit(14, false), 26, "then every 12 rounds")
	assert_eq(R.after_visit(14, true), 16, "a visit it left: back in 2")


# ------------------------------------------------------------------ boarding

func test_boarding_window() -> void:
	assert_false(R.boarding_open(1) or R.boarding_open(2) or R.boarding_open(4), "only in phase 3")
	assert_true(R.boarding_open(3), "the boarding window is the spine phase")
	var h: Vector3 = R.v3(R.sec("boarding")["hatch"])
	assert_true(R.in_hatch_ring(h + Vector3(3.0, 2.0, -4.0)), "inside the ring, over the hatch")
	assert_false(R.in_hatch_ring(h + Vector3(14.0, 2.0, 0.0)), "outside the ring")
	assert_false(R.in_hatch_ring(h + Vector3(0.0, 20.0, 0.0)), "too high over it")
	assert_false(R.in_hatch_ring(h + Vector3(0.0, -5.0, 0.0)), "under the deck")


# ------------------------------------------------------------------ the ground, the beam, the lead

func test_ground_wave_scaling() -> void:
	assert_eq(R.ground_wave(1), Vector2i(24, 2), "one player: 24 crew, 2 elites")
	assert_true(R.ground_wave(4).x > 24, "more players, more crew")


func test_beam_and_lead() -> void:
	assert_true(R.in_beam(Vector3.ZERO, Vector3.UP, Vector3(10.0, 400.0, 0.0), 4.0, 1500.0), "near the beam's axis")
	assert_false(R.in_beam(Vector3.ZERO, Vector3.UP, Vector3(100.0, 400.0, 0.0), 4.0, 1500.0), "well off it")
	assert_false(R.in_beam(Vector3.ZERO, Vector3.UP, Vector3(0.0, 2000.0, 0.0), 4.0, 1500.0), "out of its range")
	var lp: Vector3 = R.lead_point(Vector3.ZERO, Vector3(0, 0, -600), Vector3(50, 0, 0), 600.0)
	assert_almost_eq(lp.x, 50.0 * Vector3.ZERO.distance_to(lp) / 600.0, 1.0, "the lead is the target's travel in the shell's time")
	assert_almost_eq(R.by_level({"easy": 2, "assisted": 3, "direct": 4}, &"easy", 0.0), 2.0, 0.001)
	assert_eq(R.roll_count([4, 6], 0.0, 0), 4)
	assert_eq(R.roll_count([4, 6], 0.999, 0), 6)


# ------------------------------------------------------------------ rewards

func test_reward_plan() -> void:
	var air: Dictionary = R.reward_plan(&"air", [1, 2, 900], [1, 2])
	assert_true(bool(air["jet_upgrade"]) and int(air["missile_bonus"]) == 2, "the air kill: the jet upgrade (6 Irrlicht)")
	assert_almost_eq(float(air["turnaround_mult"]), 0.5, 0.001, "and the turnaround halved")
	assert_eq((air["tier_pids"] as Array).size(), 3, "a perk tier for every player (bots too)")
	assert_eq(str(air["medal"]), "medal_vogelfaenger", "the medal")
	assert_eq(air["medal_pids"], [1, 2], "for the humans")
	assert_eq(str(air["card"]), "card_totenvogel", "the calling card")
	assert_eq(str(air["archive"]), "ARC_TOTENVOGEL_LOG", "the Archive entry")
	var gnd: Dictionary = R.reward_plan(&"ground", [1, 2], [1, 2])
	assert_false(bool(gnd["jet_upgrade"]), "the ground wave: no jet upgrade")
	assert_eq(str(gnd["medal"]), "", "no medal")
	assert_eq((gnd["tier_pids"] as Array).size(), 2, "the perk tier")
	assert_eq(str(gnd["archive"]), "ARC_TOTENVOGEL_LOG", "and the Archive entry")
	assert_true(int((air["scrip"] as Dictionary)[1]) > int((gnd["scrip"] as Dictionary)[1]), "the air kill pays more")


func test_no_real_insignia_or_names_in_text() -> void:
	var banned: PackedStringArray = ["Luftwaffe", "Zeppelin", "LZ 1", "Hindenburg", "swastika", "Balkenkreuz", "Wehrmacht", "SS ", "Flak 36", "Flak 88"]
	var txt: String = JSON.stringify(_c())
	for b: String in banned:
		assert_false(txt.contains(b), "no real name or insignia: %s" % b)


# ------------------------------------------------------------------ the hub (T-369 widens it)

func test_hub_lets_a_flak_gunner_hit_targets() -> void:
	var hub: JetHub = JetHub.new()
	add_child_autofree(hub)
	var station: Node3D = Node3D.new()
	add_child_autofree(station)
	assert_false(hub.may_hit_targets(77), "a player on foot may not hit jet targets through the host")
	hub.set_gunner(77, station)
	assert_true(hub.may_hit_targets(77), "a player on the airfield's flak gun may (T-369)")
	assert_true(hub.is_gunner(77) and not hub.is_gunner(78), "only that player")
	hub.set_gunner(77, null)
	assert_false(hub.may_hit_targets(77), "off the gun: not any more")
	hub.set_gunner(79, station)
	station.free()
	assert_false(hub.may_hit_targets(79), "a gun that is gone counts for nothing")


func test_hub_turnaround_for_the_fight_and_the_upgrade() -> void:
	var hub: JetHub = JetHub.new()
	add_child_autofree(hub)
	var base: float = float(GLData.table("jet").get("turnaround_s", 20.0))
	assert_almost_eq(hub.turnaround_seconds(), base, 0.001, "jet.json's turnaround")
	hub.turnaround_s_override = R.f("encounter", "turnaround_s", 8.0)
	assert_almost_eq(hub.turnaround_seconds(), 8.0, 0.001, "the airship's fight: 8 s")
	hub.turnaround_s_override = -1.0
	hub.turnaround_mult = 0.5
	assert_almost_eq(hub.turnaround_seconds(), base * 0.5, 0.001, "the jet upgrade halves it")


func test_escort_is_one_narrow_call_capped_by_the_level() -> void:
	assert_eq(TotenvogelAttacks.escort(null, 3, Vector3.ZERO), 0, "no flight: no escort")
	var src: String = (load("res://gravelight/enemies/totenvogel/totenvogel_attacks.gd") as GDScript).source_code
	assert_true(src.contains("fl.spawn_demon(") and src.contains("demon_alive_cap()"), "the escort goes through the flight's own spawner and its cap")
	assert_false(src.contains("Nachtmahr.new("), "and never builds a demon itself")


func test_part_answers_remote_on_a_client_copy() -> void:
	var ship: TotenvogelShip = TotenvogelShip.new()
	ship.setup(null, 1, true)
	add_child_autofree(ship)
	var f0: TotenvogelPart = ship.part_of(&"flak", 0)
	assert_true(bool(f0.jet_target_info()["remote"]), "a client's copy is remote: its hits go to the host")
	assert_false(f0.take_hit(5000.0, 1, &"missile"), "and it never applies one itself")
	assert_false(f0.dead, "still standing")
	var host: TotenvogelShip = TotenvogelShip.new()
	host.setup(null, 1, false)
	add_child_autofree(host)
	var h0: TotenvogelPart = host.part_of(&"flak", 0)
	assert_false(bool(h0.jet_target_info()["remote"]), "the host's copy is not")
	assert_true(JetTargets.hit(h0, 5000.0, 1, &"missile"), "a hit through JetTargets.hit destroys it")
	assert_eq(int(host.dead[&"flak"]), 1, "counted")
	var c0: TotenvogelPart = host.part_of(&"gas_cell", 0)
	assert_false(c0.is_alive(), "a gas cell is hidden in phase 1 (not a target)")
	assert_false(JetTargets.all(get_tree()).has(c0), "and not in the target list")


func test_a_dead_engine_silences_its_side_s_turrets_for_a_while() -> void:
	var host: TotenvogelShip = TotenvogelShip.new()
	host.setup(null, 1, false)
	add_child_autofree(host)
	var e: TotenvogelPart = host.part_of(&"engine", 0)
	var side: float = signf(e.position.x)
	var same: Array = host.parts.filter(func(p: TotenvogelPart) -> bool: return p.kind == &"flak" and absf(p.position.x) >= 1.0 and signf(p.position.x) == side)
	var other: Array = host.parts.filter(func(p: TotenvogelPart) -> bool: return p.kind == &"flak" and absf(p.position.x) >= 1.0 and signf(p.position.x) != side)
	assert_gt(same.size(), 0, "turrets on the engine's side")
	host._kill(e, 1)
	for p: TotenvogelPart in same:
		assert_true(host.turret_quiet(p), "%s is without power after the engine on its side died" % p.name)
	for p: TotenvogelPart in other:
		assert_false(host.turret_quiet(p), "%s keeps its power" % p.name)
	host.t += float((R.sec("attacks").get("flak", {}) as Dictionary).get("engine_quiet_s", 15.0)) + 0.1
	for p: TotenvogelPart in same:
		assert_false(host.turret_quiet(p), "and has it back after engine_quiet_s")


func test_the_dev_launcher_entry_is_there_and_safe_without_a_map() -> void:
	# play_u27.gd's "Airship boss" button calls TotenvogelEncounter.dev_start(tree); with no Map 0 up it does nothing
	var names: Array = (load("res://gravelight/enemies/totenvogel/totenvogel_encounter.gd") as Script).get_script_method_list().map(func(m: Dictionary) -> String: return str(m["name"]))
	assert_has(names, "dev_start")
	assert_null(TotenvogelEncounter.dev_start(get_tree()))


func test_the_fight_s_drop_tanks_are_in_the_table_and_off_without_the_ship() -> void:
	var m: Variant = (load("res://gravelight/enemies/totenvogel/totenvogel_jet_mod.gd") as GDScript).new()
	assert_almost_eq(float(R.sec("encounter").get("fuel_burn_mult", 1.0)), 0.55, 0.001)
	assert_false(m._ship_up(), "no flight, no ship: the burn is the jet's own")
	m.free()


func test_easy_s_approach_speed_follows_the_wing_the_jet_has_left() -> void:
	# (found by the airship's fight: a hurt jet on Easy's approach at the whole wing's speed sank and went around)
	var c: FlightModel.Cfg = JetRules.cfg(GLData.table("jet"))
	var ec: Dictionary = (GLData.table("jet_assist").get("easy", {}) as Dictionary)
	var whole: JetRules.State = JetRules.State.new()
	var hurt: JetRules.State = JetRules.State.new()
	hurt.wing_loss_l = 0.4
	hurt.wing_loss_r = 0.4
	var v0: float = JetAssist.approach_speed(whole, c, ec, 1.0)
	var v1: float = JetAssist.approach_speed(hurt, c, ec, 1.0)
	assert_almost_eq(v0, FlightModel.stall_speed(1.0, c) * float(ec.get("approach_k", 1.3)), 0.01, "an undamaged jet: the old speed")
	assert_almost_eq(v1, v0 / sqrt(FlightModel.lift_mult(hurt, c)), 0.01, "a holed wing: the stall speed of what is left")
	assert_gt(v1, v0)


func test_an_opened_gas_cell_takes_the_irrlicht_and_more_of_the_cannon() -> void:
	var pc: Dictionary = R.part_cfg(&"gas_cell")
	assert_true(bool(pc.get("lock", false)), "the Irrlicht locks an opened cell")
	assert_false(R.exposed(&"gas_cell", 2), "... never a closed one (no target before phase 3)")
	assert_gt(R.kind_mult(&"gas_cell", &"cannon"), 1.0, "the cannon tears an opened cell faster")
	var solo: float = R.part_hp(&"gas_cell", 1)
	assert_true(1200.0 * R.kind_mult(&"gas_cell", &"missile") >= solo, "one Irrlicht bursts an opened cell for one pilot (%.0f hp)" % solo)
	assert_gt(R.f("fall", "seconds", 0.0), 55.0, "the fall leaves time to come back from a rearm")


func test_the_parts_share_one_group_for_the_target_hud() -> void:
	# (T-369 second round: JetTargetHud draws the sixteen parts as ONE mark at range: "group" in their info)
	var p: TotenvogelPart = TotenvogelPart.new()
	p.kind = &"engine"
	add_child(p)
	var d: Dictionary = p.jet_target_info()
	assert_eq(str(d.get("group", "")), "totenvogel")
	assert_eq(str(d.get("group_label", "")), "TOTENVOGEL")
	assert_true(d.has("group_pos"))
	p.queue_free()
	var h: JetTargetHud = JetTargetHud.new()
	assert_true(h.has_method(&"_collapsed_groups"), "the HUD collapses a group")
	h.free()
