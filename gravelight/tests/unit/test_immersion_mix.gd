extends GutTest

const Mix = preload("res://gravelight/autoload/immersion_mix.gd")
const Director = preload("res://gravelight/autoload/audio_director.gd")
const Scream = preload("res://gravelight/ui/status_fx.gd")


## Drive the real slot picker without waiting on the audio thread. Every pooled slot is occupied.
class BusyDirector extends Director:
	func _is_playing(_node: Node) -> bool:
		return true


func _busy(size: int) -> BusyDirector:
	var ad: BusyDirector = BusyDirector.new()
	for i: int in size:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		ad.add_child(voice)
		ad._pool3d.append(voice)
	return ad


func test_full_pool_preserves_threats_and_drops_optional_layers() -> void:
	var ad: BusyDirector = _busy(2)
	var attack: Node = ad._claim("zombie_attack", {}, true, 1.0)
	var foot: Node = ad._claim("footstep_wood", {}, true, 16.0)
	assert_ne(attack, foot)
	assert_null(ad._claim("stage_contact", {"priority": 18}, true))
	var board: Node = ad._claim("board_break", {}, true)
	assert_eq(board, foot)
	assert_eq(ad._voice_list("zombie_attack|3d"), [attack])
	assert_true(ad._voice_list("footstep_wood|3d").is_empty())
	ad.free()


func test_priority_uses_distance_within_a_key_and_age_on_a_tie() -> void:
	var ad: BusyDirector = _busy(2)
	var cfg: Dictionary = {"max_voices": 2}
	var near: Node = ad._claim("zombie_groan", cfg, true, 4.0)
	var away: Node = ad._claim("zombie_groan", cfg, true, 12.0 * 12.0)
	assert_null(ad._claim("zombie_groan", cfg, true, 30.0 * 30.0))
	assert_eq(ad._claim("zombie_groan", cfg, true, 4.0), away)
	assert_eq(ad._claim("zombie_groan", cfg, true, 4.0), near)
	assert_eq(ad._voice_list("zombie_groan|3d").size(), 2)
	ad.free()


func test_reused_slot_drops_the_old_emitter_and_occlusion_request() -> void:
	var ad: BusyDirector = _busy(1)
	var old: Node = ad._claim("footstep_snow", {}, true)
	ad._pending_occlusion[old] = true
	ad._mouths[old] = {}
	assert_eq(ad._claim("player_hurt", {}, true), old)
	assert_true(ad._pending_occlusion.is_empty())
	assert_true(ad._mouths.is_empty())
	ad.free()


func test_room_and_distance_paths_leave_dry_voice_and_ui_alone() -> void:
	var bus: int = AudioServer.get_bus_index(Mix.ROOM_BUS)
	assert_gte(bus, 0)
	if bus >= 0:
		assert_eq(AudioServer.get_bus_send(bus), &"SFX")
	assert_eq(Mix.routed_bus("footstep_stone", &"SFX", false), Mix.ROOM_BUS)
	assert_eq(Mix.routed_bus("ui_move", &"SFX", false), &"SFX")
	assert_eq(Mix.routed_bus("reload_start", &"VODry", false), &"VODry")
	assert_true(Mix.probe_needed("footstep_metal"))
	assert_true(Mix.probe_needed("board_break"))
	assert_false(Mix.probe_needed("player_breath_fast"))
	assert_eq(Mix.distance_blend(2.0), 0.0)
	assert_almost_eq(Mix.distance_blend(19.0), 0.5, 0.00001)
	assert_eq(Mix.distance_blend(35.0), 1.0)


func test_room_reuses_listener_parameters_and_bounds_the_wet_level() -> void:
	var mixer: Mix = Mix.new()
	mixer._room = AudioEffectReverb.new()
	mixer._room.wet = 0.05
	var reference: AudioEffectReverb = AudioEffectReverb.new()
	reference.wet = 0.09
	reference.room_size = 0.42
	mixer.poll_room(0.2, reference)
	assert_almost_eq(mixer._room.room_size, 0.42, 0.001)
	assert_almost_eq(mixer._room.wet, 0.126, 0.001)
	reference.wet = 0.9
	mixer.poll_room(0.2, reference)
	assert_almost_eq(mixer._room.wet, 0.22, 0.001)


func test_downed_and_scream_do_not_disable_each_others_filters() -> void:
	var mixer: Mix = AudioDirector.stage_mix
	var before: bool = mixer.downed
	var scream := Scream.new()
	mixer.set_downed(true)
	scream._set_lowpass(true)
	var sfx: int = AudioServer.get_bus_index(&"SFX")
	var amb: int = AudioServer.get_bus_index(&"Ambience")
	var si: int = Mix._effect(sfx, Mix.DOWNED_NAME)
	var ai: int = Mix._effect(amb, Mix.DOWNED_NAME)
	assert_gte(si, 0)
	assert_gte(ai, 0)
	assert_ne(si, scream._lp_idx)
	scream._set_lowpass(false)
	if si >= 0 and ai >= 0:
		assert_true(AudioServer.is_bus_effect_enabled(sfx, si))
		assert_true(AudioServer.is_bus_effect_enabled(amb, ai))
		mixer.set_downed(false)
		assert_false(AudioServer.is_bus_effect_enabled(sfx, si))
		assert_false(AudioServer.is_bus_effect_enabled(amb, ai))
	mixer.set_downed(before)
	scream.free()


func test_sprint_breath_builds_and_releases_at_different_frame_rates() -> void:
	for fps: int in [30, 60, 144]:
		var level: float = 0.0
		for i: int in 5 * fps:
			level = MoveSound.winded_level(level, 1.0 / fps, float(i) / fps)
			if i <= fps:
				assert_eq(level, 0.0)
		assert_almost_eq(level, 1.0, 0.001)
		for i: int in fps:
			level = MoveSound.winded_level(level, 1.0 / fps, 0.0)
		assert_almost_eq(level, 0.52, 0.001)
		assert_eq(MoveSound.winded_level(level, 2.0, 0.0), 0.0)


func test_generated_layers_are_bounded_optional_and_cannot_recurse() -> void:
	var sounds: Dictionary = AudioDirector.bank["sounds"]
	for key: String in ["headshot", "hitmarker", "kill_confirm"]:
		assert_eq(Mix.priority(key, sounds[key], 0.0), 96)
	for key: String in ["stage_contact", "stage_body", "stage_horizon", "stage_tear"]:
		var entry: Dictionary = sounds.get(key, {})
		assert_eq((entry.get("files", []) as Array).size(), 3)
		assert_lte(int(entry.get("max_voices", 99)), 3)
		assert_lt(Mix.priority(key, entry, 0.0), Mix.priority("zombie_attack", {}, 0.0))
		assert_false(Mix.is_report(key, entry))
		assert_true(AudioDirector.has_sound(key))
	assert_true(Mix.is_report("gun_rifle", sounds["gun_rifle"]))
	assert_true(Mix.is_report("fire_panzerschreck", sounds["fire_panzerschreck"]))
	assert_false(Mix.is_report("gun_dry", sounds["gun_dry"]))
	assert_false(Mix.is_report("fire_crackle", {"attenuation": "world"}))
	assert_false(Mix.is_report("fire_loop", {"attenuation": "weapon", "loop": true}))
