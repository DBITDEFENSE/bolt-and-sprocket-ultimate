extends GutTest
## UPDATE 29 (T-394): the flak line on Map 0 (data/gravelight/flak_line.json; FlakLine, FlakEmplacement). The table
## loads; buying charges once and refuses a second buyer; a bought gun fires only in a visit, only at live parts of the
## current phase's kind, through JetTargets.hit (kind flak); a client's view of the bought set comes from the flags;
## the table's own arithmetic says one gun cannot stop the fall and three can.

const R := preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const PID: int = 61
const PID2: int = 62
const DT: float = 1.0 / 60.0

var _flags: Dictionary = {}


func before_each() -> void:
	_flags = GameState.flags.duplicate()
	for row: Variant in FlakLine.rows():
		GameState.flags.erase(FlakLine.flag_of(str((row as Dictionary)["id"])))
	Economy.reset([PID, PID2])
	Economy._scrip[PID] = 5000
	Economy._scrip[PID2] = 9000


func after_each() -> void:
	GameState.flags = _flags


func _buyer(pid: int, bot: bool = false) -> Player:
	var p: Player = Player.new()
	p.player_id = pid
	p.is_local = not bot
	p.is_bot = bot
	autofree(p)
	return p


func _gun(id: String) -> FlakEmplacement:
	var e: FlakEmplacement = FlakEmplacement.new()
	for row: Variant in FlakLine.rows():
		if str((row as Dictionary)["id"]) == id:
			e.spot = row
	e.fx_on = false
	add_child_autofree(e)
	e.set_physics_process(false)
	return e


func _ship(humans: int = 1) -> TotenvogelShip:
	var s: TotenvogelShip = TotenvogelShip.new()
	s.setup(null, humans, false)
	add_child_autofree(s)
	s.set_physics_process(false)
	return s


func _run(seconds: float, ship: TotenvogelShip, guns: Array) -> void:
	var t: float = 0.0
	while t < seconds:
		if ship != null and is_instance_valid(ship):
			ship.step(DT)
		for g: FlakEmplacement in guns:
			g.step(DT)
		t += DT


func _hurt(ship: TotenvogelShip, kind: StringName) -> float:
	var sum: float = 0.0
	for p: TotenvogelPart in ship.parts:
		if p.kind == kind:
			sum += p.max_hp - maxf(0.0, p.hp)
	return sum


# ------------------------------------------------------------------ the table

func test_table_loads() -> void:
	var c: Dictionary = FlakLine.cfg()
	assert_false(c.is_empty(), "data/gravelight/flak_line.json loads")
	assert_eq(str(c["map"]), "map00_crossroads", "the flak line is Map 0's")
	assert_eq(FlakLine.price(), 4000, "an emplacement is 4000 Scrip")
	assert_false(bool(c["needs_power"]), "buyable from the start of the match")
	var rows: Array = FlakLine.rows()
	assert_eq(rows.size(), 3, "three emplacements")
	var ids: Dictionary = {}
	for row: Variant in rows:
		var r: Dictionary = row
		ids[str(r["id"])] = true
		assert_true(r.has("pos") and (r["pos"] as Array).size() == 2 and r.has("front_deg") and str(r.get("label", "")) != "", "row %s is whole" % str(r["id"]))
	assert_eq(ids.size(), 3, "three ids")
	var g: Dictionary = FlakLine.sec("gun")
	for k: String in ["salvo", "shell_gap_s", "salvo_gap_s", "shell_mps", "damage", "burst_m", "spread_m", "range_m", "min_elev_deg", "max_elev_deg", "track_deg_s", "fire_cone_deg", "idle_elev_deg", "pool"]:
		assert_true(g.has(k), "gun.%s is in the table" % k)
	var tell: Dictionary = FlakLine.sec("tell")
	assert_false(FlakLine.line(str(tell["crewed_line"])).is_empty(), "the Tower's 'crewed' line has its text")
	for n: int in 4:
		assert_false(FlakLine.line(FlakLine.siren_line(n)).is_empty(), "the siren line for %d guns has its text" % n)
	assert_ne(FlakLine.siren_line(1), FlakLine.siren_line(3), "one gun and three are told apart")
	# no maker's name, no insignia word in what the players read
	var shown: String = (str(c["prompt"]) + str(c["prompt_small"]) + str(c["prompt_bought"]) + str(tell["hint"]) + JSON.stringify(c["lines"])).to_lower()
	assert_true(shown.contains("flak emplacement"), "the game text calls it a flak emplacement")
	assert_true(shown.contains("by itself"), "the prompt says it fires by itself")


func test_spots_stand_apart() -> void:
	var free_gun: Vector2 = R.v2(R.sec("stations")["flak_gun"]["pos"])
	var at: Array[Vector2] = []
	for row: Variant in FlakLine.rows():
		at.append(R.v2((row as Dictionary)["pos"]))
	for i: int in at.size():
		assert_gt(at[i].distance_to(free_gun), 25.0, "emplacement %d is not on top of the free flak gun" % i)
		for j: int in range(i + 1, at.size()):
			assert_gt(at[i].distance_to(at[j]), 45.0, "emplacements %d and %d are apart" % [i, j])
	# every spot bears on the ship's loop: some point of it inside the range and the mount's arc
	for i2: int in at.size():
		var from: Vector3 = Vector3(at[i2].x, 1.5, at[i2].y)
		var seen: int = 0
		var n: int = 48
		for k: int in n:
			var p: Vector3 = (R.path_point(R.arrive_len() + R.loop_len() * float(k) / float(n))[0] as Vector3)
			if FlakLine.bears(from, p):
				seen += 1
		assert_gt(seen, n / 2, "emplacement %d bears on more than half of the loop (%d of %d)" % [i2, seen, n])


# ------------------------------------------------------------------ buying

func test_buying_charges_once_and_refuses_a_second_buyer() -> void:
	var e: FlakEmplacement = _gun("inn")
	var p: Player = _buyer(PID)
	var p2: Player = _buyer(PID2)
	assert_false(e.bought, "it starts unbought")
	assert_true(e.can_interact(p))
	assert_true(e.get_prompt(p).contains("4000") and e.get_prompt(p).contains("flak emplacement") and e.get_prompt(p).contains("by itself"), "the prompt: what, the price, that it fires by itself (%s)" % e.get_prompt(p))
	assert_gt(e.hold_time(p), 0.0, "a hold, not a tap")
	e.interact(p)
	assert_true(e.bought, "bought")
	assert_eq(e.buyer_id, PID)
	assert_eq(Economy.get_scrip(PID), 1000, "4000 charged")
	assert_true(GameState.has_flag(FlakLine.flag_of("inn")), "the host's flag is set (the state snapshot carries it)")
	assert_false(e.can_interact(p2), "never sold twice")
	e.interact(p2)
	e.interact(p)
	assert_eq(Economy.get_scrip(PID2), 9000, "a second buyer is not charged")
	assert_eq(Economy.get_scrip(PID), 1000, "nor the first one again")
	assert_eq(e.buyer_id, PID, "the buyer stays the buyer")
	assert_false(e.get_prompt(p2).contains("4000"), "the prompt no longer offers it (%s)" % e.get_prompt(p2))


func test_too_poor_is_refused_and_a_bot_buys_with_its_own_scrip() -> void:
	var e: FlakEmplacement = _gun("east")
	Economy._scrip[PID] = 3999
	e.interact(_buyer(PID))
	assert_false(e.bought, "3999 does not buy it")
	assert_eq(Economy.get_scrip(PID), 3999, "and nothing is taken")
	assert_false(GameState.has_flag(FlakLine.flag_of("east")))
	e.interact(_buyer(PID2, true))
	assert_true(e.bought, "a squad bot buys it through the same Use")
	assert_eq(Economy.get_scrip(PID2), 5000, "with its own Scrip")


# ------------------------------------------------------------------ the gun

func test_pick_takes_the_phase_kind_only() -> void:
	var ship: TotenvogelShip = _ship()
	_run(8.0, ship, [])
	var from: Vector3 = Vector3(3.0, 1.5, -22.0)
	var want: Dictionary = {R.ESCORT: &"flak", R.ENGINES: &"engine", R.SPINE: &"gas_cell", R.FALL: &"gondola"}
	for ph: int in want:
		assert_eq(FlakLine.phase_kind(ph), want[ph], "phase %d: the gun goes for the %s" % [ph, want[ph]])
		var p: TotenvogelPart = FlakLine.pick(from, ship.parts, ph) as TotenvogelPart
		if ph == R.SPINE:
			assert_null(p, "the gas cells are no target while the ship itself is in phase 1 (not exposed)")
			continue
		assert_not_null(p, "phase %d has a target" % ph)
		if p != null:
			assert_eq(p.kind, want[ph], "phase %d: a part of that kind" % ph)
	assert_null(FlakLine.pick(from, ship.parts, R.DOWN), "down: nothing to shoot")
	assert_null(FlakLine.pick(from + Vector3(0.0, 0.0, 6000.0), ship.parts, R.ESCORT), "out of range: nothing")
	# nearest first; one in a searchlight's beam before a nearer one; never a dead one
	var near: TotenvogelPart = FlakLine.pick(from, ship.parts, R.ESCORT) as TotenvogelPart
	var far: TotenvogelPart = null
	for q: TotenvogelPart in ship.parts:
		if q.kind == &"flak" and q != near and (far == null or q.global_position.distance_to(from) > far.global_position.distance_to(from)):
			far = q
	assert_eq(FlakLine.pick(from, ship.parts, R.ESCORT, func(x: Node) -> bool: return x == far), far, "the lit part is taken first")
	JetTargets.hit(near, 50000.0, 1, &"missile")
	assert_false(near.is_alive())
	assert_ne(FlakLine.pick(from, ship.parts, R.ESCORT), near, "a dead part is never a target")


func test_bursts_on_is_the_station_guns_rule() -> void:
	var p0: Vector3 = Vector3(0.0, 0.0, 0.0)
	var p1: Vector3 = Vector3(0.0, 0.0, -10.0)
	var burst: float = float(FlakLine.sec("gun")["burst_m"])
	assert_true(FlakLine.bursts_on(p0, p1, Vector3(burst + 3.9, 0.0, -5.0), 4.0), "inside the part's volume + the burst: a hit")
	assert_false(FlakLine.bursts_on(p0, p1, Vector3(burst + 4.2, 0.0, -5.0), 4.0), "outside: no hit")
	assert_true(FlakLine.scatter(1.0, 0.3, Vector3.RIGHT, Vector3.UP).length() <= float(FlakLine.sec("gun")["spread_m"]) + 0.001, "the scatter stays inside spread_m")
	assert_lt(float(FlakLine.sec("gun")["spread_m"]), burst + 2.0, "a scattered shell still bursts on its part (spread inside burst + the smallest part)")


func test_a_bought_gun_fires_only_in_a_visit_and_only_at_the_phase_kind() -> void:
	var e: FlakEmplacement = _gun("inn")
	_run(6.0, null, [e])
	assert_eq(e.shots, 0, "unbought: silent")
	e.buy(0)
	assert_true(e.bought)
	_run(12.0, null, [e])
	assert_eq(e.shots, 0, "bought, no ship: silent")
	assert_almost_eq(rad_to_deg(e.pitch), float(FlakLine.sec("gun")["idle_elev_deg"]), 0.5, "it idles pointing up")
	var ship: TotenvogelShip = _ship()
	_run(30.0, ship, [e])
	assert_gt(e.shots, 12, "the ship is here: it fires (%d shells)" % e.shots)
	assert_gt(e.shell_hits, e.shots / 2, "most shells burst on their part (%d of %d)" % [e.shell_hits, e.shots])
	assert_gt(float(ship.hits_by_kind.get(&"flak", 0.0)), 0.0, "the damage went through JetTargets.hit as kind flak (%s)" % str(ship.hits_by_kind))
	assert_eq(ship.hits_by_kind.size(), 1, "and as nothing else")
	assert_almost_eq(_hurt(ship, &"flak"), e.damage_done, 0.5, "all of it on the turrets (phase 1)")
	assert_almost_eq(_hurt(ship, &"engine") + _hurt(ship, &"gas_cell") + _hurt(ship, &"gondola"), 0.0, 0.01, "no other kind is touched")
	# the rate is the table's: about nominal_dps while it bears
	var per_s: float = e.damage_done / 30.0
	assert_between(per_s, FlakLine.nominal_dps() * 0.6, FlakLine.nominal_dps() * 1.05, "about the table's rate (%.1f a second of %.1f)" % [per_s, FlakLine.nominal_dps()])
	# phase 2: the turrets it needed are gone, the gun goes for the engines and leaves the last turrets alone
	var killed: int = 0
	for p: TotenvogelPart in ship.parts:
		if p.kind == &"flak" and p.is_alive() and killed < 4:
			JetTargets.hit(p, 50000.0, 1, &"missile")
			killed += 1
	_run(1.0, ship, [e])
	assert_eq(ship.phase, R.ENGINES, "four turrets down: phase 2")
	var turrets_before: float = _hurt(ship, &"flak")
	_run(25.0, ship, [e])
	assert_gt(_hurt(ship, &"engine"), 0.0, "phase 2: it hits the engines")
	assert_almost_eq(_hurt(ship, &"flak"), turrets_before, 0.01, "and no longer the turrets that are left")
	assert_almost_eq(_hurt(ship, &"gas_cell") + _hurt(ship, &"gondola"), 0.0, 0.01, "nor the cells or the gondola")
	# it leaves: the gun stops
	ship.depart()
	_run(3.0, ship, [e])
	var n: int = e.shots
	_run(10.0, ship, [e])
	assert_eq(e.shots, n, "a departing ship is not fired on")


func test_turn_rate_and_no_fire_off_aim() -> void:
	var e: FlakEmplacement = _gun("airfield")
	e.buy(0)
	var ship: TotenvogelShip = _ship()
	_run(20.0, ship, [])   # the ship comes into the airfield gun's range
	var y0: float = e.yaw
	_run(1.0, ship, [e])
	var turned: float = absf(wrapf(e.yaw - y0, -PI, PI))
	assert_lte(turned, deg_to_rad(float(FlakLine.sec("gun")["track_deg_s"])) * 1.02, "the barrels turn at the table's rate (%.1f deg in a second)" % rad_to_deg(turned))
	assert_eq(e.shots, 0, "no shell before the barrels are on the aim")


# ------------------------------------------------------------------ a client's view

func test_a_clients_view_of_the_bought_set() -> void:
	assert_eq(Array(FlakLine.bought_ids({})), [], "nothing bought")
	var flags: Dictionary = {FlakLine.flag_of("east"): true, FlakLine.flag_of("airfield"): true, &"other": true}
	assert_eq(Array(FlakLine.bought_ids(flags)), ["airfield", "east"], "the bought set is read from the flags")
	# a late joiner: the flag is there before the emplacement is
	GameState.flags[FlakLine.flag_of("inn")] = true
	var late: FlakEmplacement = _gun("inn")
	assert_true(late.bought, "a late joiner sees it bought")
	assert_eq(late.buyer_id, 0)
	# a client in the match: the host's flag arrives with the state snapshot
	var e: FlakEmplacement = _gun("east")
	assert_false(e.bought)
	GameState.set_flag(FlakLine.flag_of("east"), true)
	assert_true(e.bought, "the flag crews it on a client")
	assert_eq(Economy.get_scrip(PID), 5000, "nobody is charged for a catch-up")
	e.net_bought(PID)
	assert_true(e.bought)


# ------------------------------------------------------------------ the tuning's arithmetic

func test_one_gun_cannot_stop_the_fall_and_three_can() -> void:
	var fall_s: float = R.f("fall", "seconds", 120.0)
	var gondola: float = R.part_hp(&"gondola", 1)
	var one: float = R.damage(&"gondola", R.FALL, FlakLine.nominal_dps() * fall_s, &"flak", false)
	assert_lt(one, gondola * 0.75, "one gun in the whole fall: %.0f of the gondola's %.0f" % [one, gondola])
	assert_gt(one * 3.0, gondola * 1.2, "three guns: %.0f" % (one * 3.0))
	assert_between(one * 2.0 / gondola, 0.8, 1.25, "two guns: close (%.2f of the gondola)" % (one * 2.0 / gondola))


func test_bots_do_not_raise_the_ships_health() -> void:
	# (the round's "3 players' scaling" for one human and two bots is the horde's and the ground wave's:
	# TotenvogelEncounter._begin takes human_counts(), which leaves bots and companions out)
	var solo: TotenvogelShip = _ship(1)
	var hp: Dictionary = {}
	for p: TotenvogelPart in solo.parts:
		hp[p.kind] = p.max_hp
	assert_almost_eq(float(hp[&"flak"]), 720.0, 0.01, "one human: a turret is 720")
	assert_almost_eq(float(hp[&"engine"]), 1200.0, 0.01)
	assert_almost_eq(float(hp[&"gas_cell"]), 1080.0, 0.01)
	assert_almost_eq(float(hp[&"gondola"]), 3120.0, 0.01)
	var src: String = FileAccess.get_file_as_string("res://gravelight/enemies/totenvogel/totenvogel_encounter.gd")
	assert_true(src.contains("var humans: int = maxi(1, human_counts().y)"), "the ship's health takes the humans only")
	var base: String = FileAccess.get_file_as_string("res://gravelight/enemies/homage/homage_encounter.gd")
	assert_true(base.contains("if p == null or p.is_bot or p.is_companion:"), "and human_counts leaves bots and companions out")


# ------------------------------------------------------------------ the navmesh round an emplacement

func _area(verts: PackedVector3Array, polys: Array) -> float:
	var sum: float = 0.0
	for pv: Variant in polys:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in (pv as PackedInt32Array):
			pts.append(Vector2(verts[i].x, verts[i].z))
		sum += absf(FlakLine._nav_area(pts))
	return sum


## Every edge is used once (an outline) or twice in opposite directions (shared): the cut left no half-matched edge.
func _edges_ok(polys: Array) -> bool:
	var seen: Dictionary = {}
	for pv: Variant in polys:
		var p: PackedInt32Array = pv
		for i: int in p.size():
			var e: Vector2i = Vector2i(p[i], p[(i + 1) % p.size()])
			if seen.has(e):
				return false
			seen[e] = true
	return true


func test_the_navmesh_cut_leaves_a_hole_and_whole_edges() -> void:
	# a 40 x 20 m floor of two quads sharing an edge at x = 20; one hole inside the first, one across the shared edge
	var verts: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3(0, 0, 20), Vector3(40, 0, 0), Vector3(40, 0, 20)])
	var polys: Array = [PackedInt32Array([0, 1, 2, 3]), PackedInt32Array([1, 4, 5, 2])]
	var before: float = _area(verts, polys)
	assert_almost_eq(before, 800.0, 0.001)
	for center: Vector2 in [Vector2(8.0, 10.0), Vector2(20.0, 9.0)]:
		var hole: PackedVector2Array = FlakLine.nav_hole(center, 3.45, 8)
		var res: Dictionary = FlakLine.cut_polys(verts, polys, hole, 0.0, 0.6)
		var hole_area: float = absf(FlakLine._nav_area(hole))
		assert_gt(int(res["cut"]), 0, "the hole at %s touches the floor" % str(center))
		assert_almost_eq(_area(res["verts"], res["polys"]), before - hole_area, 0.01, "the floor lost exactly the hole (%s)" % str(center))
		assert_true(_edges_ok(res["polys"]), "no edge is used twice the same way (%s)" % str(center))
		var first_cw: bool = true
		var same: bool = true
		for k: int in (res["polys"] as Array).size():
			var pts: PackedVector2Array = PackedVector2Array()
			var mid: Vector2 = Vector2.ZERO
			var ids: PackedInt32Array = (res["polys"] as Array)[k]
			for i: int in ids:
				pts.append(Vector2((res["verts"] as PackedVector3Array)[i].x, (res["verts"] as PackedVector3Array)[i].z))
				mid += pts[pts.size() - 1] / float(ids.size())
			if k == 0:
				first_cw = Geometry2D.is_polygon_clockwise(pts)
			same = same and Geometry2D.is_polygon_clockwise(pts) == first_cw
			assert_false(Geometry2D.is_point_in_polygon(mid, hole), "no floor is left inside the hole")
		assert_true(same, "every polygon keeps the floor's winding")
	# a floor on another storey is left alone
	var up: Dictionary = FlakLine.cut_polys(verts, polys, FlakLine.nav_hole(Vector2(8.0, 10.0), 3.45, 8), 4.0, 0.6)
	assert_eq(int(up["cut"]), 0, "a hole 4 m above the floor cuts nothing")
	assert_eq((up["polys"] as Array).size(), 2)


# ------------------------------------------------------------------ the bots' rule (BotFlak)

func test_bots_rule_due_and_wants() -> void:
	var b: Dictionary = BotFlak.cfg()
	assert_true(bool(b.get("enabled", false)), "the bots' rule is on in the table")
	var due_rounds: int = int(b["due_rounds"])
	var price: int = FlakLine.price()
	var keep: int = int(b["reserve"])
	# due: the jet has flown and the round is within due_rounds of the visit
	assert_false(BotFlak.due(b, false, 14, 14), "never due before the jet has flown")
	assert_false(BotFlak.due(b, true, 14 - due_rounds - 1, 14), "not due %d rounds before the visit" % (due_rounds + 1))
	assert_true(BotFlak.due(b, true, 14 - due_rounds, 14), "due %d rounds before" % due_rounds)
	assert_true(BotFlak.due(b, true, 14, 14), "due on the round itself")
	# wants: the ship here or due, the price on top of the reserve, per_bot each
	assert_false(BotFlak.wants(b, false, false, 99999, price, 0, 3), "no ship here or due: nothing is bought")
	assert_false(BotFlak.wants(b, false, true, price + keep - 1, price, 0, 3), "one Scrip under the price + the reserve: no")
	assert_true(BotFlak.wants(b, false, true, price + keep, price, 0, 3), "the price on top of the reserve: yes")
	assert_false(BotFlak.wants(b, false, true, 99999, price, int(b["per_bot"]), 2), "due: per_bot each (it has bought its one)")
	assert_true(BotFlak.wants(b, true, false, 99999, price, int(b["per_bot"]), 2), "the ship in the sky and guns still for sale: per_bot does not count")
	assert_false(BotFlak.wants(b, true, false, 99999, price, 0, 0), "nothing left to buy")
	var off: Dictionary = b.duplicate()
	off["enabled"] = false
	assert_false(BotFlak.wants(off, true, true, 99999, price, 0, 3), "switched off in the table: nothing")
	# the errand's value: over every shop's with the ship in the sky, the shop value when due
	assert_gt(BotFlak.value(b, true, 0.5), 1.0, "in the sky the errand is worth more than any shop (their values end at 1)")
	assert_almost_eq(BotFlak.value(b, false, 0.5), 0.5, 0.0001)
	assert_gt(BotFlak.range_m(b, true), BotFlak.range_m(b, false), "a bot walks farther with the ship in the sky")
	var pr: Dictionary = BotAIData.table("economy").get("priorities", {})
	assert_true(pr.has(BotFlak.KIND), "economy.json has the shop kind's priority")
	assert_gt(float(pr[BotFlak.KIND]), float(pr["perk"]), "due, an emplacement comes before a tonic")


func test_bots_shop_kind_is_wired() -> void:
	# the purchase is its own category in the bots' metrics, and BUY THIS on an emplacement is a purchase order
	assert_eq(BotMetrics.category_of(str(FlakLine.cfg()["item_id"]), {}, {}, {}), BotFlak.KIND)
	var g: FlakEmplacement = FlakEmplacement.new()
	g.spot = FlakLine.rows()[0]
	add_child_autofree(g)
	var c: Dictionary = MarkTargets.classify(g)
	assert_eq(str(c.get("kind", "")), "buy")
	assert_eq(str(c.get("sub", "")), BotFlak.KIND)
	assert_eq(int(c.get("price", 0)), FlakLine.price())
	assert_eq(BotMarkOrders.route("buy", c), "buy", "a Buy mark on it is carried out as a purchase")
	assert_eq(BotMarkOrders.refusal(BotFlak.KIND, {}), "", "a squad bot may take it")
	assert_ne(BotMarkOrders.refusal(BotFlak.KIND, {"companion": true}), "", "a companion (Jakub) buys nothing")
	g.bought = true
	assert_eq(str(MarkTargets.classify(g).get("kind", "")), "go", "a crewed emplacement is nothing to buy")
	# the shop rule's needs (T-391): its solid is a child of the shop node, its use box in front of the ring
	var solid: Node = g.get_node_or_null("Solid")
	assert_not_null(solid, "the emplacement's solid is its own child (a sight ray stopped by it counts as arriving)")
	assert_true(solid != null and g.is_ancestor_of(solid))
	assert_true(BotBrain.sight_hit_ok({"collider": solid, "position": g.global_position}, BotBrain.use_point(g), g, 0.25), "BotBrain.sight_hit_ok takes the ring for the shop itself")
	var m: Dictionary = FlakLine.sec("model")
	var hole: float = (float(m["ring_r_m"]) + float(m["bag_w_m"]) + float(m["nav_margin_m"])) / cos(PI / float(int(m["nav_sides"])))
	var front: Vector3 = BotBrain._front_of(g)
	assert_gt(Vector2(front.x - g.global_position.x, front.z - g.global_position.z).length(), hole, "the bots' first spot (the use box's front) lies outside the navmesh hole")
	assert_lt(Vector2(front.x - BotBrain.use_point(g).x, front.z - BotBrain.use_point(g).z).length(), float(BotBrain.shop_reach_cfg().get("stand_max_flat_m", 2.0)), "and within the shop rule's reach of the price board")


# ================================================================== round 2 (the lead's four points)

func test_damage_follows_the_ships_health_scale() -> void:
	assert_true(bool(FlakLine.sec("gun").get("damage_follows_ship_hp", false)), "the key is on in the table")
	assert_almost_eq(FlakLine.damage_scale(1), 1.0, 0.0001, "one human: the table's damage")
	for h: int in [2, 3, 4]:
		for kind: StringName in [&"flak", &"engine", &"gas_cell", &"gondola"]:
			assert_almost_eq(FlakLine.damage_scale(h), R.part_hp(kind, h) / R.part_hp(kind, 1), 0.0001, "%d humans: the %s's own health scale" % [h, kind])
	assert_gt(FlakLine.damage_scale(2), 1.0)
	assert_gt(FlakLine.damage_scale(3), FlakLine.damage_scale(2))
	assert_almost_eq(FlakLine.damage_scale(3, {"gun": {"damage_follows_ship_hp": false}}), 1.0, 0.0001, "the key off: the same damage at any count")
	# a shell's hit carries it: the same share of a part at one and at three humans
	var share: Array[float] = []
	for h2: int in [1, 3]:
		var ship: TotenvogelShip = TotenvogelShip.new()
		ship.setup(null, h2, false)
		add_child_autofree(ship)
		var part: TotenvogelPart = null
		for q: TotenvogelPart in ship.parts:
			if q.kind == &"flak":
				part = q
				break
		assert_not_null(part)
		var before: float = part.hp
		JetTargets.hit(part, float(FlakLine.sec("gun")["damage"]) * FlakLine.damage_scale(ship.humans), 1, &"flak")
		share.append((before - part.hp) / part.max_hp)
	assert_gt(share[0], 0.0)
	assert_almost_eq(share[1], share[0], 0.0001, "three humans: a shell takes the same share of a turret as at one")


class FlakFakeBrain:
	extends BotBrain
	var stand: Vector3 = Vector3(7.0, 0.3, -3.0)

	func shop_stand(_node: Node3D) -> Vector3:
		return stand

	func reachable(_p: Vector3) -> bool:
		return true


func _fake_bot(pid: int) -> FlakFakeBrain:
	var fb: FlakFakeBrain = FlakFakeBrain.new()
	fb.squad = autofree(BotSquad.new())
	fb.squad._t = 100.0
	var p: Player = Player.new()
	add_child_autofree(p)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.player_id = pid
	fb.player = p
	add_child_autofree(fb)
	fb.set_physics_process(false)
	return fb


func _fake_line() -> FlakLine:
	var line: FlakLine = autofree(FlakLine.new())   # not in the tree: no map to cut, no console verb
	for row: Variant in FlakLine.rows():
		var g: FlakEmplacement = FlakEmplacement.new()
		g.spot = row as Dictionary
		add_child_autofree(g)
		line.guns.append(g)
	return line


func test_the_agents_plan_lets_the_flak_errand_through() -> void:
	var pid: int = 9741
	var fb: FlakFakeBrain = _fake_bot(pid)
	var line: FlakLine = _fake_line()
	var price: int = FlakLine.price()
	var rich: int = price + int(BotFlak.cfg()["reserve"])
	fb.player.global_position = line.guns[1].global_position + Vector3(20.0, 0.0, 20.0)
	var e: Dictionary = BotFlak.offer(fb, line, false, true, rich, 0.9)
	assert_eq(str(e.get("kind", "")), BotFlak.KIND, "due and rich: the errand is offered")
	assert_eq(e.get("node"), line.guns[1], "to the nearest emplacement")
	assert_eq(e.get("stand", Vector3.INF), fb.stand, "with the shop rule's spot as its stand")
	assert_eq(int(e.get("cost", 0)), price)
	# the bot-mode agent's last word (AgentPlan.filter): the flak errand passes beside whatever the plan keeps
	var other: Dictionary = {"node": line.guns[0], "kind": "wall", "value": 0.5, "label": "something the plan may drop", "cost": 100}
	var cands: Array[Dictionary] = [other, e]
	var kept: Array[Dictionary] = AgentPlan.filter(cands, fb)
	assert_true(kept.has(e), "the agent's plan filter lets the flak errand through")
	# not when poor, not when the ship is neither here nor due, not when it has crewed its one (due only)
	assert_true(BotFlak.offer(fb, line, false, true, rich - 1, 0.9).is_empty(), "one Scrip short of price + reserve: not offered")
	assert_true(BotFlak.offer(fb, line, false, false, rich, 0.9).is_empty(), "the airship neither here nor due: not offered")
	# not when skipped: the shop rule's give-up takes that emplacement off the list, the next nearest is offered
	fb.give_up_shop(line.guns[1], "crew the flak gun", "no way there")
	var e2: Dictionary = BotFlak.offer(fb, line, false, true, rich, 0.9)
	assert_ne(e2.get("node"), line.guns[1], "an emplacement just given up is not offered")
	for g2: FlakEmplacement in line.guns:
		if not fb.shop_skipped(g2):
			fb.give_up_shop(g2, "crew the flak gun", "no way there")
	assert_true(BotFlak.offer(fb, line, true, false, rich, 0.9).is_empty(), "all given up: nothing offered, even with the ship in the sky")
	fb.squad._t += float(BotAIData.table("economy")["shop_reach"]["give_up_s"]) + 1.0
	assert_false(BotFlak.offer(fb, line, true, false, rich, 0.9).is_empty(), "after give_up_s it is offered again")
	# no spot on its ground: not offered
	fb.stand = Vector3.INF
	assert_true(BotFlak.offer(fb, line, true, false, rich, 0.9).is_empty(), "no spot to stand on: not offered")
	fb.stand = Vector3(7.0, 0.3, -3.0)
	# another bot on the way to the nearest: the next one
	fb.squad.claim(line.guns[1], pid + 1)
	assert_ne(BotFlak.offer(fb, line, true, false, rich, 0.9).get("node"), line.guns[1], "another bot's emplacement is left to it")


func test_the_reach_in_the_sky_covers_every_emplacement() -> void:
	var b: Dictionary = BotFlak.cfg()
	var far: float = 0.0
	var rows: Array = FlakLine.rows()
	for i: int in rows.size():
		for j: int in rows.size():
			far = maxf(far, R.v2(rows[i]["pos"]).distance_to(R.v2(rows[j]["pos"])))
	assert_gt(BotFlak.range_m(b, true), far * 2.0, "in the sky every emplacement is in reach from any other (and well beyond)")
	assert_lt(BotFlak.range_m(b, false), BotFlak.range_m(b, true), "the due reach stays the short one")


func test_a_station_passes_over_a_bot_with_a_flak_errand() -> void:
	var fb: FlakFakeBrain = _fake_bot(9742)
	assert_false(BotFlak.keeps_from_seat(fb.player), "not a squad bot's player (no squad in the tree): seated as before")
	var src: String = FileAccess.get_file_as_string("res://gravelight/enemies/totenvogel/totenvogel_station.gd")
	assert_true(src.contains("if BotFlak.keeps_from_seat(p):"), "TotenvogelStation._seat_bot asks the one question")


# ---- round 2, point 5: the ship's own turrets and a jet that is still taking off (attacks.flak, _doc_takeoff_grace)

const GPID: int = 7

class GraceAttacks:
	extends TotenvogelAttacks
	var fake: Array = []

	func _ready() -> void:   # (no look, no clock of its own: the turrets' step is called by hand)
		counts = {"flak": 0}
		tells = {"flak": 0}

	func jets() -> Array:
		return fake


class GraceFollower:
	extends Node3D
	var airframe: Node3D = null


func _grace_attacks() -> GraceAttacks:
	var ship: TotenvogelShip = _ship(1)
	ship.t = 30.0   # (past first_after_s)
	var atk: GraceAttacks = GraceAttacks.new()
	atk.ship = ship
	add_child_autofree(atk)
	atk.fake = [{"pid": GPID, "pos": Vector3(200.0, -80.0, 0.0), "vel": Vector3.ZERO}]   # off the beam and below, in range
	return atk


func _turrets(atk: GraceAttacks, seconds: float, on_ground: bool, agl: float, air_s: float = 0.0) -> void:
	for i: int in int(seconds / DT):
		atk.t += DT
		atk.note_jet(GPID, on_ground, agl, air_s)
		atk._host_flak(DT)


func test_the_take_off_grace_rule() -> void:
	var fk: Dictionary = (R.sec("attacks").get("flak", {}) as Dictionary)
	var gs: float = float(fk.get("takeoff_grace_s", 0.0))
	var gh: float = float(fk.get("takeoff_grace_agl_m", 0.0))
	assert_almost_eq(gs, 20.0, 0.001, "takeoff_grace_s")
	assert_almost_eq(gh, 120.0, 0.001, "takeoff_grace_agl_m")
	assert_true(fk.has("_doc_takeoff_grace"), "the keys are documented in the table")
	assert_true(R.taking_off(true, 999.0, 0.0), "on the ground: taking off, however long it sits there")
	assert_true(R.taking_off(false, gs - 0.1, gh - 1.0), "in the air, low, inside the time: taking off")
	assert_false(R.taking_off(false, gs + 0.1, gh - 1.0), "after the time: not")
	assert_false(R.taking_off(false, 1.0, gh + 1.0), "above the height: not")
	var off: Dictionary = R.cfg().duplicate(true)
	((off["attacks"] as Dictionary)["flak"] as Dictionary)["takeoff_grace_s"] = 0.0
	assert_false(R.taking_off(false, 0.0, 1.0, off), "takeoff_grace_s 0 turns the airborne part off")
	assert_true(R.taking_off(true, 0.0, 0.0, off), "the ground stays")
	# nothing else in the flak's numbers changed
	assert_eq((fk["damage"] as Dictionary), {"easy": 0.8, "assisted": 4.0, "direct": 6.0}, "the damage per hit by level is as it was")
	assert_almost_eq(float(fk["range_m"]), 900.0, 0.001)
	assert_almost_eq(float(fk["first_after_s"]), 6.0, 0.001)
	assert_almost_eq(float(fk["cooldown_s"]), 5.0, 0.001)
	assert_eq(int((fk["active"] as Dictionary)["assisted"]), 2)


func test_the_turrets_hold_their_shells_on_a_jet_taking_off() -> void:
	var fk: Dictionary = (R.sec("attacks").get("flak", {}) as Dictionary)
	var gs: float = float(fk["takeoff_grace_s"])
	var tell: float = float(fk["tell_s"])
	# on the ground: no lamp and no shells, however long
	var atk: GraceAttacks = _grace_attacks()
	_turrets(atk, 15.0, true, 0.0)
	assert_eq(int(atk.counts["flak"]), 0, "on the ground: no shells")
	assert_eq(int(atk.tells["flak"]), 0, "and no lamp on it")
	assert_true(atk.taking_off(GPID), "the attacks know it as taking off")
	# wheels up, low, inside the time: the lamp is on it, the shells wait
	var up: float = atk.t
	_turrets(atk, gs - 0.5, false, 50.0)
	assert_eq(int(atk.counts["flak"]), 0, "in the air, low, inside takeoff_grace_s: no shells")
	assert_gt(int(atk.tells["flak"]), 0, "a lamp is on it all the same (the tell stays)")
	assert_gt(atk.held, 0, "salvos were held back")
	# after the time: one whole tell, then the shells
	var first: float = -1.0
	for i: int in int(12.0 / DT):
		atk.t += DT
		atk.note_jet(GPID, false, 50.0, 0.0)
		atk._host_flak(DT)
		if first < 0.0 and int(atk.counts["flak"]) > 0:
			first = atk.t - up
	assert_gt(first, gs + tell - 0.05, "the first shells come a whole tell after the grace ended (%.2f s after the wheels left the ground)" % first)
	assert_lt(first, gs + 2.0 * tell + 0.1, "and no later than two")
	# above the height inside the time: shells
	var hi: GraceAttacks = _grace_attacks()
	_turrets(hi, 1.0, true, 0.0)
	_turrets(hi, gs - 6.0, false, float(fk["takeoff_grace_agl_m"]) + 30.0)
	assert_gt(int(hi.counts["flak"]), 0, "above takeoff_grace_agl_m inside the time: shells")
	assert_eq(hi.held, 0, "nothing held")
	# a jet first seen in the air that has flown for a minute is not taking off; one nothing is known of is not held
	var old: GraceAttacks = _grace_attacks()
	_turrets(old, gs - 6.0, false, 50.0, 60.0)
	assert_gt(int(old.counts["flak"]), 0, "low, but a minute into its flight: shells")
	assert_false(old.taking_off(99), "a jet the attacks never saw is not held")
	# back on the ground with a lamp on it: nothing is fired and the turret is let go
	var back: GraceAttacks = _grace_attacks()
	var busy: int = 0
	for i2: int in int(8.0 / DT):
		_turrets(back, DT, false, 300.0, 60.0)
		busy = 0
		for st: Variant in back.turret.values():
			if float((st as Dictionary)["fire_at"]) > back.t:
				busy += 1
		if busy > 0:
			break
	var n0: int = int(back.counts["flak"])
	assert_gt(busy, 0, "a turret has its lamp on the jet")
	_turrets(back, 4.0, true, 0.0)
	assert_eq(int(back.counts["flak"]), n0, "it landed before the tell ran out: no shells on the ground")
	for st2: Variant in back.turret.values():
		assert_lt(float((st2 as Dictionary)["fire_at"]), 0.0, "and no turret is kept on it")


func test_the_host_reads_another_machines_jet_for_the_grace() -> void:
	var hub: JetHub = JetHub.new()
	add_child_autofree(hub)
	var af: Node3D = Node3D.new()
	add_child_autofree(af)
	af.global_position = Vector3(10.0, 2.0, 5.0)
	var fo: GraceFollower = GraceFollower.new()
	fo.airframe = af
	add_child_autofree(fo)
	hub.flights[GPID] = fo
	var atk: GraceAttacks = _grace_attacks()
	fo.global_position = af.global_position + Vector3(0.0, 1.5, 0.0)
	atk.t += 1.0
	atk._note_takeoffs()
	assert_true(bool(atk._gnd.get(GPID, false)), "a pilot's position 1.5 m over the airframe's ground: on the ground")
	fo.global_position = af.global_position + Vector3(40.0, 50.0, 0.0)
	atk.t += 2.0
	atk._note_takeoffs()
	assert_false(bool(atk._gnd.get(GPID, true)), "50 m up: in the air")
	assert_almost_eq(float(atk._agl[GPID]), 50.0, 0.01, "its height over the airframe's ground (no terrain here)")
	assert_true(atk.taking_off(GPID), "2 s after it left the ground, low: taking off")
	fo.global_position = af.global_position + Vector3(400.0, 200.0, 0.0)
	atk._note_takeoffs()
	assert_false(atk.taking_off(GPID), "200 m up: not")
	hub.flights.clear()
