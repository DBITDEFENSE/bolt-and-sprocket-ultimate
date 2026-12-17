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
	await _shot_feedback()
	await _receipts()
	await _remaining()
	print("[hud-playtest] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _left_matches() -> bool:
	return _hud._left_label.is_visible_in_tree() and _hud._left_label.text == "%d LEFT" % RoundManager.remaining()


func _shot_feedback() -> void:
	# Park a live rig on clear ground. Keep the MP40's real trace, damage and HUD signal path.
	GLSettings.values["hit_sounds"] = true
	var start := _p.global_transform
	_p.global_position = Vector3(-315, 0.04, 66)
	_p.rotation.y = 0.0
	var spec := RoundManager.take_extra_spawn()
	spec.merge({"health": 3000.0, "variant": "villager", "tier": "shamble"}, true)
	var z := _map.director.activate_reserved(spec, _p.global_position + Vector3.FORWARD * 3.0)
	_check(z != null and z.has_rig(), "live target for MP40 feedback")
	if z == null:
		return
	z._enter(Zombie.State.CHASE)
	z.look_at(Vector3(_p.global_position.x, z.global_position.y, _p.global_position.z))
	z.set_physics_process(false)
	var w := _p.weapons.current()
	var original := w.data
	w.data = original.duplicate(true)
	w.data["spread_ads"] = 0.0
	await _frames(5)
	await _shot(z, &"arms", "hitmarker")
	await _shot(z, &"torso", "hitmarker")
	await _shot(z, &"head", "headshot")
	z.hp = 1.0
	await _shot(z, &"torso", "kill_confirm", true)
	w.data = original
	z.set_physics_process(true)
	_p.global_transform = start


func _shot(z: Zombie, limb: StringName, cue: String, lethal: bool = false) -> void:
	# The arms can overlap the chest. Aim only at a visibly exposed hitbox.
	for hb: Hitbox in z._hitboxes:
		if hb.limb != limb:
			continue
		var ray := PhysicsRayQueryParameters3D.create(_p.camera.global_position, hb.global_position, Hitbox.LAYER_HITBOX)
		ray.collide_with_areas = true
		var hit := _p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider") != hb:
			continue
		var clip := "flinch_" + String(limb)
		if limb == &"arms":
			clip = "flinch_arm_l" if ZombieRig.legacy_name(hb.bone).begins_with("Left") else "flinch_arm_r"
		var hp := z.hp
		_p.camera.look_at(hb.global_position)
		_p.weapons.ads_t = 1.0
		_p.weapons.bloom = 0.0
		_p.weapons._fire(_p.weapons.current())
		var marker := _hud._hitmarker
		_check(z.hp < hp and (z.hp <= 0) == lethal and marker._t > 0.0 and marker._kill == lethal
			and marker._head == (limb == &"head"), "%s damage and %s marker" % [limb, cue])
		if not lethal:
			_check(z._flinch > 0.0 and z._flinch_node.animation == StringName(clip), "%s triggered" % clip)
		await _frames(2)
		_check(AudioDirector._owner.values().has(cue + "|2d"), "%s played" % cue)
		await _frames(20)
		return
	_check(false, "exposed %s hitbox" % limb)


func _receipts() -> void:
	var door := _map.get_node("Gameplay/Door_Front") as BuyDoor
	var start := Economy.get_scrip(1)
	var gain := Economy.award(1, door.cost)
	door.interact(_p)
	await _frames(2)
	_check(door.is_open and Economy.get_scrip(1) == start + gain - door.cost, "door takes its price once")
	_check(_hud._slips[0] != null and _hud._slips[0].text.begins_with("+")
		and _hud._slips[1] != null and _hud._slips[1].text == "-%d" % door.cost,
		"simultaneous earnings and purchase have separate receipts")
	_check(AudioDirector._owner.values().has("scrip_tick|2d"), "reward tick claimed a voice")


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
	_check(_hud._stamp_label.get_theme_color("font_color") == Hud.SCRIP_COL, "cleared round has a gold stamp")
	_hud._on_round_started(3, false)
	_check(_hud._stamp_label.get_theme_color("font_color") == Hud.INK, "new round restores red ink")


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
	_check(_p._heartbeat != null and _p._heartbeat.playing, "heartbeat loop starts at low health")
	_p._since_hit = 99.0
	_p._update_health(0.75)
	_p._since_hit = 0.0
	await _frames()
	_check(_p.health_fraction() > 0.25 and absf(bar.value - _p.health_fraction()) < 0.005
		and bar.modulate == normal, "regeneration updates the bar and clears warning")
	_check(_p._heartbeat != null and not _p._heartbeat.playing, "regeneration stops the heartbeat")
