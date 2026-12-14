extends Node3D
## Preview the game's existing non-human rigs without spawning AI or hitboxes.
var player := AnimationPlayer.new()
var horse: HorseRig


func setup(key: String) -> void:
	name = key
	player.name = "AnimationPlayer"
	add_child(player)
	var bank := AnimationLibrary.new()
	if key == "nachtmahr":
		var body := WorldArt.instance("nachtmahr")
		body.position.y = 1.43
		add_child(body)
		for clip: String in ["glide", "pursuit"]:
			var anim := Animation.new()
			anim.length = TAU / (6.0 if clip == "glide" else 9.0)
			anim.loop_mode = Animation.LOOP_LINEAR
			for part: String in ["WingL", "WingR"]:
				var wing := WorldArt.part(body, part)
				var track := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(track, get_path_to(wing))
				for i in 33:
					var angle := sin(TAU * i / 32) * (-0.55 if part == "WingL" else 0.55)
					anim.rotation_track_insert_key(track, anim.length * i / 32, Quaternion(Vector3.BACK, angle))
			bank.add_animation(clip, anim)
	else:
		horse = HorseRig.new("dead" if key == "totenross" else "noriker")
		horse.name = "Horse"
		horse.wrong = 1.0 if key == "totenross" else 0.0
		add_child(horse)
		var speeds := {"stand": 0.0, "walk": 1.5, "trot": 4.0, "gallop": 8.0}
		for clip: String in speeds:
			var anim := Animation.new()
			anim.loop_mode = Animation.LOOP_LINEAR
			var track := anim.add_track(Animation.TYPE_VALUE)
			anim.track_set_path(track, ^"Horse:speed")
			anim.track_insert_key(track, 0, speeds[clip])
			bank.add_animation(clip, anim)
	player.add_animation_library(&"", bank)


func _process(delta: float) -> void:
	if horse and player.is_playing():
		horse.tick(delta)
