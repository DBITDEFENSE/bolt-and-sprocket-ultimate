extends Interactable
## One authoritative destination per flight. Scheduled launches retain their
## normal interception and dust rules. Only a directed flight can change the inn.
const Chart := preload("res://gravelight/world/rocket/strike_chart.gd")
const Ruins := preload("res://gravelight/world/rocket/inn_ruins.gd")
const Bomber := preload("res://gravelight/world/airfield/evac_bomber.gd")
const SEAT := Vector3(116.62,0,27.04)
const ROUTE := ["Door_Front","Door_Gate","Door_Stable","Door_Yard","Door_Cellar","Door_OldCellar","Door_Airfield","Door_Hangar2"]
var map: MapRoot
var launch: RocketLaunch
var bomber: Bomber
var chart: Chart
var status: Label3D
var feed: SubViewport
var refresh := 0.0
var destroyed := false
var bunker_marker := -1
var marker := -1
var falling: Node3D
var remaining := -1.0
var landing := Vector3.ZERO
var who := 0
var destination_map := Chart.HOME
var scars: Array[Node3D] = []


func _ready() -> void:
	map = get_parent() as MapRoot
	launch = RocketLaunch.attach(map)
	bomber = map.get_node("EvacBomber")
	position = SEAT
	interact_size = Vector3(1.42,1.06,0.54)
	interact_offset = Vector3(0,1.13,0)
	super._ready()
	launch.directed_arrival.connect(_incoming)
	launch.directed_cancelled.connect(_cancelled)
	GLBus.flag_changed.connect(_flag)
	GLBus.zone_opened.connect(_zone_opened)
	if GameState.is_zone_open(&"STELLUNG"):
		_zone_opened(&"STELLUNG")
	if GameState.has_flag(Bomber.RUIN):
		_ruin.call_deferred()


func _zone_opened(id: StringName) -> void:
	if id == &"STELLUNG" and bunker_marker == -1:
		bunker_marker = Minimap.add_marker({"pos":SEAT,"kind":"note","label":"Launch Control","color":Color("ffcc75"),"owner":0,"target":"any"})


func build_greybox() -> void:
	var body := Props.group(self,"Visual",Vector3(0,0,-0.72))
	for x: float in [-0.66,0.66]:
		Props.obox(body,Vector3(x,1.93,0.9),Vector3(0.055,0.078,0.85),"iron")
	var light := OmniLight3D.new()
	light.position = Vector3(-0.51,1.82,-0.84)
	light.light_color = Color("ffce84")
	light.light_energy = 2.85
	light.omni_range = 4.2
	body.add_child(light)
	Props.obox(body,Vector3(0,1.84,0.48),Vector3(1.82,0.57,0.12),"machine_green")
	Props.obox(body,Vector3(0,1.84,0.41),Vector3(1.72,0.48,0.034),"char")
	status = Props.stencil(body,Vector3(0,1.84,0.37),0,"LAUNCH  CONTROL",34,Color("ffda8b"))
	for x: float in [-0.77,0.77]:
		Props.ball(body,Vector3(x,1.84,0.36),Vector3.ONE*0.07,"bulb_warm")
	Props.bake(body)


func net_local() -> bool:
	return true


func can_interact(p: Player) -> bool:
	if p==null or p.is_bot or not p.is_alive() or p.spectating or p.carry!=null:
		return false
	if GameState.phase!=GameState.Phase.PLAYING or not GameState.is_zone_open(&"STELLUNG"):
		return false
	if launch.phase!=RocketLaunch.Phase.READY or launch.armed or launch.due or bomber.departing:
		return false
	var at := p.global_position
	return at.distance_to(SEAT)<3.15 and at.x>115.1 and at.z>24.2 and at.z<27.8


func get_prompt(_p: Player) -> String:
	if launch.phase==RocketLaunch.Phase.GONE:
		return "Launch control   /   Awaiting next round"
	if launch.phase!=RocketLaunch.Phase.READY or launch.armed or launch.due:
		return "Launch control   /   In progress"
	return "Hold [%s]   Choose a location   /   Launch control" % prompt_key(&"interact")


func interact(p: Player) -> void:
	if p.is_local and chart==null and can_interact(p) and not GameState.input_blocked:
		chart = Chart.new()
		chart.console = self
		add_child(chart)


func submit(at: Vector2,level: StringName = Chart.HOME) -> void:
	if Net.is_client():
		if Net.session!=null:
			Net.session.request_call(self,&"net_by_select",[at,level])
	else:
		net_by_select(map.player.player_id,at,level)


func net_callable() -> Array:
	return ["net_by_select"]


func net_by_select(pid: int,at: Vector2,level: StringName = Chart.HOME) -> void:
	if not Net.is_authority() or not at.is_finite() or not can_interact(map.players.get(pid)):
		return
	if not Chart.MAPS.has(level) or (level!=Chart.HOME and not Campaign.active):
		return
	var data := MapData.for_map(level)
	if not Chart.on_chart(data, at) or not launch.direct(at,pid):
		return
	destination_map = level
	_mark(at,level)
	Net.mirror(self,&"_mark",[at,level])


func _mark(at: Vector2,level: StringName) -> void:
	_clear_marker()
	if level!=Chart.HOME:
		map.hud.show_banner("INCOMING   /   "+Campaign.display_name(level).to_upper(),4.0)
		return
	marker = Minimap.add_marker({"pos":Vector3(at.x,0,at.y),"kind":"danger","label":"Incoming","color":Color("ff8a62"),"owner":0,"target":"any"})
	var warning := "INN COLLAPSE   /   GET OUTSIDE" if not destroyed and Chart.INN.has_point(at) else "INCOMING   /   CHECK YOUR MAP"
	map.hud.show_banner(warning,5.0)


func _clear_marker() -> void:
	if marker>=0 and MapState.current()!=null:
		MapState.current().remove_marker(marker)
	marker = -1


func _cancelled() -> void:
	_clear_marker()
	Net.mirror(self,&"_clear_marker")


func _incoming(at: Vector2,pid: int) -> void:
	who = pid
	if destination_map!=Chart.HOME:
		# No other map is loaded. Carry the exact position into that chapter.
		var key := "impact_"+String(destination_map)
		GameState.set_flag(StringName(key+"_x"),at.x)
		GameState.set_flag(StringName(key+"_z"),at.y)
		_report(destination_map)
		Net.mirror(self,&"_report",[destination_map])
		destination_map = Chart.HOME
		return
	# Anchor to the topmost surface under the selected map point.
	var p := Vector3(at.x,0,at.y)
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*72,p-Vector3.UP*0.4,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		p = hit.position
	_descend(p)
	Net.mirror(self,&"_descend",[p])


func _report(level: StringName) -> void:
	AudioDirector.play_2d("blast_rumble_far",-3)
	map.hud.show_banner("IMPACT   /   "+Campaign.display_name(level).to_upper(),4.0)


func _descend(at: Vector3) -> void:
	landing = at
	remaining = 3.0
	if DisplayServer.get_name()!="headless":
		falling = V2Model.rocket()
		map.add_child(falling)
		falling.global_rotation.z = PI
		falling.global_position = at+Vector3.UP*132
		Props.smoke(falling,Vector3(0,-0.2,0),0.94,4.5,23)
		if map.player.global_position.distance_to(SEAT)<6.5:
			_monitor(at)
	AudioDirector.play_3d("war_plane_down",at,3)
	map.hud.show_banner("IMPACT   /   3",2.1)


## A short low-resolution camera insert lets the crew see the strike without
## taking control of the main camera or pausing other players in the match.
func _monitor(at: Vector3) -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 9
	add_child(overlay)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111d1b")
	style.border_color = Color("a28958")
	style.set_border_width_all(2)
	style.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel",style)
	var card := VBoxContainer.new()
	frame.add_child(card)
	var caption := Label.new()
	caption.text = "CROSSROADS     /     LIVE"
	caption.modulate = Color("ffce84")
	card.add_child(caption)
	var screen := TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.custom_minimum_size = Vector2(480,270)*clampf(get_viewport().get_visible_rect().size.x/1740,0.62,1.0)
	card.add_child(screen)
	frame.position = Vector2(get_viewport().get_visible_rect().size.x-screen.custom_minimum_size.x-46,92)
	feed = SubViewport.new()
	feed.size = Vector2i(480,270)
	feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	feed.gui_disable_input = true
	overlay.add_child(feed)
	screen.texture = feed.get_texture()
	var cam := Camera3D.new()
	cam.fov = 61
	cam.cull_mask = 1
	feed.add_child(cam)
	var ruin := Chart.INN.has_point(Vector2(at.x,at.z))
	var focus := Vector3(12,6,8) if ruin else at+Vector3.UP*5
	cam.global_position = focus+Vector3(15,15,-23)
	cam.look_at(focus)
	cam.make_current()
	refresh = 0.0
	get_tree().create_timer(10.0).timeout.connect(overlay.queue_free)


func _process(delta: float) -> void:
	if is_instance_valid(feed):
		refresh -= delta
		if refresh<=0:
			refresh = 1.0/15.0
			feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	if remaining<0:
		return
	remaining = maxf(remaining-delta,0)
	if is_instance_valid(falling):
		falling.global_position = landing+Vector3.UP*(13.9+remaining*39)
	if remaining==0:
		remaining = -1.0
		if Net.is_authority() and GameState.phase==GameState.Phase.PLAYING and not bomber.departing:
			_impact()


func _impact() -> void:
	var inn := Chart.INN.has_point(Vector2(landing.x,landing.z))
	_burst(landing,inn)
	Net.mirror(self,&"_burst",[landing,inn])
	if inn and not destroyed:
		for id: String in ROUTE:
			var door := map.get_node_or_null("Gameplay/"+id) as BuyDoor
			if door!=null:
				door.open()
		GameState.set_flag(Bomber.RUIN)
	for z: Zombie in map.director.active_zombies():
		if not is_instance_valid(z) or not z.is_active() or z.global_position.y < -0.4:
			continue
		if (inn and _inside(z.global_position)) or z.global_position.distance_to(landing)<14:
			z.take_damage(maxf(RoundManager.current_health()*4,5000),&"torso",&"v2_launch",who,&"explosive")


func _burst(at: Vector3,inn: bool) -> void:
	_clear_marker()
	if is_instance_valid(falling):
		falling.queue_free()
	remaining = -1.0
	AudioDirector.play_3d("explosion_large",at,9)
	AudioDirector.play_2d("blast_rumble_far",-3)
	ShermanEvent.shake_players(get_tree(),at,1.35,140)
	if DisplayServer.get_name()!="headless":
		Effects.explosion(at,24,"bomb")
		var origin := Vector3(at.x,0,at.z) if inn else at
		preload("res://gravelight/world/rocket/impact_plume.gd").spawn(map,origin,1.46 if inn else 1.0)
		BossFx.burst("smoke",at,get_tree(),3,5)
	if inn:
		AudioDirector.play_3d("a1_collapse",Vector3(12,4,8),6)
		if DisplayServer.get_name()!="headless":
			for i in 6:
				var p := Vector3(4+i%3*8,1.6,3+int(i/3.0)*10)
				get_tree().create_timer(0.08*(i+1)).timeout.connect(_collapse_at.bind(p))
		return
	var scar := build_scar(map,at)
	scars.append(scar)
	if scars.size()>4:
		scars.pop_front().queue_free()
	map.hud.show_banner("IMPACT   /   CROSSROADS",2.0)


static func restore_site(root: MapRoot) -> void:
	var key := "impact_"+String(root.map_id)
	if not GameState.flags.has(key+"_x") or not GameState.flags.has(key+"_z"):
		return
	var at := Vector3(float(GameState.flags[key+"_x"]),0,float(GameState.flags[key+"_z"]))
	var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP*60,at-Vector3.UP*8,1)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		at = hit.position
	build_scar(root,at)
	Minimap.add_marker({"pos":at,"kind":"note","label":"Impact site","color":Color("ffad71"),"owner":0,"target":"any"})


static func build_scar(root: MapRoot,at: Vector3) -> Node3D:
	var scar := Node3D.new()
	scar.name = "Impact"
	scar.position = at
	var ash := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(14.8,14.8)
	ash.mesh = sheet
	var burn := ShaderMaterial.new()
	burn.shader = preload("res://gravelight/world/c47/drag_scar.gdshader")
	burn.set_shader_parameter("ember_patch",true)
	ash.material_override = burn
	ash.position.y = .043
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 47:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var radius := 2.72+absf(sin(i*7.32))*2.86
		var size := (6.2-radius)*(.17+.19*absf(cos(i*11)))
		var shape := Vector3(.63,.41,1.27)*size
		Props.obox(scar,radial*radius,shape,"rock_dark" if i%3 else "char",Vector3(18*sin(i),rad_to_deg(i*2.4),-21))
	Props.bake(scar)
	scar.add_child(ash)
	root.add_child(scar)
	if DisplayServer.get_name()!="headless":
		Props.smoke(scar,Vector3.UP*0.2,1.2,3.5,23)
	return scar


func _collapse_at(p: Vector3) -> void:
	Effects.explosion(p,14,"bomb")
	BossFx.burst("smoke",p,get_tree(),4,6)


func _flag(flag: StringName,value: Variant) -> void:
	if flag==Bomber.RUIN and bool(value):
		_ruin()


static func _inside(p: Vector3) -> bool:
	return p.y>=-0.1 and p.y<15.0 and Rect2(-2.86,-4.2,29.72,20.95).has_point(Vector2(p.x,p.z))


func _silence(piece: Node3D) -> void:
	piece.hide()
	if piece is CollisionObject3D:
		piece.collision_layer = 0
	if piece is ZombieSpawn:
		piece.enabled = false
	for n: CollisionObject3D in piece.find_children("*","CollisionObject3D",true,false):
		n.collision_layer = 0


## Window glows, frost and the hanging sign live outside the baked shell.
## Keep the stair annex and its solid roof, and rescue readable story pages.
func _clear_interior() -> void:
	var papers := 0
	for child: Node in map.get_children():
		if child is SpotLight3D and _inside(child.global_position):
			child.hide()
		elif child is ExtraPerson and _inside(child.spot()):
			child.global_position += Vector3(22.63,0.03,4.26)-child.spot()
			if MapState.current()!=null:
				MapState.current().update_marker(child.marker_id,{"pos":child.spot(),"floor":MapState.current().data.floor_at(child.spot())})
		elif child is StoryProp and _inside(child.global_position):
			child.global_position = Vector3(5.1+papers*1.14,0.082,0.91)
			child.rotation = Vector3(-PI/2 if StoryProp.is_wall_style(child.style) else 0,PI,0)
			papers += 1
	var land := map.get_node_or_null("Landscape")
	if land!=null:
		for piece in land.get_children():
			if piece is MultiMeshInstance3D and piece.multimesh!=null and piece.multimesh.mesh is CylinderMesh:
				# The multimesh bounds may not be available in a headless run.
				if piece.multimesh.instance_count>0 and _inside(piece.multimesh.get_instance_transform(0).origin):
					piece.hide()
	for branch in ["MapAmbience","DustMotes","Landscape/Batches","Landscape/InnSign"]:
		var holder := map.get_node_or_null(branch)
		if holder==null:
			continue
		for part: GeometryInstance3D in holder.find_children("*","GeometryInstance3D",true,false):
			var at := part.global_transform*part.get_aabb().get_center()
			if _inside(at) and at.y>0.4:
				part.hide()
	for area in ["Gameplay","Reactive","Dressing"]:
		for hit: Area3D in map.get_node(area).find_children("*","Area3D",true,false):
			if _inside(hit.global_position) and (str(hit.name).begins_with("DecorHit") or area=="Reactive"):
				hit.collision_layer = 0


## Keep the original spot indices, active reward and any ongoing transaction.
## Both crates face the open lane along the edge of the rubble.
func _salvage() -> void:
	for crate: MysteryCrate in get_tree().get_nodes_in_group(&"crate_spots"):
		if map.is_ancestor_of(crate) and _inside(crate.global_position):
			var upstairs := crate.global_position.y > 2.0
			crate.global_position = Vector3(20.3,0.04,0.97) if upstairs else Vector3(23.05,0.04,12.15)
			crate.reset_physics_interpolation()
			crate.set_sky(-1.0)
	var ms := MapState.current()
	if ms == null:
		return
	ms.refresh_live_pois(["crate_spot"])
	for row: Dictionary in ms.data.pois.duplicate():
		if row.type != "crate_spot" and _inside(ms.poi_world_pos(row)):
			ms.retire_poi(str(row.id))
	Minimap.add_marker({"pos":Vector3(12,0,8),"kind":"note","label":"Inn ruins","color":Color("ffad71"),"owner":0,"target":"any"})


func _ruin() -> void:
	if destroyed:
		return
	destroyed = true
	_clear_interior()
	# Retire the door locally without activating the lost upstairs spawn zone.
	var old_stairs := map.get_node("Gameplay/Door_Upstairs") as BuyDoor
	old_stairs.is_open = true
	old_stairs.remove_from_group(&"doors")
	_silence(old_stairs)
	for piece: Node3D in get_tree().get_nodes_in_group(&"inn_shell"):
		if map.is_ancestor_of(piece):
			_silence(piece)
	# Hide individual placements in mixed library batches, keeping the cellar and yard.
	for item: MultiMeshInstance3D in map.get_node("LibraryProps").find_children("*","MultiMeshInstance3D",true,false):
		var mm := item.multimesh
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			if _inside(item.global_transform*xf.origin):
				xf.origin.y = -160
				mm.set_instance_transform(i,xf)
	for area: String in ["Gameplay","Reactive","Dressing","Lights"]:
		var holder := map.get_node_or_null(area)
		if holder==null:
			continue
		for piece: Node in holder.find_children("*","Node3D",true,false):
			if not (piece is Interactable or piece is ZombieSpawn or piece is GeometryInstance3D or piece is Light3D or piece is PerkSpot):
				continue
			if piece is MysteryCrate or piece.get_parent() is MysteryCrate or piece.find_parent("Crate_*") is MysteryCrate:
				continue
			if piece is LadderClimb or piece is BuyDoor or piece is RocketLaunch or piece.name==&"CellarTrapdoor":
				continue
			var p: Vector3 = piece.global_position
			if _inside(p) and (p!=Vector3.ZERO or piece is Interactable):
				_silence(piece)
	for sp: ZombieSpawn in get_tree().get_nodes_in_group(&"zombie_spawns"):
		var w := sp.window()
		if w!=null and _inside(w.global_position):
			sp.enabled = false
	# Replace either state of the old cellar graph. Future breach swaps must
	# never bring back the upstairs polygons. The field region stays attached.
	var shut := map.get_node("Navigation") as NavigationRegion3D
	var open := map.get_node("NavigationBreachOpen") as NavigationRegion3D
	var mesh := shut.get_meta("ruins_mesh") as NavigationMesh
	shut.navigation_mesh = mesh
	open.navigation_mesh = mesh
	var flak := map.get_node_or_null("FlakLine") as FlakLine
	if flak!=null:
		flak.cut_navmesh()
	Ruins.build(map)
	_salvage()
	for p: Player in map.players.values():
		if _inside(p.global_position) and (p.is_local or p.is_bot) and p.carry==null:
			p.global_position = Vector3(12.0+p.player_id*0.81,0.2,7.83)
			p.velocity = Vector3.ZERO
			p.reset_physics_interpolation()
	if Net.is_authority():
		map.director.add_temp_spawns(&"inn_ruins",[Vector3(5,0,2),Vector3(21,0,13)],&"TAPROOM")
	bomber.unlock()
	map.hud.show_banner("INN DESTROYED   /   BOARD AT HANGAR 02",7.0)
