class_name TotenvogelEncounter
extends HomageEncounter
## UPDATE 27 section 9 (T-369): the round director for the airship TOTENVOGEL on Map 0 (the design
## docs/u27/t369_totenvogel_design.md, the note docs/u27/t369_totenvogel.md, the numbers bosses/totenvogel.json).
## It is a HomageEncounter, so the special round works as the other bosses' do (the services of the shared
## framework): the round is held open through the air and ground fights, the horde keeps coming at
## horde_fraction, bots alone scales it (the block's bots_alone: its attacks hurt less, its parts keep their
## fraction), the lines (say / squad_line), the title card and the boss bar (BossHud, with the phase's part pips and
## its goal under the bar). At max_airborne_s the ship enters its final approach.
## The ship is not a walking body (TotenvogelShip, a moving
## node whose parts are jet_targets), it comes once the jet has flown (schedule), the two endings (the air kill, or
## the landing and the ground wave), the rewards (TotenvogelRules.reward_plan: a perk tier for every player through
## PerkManager.award_tier, the jet upgrade, the Archive log, the medal and its calling card), the airfield's flak gun
## and searchlights (TotenvogelStation), the boarding (TotenvogelGondola).
##
## Online: the host decides (when it comes, every hit, the phases, the ends, the rewards); every peer builds the same
## ship at the same path and sees the same bar, card and lines (net_begin, then the ship's own mirrored calls).
## Console: totenvogel [start|phase <n>|land|leave|status]; a scene argument -- --totenvogel[=<phase>] starts it at
## once on a map that has it (the dev launcher).

const KEY: String = "totenvogel"
const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")

var puppet: bool = false
var ship: TotenvogelShip = null
var next_round: int = 14
var outcome: StringName = &""           # &"air" / &"ground" / &"left" at the end of a visit
var outcomes: Array[StringName] = []
var last_plan: Dictionary = {}
var award_results: Dictionary = {}      # pid -> PerkManager award result (host)
var stations: Array = []                # TotenvogelStation nodes (the flak gun, the searchlights)
var gondola_set: Node = null            # TotenvogelGondola (the boarding's interior)
var crew: Array = []                    # the ground wave's zombies (host)
var crew_total: int = 0
var crew_spawned: int = 0
var crew_killed: int = 0
var elites_left: int = 0
var _crew_t: float = 0.0
var _crew_quiet_t: float = 0.0
var _wreck_fire: Node3D = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _pending_phase: int = -1
var visit_round: int = -1               # the round the current (or last) visit began on


static func attach(map: Node) -> TotenvogelEncounter:
	var c: Dictionary = R.cfg()
	var mid: Variant = map.get("map_id")
	var map_id: String = String(mid) if mid != null else String(GameState.map_id)
	if c.is_empty() or str(c.get("map", "")) != map_id:
		return null
	var e: TotenvogelEncounter = TotenvogelEncounter.new()
	e.name = "TotenvogelEncounter"
	e.file_key = R.TABLE
	e.boss_id = KEY
	e.fcfg = c
	e.cfg = c
	e.director = map.get("director") as ZombieDirector
	map.add_child(e)
	return e


static func find(tree: SceneTree) -> TotenvogelEncounter:
	if tree == null:
		return null
	for n: Node in tree.get_nodes_in_group(&"totenvogel_encounter"):
		if n is TotenvogelEncounter:
			return n
	return null


## The dev launcher's entry (play_u27.gd `_call_airship`): start the fight now on the map that has the encounter (the
## same call as the console verb `totenvogel start`). Returns the encounter, or null (no encounter on this map, or a
## client: only the host calls the airship).
static func dev_start(tree: SceneTree) -> TotenvogelEncounter:
	var e: TotenvogelEncounter = find(tree)
	if e == null or e.puppet:
		return null
	GameState.set_flag(&"ho229_flown", true)
	if e.phase == Phase.ACTIVE:
		return e
	# (now, whatever the round's state: the launcher has stopped the rounds, so start_now's "next round start" would
	# never come)
	e._force = true
	RoundManager.unreserve_round(e.event_round)
	e.event_round = RoundManager.current_round
	RoundManager.reserve_round(e.event_round)
	e.begin(RoundManager.current_round)
	return e


func _ready() -> void:
	add_to_group(&"totenvogel_encounter")
	puppet = Net.is_client()
	next_round = int(R.sec("schedule", cfg).get("first_round", 14))
	if not puppet:
		GLBus.round_started.connect(_on_round_started)
		GLBus.round_ended.connect(_on_round_ended)
	GLConsole.register("totenvogel", _cmd, "totenvogel [start|phase <n>|land|leave|status]: the airship boss (T-369)")
	_dev_arg.call_deferred()


func _exit_tree() -> void:
	if GLConsole.get("_commands") is Dictionary:
		var cmds: Dictionary = GLConsole.get("_commands")
		if cmds.has("totenvogel") and (cmds["totenvogel"]["fn"] as Callable).get_object() == self:
			cmds.erase("totenvogel")
	_set_turnaround(false)


func first_round() -> int:
	return next_round


## -- --totenvogel[=<phase>] on the command line: it comes at once (the dev launcher's "Airship boss").
func _dev_arg() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--totenvogel" or a.begins_with("--totenvogel="):
			_pending_phase = int(a.get_slice("=", 1)) if a.contains("=") else -1
			GameState.set_flag(StringName(str(R.sec("schedule", cfg).get("need_flag", "ho229_flown"))), true)
			start_now()


# ================================================================== the schedule (host)

func _on_round_started(r: int, special: bool) -> void:
	if puppet or phase == Phase.ACTIVE:
		return
	if _force:
		_force = false
		begin(r)
		return
	var flown: bool = bool(GameState.flags.get(StringName(str(R.sec("schedule", cfg).get("need_flag", "ho229_flown"))), false))
	if not R.due(r, flown, next_round, cfg) or EggMode.on():
		return
	var foreman_now: bool = RoundManager.boss_due() or (director != null and director._boss_pending >= 0.0)
	var other: bool = _begun_round == r and _begun_by != null and is_instance_valid(_begun_by) and _begun_by != self and _begun_by.is_inside_tree()
	if special or foreman_now or other:
		RoundManager.unreserve_round(r)
		next_round = r + 1
		print("[totenvogel] waits: round %d is taken (next %d)" % [r, next_round])
		return
	begin(r)


func _on_round_ended(r: int) -> void:
	if puppet:
		return
	if r == visit_round and phase != Phase.IDLE:
		_round_over()
	# the next round is the ship's: keep it free of a Bellringer or a Foreman
	var flown: bool = bool(GameState.flags.get(StringName(str(R.sec("schedule", cfg).get("need_flag", "ho229_flown"))), false))
	if flown and R.due(r + 1, true, next_round, cfg) and not RoundManager.is_reserved(r + 1):
		RoundManager.reserve_round(r + 1)


func return_round(r: int) -> int:
	next_round = R.after_visit(r, true, cfg)
	return -1


# ================================================================== the visit

## The framework's begin (host) calls this: the ship, the beats, the airfield's stations.
func _begin() -> void:
	visit_round = event_round
	outcome = &""
	award_results.clear()
	crew.clear()
	crew_total = 0
	crew_spawned = 0
	crew_killed = 0
	elites_left = 0
	rng.seed = hash("totenvogel:%d:%d" % [event_round, visits])
	var humans: int = maxi(1, human_counts().y)
	if Net.replicating():
		Net.mirror(self, &"net_begin", [event_round, humans])
	_build_visit(humans)
	visits += 1
	spawn_t = t
	GLBus.boss_spawned.emit(StringName(KEY))
	if _pending_phase > 1:
		var p: int = _pending_phase
		_pending_phase = -1
		jump_to_phase(p)


## A client: the host's visit began (the same ship, bar, card and beats here).
func net_begin(r: int, humans: int) -> void:
	if not puppet:
		return
	event_round = r
	phase = Phase.ACTIVE
	t = 0.0
	_sched.clear()
	if hud == null or not is_instance_valid(hud):
		hud = BossHud.new()
		_map().add_child(hud)
	_build_visit(humans)


# The hull retires itself after its flyover. An old visit can finish deletion
# after the next ship has already been constructed.
func _forget_ship(retiring: TotenvogelShip) -> void:
	if retiring == ship:
		ship = null


func _build_visit(humans: int) -> void:
	if ship != null and is_instance_valid(ship):
		ship.queue_free()
	ship = TotenvogelShip.new()
	ship.tree_exiting.connect(_forget_ship.bind(ship), CONNECT_ONE_SHOT)
	ship.setup(self, humans, puppet)
	ship.lit_fn = _part_lit
	add_child(ship)
	ship.phase_changed.connect(_on_phase)
	ship.part_destroyed.connect(_on_part_destroyed)
	ship.came_down.connect(_on_came_down)
	_set_turnaround(true)
	_spawn_stations()
	if gondola_set != null and is_instance_valid(gondola_set):
		gondola_set.queue_free()
	gondola_set = TotenvogelGondola.new()
	gondola_set.set(&"encounter", self)
	add_child(gondola_set)
	var a: Dictionary = R.sec("arrival", cfg)
	at(float(a.get("siren_at", 0.5)), _siren)
	at(float(a.get("lights_at", 1.5)), _lights_up)
	at(float(a.get("card_at", 4.0)), _card)
	at(float(a.get("line_at", 7.5)), func() -> void:
		say("OPR_TV_ARRIVE")
		later(4.0, _squad_id("TV_ARRIVE")))
	var fl: FlakLine = FlakLine.find(get_tree())   # T-394: the Tower counts the crewed flak emplacements on the siren
	if fl != null:
		fl.on_visit(self)


## T-394: the flak line's own lines (flak_line.json "lines") are spoken like the encounter's.
func say(line_id: String, from: Node = null) -> void:
	var rec: Dictionary = FlakLine.line(line_id)
	if rec.is_empty() or GLVO.lines.has(line_id) or (cfg.get("lines", {}) as Dictionary).has(line_id):
		super.say(line_id, from)
		return
	lines_said.append(line_id)
	var text: String = str(rec.get("text", ""))
	GLBus.vo_line_started.emit(StringName(line_id), StringName(speaker_label(str(rec.get("speaker", "TOWER")))), text, maxf(1.6, float(text.length()) * 0.065))   # literal-ok: the subtitle time of HomageEncounter.say


func _siren() -> void:
	var e: Dictionary = R.sec("encounter", cfg)
	var key: String = str(e.get("siren", "a1_siren"))
	if AudioDirector.has_sound(key):
		AudioDirector.play_2d(key, float(e.get("siren_db", 4.0)))


func _lights_up() -> void:
	for s: Node in stations:
		if is_instance_valid(s) and s.has_method(&"sweep_up"):
			s.call(&"sweep_up")


func _card() -> void:
	if hud == null or not is_instance_valid(hud):
		return
	hud.title_card(str(cfg.get("name", "TOTENVOGEL")), str(cfg.get("small", "")), str(cfg.get("date_line", "")))
	hud.add_bar(KEY, ship, str(cfg.get("name", "TOTENVOGEL")), "")
	hud.add_pips(KEY)
	_update_sub()


func _update_sub() -> void:
	if hud != null and is_instance_valid(hud) and ship != null and is_instance_valid(ship) and hud.has_bar(KEY):
		hud.set_sub(KEY, "%s  ·  %s" % [ship.phase_name(), ship.phase_goal()] if ship.phase < R.DOWN else "")


## A squad line id for the nearest human's character (falls back to the tower's row of the same suffix).
func _squad_id(suffix: String) -> String:
	var codes: Dictionary = {"dutch": "DUT", "peg": "PEG", "deacon": "DEA", "wren": "WRN", "bolt": "BLT", "vendelin": "VEN"}
	var code: String = str(codes.get(String(GameState.character_id), "DUT"))
	var id: String = "%s_%s" % [code, suffix]
	if GLVO.lines.has(id) or (cfg.get("lines", {}) as Dictionary).has(id):
		return id
	return "OPR_" + suffix


## Every machine: the ship's phase changed (the bar's line, the tower's call).
func _on_phase(p: int) -> void:
	_update_sub()
	match p:
		R.ENGINES:
			say("OPR_TV_PHASE2")
		R.SPINE:
			say("OPR_TV_PHASE3")
		R.FALL:
			say("OPR_TV_PHASE4")
			_throw_boarders_clear()
	if puppet:
		return


func _on_part_destroyed(_part: TotenvogelPart, _by: int) -> void:
	if _part.kind == &"gondola":
		_last_crew_left = -1
	_crew_quiet_t = 0.0


func _on_came_down(air: bool) -> void:
	_update_sub()
	_remove_stations()
	if puppet:
		return
	if air:
		say("OPR_TV_AIRKILL")
		later(3.5, _squad_id("TV_DOWN"))
		_finish(&"air")
	else:
		say("OPR_TV_GROUND")
		_begin_ground_wave()


func _tick(delta: float) -> void:
	if puppet or ship == null or not is_instance_valid(ship):
		return
	if ship.phase == R.DOWN and outcome == &"" and not ship.air_kill:
		_tick_ground_wave(delta)
	var limit := minf(float(cfg.get("max_airborne_s", 240.0)), float(cfg.get("failsafe_seconds", 1020.0)))
	if ship.phase < R.FALL and boss_seconds() >= limit:
		ship.set_phase(R.FALL)


## The framework's bots-alone switch is the host's.
func _tick_bots_alone(delta: float, now: bool = false) -> void:
	if puppet:
		return
	super._tick_bots_alone(delta, now)


func _apply_squad_scale() -> void:
	if ship == null or not is_instance_valid(ship):
		return
	var m: Array[float] = CousinsRound.squad_mults(bots_alone, CousinsRound.bots_alone_cfg(cfg))
	ship.set_squad_scale(m[0], m[1])


## Explicit developer retreat: it turns away north; no reward; back return_after rounds later.
func _on_leave() -> void:
	outcome = &"left"
	outcomes.append(outcome)
	say("OPR_TV_LEFT")
	if ship != null and is_instance_valid(ship):
		ship.depart()
		if Net.replicating():
			Net.mirror(self, &"net_depart", [])
	_end_visit_common()


func net_depart() -> void:
	if puppet and ship != null and is_instance_valid(ship):
		ship.depart()
		if hud != null and is_instance_valid(hud):
			hud.strike(KEY, false)
		_end_visit_common()


## The end of a won visit (host): the bar struck, the round released, the rewards.
func _finish(kind: StringName) -> void:
	if outcome != &"":
		return
	outcome = kind
	outcomes.append(kind)
	phase = Phase.CLEARED
	# Releasing the hold may synchronously end the round and clear event_round.
	RoundManager.unreserve_round(event_round)
	next_round = R.after_visit(event_round, false, cfg)
	HomageBoss.sync_fight_flag(get_tree(), null)
	grant_rewards(kind)
	if Net.replicating():
		Net.mirror(self, &"net_finish", [String(kind)])
	_show_finish()
	RoundManager.stage(self, false)
	RoundManager.release_alive(reserved_left)
	reserved_left = 0
	print("[totenvogel] down (%s) at t=%.1f; next visit round %d" % [kind, t, next_round])


func net_finish(kind: String) -> void:
	if not puppet:
		return
	outcome = StringName(kind)
	_show_finish()


func _show_finish() -> void:
	if hud != null and is_instance_valid(hud):
		hud.strike(KEY, true)
	if outcome == &"ground":
		say("OPR_TV_GROUND_CLEAR")
	_end_visit_common()


func _end_visit_common() -> void:
	_set_turnaround(false)
	_remove_stations()
	_throw_boarders_clear()


## The ground crew's turnaround: encounter.turnaround_s while the ship is up (the airframe lost in the fight is back
## as soon); after the air kill's jet upgrade the usual wait x turnaround_mult for the rest of the match.
func _set_turnaround(fight: bool) -> void:
	var h: JetHub = JetHub.find(get_tree()) if is_inside_tree() else null
	if h == null:
		return
	h.turnaround_s_override = float(R.sec("encounter", cfg).get("turnaround_s", 8.0)) if fight else -1.0
	if bool(GameState.flags.get(StringName(str(R.sec("rewards", cfg).get("jet_upgrade", {}).get("flag", "totenvogel_upgrade"))), false)):
		h.turnaround_mult = float(R.sec("rewards", cfg).get("jet_upgrade", {}).get("turnaround_mult", 0.5))


# ================================================================== the ground wave (host)

var _last_crew_left := -1


func _begin_ground_wave() -> void:
	_last_crew_left = -1
	var gw: Vector2i = R.ground_wave(maxi(1, RoundManager.players), cfg)
	crew_total = gw.x + gw.y
	elites_left = gw.y
	crew_spawned = 0
	crew_killed = 0
	_crew_t = 0.0
	_crew_quiet_t = 0.0
	if hud != null and is_instance_valid(hud) and hud.has_bar(KEY):
		hud.set_sub(KEY, "THE CREW ARE OUT  ·  HOLD THE AIRFIELD")
	if Net.replicating():
		Net.mirror(self, &"net_ground", [crew_total])
	print("[totenvogel] it landed: the ground wave (%d crew, %d elites)" % [gw.x, gw.y])


func net_ground(total: int) -> void:
	if hud == null or not is_instance_valid(hud) or not hud.has_bar(KEY):
		return
	var goal := "CLEAR THE CREW"
	if ship.part_of(&"gondola", 0).is_alive():
		goal = "SHOOT THE GONDOLA  /  NORTH OF THE RUNWAY"
	hud.set_sub(KEY, "%s  /  %d CREW LEFT" % [goal, total])


func _tick_ground_wave(delta: float) -> void:
	var g: Dictionary = R.sec("ground_wave", cfg)
	crew = crew.filter(func(z: Variant) -> bool: return is_instance_valid(z) and (z as Zombie).is_active() and (z as Zombie).state != Zombie.State.DEAD)
	crew_killed = crew_spawned - crew.size()
	_crew_quiet_t += delta
	_crew_t -= delta
	if crew_spawned < crew_total and _crew_t <= 0.0:
		_crew_t = float(g.get("pack_gap_s", 3.5))
		for i: int in mini(int(g.get("pack", 6)), crew_total - crew_spawned):
			var z: Zombie = _spawn_crew(crew_spawned < elites_left)
			if z == null:
				break
			crew.append(z)
			crew_spawned += 1
			_crew_quiet_t = 0.0
	var left := crew_total - crew_spawned + crew.size()
	if left != _last_crew_left:
		net_ground(left)
		_last_crew_left = left
		if Net.replicating():
			Net.mirror(self, &"net_ground", [left])
	if left == 0 and ship.part_of(&"gondola", 0).dead:
		_finish(&"ground")
	elif R.stall_due(_crew_quiet_t, cfg) and crew_spawned >= crew_total:
		# nothing died for stall_s: the crew left are a straggler the round would wait on for ever
		for z: Variant in crew:
			if is_instance_valid(z):
				(z as Zombie).take_damage(1.0e9, &"torso", &"totenvogel", 0, &"explosive")
		crew.clear()


## One of the crew from the field's own spawn points: an extra spawn (the round cannot end while it stands).
func _spawn_crew(elite: bool) -> Zombie:
	if director == null or director.free_count() <= 0:
		return null
	var g: Dictionary = R.sec("ground_wave", cfg)
	var pts: Array = (R.sec("attacks", cfg).get("crew_drop", {}) as Dictionary).get("spots", [])
	if pts.is_empty():
		return null
	var p2: Vector2 = R.v2(pts[rng.randi() % pts.size()])
	var at_pos: Vector3 = Vector3(p2.x + rng.randf_range(-4.0, 4.0), 0.0, p2.y + rng.randf_range(-4.0, 4.0))
	var kit: String = str(g.get("kit", "sq:airship_crew"))
	var tag: String = SoldierKits.tag_of(kit.trim_prefix("sq:"), rng.randi() % 100000, false) if kit.begins_with("sq:") else kit
	var z: Zombie = director.rise_at(at_pos, tag, 1.6)
	if z == null:
		return null
	if elite:
		z.max_hp *= float(g.get("elite_hp_mult", 6.0))
		z.hp = z.max_hp
		z.set_meta(&"totenvogel_elite", true)
	return z


# ================================================================== rewards (host)

func grant_rewards(kind: StringName) -> void:
	var pids: Array = []
	var humans: Array = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p.is_companion:
			continue
		pids.append(p.player_id)
		if not p.is_bot:
			humans.append(p.player_id)
	var plan: Dictionary = R.reward_plan(kind, pids, humans, cfg)
	last_plan = plan
	for pid: Variant in plan["tier_pids"]:
		award_results[int(pid)] = PerkManager.award_tier(int(pid), StringName(str(plan["source"])), int(plan["tier_scrip"]))
	for pid: Variant in (plan["scrip"] as Dictionary).keys():
		Economy.grant(int(pid), int(plan["scrip"][pid]))
	if bool(plan["jet_upgrade"]):
		var up: Dictionary = R.sec("rewards", cfg).get("jet_upgrade", {})
		GameState.set_flag(StringName(str(up.get("flag", "totenvogel_upgrade"))), true)
		_set_turnaround(false)
		apply_upgrade_to_flights()
		if Net.replicating():
			Net.mirror(self, &"net_upgrade", [])
	if str(plan["archive"]) != "":
		GLBus.intel_found.emit(StringName(str(plan["archive"])))
		if Net.replicating():
			Net.mirror(self, &"net_archive", [str(plan["archive"])])
	if str(plan["medal"]) != "":
		for pid: Variant in plan["medal_pids"]:
			Net.send_medal(int(pid), str(plan["medal"]))
	print("[totenvogel] rewards (%s): %s" % [kind, str(award_results)])


func net_upgrade() -> void:
	apply_upgrade_to_flights()


func net_archive(id: String) -> void:
	if puppet:
		GLBus.intel_found.emit(StringName(id))


## The jet upgrade on flights already in the air on this machine (a new flight takes it in TotenvogelJetMod.jet_start).
func apply_upgrade_to_flights() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"jet_flights"):
		var w: Object = JetMods.find(n, &"JetWeapons")
		var m: Object = JetMods.find(n, &"TotenvogelJetMod")
		if m != null and m.has_method(&"upgrade") and w != null:
			m.call(&"upgrade", w)


# ================================================================== the stations and the boarding (steps 4 and 5)

func _spawn_stations() -> void:
	_remove_stations()
	var sc: Variant = load("res://gravelight/enemies/totenvogel/totenvogel_station.gd") if ResourceLoader.exists("res://gravelight/enemies/totenvogel/totenvogel_station.gd") else null
	if not (sc is GDScript):
		return
	var st: Dictionary = R.sec("stations", cfg)
	var rows: Array = [["flak", st.get("flak_gun", {}), 0]]
	var i: int = 0
	for l: Variant in st.get("searchlights", []):
		rows.append(["light", l, i])
		i += 1
	for row: Array in rows:
		var s: Node3D = (sc as GDScript).new()
		s.set(&"kind", StringName(str(row[0])))
		s.set(&"row", row[1])
		s.set(&"encounter", self)
		s.name = "Station_%s_%d" % [str(row[0]), int(row[2])]
		_map().add_child(s)
		stations.append(s)


func _remove_stations() -> void:
	for s: Variant in stations:
		if is_instance_valid(s):
			if (s as Node).has_method(&"release_all"):
				(s as Node).call(&"release_all")
			(s as Node).queue_free()
	stations.clear()


## Is `part` held in one of the searchlights' beams (host: the operators' aims)?
func _part_lit(part: TotenvogelPart) -> bool:
	for s: Variant in stations:
		if is_instance_valid(s) and (s as Node).has_method(&"lights") and bool((s as Node).call(&"lights", part)):
			return true
	return false


func _throw_boarders_clear() -> void:
	if gondola_set != null and is_instance_valid(gondola_set) and gondola_set.has_method(&"throw_clear"):
		gondola_set.call(&"throw_clear")


# ================================================================== dev / smokes

## Jumps the ship to phase `p` (host): the parts the earlier phases needed are destroyed.
func jump_to_phase(p: int) -> void:
	if ship == null or not is_instance_valid(ship) or puppet:
		return
	while ship.phase < mini(p, R.FALL) and ship.phase < R.DOWN:
		var k: StringName = StringName(str(R.phase_cfg(ship.phase, cfg).get("end_kind", "")))
		var need: int = int(R.phase_cfg(ship.phase, cfg).get("end_dead", 1))
		for part: TotenvogelPart in ship.parts:
			if int(ship.dead.get(k, 0)) >= need:
				break
			if part.kind == k and not part.dead:
				ship._kill(part, 0)
		ship.advance()


func _cmd(a: PackedStringArray) -> String:
	var what: String = a[0] if not a.is_empty() else "start"
	match what:
		"start":
			if puppet:
				return "Only the host can call the airship."
			start_now()
			return "Totenvogel: %s." % ("it comes now" if phase == Phase.ACTIVE else "it comes at the next round's start")
		"phase":
			if puppet or ship == null or not is_instance_valid(ship):
				return "No airship up (start it first)."
			jump_to_phase(int(a[1]) if a.size() > 1 else 2)
			return "Totenvogel: phase %d." % ship.phase
		"land":
			if puppet or ship == null or not is_instance_valid(ship):
				return "No airship up."
			jump_to_phase(R.FALL)
			ship.fall_t = maxf(ship.fall_t, R.f("fall", "seconds", 55.0, cfg) - 3.0)
			return "Totenvogel: it lands in 3 s."
		"leave":
			leave()
			return "Totenvogel: it turns away."
		_:
			if ship == null or not is_instance_valid(ship):
				return "Totenvogel: not up (next visit round %d; the jet flown: %s)." % [next_round, str(GameState.flags.get(&"ho229_flown", false))]
			return "Totenvogel: phase %d (%s), %.0f s in, dead %s, at %s" % [ship.phase, ship.phase_name(), ship.phase_t, str(ship.dead), str(ship.global_position.round())]
