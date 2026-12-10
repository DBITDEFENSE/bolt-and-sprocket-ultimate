class_name KolossRound
extends HomageEncounter
## DER KOLOSS's round director (T-409; data/gravelight/bosses/koloss.json "der_koloss"; the boss is Koloss). One node
## on a map whose id has a row in schedule.maps ({first_round, every}); MapRoot attaches it (KolossRound.attach), host
## / solo only (a co-op client sees the framework's generic puppet, as with every homage boss).
## "Every now and then": it comes on its first round, and after each fight (killed or not) again `every` rounds
## after the round it was fought on; a round another event holds (a horse, the Cousins, PAUL: RoundManager's
## reservations), a Foreman round or a Bellringer round moves it on by one (never more than max_skip). It is a
## HomageEncounter, so a Koloss round works as the other boss rounds do: the round is reserved (no Bellringer, no
## Foreman lands on it), the horde keeps coming at horde_fraction, the boss holds the round open until it dies or
## leaves, the bots-alone scaling, the fail-safe (failsafe_seconds after it came up it sinks back into the ground;
## then it is due return_after rounds later), the rewards (Scrip each, the drops where it fell).
## The arrival is felt before it is seen: the ground shakes and a far roar at rumble_at, the Operator's warning, a
## closer roar at roar_at, then it tears up out of the ground at a spawn point in a zone next to the squad's
## (ZombieDirector._boss_point, the Foreman's) at spawn_at, and the title card stamps as it rises.

var plan: Dictionary = {}       # this map's schedule row
var fights: int = 0             # rounds it began on (the smoke, tests)
var kills: int = 0
var drops_spawned: Array = []
var _last_fought: int = -1
var _card_done: bool = false


# ================================================================== pure rules (unit-tested)

static func table() -> Dictionary:
	return Koloss.table()


## The schedule row for a map ({} when it never comes there).
static func plan_for(map_id: StringName, c: Dictionary) -> Dictionary:
	var maps: Dictionary = ((c.get("schedule", {}) as Dictionary).get("maps", {}) as Dictionary)
	var v: Variant = maps.get(String(map_id), {})
	return v if v is Dictionary else {}


## The first round from `want` on that nobody holds (`taken`: round -> true), at most `max_skip` rounds on.
static func free_round(want: int, taken: Dictionary, max_skip: int) -> int:
	var r: int = want
	var guard: int = 0
	while taken.has(r) and guard < maxi(0, max_skip):
		r += 1
		guard += 1
	return r


## The rounds it would come on over a match up to `upto` when every fight ends on its round and nothing is ever
## taken but `taken` (the schedule as data says it; the smoke and the tests read it).
static func schedule(row: Dictionary, upto: int, taken: Dictionary, max_skip: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var every: int = maxi(1, int(row.get("every", 8)))
	var r: int = free_round(int(row.get("first_round", 12)), taken, max_skip)
	while r <= upto and out.size() < 200:
		out.append(r)
		r = free_round(r + every, taken, max_skip)
	return out


static func enabled_in(c: Dictionary) -> bool:
	return bool(c.get("enabled", true)) and not EggMode.on()   # T-181: no boss rounds in Easter Egg Mode


## One director on a map with a schedule row (host / solo). Returns it or null.
static func attach(map: Node) -> KolossRound:
	if Net.is_client():
		return null
	var mid: StringName = map.get("map_id") if map.get("map_id") != null else GameState.map_id
	var c: Dictionary = Koloss.block_cfg()
	var row: Dictionary = plan_for(mid, c)
	if row.is_empty():
		return null
	var kr: KolossRound = KolossRound.new()
	kr.plan = row
	kr.file_key = "bosses/koloss"
	kr.boss_id = "der_koloss"
	kr.fcfg = Koloss.table()
	kr.cfg = c
	kr.name = "KolossRound"
	kr.director = map.get("director") as ZombieDirector
	map.add_child(kr)
	return kr


# ================================================================== the schedule

func enabled() -> bool:
	return enabled_in(cfg)


func _max_skip() -> int:
	return int((cfg.get("schedule", {}) as Dictionary).get("max_skip", 6))


## RoundManager's reserved rounds other than this encounter's own.
func _taken() -> Dictionary:
	var out: Dictionary = {}
	for r: Variant in RoundManager._reserved.keys():
		if int(r) != event_round:
			out[int(r)] = true
	return out


func first_round() -> int:
	return free_round(int(plan.get("first_round", 12)), _taken(), _max_skip())


func return_round(r: int) -> int:
	return _next_slot(r + maxi(1, int(cfg.get("return_after", 3))))


## Its next slot from `want`: a free round, never one already played.
func _next_slot(want: int) -> int:
	var w: int = maxi(want, RoundManager.current_round + 1)
	var prev: int = event_round
	event_round = -1   # (its own reservation is not "taken")
	var r: int = free_round(w, _taken(), _max_skip())
	event_round = prev
	return r


func _on_round_started(r: int, special: bool) -> void:
	# a round it missed (a campaign carried the match past it, a debug jump): it comes two rounds on instead
	if Net.is_authority() and phase == Phase.IDLE and event_round > 0 and r > event_round and enabled():
		RoundManager.unreserve_round(event_round)
		event_round = _next_slot(r + 2)
		RoundManager.reserve_round(event_round)
		print("[der_koloss] missed its round: next %d" % event_round)
		return
	super._on_round_started(r, special)


func _round_over() -> void:
	var was_cleared: bool = phase == Phase.CLEARED
	super._round_over()
	if boss != null and is_instance_valid(boss) and boss.state == Zombie.State.DEAD:
		boss.cleanup()   # the body goes with the round (as the horses' do)
	if was_cleared:
		# killed: the next visit `every` rounds after the round it was fought on
		phase = Phase.IDLE
		event_round = _next_slot(maxi(_last_fought, 1) + maxi(1, int(plan.get("every", 8))))
		if enabled():
			RoundManager.reserve_round(event_round)
		print("[der_koloss] next on round %d" % event_round)


# ================================================================== the arrival

func _begin() -> void:
	var a: Dictionary = cfg.get("arrival", {})
	fights += 1
	_last_fought = event_round
	_card_done = false
	at(float(a.get("rumble_at", 0.5)), func() -> void:
		_rumble(float(a.get("shake", 0.35)))
		AudioDirector.play_2d("boss_roar_low", -10.0, 0.0)
		say("koloss_warn"))
	at(float(a.get("roar_at", 3.5)), func() -> void:
		_rumble(float(a.get("shake", 0.35)) * 1.6)
		AudioDirector.play_2d("boss_roar_low", -3.0, 0.0))
	at(float(a.get("spawn_at", 6.5)), _spawn)


## The ground shaking under every local player (the boss is not up yet: no kit to do it).
func _rumble(strength: float) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_local and not p.is_bot:
			p.set("_shake", maxf(float(p.get("_shake")), strength))
			Effects.dust_puff(p.global_position + Vector3.UP * 0.05, "ground", 6)


## Where it comes up: a ground spawn in a zone next to the squad's (the Foreman's rule), else a reachable point.
func arrival_point() -> Vector3:
	var at_pos: Vector3 = Vector3.INF
	if director != null:
		at_pos = director._boss_point()
		if at_pos != Vector3.INF:
			at_pos = director._snap(at_pos)
	if at_pos == Vector3.INF:
		var lp: Player = null
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			if n is Player and (n as Player).is_alive():
				lp = n as Player
				break
		if lp != null:
			var rid: RID = lp.get_world_3d().navigation_map
			at_pos = NavigationServer3D.map_get_closest_point(rid, lp.global_position + lp.global_basis.z * 10.0)
	return at_pos


func _spawn() -> void:
	var at_pos: Vector3 = arrival_point()
	if at_pos == Vector3.INF or director == null:
		print("[der_koloss] nowhere to come up: the round plays on without it")
		leave()
		return
	var b: Koloss = Koloss.new()
	adopt(b, Koloss.health_for(event_round, RoundManager.players, cfg), at_pos)
	print("[der_koloss] comes up at %s (hp %d, round %d, %d players' scaling)" % [str(at_pos.snapped(Vector3.ONE * 0.1)), int(b.max_hp), RoundManager.current_round, RoundManager.players])
	var card: float = float((cfg.get("arrival", {}) as Dictionary).get("card_s", 1.0))
	at(t + card, _show_card)


func koloss() -> Koloss:
	return boss as Koloss if boss != null and is_instance_valid(boss) else null


func _show_card() -> void:
	if _card_done:
		return
	_card_done = true
	if hud != null and is_instance_valid(hud):
		var big: String = str(cfg.get("name", "DER KOLOSS"))
		var small: String = str(cfg.get("small", ""))
		hud.title_card(big, small, str(cfg.get("date_line", "")))
		hud.add_bar(boss_id, boss, big, small)


func speaker_label(spk: String) -> String:
	return "OPERATOR" if spk == "OPR" else spk


# ================================================================== the death, the rewards, the fail-safe

func _on_boss_died() -> void:
	kills += 1
	var at_pos: Vector3 = boss.death_pos if boss != null and is_instance_valid(boss) else Vector3.ZERO
	if hud != null and is_instance_valid(hud):
		hud.strike(boss_id, true)
	var rw: Dictionary = cfg.get("rewards", {})
	if str(rw.get("flag", "")) != "":
		GameState.set_flag(StringName(str(rw["flag"])), true)
	var plan_r: Dictionary = HomageEncounter.reward_plan(cfg, GameState.player_ids)
	grant_plan(plan_r)
	var i: int = 0
	for d: Variant in plan_r["drops"]:
		var n: Node3D = PowerupManager.spawn(StringName(str(d)), at_pos + Vector3(2.0 + 0.9 * float(i), 0.3, 1.2))
		if n != null:
			drops_spawned.append(str(d))
		i += 1
	later(4.0, "koloss_down")
	print("[der_koloss] down: %d Scrip each, drops %s" % [int(rw.get("scrip_per_player", 1500)), str(plan_r["drops"])])


func _on_leave() -> void:
	say("koloss_left")

