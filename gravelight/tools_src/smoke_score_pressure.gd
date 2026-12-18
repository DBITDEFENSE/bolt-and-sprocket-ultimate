extends Node
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_score_pressure.tscn
## No director: use RoundManager's simulation reservations and the actual looping score and tweens.

var _failed := 0
var _clock := 0.0


func _ready() -> void:
	GLSettings.path = "user://_qa_score_pressure.cfg"
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[score-pressure] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _level(expected: float, label: String) -> void:
	var actual := AudioDirector._score.volume_db
	_check(absf(actual - expected) < 0.15, "%s (%.2f dB, expected %.2f)" % [label, actual, expected])


func _process(delta: float) -> void:
	_clock += delta


# The score and both ducks run on process time. Headless runs can render
# hundreds of frames per second, and a slow frame can overshoot the window.
func _advance(seconds: float) -> float:
	var start := _clock
	while _clock - start < seconds:
		await get_tree().process_frame
	return _clock - start


func _run() -> void:
	GLSettings.values["vol_music"] = 0.63
	AudioDirector.apply_volumes()
	var music := AudioServer.get_bus_index(&"Music")
	var user_db := AudioServer.get_bus_volume_db(music)
	RoundManager.state = RoundManager.State.ROUND
	RoundManager.current_round = 1
	RoundManager.to_spawn = 24 # Keep the queue full as the live count changes.
	AudioDirector.start_ambient()
	await _advance(2.0)
	_check(AudioDirector._score.playing and AudioDirector._ambient.playing, "score and ambient loops running")
	_level(AudioDirector.SILENT_DB, "before score threshold")
	var playback := AudioDirector._score.get_stream_playback()
	RoundManager.current_round = 3
	AudioDirector.intensity = 3.0 / 30.0
	var base := AudioDirector._range_db("score_db", [], AudioDirector.intensity)
	await _advance(2.0)
	_level(base - 3.0, "empty with queued enemies")
	RoundManager.reserve_alive(18)
	await _advance(0.3) # Allow one pressure sample before measuring the slope.
	var rising := AudioDirector._score.volume_db
	var attack_s := await _advance(0.5)
	_level(rising + 4.0 * attack_s, "attack at 4 dB/s")
	await _advance(1.5)
	_level(base + 3.0, "full horde")
	AudioDirector.set_depth_db(-2.0)
	await _advance(0.05)
	_level(base + 1.0, "depth still attenuates score")
	AudioDirector.set_depth_db(0.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(music), user_db), "pressure leaves Music bus alone")

	# Hold a story channel across the stinger. An idle voice queue would unduck next frame.
	GLVO.set_process(false)
	GLVO._set_duck(true)
	await _advance(0.35)
	var vo_db := float(GLVO.rules.audio.duck_ambience_db)
	_level(base + 3.0 + vo_db, "story VO duck")
	_check(AudioServer.get_bus_volume_db(music) < user_db, "VO applies its separate Music bus duck")
	RoundManager.release_alive(18)
	await _advance(0.3)
	var falling := AudioDirector._score.volume_db
	var release_s := await _advance(0.5)
	_level(falling - 3.0 * release_s, "release at 3 dB/s under VO")
	await _advance(1.7)
	_level(base - 3.0 + vo_db, "empty horde under VO")

	AudioDirector.play_stinger(AudioDirector.round_stinger_key(3, false))
	var stinger := AudioDirector._music.stream
	_check(stinger != null and AudioDirector._music.playing, "round stinger started")
	if stinger != null:
		await _advance(0.4)
		var duck := float(AudioDirector._music_cfg().duck_db)
		_level(base - 3.0 + vo_db + duck, "stinger over story VO")
		RoundManager.reserve_alive(18)
		await _advance(0.4)
		_check(AudioDirector._score.volume_db <= base + 3.0 + vo_db + duck + 0.15, "pressure respects stinger hold")
		await _advance(stinger.get_length() + 2.0)
		_level(base + 3.0 + vo_db, "stinger restores current pressure and held VO")
	GLVO._set_duck(false)
	GLVO.set_process(true)
	await _advance(1.35)
	_level(base + 3.0, "story release")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(music), user_db), "Music bus restored")
	RoundManager.release_alive(18)
	RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 20.0
	await _advance(3.7)
	_level(base - 7.0, "break")
	_check(playback != null and playback == AudioDirector._score.get_stream_playback(), "same playback throughout")
	AudioDirector.stop_all_music()
	print("[score-pressure] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)
