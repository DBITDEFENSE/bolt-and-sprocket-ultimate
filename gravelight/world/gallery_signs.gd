extends RefCounted
## Station codes match the enamel above ground. Letters face the approach.
const PETROL := "enamel:#125155"
const RUST := "enamel:#81321f"
const BROWN := "enamel:#513a2c"
const IVORY := Color("ffedc9")
const SITE := {
	"airfield":["01  /  AIRFIELD",PETROL],
	"grounds":["02  /  GATE",BROWN],
	"rocket":["03  /  LAUNCH",RUST],
	"dynamo":["04  /  DYNAMO",PETROL],
}

static func build(line: Node3D) -> void:
	var g := Props.group(line.shell,"EnamelArrows",Vector3.ZERO)
	# Double-faced drop boards mark the long run from either side.
	var hall := "III   LIFT HALL" if line.cfg.lift else "III   WINCH HALL"
	for z: float in [50,72]:
		for x: float in [-58,-29,-9,29,59,89]:
			var east := "03   LAUNCH" if x > 45 else ("02   GATE" if x>10 else hall)
			var west := "01   AIRFIELD" if x < 10 else hall
			if z > 60:
				east = "03   ROCKET WORKS"
				west = "01   AIRFIELD"
			board(g,Vector3(x,-7.19,z),90,3.74,east,west,RUST if x > 10 else PETROL)
	for x: float in [-65,-34,67,96]:
		var up := "01   AIRFIELD" if x<0 else "03   LAUNCH"
		var down := "RAIL   07" if line.cfg.cart else "SOUTH DRIFT"
		if x == -34 or x == 67:
			var chamber := "PUMP  /  SUMP" if x<0 else "BUNKER   07"
			board(g,Vector3(x,-6.78,54.8),0,5.6 if x>0 else 6.6,chamber,up,PETROL if x<0 else RUST)
			board(g,Vector3(x,-6.78,67.5),0,5.6 if x>0 else 6.6,down,chamber,PETROL if x<0 else RUST)
		else:
			board(g,Vector3(x,-7.31,50.4),180,3.14,"EXIT   /   "+up,down,PETROL if x<0 else RUST)
	board(g,Vector3(10,-7.36,46.5),180,3.14,"WELL   /   INN","III   ORE LINE",BROWN)
	board(g,Vector3(36.55,-7.34,48),180,3.14,"SERVICE   04","02   GATE",PETROL)
	board(g,Vector3(45,-7.34,48),180,3.14,"EXIT   /   02   GATE","02   GATE",BROWN)
	# Keep the moving hatch itself free. The markings sit on the solid rim.
	for key: String in SITE:
		if not line.deep.gen.hatches.has(key):
			continue
		var lid: Node3D = line.deep.gen.hatches[key]
		var mark := Props.group(lid,"ShaftCode",Vector3(0,0.067,-0.19))
		mark.rotation_degrees.x = 90
		Props.obox(mark,Vector3.ZERO,Vector3(1.35,0.33,0.024),SITE[key][1])
		Props.stencil(mark,Vector3(0,0,-0.02),0,"MINE   /   "+str(SITE[key][0]).left(2),44,IVORY,0.0038).visibility_range_end = 18
		for s: float in [-1,1]:
			for j in 5:
				Props.obox(mark,Vector3(s*0.62,-0.35+j*0.16,-0.02),Vector3(0.146,0.057,0.02),"yellow_paint",Vector3(0,0,32*s))
		Props.bake(mark)
	for p: Vector2 in line.RISES:
		var entry := Props.group(g,"CavedIn",Vector3(p.x,-10,p.y))
		# Flush boarded sumps open to the existing ground-rise animation.
		Props.obox(entry,Vector3(0,0.012,0),Vector3(1.63,0.022,1.68),"dirt")
		for i in 6:
			var angle := float(i%3-1)*12
			Props.obox(entry,Vector3(i*0.26-0.65,0.029,0),Vector3(0.18,0.027,1.46 if i not in [2,3] else 0.74),"planks",Vector3(0,angle,0))
		for s: float in [-1,1]:
			Props.obox(entry,Vector3(0,0.045,s*0.73),Vector3(1.66,0.035,0.051),"iron")
	Props.bake(g)

static func board(g: Node3D, at: Vector3, yaw: float, height: float, front: String, back: String, paint: String) -> void:
	var sign := Props.group(g,"Signal",at,yaw)
	Props.obox(sign,Vector3.ZERO,Vector3(3.56,0.58,0.075),"brass")
	Props.obox(sign,Vector3.ZERO,Vector3(3.49,0.51,0.096),paint)
	for s: float in [-1,1]:
		var face := Props.group(sign,"Face",Vector3.ZERO,0 if s<0 else 180)
		var lettering := Props.stencil(face,Vector3(0,0,-0.052),0,front if s<0 else back,54,IVORY,0.00485)
		lettering.visibility_range_end = 26
		lettering.visibility_range_end_margin = 5
		var foot := Vector3(s*1.46,0.265,0)
		Props.pipe(sign,foot,Vector3(foot.x,-10+height-at.y,0),0.017)
		for d: float in [-1,1]:
			Props.obox(face,Vector3(1.48*d,0,-0.057),Vector3(0.09,0.43,0.011),"yellow_paint")
