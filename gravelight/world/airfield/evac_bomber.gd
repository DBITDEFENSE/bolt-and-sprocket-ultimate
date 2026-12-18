extends Interactable
## A high-wing courier converted from the valley's night bomber. The passage
## under the wing and the spare part on the service stand stay accessible.
const LOCATION := Vector3(-107.1,0,20)
const BOARD := Vector3(-106.24,0,23.8)
const RUIN := &"inn_destroyed"
var map: MapRoot
var plane: Node3D
var hatch: Node3D
var hatch_closed := Vector3.ZERO
var cabin: MeshInstance3D
var staircase: Node3D
var sign_text: Label3D
var props: Array[Node3D] = []
var votes := {}
var departing := false
var protected_before := false
var input_before := false
var engines: AudioStreamPlayer
var ready_to_leave := false
var vote_tick := 0.0


func _ready() -> void:
	map = get_parent() as MapRoot
	position = BOARD
	interact_size = Vector3(1.65,2.35,1.55)
	interact_offset = Vector3(0,1.15,0.35)
	super._ready()
	if GameState.has_flag(RUIN):
		unlock()


func build_greybox() -> void:
	plane = Props.group(self,"Visual",LOCATION-BOARD)
	# Warm maintenance lamps above the service lane are independent of the
	# main circuit. They stay in the hangar when the plane leaves.
	for pos: Vector3 in [Vector3(-110.5,4.85,26.4),Vector3(-104.2,4.86,25.86),Vector3(-115.3,2.24,26.8)]:
		var work := OmniLight3D.new()
		work.position = pos-BOARD
		work.light_color = Color("ffce96") if pos.x<-108 else Color("b2d1ff")
		work.light_energy = 5.7
		work.omni_range = 8
		work.omni_attenuation = 0.62
		work.distance_fade_enabled = true
		work.distance_fade_begin = 22
		work.distance_fade_length = 8
		add_child(work)
	if not _fit_model():
		_fallback_model()
	_build_stairs()


func _fit_model() -> bool:
	var model := WorldArt.instance("evac_bomber", "Courier")
	if model == null:
		return false
	for part in ["Airframe", "Cabin", "Door", "PropL", "PropR", "CloseTrim"]:
		if not WorldArt.part(model, part) is MeshInstance3D:
			model.free()
			return false
	plane.add_child(model)
	hatch = WorldArt.part(model, "Door")
	hatch_closed = hatch.position
	props.append(WorldArt.part(model, "PropL"))
	props.append(WorldArt.part(model, "PropR"))
	cabin = WorldArt.part(model, "Cabin") as MeshInstance3D
	cabin.visibility_range_end = 16
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin.hide()
	var trim := WorldArt.part(model, "CloseTrim") as MeshInstance3D
	trim.visibility_range_end = 32
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Props.stencil(plane, Vector3(-.921, 3.18, 2.77), 90, "07", 52)
	return true


func _fallback_model() -> void:
	var shell := Props.group(plane,"Airframe",Vector3.ZERO)
	# Elliptical cabin, armoured cowling, greenhouse and paired fins.
	Props.ball(shell,Vector3(0,3.15,-0.25),Vector3(1.94,2.08,12.52),"olive_steel")
	Props.ball(shell,Vector3(0,2.79,0.14),Vector3(1.84,1.41,11.19),"machine_grey")
	Props.ball(shell,Vector3(0,3.85,3.28),Vector3(1.54,1.47,3.32),"window_dark")
	for i in 6:
		var z := 2.06+i*0.46
		var width := 0.72*sqrt(maxf(0.05,1.0-pow((z-3.28)/1.66,2)))
		for j in 8:
			var a := PI*j/8
			var b := PI*(j+1)/8
			Props.strut(shell, Vector3(width*1.12*cos(a),3.85+width*1.09*sin(a),z),Vector3(width*1.12*cos(b),3.85+width*1.09*sin(b),z),0.049,"olive_steel")
	for side: float in [-1,1]:
		Props.strut(shell,Vector3(0.42*side,4.43,2.38),Vector3(0.48*side,4.51,3.86),0.047,"iron")
		Props.strut(shell,Vector3(0.48*side,4.51,3.86),Vector3(0.32*side,4.09,4.86),0.047,"iron")
		Props.ball(shell,Vector3(0.51*side,3.12,4.74),Vector3(0.29,0.43,0.56),"glass_pale")
		for n in 7:
			var z := 1.85-0.66*n
			var x := side*0.958*sqrt(1-pow((z+0.25)/6.26,2))
			Props.cyl(shell,Vector3(x,3.31,z),0.187,0.08,"iron",Vector3(0,0,90))
			Props.cyl(shell,Vector3(x+side*0.046,3.31,z),0.139,0.04,"glass_amber",Vector3(0,0,90))
		# The outer panel narrows towards a raised rounded wing tip.
		Props.ball(shell,Vector3(3.64*side,3.93,1.39),Vector3(8.65,0.59,2.76),"olive_steel").rotation.z = side*0.057
		Props.obox(shell,Vector3(2.65*side,3.82,1.21),Vector3(4.24,0.29,2.31),"olive_steel",Vector3(0,-side*5,side*3))
		Props.ball(shell,Vector3(7.74*side,4.15,1.63),Vector3(0.43,0.17,0.71),"red_paint" if side<0 else "enamel_green")
		for stripe: float in [4.85,5.17]:
			Props.obox(shell,Vector3(stripe*side,4.05,1.42),Vector3(0.17,0.44,2.35),"paint_cream",Vector3(0,0,side*3))
		Props.ball(shell,Vector3(1.25*side,3.37,-5.12),Vector3(3.34,0.23,1.43),"olive_steel")
		Props.ball(shell,Vector3(2.06*side,3.88,-5.21),Vector3(0.17,2.27,1.35),"olive_steel")
		Props.obox(shell,Vector3(2.06*side,4.36,-5.21),Vector3(0.19,0.235,1.18),"yellow_paint")
		var x := 1.95*side
		Props.ball(shell,Vector3(x,3.4,1.58),Vector3(1.25,1.39,3.65),"olive_steel")
		for z: float in [2.27,2.5,2.7,2.9]:
			Props.cyl(shell,Vector3(x,3.44,z),0.632,0.18,"iron" if z<2.8 else "yellow_paint",Vector3(90,0,0))
		Props.cyl(shell,Vector3(x,3.44,3.0),0.57,0.13,"char",Vector3(90,0,0))
		var hub := Props.group(plane,"Prop",Vector3(x,3.44,3.2))
		props.append(hub)
		for i in 3:
			var blade := Props.group(hub,"Blade",Vector3.ZERO)
			blade.rotation.z = i*TAU/3
			Props.ball(blade,Vector3(0,0.69,0),Vector3(0.195,1.18,0.082),"char")
			Props.obox(blade,Vector3(0,1.196,0),Vector3(0.103,0.102,0.056),"yellow_paint")
		Props.ball(hub,Vector3(0,0,0.09),Vector3(0.51,0.51,0.78),"red_paint")
		Props.bake(hub)
		Props.cyl(shell,Vector3(x,0.5,1.78),0.475,0.38,"rubber",Vector3(0,0,90))
		Props.cyl(shell,Vector3(x,0.5,1.78),0.25,0.408,"iron",Vector3(0,0,90))
		Props.pipe(shell,Vector3(x,0.5,1.78),Vector3(x,3.1,1.78),0.093,"iron")
		Props.strut(shell,Vector3(x,0.93,1.78),Vector3(x,3,0.68),0.086,"steel")
	Props.pipe(shell,Vector3(0,0.24,-4.95),Vector3(0,2.97,-4.95),0.086,"iron")
	Props.cyl(shell,Vector3(0,0.27,-4.95),0.235,0.33,"rubber",Vector3(0,0,90))
	Props.stencil(shell,Vector3(-0.83,3.26,2.7),90,"07",52)
	Props.bake(shell)
	hatch = Props.group(plane,"Door",Vector3(0.74,3.81,3.65))
	Props.obox(hatch,Vector3(0,-0.66,0),Vector3(0.12,1.32,0.98),"olive_steel")
	Props.obox(hatch,Vector3(0.09,-0.82,0.27),Vector3(0.09,0.069,0.24),"brass")
	Props.bake(hatch)


func _build_stairs() -> void:
	staircase = Props.group(plane,"Boarding",Vector3.ZERO)
	if cabin == null:
		Props.obox(staircase,Vector3(0.747,3.14,3.65),Vector3(0.08,1.32,0.98),"char")
	else:
		Props.obox(staircase,Vector3(.99,2.414,3.54),Vector3(.76,.096,.68),"steel_grate")
		Props.obox(staircase,Vector3(1.356,2.462,3.54),Vector3(.037,.014,.68),"yellow_paint")
	for i in 10:
		Props.obox(staircase,Vector3(0.88,0.10+i*0.255,5.84-i*0.228),Vector3(0.87,0.094,0.23),"fl_grate")
		Props.obox(staircase,Vector3(.88,.143+i*.255,5.944-i*.228),Vector3(.86,.015,.042),"yellow_paint")
	for x: float in [0.46,1.3]:
		Props.strut(staircase,Vector3(x,0.05,5.99),Vector3(x,2.43,3.69),0.078,"iron")
		Props.strut(staircase,Vector3(x,0.86,5.99),Vector3(x,3.24,3.69),0.054,"yellow_paint")
		for k in 4:
			var p := Vector3(x,0.07+0.78*k,5.98-0.75*k)
			Props.strut(staircase,p,p+Vector3.UP*0.78,0.042,"iron")
	Props.bake(staircase)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(.12,3.81,3.14) if cabin != null else Vector3(.88,2.33,4.97)
	lamp.light_color = Color("ffd2a1")
	lamp.light_energy = 2.65
	lamp.omni_range = 3.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 12.0
	lamp.distance_fade_length = 4.0
	staircase.add_child(lamp)
	staircase.visible = false
	sign_text = Interactable.add_label(self,"EVAC   /   ON STANDBY",Vector3(0,1.86,0.52),32,Color("ffce88"))
	sign_text.rotation.y = 0
	sign_text.visibility_range_end = 14


func _boarding_pose(open: bool) -> void:
	staircase.visible = open
	if cabin != null:
		# Slide the curved panel aft to keep the boarding camera clear.
		hatch.position = hatch_closed + Vector3(.15, 0, -1.255) if open else hatch_closed
		cabin.visible = open
	else:
		hatch.rotation.z = PI*0.57 if open else 0.0


func unlock() -> void:
	if ready_to_leave:
		return
	ready_to_leave = true
	_boarding_pose(true)
	sign_text.text = "BOARD   /   EVAC"
	sign_text.modulate = Color("b9ffd5")
	Minimap.add_marker({"pos":BOARD,"kind":"exfil","label":"Bomber  /  Hangar 02","color":Color("86ecaf"),"owner":0,"target":"any"})


func can_interact(p: Player) -> bool:
	return ready_to_leave and not departing and p!=null and p.is_alive() and not p.is_bot and not p.spectating and p.carry==null and GameState.phase==GameState.Phase.PLAYING


func get_prompt(p: Player) -> String:
	if not ready_to_leave:
		return "Evacuation only   /   Crossroads Inn still standing"
	if not can_interact(p):
		return ""
	var count := int(GameState.flags.get(&"evac_count",0))
	return "Hold [%s]   Board bomber and exfil   /   %d of %d" % [prompt_key(&"interact"),count,needed().size()]


func hold_time(_p: Player) -> float:
	return 1.25


func needed() -> Array[int]:
	var ids: Array[int] = []
	for pid: int in GameState.human_ids():
		var member: Player = map.players.get(pid)
		if member!=null and member.is_alive() and not member.spectating:
			ids.append(pid)
	return ids


func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p) or p.global_position.distance_to(BOARD)>3.25 or not GameState.has_flag(RUIN):
		return
	votes[p.player_id] = true
	_check_boarding()


func _check_boarding() -> void:
	var party := needed()
	for pid: int in votes.keys():
		if not party.has(pid) or map.players[pid].global_position.distance_to(BOARD)>4.2:
			votes.erase(pid)
	if int(GameState.flags.get(&"evac_count",0)) != votes.size():
		GameState.set_flag(&"evac_count",votes.size())
	if votes.is_empty() or party.size()!=votes.size() or departing or GameState.phase!=GameState.Phase.PLAYING:
		return
	var beacon := map.get_node_or_null("ExfilPoint") as ExfilPoint
	if beacon!=null and beacon.state>=ExfilPoint.State.DEPARTING:
		return
	if not map.claim_departure(self):
		return
	var carry := {}
	if Campaign.active and beacon!=null:
		beacon.state = ExfilPoint.State.DEPARTING
		carry = Campaign.snapshot(map,beacon.target_id(),str(beacon.cfg.get("cutscene","")))
	ProfileSave.note_exfil(map.players.values().all(func(p: Player) -> bool: return p.is_companion or p.is_alive()))
	RoundManager.stop()
	map.director.kill_all(true)
	Net.mirror(self,&"_takeoff",[carry])
	_takeoff(carry)


func _process(delta: float) -> void:
	if departing:
		for prop in props:
			prop.rotation.z += 19.0*delta
	elif not votes.is_empty() and Net.is_authority():
		vote_tick -= delta
		if vote_tick<=0:
			vote_tick = 0.2
			_check_boarding()


func _takeoff(payload: Dictionary) -> void:
	if departing:
		return
	if not Net.is_authority():
		map.claim_departure(self)
	departing = true
	protected_before = GameState.god_mode
	input_before = GameState.input_blocked
	for bot in get_tree().get_nodes_in_group(&"bots"):
		var brain := bot.get_node_or_null("Brain")
		if brain!=null:
			brain.set_physics_process(false)
	GameState.god_mode = true
	GameState.input_blocked = true
	ProfileSave.note_map_exfil(str(map.map_id))
	if not payload.is_empty():
		Campaign.carry = payload
		var target := StringName(payload.to)
		ProfileSave.unlock_map(target)
		Campaign.preload_next(target)
	map.hud.show_banner("ALL ABOARD   /   HANGAR 02",2.2)
	engines = AudioDirector.make_loop_2d("c47_engines",self,-6)
	if engines!=null:
		engines.play()
	var camera := Camera3D.new()
	map.add_child(camera)
	_boarding_view(0.0, camera)
	camera.make_current()
	var t := create_tween()
	t.tween_method(_boarding_view.bind(camera),0.0,1.0,1.85).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_runway.bind(camera))
	t.tween_method(_fly.bind(camera),0.0,1.0,5.2)
	t.tween_callback(_finish.bind(payload))


func _boarding_view(k: float, camera: Camera3D) -> void:
	# At the head of the stairs the camera turns through the cutout, ending
	# inside the open hatch before the cut to the exterior. Same travel time.
	if cabin != null:
		var finish := smoothstep(.56, 1.0, k)
		camera.global_position = BOARD + Vector3(.195 - .46 * smoothstep(.82, 1.0, k), 1.5 + 1.65 * k, 2.8 - 2.99 * k)
		camera.look_at(BOARD + Vector3(lerpf(.085, -.97, finish), 3.12, lerpf(-.24, -1.72, finish)))
	else:
		camera.global_position = BOARD + Vector3(.05, 1.5 + 1.65*k, 2.8 - 2.6*k)
		camera.look_at(BOARD + Vector3(.01, 3.12, -.24))


func _runway(camera: Camera3D) -> void:
	sign_text.hide()
	_boarding_pose(false)
	plane.global_rotation.y = -PI/2
	# Reflected runway lights pick out the cabin against the dark tree line.
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4.6,5.8,1.7)
	fill.light_color = Color("bcdcff")
	fill.omni_range = 11.0
	fill.omni_attenuation = 0.63
	fill.light_energy = 5.8
	plane.add_child(fill)
	for x: float in [-7.76,7.76]:
		Props.ball(plane,Vector3(x,4.23,1.67),Vector3(0.19,0.10,0.19),"bulb_warm")
	_fly(0.0,camera)
	plane.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	map.hud.show_banner("CROSSROADS   /   EVACUATED",4.2)


func _fly(k: float,camera: Camera3D) -> void:
	var p := Vector3(-81.0-163.0*k*k,0.0,66.0)
	var lift := maxf(0.0,k-0.49)
	p.y = 70*lift*lift
	plane.global_position = p
	plane.global_basis = Basis(Vector3.UP,-PI/2)*Basis(Vector3.RIGHT,-0.29*smoothstep(0.43,0.86,k))
	# Stay inside the cleared runway lane. South of it the pine canopy
	# between the plane and the old camera obscured the rotation.
	camera.global_position = p+Vector3(-10.0+23*k,6.3+2.9*k,-10.85)
	camera.look_at(p+Vector3.UP*3.58)


func release_controls() -> void:
	if departing:
		if is_instance_valid(engines):
			engines.stop()
		GameState.god_mode = protected_before
		GameState.input_blocked = input_before


func _exit_tree() -> void:
	release_controls()


func _finish(payload: Dictionary) -> void:
	if not Net.is_authority():
		return
	if not payload.is_empty():
		Campaign.travel(payload,get_tree())
	else:
		GameState.stats["evacuated"] = true
		map._game_over()
