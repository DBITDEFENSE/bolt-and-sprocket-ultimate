extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_hud_playtest.tscn
## For a screenshot, omit --headless and append -- --capture.

var _map: MapRoot
var _p: Player
var _hud: Hud
var _failed := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_hud_playtest_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_hud_playtest_settings.cfg"
	GLSettings.values["subtitles"] = false
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["weapon_bar"] = "top"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[hud-playtest] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _frames(count: int = 1) -> void:
	for i: int in count:
		await get_tree().process_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	_map.intro_text = ""
	_map.auto_rounds = false
	get_tree().root.add_child(_map)
	GameState.god_mode = false
	_map.director.set_physics_process(false)
	_p = _map.player
	_hud = _map.hud
	await _frames(3)
	RoundManager.debug_set_round(2)
	# Skip the 2.4 s musical lead-in so the real stamp tween has settled
	# before checking its footprint alongside the counters.
	var beats: Dictionary = AudioDirector._music_cfg().get("stinger_downbeat", {})
	var cue := AudioDirector.round_stinger_key(2, false)
	var delay := AudioDirector.stinger_downbeat(cue)
	beats[cue] = 0.0
	RoundManager.advance_round()
	beats[cue] = delay
	_hud._banner.hide()
	await _frames(22)
	await _health()
	await _ammo()
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
		_check(image != null and image.save_png("res://.smoke_logs/hud_playtest.png") == OK, "saved HUD screenshot")
	await _remaining()
	print("[hud-playtest] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _left_matches() -> bool:
	return _hud._left_label.is_visible_in_tree() and _hud._left_label.text == "%d LEFT" % RoundManager.remaining()


func _remaining() -> void:
	var stamp := _hud._stamp_panel.get_global_rect()
	var rect := _hud._left_label.get_global_rect()
	_check(rect.has_area() and stamp.grow(100.0).intersects(rect), "zombies left near the round stamp")
	var queued := RoundManager.to_spawn
	_check(queued > 1 and RoundManager.remaining() == queued and _left_matches(), "full spawn queue shown")
	var spot := Vector3(14.5, 0.05, 5.0)
	var last := _map.director.activate_reserved(RoundManager.take_spawn(), spot)
	await _frames(2)
	_check(is_instance_valid(last) and RoundManager.alive == 1 and RoundManager.to_spawn == queued - 1
		and RoundManager.remaining() == queued and _left_matches(), "spawn transfers one queued to alive")
	for i: int in queued - 1:
		var z := _map.director.activate_reserved(RoundManager.take_spawn(), spot + Vector3.RIGHT * 2.0)
		if z != null:
			z.take_damage(z.max_hp * 5.0, &"torso", &"frag", 1, &"explosive")
	await _frames(2)
	_check(RoundManager.remaining() == 1 and _left_matches(), "one left after explosive kills")
	if is_instance_valid(last):
		last.queue_free()
	await _frames(2)
	_check(RoundManager.state == RoundManager.State.BREAK and RoundManager.remaining() == 0
		and _left_matches(), "0 LEFT as the round ends after a missing death signal")


func _ammo_matches() -> bool:
	var w := _p.weapons.current()
	return _hud._ammo_label.is_visible_in_tree() and _hud._ammo_label.text == "%d / %d" % [w.mag, w.reserve]


func _ammo() -> void:
	var rect := _hud._ammo_label.get_global_rect()
	var vp := get_viewport().get_visible_rect()
	_check(_ammo_matches() and vp.encloses(rect) and rect.position.x > vp.size.x * 0.5
		and rect.position.y > vp.size.y * 0.5, "ammo shown at bottom right")
	var wh := _p.weapons
	var pistol := wh.current()
	var mag := pistol.mag
	var reserve := pistol.reserve
	wh._fire(pistol)
	await _frames()
	_check(pistol.mag == mag - 1 and _ammo_matches(), "ammo after firing")
	wh.start_reload()
	wh._tick_reload(10.0, false)
	await _frames()
	_check(pistol.mag == mag and pistol.reserve == reserve - 1 and _ammo_matches(), "ammo after reload")
	wh.refill_weapon(pistol.id)
	await _frames()
	_check(pistol.reserve == reserve and _ammo_matches(), "ammo after pickup")
	wh.give_weapon(&"mp40")
	await _frames(2)
	_check(wh.current().id == &"mp40" and _ammo_matches(), "ammo after weapon switch")
	var guns := 0
	for cell: Dictionary in _hud._bar.cells:
		if cell.kind == "gun" and cell.ammo == "":
			guns += 1
	_check(guns == wh.slots.size(), "top gun slots have no duplicate ammo")


func _health() -> void:
	var bar := _hud._health_bar
	var rect := bar.get_global_rect()
	var vp := get_viewport().get_visible_rect()
	_check(bar.is_visible_in_tree() and rect.has_area() and vp.encloses(rect)
		and rect.end.x < vp.size.x * 0.5 and rect.position.y > vp.size.y * 0.5,
		"health visible at bottom left %s" % rect)
	_check(not rect.intersects(_hud._stamp_panel.get_global_rect()), "health clear of round stamp")
	var normal := bar.modulate
	_check(is_equal_approx(bar.value, 1.0), "full HP on spawn")
	_p.take_hit(_p.max_hp * 0.35, null)
	await _frames()
	_check(is_equal_approx(bar.value, 0.65), "damage visible on next HUD update")
	_p.take_hit(_p.max_hp * 0.45, null)
	await _frames()
	_check(is_equal_approx(bar.value, 0.20) and bar.modulate != normal, "low health warning at 20%")
	# Advance just the regen clock to check the real healing code without
	# waiting through the delay or racing further healing on a slow frame.
	_p._since_hit = 99.0
	_p._update_health(0.75)
	_p._since_hit = 0.0
	await _frames()
	_check(_p.health_fraction() > 0.25 and absf(bar.value - _p.health_fraction()) < 0.005
		and bar.modulate == normal, "regeneration updates the bar and clears warning")
