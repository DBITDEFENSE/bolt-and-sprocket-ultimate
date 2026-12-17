extends RefCounted
## Centres of the openings in the inn bake and the matching runtime ladder lines.
## The walkable collider stays intact for everyone who isn't using the ladder.
const WELL := Vector3(10, 0, 42)
const ARCH := Vector3(1.04, -3.2, 10)
const OSSUARY := Vector3(27.47, -3.2, -46.8)
const R := 0.8

static func surround(parent: Node3D, lo: Vector3, hi: Vector3, at: Vector3, mat: String) -> void:
	Props.block(parent, lo, Vector3(at.x-R, hi.y, hi.z), mat)
	Props.block(parent, Vector3(at.x+R, lo.y, lo.z), hi, mat)
	Props.block(parent, Vector3(at.x-R, lo.y, lo.z), Vector3(at.x+R, hi.y, at.z-R), mat)
	Props.block(parent, Vector3(at.x-R, lo.y, at.z+R), Vector3(at.x+R, hi.y, hi.z), mat)


static func draw_well(g: Node3D) -> void:
	# The player climbs over the lip. Keep the windlass above their head.
	for course in 5:
		for i in 16:
			var angle := TAU * (i + (course%2)*0.5) / 16.0
			var along := Vector3(sin(angle),0,cos(angle))
			var p := WELL + along*0.94 + Vector3.UP*(0.102+course*0.203)
			Props.obox(g, p, Vector3(0.39,0.2,0.32), "cellar_stone" if course<4 else "stone", Vector3(0,rad_to_deg(angle),0))
			if course == 4:
				Props.obox(g, p+Vector3.UP*0.118, Vector3(0.425,0.04,0.34), "snow", Vector3(0,rad_to_deg(angle),0))
	for x: float in [-0.97,0.97]:
		Props.obox(g,WELL+Vector3(x,1.99,0),Vector3(0.13,2.0,0.18),"beam")
		for y: float in [1.2,2.56,2.83]:
			Props.obox(g,WELL+Vector3(x,y,0),Vector3(0.15,0.08,0.2),"iron")
	# Timber gables keep snow off the shaft and leave the vertical route clear.
	var roof := Props.group(g, "Windlass", WELL)
	Props.obox(roof,Vector3(0,2.98,0),Vector3(2.42,0.145,0.18),"oak_stave")
	for s: float in [-1.0,1.0]:
		Props.obox(roof, Vector3(0,3.205,s*0.439), Vector3(2.89,0.098,1.05),"fl_planks",Vector3(s*30.0,0,0))
		Props.obox(roof, Vector3(0,3.28,s*0.48), Vector3(2.93,0.087,1.056),"snow",Vector3(s*30.0,0,0))
		Props.obox(roof,Vector3(0,2.93,0.91*s),Vector3(2.94,0.115,0.092),"beam")
		Props.obox(roof,Vector3(1.035*s,2.68,0),Vector3(0.105,0.32,0.325),"iron")
		Props.cyl(roof,Vector3(1.12*s,2.68,0),0.125,0.095,"brass",Vector3(0,0,90))
		for x: float in [-1.29,-0.96,0.96,1.29]:
			Props.strut(roof,Vector3(x,3.405,0),Vector3(x,2.907,s*0.865),0.091,"beam")
		Props.strut(roof,Vector3(0.98*s,2.31,0),Vector3(0.98*s,2.89,0.72),0.071,"oak_stave")
		Props.strut(roof,Vector3(0.98*s,2.31,0),Vector3(0.98*s,2.89,-0.72),0.071,"oak_stave")
	Props.cyl(roof,Vector3(0,3.547,0),0.067,3.0,"snow",Vector3(0,0,90))
	Props.pipe(roof,Vector3(-1.17,2.68,0),Vector3(-1.17,2.28,-0.18),0.031,"iron")
	Props.pipe(roof,Vector3(-1.17,2.28,-0.18),Vector3(-1.43,2.28,-0.18),0.046,"oak_stave")
	for x: float in [-0.83,-0.70,0.34,0.855]:
		Props.cyl(roof,Vector3(x,2.68,0),0.117,0.036,"iron",Vector3(0,0,90))
	Props.lantern(roof, Vector3(-0.962,2.224,-0.64), 2.92)
	Props.cyl(g,WELL+Vector3.UP*2.68,0.09,2.26,"beam",Vector3(0,0,90))
	for i in 11:
		Props.cyl(g,WELL+Vector3(0.4+i*0.037,2.68,0),0.118,0.034,"rope",Vector3(0,0,90))
	Props.pipe(g,WELL+Vector3(0.77,2.68,0.08),WELL+Vector3(0.83,1.37,0.15),0.019,"rope")
	Props.cyl(g,WELL+Vector3(0.83,1.21,0.15),0.16,0.32,"tin")
	Props.cyl(g,WELL+Vector3(0.83,1.365,0.15),0.14,0.02,"char")
	for y: float in [1.08,1.32,1.36]:
		Props.cyl(roof,Vector3(0.83,y,0.15),0.167,0.023,"iron")
	for side: float in [-1,1]:
		Props.pipe(roof,Vector3(0.83+0.158*side,1.33,0.15),Vector3(0.83,1.58,0.15),0.012,"brass")
