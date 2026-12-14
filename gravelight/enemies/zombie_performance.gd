extends RefCounted
## Motion composition runs once when building the shared library. The staged foot
## contacts, gait timing, and root tracks continue to match the navigation speeds.
## Only local rotations above the hips receive the recorded performance.
const GAIT_SOURCES: Dictionary = {
	"shamble": ["mco_walk", "mco_chase", "mco_walk"],
	"walk": ["mco_chase", "mco_walk", "mco_chase"],
	"jog": ["mco_fast_chase", "mco_chase"],
	"run": ["mco_fast_chase", "mco_fast_chase", "mco_chase"],
	"sprint": ["mco_fast_chase", "mco_fast_chase"],
	"crawl": ["mco_crawl", "mco_crawl"],
}
const UPPER: PackedStringArray = ["Spine", "Chest", "Neck", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]


static func compose(lib: AnimationLibrary, bank: RefCounted, locomotion: Dictionary) -> void:
	for tier: String in GAIT_SOURCES:
		var choices: Array = GAIT_SOURCES[tier]
		var targets: Array = locomotion.get(tier, [])
		for index: int in targets.size():
			var source: String = str(choices[index % choices.size()])
			if not bank.animations.has(source):
				continue
			var take: Animation = bank.animations[source]
			var span: Vector2 = _stride(bank.metadata[source], index, take.length, tier == "crawl")
			for suffix: String in ["", "_lean_l", "_lean_r"]:
				var key: String = str(targets[index]) + suffix
				if lib.has_animation(key):
					_sample(lib.get_animation(key), take, span, tier == "crawl", true)
	# A short excerpt of the actual knock-back supplies the upper-body recoil. Keep
	# the authored lower-body stumble and the exact stagger timer.
	if lib.has_animation("stagger") and bank.animations.has("mco_chase_knockback"):
		var recoil: Animation = bank.animations["mco_chase_knockback"]
		var stagger: Animation = lib.get_animation("stagger")
		_sample(stagger, recoil, _impact_window(recoil, stagger.length), false, false)


## Match left contact to left contact. When an interval straddles the loop seam,
## its 0-second marker is a continuation, so begin with the next complete step.
static func _stride(info: Dictionary, index: int, length: float, crawl: bool) -> Vector2:
	var contacts: Array = info.get("contact_windows", {}).get("Left", [])
	if crawl or contacts.size() < 2:
		var segment: float = length * 0.5
		return Vector2((index % 2) * segment, segment)
	var skip: int = int(contacts.size() > 2 and float(contacts[0][0]) < 0.001 and float(contacts.back()[1]) >= length - 0.001)
	var k: int = skip + (index % (contacts.size() - 1 - skip))
	var start: float = float(contacts[k][0])
	return Vector2(start, float(contacts[k + 1][0]) - start)


static func _impact_window(take: Animation, length: float) -> Vector2:
	var chest: int = take.find_track(^"Skel:Chest", Animation.TYPE_ROTATION_3D)
	var peak: float = 0.0
	var at: float = 0.0
	if chest >= 0:
		for k: int in range(1, take.track_get_key_count(chest)):
			var a: Quaternion = take.track_get_key_value(chest, k - 1)
			var b: Quaternion = take.track_get_key_value(chest, k)
			var angle: float = a.angle_to(b)
			if angle > peak:
				peak = angle
				at = take.track_get_key_time(chest, k)
	return Vector2(clampf(at - length * 0.32, 0.0, maxf(0.0, take.length - length)), minf(length, take.length))


static func _sample(dst: Animation, take: Animation, span: Vector2, crawl: bool, loop: bool) -> void:
	for bone: String in UPPER:
		var arm: bool = bone.begins_with("Left") or bone.begins_with("Right")
		if crawl and arm:
			continue   # the hands bear the weight of the drag and the scuttle
		var path: NodePath = NodePath("Skel:" + bone)
		var source: int = take.find_track(path, Animation.TYPE_ROTATION_3D)
		var target: int = dst.find_track(path, Animation.TYPE_ROTATION_3D)
		if source < 0 or target < 0:
			continue
		var weight: float = 0.65 if arm else (0.42 if bone in ["Neck", "Head"] else 0.28)
		var first: Quaternion = take.rotation_track_interpolate(source, span.x).normalized()
		var count: int = dst.track_get_key_count(target)
		for i: int in count:
			var phase: float = dst.track_get_key_time(target, i) / dst.length
			var pose: Quaternion = take.rotation_track_interpolate(source, span.x + phase * span.y).normalized()
			if loop:
				pose = pose.slerp(first, smoothstep(0.78, 1.0, phase))
			var base: Quaternion = dst.track_get_key_value(target, i)
			var strength: float = weight if loop else weight * sin(PI * phase)
			dst.track_set_key_value(target, i, base.slerp(pose, strength).normalized())
	# Provenance stays on the composed clip. The licensed source is unchanged.
	dst.set_meta("motion_source", take.get_meta("source", ""))
	dst.set_meta("motion_span", span)


## The source is in the actor's local frame. -Z is the front and +X the right.
static func death_group(kind: StringName, source: Vector3) -> String:
	if kind == &"melee":
		return "melee"
	if source.is_zero_approx():
		return ""
	if absf(source.x) > absf(source.z):
		return "side"
	return "front" if source.z < 0.0 else "rear"


static func spring_impulse(base: Vector3, source: Vector3) -> Vector3:
	if source.is_zero_approx():
		return base
	var direction: Vector3 = Vector3(source.x, 0, source.z).normalized()
	return Vector3(-direction.z * base.x, base.y - direction.x * 0.65, base.z * 0.45 + direction.x * 2.2)
