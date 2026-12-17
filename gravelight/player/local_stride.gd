extends RefCounted
## First-person body pose in PersonRig space. The controller owns distance,
## stance and air time. This driver never changes collision or camera motion.

var _time := 0.0
var _pace := Vector2.ZERO
var _sprint := 0.0
var _crouch := 0.0
var _air := 0.0
var _reload := 0.0


func update(rig: PersonRig, p: Player, dt: float) -> void:
	if rig.skeleton == null:
		return
	_time += dt
	var ladder := p.carry as LadderClimb
	var planted := p.is_on_floor() and not p.mantling and p.carry == null
	var airborne := not planted and p.carry == null
	var velocity := p.global_basis.inverse() * p.velocity
	var motion := Vector2(velocity.x, -velocity.z)
	var weight := 1.0 - exp(-16.0 * dt)
	_pace = _pace.lerp((motion / 1.6).limit_length() if planted and not p.sliding else Vector2.ZERO, weight)
	_sprint = lerpf(_sprint, 1.0 if p.sprinting else 0.0, weight)
	_crouch = lerpf(_crouch, 1.0 if p.crouching or p.sliding or p.prone else 0.0, weight)
	_air = lerpf(_air, 1.0 if airborne else 0.0, weight)
	_reload = lerpf(_reload, 1.0 if p.weapons != null and p.weapons.is_reloading() else 0.0, weight)
	var scale_k := rig.scale_k
	var phase := p.step_phase() * 2.0  # two alternating contacts per long audio stride
	var moving := _pace.length()
	var swing := sin(PI * phase) * moving
	var breath := sin(_time * 2.5) * (1.0 - moving)
	var hip_height := 0.935 - 0.29 * _crouch - (0.09 - 0.05 * absf(swing)) * moving
	var hips := Vector3(0.018 * swing, hip_height, 0.065 * _crouch) * scale_k
	var pitch := clampf(p.head.rotation.x, -1.0, 1.0) if p.head != null else 0.0
	var lean := -0.045 - 0.13 * _crouch - 0.12 * _sprint + 0.009 * breath
	var legs: Array = []
	var rolls: Array[float] = []
	var hands: Array[Vector3] = []
	var rung_offset := Vector2.ZERO
	if ladder != null:
		# Account for the camera-to-body setback and free look. Leave the
		# front of the boot over the rung and flex the hips to keep it in reach.
		var rung := rig.to_local(ladder.grip_world(p.global_position.y, 0.0)) / scale_k
		rung_offset = Vector2(rung.x, -rung.z - 0.13).limit_length(0.65)
		var drop := sqrt(0.835 * 0.835 - rung_offset.length_squared())
		hips = Vector3(0.0, minf(0.80, drop + 0.11) * scale_k, 0.0)
		lean = -0.09
	var aim := Basis(Vector3.RIGHT, pitch * 0.68 - 0.42 * _sprint - 0.25 * _reload)
	for side: int in 2:
		var sign_x := -1.0 if side == 0 else 1.0
		var t := fposmod(phase + side, 2.0)
		var foot := _step(t, scale_k)
		var tuck := 0.12 + 0.12 * clampf(velocity.y / 5.0, 0.0, 1.0)
		foot = foot.lerp(Vector3(0.0, tuck * (1.0 - 0.3 * sign_x), -0.13 * sign_x), _air)
		var grip := Vector3(-0.03, -0.05, -0.53) if side == 0 else Vector3(0.14, -0.09, -0.29)
		if side == 0:
			grip = grip.lerp(Vector3(-0.16, -0.31, -0.21), _reload)
		var hand := hips + (Vector3.UP * 0.47 + aim * grip) * scale_k
		if ladder != null:
			# Alternate every two rungs. The planted boot stays on one world
			# rung as the body rises or drops, even during a slow pull.
			var r := (p.global_position.y - ladder.rung_base()) / LadderClimb.RUNG
			var cycle := fposmod(r + side, 2.0)
			var reach := smoothstep(1.0, 2.0, cycle)
			var rise := (1.0 - cycle + 2.0 * reach) * LadderClimb.RUNG
			foot = Vector3(rung_offset.x, rise / scale_k, rung_offset.y - 0.085 * sin(PI * reach))
			var state: Dictionary = ladder._busy.get(p.player_id, {})
			if not state.is_empty():
				var h := 1 - side   # ladder stores right, left
				var blend := smoothstep(0.0, 1.0, float(state["reach"][h]))
				var y := lerpf(float(state["prev"][h]), float(state["held"][h]), blend)
				hand = rig.to_local(ladder.grip_world(y, sign_x))
		hands.append(hand)
		var down := maxf(0.2, hips.y / scale_k - 0.11 - foot.y)
		var roll := atan2(foot.x, down)
		rolls.append(roll)
		legs.append(_solve_leg(foot.z, Vector2(foot.x, down).length(), -0.22 * _air))
	rig.drive({"hips": hips, "chest": Basis.from_euler(Vector3(lean, 0.05 * swing, 0.0)),
		"head": Basis(Vector3.RIGHT, pitch * 0.65), "hands": hands, "legs": legs, "plant": planted})
	# PersonRig solves legs in the sagittal plane. Add lateral travel for a
	# strafe at the hip, then counter-rotate the boot to keep its sole flat.
	for side: int in 2:
		if absf(rolls[side]) < 0.001:
			continue
		var prefix := "Left" if side == 0 else "Right"
		var thigh := rig.skeleton.find_bone(prefix + "UpperLeg")
		var boot := rig.skeleton.find_bone(prefix + "Foot")
		var tilt := Quaternion(Vector3.BACK, rolls[side])
		var chain := tilt * Quaternion(Vector3.RIGHT, legs[side][0] + legs[side][1])
		rig.skeleton.set_bone_pose_rotation(thigh, tilt * rig.skeleton.get_bone_pose_rotation(thigh))
		rig.skeleton.set_bone_pose_rotation(boot, chain.inverse() * Quaternion(Vector3.RIGHT, legs[side][2]))
	rig.terrain_contact(planted)


func _step(t: float, scale_k: float) -> Vector3:
	# Linear stance cancels ground travel. Return the foot on a raised arc.
	var contact := lerpf(0.76, 0.58, _sprint)
	var stride := Player.STRIDE * 0.5 * (1.0 + 0.25 * _sprint - 0.20 * _crouch) / scale_k
	var transfer := smoothstep(contact, 2.0, t)
	var offset := stride * (contact * 0.5 - t + 2.0 * transfer)
	var lift := sin(transfer * PI) * (0.13 + 0.15 * _sprint) * _pace.length()
	return Vector3(_pace.x * offset, lift, _pace.y * offset)


func _solve_leg(forward: float, down: float, pitch: float) -> Array:
	var thigh := ZombieRig.rest_offset("LeftLowerLeg").length()
	var shin := ZombieRig.rest_offset("LeftFoot").length()
	var reach := clampf(Vector2(forward, down).length(), absf(thigh - shin) + 0.001, thigh + shin - 0.001)
	var bend := acos(clampf((reach * reach - thigh * thigh - shin * shin) / (2.0 * thigh * shin), -1.0, 1.0))
	var hip := atan2(forward, down) + atan2(shin * sin(bend), thigh + shin * cos(bend))
	return [hip, -bend, pitch]
