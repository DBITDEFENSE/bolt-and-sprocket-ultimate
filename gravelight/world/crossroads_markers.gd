extends RefCounted
## Long-distance silhouettes stay off the flight strip and the rocket's swept path.
const Batch := preload("res://gravelight/world/detail_batch.gd")
const CONFIG := "res://data/gravelight/crossroads.json"


static func install(map: Node3D) -> void:
	var cfg: Dictionary = GLData.load_json(CONFIG)
	var skyline := Props.group(map, "SignalTowers", Vector3.ZERO)
	var limits: Dictionary = cfg.landmarks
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
