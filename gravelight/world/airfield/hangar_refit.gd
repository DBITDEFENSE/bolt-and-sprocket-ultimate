extends Node3D
## Assembly and evacuation bays. Everything sits against the baked walls,
## outside the aircraft sweep and clear of the paid doors and rear window.
var indicator: StandardMaterial3D
var legend: Label3D
var guides: Node3D
var _entrances: Array[BuyDoor] = []


func _ready() -> void:
	for door in get_parent().get_node("Gameplay").get_children():
		if door is BuyDoor and door.opens_zone == &"HALLE_ZWEI":
			_entrances.append(door)
	for evac in [false,true]:
		var bay := Props.group(self,"Rescue" if evac else "Assembly",Vector3(-110 if evac else -72,0,0))
		_roof(bay,evac)
		_front(bay,evac)
		_inside(bay,evac)
		Props.bake(bay)
	_boarding()
	GLBus.flag_changed.connect(_refresh)
	_refresh()


func _roof(g: Node3D, evac: bool) -> void:
	# Raised daylight monitor over the ridge. Two shorter exhaust houses
	# over the assembly bay, one long glazed lantern over the night shift.
	for x: float in ([0.0] if evac else [-5.5,5.5]):
		var w := 17.0 if evac else 7.0
		Props.obox(g,Vector3(x,9.32,20),Vector3(w,1.48,3.06),"machine_grey")
		for side: float in [-1,1]:
			Props.obox(g,Vector3(x,9.69,20+side*1.54),Vector3(w-.18,.78,.08),"window_dark")
			for i in int(w)+1:
				Props.obox(g,Vector3(x-w*.5+i,9.64,20+side*1.6),Vector3(.09,1.12,.095),"iron")
			var c := Vector3(x,10.29,20+side*.93)
			var angle := Vector3(side*12,0,0)
			Props.obox(g,c,Vector3(w+.6,.14,1.93),"iron",angle)
			Props.obox(g,c+Vector3.UP*.114,Vector3(w+.53,.105,1.88),"snow",angle)
	if not evac:
		for x: float in [-.78,.78]:
			Props.cyl(g,Vector3(x,10,20),.34,2.33,"iron")
			Props.cyl(g,Vector3(x,10.94,20),.39,.135,"rust")
			Props.cyl(g,Vector3(x,11.35,20),.52,.09,"steel")
	for side: float in [-1,1]:
		# Tall bay numbers on both gables are visible from the service road.
		Props.obox(g,Vector3(12.15*side,4.47,20),Vector3(.09,4.75,4.6),"red_paint" if evac else "enamel_green")
		Props.stencil(g,Vector3(12.21*side,4.64,20),-90*side,"02" if evac else "01",112,Color("efe6be"),.021)
		for y: float in [2.34,6.58]:
			Props.obox(g,Vector3(12.21*side,y,20),Vector3(.04,.104,4.51),"paint_cream")
		for z: float in [12.3,27.76]:
			Props.pipe(g,Vector3(12.16*side,.16,z),Vector3(12.16*side,7,z),.092,"iron")


func _front(g: Node3D, evac: bool) -> void:
	var enamel := "red_paint" if evac else "enamel_green"
	var span := 12 if evac else 17
	for i in range(-span,span):
		if i >= -3 and i < 3:
			continue
		Props.strut(g,Vector3(i,5.8 if i%2 else 6.53,29.54),Vector3(i+1,6.53 if i%2 else 5.8,29.54),.104,"iron")
	for y: float in [5.77,6.58]:
		Props.obox(g,Vector3(0,y,29.5),Vector3(span*2+.18,.116,.24),"iron")
	Props.obox(g,Vector3(0,6.74,29.64),Vector3(span*2+.54,.18,1.49),enamel)
	Props.obox(g,Vector3(0,6.87,29.66),Vector3(span*2+.49,.09,1.46),"snow")
	for s: float in [-1,1]:
		# Paired hanging carriages and guide lamps.
		for x: float in [5.9,10.84]:
			Props.obox(g,Vector3(x*s,5.94,29.72),Vector3(.53,.52,.24),"iron")
			Props.cyl(g,Vector3(x*s,5.98,29.87),.158,.1,"steel",Vector3(90,0,0))
			Props.obox(g,Vector3(x*s,5.74,29.86),Vector3(.41,.07,.18),"bulb_warm")
		var edge := 11.62 if evac else 10.34
		Props.obox(g,Vector3(edge*s,2.8,29.33),Vector3(.45,5.56,.22),enamel)
		for i in 6:
			Props.obox(g,Vector3(edge*s,.24+i*.34,29.47),Vector3(.47,.13,.035),"yellow_paint",Vector3(0,0,-22*s))
	if evac:
		for i in 6:
			_panel(g,-9.5+i*3.8,29.32,3.75,enamel)
		# Keep the amber guide posts just outside the clear openings.
		for door in _entrances:
			var dx := door.position.x - g.position.x
			for side: float in [-1,1]:
				var x := dx + side * (door.size.x * .5 + .14)
				Props.obox(g,Vector3(x,1.27,29.52),Vector3(.23,2.54,.41),"crane_yellow")
			Props.obox(g,Vector3(dx,2.85,29.52),Vector3(3.91,.76,.45),"iron")
			Props.obox(g,Vector3(dx,3.31,29.87),Vector3(4.31,.13,1.71),"red_paint")
			Props.obox(g,Vector3(dx,3.41,29.87),Vector3(4.27,.073,1.67),"snow")
			if door.door_id == &"door_hangar2_west":
				Props.stencil(g,Vector3(dx,2.85,29.78),180,"SERVICE   /   02",38,Color("efe6be"),.007)
		for x: float in [-7.8,0.2,8.2]:
			Props.strut(g,Vector3(x-1.7,.4,29.34),Vector3(x+1.52,3.43,29.34),.14,"steel")
	else:
		for s: float in [-1,1]:
			_panel(g,14.56*s,29.72,4.95,enamel)
			Props.obox(g,Vector3(14.56*s,2.04,29.8),Vector3(4.81,1.4,.13),enamel)
			Props.stencil(g,Vector3(14.56*s,2.04,29.89),180,"WERFT  01",64,Color("f2eccd"),.009)


func _panel(g: Node3D,x: float,z: float,w: float,enamel: String) -> void:
	Props.obox(g,Vector3(x,4.52,z),Vector3(w,1.82,.13),enamel)
	Props.obox(g,Vector3(x,4.51,z+.08),Vector3(w-.23,1.39,.052),"window_dark")
	for i in 5:
		Props.obox(g,Vector3(x+(i-2)*(w-.22)*.25,4.51,z+.14),Vector3(.069,1.51,.092),"steel")
	Props.obox(g,Vector3(x,4.51,z+.14),Vector3(w,.07,.092),"steel")
	Props.obox(g,Vector3(x,3.57,z+.14),Vector3(w,.125,.37),"iron")


func _inside(g: Node3D,evac: bool) -> void:
	# Overhead service galleries with kick plates and suspended conduits.
	for s: float in [-1,1]:
		var x := 10.62*s
		Props.obox(g,Vector3(x,4.18,20),Vector3(1.82,.132,15.72),"steel_grate")
		Props.obox(g,Vector3(x-.91*s,4.13,20),Vector3(.093,.32,15.8),"red_paint" if evac else "crane_yellow")
		Props.railing(g,Vector3(x-.89*s,4.26,12.2),Vector3(x-.89*s,4.26,27.8),.91)
		for z: float in [12.4,16.2,20,23.8,27.6]:
			Props.strut(g,Vector3(x-.87*s,4.2,z),Vector3(x-.87*s,6.7,z),.09,"iron")
			Props.strut(g,Vector3(x-.89*s,4.04,z),Vector3(11.51*s,3.1,z),.118,"iron")
			if z < 27.6:
				Props.cable(g,Vector3(x-.89*s,4.03,z),Vector3(x-.89*s,4.03,z+3.8),.49,.032,9,"rubber")
			Props.obox(g,Vector3(x,4.03,z),Vector3(.41,.14,.28),"iron")
			Props.obox(g,Vector3(x,3.94,z),Vector3(.31,.076,.19),"bulb_warm")
		for i in 12:
			if evac:
				for door in _entrances:
					var dx := door.position.x - g.position.x
					Props.obox(g,Vector3(dx+1.14*s,.025,24.3+i*.56),Vector3(.114,.013,.4),"paint_cream")
			else:
				Props.obox(g,Vector3(8.58*s,.025,13+i*1.35),Vector3(.114,.013,.95),"paint_cream")
	# A travelling bridge over the aircraft, clear of both tails.
	var rail := 25.92 if evac else 15.15
	for z: float in [rail-.46,rail+.46]:
		Props.obox(g,Vector3(0,5.99,z),Vector3(20,.49,.164),"crane_yellow")
		for y: float in [5.72,6.26]:
			Props.obox(g,Vector3(0,y,z),Vector3(20,.073,.33),"iron")
		for i in range(-9,10):
			Props.obox(g,Vector3(i,5.99,z),Vector3(.051,.48,.26),"iron")
	var hook := Vector3(7 if evac else -5.42,5.97,rail)
	Props.obox(g,hook,Vector3(1.31,.85,1.32),"machine_grey")
	for s: float in [-1,1]:
		Props.strut(g,hook+Vector3(s*.24,0,0),hook+Vector3(s*.15,-1.71,0),.043,"rubber",true)
	Props.obox(g,hook-Vector3.UP*1.73,Vector3(.55,.35,.26),"crane_yellow")


func _boarding() -> void:
	legend = Props.stencil(self,Vector3(-106,2.85,29.78),180,"",38,Color.WHITE,.007)
	legend.shaded = false
	indicator = StandardMaterial3D.new()
	indicator.albedo_color = Color("121516")
	indicator.emission_enabled = true
	indicator.emission_energy_multiplier = 1.48
	for door in _entrances:
		for side: float in [-1,1]:
			var lens := Props.cyl(self,Vector3(door.position.x+side*1.65,2.86,29.79),.141,.09,"iron",Vector3(90,0,0))
			lens.material_override = indicator
	guides = Props.group(self,"BoardingLights",Vector3(-106,0,0))
	for z: float in [24.94,26.38,27.82,30.33,31.77,33.21]:
		for s: float in [-1,1]:
			var stripe := Props.obox(guides,Vector3(s*.27,.048,z),Vector3(.7,.013,.112),"paint_cream",Vector3(0,-s*35,0))
			stripe.material_override = indicator
	Props.bake(guides)


func _refresh(flag: StringName = &"",_value: Variant = null) -> void:
	if flag not in [&"",&"inn_destroyed",&"airfield_power"]:
		return
	var ready_now := GameState.has_flag(&"inn_destroyed")
	var powered := GameState.has_flag(&"airfield_power")
	guides.visible = ready_now
	legend.text = "BOARD   /   02" if ready_now else ("STANDBY" if powered else "NO POWER")
	indicator.emission = Color("24e07e") if ready_now else (Color("ff941a") if powered else Color("e32115"))
	legend.modulate = indicator.emission
