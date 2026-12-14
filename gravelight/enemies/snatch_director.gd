extends Node
## T-420 (Claude Zombies UPDATE 36 §7): when the snatching Nachtmahr comes, and for whom. The host's; built by
## the Deep on Map 0 (TheDeep._ready). A round may get one (SnatchRules.round_chance: from first_round, more on
## special rounds and on Nightmare); it comes tries_s into the round or later, one at a time, cooldown_s apart,
## for a player SnatchRules lets it take (the yard well's climbers weigh more). Numbers: data/gravelight/snatch.json.

const Snatcher := preload("res://gravelight/enemies/snatcher.gd")
const SCRIPT_PATH: String = "res://gravelight/enemies/snatcher.gd"

var map: MapRoot = null
var armed: bool = false
var cooldown: float = 0.0
var current: Node3D = null
var snatches: int = 0          # tests, the log
var last_refusals: Dictionary = {}   # pid -> why not, at the last try (tests, the overlay)
var _try_t: float = 0.0


func setup(m: MapRoot) -> void:
	map = m
	name = "SnatchDirector"
	add_to_group(&"snatch_director")
	SnatchRules.reset()
	if not GLBus.round_started.is_connected(_on_round_started):
		GLBus.round_started.connect(_on_round_started)


func _exit_tree() -> void:
	if GLBus.round_started.is_connected(_on_round_started):
		GLBus.round_started.disconnect(_on_round_started)


func _on_round_started(round_n: int, special: bool) -> void:
	if not Net.is_authority():
		return
	var c: Dictionary = Snatcher.cfg()
	var mode: String = str(GLSettings.values.get("fear", "normal"))
	armed = randf() < SnatchRules.round_chance(round_n, special, mode, c)
	_try_t = float(c.rounds.tries_s) + randf_range(0.0, 14.0)


func _process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if not armed or not Net.is_authority() or map == null:
		return
	if current != null and is_instance_valid(current):
		return
	current = null
	if RoundManager.state != RoundManager.State.ROUND or cooldown > 0.0:
		return
	_try_t -= delta
	if _try_t > 0.0:
		return
	_try_t = float(Snatcher.cfg().rounds.tries_s)
	var p: Player = pick()
	if p != null:
		send(p)


## The one it goes for now (null: nobody it may take).
func pick() -> Player:
	var c: Dictionary = Snatcher.cfg()
	var all: Array = map.players.values()
	var pool: Array = []
	var weights: Array = []
	var total: float = 0.0
	last_refusals.clear()
	for v: Variant in all:
		var p: Player = v as Player
		if p == null:
			continue
		var why: String = SnatchRules.refusal(p, all, c, SnatchRules.open_sky(p, c))
		if why != "":
			last_refusals[p.player_id] = why
			continue
		var w: float = SnatchRules.well_weight(p.global_position, c)
		pool.append(p)
		weights.append(w)
		total += w
	if pool.is_empty():
		return null
	var r: float = randf() * total
	for i: int in pool.size():
		r -= float(weights[i])
		if r <= 0.0:
			return pool[i] as Player
	return pool.back() as Player


## Sends it for `p`: it comes in high from one side and circles.
func send(p: Player) -> Node3D:
	var c: Dictionary = Snatcher.cfg()
	var s: Node3D = Snatcher.new()
	s.set(&"victim_pid", p.player_id)
	map.add_child(s)
	var ang: float = randf() * TAU
	s.global_position = p.global_position + Vector3(cos(ang) * 60.0, float(c.approach.circle_alt_m) + 12.0, sin(ang) * 60.0)
	if Net.replicating():
		Net.session.spawn_dynamic(s, SCRIPT_PATH, {"victim_pid": p.player_id})
	s.call(&"begin")
	current = s
	cooldown = float(c.caps.cooldown_s)
	armed = false
	snatches += 1
	return s
