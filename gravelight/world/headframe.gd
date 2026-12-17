extends RefCounted
## Suspended haulage gear, the III seam and the long rail tunnel.
## Positions are authored in the shared map frame, in metres.
const OXIDE := "enamel:#812e1a"
const GREEN := "enamel:#284440"
const CROSS := Vector3(0,0,90)
const AXLE := Vector3(90,0,0)
const BRASS := Color("ffdc8e")
const WHITE := Color("ede3c1")

static func build(line: Node3D) -> void:
	var g := Props.group(line.shell,"ThirdSeam",Vector3.ZERO)
	_bridge(line,g)
	_winch(line,g)
	_roof(line,g)
	Props.bake(g)
	for west in [true,false]:
		for z: float in [50,72]:
			_aisle(line,z,west)
	for x: float in [-65,96]:
		_station(line,x)

static func lamp(line: Node3D, pos: Vector3, energy: float, distance: float, cool := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(line.cfg.cold if cool else line.cfg.warm)
	l.light_energy = energy*float(line.cfg.lamp_power)
	l.omni_range = distance
	l.light_volumetric_fog_energy = line.cfg.fog_scatter
	l.distance_fade_enabled = true
	l.distance_fade_begin = line.cfg.lamp_fade_m
	l.distance_fade_length = line.cfg.lamp_end_m-line.cfg.lamp_fade_m
	l.light_specular = 0.46
	line.shell.add_child(l)
	line.fixtures.append(l)
	return l

static func _bridge(line: Node3D,g: Node3D) -> void:
	# Transverse boards overlay the continuous floor. The trusses carry
	# down to the two pairs of piers cut from the working floor.
	for i in 42:
		var z := 54.1667+i/3.0
		Props.obox(g,Vector3(10,-9.989,z),Vector3(5.65,0.025,0.326),"planks" if i%6 else "beam")
	for x: float in [7.14,12.86]:
		for y: float in [-8.89,-9.68,-10.46,-11.38]:
			Props.obox(g,Vector3(x,y,61),Vector3(0.32,0.14,14.1),"iron" if y > -10 else "beam")
		for j in 7:
			var z := 54.13+j*2
			Props.obox(g,Vector3(x,-9.45,z),Vector3(0.3,1.34,0.28),"iron")
			for y: float in [-9.68,-8.96]:
				Props.cyl(g,Vector3(x,y,z),0.06,0.34,"brass",CROSS)
			for s: float in [-1,1]:
				Props.strut(g,Vector3(x,-10.92+s*0.46,z),Vector3(x,-10.92-s*0.46,z+1.83),0.145,"beam")
		for z: float in [57.5,61.5]:
			var px := 7.34 if x<10 else 12.66
			line._box(Vector3(px,-12.11,z),Vector3(0.54,3.48,0.54),"")
			Props.obox(g,Vector3(px,-12.11,z),Vector3(0.53,3.48,0.53),"beam")
			for y: float in [-11.2,-12.9,-13.58]:
				Props.obox(g,Vector3(px,y,z),Vector3(0.56,0.19,0.56),"iron")
	for z: float in [56,60,64,67]:
		Props.obox(g,Vector3(10,-10.32,z),Vector3(6.24,0.27,0.31),"beam")
		Props.pipe(g,Vector3(7.6,-10.59,z),Vector3(12.4,-10.59,z),0.068)
	for x: float in [7.1,12.9]:
		for z: float in [55.2,66.8]:
			Props.obox(g,Vector3(x,-8.8,z),Vector3(0.27,2.46,0.27),"beam")
			line._box(Vector3(x,-8.54,z),Vector3(0.3,0.84,0.3),"")
			Props.lantern(g,Vector3(x,-7.3,z),-6.68)
			lamp(line,Vector3(x,-7.5,z),line.cfg.hall_energy,8.5)
	# Steel hoops and taut carrier lines stand out against the timber.
	for x: float in [7.48,12.52]:
		Props.obox(g,Vector3(x,-9.963,61),Vector3(0.065,0.035,14),"iron")
	for z: float in [48.3,54.4,61,67.6,73.7]:
		Props.obox(g,Vector3(10,-2.75,z),Vector3(32.0,0.52,0.56),"beam")
		Props.obox(g,Vector3(10,-4.2,z),Vector3(32.0,0.25,0.36),"iron")
		for i in 12:
			var x := -6+i*2.66667
			var rise := 1.0 if i%2 else -1.0
			Props.strut(g,Vector3(x,-3.5+rise*0.7,z),Vector3(x+2.66667,-3.5-rise*0.7,z),0.28,"beam")
		for x: float in [-5.78,25.78]:
			if z < 54 or z > 68:
				continue
			line._box(Vector3(x,-6.3,z),Vector3(0.44,7.4,0.46),"")
			Props.obox(g,Vector3(x,-6.3,z),Vector3(0.44,7.4,0.46),"beam")
			Props.strut(g,Vector3(x,-6.8,z),Vector3(x+(3 if x<10 else -3),-4.2,z),0.33,"beam")
	for z: float in [54.6,67.4]:
		for x: float in [7.16,12.84]:
			Props.pipe(g,Vector3(x,-8.91,z),Vector3(x,-2.43,z),0.05,"iron")
		var dir := 1.0 if z < 60 else -1.0
		var sign := Props.group(g,"Colliery",Vector3(10,-5.18,z),0 if dir>0 else 180)
		Props.obox(sign,Vector3.ZERO,Vector3(4.62,1.56,0.13),"brass")
		Props.obox(sign,Vector3(0,0,-0.07),Vector3(4.49,1.44,0.03),GREEN)
		Props.stencil(sign,Vector3(0,0.26,-0.096),0,"SCHACHT   III",70,WHITE,0.0068)
		Props.stencil(sign,Vector3(0,-0.36,-0.096),0,"K R E U Z W E G",39,BRASS,0.0061)
		Props.obox(sign,Vector3(0,0,0.07),Vector3(4.49,1.44,0.03),OXIDE)
		Props.stencil(sign,Vector3(0,0.22,0.096),180,"SEILFAHRT" if dir>0 else "VERLADUNG",70,WHITE,0.0075)
		Props.stencil(sign,Vector3(0,-0.39,0.096),180,"WELL    /    INN" if dir>0 else "RAIL   07",42,BRASS,0.0064)
		for x: float in [-1.62,1.62]:
			Props.cyl(sign,Vector3(x,1.05,-0.23),0.16,0.19,"iron")
			Props.cyl(sign,Vector3(x,0.94,-0.23),0.125,0.04,"bulb_warm")
		lamp(line,Vector3(10,-4.7,z-dir*1.2),2.9,6.2)
	for x: float in [9.25,10.75]:
		Props.cable(g,Vector3(x,-3.35,47),Vector3(x,-3.37,74.9),2.2,0.05,16)
	for row in 3:
		var y := -12.98+row*0.44
		Props.pipe(g,Vector3(-5.9,y,67.79),Vector3(25.9,y,67.79),0.125,OXIDE if row==1 else "iron")
		for x: float in [-4,1,6,11,16,21]:
			Props.cyl(g,Vector3(x,y,67.79),0.19,0.14,"brass",CROSS)
			line._box(Vector3(x+2.5,y,67.79),Vector3(5,0.29,0.33),"")
	for x: float in [1,11,21]:
		Props.obox(g,Vector3(x,-11.4,67.82),Vector3(1.86,0.78,0.24),GREEN)
		Props.stencil(g,Vector3(x,-11.47,67.677),0,"DRUCK    /    12 BAR",38,WHITE,0.0038)
		line._box(Vector3(x,-11.4,67.82),Vector3(1.86,0.78,0.24),"")
		Props.valve_wheel(g,Vector3(x,-12.55,67.55),0,0.27,"red_paint")
		Props.lantern(g,Vector3(x-1.5,-11.13,67.48),-10.32)
		lamp(line,Vector3(x-1.45,-11.6,66.64),2.4,7.5)
	Props.lantern(g,Vector3(10,-11.04,64),-10.3)
	lamp(line,Vector3(10,-11.67,64),2.45,9.8)
	lamp(line,Vector3(10,-6.3,61),4.2,13,true)

static func _winch(line: Node3D,g: Node3D) -> void:
	# Cast base, twin flywheels, a cable drum and drive motor.
	line._box(Vector3(16.5,-12.14,56.5),Vector3(4.8,3.42,4.5),"")
	var tr := Props.group(g,"Hoist",Vector3(16.5,-13.85,56.5))
	Props.obox(tr,Vector3(0,0.38,0),Vector3(4.8,0.76,4.5),"cellar_stone")
	Props.obox(tr,Vector3(0,0.87,0),Vector3(4.5,0.22,4.1),"iron")
	Props.cyl(tr,Vector3(0,2.25,0),0.91,2.6,"iron",CROSS)
	for j in 23:
		Props.cyl(tr,Vector3(-1.05+j*0.096,2.25,0),0.97,0.082,"rope",CROSS)
	for s: float in [-1,1]:
		Props.obox(tr,Vector3(s*1.86,1.51,0),Vector3(0.35,1.3,2.7),GREEN)
		Props.cyl(tr,Vector3(s*1.45,2.25,0),1.18,0.17,OXIDE,CROSS)
		Props.cyl(tr,Vector3(s*1.56,2.25,0),0.96,0.06,"iron",CROSS)
		Props.cyl(tr,Vector3(s*1.8,2.25,0),0.36,0.95,"brass",CROSS)
		for i in 8:
			Props.obox(tr,Vector3(s*1.6,2.25,0),Vector3(0.14,2,0.105),OXIDE,Vector3(i*22.5,0,0))
		Props.pipe(tr,Vector3(s*0.76,2.22,0.98),Vector3(s*0.76,10,0.98),0.06,"rope")
		Props.cyl(tr,Vector3(s*0.76,10,0.52),0.51,0.32,"iron",CROSS)
		Props.cable(tr,Vector3(s*0.76,10.52,0.52),Vector3(-12+s*0.76,10.4,0.52),0.25,0.048)
		Props.obox(tr,Vector3(s*1.12,1.25,1.74),Vector3(1.73,0.55,0.48),OXIDE)
		Props.valve_wheel(tr,Vector3(s*1.12,1.26,2.12),180,0.21,"brass")
	Props.stencil(tr,Vector3(0,0.38,2.27),180,"FOERDERMASCHINE     03",48,WHITE,0.004)
	lamp(line,Vector3(16.5,-10.5,60.3),3.8,9.2,true)
	lamp(line,Vector3(4,-10.3,62),2.6,9.2,true)

static func _roof(line: Node3D,g: Node3D) -> void:
	for x: float in [-3.5,1.2,5.6,10.0,14.4,18.8,23.5]:
		Props.obox(g,Vector3(x,-2.25,61),Vector3(0.48,0.48,28),"beam")
	for x: float in [-2.8,22.8]:
		var sign := -1 if x>10 else 1
		for z: float in [49.6,62.7,71.5]:
			Props.lantern(g,Vector3(x,-6.0,z),-2.55)
			lamp(line,Vector3(x+sign*0.6,-6.6,z),4.4,12.2,z != 62.7)
		for z: float in [55,60,65]:
			Props.obox(g,Vector3(x,-1.78,z),Vector3(2.8,0.19,3.6),"iron")
			for i in 5:
				Props.obox(g,Vector3(x,-1.92,z-1.2+i*0.6),Vector3(2.6,0.1,0.28),"bulb_warm")
	# Sawtooth tread faces on one incline. Physics keeps the smooth incline.
	for j in 22:
		var z := 54.2045+j*(9.0/22)
		var y := -10.0-(z-54)*3.85/9.0
		Props.obox(g,Vector3(23,y-0.019,z),Vector3(5.68,0.204,0.406),"beam")
		Props.obox(g,Vector3(23,y+0.084,z+0.156),Vector3(5.67,0.012,0.082),"iron")
		Props.obox(g,Vector3(-3,y+0.008,z),Vector3(5.62,0.032,0.055),"beam",Vector3(23.16,0,0))
	for z: float in [47.19,74.81]:
		for x: float in [-3,0.1,4,16,20,23.4]:
			line._box(Vector3(x,-6,z),Vector3(0.34,8,0.34),"")
			Props.obox(g,Vector3(x,-6,z),Vector3(0.34,8,0.34),"beam")
			for y: float in [-3.8,-7.2,-9.6]:
				Props.obox(g,Vector3(x,y,z),Vector3(0.37,0.32,0.37),"iron")
		for y: float in [-5.5,-5.1]:
			Props.pipe(g,Vector3(-6,y,z),Vector3(26,y,z),0.14)

static func _aisle(line: Node3D,z: float,west: bool) -> void:
	var g := Props.group(line.shell,"Haulage",Vector3.ZERO)
	var low := -61 if west else 26
	var high := -6 if west else 92
	var north := z<60
	var prev := Vector3.ZERO
	var i := 0
	for x in range(low+2,high,5):
		var shared := (x >= -39 and x <= -29) or (x >= 62 and x <= 72)
		var reduced := north and (x >= 33 and x <= 50)
		var h := 3.15 if reduced else 3.75
		Props.obox(g,Vector3(x,-10+h-0.16,z),Vector3(0.29,0.32,6),"beam")
		for d: float in [-1,1]:
			if (reduced and d<0 and x<41) or (shared and ((d>0) == north)):
				continue
			var foot := Vector3(x,-10+h/2,z+2.81*d)
			line._box(foot,Vector3(0.28,h,0.31),"")
			Props.obox(g,foot,Vector3(0.28,h,0.31),"beam")
			Props.strut(g,foot+Vector3(0,h/2-1.15,0),foot+Vector3(0,h/2-0.22,-1.1*d),0.18,"beam")
			for y: float in [-9.7,-7.9]:
				Props.obox(g,Vector3(x,y,foot.z),Vector3(0.29,0.26,0.33),"iron")
		var drop := Vector3(x,-10+h-0.72,z+(-1.25 if north else 1.25))
		if not prev.is_zero_approx():
			Props.cable(g,prev,drop+Vector3.UP*0.46,0.32,0.04)
		prev = drop+Vector3.UP*0.46
		if i%2 == 0:
			Props.lantern(g,drop,-10+h)
			lamp(line,drop+Vector3.DOWN*0.19,line.cfg.lane_energy,8.7,west == north)
		i += 1
	for d: float in [0.0,0.29]:
		Props.pipe(g,Vector3(low,-7.2,z+2.1-d), Vector3(high,-7.2,z+2.1-d),0.097 if d>0 else 0.13,"iron" if west else OXIDE)
	Props.bake(g)

static func _station(line: Node3D,x: float) -> void:
	var g := Props.group(line.shell,"Exchange",Vector3.ZERO)
	for z: float in [49,55,60,65,71]:
		var h := 3.15 if z<53 else (3.75 if z>69 else 4.5)
		Props.obox(g,Vector3(x,-10+h-0.17,z),Vector3(8,0.31,0.34),"beam")
		for d: float in [-1,1]:
			if (z < 53 or z > 69) and (d<0)==(x>0):
				continue
			var foot := Vector3(x+3.75*d,-10+h/2,z)
			line._box(foot,Vector3(0.42,h,0.41),"")
			Props.obox(g,foot,Vector3(0.42,h,0.41),"beam")
			Props.strut(g,foot+Vector3(-1.25*d,h/2-0.22,0),foot+Vector3(0,h/2-1.49,0),0.26,"beam")
		if z == 49 or z == 60 or z == 71:
			var drop := Vector3(x+(-0.76 if x<0 else 0.76),-10+h-0.98,70.04) if z == 71 else Vector3(x+2,-10+h-0.59,z)
			Props.lantern(g,drop,-10+h)
			lamp(line,drop+Vector3.DOWN*0.3,5.35 if z == 71 else 3.35,9.5,x<0 and z!=71)
	Props.bake(g)
