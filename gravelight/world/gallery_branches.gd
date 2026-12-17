extends RefCounted
## The two transverse galleries. North and south are open over the entire
## floor. Wall fittings face local -Z and stop short of the walkable edge.
const Workshop := preload("res://gravelight/world/deep_workshop.gd")
const Headframe := preload("res://gravelight/world/headframe.gd")
const Water := preload("res://gravelight/world/deep_brine.gdshader")
const AXLE := Vector3(90,0,0)
const TEAL := "enamel:#173d3b"
const OXIDE := "enamel:#762e1e"


static func build(line: Node3D) -> void:
	var shell := line.get("shell") as Node3D
	var sump := Props.group(shell,"FloodedSump",Vector3(-34,-10,61))
	var bunker := Props.group(shell,"Bunker",Vector3(67,-10,61))
	for s: float in [-1,1]:
		var pumps := Props.group(sump,"Pumps",Vector3(s*5,0,0),s*90)
		var armor := Props.group(bunker,"Battlement",Vector3(s*5,0,0),s*90)
		_pumps(line,pumps,s)
		_battlement(line,armor,s)
	_sump_deck(line,sump)
	_bunker_vault(line,bunker)
	Props.bake(sump)
	Props.bake(bunker)
	# Brine needs its own local coordinates and must not cast shadows.
	_flood(sump)


## The two walls are rotated by +/-90 degrees. Use the same local coordinates
## for the face artwork and the simple wall collision, including on the east.
static func _cover(line: Node3D, wall: Node3D, center: Vector2, size: Vector2, depth: float) -> void:
	var at := wall.get_parent_node_3d().position + wall.transform * Vector3(center.x,center.y,-depth*0.5)
	line.call(&"_box",at,Vector3(depth,size.y,size.x),"")


static func _lamp(line: Node3D, root: Node3D, pos: Vector3, shade: Color, reach: float, energy: float) -> void:
	var at := root.transform * pos
	if root.get_parent() != line.shell:
		at = root.get_parent_node_3d().transform * at
	var light := Headframe.lamp(line,at,energy,reach)
	light.light_color = shade
	light.light_indirect_energy = 0.1
	light.light_volumetric_fog_energy *= 0.36
	light.shadow_enabled = false


static func _pendant(line: Node3D, room: Node3D, base: Vector3, roof: float, glass: String, shade: Color) -> void:
	Props.pipe(room,base,Vector3(base.x,roof,base.z),0.037)
	Props.cyl(room,base,0.37,0.095,"iron")
	Props.cyl(room,base+Vector3.DOWN*0.12,0.185,0.17,glass)
	Props.cyl(room,base+Vector3.DOWN*0.22,0.204,0.045,"rust")
	for i in 6:
		var a := TAU*i/6
		Props.cyl(room,base+Vector3(cos(a)*0.191,-0.122,sin(a)*0.191),0.014,0.18,"iron")
	_lamp(line,room,base+Vector3.DOWN*0.49,shade,9.2,3.55)


static func _pumps(line: Node3D, wall: Node3D, side: float) -> void:
	# High-water mark, cast iron suction bell and flanged return pipe.
	Props.obox(wall,Vector3(0,1.14,-0.047),Vector3(15.96,2.28,0.094),"pier_concrete")
	Props.obox(wall,Vector3(0,0.64,-0.097),Vector3(15.96,0.092,0.014),TEAL)
	_cover(line,wall,Vector2(0,1.14),Vector2(15.96,2.28),0.104)
	var p := Vector3(-2.6,1.43,-0.19)
	Props.cyl(wall,p,1.34,0.31,"rust",AXLE)
	Props.cyl(wall,p+Vector3.FORWARD*0.136,1.131,0.05,"char",AXLE)
	for i in 12:
		var a := TAU*i/12
		Props.cyl(wall,p+Vector3(cos(a)*1.209,sin(a)*1.209,-0.16),0.053,0.064,"iron",AXLE)
	if side < 0:
		for i in range(-5,6):
			var x := 0.192*i
			var h := 2*sqrt(1.13*1.13-x*x)
			Props.obox(wall,p+Vector3(x,0,-0.203),Vector3(0.072,h,0.058),"steel")
		Props.obox(wall,p+Vector3(0,0,-0.235),Vector3(2.25,0.083,0.046),"rust")
	else:
		Workshop.spoked_wheel(wall,p+Vector3.FORWARD*0.211,1.065)
	_cover(line,wall,Vector2(-2.6,1.43),Vector2(2.48,2.47),0.438)
	Workshop.plate(wall,Vector3(-2.6,3.22,-0.035),0,"SUMP    /    01" if side < 0 else "RETURN    /    02",TEAL)
	for x: float in [-5.35,-0.31,5.7]:
		Props.pipe(wall,Vector3(x,0,-0.242),Vector3(x,6.6,-0.242),0.173,"rust")
		for y: float in [0.39,2.9,4.96]:
			Props.cyl(wall,Vector3(x,y,-0.242),0.217,0.12,"iron")
		_cover(line,wall,Vector2(x,3.3),Vector2(0.36,6.6),0.417)
	Props.pipe(wall,Vector3(-5.35,4.81,-0.19),Vector3(5.7,4.81,-0.19),0.112,"rust")
	_cover(line,wall,Vector2(0.17,4.81),Vector2(11.05,0.23),0.292)
	# A graduated flood staff and the wheel bank for the discharge gates.
	Props.obox(wall,Vector3(0.65,1.41,-0.121),Vector3(0.29,2.82,0.06),"paint_cream")
	for i in 14:
		var w := 0.245 if i%5 == 4 else 0.128
		Props.obox(wall,Vector3(0.52+w/2,0.2*(i+1),-0.154),Vector3(w,0.048,0.012),OXIDE)
	Props.obox(wall,Vector3(3.44,1.66,-0.166),Vector3(3.08,2.02,0.236),TEAL)
	for i in 3:
		var x := 2.55+0.89*i
		Props.pipe(wall,Vector3(x,0,-0.16),Vector3(x,4.81,-0.16),0.072)
		Props.gauge(wall,Vector3(x,2.17,-0.284),0,0.184)
		Props.valve_wheel(wall,Vector3(x,1.33,-0.397),0,0.3,"brass" if i == 1 else "red_paint")
	_cover(line,wall,Vector2(3.44,1.66),Vector2(3.08,2.02),0.39)
	_cover(line,wall,Vector2(3.44,2.4),Vector2(2.0,4.8),0.211)
	if side > 0:
		Props.obox(wall,Vector3(3.44,3.08,-0.177),Vector3(0.73,0.34,0.35),"iron")
		Props.obox(wall,Vector3(3.44,3.08,-0.387),Vector3(0.62,0.195,0.094),"sodium")
		_lamp(line,wall,Vector3(3.44,2.95,-1.21),Color("ff993d"),6.2,2.1)


static func _sump_deck(line: Node3D, room: Node3D) -> void:
	# Flush inspection plates keep the same unbroken walking plane as the
	# surrounding shallow water. Both zombie rise pads are outside the strip.
	for i in 8:
		Props.obox(room,Vector3(0,0.018,2*i-7),Vector3(2.55,0.036,1.982),"steel_grate")
	for s: float in [-1,1]:
		Props.obox(room,Vector3(1.28*s,0.019,0),Vector3(0.105,0.038,15.99),"rust")
		for i in 16:
			Props.obox(room,Vector3(1.165*s,0.039,i-7.5),Vector3(0.076,0.007,0.71),"yellow_paint")
		var z := 2.6*s
		Props.pipe(room,Vector3(-5,5.52,z),Vector3(5,5.52,z),0.18,"rust")
		for x: float in [-3.45,3.45]:
			Props.cyl(room,Vector3(x,5.52,z),0.219,0.12,"iron",Vector3(0,0,90))
			Props.strut(room,Vector3(x,5.59,z),Vector3(x,6.6,z),0.069,"iron")
		_pendant(line,room,Vector3(s*2.34,4.07,z),5.52,"bulb_cold",Color("79deef"))
		Props.cable(room,Vector3(2.34*s,5.52,-2.6),Vector3(2.34*s,5.52,2.6),0.87)


static func _flood(room: Node3D) -> void:
	var pool := MeshInstance3D.new()
	pool.name = "Seepage"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(9.98,15.99)
	pool.mesh = sheet
	pool.position.y = 0.023
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := ShaderMaterial.new()
	water.shader = Water
	water.set_shader_parameter("half_size",sheet.size*0.5)
	water.set_shader_parameter("source",Vector2(-4.5,-2.6))
	water.set_shader_parameter("drain",Vector2(4.5,2.6))
	pool.material_override = water
	room.add_child(pool)


static func _battlement(line: Node3D, wall: Node3D, side: float) -> void:
	Props.obox(wall,Vector3(0,1.49,-0.063),Vector3(15.96,2.98,0.126),"bunker_concrete")
	Props.obox(wall,Vector3(0,0.52,-0.142),Vector3(15.96,1.04,0.04),"paint_green")
	Props.obox(wall,Vector3(0,1.06,-0.15),Vector3(15.96,0.058,0.042),"paint_cream")
	_cover(line,wall,Vector2(0,1.49),Vector2(15.96,2.98),0.16)
	for s: float in [-1,1]:
		for x: float in [s*3.15,s*7.6]:
			Props.obox(wall,Vector3(x,2.78,-0.208),Vector3(0.53,5.56,0.416),"bunker_concrete")
			Props.obox(wall,Vector3(x,1.06,-0.422),Vector3(0.535,0.139,0.02),OXIDE)
			_cover(line,wall,Vector2(x,2.78),Vector2(0.53,5.56),0.419)
		# Louvered air filters, set low in the outer bays.
		var p := Vector3(5.36*s,1.05,-0.219)
		Props.obox(wall,p,Vector3(2.52,1.53,0.191),"machine_grey")
		Props.obox(wall,p+Vector3.FORWARD*0.1,Vector3(2.29,1.29,0.035),"char")
		for i in 8:
			Props.obox(wall,p+Vector3(0,0.15*i-0.53,-0.155),Vector3(2.25,0.037,0.165),"steel",Vector3(-32,0,0))
		_cover(line,wall,Vector2(p.x,p.y),Vector2(2.52,1.53),0.418)
		Props.stencil(wall,p+Vector3(0,1.33,0.081),0,"B    07",56,Color("d9cc99"),0.009).visibility_range_end = 20
	Props.obox(wall,Vector3(0,1.62,-0.208),Vector3(5.56,2.42,0.21),"machine_grey")
	_cover(line,wall,Vector2(0,1.62),Vector2(5.56,2.42),0.418)
	if side < 0:
		_switchboard(line,wall)
	else:
		# The observation slot is sealed. Keep it clearly above eye level.
		Props.obox(wall,Vector3(0,1.94,-0.319),Vector3(4.89,0.94,0.06),"char")
		Props.obox(wall,Vector3(0,1.94,-0.351),Vector3(4.31,0.3,0.021),"glow_soft:#eb5022")
		for i in range(-5,6):
			Props.obox(wall,Vector3(0.401*i,1.94,-0.383),Vector3(0.036,0.62,0.096),"iron")
		for y: float in [1.68,2.2]:
			Props.obox(wall,Vector3(0,y,-0.39),Vector3(4.89,0.22,0.146),"steel")
		for x: float in [-2.09,0,2.09]:
			Props.obox(wall,Vector3(x,0.91,-0.365),Vector3(0.47,0.68,0.095),"iron")
			for y: float in [0.7,1.12]:
				Props.cyl(wall,Vector3(x,y,-0.421),0.067,0.062,"rust",AXLE)
		_lamp(line,wall,Vector3(0,2.14,-1.19),Color("ff5125"),6.6,2.2)


static func _switchboard(line: Node3D, wall: Node3D) -> void:
	Workshop.plate(wall,Vector3(0,2.53,-0.349),0,"SIGNALS    /    07",OXIDE)
	Props.obox(wall,Vector3(0,1.51,-0.326),Vector3(3.41,1.39,0.076),"char")
	for i in 10:
		var x := (i-4.5)*0.31
		Props.cyl(wall,Vector3(x,2.04,-0.38),0.047,0.047,"lamp_amber" if i%3 == 1 else "lamp_red_off",AXLE)
		for y: float in [1.81,1.59,1.37]:
			Props.cyl(wall,Vector3(x,y,-0.382),0.062,0.044,"brass",AXLE)
			Props.cyl(wall,Vector3(x,y,-0.403),0.034,0.012,"char",AXLE)
		if i%2 == 0:
			Props.cable(wall,Vector3(x,1.81,-0.423),Vector3(x+0.31,1.37,-0.423),0.44+i*0.029,0.018,8,OXIDE)
	for x: float in [-2.15,2.15]:
		Props.gauge(wall,Vector3(x,1.89,-0.335),0,0.279)
		Props.cyl(wall,Vector3(x,1.21,-0.364),0.189,0.104,"iron",AXLE)
		Props.obox(wall,Vector3(x,1.21,-0.427),Vector3(0.039,0.244,0.036),"paint_cream",Vector3(0,0,x*17))
	Props.obox(wall,Vector3(0,2.99,-0.19),Vector3(2.29,0.16,0.38),"iron")
	Props.obox(wall,Vector3(0,2.89,-0.3),Vector3(2.13,0.07,0.13),"bulb_warm")
	_lamp(line,wall,Vector3(0,2.69,-1.25),Color("ffd594"),7.35,2.67)


static func _bunker_vault(line: Node3D, room: Node3D) -> void:
	for z: float in [-7.6,-3.15,3.15,7.6]:
		var beam := Vector3(0,5.19,z)
		var size := Vector3(9.24,0.82,0.53)
		Props.obox(room,beam,size,"bunker_concrete")
		line.call(&"_box",room.position+beam,size,"")
		for s: float in [-1,1]:
			Props.strut(room,Vector3(s*4.72,3.76,z),Vector3(s*3.47,4.99,z),0.34,"bunker_concrete")
	for s: float in [-1,1]:
		Props.pipe(room,Vector3(s*1.64,4.58,-8),Vector3(s*1.64,4.58,8),0.115,"steel")
		Props.obox(room,Vector3(s*2.48,0.005,0),Vector3(0.086,0.01,15.93),"paint_cream")
		for z: float in [-7.6,-3.15,3.15,7.6]:
			Props.obox(room,Vector3(s*1.64,4.66,z),Vector3(0.31,0.38,0.088),"iron")
		for z: float in [-5.3,5.3]:
			Props.obox(room,Vector3(s*2.91,0.006,z),Vector3(0.65,0.012,3.05),"steel_grate")
	_pendant(line,room,Vector3(0,4.05,0),5.6,"bulb_cold",Color("bed2ef"))
