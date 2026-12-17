extends RefCounted
## Long-distance silhouettes stay off the flight strip and the rocket's swept path.
const Field := preload("res://gravelight/world/field_props.gd")
const Batch := preload("res://gravelight/world/detail_batch.gd")
const CONFIG := "res://data/gravelight/crossroads.json"


static func install(map: Node3D) -> void:
	var cfg: Dictionary = GLData.load_json(CONFIG)
	var rise := ZombieSpawn.new()
	rise.name = "HangarServicePit"
	rise.zone_id = &"HALLE_EINS"
	rise.position = Vector3(-80.0,0.04,14.2)
	rise.player_zone_only = true
	rise.kind = &"ground"
	rise.hide_from_m = 4.0
	map.add_child(rise)
	var skyline := Props.group(map, "SignalTowers", Vector3.ZERO)
	var limits: Dictionary = cfg.landmarks
	_rescue_line(skyline, limits)
	_field_edge(skyline, cfg.edge)
	_routes(skyline,Vector3(-8.2,0,-10.6),[
		["CHURCH",Vector3(15,0,-30),"enamel_white"],
		["AIRFIELD",Vector3(-20,0,30),"bulb_cold"],
		["INN",Vector3(20,0,0),"bulb_warm"]])
	_routes(skyline,Vector3(22.9,0,49.6),[
		["LAUNCH",Vector3(60,0,40),"lamp_red_lit"],
		["AIRFIELD",Vector3(-20,0,30),"bulb_cold"],
		["MINE",Vector3(10,0,42),"bulb_warm"]])
	# A narrow aerial on the glazed control room and a service gantry behind
	# the north wall. The existing rotating beacon sits on the south end.
	_tower(skyline, Vector3(-55.5,4.19,38.65), limits.apron_mast_m, false, limits.range_m)
	_tower(skyline, Vector3(109.8,-1.1,15.0), limits.launch_tower_m, true, limits.range_m)


static func _tower(parent: Node3D, at: Vector3, height: float, heavy: bool, reach: float) -> void:
	var frame := Props.group(parent, "Gantry" if heavy else "Radio", at)
	var b := Batch.new()
	var feet := 1.38 if heavy else 0.74
	var roof := 1.12 if heavy else 0.23
	var gauge := 0.15 if heavy else 0.076
	var levels := 7 if heavy else 5
	var glass := "lamp_red_lit" if heavy else "bulb_cold"
	for i in levels:
		var a := float(i) / levels
		var z := float(i+1) / levels
		var lo := lerpf(feet,roof,a)
		var hi := lerpf(feet,roof,z)
		for face in 4:
			var turn := Basis(Vector3.UP, face * PI / 2.0)
			var foot := turn * Vector3(lo,height*a,lo)
			var head := turn * Vector3(hi,height*z,hi)
			var across := turn * Vector3(-hi,height*z,hi)
			b.span(foot, head, gauge, gauge, "iron")
			b.span(head, across, gauge, gauge, "red_paint" if heavy and i%2==0 else "olive_steel")
			b.span(foot, across, gauge*0.5,gauge*0.46,"iron")
			if heavy:
				b.span(turn * Vector3(-lo,height*a,lo),head,gauge*0.48,gauge*0.42,"iron")
		if heavy and i%2==0:
			var w := hi+0.48
			b.box(Vector3.UP*height*z,Vector3(w*2,0.18,w*2),"olive_steel")
			for side in [-1,1]:
				for end in [-1,1]:
					var post := Vector3(w*side,height*z,w*end)
					b.pole(post,post+Vector3.UP*1.06,0.07,"iron")
					b.box(post+Vector3.UP*1.09,Vector3(0.16,0.13,0.16),glass)
				for y in [0.55,1.02]:
					b.box(Vector3(0,height*z+y,w*side),Vector3(w*2,0.055,0.055),"yellow_paint")
					b.box(Vector3(w*side,height*z+y,0),Vector3(0.055,0.055,w*2),"yellow_paint")
	if heavy:
		for side in [-1,1]:
			b.pole(Vector3(0.3*side,0,1.64),Vector3(0.3*side,height+0.85,1.64),0.065,"iron")
		for rung in int(height/0.35):
			b.box(Vector3(0,0.35*rung,1.64),Vector3(0.66,0.047,0.05),"iron")
		for s in [-1,1]:
			b.span(Vector3(s*0.83,height-3.0,1.03),Vector3(s*0.83,height,5.9),0.16,0.16,"red_paint")
			b.box(Vector3(s*0.83,height,3.0),Vector3(0.22,0.32,7.9),"iron")
			b.box(Vector3(s*0.83,height,6.94),Vector3(0.25,0.32,0.17),glass)
		b.box(Vector3(0,height,6.72),Vector3(1.62,0.25,0.28),"yellow_paint")
		b.pole(Vector3(0,height,6.6),Vector3(0,height-3.1,6.6),0.054,"iron")
		b.box(Vector3(0,height-3.1,6.6),Vector3(0.38,0.5,0.32),"yellow_paint")
	else:
		for i in 4:
			var w := 1.95 - i*0.24
			b.box(Vector3(0,height-0.4+i*0.36,0),Vector3(0.07,0.064,w*2),"olive_steel")
			for side in [-1,1]:
				b.box(Vector3(0,height-0.4+i*0.36,w*side),Vector3(0.12,0.09,0.15),glass)
	b.pole(Vector3.UP*height,Vector3.UP*(height+2.1),0.1,"iron")
	b.pole(Vector3.UP*(height+1.3),Vector3.UP*(height+1.98),0.38,glass)
	for y in [1.30,1.98]:
		b.box(Vector3.UP*(height+y),Vector3(0.48,0.085,0.48),"iron")
	b.emit(frame,reach)


## Crashed fuel convoy north of the field. All three tableaux are on the snow
## outside the fence, between the authored edge spawns. Keep the runway clean.
static func _rescue_line(root: Node3D, profile: Dictionary) -> void:
	var reach := float(profile.detail_m)
	for i in 3:
		var at := Vector3(profile.convoy_x[i],0.0,1.35)
		var site := Props.group(root,"Convoy%d" % i,at)
		var b := Batch.new()
		# A kinked timber revetment with exposed end grain and a snow cap.
		for n in 13:
			var p := Vector3(n-6,0,-1.9+absf(n-6)*0.17)
			var top := 1.7 if i!=1 else 1.75-maxf(0.0,1.2-absf(n-6)*0.36)
			b.box(p+Vector3.UP*(top*0.5), Vector3(0.985,top,0.22),"char" if top < 1.58 else "beam")
			b.box(p+Vector3.UP*(top+0.035), Vector3(1.0,0.085,0.29),"snow")
			if n%2==0:
				b.pole(p+Vector3.BACK*0.13,p+Vector3(0,top+0.18,0.13),0.2,"iron")
		match i:
			0:
				Field.bowser(site,Vector3.ZERO)
				site.get_node("Bowser").rotation.y = PI / 2.0
				Props.oil_drum(site,Vector3(4.15,0,0.35))
				Props.oil_drum(site,Vector3(3.65,0,1.12),"rust",true)
				Props.crate(site,Vector3(-4.45,0,0.64),1.0,-12,"BENZIN")
			1:
				Field.scout_car(site,Vector3(0,0,0.26),65)
				b.box(Vector3(0,0.016,0.6),Vector3(6.7,0.025,2.75),"char")
				for n in 9:
					var p := Vector3(-5.4+n*0.31,0.08,1.25+sin(n)*0.5)
					b.box(p,Vector3(0.13,0.12,1.32),"char",Basis(Vector3.UP,n*1.54))
				b.span(Vector3(-4,0,1.25),Vector3(-3,2.56,1.0),0.16,0.16,"beam")
				b.box(Vector3(-3,2.37,1.0),Vector3(1.8,0.16,0.12),"beam",Basis(Vector3.BACK,-0.4))
			2:
				Field.bags(site,Vector3(-5,0,1.8),Vector3(3.6,0,1.8),3,0.19,0.45,true)
				for n in 4:
					var p := Vector3(-4.2+n*2.1,0,-0.15)
					Props.crate(site,p,0.86,n*11,"HEER")
				# A stretcher, two canvas slings, a white aid marker above the wall.
				for side in [-1,1]:
					b.pole(Vector3(3,0.52,side*0.34),Vector3(5.65,0.52,side*0.34),0.065,"beam")
					b.span(Vector3(3.64,0,side*0.31),Vector3(5.01,0.5,side*0.31),0.07,0.07,"beam")
					b.span(Vector3(5.01,0,side*0.31),Vector3(3.64,0.5,side*0.31),0.07,0.07,"beam")
				b.box(Vector3(4.32,0.5,0),Vector3(1.94,0.06,0.7),"sandbag")
				b.box(Vector3(0,1.6,0),Vector3(0.12,3.2,0.15),"beam")
				b.box(Vector3(0,2.64,0.12),Vector3(1.0,1.0,0.12),"olive_steel")
				b.box(Vector3(0,2.64,0.2),Vector3(0.23,0.82,0.045),"snow")
				b.box(Vector3(0,2.64,0.2),Vector3(0.82,0.23,0.045),"snow")
		# Shade a single amber socket instead of shadowing each prop.
		var post := Vector3(-5.8,0,1.4)
		b.pole(post,post+Vector3.UP*3.3,0.16,"beam")
		b.box(post+Vector3(0.52,3.16,0),Vector3(1.35,0.13,0.13),"iron")
		var glass := post+Vector3(1.0,2.87,0)
		b.pole(glass,glass+Vector3.UP*0.31,0.21,"bulb_warm")
		b.box(glass+Vector3.UP*0.2,Vector3(0.43,0.087,0.44),"olive_steel")
		var light := OmniLight3D.new()
		light.position = glass
		light.light_color = Color("ffbd76")
		light.light_energy = profile.socket_energy
		light.omni_range = profile.socket_m
		light.distance_fade_enabled = true
		light.distance_fade_begin = profile.fade_m
		light.distance_fade_length = profile.fade_length_m
		site.add_child(light)
		b.emit(site,reach)
		for mesh in site.find_children("*","MeshInstance3D",true,false):
			mesh.visibility_range_end = reach
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Break the wire at each spawn lane and keep low breakaway markers on final
## approach. Build short sections to cull the far side of the runway cheaply.
static func _field_edge(parent: Node3D, edge: Dictionary) -> void:
	var field := MapAirfieldGen.FIELD
	for face in 3:
		var length := field.size.x if face < 2 else field.size.y
		var slots := ceili(length / float(edge.spacing_m))
		var origin := Vector3(field.position.x,0,field.end.y if face==1 else field.position.y)
		var forward := Vector3.RIGHT
		var normal := Vector3.FORWARD if face==0 else Vector3.BACK
		if face == 2:
			forward = Vector3.BACK
			normal = Vector3.LEFT
		var b := Batch.new()
		var previous := Vector3.INF
		var section := 0
		for i in slots+1:
			var foot := origin + forward * (length * i / slots) + normal*0.15
			var open := face==2 and foot.z > 55.0
			if face==0 and foot.x > -133.0 or face==1 and foot.x > -142.0:
				open = true
			for spawn: Array in MapAirfieldGen.EDGE_SPAWNS:
				if int(spawn[2])==face and absf(forward.dot((spawn[1] as Vector3)-foot)) < float(edge.pocket_clearance_m):
					open = true
			if open:
				previous = Vector3.INF
				continue
			var height := 0.96 if face==1 else 1.21
			b.pole(foot-Vector3.UP*0.09, foot+Vector3.UP*height,0.126,"beam")
			b.box(foot+Vector3.UP*(height-0.1),Vector3(0.131,0.18,0.131),"red_paint" if i%3==0 else "olive_steel")
			b.box(foot+Vector3.UP*(height+0.02),Vector3(0.147,0.055,0.147),"snow")
			if previous != Vector3.INF:
				for high in [0.36,0.78]:
					var lift := Vector3.UP*height*float(high)
					var mid := (previous+foot)*0.5+lift-Vector3.UP*0.095
					b.pole(previous+lift,mid,0.033,"iron")
					b.pole(mid,foot+lift,0.033,"iron")
				if i%5==0:
					b.span(previous+Vector3.UP*0.16,foot+Vector3.UP*height*0.92,0.087,0.092,"beam")
					b.box(foot-normal*0.085+Vector3.UP*(height*0.76),Vector3(0.48,0.23,0.035) if face<2 else Vector3(0.035,0.23,0.48),"yellow_paint")
			previous = foot
			if i%12==11:
				b.emit(Props.group(parent,"Wire%d_%d" % [face,section],Vector3.ZERO),edge.detail_m)
				b = Batch.new()
				section += 1
		b.emit(Props.group(parent,"WireEnd%d" % face,Vector3.ZERO),edge.detail_m)


## Double-sided, destination-oriented boards on the two existing municipal
## posts. Paint remains depth-tested, so no marker can reveal a pickup.
static func _routes(root: Node3D, at: Vector3, entries: Array) -> void:
	var post := Props.group(root,"LocalDirections",at)
	var b := Batch.new()
	b.pole(Vector3.UP*2.63,Vector3.UP*4.42,0.133,"beam")
	b.box(Vector3.UP*4.4,Vector3(0.26,0.14,0.26),"snow")
	for i in entries.size():
		var entry: Array = entries[i]
		var along := at.direction_to(entry[1])
		var basis := Basis(along,Vector3.UP,along.cross(Vector3.UP))
		var centre := Vector3.UP*(4.04-i*0.445)+along*0.96
		b.box(centre,Vector3(1.88,0.38,0.092),"olive_steel",basis)
		b.box(centre+Vector3.UP*0.201,Vector3(1.89,0.042,0.114),"snow",basis)
		b.box(centre+along*0.91,Vector3(0.27,0.27,0.085),"olive_steel",basis.rotated(basis.z,PI/4))
		b.box(centre-along*0.76,Vector3(0.09,0.29,0.11),entry[2],basis)
		for side in [-1,1]:
			var face: Vector3 = centre+basis.z*0.053*side
			var text := Interactable.add_label(post,entry[0],face,52,Color("fff2cb"))
			text.basis = Basis(basis.x*side,Vector3.UP,basis.z*side)
			for up in [-1,1]:
				b.span(face+along*0.98,face+along*0.80+Vector3.UP*up*0.127,0.045,0.019,"enamel_white")
	b.emit(post,95.0)
