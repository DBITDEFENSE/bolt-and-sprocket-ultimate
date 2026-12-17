extends Node3D
## One local effect per mirrored event. Two short-lived batches of debris,
## one light, and a rolling cloud. The match owns all gameplay consequences.
const CLOUD := preload("res://gravelight/world/rocket/impact_cloud.gdshader")
const EJECTA := preload("res://gravelight/world/rocket/impact_spray.gdshader")
const SPRAY_LIFE := 1.05
var pooled := false
var strike_fx := false
var punch := 0.0
var density := 1.0
var spray: MultiMeshInstance3D
var age := 0.0
var ground := true
var light: OmniLight3D
var lobes: Array[MeshInstance3D] = []
var wave: MeshInstance3D
var flights: Array[MultiMesh] = []


static func spawn(root: Node3D, at: Vector3, size := 1.0, on_ground := true) -> void:
	_spawn(root, at, size, on_ground, -1.0)


## Only actual landings use the fast profile. A burst on a roof must not
## leave a flat wave hanging in the air after the roof opens.
static func strike(root: Node3D, at: Vector3, size: float, strength: float) -> void:
	_spawn(root, at, size, at.y <= 0.45, clampf(strength, 0.0, 1.0))


static func _spawn(root: Node3D, at: Vector3, size: float, on_ground: bool, strength: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fx := new()
	fx.name = "ImpactPlume"
	fx.ground = on_ground
	fx.strike_fx = strength >= 0.0
	fx.punch = maxf(0.0, strength)
	if fx.strike_fx:
		var preset := Effects.blast.preset_k() if Effects.blast != null else 1.0
		fx.density = clampf(Effects.particles_k() * preset, 0.16, 1.0)
	root.add_child(fx)
	fx.top_level = true
	fx.global_position = at
	fx.scale = Vector3.ONE * size
	fx._build()


static func reserve(root: Node3D, label: String) -> Node3D:
	var fx := new()
	fx.name = label
	fx.pooled = true
	fx.strike_fx = true
	fx.punch = 1.0
	var preset := Effects.blast.preset_k() if Effects.blast != null else 1.0
	fx.density = clampf(Effects.particles_k()*preset,0.16,1.0)
	root.add_child(fx)
	fx.top_level = true
	fx._build()
	fx.hide()
	fx.set_process(false)
	return fx


func ignite(at: Vector3, size: float, strength: float) -> void:
	global_position = at
	scale = Vector3.ONE*size
	age = 0
	punch = strength
	for mi in lobes:
		mi.material_override.set_shader_parameter("strike",punch)
		mi.material_override.set_shader_parameter("soft",punch <= 0.0)
	wave.material_override.set_shader_parameter("strike",punch)
	wave.position.y = (0.13 - at.y)/size
	wave.visible = false
	spray.visible = false
	for batch in flights:
		batch.visible_instance_count = 0
	show()
	set_process(true)
	_process(0.0)


func _cloud(geometry: PrimitiveMesh, seed: float, shock := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = geometry
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD
	mat.set_shader_parameter("seed",seed)
	mat.set_shader_parameter("shock",shock)
	mat.set_shader_parameter("strike",punch)
	mat.set_shader_parameter("soft",strike_fx and punch == 0.0)
	mi.material_override = mat
	add_child(mi)
	return mi


## One draw call for the fan of earth and ash. The shader grows each
## streak along its own local axis, then lets the tip shear and disperse.
func _spray() -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = maxi(5, roundi(22 * density * punch))
	mesh.custom_aabb = AABB(Vector3(-24,-3,-24),Vector3(48,30,48))
	for i in mesh.instance_count:
		var angle := i * 2.39996
		var slope := 0.16 + 1.05 * absf(sin(i * 5.19 + 0.53))
		var axis := Vector3(cos(angle),slope,sin(angle)).normalized()
		var side := Vector3.UP.cross(axis).normalized()
		var reach := (9.0 + 12.0 * absf(sin(7.1 * i + 0.8))) * (0.55 + 0.45 * punch)
		var width := 1.1 + 2.3 * absf(cos(3.72 * i))
		var pose := Basis(side * width, axis * reach, side.cross(axis))
		mesh.set_instance_transform(i, Transform3D(pose, Vector3.UP * 0.2))
		mesh.set_instance_custom_data(i, Color(float(i)/23.0, absf(sin(i*5.7)), absf(cos(i*8.3))))
	spray = MultiMeshInstance3D.new()
	spray.name = "EarthFan"
	spray.multimesh = mesh
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = EJECTA
	spray.material_override = mat
	add_child(spray)


func _build() -> void:
	if not strike_fx:
		light = OmniLight3D.new()
		light.position.y = 2.4
		light.light_color = Color("ffaf5d")
		light.omni_range = 26*scale.x
		add_child(light)
	if punch > 0.0:
		_spray()
	if ground and (not strike_fx or punch > 0.0):
		wave = _cloud(PlaneMesh.new(),0,true)
		wave.position.y = .13
	var card := QuadMesh.new()
	for i in roundi(lerpf(5.0,13.0,density)):
		lobes.append(_cloud(card,i*31.23))
	for glow in [false,true]:
		if glow and strike_fx and punch == 0.0:
			continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		var chunk := BoxMesh.new()
		chunk.size = Vector3(.055,.062,.28) if glow else Vector3(.32,.18,.51)
		chunk.material = Mats.get_mat("bulb_warm" if glow else "rock_dark")
		mesh.mesh = chunk
		mesh.instance_count = roundi((52 if glow else 33) * density * (1.0 + 0.45 * punch))
		var debris := MultiMeshInstance3D.new()
		debris.multimesh = mesh
		debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(debris)
		flights.append(mesh)
	_process(0.0)


func _process(delta: float) -> void:
	age += delta
	if age >= 7.6:
		if pooled:
			hide()
			set_process(false)
		else:
			queue_free()
		return
	# The shared blast pool already owns the landing light and its quality cap.
	if light != null and light.visible:
		light.visible = age < 1.5
		light.light_energy = 31*exp(-age*4.8) + maxf(0,1.5-age)*(1.2+.5*sin(age*33))
	# Live strikes lead with the flash. Fire, ring and fan follow in order.
	if pooled:
		wave.visible = punch > 0 and age >= 0.075 and age < 0.8
		spray.visible = punch > 0 and age >= 0.12 and age < SPRAY_LIFE+0.12
	if spray != null and spray.visible:
		spray.material_override.set_shader_parameter("life",minf(1.0,(age - (0.12 if pooled else 0.0)) / SPRAY_LIFE))
		spray.visible = age < SPRAY_LIFE + (0.12 if pooled else 0.0)
	if wave != null and wave.visible:
		var sweep := (age - (0.075 if pooled else 0.0)) * (1.0 + punch * 1.4)
		wave.scale = Vector3.ONE*(.3+(51.0 if pooled else 22+9*punch)*(1-exp(-sweep*2.2)))
		wave.material_override.set_shader_parameter("age",sweep)
		wave.visible = sweep < 1.42
	for i in lobes.size():
		var mi := lobes[i]
		var t := age - (0.027 if pooled else 0.0) - i * lerpf(.059,.011,punch)
		mi.visible = t >= 0 and t < 6.75
		if not mi.visible:
			continue
		var burst := 1.0-exp(-t*(5+10*punch))
		var high := i == 0 or i >= 9
		var lift := t*(2.25 if high else .94) + punch*burst*(1.8 if high else .25)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var spread := (1.6 if high else 4.7) * burst * (1.0+.45*punch) + t*.38
		mi.position = dir*spread + Vector3(t*.6,lift+burst*(4.8 if high else 1.64),0)
		mi.scale = Vector3.ONE * (1.1+burst*(14.4 if high else 9.8)*(1.0+.15*punch)+t*1.67)
		mi.material_override.set_shader_parameter("age",t)
	for batch in flights:
		var sparks := batch != flights[0]
		if pooled:
			if age < 0.12 or (sparks and punch <= 0.0):
				batch.visible_instance_count = 0
				continue
			if age > 0.23 and batch.visible_instance_count == 0:
				continue
		elif batch.visible_instance_count == 0:
			continue
		var count := 0
		for i in batch.instance_count:
			var v := 5.4+11*absf(sin(i*43.1))
			var t := (age-(0.12 if pooled else 0.0))*(1.0+.73*punch)-(i%6)*lerpf(.027,.008,punch)
			if t < 0 or t > v/6.7:
				continue
			var y := v*t-9*t*t
			if ground and y < 0:
				var skip := t-v/9
				y = maxf(0,skip*(v*.27-9*skip))
			var p := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*t*(3.4+absf(sin(i*35.3))*6.5)
			p *= 1.0 + punch * (1.12 if sparks else .55)
			p.y = y*(1.0 + .55*punch)+.19
			var size := (.5+absf(sin(i*5.4)))*(1.0-smoothstep(v/9,v/6.7,t))
			var b := Basis(Vector3(1,2,.47).normalized(),i+t*(13 if sparks else 6))
			if sparks and punch > 0.0:
				var along := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
				along.y = (v - 18*t)*.095
				b = Basis.looking_at(along).scaled_local(Vector3(1,1,1 + 3.0*punch*exp(-t*2.0)))
			batch.set_instance_transform(count,Transform3D(b.scaled(Vector3.ONE*size),p))
			count += 1
		batch.visible_instance_count = count
