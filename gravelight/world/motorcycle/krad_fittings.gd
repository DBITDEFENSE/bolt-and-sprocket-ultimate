extends RefCounted
## One mesh per moving assembly. Rebuild only at a level transition, never
## on steering, riding, parking or a repeated snapshot. Model space is -Z ahead.
var installed := {}
var parts: Array[MeshInstance3D] = []


func fit(levels: Dictionary, frame: Node3D, fork: Node3D, front: Node3D, back: Node3D) -> void:
	if not is_instance_valid(frame) or installed == levels:
		return
	installed = levels.duplicate()
	for old in parts:
		if is_instance_valid(old):
			old.queue_free()
	parts.clear()
	var body := ProcKit.new()
	var bars := ProcKit.new()
	var brakes := int(levels.get("brakes",0))
	if brakes > 0:
		var rotor := ProcKit.new()
		_disc(rotor,brakes)
		_attach(rotor,front,"FrontRotor")
		if brakes > 1:
			_attach(rotor,back,"RearRotor")
		_caliper(bars,MotorcycleMesh.FRONT_AXLE,brakes,1)
		if brakes > 1:
			_caliper(body,MotorcycleMesh.REAR_AXLE,brakes,-1)
		if brakes == 3:
			_reservoir(bars)
	var ram := int(levels.get("ram",0))
	var armor := int(levels.get("armor",0))
	var engine := int(levels.get("engine",0))
	if ram > 0:
		_crash_guard(bars,ram)
	if engine > 0:
		_powertrain(body,engine)
	if armor > 0:
		_plates(body,bars,armor)
	if engine > 0 or armor > 0 or brakes > 1:
		_attach(body,frame,"ChassisKit")
	if ram > 0 or brakes > 0 or armor > 1:
		_attach(bars,fork,"ForkKit",MotorcycleMesh.steer_frame().affine_inverse())


func _attach(k: ProcKit, parent: Node3D, label: String, xf := Transform3D.IDENTITY) -> void:
	var batch := k.commit()
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = batch[0]
	mesh.transform = xf
	mesh.visibility_range_end = MotorcycleMesh.DETAIL_RANGE
	mesh.visibility_range_end_margin = 1.5
	for i: int in batch[1].size():
		mesh.set_surface_override_material(i,MotorcycleMesh.material(batch[1][i]))
	parent.add_child(mesh)
	parts.append(mesh)


static func _crash_guard(k: ProcKit, level: int) -> void:
	# A low swept hoop, then a protective flank cage and riveted plow.
	for s: float in [-1,1]:
		var tip := Vector3(s*0.293,0.512,-1.016)
		var bracket := Vector3(s*0.104,0.365,-0.754)
		k.tube("steel",PackedVector3Array([bracket,Vector3(s*0.159,0.35,-0.781),
			Vector3(s*0.274,0.38,-1.025),tip,Vector3(s*0.164,0.64,-0.681),
			Vector3(s*0.087,0.65,-0.604)]),0.022,8)
		k.beam("ochre",Vector3(0,0.457,-1.15),tip,0.071,0.063)
		k.bbox("black",tip,Vector3(0.075,0.088,0.088),Basis.IDENTITY,0.014)
		if level >= 2:
			k.tube("steel", PackedVector3Array([tip,Vector3(0.31*s,0.715,-0.943),
				Vector3(0.24*s,0.784,-0.755),Vector3(0.088*s,0.784,-0.544)]),0.021,8)
			k.beam("steel",Vector3(0,0.646,-1.102),Vector3(s*0.305,0.701,-0.944),0.036)
			k.beam("paint_dark",Vector3(0.248*s,0.455,-1.04),Vector3(0.24*s,0.776,-0.755),0.042)
			k.cyl("ochre",Vector3(0.309*s,0.678,-0.958),Vector3(0.304*s,0.626,-0.976),0.028,0.028,10)
		if level >= 3:
			var turn := Basis(Vector3.UP,-s*0.383)
			var plate := Vector3(s*0.156,0.447,-1.092)
			k.bbox("paint",plate,Vector3(0.332,0.236,0.034),turn,0.013)
			for y: float in [-0.09,0.09]:
				k.box("steel",plate+turn*Vector3(0,y,-0.023),Vector3(0.325,0.031,0.013),turn)
				for x: float in [-0.139,0.139]:
					var pin := plate+turn*Vector3(x,y,-0.028)
					k.cyl("alu",pin,pin+turn*Vector3.FORWARD*0.012,0.01,0.01,6)
			for j in 4:
				k.box("ochre",plate+turn*Vector3(-0.104+j*0.07,0,-0.02),Vector3(0.035,0.153,0.007),turn*Basis(Vector3.BACK,s*0.36))


static func _powertrain(k: ProcKit, level: int) -> void:
	for s: float in [-1,1]:
		var outlet := Vector3(s*0.21,0.301,0.793)
		var tail := Vector3(s*0.225,0.363,1.035)
		k.cyl("alu",outlet-Vector3(0,0.03,0.154),tail,0.051,0.06,16)
		var axis := (tail-outlet).normalized()
		k.ring("steel",tail,tail+axis*0.039,0.061,0.044,16)
		k.cyl("black",tail,tail+axis*0.003,0.045,0.045,16)
		for i in 3:
			var p := outlet.lerp(tail,0.25*i+0.21)
			k.cyl("ochre",p,p+axis*0.019,0.062,0.062,16)
		if level >= 2:
			# Ribbed air cleaners connected to the twin carburettors.
			var c := Vector3(s*0.21,0.618,-0.132)
			k.tube("steel",PackedVector3Array([Vector3(s*0.151,0.466,0.026),c+Vector3.BACK*0.063,c]),0.028,8)
			k.cyl("black",c+Vector3.DOWN*0.081,c+Vector3.UP*0.081,0.082,0.082,12)
			for i in 7:
				var p := c+Vector3.UP*(-0.079+i*0.026)
				k.cyl("ochre" if i in [0,6] else "alu",p,p+Vector3.UP*0.011,0.09,0.09,12)
		if level >= 3:
			k.tube("ochre",PackedVector3Array([Vector3(s*0.337,0.479,-0.194),
				Vector3(s*0.324,0.56,-0.297),Vector3(s*0.233,0.704,-0.289),
				Vector3(s*0.172,0.733,-0.248),Vector3(s*0.111,0.758,-0.167),
				Vector3(s*0.08,0.862,-0.163)]),0.023,10)
			var cap := Vector3(0.122*s,1.032,-0.266)
			k.beam("paint_dark",cap+Vector3.DOWN*0.089,cap,0.024)
			k.cyl("ochre",cap,cap+Vector3.UP*0.043,0.042,0.041,14)
			k.cyl("black",cap+Vector3.UP*0.043,cap+Vector3.UP*0.047,0.034,0.034,14)
			k.beam("lamp",cap+Vector3.UP*0.048,cap+Vector3(0.016*s,0.048,-0.022),0.004)


static func _plates(k: ProcKit, bars: ProcKit, level: int) -> void:
	for s: float in [-1,1]:
		var p := Vector3(s*0.32,0.613,0.676)
		k.bbox("paint",p,Vector3(0.035,0.323,0.385),Basis.IDENTITY,0.014)
		for y: float in [-0.116,0.116]:
			k.box("steel",p+Vector3(0.021*s,y,0),Vector3(0.012,0.031,0.368))
			for z: float in [-0.155,0.155]:
				var bolt := p+Vector3(0.027*s,y,z)
				k.cyl("ochre",bolt,bolt+Vector3.RIGHT*s*0.01,0.011,0.011,6)
		for j in 3:
			k.box("ochre",p+Vector3(s*0.019,0,-0.086+j*0.086),Vector3(0.008,0.157,0.036),Basis(Vector3.RIGHT,-s*0.36))
		if level >= 2:
			var guard := Vector3(0.326*s,1.058,-0.421)
			bars.bbox("paint",guard,Vector3(0.223,0.113,0.037),Basis(Vector3.UP,-s*0.217),0.014)
			bars.beam("steel",guard+Vector3(s*0.098,-0.018,0.02),Vector3(s*0.413,1.055,-0.303),0.015)
			bars.box("ochre",guard+Vector3(0,0.017,-0.02),Vector3(0.19,0.017,0.006),Basis(Vector3.UP,-s*0.217))
			k.bbox("paint_dark",Vector3(s*0.146,0.904,-0.245),Vector3(0.032,0.206,0.366),Basis.IDENTITY,0.013)
			for z: float in [-0.393,-0.119]:
				k.box("steel",Vector3(0.166*s,0.9,z),Vector3(0.012,0.183,0.021))
		if level >= 3:
			var front := Vector3(s*0.171,0.874,-0.585)
			bars.bbox("paint",front,Vector3(0.155,0.294,0.044),Basis(Vector3.RIGHT,0.31),0.016)
			for i in 4:
				bars.box("black",front+Vector3(0,-0.086+0.05*i,-0.056+0.016*i),Vector3(0.098,0.022,0.016),Basis(Vector3.RIGHT,0.31))
			var roll := Vector3(s*0.263,0.937,0.693)
			k.cyl("leather",Vector3(0,0.937,0.693),roll,0.132,0.132,20)
			k.cyl("paint_dark",roll*Vector3(0.67,1,1),roll*Vector3(0.81,1,1),0.137,0.137,20)
			k.bbox("ochre",Vector3(s*0.194,1.074,0.693),Vector3(0.05,0.013,0.055),Basis.IDENTITY,0.004)


static func _disc(k: ProcKit, level: int) -> void:
	for s: float in [-1,1]:
		var axis := Vector3.RIGHT*s
		var r := 0.158 if level < 3 else 0.202
		k.ring("alu",axis*0.057,axis*0.069,r,r-0.056,24)
		k.ring("steel",axis*0.063,axis*0.072,r-0.042,0.044,24)
		for i in 12:
			var a := TAU*i/12
			var offset := Vector3(0,cos(a),sin(a))*(r-0.019)
			k.cyl("black",axis*0.069+offset,axis*0.071+offset,0.006,0.006,6)


static func _caliper(k: ProcKit, axle: Vector3, level: int, toward: float) -> void:
	for s: float in [-1,1]:
		var pad := axle+Vector3(0.081*s,0.093 if level < 3 else 0.132,0.118*toward)
		k.beam("steel",axle+Vector3(s*0.085,0,0),pad,0.027)
		k.bbox("oxblood",pad,Vector3(0.064,0.119,0.07),Basis(Vector3.RIGHT,-0.57*toward),0.012)
		k.cyl("ochre",pad+Vector3.RIGHT*0.032*s,pad+Vector3.RIGHT*0.038*s,0.017,0.017,8)


static func _reservoir(k: ProcKit) -> void:
	var p := Vector3(0.213,1.089,-0.363)
	k.bbox("oxblood",p,Vector3(0.077,0.081,0.069),Basis.IDENTITY,0.009)
	k.cyl("steel",p+Vector3.UP*0.04,p+Vector3.UP*0.052,0.048,0.046,12)
	k.tube("rubber",PackedVector3Array([p,Vector3(0.176,1.041,-0.527),Vector3(0.103,0.833,-0.583),Vector3(0.09,0.472,-0.642)]),0.009)
