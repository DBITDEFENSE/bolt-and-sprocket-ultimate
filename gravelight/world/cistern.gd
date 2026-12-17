extends RefCounted
## The room is centred on (10,-10,18). A shallow recessed pan with four
## sloping sides meets the stone floor before any of the four doorways.
const CENTRE := Vector3(10.36,-10,18)
const HALF := Vector2(2.68,2.64)
const DROP := 0.18
const RAMP := 0.66
const SURFACE := -0.014
const INLET := Vector2(-1.92,-2.04)
# Keep the entire drain on the flat bed, inside the two sloping edges.
const DRAIN := Vector2(1.70,1.66)
const WATER := preload("res://gravelight/world/deep_brine.gdshader")


static func wet(world: Vector3) -> bool:
	var p := world - CENTRE
	var edge := minf(HALF.x - absf(p.x), HALF.y - absf(p.z))
	return p.y >= -DROP - 0.12 and p.y <= 0.06 and edge > -SURFACE * RAMP / DROP


static func floor_pan(art: Node3D) -> void:
	var pan := Props.group(art,"StoneCatchment",Vector3(CENTRE.x-10,0,0))
	var rim := PackedVector3Array()
	var bed := PackedVector3Array()
	var edges := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		edges.append(Vector3(corner.x*4-pan.position.x,0,corner.y*4))
		rim.append(Vector3(corner.x*HALF.x,0,corner.y*HALF.y))
		bed.append(Vector3(corner.x*(HALF.x-RAMP),-DROP,corner.y*(HALF.y-RAMP)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var j := (i+1)%4
		_quad(st,edges[i],edges[j],rim[j],rim[i])
		_quad(st,rim[i],rim[j],bed[j],bed[i])
	_quad(st,bed[0],bed[1],bed[2],bed[3])
	st.generate_normals()
	st.generate_tangents()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = st.commit()
	floor_mesh.material_override = Mats.get_mat("wet_concrete")
	pan.add_child(floor_mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = floor_mesh.mesh.create_trimesh_shape()
	body.add_child(shape)
	pan.add_child(body)
	var pool := MeshInstance3D.new()
	pool.name = "Brine"
	var sheet := PlaneMesh.new()
	sheet.size = HALF * 2.0
	pool.mesh = sheet
	pool.position.y = SURFACE
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("half_size", HALF)
	mat.set_shader_parameter("source", INLET)
	mat.set_shader_parameter("drain", DRAIN)
	pool.material_override = mat
	# The surface needs its local UVs and uniforms. Keep it outside Props.bake.
	art.get_parent().add_child(pool)
	pool.position += pan.position
	# Pipe from the wall riser to the outfall. The trickle lands at the
	# origin of the expanding wavelets in the water shader.
	var tap := Vector3(INLET.x,0.68,INLET.y)
	var bend := Vector3(INLET.x,0.68,-3.44)
	Props.pipe(pan, Vector3(-2.68,.68,-3.44),bend,.092,"rust")
	Props.pipe(pan,bend,tap,.092,"rust")
	Props.pipe(pan,tap,tap-Vector3.UP*.27,.092,"rust")
	var trickle := MeshInstance3D.new()
	var jet := CylinderMesh.new()
	jet.top_radius = .038
	jet.bottom_radius = .018
	jet.height = .45
	trickle.mesh = jet
	trickle.position = pan.position + tap - Vector3.UP*.485
	trickle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flow := ShaderMaterial.new()
	flow.shader = WATER
	flow.set_shader_parameter("trickle",true)
	trickle.material_override = flow
	art.get_parent().add_child(trickle)
	Props.cyl(pan,Vector3(DRAIN.x,-DROP+.016,DRAIN.y),.285,.032,"iron")
	for i in range(-3,4):
		Props.obox(pan,Vector3(DRAIN.x+i*.062,-DROP+.043,DRAIN.y),Vector3(.029,.022,.42-absf(i)*.043),"steel")
	for s: float in [-1,1]:
		for i in 12:
			var t := (i-5.5)/6.0
			Props.obox(pan,Vector3(s*(HALF.x+.061),.008,t*HALF.y),Vector3(.112,.023,.42),"stone")
			Props.obox(pan,Vector3(t*HALF.x,.008,s*(HALF.y+.061)),Vector3(.428,.023,.112),"stone")


static func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	# Godot front faces wind clockwise.
	for v: Vector3 in [a,c,b,a,d,c]:
		st.set_uv(Vector2(v.x,v.z)*.42)
		st.add_vertex(v)


static func channel(a: Node3D, x: float, z0: float, z1: float) -> void:
	var length := z1-z0
	var z := (z1+z0)*.5
	Props.obox(a,Vector3(x,.012,z),Vector3(.27,.024,length),"char")
	for s: float in [-1,1]:
		Props.obox(a,Vector3(x+s*.139,.033,z),Vector3(.045,.067,length),"rust")
	for i in ceili(length/2.0):
		var at := minf(z0+.86+i*2,z1-.25)
		for j in range(-2,3):
			Props.obox(a,Vector3(x,.056,at+j*.068),Vector3(.277,.022,.036),"iron")
	var stream := MeshInstance3D.new()
	stream.name = "Runoff"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(.237,length)
	stream.mesh = sheet
	stream.position = Vector3(x,.035,z)
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("channel",true)
	stream.material_override = mat
	# An ArrayMesh survives baking and keeps the strip's independent UVs.
	var st := SurfaceTool.new()
	st.create_from(sheet,0)
	stream.mesh = st.commit()
	a.add_child(stream)


static func grate(a: Node3D, at: Vector3, width: float, depth: float) -> void:
	Props.obox(a,at+Vector3.UP*.007,Vector3(width,.014,depth),"char")
	for s: float in [-1,1]:
		Props.obox(a,at+Vector3(0,.021,depth*s*.47),Vector3(width,.025,.041),"rust")
	var count := ceili(width/.09)
	for i in count:
		Props.obox(a,at+Vector3(((i+.5)/count-.5)*width,.022,0),Vector3(.036,.022,depth),"iron")
