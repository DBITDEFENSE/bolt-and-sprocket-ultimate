extends RefCounted
const Water := preload("res://gravelight/world/cistern.gd")
## Detail is merged with each bay. Nothing here crosses a doorway's walking lane.
static func drift(a: Node3D, centre: Vector3, width: float, salt: bool, rng: RandomNumberGenerator) -> void:
	var edge := width-0.28
	# Repeating ribs follow the entire run. Eroded strata wrap the ceiling.
	for side: float in [-1,1]:
		# Keep the chalks against the actual wall collider. Both are opposite a
		# lantern, midway between the timber sets. Still consume the random
		# rotations here so dressing in every subsequent bay stays identical.
		var board := (centre == Vector3(18, -10, -22) and side < 0) or (centre == Vector3(10, -10, 34) and side > 0)
		Props.obox(a,Vector3(side*(edge-0.05),2.84,0),Vector3(0.73,0.49,8),"rock_dark",Vector3(0,0,side*38))
		for i in 8:
			if side>0 and width==4 and i in [2,3,4,5]:
				continue # East opening into the Ossuary.
			var p := Vector3(side*edge,1.46,-3.5+i)
			var angle := Vector3(rng.randf_range(-4,4),(i%3-1)*8,side*rng.randf_range(-1.2,1.2))
			if board and i in [3,4]:
				continue
			# Sink each tilted rib into the floor without moving its salt or planks.
			# Keep the relief and timber within the lining. Leave 0.4 m of
			# shoulder clearance outside the four-metre navigation strip.
			Props.hexcol(a,p-Vector3.UP*0.1,0.38,2.95,"rock_dark" if i%3 else "rock",angle).scale.x *= 0.5
			if salt and (i+int(centre.z))%4==0:
				Props.crystal_cluster(a,p+Vector3(0,0.24,0),112+i,0.18,"salt_crystal",Vector3.LEFT*side)
			if not salt and i%2==0:
				Props.obox(a,p+Vector3(-side*0.16,0,0),Vector3(0.12,1.76,0.94),"planks",Vector3(0,side*7,0))
		for z: float in [-2.1,1.9]:
			var foot := Vector3(side*(edge-0.16),0,z)
			Props.obox(a,foot+Vector3.UP*1.31,Vector3(0.16,2.62,0.22),"beam")
			for y: float in [0.24,2.29]:
				Props.obox(a,foot+Vector3.UP*y,Vector3(0.19,0.12,0.245),"rust")
			Props.strut(a,foot+Vector3.UP*1.89,foot+Vector3(-0.65*side,2.73,0),0.13,"beam")
		Props.pipe(a,Vector3(side*2.14,2.55,-4),Vector3(side*2.14,2.55,4),0.048,"rust")
	for z: float in [-2.1,1.9]:
		Props.obox(a,Vector3(0,2.7,z),Vector3(edge*2,0.19,0.24),"beam")
		Props.obox(a,Vector3(0,2.68,z),Vector3(0.28,0.26,0.26),"iron")
	Props.cable(a,Vector3(0.73,2.83,-4),Vector3(0.73,2.83,4),0.44,0.029,12,"rope")
	# A continuous narrow drain and loose duckboards across the muddy centre.
	Water.channel(a,.92,-4,4)
	for i in 16:
		var z := -3.75+i*0.50
		if i%7 != 4:
			Props.obox(a,Vector3(-0.17,0.019,z),Vector3(1.36,0.038,0.464),"fl_planks" if i%4 else "planks",Vector3(0,rng.randf_range(-1.3,1.3),0))
			for x: float in [-0.70,0.37]:
				Props.obox(a,Vector3(x,0.04,z),Vector3(0.033,0.01,0.032),"iron")
		else:
			Water.grate(a,Vector3(.04,0,z),1.46,.42)
	if salt and int(centre.z+46)%16==0:
		Props.stencil(a,Vector3(0,2.66,-1.96),180,"+   %02d   /   OSSUARY" % int(centre.z+46),21)


static func candles(a: Node3D, base: Vector3, n: int) -> void:
	for i in n:
		var h := 0.11+0.043*(i*3%5)
		var p := base+Vector3((i-(n-1)*0.5)*0.121,0,0.042*cos(i*3))
		Props.cyl(a,p+Vector3.UP*0.014,0.058,0.023,"brass")
		Props.cyl(a,p+Vector3.UP*h*0.5,0.038,h,"paper")
		Props.ball(a,p+Vector3.UP*(h+0.043),Vector3(0.047,0.10,0.044),"candle")


static func niches(a: Node3D, pos: Vector3, yaw: float, n: int) -> void:
	var g := Props.group(a,"Reliquary",pos,yaw)
	for i in n:
		var x := (i-0.5*(n-1))*1.08
		var p := Vector3(x,0,0)
		Props.obox(g,p+Vector3(0,1.04,0.044),Vector3(0.96,1.55,0.09),"char")
		Props.obox(g,p+Vector3(0,0.31,0.14),Vector3(1.05,0.62,0.28),"cellar_stone")
		for side: float in [-0.47,0.47]:
			Props.cyl(g,p+Vector3(side,1.13,0.135),0.071,1.45,"stone")
			Props.cyl(g,p+Vector3(side,1.78,0.135),0.098,0.12,"brass")
		for seg in 9:
			var t := (seg+0.5)*PI/9
			Props.obox(g,p+Vector3(0.47*cos(t),1.82+0.47*sin(t),0.12),Vector3(0.18,0.15,0.22),"stone" if seg!=4 else "brass",Vector3(0,0,rad_to_deg(t)-90))
		Props.obox(g,p+Vector3(0,1.43,0.102),Vector3(0.055,0.66,0.038),"brass")
		Props.obox(g,p+Vector3(0,1.54,0.103),Vector3(0.37,0.054,0.038),"brass")
		Props.obox(g,p+Vector3(0,0.75,0.16),Vector3(0.89,0.1,0.38),"stone")
		if i%2==0:
			candles(g,p+Vector3(0,0.80,0.21),4)
		else:
			for dx: float in [-0.21,0.13]:
				var q := p+Vector3(dx,0.93,0.20)
				Props.ball(g,q,Vector3(0.245,0.25,0.24),"paper_old")
				Props.obox(g,q+Vector3(0,-0.088,0.038),Vector3(0.151,0.09,0.145),"paper_old")
				for eye: float in [-0.052,0.052]:
					Props.ball(g,q+Vector3(eye,-0.018,0.101),Vector3(0.061,0.068,0.05),"char")
				Props.ball(g,q+Vector3(0,-0.062,0.108),Vector3(0.032,0.051,0.022),"char")
		Props.obox(g,p+Vector3(0,0.42,0.29),Vector3(0.61,0.195,0.034),"brass")
		Props.stencil(g,p+Vector3(0,0.42,0.314),180,"XII    /   %04d" % (1824+i*19),22,Color("30271e"),0.003)


static func crypt(root: Node3D) -> void:
	var g := Props.group(root,"Memorial",Vector3(0,-3.2,0))
	# The saved church batches the old opaque-looking ellipses with the gutter.
	# Match the water footprint so a future rebake cannot hide another surface.
	var church := root.get_parent().get_node_or_null("Dressing/ChurchSite")
	if church:
		for child in church.get_children():
			if child is MeshInstance3D and child.mesh != null:
				var box: AABB = child.global_transform * child.get_aabb()
				if absf(box.position.y+3.2)<.02 and box.size.y<.02 and box.size.z>42 and box.position.x>20.8 and box.end.x<22.81:
					child.visible = false
	# Three active drips overhead. Each has a matching floor intake.
	for p: Vector3 in [Vector3(21.9,0,-33),Vector3(21.4,0,-6.4),Vector3(22.3,0,-43.4)]:
		Water.grate(g,p,.65,.44)
		if p.z > -42:
			var span := 22.42-p.x
			Props.obox(g,p+Vector3.RIGHT*span*.5+Vector3.UP*.009,Vector3(span,.016,.13),"iron")
	niches(g,Vector3(27.43,0,-51.59),0,4)
	niches(g,Vector3(19.02,0,-45.55),90,1)
	for x: float in [23.4,26.6]:
		for z: float in [-49,-44.6]:
			for h: float in [0.25,0.37,1.21,1.43]:
				Props.obox(g,Vector3(x,h,z),Vector3(0.735,0.052,0.735),"brass" if h==0.37 or h==1.21 else "cellar_stone")
			for j in 4:
				var pane := Props.group(g,"Trefoil",Vector3(x,0,z),j*90)
				Props.obox(pane,Vector3(0,0.785,0.306),Vector3(0.41,0.7,0.045),"brick_cellar")
				Props.obox(pane,Vector3(0,0.78,0.34),Vector3(0.225,0.225,0.036),"brass",Vector3(0,0,45))
				Props.ball(pane,Vector3(0,0.78,0.376),Vector3(0.128,0.128,0.055),"verdigris")
	var wall := Props.group(g,"Tomb",Vector3(30.37,0,-46.8),-90)
	for i in 24:
		var theta := TAU*i/24
		var mid := Vector3(cos(theta),sin(theta),0)
		Props.obox(wall,Vector3.UP*1.71+mid*0.72,Vector3(0.144,0.18,0.127),"brass" if i%3==0 else "stone",Vector3(0,0,rad_to_deg(theta)))
		if i%2:
			Props.strut(wall,Vector3.UP*1.71+mid*0.21,Vector3.UP*1.71+mid*0.66,0.033,"brass")
	Props.cyl(wall,Vector3(0,1.71,0.04),0.236,0.11,"brass",Vector3(90,0,0))
	Props.cyl(wall,Vector3(0,1.71,0.11),0.155,0.08,"salt_crystal_lit",Vector3(90,0,0))
	candles(wall,Vector3(-0.68,1.02,0.7),4)
	candles(wall,Vector3(0.67,1.03,0.7),3)
	for x: float in [22.72,24.1]:
		Props.obox(g,Vector3(x,0.008,-46.8),Vector3(0.077,0.016,3.76),"brass")
	for z: float in [-48.64,-44.96]:
		Props.obox(g,Vector3(23.41,0.008,z),Vector3(1.3,0.016,0.077),"brass")
	# Follow the continuous pipe from the vault mouth to the store chamber.
	for span: Vector2 in [Vector2(-41.69,-20.0),Vector2(-14.0,-0.23)]:
		Water.channel(g,22.53,span.x,span.y)
		for y: float in [0.26,0.45]:
			Props.pipe(g,Vector3(22.58,y,span.x),Vector3(22.58,y,span.y),0.051,"rust")
		for i in int(span.y-span.x):
			var z := span.x+i+0.55
			Props.obox(g,Vector3(22.57,0.36,z),Vector3(0.2,0.42,0.062),"iron")
			Props.obox(g,Vector3(20.84,0.028,z),Vector3(0.22,0.05,0.947),"cellar_stone")
			if i%4 == 1:
				Props.obox(g,Vector3(20.765,1.28,z),Vector3(0.13,0.57,0.22),"beam")
				Props.obox(g,Vector3(20.852,1.28,z),Vector3(0.08,0.19,0.11),"bulb_warm")
			if i%5 == 0:
				Props.cobweb(g,Vector3(20.76,2.06,z),0,0.47)
	for p: Vector3 in [Vector3(29.22,1.64,-46.8),Vector3(27.7,1.24,-50.81),Vector3(21.36,1.56,-29.4),Vector3(21.45,1.6,-7)]:
		var lamp := OmniLight3D.new()
		g.add_child(lamp)
		lamp.position = p
		lamp.light_color = Color("ffab5c") if p.z < -40 else Color("90aebe")
		lamp.light_energy = 2.48
		lamp.omni_range = 4.62
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 10
		lamp.distance_fade_length = 6
	Props.bake(g)
