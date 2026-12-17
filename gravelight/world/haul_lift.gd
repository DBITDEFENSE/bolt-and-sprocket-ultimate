extends "res://gravelight/world/rail_cart.gd"
## The headframe's free passenger cage uses the shuttle's terminals,
## authority checks and rejoin snapshot. Both ramps stay open while it moves.
const DECKS: Array[Vector3] = [Vector3(3.5,-10,56), Vector3(3.5,-13.85,56)]
const PADS: Array[Vector3] = [Vector3(3.5,-10,52.7), Vector3(3.5,-13.85,58.5)]
const STEP_S := 0.64
const AXLE := -3.35
var _gates: Array[StaticBody3D] = []
var _closed: Array[float] = []
var _sheaves := Node3D.new()
var _weight := Node3D.new()
var _wire: Array[MeshInstance3D] = []
var _entry: Vector3
var _landing: Vector3


func build(line: Node) -> void:
	set_physics_process(false)
	_map = line.deep.map
	ride_s = maxf(2.0, float(line.cfg.lift_s))
	process_physics_priority = -1
	add_to_group(&"rail_carts")
	_frame(line.lift_gate)
	_cage()
	_rumble = AudioDirector.make_loop_3d("ore_cart_rumble", car)
	_park(0,0)


func prompt(terminal: Terminal, _p: Player) -> String:
	if moving:
		return "Lift moving  /  %d s" % ceili(ride_s - _elapsed)
	var action := "call the lift" if terminal.side != dock else ("ride down" if dock == 0 else "ride up")
	return "Hold [%s] to %s  /  Free" % [Interactable.prompt_key(&"interact"), action]


func request(terminal: Terminal, p: Player) -> void:
	if not Net.is_authority() or not terminal.can_interact(p):
		return
	var offset := p.global_position - PADS[terminal.side]
	if absf(offset.y) > 0.8 or absf(offset.x) > 2.3 or offset.z * (1 if terminal.side == 0 else -1) > 1.4:
		return
	var pid := p.player_id if terminal.side == dock else EMPTY
	_depart(dock,pid,0)
	Net.mirror(self,&"_depart",[dock,pid,0.0])


func _depart(from: int, passenger: int, elapsed: float) -> void:
	dock = from
	_elapsed = elapsed
	_passenger = passenger
	moving = true
	_rider = _map.players.get(passenger) as Player
	if _rider != null and _rider.is_local and _rider.can_be_caught():
		_rider.begin_carry(self)
		_rider.carry_fire = true
		_entry = _rider.global_position
		_rider.rotation.y = PI if dock == 0 else 0.0
		_rider.set_look_pitch(-0.06)
		_landing = _step_off(DECKS[1-dock])
	else:
		_rider = null
	if elapsed == 0:
		AudioDirector.play_3d("cart_bell", car.global_position)
	if _rumble != null:
		_rumble.play()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_elapsed = minf(ride_s,_elapsed + delta)
	var left := ride_s - _elapsed
	var step := 0.0 if _passenger == EMPTY else STEP_S
	var travel := smoothstep(step,ride_s-step,_elapsed)
	var deck: Vector3 = DECKS[dock].lerp(DECKS[1-dock], travel)
	_wind(deck)
	for i in 2:
		var t := _elapsed if i == dock else left
		var opened := smoothstep(0,0.15,t) * (1.0-smoothstep(0.47,STEP_S,t)) if step > 0 else 0.0
		_gates[i].position.y = _closed[i] - opened*1.28
	if is_instance_valid(_rider):
		if _rider.downed or _rider.carry != self:
			_release(deck)
		else:
			var foot := deck.lerp(_entry, 1.0-smoothstep(0,STEP_S,_elapsed))
			_rider.global_position = foot.lerp(_landing,1.0-smoothstep(0,STEP_S,left))
	if left <= 0:
		_park(1-dock,0)


func _park(side: int, _remaining: float) -> void:
	dock = side
	_wind(DECKS[side])
	for i in 2:
		_gates[i].position.y = _closed[i]
	if moving:
		_release(DECKS[side])
		AudioDirector.play_3d("cart_bell", car.global_position)
		if _rumble != null:
			_rumble.stop()
	moving = false
	_passenger = EMPTY
	set_physics_process(false)


func _release(at: Vector3) -> void:
	if not is_instance_valid(_rider):
		return
	if _rider.carry == self or _rider.carry == null:
		_rider.global_position = _step_off(at)
		_rider.end_carry(self)
		_rider.reset_physics_interpolation()
	_rider = null


func _step_off(at: Vector3) -> Vector3:
	# Find a clear spot on the nearest real floor, even if the player
	# went down halfway between the landings.
	var pad: Vector3 = PADS[0] if at.y > -11.925 else PADS[1]
	var q := PhysicsShapeQueryParameters3D.new()
	var test := CapsuleShape3D.new()
	test.radius = 0.35
	test.height = 1.8
	q.shape = test
	q.exclude = [_rider.get_rid()]
	q.collision_mask = 1 | 2 | 4
	for x: float in [0,0.85,-0.85,1.7,-1.7]:
		q.transform = Transform3D(Basis(),pad + Vector3(x,0.94,0))
		if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			return pad + Vector3(x,0.03,0)
	return pad + Vector3.UP * 0.03


func _wind(deck: Vector3) -> void:
	car.global_position = deck
	var rise := DECKS[0].y - deck.y
	_sheaves.rotation.x = -rise / 0.68
	_weight.position.y = -9.5 + rise
	for i in _wire.size():
		var end := deck.y + 2.47 if i % 2 == 0 else _weight.position.y + 0.35
		_wire[i].position.y = (AXLE+end)*0.5
		_wire[i].scale.y = AXLE-end


func _solid(body: PhysicsBody3D, center: Vector3, size: Vector3, key: String) -> void:
	_box(body,size,center)
	if key != "":
		Props.obox(body, center, size, key)


func _frame(top: StaticBody3D) -> void:
	var shaft := StaticBody3D.new()
	shaft.name = "Guides"
	shaft.set_meta("no_mantle",true)
	add_child(shaft)
	_solid(shaft, Vector3(3.5,-10.08,54.35), Vector3(2.85,0.16,0.74), "steel")
	_solid(shaft, Vector3(3.5,-11.98,54.54), Vector3(2.85,3.74,0.16), "fl_planks")
	for s: float in [-1,1]:
		var x := 3.5 + s*1.39
		_solid(shaft,Vector3(x,-7.75,56),Vector3(0.21,12.2,3),"")
		_solid(shaft,Vector3(x,-8.65,53.9),Vector3(0.19,2.7,0.21),"beam")
		Props.obox(shaft,Vector3(x,-7.34,54.25),Vector3(0.19,0.26,0.86),"iron")
		for z: float in [54.63,57.37]:
			Props.obox(shaft, Vector3(x,-7.75,z), Vector3(0.21,12.2,0.21), "beam")
			for y: float in [-13.57,-10.3,-7.17,-4.1]:
				Props.obox(shaft,Vector3(x,y,z),Vector3(0.245,0.33,0.245),"steel")
				Props.cyl(shaft,Vector3(x,y,z),0.051,0.29,"brass",Vector3(0,0,90))
		for y: float in [-13.64,-10.32,-7.0]:
			Props.strut(shaft, Vector3(x,y,54.63), Vector3(x,y+3.2,57.37),0.15,"beam")
			Props.strut(shaft, Vector3(x,y,57.37), Vector3(x,y+3.2,54.63),0.12,"iron")
		Props.obox(shaft,Vector3(x,-3.4,56),Vector3(0.31,0.41,3.07),"steel")
		Props.obox(shaft,Vector3(x-s*0.076,-8.51,56),Vector3(0.08,10.6,0.19),"steel")
	_sheaves.position = Vector3(3.5,AXLE,56.68)
	add_child(_sheaves)
	Props.cyl(_sheaves,Vector3.ZERO,0.107,3.12,"steel",Vector3(0,0,90))
	_weight.position = Vector3(3.5,-9.5,57.36)
	add_child(_weight)
	for i in 5:
		Props.obox(_weight,Vector3(0,(i-2)*0.14,0),Vector3(1.77,0.132,0.31),"iron")
	for x: float in [-0.74,0.74]:
		Props.cyl(_sheaves,Vector3(x,0,0),0.665,0.13,"iron",Vector3(0,0,90))
		for rim: float in [-0.075,0.075]:
			Props.cyl(_sheaves,Vector3(x+rim,0,0),0.71,0.026,"yellow_paint",Vector3(0,0,90))
		Props.cyl(_sheaves,Vector3(x,0,0),0.23,0.24,"steel",Vector3(0,0,90))
		Props.obox(_weight,Vector3(x,0,0),Vector3(0.086,0.78,0.37),"yellow_paint")
		for z: float in [56,57.36]:
			_wire.append(Props.cyl(self,Vector3(3.5+x,0,z),0.037,1.0,"rope"))
	Props.bake(_sheaves)
	Props.bake(_weight)
	var bottom := StaticBody3D.new()
	bottom.name = "LowerGate"
	bottom.position = Vector3(3.5,-13.31,57.49)
	add_child(bottom)
	_solid(bottom,Vector3.ZERO,Vector3(2.68,1.08,0.12),"")
	for i in 12:
		Props.obox(bottom,Vector3((i-5.5)*0.215,0,0),Vector3(0.055,1.08,0.065),"iron")
	for y: float in [-0.47,0.47]:
		Props.obox(bottom,Vector3(0,y,0),Vector3(2.68,0.14,0.12),"yellow_paint")
	Props.bake(bottom)
	_gates.assign([top,bottom])
	for i in 2:
		var gate := _gates[i]
		gate.set_meta("no_mantle",true)
		_closed.append(gate.position.y)
		var terminal := Terminal.new()
		terminal.name = "Upper" if i == 0 else "Lower"
		terminal.shuttle = self
		terminal.side = i
		terminal.position = gate.position + Vector3.DOWN * 0.54
		terminal.interact_size = Vector3(2.75,2.1,0.65)
		terminal.interact_offset = Vector3.UP
		add_child(terminal)
		var sign_at := terminal.position + Vector3.UP * 2.66
		Props.obox(shaft,sign_at,Vector3(2.85,0.42,0.16),"beam")
		Props.stencil(shaft,sign_at+Vector3(0,0,-0.084 if i==0 else 0.084),180*i,"FÖRDERKORB   /   LIFT",40,Color("ffdf87"))
		Props.obox(shaft,terminal.position + Vector3(1.32,1.4,0),Vector3(0.35,0.6,0.22),"steel")
		Props.cyl(shaft,terminal.position + Vector3(1.32,1.4,0),0.09,0.27,"bulb_warm",Vector3(90,0,0))
	Props.bake(shaft)


func _cage() -> void:
	car = AnimatableBody3D.new()
	car.name = "Cage"
	car.sync_to_physics = false
	car.collision_mask = 0
	car.set_meta("no_mantle",true)
	add_child(car)
	_solid(car,Vector3(0,-0.115,0),Vector3(2.54,0.23,2.6),"fl_planks")
	_solid(car,Vector3(0,2.39,0),Vector3(2.54,0.16,2.6),"steel")
	for s: float in [-1,1]:
		_solid(car,Vector3(s*1.235,0.49,0),Vector3(0.07,0.98,2.59),"iron")
		for z: float in [-1.22,1.22]:
			Props.obox(car,Vector3(s*1.22,1.18,z),Vector3(0.11,2.38,0.11),"yellow_paint")
		for i in 16:
			Props.obox(car,Vector3(s*1.225,1.62,(i-7.5)*0.153),Vector3(0.022,1.38,0.026),"steel")
		Props.pipe(car,Vector3(1.14*s,1,-1.25),Vector3(1.14*s,1,1.25),0.04,"brass")
		Props.obox(car,Vector3(0,-0.092,1.285*s),Vector3(2.54,0.198,0.048),"yellow_paint")
		Props.obox(car,Vector3(0,2.28,s*0.86),Vector3(0.63,0.055,0.115),"bulb_warm")
	Props.bake(car)
