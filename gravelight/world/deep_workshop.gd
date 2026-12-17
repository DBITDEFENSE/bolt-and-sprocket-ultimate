extends RefCounted
## Room-local fittings. The generator harvests solid shapes and navigation
## footprints before merging the artwork into the existing material batches.
const TEAL := "enamel:#173d3b"
const OXIDE := "enamel:#762e1e"
const CREAM := Color("ffe1a0")
const AXLE := Vector3(90,0,0)
const CROSS := Vector3(0,0,90)


static func dress(g: Node3D, title: String) -> void:
	match title:
		"Winze":
			winding_house(g)
		"Switch House","Pump Hall":
			pipework(g, title == "Pump Hall")
		"Smugglers' Chapel":
			reredos(g)
		"Tally Room","Survey Office":
			diagram(g, title == "Tally Room")
		"The Bottom":
			shrine(g)
		"Rope Well","Ossuary","The Crawl","Lift Shaft":
			var plaques := {
				"Rope Well": [Vector3(3.7,2.28,0),90,"I    /    ROPE WELL"],
				"Ossuary": [Vector3(3.7,2.26,1.14),90,"I    /    OSSUARY"],
				"The Crawl": [Vector3(-3.7,2.3,0),-90,"I    /    WEST ARCH"],
				"Lift Shaft": [Vector3(-3.7,2.3,0),-90,"II    /    LIFT CAGE"],
			}
			var row: Array = plaques[title]
			plate(g,row[0],row[1],row[2],TEAL if title == "Lift Shaft" else OXIDE)


static func plate(g: Node3D, pos: Vector3, yaw: float, words: String, paint: String) -> void:
	var sign := Props.group(g,"Enamel",pos,yaw)
	Props.obox(sign, Vector3.ZERO,Vector3(2.04,0.375,0.066),"brass")
	Props.obox(sign, Vector3(0,0,-0.035),Vector3(2,0.334,0.022),paint)
	for side: float in [-1,1]:
		Props.cyl(sign, Vector3(0.941*side,0,-0.051),0.028,0.024,"brass",AXLE)
	Props.stencil(sign, Vector3(0,0,-0.049),0,words,37,CREAM,0.00385).visibility_range_end = 16.0


static func hatch_detail(lid: Node3D) -> void:
	for side: float in [-1,1]:
		Props.obox(lid,Vector3(side*0.733,0.018,0),Vector3(0.123,0.032,1.575),"iron")
		for i in 8:
			Props.obox(lid,Vector3(side*0.734,0.036,-0.684+0.19*i),Vector3(0.121,0.006,0.071),"yellow_paint",Vector3(0,side*27,0))
		Props.cyl(lid,Vector3(side*0.47,0.043,0.727),0.043,0.293,"brass",CROSS)
		Props.obox(lid,Vector3(side*0.47,0.037,0.614),Vector3(0.132,0.029,0.26),"iron")
		for i in 6:
			Props.cyl(lid,Vector3(-0.585+i*0.231,0.031,side*0.57),0.017,0.015,"brass")
		Props.cyl(lid,Vector3(0.148*side,0.045,-0.41),0.037,0.09,"iron")
	Props.cyl(lid,Vector3(0,0.089,-0.41),0.022,0.335,"brass",CROSS)


static func spoked_wheel(g: Node3D, p: Vector3, r: float) -> void:
	for i in 16:
		var a := TAU*i/16
		var b := TAU*(i+1)/16
		var pin := p + Vector3(cos(a),sin(a),0)*r
		Props.strut(g,pin,p + Vector3(cos(b),sin(b),0)*r,r*0.122,"rust")
		if i%2 == 0:
			Props.strut(g,p,pin,r*0.094,"iron")
	Props.cyl(g,p,r*0.23,0.128,"brass",AXLE)


static func winding_house(g: Node3D) -> void:
	# Hoist beam spans the hatch. Keep both approaches and the ladder path open.
	for s: float in [-1,1]:
		Props.obox(g,Vector3(0.77,1.49,s*3.44),Vector3(0.27,2.98,0.27),"beam")
		Props.strut(g,Vector3(0.77,1.94,s*3.45),Vector3(0.77,3.02,s*2.35),0.17,"beam")
		for y: float in [0.17,1.95,2.7]:
			Props.obox(g,Vector3(0.77,y,s*3.44),Vector3(0.305,0.144,0.3),"iron")
		Props.cyl(g,Vector3(0.77,2.62,s*0.72),0.255,0.105,"iron",AXLE)
		Props.cyl(g,Vector3(0.77,2.62,s*0.72),0.173,0.131,"rust",AXLE)
		Props.cyl(g,Vector3(0.77,2.62,s*0.72),0.069,0.155,"brass",AXLE)
		Props.strut(g,Vector3(0.53,0.04,s*0.72),Vector3(0.53,2.64,s*0.72),0.035,"rope",true)
		Props.strut(g,Vector3(0.79,2.87,s*0.72),Vector3(2.64,1.11,s*0.72),0.039,"rope",true)
		# Anchor the drum on two cast-iron trestles.
		Props.obox(g,Vector3(3,0.16,s*1.11),Vector3(1.33,0.32,0.28),"iron")
		for x: float in [2.52,3.48]:
			Props.strut(g,Vector3(x,0.26,s*1.11),Vector3(3,1.01,s*1.11),0.159,"rust")
			Props.cyl(g,Vector3(x,0.33,s*1.11),0.063,0.057,"brass")
		spoked_wheel(g,Vector3(3,1,s*0.89),0.689)
	Props.obox(g,Vector3(0.77,2.982,0),Vector3(0.275,0.314,7.38),"beam")
	for s: float in [-1,1]:
		Props.strut(g,Vector3(0.511,2.774,s*0.918),Vector3(0.77,3.024,s*0.918),0.061,"iron")
	plate(g,Vector3(0.49,2.685,0),90,"III    /    THE BOTTOM",OXIDE)
	Props.cyl(g,Vector3(3,1,0),0.116,2.57,"iron",AXLE)
	Props.cyl(g,Vector3(3,1,0),0.455,1.65,"char",AXLE)
	for j in 23:
		Props.cyl(g,Vector3(3,1,-0.77+j*0.07),0.478,0.058,"rope",AXLE)
	Props.obox(g,Vector3(3.48,1.28,-2.47),Vector3(0.53,1.22,0.884),TEAL)
	Props.gauge(g,Vector3(3.21,1.626,-2.47),90,0.164)
	Props.valve_wheel(g,Vector3(3.086,1.11,-2.47),90,0.229)
	for z: float in [-2.76,-2.25]:
		Props.pipe(g,Vector3(3.46,0,z),Vector3(3.46,3.13,z),0.064,"rust")
	Props.cable(g,Vector3(3.42,1.88,-2.41),Vector3(0.77,2.985,-3.38),0.43)
	Props.obox(g,Vector3(3.574,2.23,-2.47),Vector3(0.21,0.36,0.65),"iron")
	Props.obox(g,Vector3(3.45,2.23,-2.47),Vector3(0.08,0.184,0.53),"bulb_warm")
	for i in 6:
		Props.obox(g,Vector3(3.39,2.23,-2.72+i*0.1),Vector3(0.036,0.269,0.022),"iron")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(3.04,2.21,-2.24)
	lamp.light_color = Color("ff8739")
	lamp.light_energy = 1.71
	lamp.light_specular = 0.16
	lamp.omni_range = 4.15
	g.add_child(lamp)


static func pipework(g: Node3D, pump: bool) -> void:
	# Intake pipe, flanges and banding. Keep the centre of the wall free for
	# the working switch. The south wall is a portal in both of these rooms.
	for x: float in [-3,-2]:
		Props.cyl(g,Vector3(x,2.58,-2.83),0.161,0.21,"rust")
		Props.cyl(g,Vector3(x,1.262,-2.83),0.478,0.08,"yellow_paint")
		Props.cyl(g,Vector3(x,0.96,-2.34),0.061,0.238,"rust",AXLE)
		for j in 8:
			var angle := j*PI/7.0
			Props.cyl(g,Vector3(x+0.491*cos(angle),1.903,-2.83+0.491*sin(angle)),0.022,0.043,"brass")
	for x: float in [1.12,1.58,2.96]:
		Props.pipe(g,Vector3(x,0,-3.48),Vector3(x,3.11,-3.48),0.143,"rust")
		for y: float in [0.22,0.6,1.84,2.43,2.71]:
			Props.cyl(g,Vector3(x,y,-3.48),0.168,0.088,"yellow_paint" if y == 1.84 else "iron")
	for y: float in [2.54,2.747]:
		Props.pipe(g,Vector3(-3.59,y,-3.46),Vector3(3.7,y,-3.46),0.077,"iron")
	if pump:
		for y: float in [0.71,1.38]:
			Props.pipe(g,Vector3(1.12,y,-3.3),Vector3(2.96,y,-3.3),0.069,"iron")
			Props.valve_wheel(g,Vector3(2.28,y,-3.166),180,0.216)
		Props.stencil(g,Vector3(2.28,1.95,-3.738),180,"INTAKE",37,CREAM)
	else:
		for i in 3:
			var p := Vector3(-0.89+i*0.63,1.405,-3.56)
			Props.obox(g,p,Vector3(0.601,1.92,0.351),TEAL)
			Props.gauge(g,p+Vector3(0,0.606,0.176),180,0.173)
			Props.obox(g,p+Vector3(0,0,0.184),Vector3(0.519,0.533,0.036),"char")
			for j in 4:
				Props.cyl(g,p+Vector3(0.112*(j-1.5),0,0.222),0.038,0.32,"gauge_face")
				Props.obox(g,p+Vector3(0,-0.743+j*0.06,0.185),Vector3(0.42,0.029,0.024),"char")
			Props.stencil(g,p+Vector3(0,-0.414,0.182),180,"FEED   0%d" % (i+1),28,CREAM,0.0025)


static func reredos(g: Node3D) -> void:
	# Gilt pointed arch and fluted oxblood cloth behind the altar.
	for i in 17:
		var z := 0.9 + (i-8)*0.133
		var h := 2.79 - 0.075*absf(i-8)
		Props.obox(g,Vector3(3.725,h*0.5,z),Vector3(0.04,h,0.159),OXIDE,Vector3(0,24 if i%2 else -24,0))
	for s: float in [-1,1]:
		var z := 0.9+s*1.205
		Props.obox(g,Vector3(3.482,1.02,z),Vector3(0.215,2.04,0.211),"beam")
		for y: float in [0.2,1.74,1.98]:
			Props.obox(g,Vector3(3.482,y,z),Vector3(0.248,0.086,0.247),"brass")
		var last := Vector3(3.48,2,z)
		for i in range(1,7):
			var a := PI*i/12
			var end := Vector3(3.48,2+0.713*sin(a)+i*0.043,0.9+s*1.205*cos(a))
			Props.strut(g,last,end,0.128,"beam")
			Props.strut(g,last+Vector3.LEFT*0.074,end+Vector3.LEFT*0.074,0.024,"brass")
			last = end
		Props.cyl(g,Vector3(3.217,0.78,z),0.042,1.54,"brass")
		for y: float in [0.07,0.15,1.44]:
			Props.cyl(g,Vector3(3.217,y,z),0.147,0.083,"brass")
		preload("res://gravelight/world/deep_detail.gd").candles(g,Vector3(3.22,1.49,z),1)
	Props.obox(g,Vector3(3.121,0.494,0.9),Vector3(0.078,0.586,1.33),OXIDE)
	for y: float in [0.237,0.289,0.76]:
		Props.obox(g,Vector3(3.075,y,0.9),Vector3(0.02,0.02,1.31),"brass")


static func shrine(g: Node3D) -> void:
	for s: float in [-1,1]:
		for j in 6:
			var p := Vector3(s*(1.29+0.14*j),0,-2.53+0.15*j)
			var h := 1.06 + sin(j*1.23)*0.67
			Props.hexcol(g,p+Vector3.UP*h*0.41,0.141,h,"deep_halite" if j%2 else "machine_grey",Vector3(-15+4*j,0,-s*(8+j*4)))
		for j in 4:
			var foot := Vector3(s*(0.84+j*0.312),0.01,-2.81)
			var knee := foot + Vector3(0.13*sin(j),1.53,-0.08)
			Props.strut(g,foot,knee,0.126,"bark",true)
			Props.strut(g,knee,Vector3(0.731*s,2.9,-2.07),0.081,"bark",true)


static func diagram(g: Node3D, upper: bool) -> void:
	# Looking north, east is right. Index the two junctions on the bell trail.
	var board := Props.group(g,"Survey",Vector3(-2.4,1.98,-3.65),180)
	Props.obox(board,Vector3.ZERO,Vector3(1.79,1.19,0.064),"beam")
	Props.obox(board,Vector3(0,0,-0.04),Vector3(1.732,1.125,0.034),"black_paint")
	Props.stencil(board,Vector3(0,0.417,-0.06),0,"I   /   GALLERIES" if upper else "II   /   WORKINGS",33,CREAM,0.0034)
	var names := ["ARCH","ROOT","CHAPEL","LIFT","BRINE","RUBBLE"] if upper else ["PUMP","SWITCH","SURVEY","LIFT","RAILS","SIDINGS"]
	for j in 6:
		var x := 0.541*(1-j%3)
		var y := 0.189 if j<3 else -0.154
		var p := Vector3(x,y,-0.071)
		if j%3 < 2:
			Props.obox(board,p+Vector3.LEFT*0.27,Vector3(0.541,0.012,0.012),"paper")
		if j<3:
			Props.obox(board,p+Vector3.DOWN*0.171,Vector3(0.012,0.343,0.012),"paper")
		var here := j == (3 if upper else 2)
		Props.cyl(board,p,0.043,0.024,"red_paint" if here else "brass",AXLE)
		Props.stencil(board,p+Vector3(0,-0.089,-0.023),0,names[j],25,CREAM,0.00286)
	Props.stencil(board,Vector3(0,-0.447,-0.069),0,"WELL   /   SOUTH" if upper else "WINZE   /   EAST",28,CREAM,0.00293)
