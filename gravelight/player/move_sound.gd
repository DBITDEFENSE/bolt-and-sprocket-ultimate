class_name MoveSound
extends Node
## UPDATE 25 (T-354): the sounds of the local player's own movement that are not a footfall: gear rattle on every
## step (stepped one-shots, louder with speed, quiet crouched, silent prone / sliding / creeping), cloth when a sprint
## starts or stops and when the sights come up or down, and the dolphin dive's whoosh, thud, grunt and get-up cloth.
## Owned by Effects (a child node); it READS Player.sprinting, Player.diving and WeaponHolder.ads_t, nothing in the
## player or the holder calls it except Player._footstep (the rattle on each step). Every number is
## gunfeel.json move_sound; the loudness of the sounds themselves is audio.json (u25_sound_levels.py).
##
## The dive: when Player.diving flips true the whoosh plays, when it flips false (the belly landing) the thud and the
## grunt, and the get-up cloth a moment later. If Player.diving never exists or never flips nothing plays. The lead may
## also call MoveSound.dive_cue(&"launch" / &"land" / &"getup") from the dive's code: a cue played within `dive.gap_s`
## of the same cue is not played twice.

const EPS: float = 0.001   # a speed span below this is no span
static var instance: MoveSound = null

var _player: Node = null
var _find_t: float = 0.0
var _clock: float = 0.0
var _was_sprint: bool = false
var _sprint_time: float = 0.0
var _winded: AudioStreamPlayer
var _winded_level: float = 0.0
var _winded_db: float
var _ads_prev: float = 0.0
var _aim_armed: bool = false
var _was_diving: bool = false
var _getup_in: float = -1.0
var _last: Dictionary = {}     # cue name -> the clock it last played at
## Tests: every key played is appended here.
var played: PackedStringArray = PackedStringArray()
var record: bool = false


static func cfg() -> Dictionary:
	return GLData.table("gunfeel")["move_sound"]


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		if is_instance_valid(AudioDirector):
			AudioDirector.stage_mix.set_downed(false)
		instance = null


# ------------------------------------------------------------------------------------------ gear rattle

## The level of a footfall's rattle in dB (AudioDirector.SILENT_DB = none). `stance`: &"stand", &"crouch", &"prone",
## &"slide". Silent prone and sliding, silent below `min_speed`, silent crouch-walking below `crouch_silent_below`.
static func rattle_db(speed: float, stance: StringName, sprinting: bool) -> float:
	var r: Dictionary = cfg()["rattle"]
	if stance == &"prone" or stance == &"slide" or speed < float(r["min_speed"]):
		return AudioDirector.SILENT_DB
	if stance == &"crouch" and speed < float(r["crouch_silent_below"]):
		return AudioDirector.SILENT_DB
	var t: float = clampf((speed - float(r["min_speed"])) / maxf(EPS, float(r["full_speed"]) - float(r["min_speed"])), 0.0, 1.0)
	var db: float = lerpf(float(r["db_slow"]), float(r["db_full"]), t) + float(r["level_db"])
	if sprinting:
		db += float(r["sprint_extra_db"])
	if stance == &"crouch":
		db += float(r["crouch_db"])
	return db


## One footfall of the local player (Player._footstep calls this): the gear moves with the step.
static func step(p: Node) -> void:
	if p == null or not bool(p.get("is_local")):
		return
	var v: Vector3 = p.get("velocity")
	var stance: StringName = &"stand"
	if bool(p.get("prone")):
		stance = &"prone"
	elif bool(p.get("sliding")):
		stance = &"slide"
	elif bool(p.get("crouching")):
		stance = &"crouch"
	var sprinting: bool = bool(p.get("sprinting"))
	var db: float = rattle_db(Vector2(v.x, v.z).length(), stance, sprinting)
	if db <= AudioDirector.SILENT_DB:
		return
	var r: Dictionary = cfg()["rattle"]
	var key: String = str(r["key_sprint"] if sprinting else r["key"])
	if instance != null and instance.record:
		instance.played.append(key)
	AudioDirector.play_2d(key, db, float(r["jitter"]))


# ------------------------------------------------------------------------------------------ edges: cloth and dive

func _process(delta: float) -> void:
	_find_t -= delta
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = null
		_sprint_time = 0.0
		_update_listener(null, delta)
		if _find_t > 0.0:
			return
		_find_t = float(cfg()["cloth"]["min_gap_s"])
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			if bool(n.get("is_local")) and not bool(n.get("is_bot")):
				_player = n
				break
		if _player == null:
			return
	var holder: Variant = _player.get("weapons")
	var ads: float = float(holder.get("ads_t")) if holder != null else 0.0
	var keys: PackedStringArray = feed(delta, bool(_player.get("sprinting")), ads, bool(_player.get("diving")))
	_play(keys)
	_update_listener(_player as Player, delta)


## Keep the local character's strain under the gear. Hurt breathing and fear sequences have their
## own directors, so this loop gets out of their way. Stop immediately on map exit or spectating.
func _update_listener(listener: Player, delta: float) -> void:
	var live: bool = listener != null and not listener.spectating and GameState.phase == GameState.Phase.PLAYING
	AudioDirector.stage_mix.set_downed(live and listener.downed)
	var envelope: Dictionary = cfg()["winded"]
	var allow: bool = live and not listener.downed and not listener.ambush_held and listener.shaken_t <= 0.0 and listener.health_fraction() >= float(envelope["min_health"])
	var running: float = _sprint_time if allow and listener.sprinting else 0.0
	_winded_level = winded_level(_winded_level, delta, running) if allow else 0.0
	if _winded_level <= 0.0:
		if _winded != null and _winded.playing:
			_winded.stop()
		return
	if _winded == null:
		_winded = AudioDirector.make_loop_2d("player_breath_fast", self, float(envelope["trim_db"]))
		if _winded == null:
			return
		_winded_db = _winded.volume_db
	_winded.volume_db = _winded_db + linear_to_db(maxf(EPS, _winded_level))
	if not _winded.playing:
		_winded.play()


static func winded_level(previous: float, delta: float, sprint_seconds: float) -> float:
	var envelope: Dictionary = cfg()["winded"]
	var target: float = smoothstep(float(envelope["start_s"]), float(envelope["peak_s"]), sprint_seconds)
	return move_toward(previous, target, delta * float(envelope["attack_per_s" if target > 0.0 else "release_per_s"]))


## One frame of the edge detector: what to play now (cue keys). Pure state in, keys out (tests drive it).
func feed(delta: float, sprinting: bool, ads_t: float, diving: bool) -> PackedStringArray:
	_clock += delta
	var out: PackedStringArray = PackedStringArray()
	var c: Dictionary = cfg()["cloth"]
	var d: Dictionary = cfg()["dive"]
	# sprint start / stop
	if sprinting and not _was_sprint:
		_sprint_time = 0.0
		_cue(out, &"sprint_start", "cloth_sprint_start", float(c["min_gap_s"]))
	elif not sprinting and _was_sprint and _sprint_time >= float(c["sprint_min_s"]):
		_cue(out, &"sprint_stop", "cloth_sprint_stop", float(c["min_gap_s"]))
	if sprinting:
		_sprint_time += delta
	_was_sprint = sprinting
	# the sights up / down
	var in_at: float = float(c["aim_in_at"])
	var out_at: float = float(c["aim_out_at"])
	if ads_t >= in_at and _ads_prev < in_at:
		_aim_armed = true
		_cue(out, &"aim_in", "cloth_aim_in", float(c["min_gap_s"]))
	elif _aim_armed and ((ads_t <= out_at and _ads_prev > out_at) or ads_t < in_at):
		_aim_armed = false
		_cue(out, &"aim_out", "cloth_aim_out", float(c["min_gap_s"]))
	_ads_prev = ads_t
	# the dive
	if diving and not _was_diving:
		_cue(out, &"launch", "dive_whoosh", float(d["gap_s"]))
	elif _was_diving and not diving:
		_cue(out, &"land", "dive_thud", float(d["gap_s"]))
		_cue(out, &"land_grunt", "dive_grunt", float(d["gap_s"]))
		if _getup_in < 0.0:
			_getup_in = float(d["getup_delay_s"])
	_was_diving = diving
	if _getup_in >= 0.0:
		_getup_in -= delta
		if _getup_in < 0.0:
			_cue(out, &"getup", "getup_cloth", float(d["gap_s"]))
	return out


func _cue(out: PackedStringArray, cue: StringName, key: String, gap: float) -> void:
	if _clock - float(_last.get(cue, -100.0)) < gap:
		return
	_last[cue] = _clock
	out.append(key)


func _play(keys: PackedStringArray, extra_db: float = 0.0) -> void:
	var m: Dictionary = cfg()
	for key: String in keys:
		var level: float = float((m["dive"] if key.begins_with("dive_") or key.begins_with("getup_") else m["cloth"])["level_db"]) + extra_db
		if record:
			played.append(key)
		AudioDirector.play_2d(key, level, float((m["cloth"] as Dictionary)["jitter"]))


## How much louder or softer a belly landing is for its fall speed (dB): `dive.land_db_per_mps` for every m/s over
## `dive.land_ref_speed`, kept inside `dive.land_db_range`.
static func land_db(fall_speed: float) -> float:
	var d: Dictionary = cfg()["dive"]
	var r: Array = d["land_db_range"]
	return clampf((fall_speed - float(d["land_ref_speed"])) * float(d["land_db_per_mps"]), float(r[0]), float(r[1]))


## The dive's sounds by hand, for the dive code: &"launch" (whoosh), &"land" (thud and grunt, `fall_speed` scales
## them, and the get-up cloth follows after `dive.getup_delay_s`), &"getup" (cloth now). Safe to call with the edge
## detector running: a cue is not played twice within `dive.gap_s`.
static func dive_cue(kind: StringName, fall_speed: float = 0.0) -> void:
	var m: MoveSound = instance
	if m == null:
		return
	var d: Dictionary = cfg()["dive"]
	var keys: PackedStringArray = PackedStringArray()
	var extra: float = 0.0
	match kind:
		&"launch":
			m._cue(keys, &"launch", "dive_whoosh", float(d["gap_s"]))
		&"land":
			m._cue(keys, &"land", "dive_thud", float(d["gap_s"]))
			m._cue(keys, &"land_grunt", "dive_grunt", float(d["gap_s"]))
			extra = land_db(fall_speed) if fall_speed > 0.0 else 0.0
			if m._getup_in < 0.0:
				m._getup_in = float(d["getup_delay_s"])
		&"getup":
			m._cue(keys, &"getup", "getup_cloth", float(d["gap_s"]))
	m._play(keys, extra)


## Another player's dive, heard from where their body is (3D; RemoteBody calls it on the pose change).
static func dive_cue_at(kind: StringName, at: Vector3) -> void:
	var d: Dictionary = cfg()["dive"]
	var keys: PackedStringArray = PackedStringArray(["dive_whoosh"]) if kind == &"launch" else PackedStringArray(["dive_thud", "dive_grunt"])
	for key: String in keys:
		if AudioDirector.has_sound(key):
			AudioDirector.play_3d(key, at, float(d["level_db"]), float(d["jitter"]))
