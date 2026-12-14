extends Node3D
## One local effect per mirrored event. Two short-lived batches of debris,
## one light, and a rolling cloud. The match owns all gameplay consequences.
const CLOUD := preload("res://gravelight/world/rocket/impact_cloud.gdshader")
var age := 0.0
var ground := true
var light: OmniLight3D
var lobes: Array[MeshInstance3D] = []
var wave: MeshInstance3D
var flights: Array[MultiMesh] = []


static func spawn(root: Node3D, at: Vector3, size := 1.0, on_ground := true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fx := new()
	fx.name = "ImpactPlume"
	fx.ground = on_ground
	root.add_child(fx)
	fx.top_level = true
	fx.global_position = at
	fx.scale = Vector3.ONE * size
	fx._build()


func _cloud(geometry: PrimitiveMesh, seed: float, shock := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = geometry
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD
	mat.set_shader_parameter("seed",seed)
	mat.set_shader_parameter("shock",shock)
	mi.material_override = mat
	add_child(mi)
	return mi


func _build() -> void:
	light = OmniLight3D.new()
	light.position.y = 2.4
	light.light_color = Color("ffaf5d")
	light.omni_range = 26*scale.x
	add_child(light)
	if ground:
		wave = _cloud(PlaneMesh.new(),0,true)
		wave.position.y = .13
	var card := QuadMesh.new()
	for i in 13:
		lobes.append(_cloud(card,i*31.23))
	for glow in [false,true]:
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		var chunk := BoxMesh.new()
		chunk.size = Vector3(.055,.062,.28) if glow else Vector3(.32,.18,.51)
		chunk.material = Mats.get_mat("bulb_warm" if glow else "rock_dark")
		mesh.mesh = chunk
		mesh.instance_count = 52 if glow else 33
		var debris := MultiMeshInstance3D.new()
		debris.multimesh = mesh
		debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(debris)
		flights.append(mesh)
	_process(0.0)


func _process(delta: float) -> void:
	age += delta
	if age >= 7.6:
		queue_free()
		return
	light.light_energy = 31*exp(-age*4.8) + maxf(0,1.5-age)*(1.2+.5*sin(age*33))
	light.visible = age < 1.5
	if ground and wave.visible:
		wave.scale = Vector3.ONE*(.3+22*(1-exp(-age*2.2)))
		wave.material_override.set_shader_parameter("age",age)
		wave.visible = age < 1.42
	for i in lobes.size():
		var mi := lobes[i]
		var t := age - i*.059
		mi.visible = t >= 0 and t < 6.75
		if not mi.visible:
			continue
		var burst := 1.0-exp(-t*5)
		var high := i == 0 or i >= 9
		var lift := t*(2.25 if high else .94)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var spread := (1.6 if high else 4.7) * burst + t*.38
		mi.position = dir*spread + Vector3(t*.6,lift+burst*(4.8 if high else 1.64),0)
		mi.scale = Vector3.ONE * (1.1+burst*(14.4 if high else 9.8)+t*1.67)
		mi.material_override.set_shader_parameter("age",t)
	for batch in flights:
		if batch.visible_instance_count == 0:
			continue
		var sparks := batch == flights[1]
		var count := 0
		for i in batch.instance_count:
			var v := 5.4+11*absf(sin(i*43.1))
			var t := age-(i%6)*.027
			if t < 0 or t > v/6.7:
				continue
			var y := v*t-9*t*t
			if ground and y < 0:
				var skip := t-v/9
				y = maxf(0,skip*(v*.27-9*skip))
			var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*t*(3.4+absf(sin(i*35.3))*6.5)
			p.y = y+.19
			var size := (.5+absf(sin(i*5.4)))*(1.0-smoothstep(v/9,v/6.7,t))
			var b := Basis(Vector3(1,2,.47).normalized(),i+t*(13 if sparks else 6))
			batch.set_instance_transform(count,Transform3D(b.scaled(Vector3.ONE*size),p))
			count += 1
		batch.visible_instance_count = count
