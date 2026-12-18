extends RefCounted
## Dress the installed passage endpoints, including on classic maps. The lift,
## ladders and lids still own their movement, unlock state and interaction rays.
const Site := preload("res://gravelight/world/transit_site.gd")
const Batch := preload("res://gravelight/world/detail_batch.gd")
const Signs := preload("res://gravelight/world/gallery_signs.gd")
const DATA := "res://data/gravelight/underground_access.json"


static func build(root: MapRoot) -> void:
	var deep := root.get_node_or_null("TheDeep") as Node3D
	var valley := root.valley if root.one_front else root as Node3D
	var has_valley := root.one_front or root.map_id == &"map01_kaltenbrunn"
	if not deep and not has_valley:
		return
	var cfg := GLData.load_json(DATA)
	if deep and not deep.has_node("UndergroundAccess"):
		var inn := _group(deep,"UndergroundAccess",Vector3.ZERO)
		var cellar := root.get_node_or_null("Gameplay/CellarTrapdoor") as Trapdoor
		if cellar != null:
			_hatch(cellar,cfg)
		for key: String in cfg.returns:
			var up := deep.get_node_or_null(key + "_up") as Node3D
			var down := deep.get_node_or_null(key + "_down") as Node3D
			if not up or not down:
				continue
			var at := Vector3(up.position.x,down.position.y,up.position.z)
			if cfg.heads.has(key):
				_head(_group(inn,"Head_" + key,at),key,cfg)
			elif key == "well":
				_well(_group(inn,"Windlass",at),cfg)
			elif key == "ossuary":
				_crypt(_group(inn,"VotiveArch",at),cfg)
			_landing(_group(inn,"Return_" + key,up.position),key,cfg)
	if has_valley and valley and not valley.has_node("UndergroundAccess"):
		var mine := _group(valley,"UndergroundAccess",Vector3.ZERO)
		for row: Dictionary in cfg.valley:
			var door := valley.get_node_or_null("Gameplay/" + str(row.door)) as Node3D
			if door:
				_portal(_group(mine,row.door,valley.to_local(door.global_position)),row,cfg)


static func _group(parent: Node3D, title: String, pos: Vector3) -> Node3D:
	var g := Node3D.new()
	g.name = title
	g.position = pos
	parent.add_child(g)
	return g


static func _light(g: Node3D, at: Vector3, cfg: Dictionary, outside := false) -> void:
	var light := OmniLight3D.new()
	light.name = "OilLight"
	light.position = at
	light.light_energy = cfg.outside_energy if outside else cfg.inside_energy
	light.light_color = Color(cfg.colour)
	light.light_cull_mask &= ~WeaponHolder.VM_LAYER
	light.omni_range = cfg.range_m
	light.distance_fade_enabled = true
	light.distance_fade_begin = cfg.fade_m
	light.distance_fade_length = cfg.fade_length_m
	g.add_child(light)


static func _cage(b: Batch, p: Vector3) -> void:
	b.pole(p-Vector3.UP*0.15,p+Vector3.UP*0.15,0.165,"bulb_warm")
	for i in 6:
		var angle := TAU*i/6.0
		var v := p + Vector3(sin(angle),0,cos(angle))*0.108
		b.pole(v-Vector3.UP*0.16,v+Vector3.UP*0.16,0.014,"iron")
	for y: float in [-0.16,0.16]:
		b.pole(p+Vector3.UP*(y-0.023),p+Vector3.UP*(y+0.023),0.27,"copper")
	b.pole(p+Vector3.UP*0.18,p+Vector3.UP*0.235,0.16,"iron")


static func _plaque(b: Batch, g: Node3D, at: Vector3, width: float, title: String, paint: String, cfg: Dictionary) -> void:
	b.box(at,Vector3(width,0.49,0.083),"copper")
	b.box(at+Vector3.FORWARD*0.045,Vector3(width-0.06,0.43,0.028),paint)
	for s: float in [-1,1]:
		for y in [-0.15,0.15]:
			b.box(at+Vector3(s*(width*0.5-0.087),y,-0.065),Vector3(0.034,0.034,0.028),"copper")
	var pixel := minf(0.0052,(width-0.27)/(maxi(title.length(),1)*36.0))
	var sign := SurfaceText.make(g,title,at+Vector3.FORWARD*0.071,48,Color(cfg.ink),pixel)
	sign.visibility_range_end = cfg.inside_m
	# Enamel return lettering should remain readable before mine power.
	if title.begins_with("UP  /"):
		sign.shaded = false
		sign.modulate = Color(cfg.return_ink)


## Cantilevered shelters leave the approach, the square lid and the northern
## dismount entirely open. Only the two back feet cut the surface navigation.
static func _head(g: Node3D, key: String, cfg: Dictionary) -> void:
	var h: float = cfg.shelter.eave_m
	var x: float = cfg.shelter.half_span_m
	var z: float = cfg.shelter.rear_m
	var foot: float = cfg.shelter.foot_m
	var b := Batch.new()
	var timber := key == "grounds"
	var frame := "beam" if timber else "iron"
	var paint: String = Signs.SITE[key][1]
	for side: float in [-1,1]:
		var post := Vector3(x*side,0,z)
		b.box(post+Vector3.UP*0.15,Vector3(foot,0.34,foot),"cellar_stone")
		b.box(post+Vector3.UP*h*0.5,Vector3(0.23,h,0.24),frame)
		for y in [0.37,0.64,1.91,2.46,2.93]:
			b.box(post+Vector3.UP*y,Vector3(0.28,0.088,0.28),paint)
			b.box(post+Vector3(0,y,-0.155),Vector3(0.045,0.045,0.04),"copper")
		b.box(Vector3(post.x,h-0.12,0),Vector3(0.21,0.23,2.7),frame)
		b.span(post+Vector3.UP*1.96,Vector3(post.x,h-0.18,-0.66),0.115,0.145,frame)
		b.span(post+Vector3.UP*2.12,Vector3(side*0.44,h-0.12,z),0.115,0.12,frame)
		Site.solid(g,post+Vector3.UP*h*0.5,Vector3(foot,h,foot))
		# The apron is flush with the snow. Neither it nor the warm guide
		# strips are an extra step for feet, hooves or motorcycle tyres.
		for i in 11:
			b.box(Vector3(side*1.16,0.008,-1.66+0.26*i),Vector3(0.55,0.026,0.244),"planks")
		for i in 4:
			b.box(Vector3(side*0.955,0.025,-1.61+0.47*i),Vector3(0.055,0.009,0.26),"yellow_paint")
	for end in [-1.05,z]:
		b.box(Vector3(0,h-0.1,end),Vector3(3.21,0.19,0.22),frame)
	var words := "MINE  " + str(Signs.SITE[key][0]).left(2) + "   /   " + str(cfg.heads[key])
	_plaque(b,g,Vector3(0,h-0.34,-1.176),3.15,words,paint,cfg)
	Site.solid(g,Vector3(0,h-0.34,-1.176),Vector3(3.15,0.49,0.09),false)
	for side: float in [-1,1]:
		var lamp := Vector3(side*1.34,h-0.66,-0.80)
		b.pole(lamp+Vector3.UP*0.19,lamp+Vector3.UP*0.5,0.044,"iron")
		_cage(b,lamp)
	_light(g,Vector3(0,2.53,-1.79),cfg.light,true)
	if timber:
		_headframe(g,b,h)
	else:
		_steel_canopy(g,b,h,key == "rocket")
	b.emit(g,cfg.outside_m)


## Winding gear, with the countershaft above the headroom of the ladder.
static func _wheel(b: Batch, p: Vector3, radius: float) -> void:
	for i in 24:
		var a := TAU*i/24
		var c := TAU*(i+1)/24
		var u := p + Vector3(cos(a),sin(a),0)*radius
		var v := p + Vector3(cos(c),sin(c),0)*radius
		b.span(u,v,0.043,0.093,"copper")
		if i%3 == 0:
			b.span(u,p,0.035,0.06,"iron")
	b.pole(p-Vector3.BACK*0.12,p+Vector3.BACK*0.13,0.14,"copper")


static func _headframe(g: Node3D, b: Batch, h: float) -> void:
	var peak := Vector3(0,h+1.22,0)
	for side: float in [-1,1]:
		var edge := Vector3(1.97*side,h-0.12,0)
		b.span(edge,peak,0.145,3.06,"planks")
		b.span(edge+Vector3.UP*0.13,peak+Vector3.UP*0.13,0.10,3.12,"snow")
		var panel := _group(g,"Roof" + ("West" if side<0 else "East"),(peak+edge)*0.5)
		panel.rotation.z = -side*atan2(peak.y-edge.y,absf(edge.x))
		Site.solid(panel,Vector3.ZERO,Vector3(peak.distance_to(edge),0.19,3.06),false)
		for at in [-1.49,0.0,1.49]:
			var offset := Vector3(0,-0.085,at)
			b.span(edge+offset,peak+offset,0.19,0.17,"beam")
			b.span(Vector3(1.21*side,h-0.05,at),peak+offset+Vector3.DOWN*0.34,0.081,0.102,"beam")
			b.box(Vector3(0,h,at),Vector3(3.58,0.139,0.15),"beam")
		b.pole(Vector3(side*0.21,h,0),Vector3(side*0.21,h+0.44,0),0.046,"rope")
	b.box(Vector3(0,h+0.46,-0.61),Vector3(0.13,0.96,0.16),"beam")
	b.pole(Vector3(0,h+0.415,-1.57),Vector3(0,h+0.415,0.88),0.104,"iron")
	_wheel(b,Vector3(0,h+0.415,-1.36),0.385)


static func _steel_canopy(g: Node3D, b: Batch, h: float, launch: bool) -> void:
	# Folded steel on the airstrip. Staggered extractor stacks at the
	# launch bunker carry the industrial silhouette beyond the trees.
	var skin := "rust" if launch else "machine_green"
	b.box(Vector3(0,h+0.055,0),Vector3(3.69,0.134,2.86),skin)
	b.box(Vector3(0,h+0.151,0),Vector3(3.72,0.063,2.88),"snow")
	Site.solid(g,Vector3(0,h+0.067,0),Vector3(3.69,0.19,2.86),false)
	for i in 18:
		b.box(Vector3((i-8.5)*0.203,h+0.091,0),Vector3(0.028,0.156,2.94),"iron")
	for side: float in [-1,1]:
		b.box(Vector3(side*1.84,h-0.05,0),Vector3(0.11,0.24,2.91),skin)
		for i in 9:
			b.box(Vector3(side*1.901,h-0.05,-1.2+0.3*i),Vector3(0.023,0.045,0.045),"copper")
		if launch:
			var stack := Vector3(side*1.34,h+0.11,0.97)
			var height := 1.15 if side > 0 else 1.88
			b.pole(stack,stack+Vector3.UP*height,0.36,"rust")
			for y in [0.12, height-0.4,height-0.16,height-0.045]:
				b.pole(stack+Vector3.UP*y,stack+Vector3.UP*(y+0.065),0.442,"iron")
			b.pole(stack+Vector3.UP*height,stack+Vector3.UP*(height+0.19),0.23,"iron")
			b.pole(stack+Vector3.UP*(height+0.19),stack+Vector3.UP*(height+0.25),0.5,"snow")
			Site.solid(g,stack+Vector3.UP*height*0.5,Vector3(0.37,height,0.37),false)
		else:
			for i in 2:
				var end := side*(0.78+i*0.64)
				b.box(Vector3(end,h+0.39,0.65),Vector3(0.046,0.5,0.084),"iron")
			b.span(Vector3(side*1.42,h+0.17,0.65),Vector3(side*0.78,h+0.64,0.65),0.049,0.07,"iron")
	if not launch:
		b.box(Vector3(0,h+0.68,0.65),Vector3(3.05,0.14,0.18),skin)
		for i in 11:
			b.box(Vector3((i-5)*0.273,h+0.69,0.539),Vector3(0.13,0.107,0.04),"lamp_amber" if i%2==0 else "iron")
		Site.solid(g,Vector3(0,h+0.68,0.65),Vector3(3.05,0.14,0.18),false)


static func _well(g: Node3D, cfg: Dictionary) -> void:
	var b := Batch.new()
	for s: float in [-1,1]:
		b.pole(Vector3(0.955*s,1.1,-0.115),Vector3(0.955*s,2.8,-0.115),0.046,"copper")
		b.box(Vector3(0.64*s,2.77,-0.936),Vector3(0.041,0.41,0.038),"iron")
		for i in 4:
			var angle := s*(0.82+0.39*i)
			b.box(Vector3(sin(angle),0.53,-cos(angle))*1.099,Vector3(0.061,0.82,0.041),"copper",Basis(Vector3.UP,-angle))
	_plaque(b,g,Vector3(0,2.543,-0.965),1.67,"GALLERIES","enamel:#513a2c",cfg)
	b.emit(g,cfg.inside_m)


static func _crypt(g: Node3D, cfg: Dictionary) -> void:
	# The existing pair of stone piers, west of the ossuary. Fix the
	# votive lights high on their faces, outside the tomb interaction.
	var b := Batch.new()
	g.rotation.y = PI*0.5
	for side: float in [-1,1]:
		var base := Vector3(2.2*side,0,-1.20)
		for y in [0.41,1.94,2.3]:
			b.box(base+Vector3.UP*y,Vector3(0.52,0.062,0.064),"copper")
		b.box(base+Vector3(0,1.53,0),Vector3(0.235,0.93,0.084),"iron")
		b.box(base+Vector3(0,1.32,-0.135),Vector3(0.32,0.072,0.34),"copper")
		_cage(b,base+Vector3(0,1.535,-0.235))
		b.span(base+Vector3.UP*2.07,Vector3(1.86*side,2.465,-1.2),0.065,0.082,"copper")
	b.box(Vector3(0,2.535,-1.2),Vector3(4.75,0.139,0.153),"iron")
	Site.solid(g,Vector3(0,2.535,-1.2),Vector3(4.75,0.139,0.153),false)
	_light(g,Vector3(-2.15,1.62,-1.69),cfg.light)
	b.emit(g,cfg.inside_m)


static func _landing(g: Node3D, key: String, cfg: Dictionary) -> void:
	var b := Batch.new()
	var paint := str(Signs.SITE[key][1]) if Signs.SITE.has(key) else "enamel:#513a2c"
	# Aperture above the rungs stays open. The fascia is behind the
	# ladder and fastened to the crib, clear of both climber and camera.
	for s: float in [-1,1]:
		b.box(Vector3(s*0.84,3.045,0),Vector3(0.16,0.18,1.89),"beam")
		b.box(Vector3(0,3.045,s*0.86),Vector3(1.56,0.18,0.16),"beam")
		b.box(Vector3(s*0.688,2.07,0.61),Vector3(0.139,0.22,0.09),"iron")
		b.box(Vector3(s*0.688,2.07,0.558),Vector3(0.074,0.144,0.028),"lamp_amber")
		for i in 4:
			b.box(Vector3(s*0.36,0.28+i*0.46,0.43),Vector3(0.092,0.064,0.044),"yellow_paint")
	b.emit(g,cfg.inside_m)
	# Hang the boards from the rim facing the actual approach aisles.
	# The gate ladder stands in a through tunnel with traffic from either side.
	for yaw in cfg.landing_yaw_deg.get(key,[0]):
		var side := _group(g,"Face_" + str(yaw),Vector3.ZERO)
		side.rotation_degrees.y = float(yaw)
		var board := Batch.new()
		for s: float in [-1,1]:
			board.span(Vector3(s*0.637,2.625,-0.86),Vector3(s*0.637,3.08,-0.86),0.05,0.068,"copper")
		_plaque(board,side,Vector3(0,2.59,-0.86),1.71,"UP  /  " + str(cfg.returns[key]),paint,cfg)
		board.emit(side,cfg.inside_m)


static func _portal(g: Node3D, row: Dictionary, cfg: Dictionary) -> void:
	var b := Batch.new()
	# Keep the baked German stencil visible below its new overhead sign.
	_plaque(b,g,Vector3(0,3.245,-0.27),3.27,row.label,row.paint,cfg)
	for side: float in [-1,1]:
		var x := side*1.64
		b.box(Vector3(x,1.68,-0.189),Vector3(0.185,3.33,0.08),row.paint)
		b.pole(Vector3(x,0.12,-0.246),Vector3(x,3.69,-0.246),0.043,"copper")
		for y in [0.36,1.4,2.46,3.36]:
			b.box(Vector3(x,y,-0.242),Vector3(0.224,0.046,0.106),"iron")
		b.box(Vector3(x,2.88,-0.375),Vector3(0.082,0.069,0.364),"iron")
		_cage(b,Vector3(x,2.62,-0.516))
		for i in 3:
			b.box(Vector3(side*1.534,0.005,-0.52-i*0.295),Vector3(0.137,0.009,0.18),"yellow_paint")
	b.box(Vector3(0,3.541,-0.337),Vector3(3.57,0.076,0.37),"iron")
	Site.solid(g,Vector3(0,3.245,-0.255),Vector3(3.27,0.48,0.18),false)
	_light(g,Vector3(0,2.94,-0.98),cfg.light)
	b.emit(g,cfg.inside_m)


# Hardware follows the actual hinged leaf. The threshold and its bolts stay
# on the frame, so the painted plate never hangs over an open ladder.
static func _hatch(hatch: Trapdoor, cfg: Dictionary) -> void:
	var leaf := hatch.get_node("Leaf") as Node3D
	var b := Batch.new()
	var hw := hatch.size.x*0.5
	for edge in [0.11,hatch.size.y-0.13]:
		b.box(Vector3(0,0.012,edge),Vector3(hatch.size.x-0.056,0.023,0.088),"iron")
		for side: float in [-1,1]:
			b.pole(Vector3(side*(hw-0.12),0.02,edge),Vector3(side*(hw-0.12),0.031,edge),0.04,"brass")
	for side: float in [-1,1]:
		b.box(Vector3(side*(hw-0.13),0.014,0.139),Vector3(0.102,0.03,0.249),"iron")
		b.pole(Vector3(side*(hw-0.048),0.023,0.024),Vector3(side*(hw-0.21),0.023,0.024),0.061,"brass")
		b.box(Vector3(side*(hw-0.035),0.011,hatch.size.y*0.5),Vector3(0.024,0.019,hatch.size.y-0.1),"copper")
	var plate := Vector3(0,0.017,0.338)
	b.box(plate,Vector3(0.57,0.025,0.16),"brass_plate")
	var print_label := SurfaceText.make(leaf,"OLD CELLAR",plate+Vector3.UP*0.017,45,Color("1c1007"),0.0016)
	print_label.rotation = Vector3(-PI*0.5,0,0)
	b.emit(leaf,cfg.inside_m)
