extends RefCounted
## Local presentation of an already-resolved Crucible hit. All clients get
## the same ordered endpoints. This code never selects victims or deals damage.
const COLORS := {
	&"burn": Color(1.0, 0.38, 0.045), &"shock": Color(0.58, 0.28, 1.0),
	&"freeze": Color(0.11, 0.87, 1.0), &"blast": Color(1.0, 0.065, 0.19),
	&"turn": Color(0.33, 1.0, 0.22)
}
const SOUNDS := {
	&"burn": "firezed_burst", &"shock": "wire_zap", &"freeze": "glasshide_shatter",
	&"blast": "blast_pop", &"turn": "horror_whisper"
}


static func play(effect: StringName, origin: Vector3, point: Vector3, links: PackedVector3Array) -> void:
	if not COLORS.has(effect) or not point.is_finite() or not origin.is_finite():
		return
	var pool := Effects.get_node_or_null("CrucibleFx") as Pool
	if pool == null:
		pool = Pool.new()
		pool.name = "CrucibleFx"
		Effects.add_child(pool)
	pool.strike(effect, origin, point, links)


class Stroke:
	var start: Transform3D
	var drift: Vector3
	var length_gain: float
	var tint: Color
	var life: float
	var age: float


## One draw call for every live tracer, fork and spark together. No timers,
## tweens, lights or physics probes. Skip work entirely between procs.
class Pool extends MultiMeshInstance3D:
	const LIMIT := 256
	var strokes: Array[Stroke] = []
	var live := 0
	var replace := 0
	var last_sound := {}

	func _ready() -> void:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.disable_receive_shadows = true
		var box := BoxMesh.new()
		box.material = mat
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = box
		multimesh.instance_count = LIMIT
		for i in LIMIT:
			strokes.append(Stroke.new())
		GLBus.match_started.connect(clear_pool)
		clear_pool()

	func clear_pool(_map_id := &"") -> void:
		live = 0
		replace = 0
		last_sound.clear()
		multimesh.visible_instance_count = 0
		set_process(false)

	func _line(a: Vector3, b: Vector3, color: Color, width: float, life: float, drift := Vector3.ZERO, gain := 0.0) -> void:
		var distance := a.distance_to(b)
		if distance < 0.001:
			return
		var index := live
		if live < LIMIT:
			live += 1
		else:
			index = replace
			replace = (replace + 1) % LIMIT
		var s := strokes[index]
		var dir := (b - a) / distance
		var up := Vector3.RIGHT if absf(dir.y) > 0.98 else Vector3.UP
		var shape := Basis.looking_at(dir, up).scaled_local(Vector3(width, width, distance))
		s.start = Transform3D(shape, (a + b) * 0.5)
		s.drift = drift
		s.tint = color
		s.age = 0.0
		s.life = life
		s.length_gain = gain
		multimesh.set_instance_transform(index, s.start)
		multimesh.set_instance_color(index, color)

	func _process(delta: float) -> void:
		var i := 0
		while i < live:
			var s := strokes[i]
			s.age += delta
			if s.age >= s.life:
				live -= 1
				strokes[i] = strokes[live]
				strokes[live] = s
				continue
			var t := s.age / s.life
			var pose := s.start
			pose.origin += s.drift * t
			pose.basis.z *= 1.0 + t * s.length_gain
			multimesh.set_instance_transform(i, pose)
			multimesh.set_instance_color(i, Color(s.tint, s.tint.a * (1.0 - t * t)))
			i += 1
		multimesh.visible_instance_count = live
		if live == 0:
			set_process(false)

	func strike(effect: StringName, origin: Vector3, point: Vector3, links: PackedVector3Array) -> void:
		var color: Color = COLORS[effect]
		var dir := origin.direction_to(point)
		var camera := get_viewport().get_camera_3d()
		if origin.distance_squared_to(point) >= 0.5:
			var muzzle := origin + dir * 0.48
			if camera != null and camera.global_position.distance_squared_to(origin) < 0.01:
				muzzle += camera.global_basis * Vector3(0.105, -0.073, 0)
			_line(muzzle, point, color, 0.016, 0.085)
			_line(muzzle, point, Color(color, 0.22), 0.042, 0.105)
		elif dir.is_zero_approx():
			dir = -camera.global_basis.z if camera != null else Vector3.FORWARD
		var right := dir.cross(Vector3.RIGHT if absf(dir.y) > 0.98 else Vector3.UP).normalized()
		var up := right.cross(dir)
		match effect:
			&"burn": # Fountain of rising embers.
				for i in 14:
					var ember := Vector3(cos(2.4 * i), 0.7 + 0.23 * (i % 5), sin(2.4 * i))
					var start := point + ember * 0.095
					_line(start, start + Vector3.UP * 0.15, color.lerp(Color.YELLOW, 0.18 * (i % 4)), 0.033, 0.37 + 0.025 * i, ember * 0.59, -0.8)
			&"shock":
				_arc(point, point + up * 0.45 + right * 0.19, color)
				_arc(point, point - up * 0.29 - right * 0.45, color)
				var last := point
				for i in mini(links.size(), 8):
					if links[i].is_finite() and links[i].distance_squared_to(last) > 0.001:
						_arc(last, links[i], color)
						last = links[i]
			&"freeze": # Six arms with paired crystal branches.
				for i in 6:
					var arm := right.rotated(dir, i * TAU / 6.0)
					_line(point, point + arm * 0.48, color, 0.037, 0.35, arm * 0.43, -0.85)
					for side: float in [-1.0, 1.0]:
						var root := point + arm * 0.26
						_line(root, root + arm.rotated(dir, side * 0.84) * 0.18, color, 0.024, 0.27, arm * 0.4, -0.85)
			&"blast": # Expanding, broken shock front.
				for i in 18:
					var radius := right.rotated(dir, i * TAU / 18.0)
					var tangent := radius.cross(dir) * 0.036
					var mid := point + radius * 0.225
					_line(mid - tangent, mid + tangent, color, 0.061, 0.29, radius * 1.12, 5.0)
					if i % 3 == 0:
						_line(point, mid, color.lightened(0.32), 0.04, 0.21, radius * 0.91, -0.66)
			&"turn": # Two green coils winding up around the convert.
				for i in 30:
					var a := i * PI / 5.0
					var mid := point + Vector3.UP * (0.08 * (i % 15) - 0.53)
					var first := Vector3(cos(a), 0, sin(a)) * 0.41
					var next := first.rotated(Vector3.UP, -PI / 5.0)
					_line(mid + first, mid + next + Vector3.UP * 0.08, color, 0.029, 0.64, Vector3.UP * 0.51 - first * 0.64, -0.55)
		multimesh.visible_instance_count = live
		set_process(true)
		var frame := Engine.get_physics_frames()
		if frame - int(last_sound.get(effect, -1000)) >= 5:
			last_sound[effect] = frame
			AudioDirector.play_3d(SOUNDS[effect], point, -3.0)

	func _arc(a: Vector3, b: Vector3, color: Color) -> void:
		var last := a
		var spread := minf(a.distance_to(b) * 0.18, 0.23)
		for i in 7:
			var target := a.lerp(b, float(i + 1) / 7.0)
			if i != 6:
				target += Vector3(sin(i * 4.2), cos(i * 5.0), sin(i * 2.5)) * spread
			_line(last, target, color, 0.054, 0.28)
			_line(last, target, Color(0.91, 0.86, 1.0, 0.63), 0.022, 0.13)
			last = target
