extends RefCounted
## Crossroads impact only. All timing belongs to the current map, including the
## delayed bass tail. Release the borrowed voices when the scene changes.

const Comfort := preload("res://gravelight/ui/combat_feedback.gd")
const RADIUS := 165.0
const PUNCH := 2.4
const CRACK_DB := -5.5
const BODY_DB := -5.5
const TAIL_DB := -8.0
const BODY_DELAY := 0.075
const TAIL_DELAY := 0.245
const TAIL_PITCH := 0.82
const LIFETIME := 7.2


class Stage extends Node3D:
	# A pooled player can be reused before this map closes. Retain the playback
	# identity so teardown never interrupts a newer sound in the same slot.
	var voices := {}
	var filter: AudioEffectLowPassFilter

	func muffle() -> void:
		var bus := AudioServer.get_bus_index(&"SFX")
		if bus < 0 or filter != null:
			return
		# The vacuum event owns a different SFX filter. Remove only our own.
		filter = AudioEffectLowPassFilter.new()
		filter.cutoff_hz = 670.0
		filter.resonance = 0.25
		AudioServer.add_bus_effect(bus,filter)
		var recover := create_tween()
		recover.tween_property(filter,"cutoff_hz",19000.0,float(V2Schedule.sec("impact").muffle_s)).set_trans(Tween.TRANS_CUBIC)
		recover.tween_callback(unmuffle)

	func unmuffle() -> void:
		if filter == null:
			return
		var bus := AudioServer.get_bus_index(&"SFX")
		if bus >= 0:
			for i in AudioServer.get_bus_effect_count(bus):
				if AudioServer.get_bus_effect(bus,i) == filter:
					AudioServer.remove_bus_effect(bus,i)
					break
		filter = null

	func remember(player: Node) -> void:
		if player.has_stream_playback():
			voices[player] = player.get_stream_playback()

	func _exit_tree() -> void:
		unmuffle()
		for player in voices:
			if is_instance_valid(player) and player.has_stream_playback() and player.get_stream_playback() == voices[player]:
				player.stop()
		voices.clear()


static func hit(tree: SceneTree, at: Vector3) -> void:
	if tree == null or not at.is_finite():
		return
	_shake(tree, at)
	var scene := tree.current_scene
	if scene == null or scene.is_queued_for_deletion():
		return
	var camera := scene.get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(at) if camera != null else RADIUS
	_play(scene, at, distance)


static func motion_enabled() -> bool:
	return Comfort.strength(GLSettings.values) > 0.0


static func _shake(tree: SceneTree, at: Vector3) -> void:
	# ShermanEvent handles distance, local humans, the sway setting and stronger
	# impulses already in progress. Player applies the shake slider during decay.
	if motion_enabled():
		var cfg := V2Schedule.sec("impact")
		var radius := float(cfg.get("shake_radius_m",RADIUS))
		ShermanEvent.shake_players(tree,at,float(cfg.get("shake_strength",PUNCH)),radius)
		for p: Player in tree.get_nodes_in_group(&"players"):
			if not p.is_local or p.is_bot:
				continue
			var k := Comfort.strength(GLSettings.values) * clampf(1.0 - p.global_position.distance_to(at)/maxf(1,radius),0,1)
			if k > 0.0:
				Totenglocke.rumble(p,k,0.88*k,0.46)


static func tail_db(distance: float) -> float:
	return TAIL_DB - 9.0 * smoothstep(20.0, 185.0, distance)


static func delay(distance: float) -> float:
	var cfg := V2Schedule.sec("impact")
	return maxf(0.016,float(cfg.minimum_delay_s)) + distance/maxf(1.0,float(cfg.sound_mps))


static func _play(scene: Node, at: Vector3, distance: float) -> void:
	# A single three-voice group also bounds back-to-back or repeated events.
	# AudioDirector owns every voice and enforces both pool and per-sound limits.
	var old := scene.get_node_or_null(^"CrossroadsImpactSound")
	if old != null:
		scene.remove_child(old)
		old.queue_free()
	var group := Stage.new()
	group.name = "CrossroadsImpactSound"
	scene.add_child(group)
	group.global_position = at
	var sequence := group.create_tween()
	sequence.tween_callback(_positional.bind(group,"blast_crack",CRACK_DB,1.04,distance)).set_delay(delay(distance))
	if distance < float(V2Schedule.sec("impact").muffle_radius_m):
		group.create_tween().tween_callback(group.muffle).set_delay(delay(distance)+0.1)
	# Stagger the peaks. The first 75 ms belong to the crack alone.
	sequence.tween_callback(_positional.bind(group, "explosion_large", BODY_DB, .91, distance)).set_delay(BODY_DELAY)
	sequence.tween_callback(_tail.bind(group, distance)).set_delay(TAIL_DELAY - BODY_DELAY)
	sequence.tween_callback(group.queue_free).set_delay(LIFETIME - TAIL_DELAY)


static func _tail(group: Stage, distance: float) -> void:
	# The long bed stays audible beyond the directional samples' range.
	var db := tail_db(distance)
	var player := AudioDirector.play_2d("blast_rumble_far", db - 1.0, 0.0)
	if player != null:
		player.volume_db = db
		player.pitch_scale = TAIL_PITCH
		group.remember(player)


static func _positional(group: Stage, key: String, db: float, pitch: float, distance: float) -> void:
	var level := db - 15.0 * smoothstep(15.0, RADIUS, distance)
	var player := AudioDirector.play_3d(key, group.global_position, level - 1.0, 0.0)
	if player == null:
		return
	# Keep panning and the bank's range. Use a bounded curve in place of
	# inverse-distance gain. The director restores this mode on every claim.
	player.max_distance = maxf(player.max_distance, float(V2Schedule.sec("impact").shake_radius_m)+20.0)
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.volume_db = level
	player.pitch_scale = pitch
	group.remember(player)
