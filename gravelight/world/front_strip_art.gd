extends RefCounted
## Low ground fittings on the flight line. Permanent visual references use
## the western field's colours but stay lit for unpowered transport flights.

static func runway(host: Node3D, r: Rect2, cfg: Dictionary) -> void:
	var shell := Props.group(host,"LandingStrip",Vector3.ZERO)
	var h := float(cfg.paint_y)
	var lane := r.get_center().y
	var glow := {"edge_white":[],"edge_amber":[],"threshold_green":[],"end_red":[],"approach_white":[],"approach_amber":[]}
	var low := r.position.x
	var high := r.end.x
	Props.block(shell,Vector3(low,0,r.position.y),Vector3(high,h,r.end.y),"fl_floor")
	for x in range(int(low)+6,int(high),6):
		Props.obox(shell,Vector3(x,h,lane),Vector3(0.045,0.005,r.size.y),"grime")
	for x in range(int(low)+34,int(high)-27,21):
		Props.obox(shell,Vector3(x,h+0.006,lane),Vector3(11,0.012,0.36),"paint_cream")
	for z: float in [r.position.y+0.38,r.end.y-0.38]:
		Props.obox(shell,Vector3(r.get_center().x,h+0.006,z),Vector3(r.size.x,0.012,0.21),"paint_cream")
		for x in range(int(low)+2,int(high),int(cfg.markers_m)):
			var key := "edge_amber" if minf(x-low,high-x)<53 else "edge_white"
			var bulb := Vector3(x,0.09,z)
			glow[key].append(bulb)
			Props.cyl(shell,Vector3(x,0.047,z),0.18,0.06,"iron")
	for side: int in [-1,1]:
		var threshold := low if side < 0 else high
		for i in 8:
			var z := lane+(i-3.5)*1.65
			Props.obox(shell,Vector3(threshold-2*side,h+0.006,z),Vector3(3,0.012,0.67),"paint_cream")
			glow.threshold_green.append(Vector3(threshold-0.35*side,0.08,z))
			if i in [0,1,6,7]:
				glow.end_red.append(Vector3(threshold+1.5*side,0.08,z))
		var number := Label3D.new()
		number.text = "09" if side < 0 else "27"
		number.position = Vector3(threshold-side*14,0.049,lane)
		number.rotation = Vector3(-PI*0.5,side*PI*0.5,0)
		number.font_size = 244
		number.pixel_size = 0.032
		number.modulate = Color("cec8b9")
		number.shaded = true
		number.outline_size = 0
		number.double_sided = false
		SurfaceText.apply(number)
		shell.add_child(number)
		for z: float in [lane-2.1,lane+2.1]:
			Props.obox(shell,Vector3(threshold-side*37,h+0.004,z),Vector3(23,0.005,0.13),"grime")
	# Don't erect approach posts through the minehead. The long final is
	# out over open country, rising with the terrain's approach clearance.
	for i in range(1,16):
		var span := i*14.0
		var top := Vector3(high+span,0.5+span*0.035,lane)
		Props.cyl(shell,Vector3(top.x,top.y*0.5-0.42,lane),0.061,top.y+0.8,"iron")
		glow.approach_white.append(top)
		if i%3 == 1:
			Props.obox(shell,top-Vector3.UP*0.08,Vector3(0.1,0.1,6.5),"iron")
			for delta: int in [-3,-2,-1,1,2,3]:
				glow.approach_amber.append(top+Vector3.BACK*delta)
	for i in 3:
		glow.approach_white.append(Vector3(low-5.0*(i+1),0.09,lane))
	_flat(shell)
	var styles: Dictionary = AirfieldLights.load_config().glows
	for key: String in glow:
		_domes(shell,key,glow[key],styles[key])


static func _flat(shell: Node3D) -> void:
	Props.bake(shell)
	for piece in shell.get_children():
		if piece is MeshInstance3D:
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _domes(host: Node3D, key: String, points: Array, style: Dictionary) -> void:
	var model := MultiMesh.new()
	model.transform_format = MultiMesh.TRANSFORM_3D
	model.mesh = Props.unit_sphere()
	model.instance_count = points.size()
	for i in points.size():
		model.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(0.33,0.22,0.33)),points[i]))
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = Color(style.color)
	mat.emission_energy_multiplier = style.on
	mat.disable_fog = style.no_fog
	mat.albedo_color = mat.emission.darkened(0.5)
	var lamps := MultiMeshInstance3D.new()
	lamps.name = key
	lamps.multimesh = model
	lamps.material_override = mat
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.add_to_group(AirfieldLights.GLOW_GROUP)
	host.add_child(lamps)


static func apron(host: Node3D, a: Rect2, r: Rect2, gate: Vector3, cfg: Dictionary) -> void:
	var shell := Props.group(host,"Apron",Vector3.ZERO)
	Props.block(shell,Vector3(a.position.x,0,a.position.y),Vector3(a.end.x,0.015,a.end.y),"snow_trodden")
	# Ploughed banks and narrow boundary stakes frame the walking surface.
	for side: int in [-1,1]:
		var z := a.get_center().y+side*(a.size.y*0.5+0.3)
		Props.snow_drift(shell,Vector3(a.get_center().x,0,z),Vector3(a.size.x,1.15,1.4))
		var edge := r.get_center().y+side*(r.size.y*0.5+0.72)
		for i in 11:
			var length := (r.end.x-a.end.x)/11.0
			Props.snow_drift(shell,Vector3(a.end.x+length*(i+0.5),-0.18,edge), Vector3(length+3.8,1.1,1.8))
	for x: float in [a.position.x-0.1,a.end.x+0.1]:
		for step in range(int(a.position.y),int(a.end.y),4):
			if absf(step-gate.z)<10:
				continue
			Props.obox(shell,Vector3(x,0.58,step),Vector3(0.11,1.16,0.11),"beam")
			Props.obox(shell,Vector3(x,0.98,step),Vector3(0.12,0.18,0.12),"red_paint")
	for key: String in ["fighter","bomber"]:
		var at := ClimbLink._v3(cfg[key])
		var depth := 10.5 if key=="fighter" else 14.5
		for side: int in [-1,1]:
			Props.obox(shell,at+Vector3(0,0.02,side*depth),Vector3(21,0.009,0.15),"paint_cream")
			Props.obox(shell,at+Vector3(10.5*side,0.02,0),Vector3(0.15,0.009,depth*2),"paint_cream")
	# Foot route. Distinct lamp colours and a two-sided lintel at the gate.
	var half := float(cfg.gate_width)*0.5
	for side: int in [-1,1]:
		Props.obox(shell,gate+Vector3(0,1.58,side*(half+0.028)),Vector3(0.48,3.16,0.11),"iron")
		Props.obox(shell,gate+Vector3(0.18*side,3.53,0),Vector3(0.08,0.67,half*2.2),"machine_green")
		Props.stencil(shell,gate+Vector3(0.23*side,3.53,0),-90*side,"RAIL YARD" if side>0 else "EAST STRIP",68)
	Props.obox(shell,gate+Vector3(0,3.11,0),Vector3(0.48,0.095,half*2),"iron")
	for x: float in [0.38,-0.38]:
		Props.obox(shell,gate+Vector3(x,3.02,0),Vector3(0.27,0.1,1.6),"lantern_glass")
	_lamp(host,gate+Vector3(1.1,2.6,0),Color("ffcd88"),10)
	for side: int in [-1,1]:
		for i in 5:
			var at := gate+Vector3(11,0.018,side*(4.0+3.4*i))
			Props.obox(shell,at,Vector3(0.2,0.005,2.4),"dirt")
		Props.obox(shell,gate+Vector3(0.18,1.9,side*(half+1.3)),Vector3(0.08,0.48,2.32),"machine_green")
		Props.stencil(shell,gate+Vector3(0.22,1.9,side*(half+1.3)),-90,"BOMBER   >" if side<0 else "<   FIGHTER",50)
	_flat(shell)


static func _lamp(host: Node3D, at: Vector3, color: Color, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 1.8
	lamp.shadow_enabled = false
	lamp.omni_range = reach
	lamp.light_volumetric_fog_energy = 0.08
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 46
	lamp.distance_fade_length = 12
	host.add_child(lamp)


static func service(host: Node3D, label: String, at: Vector3) -> Vector3:
	var shell := Props.group(host,label.capitalize(),at)
	var size: Vector3
	match label:
		"operations":
			_operations(shell)
			_lamp(host,at+Vector3(1.3,3.8,3.1),Color("ffbc6d"),13)
			size = Vector3(6,5.6,5)
		"bowser":
			_bowser(shell)
			_lamp(host,at+Vector3(2.3,2.2,-1.6),Color("b9daf5"),11)
			size = Vector3(6,2.2,2)
		_:
			for j in 3:
				Props.crate(shell,Vector3((j-1)*1.32,0,0),1.28,0,"LUFTPOST")
			size = Vector3(4,1.3,1.3)
	Props.bake(shell)
	for piece in shell.get_children():
		if piece is MeshInstance3D:
			piece.visibility_range_end = 165
			piece.visibility_range_end_margin = 12
	return size


## Brick radio room with wraparound observation glass, shuttered service
## door and a striped windsock visible on the low turn to the threshold.
static func _operations(shell: Node3D) -> void:
	Props.obox(shell,Vector3(0,1.75,0),Vector3(6,3.5,5),"brick")
	Props.obox(shell,Vector3(0,3.58,0),Vector3(6.16,0.16,5.16),"iron")
	Props.obox(shell,Vector3(0,4.53,0),Vector3(5.84,1.8,4.84),"machine_green")
	for side: int in [-1,1]:
		for i in 6:
			Props.obox(shell,Vector3(0.94*(i-2.5),4.59,2.43*side),Vector3(0.84,1.28,0.06),"lantern_glass")
		for i in 5:
			Props.obox(shell,Vector3(2.93*side,4.59,0.9*(i-2)),Vector3(0.06,1.28,0.78),"lantern_glass")
		Props.obox(shell,Vector3(0,5.41,2.48*side),Vector3(6,0.19,0.23),"iron")
		Props.obox(shell,Vector3(0,3.24,2.52*side),Vector3(5.8,0.51,0.06),"machine_green")
		Props.stencil(shell,Vector3(0,3.24,2.55*side),180 if side==1 else 0,"KALTENBRUNN   /   OST",62)
	Props.obox(shell,Vector3(0,5.49,0),Vector3(6.25,0.16,5.25),"iron")
	Props.obox(shell,Vector3(0,5.61,0),Vector3(6.25,0.11,5.25),"snow")
	Props.obox(shell,Vector3(1.16,1.31,2.53),Vector3(2.45,2.62,0.1),"planks")
	for x: float in [-0.05,1.16,2.37]:
		Props.obox(shell,Vector3(x,1.3,2.61),Vector3(0.1,2.6,0.08),"iron")
	Props.cyl(shell,Vector3(-1.9,7.1,1.25),0.049,3,"iron")
	for i in 6:
		Props.cyl(shell,Vector3(-1.9+0.36*i,8.36-0.051*i,1.25),0.32-0.034*i,0.38,
				"red_paint" if i%2==0 else "paint_cream",Vector3(0,0,82))


static func _bowser(shell: Node3D) -> void:
	Props.obox(shell,Vector3(0,0.52,0),Vector3(6,0.31,1.85),"iron")
	for side: int in [-1,1]:
		for x: float in [-2.2,1.6]:
			Props.cyl(shell,Vector3(x,0.44,0.81*side),0.44,0.37,"rubber",Vector3(90,0,0))
			Props.cyl(shell,Vector3(x,0.44,1.0*side),0.21,0.035,"rust",Vector3(90,0,0))
	Props.cyl(shell,Vector3(-0.52,1.41,0),0.78,4.85,"machine_green",Vector3(0,0,90))
	for x: float in [-2.61,-1.23,0.46,1.51]:
		Props.cyl(shell,Vector3(x,1.41,0),0.802,0.11,"iron",Vector3(0,0,90))
	Props.obox(shell,Vector3(2.5,1.36,0),Vector3(0.96,1.6,1.67),"rust")
	Props.obox(shell,Vector3(2.5,1.59,-0.87),Vector3(0.88,0.6,0.065),"iron")
	Props.obox(shell,Vector3(2.5,1.7,-0.91),Vector3(0.57,0.14,0.025),"lantern_glass")
	Props.pipe(shell,Vector3(1.94,0.87,-0.86),Vector3(-2.52,0.87,-0.86),0.052)
	Props.stencil(shell,Vector3(-0.4,1.42,-0.79),0,"C3",64)
