extends Node3D
## Original haunted convoy silhouette. Local forward is -Z.
var turret: Node3D
var wheels: Array[Node3D] = []
var pulse: OmniLight3D
var jolt := 0.0


func _part(parent: Node3D, kit: ProcKit) -> MeshInstance3D:
	var built := kit.commit()
	var mesh: ArrayMesh = built[0]
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i,Mats.get_mat(built[1][i]))
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	return part


func _ready() -> void:
	var k := ProcKit.new()
	k.bbox("olive_steel",Vector3(0,.93,0),Vector3(2.54,.89,5.97),Basis.IDENTITY,.16)
	k.bbox("olive_steel",Vector3(0,1.46,.28),Vector3(2.93,.47,5.3),Basis.IDENTITY,.12)
	k.bbox("olive_steel",Vector3(0,1.35,-2.51),Vector3(2.64,.37,1.04),Basis(Vector3.RIGHT,-.48),.06)
	k.bbox("iron",Vector3(0,1.74,2.26),Vector3(1.68,.11,.92))
	for i in 9:
		k.bbox("char",Vector3(0,1.8,1.91+i*.088),Vector3(1.44,.035,.032))
	for s: float in [-1,1]:
		var x := s*1.34
		k.bbox("rubber",Vector3(x,.64,0),Vector3(.51,1.14,5.96),Basis.IDENTITY,.23)
		for i in 36:
			var z := i*.164-2.87
			for y: float in [.085,1.195]:
				k.bbox("iron",Vector3(x,y,z),Vector3(.65,.124,.13))
			k.bbox("steel",Vector3(x,.151,z),Vector3(.68,.04,.057))
		for end: float in [-1,1]:
			for i in 6:
				var a := PI*(i+.5)/6
				k.bbox("iron",Vector3(x,.64-.54*cos(a),end*(2.9+.28*sin(a))),Vector3(.65,.113,.29),Basis(Vector3.RIGHT,end*a))
		k.bbox("olive_steel",Vector3(x,1.31,.08),Vector3(.77,.095,6.27))
		for i in 6:
			var p := Vector3(s*1.595,.647,-2.42+.974*i)
			k.cyl("rubber",p-Vector3.RIGHT*s*.16,p+Vector3.RIGHT*s*.055,.478,.478,24)
			k.cyl("olive_steel",p,p+Vector3.RIGHT*s*.089,.429,.392,24)
			k.cyl("steel",p,p+Vector3.RIGHT*s*.118,.14,.124)
		for z: float in [1.09,2.29]:
			k.cyl("olive_drab",Vector3(x,1.59,z-.51),Vector3(x,1.59,z+.51),.214,.214)
			for d: float in [-.34,.34]:
				k.cyl("iron",Vector3(x,1.59,z+d),Vector3(x,1.59,z+d+.07),.224,.224)
		k.bbox("olive_drab",Vector3(x,1.525,-1.84),Vector3(.44,.34,1.04))
		k.blob("snow",Vector3(x,1.695,-1.84),Vector3(.22,.057,.49))
		k.cyl("iron",Vector3(s*.896,1.46,-2.54),Vector3(s*.896,1.46,-2.81),.16,.16)
		k.cyl("flood_glass",Vector3(s*.896,1.46,-2.81),Vector3(s*.896,1.46,-2.83),.124,.124)
	_part(self,k)
	# A shared spinning hub texture made of recessed holes and lugs.
	var hub := ProcKit.new()
	for i in 8:
		var v := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/8)
		hub.cyl("char",v*.29,v*.29+Vector3.RIGHT*.012,.056,.059,8)
		hub.cyl("iron",v*.17,v*.17+Vector3.RIGHT*.024,.026,.026,6)
	var prototype := _part(self,hub)
	for s: float in [-1,1]:
		for i in 6:
			var wheel := MeshInstance3D.new()
			wheel.mesh = prototype.mesh
			add_child(wheel)
			wheel.position = Vector3(s*1.686,.647,-2.42+.974*i)
			wheel.rotation.y = PI if s < 0 else 0
			wheels.append(wheel)
	prototype.free()
	turret = Props.group(self,"Crown",Vector3(0,1.76,-.38))
	k = ProcKit.new()
	k.cyl("iron",Vector3.DOWN*.13,Vector3.UP*.21,1.08,1.08,32)
	k.blob("olive_steel",Vector3(0,.54,.16),Vector3(1.27,.69,1.57),Basis.IDENTITY,.028,7,28,12,.0,3.1)
	k.cyl("olive_steel",Vector3(-.54,1,.44),Vector3(-.54,1.37,.44),.44,.4,24)
	k.cyl("iron",Vector3(-.54,1.37,.44),Vector3(-.54,1.421,.44),.431,.431,24)
	k.blob("snow",Vector3(-.54,1.424,.44),Vector3(.4,.041,.41))
	k.cyl("steel",Vector3(.65,.94,.92),Vector3(.77,2.71,1.05),.019,.009)
	k.blob("olive_steel",Vector3(0,.53,-1.3),Vector3(.54,.49,.34))
	k.cyl("olive_steel",Vector3(0,.54,-1.42),Vector3(0,.54,-4.98),.173,.104,20)
	k.cyl("iron",Vector3(0,.54,-4.96),Vector3(0,.54,-5.48),.176,.159,20)
	k.cyl("char",Vector3(0,.54,-5.48),Vector3(0,.54,-5.49),.119,.119)
	for s: float in [-1,1]:
		k.star("red_paint",Vector3(s*1.282,.61,.12),Vector3.RIGHT*s,Vector3.UP,.34)
		for i in 3:
			k.bbox("flood_glass",Vector3(s*(.58+i*.128),.71,-1.33+i*.04),Vector3(.058,.12,.081))
		k.beam("steel",Vector3(s*1.257,.32,-.55),Vector3(s*1.257,.32,.88),.034)
	_part(turret,k)
	pulse = OmniLight3D.new()
	pulse.omni_range = 4.3
	pulse.light_energy = 0
	pulse.light_color = Color("ff862f")
	pulse.position = Vector3(0,.65,-2.12)
	turret.add_child(pulse)
	for x: float in [-.94,.94]:
		Props.smoke(self,Vector3(x,1.63,2.96),.25,1.4,9)


func pose(t: float, distance: float, yaw: float, charge: float, delta: float) -> void:
	position.y = .026+.022*sin(t*13.1)
	rotation.z = .015*sin(t*8.3)
	for wheel in wheels:
		wheel.rotation.x = -distance/.48
	turret.rotation.y = rotate_toward(turret.rotation.y,yaw,delta*2.6)
	jolt = maxf(0,jolt-delta*4.4)
	turret.position.z = -.38+jolt*.23
	pulse.light_energy = (2.7+.8*sin(t*23))*charge+jolt*6.0
