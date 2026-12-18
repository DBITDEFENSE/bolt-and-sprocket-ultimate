extends Node3D
## Two independently reusable sites so a directed strike and an automatic
## strike can overlap. The shared blast pool still owns the central fireball.
const Plume := preload("res://gravelight/world/rocket/impact_plume.gd")
const Comfort := preload("res://gravelight/ui/combat_feedback.gd")
var plume: Plume
var sky: DirectionalLight3D
var white: ColorRect
var column: GPUParticles3D
var fires: Array[GPUParticles3D] = []
var sparks: GPUParticles3D
var age := 0.0
var flash_age := 99.0
var peak := 0.0
var live := false
var lit := false
var air := false


func _ready() -> void:
	top_level = true
	set_process(false)
	plume = Plume.reserve(self,"ImpactPlume")
	sky = DirectionalLight3D.new()
	sky.rotation_degrees = Vector3(-65,-32,0)
	sky.light_color = Color("ffe0b2")
	sky.light_energy = 0
	sky.shadow_enabled = false
	sky.visible = false
	add_child(sky)
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	white = ColorRect.new()
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.color = Color("ffefd4")
	white.hide()
	layer.add_child(white)
	Props.smoke(self,Vector3.UP,1.7,8.8,32,false)
	column = get_node("Smoke")
	column.emitting = false
	column.visibility_aabb = AABB(Vector3(-20,-5,-20),Vector3(66,89,60))
	column.draw_pass_1.size = Vector2(4,4)
	for i in 5:
		var at := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(2.33+i*0.78)
		fires.append(_fire(at,false))
	sparks = _fire(Vector3.UP*0.4,true)


func _fire(at: Vector3, ember: bool) -> GPUParticles3D:
	var fx := GPUParticles3D.new()
	fx.position = at
	fx.amount = 72 if ember else 17
	fx.lifetime = 3.25 if ember else 0.81
	fx.emitting = false
	fx.visibility_aabb = AABB(Vector3(-10,-1,-10),Vector3(28,30,20))
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.2,0.2,3.2) if ember else Vector3(0.31,0.067,0.26)
	pm.direction = Vector3.UP
	pm.spread = 34.0 if ember else 19.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 6.1 if ember else 2.6
	pm.gravity = Vector3(1.37,-0.6,0.4)
	pm.scale_curve = Props._curve_tex([[0.0,0.25],[0.18,1.0],[1.0,0.05]])
	pm.color_ramp = Props._ramp_tex([[0.0,Color(1,0.84,0.48,0.9)],[0.42,Color(1,0.28,0.026,0.72)],[1.0,Color(0.61,0.04,0,0)]])
	fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.062,0.134) if ember else Vector2(0.92,1.22)
	q.material = Props._particle_mat(Color(1,0.48,0.05), Color(1,0.21,0.01),1.35,true)
	fx.draw_pass_1 = q
	add_child(fx)
	return fx


func flash(amount: float) -> void:
	peak = amount * Comfort.strength(GLSettings.values)
	if peak <= 0:
		return
	flash_age = 0.0
	set_process(true)
	sky.show()
	white.show()
	_expose()


func _expose() -> void:
	var k := peak*exp(-flash_age*15)
	sky.light_energy = 19.0*k
	white.modulate.a = 0.91*k
	if flash_age > 0.36:
		white.hide()
		sky.hide()


func detonate(at: Vector3, collapse: bool) -> void:
	_stop()
	air = at.y > 21.0
	global_position = Vector3(at.x,0.12,at.z) if collapse else at
	live = true
	age = 0.0
	flash(1.0)
	plume.ignite(global_position,1.4 if collapse else 1.0,Comfort.strength(GLSettings.values))
	set_process(true)


func _stop() -> void:
	Effects.smoke_budget.stop(column)
	sparks.emitting = false
	for fx in fires:
		fx.emitting = false
	lit = false
	live = false


func _process(delta: float) -> void:
	if flash_age <= 0.36:
		flash_age += delta
		_expose()
	if not live:
		if flash_age > 0.36:
			set_process(false)
		return
	age += delta
	if age >= 0.38 and not lit:
		lit = true
		Effects.smoke_budget.start(column, true)
		if not air:
			# Seat each patch on ground below the strike, never in the air
			# where a roof panel was before SurfaceDamage opened it.
			var space := get_world_3d().direct_space_state
			for fx in fires:
				var pos := fx.global_position
				var ray := PhysicsRayQueryParameters3D.create(Vector3(pos.x,0.63,pos.z),Vector3(pos.x,-0.27,pos.z),1)
				var hit := space.intersect_ray(ray)
				if not hit.is_empty():
					fx.global_position = hit.position+Vector3.UP*0.12
					fx.restart()
					fx.emitting = true
		if peak > 0.0:
			sparks.restart()
			sparks.emitting = true
	if age >= 7.0 and age < 7.0+delta:
		Effects.smoke_budget.stop(column)
	if age >= 14.0 and sparks.emitting:
		sparks.emitting = false
	if age >= 18.0 and age < 18.0+delta:
		for fx in fires:
			fx.emitting = false
	if age >= 27.0:
		_stop()
