extends Node
## T-421 (Claude Zombies UPDATE 36 §8, "fear lands when it's personal"): the local player's own body in the Deep,
## and the squad's voice around it. Presentation only, on each peer for its own player; built by TheDeep.
##   - breath: faster and louder in the dark (power off, below dark.below_y) and after a grab or a snatch (shaken_t)
##   - heartbeat: in tight spots (a narrow drift, a crouch below the Undercroft), on the rope ladder, after a scare
##   - hands: the gun's sway shakes after a scare and a little in the dark (x the camera-motion setting)
##   - a sharp breath when a lamp dies within gasp.near_m (the power trip's wave)
##   - the score quiets with depth (AudioDirector.set_depth_db), the body gets louder
##   - voices: the first time down (DEEP_FIRST), the lights going (LIGHTS_OUT), and a squadmate calling your name
##     when you have been away from everyone for a while (SQ_CALL_<you>, heard at their body, far off)
## Numbers: data/gravelight/fear.json "body".

const Passage := preload("res://gravelight/world/deep_passage.gd")

var deep: Node = null
var breath_db: float = -60.0       # where the loops are (tests)
var heart_db: float = -60.0
var music_db: float = 0.0
var tremor: float = 0.0
var gasps: int = 0
var _b: Dictionary = {}
var _breath: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _was_lit: bool = true
var _gasp_cd: float = 0.0
var _last_now: float = 0.0
var _first_said: Dictionary = {}   # pid -> true (the first time down, once a match)
var _alone_t: float = 0.0
var _call_cd: float = 0.0
var _t: float = 0.0


func setup(d: Node) -> void:
	deep = d
	name = "DeepBody"
	_b = (GLData.table("fear") as Dictionary).get("body", {})


func _exit_tree() -> void:
	AudioDirector.set_depth_db(0.0)


## Pure: the score's dB at floor height `y` (fear.json body.music: [y, dB] pairs from the top down, linear between).
static func music_at(y: float, pairs: Array) -> float:
	if pairs.is_empty():
		return 0.0
	var prev: Array = pairs[0]
	if y >= float(prev[0]):
		return float(prev[1])
	for i: int in range(1, pairs.size()):
		var cur: Array = pairs[i]
		if y >= float(cur[0]):
			var k: float = (y - float(prev[0])) / (float(cur[0]) - float(prev[0]))
			return lerpf(float(prev[1]), float(cur[1]), k)
		prev = cur
	return float(prev[1])


## Pure: levels below the Undercroft (0 above it, 1 in the Galleries, 2 in the Workings, 3 at the Bottom).
static func depth_level(y: float) -> int:
	if y > -6.0:
		return 0
	if y > -15.0:
		return 1
	if y > -23.0:
		return 2
	return 3


## Pure: the breath's and the heart's target dB from the moment's facts.
static func targets(dark: bool, shaken: float, tight: bool, ladder: bool, level: int, b: Dictionary) -> Vector2:
	var B: Dictionary = b.breath
	var H: Dictionary = b.heart
	var off_b: float = float(B.off_db)
	var off_h: float = float(H.off_db)
	var br: float = off_b
	var hr: float = off_h
	if dark:
		br = maxf(br, float(B.dark_db))
		hr = maxf(hr, float(H.dark_db))
	if shaken > 0.0:
		br = maxf(br, float(B.shaken_db))
		hr = maxf(hr, float(H.shaken_db))
	if tight:
		hr = maxf(hr, float(H.tight_db))
	if ladder:
		hr = maxf(hr, float(H.ladder_db))
	var louder: float = float(b.depth_body_db) * float(level)
	if br > off_b:
		br += louder
	if hr > off_h:
		hr += louder
	return Vector2(br, hr)


func _process(delta: float) -> void:
	if deep == null or _b.is_empty():
		return
	var map: MapRoot = deep.get(&"map") as MapRoot
	var p: Player = map.player if map != null else null
	if p == null or not is_instance_valid(p) or p.spectating or p.is_bot:
		_fade_out(delta)
		return
	_t += delta
	var at: Vector3 = p.global_position
	var lit: bool = GameState.has_flag(&"deep_light")
	var dark_cfg: Dictionary = (GLData.table("fear") as Dictionary).get("dark", {})
	var dark: bool = at.y < float(dark_cfg.get("below_y", -6.0)) and not lit
	var level: int = depth_level(at.y)
	var tight: bool = _tight(p)
	var ladder: bool = p.carry != null and is_instance_valid(p.carry) and p.carry.get_script() == Passage
	var want: Vector2 = targets(dark, p.shaken_t, tight, ladder, level, _b) if at.y < -1.5 or p.shaken_t > 0.0 else Vector2(float(_b.breath.off_db), float(_b.heart.off_db))
	var k: float = 1.0 - exp(-delta / maxf(0.05, float(_b.ease_s)))
	breath_db = lerpf(breath_db, want.x, k)
	heart_db = lerpf(heart_db, want.y, k)
	_loops(dark)
	# the score: quieter the deeper (eased)
	var m: float = music_at(at.y, _b.music) if at.y < -1.5 else 0.0
	music_db = lerpf(music_db, m, k)
	AudioDirector.set_depth_db(music_db if absf(music_db) > 0.05 else 0.0)
	# the hands
	var H: Dictionary = _b.hands
	tremor = float(H.shaken_amp) * clampf(p.shaken_t / 3.0, 0.0, 1.0) + (float(H.dark_amp) if dark else 0.0)
	var cms: float = p.camera_motion_scale()
	if tremor > 0.01 and cms > 0.0:
		var hz: float = float(H.hz)
		p.shake_hands(Vector2(sin(_t * hz * 1.3) + sin(_t * hz * 0.71), cos(_t * hz) + sin(_t * hz * 1.9)) * 0.5 * tremor * cms)
	# a lamp dying beside you: a sharp breath
	_gasp_cd = maxf(0.0, _gasp_cd - delta)
	_watch_lamps(p, at)
	# the lights going out (once per trip)
	if _was_lit and not lit and at.y < -2.0:
		GLVO.say_as(p.player_id, "LIGHTS_OUT", 1.0)
	_was_lit = lit
	_squad(p, at, delta)


func _tight(p: Player) -> bool:
	var at: Vector3 = p.global_position
	if at.y > -2.0:
		return false
	if p.crouching or p.prone:
		return true
	var gen: RefCounted = deep.get(&"gen") as RefCounted
	if gen == null:
		return false
	var best: float = INF
	var width: float = 4.0
	for centre: Vector3 in gen.get(&"bays"):
		if absf(centre.y - at.y) > 2.5:
			continue
		var d: float = Vector2(centre.x - at.x, centre.z - at.z).length()
		if d < best:
			best = d
			width = float(gen.call(&"bay_width", centre))
	return best < 5.0 and width <= float(_b.heart.tight_width_m)


func _loops(dark: bool) -> void:
	if _breath == null:
		_breath = AudioDirector.make_loop_2d(str(_b.breath.key), self, float(_b.breath.off_db))
	if _heart == null:
		_heart = AudioDirector.make_loop_2d(str(_b.heart.key), self, float(_b.heart.off_db))
	for pair: Array in [[_breath, breath_db, float(_b.breath.off_db)], [_heart, heart_db, float(_b.heart.off_db)]]:
		var pl: AudioStreamPlayer = pair[0]
		if pl == null:
			continue
		var db: float = float(pair[1])
		var on: bool = db > float(pair[2]) + 3.0
		if on and not pl.playing:
			pl.play()
		elif not on and pl.playing:
			pl.stop()
		pl.volume_db = db
	if _breath != null:
		_breath.pitch_scale = float(_b.breath.dark_pitch) if dark else 1.0


func _fade_out(delta: float) -> void:
	var k: float = 1.0 - exp(-delta * 2.0)
	music_db = lerpf(music_db, 0.0, k)
	AudioDirector.set_depth_db(music_db if absf(music_db) > 0.05 else 0.0)
	for pl: AudioStreamPlayer in [_breath, _heart]:
		if pl != null and pl.playing:
			pl.stop()


func _watch_lamps(p: Player, at: Vector3) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var dying: Dictionary = deep.get(&"dying") as Dictionary
	var G: Dictionary = _b.gasp
	if dying != null and _gasp_cd <= 0.0:
		for lamp: Variant in dying.keys():
			if not is_instance_valid(lamp):
				continue
			var t: float = float(dying[lamp])
			if t > _last_now and t <= now and (lamp as Node3D).global_position.distance_to(at) < float(G.near_m):
				AudioDirector.play_2d(str(G.key), float(G.db), 0.06)
				_gasp_cd = float(G.cooldown_s)
				gasps += 1
				break
	_last_now = now


## The squad's voice: the first time down, and a name called when you've been away from everyone a while.
func _squad(p: Player, at: Vector3, delta: float) -> void:
	var S: Dictionary = _b.squad
	if at.y < float(S.first_deep_below_y) and not _first_said.has(p.player_id):
		_first_said[p.player_id] = true
		GLVO.say_as(p.player_id, "DEEP_FIRST", 1.0)
	_call_cd = maxf(0.0, _call_cd - delta)
	var mates: Array = []
	var nearest: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var o: Player = n as Player
		if o == null or o == p or o.spectating or o.downed:
			continue
		mates.append(o)
		nearest = minf(nearest, o.global_position.distance_to(at))
	if mates.is_empty() or at.y > -2.0 or nearest < float(S.separated_m):
		_alone_t = 0.0
		return
	_alone_t += delta
	if _alone_t >= float(S.separated_s) and _call_cd <= 0.0:
		_call_cd = float(S.call_every_s)
		var caller: Player = mates[randi() % mates.size()] as Player
		GLVO.say_as(caller.player_id, "SQ_CALL_%s" % String(GLVO.speaker_of(p.player_id)), 1.0)
