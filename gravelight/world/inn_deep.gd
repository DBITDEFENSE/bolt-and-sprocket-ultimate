extends Node3D
## All entrances lead into the same match. No scene changes or edits to the Inn bake.
const Generator = preload("res://gravelight/tools_src/gen_map00_deep.gd")
const Passage = preload("res://gravelight/world/deep_passage.gd")
const Device = preload("res://gravelight/world/deep_device.gd")
# Upper and lower landings, Scrip, target, seconds on the line.
const ROUTES := {
	"well": [Vector3(10,0,40.35),Vector3(10,-10,42),1000,"the rope well",6.5],
	"ossuary": [Vector3(28,-3.2,-46.8),Vector3(26,-10,-46),1000,"the ossuary",4.0],
	"arch": [Vector3(1.1,-3.2,10),Vector3(1,-10,10),0,"the west arch",3.4],
	"lift": [Vector3(0,-10,20),Vector3(0,-19,20),1250,"the lift cage",5.5],
	"winze": [Vector3(26,-19,10),Vector3(26,-27,10),0,"the last shaft",4.0]
}
var map: MapRoot
var gen := Generator.new()
var paths := {}
var climbs := {}
var followers := {}
var follow_range: float
var beds: Array
var pulse := 0.0
var ambience := 0.0
var bed := 0
var local_lamp: OmniLight3D
var gate: BuyDoor
const Wall := preload("res://gravelight/world/blast_wall.gd")
var walls := {}
var taught := false
var toast: Label
var veil: ColorRect
var hide_toast: Tween
var remote_last := {}
## Bots sent to a wall's charge crate (pid -> wall), and the last blast that shook the lamps.
var errands := {}
var shock_at := Vector3.ZERO
var shock_until := 0.0

func _ready() -> void:
	map = get_parent() as MapRoot
	gate = map.get_node("Gameplay/Door_Krypta") as BuyDoor
	gen.generate(self)
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0.3,0.2,0.14,0)
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast = Label.new()
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size",23)
	toast.add_theme_constant_override("outline_size",6)
	toast.add_theme_color_override("font_outline_color",Color.BLACK)
	layer.add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.position.y = 116
	for spec: Dictionary in GLData.load_json("res://data/gravelight/map00.json").blast_walls:
		var wall := Wall.new()
		wall.setup(self,spec)
		walls[spec.id] = wall
	follow_range = float(GLData.load_json("res://data/gravelight/ai/player_bot.json").deep_board_m)
	beds = GLData.load_json("res://data/gravelight/map00_ambience.json").deep
	for k: String in ROUTES:
		build_route(k,ROUTES[k])
	var ammo := AmmoBox.new()
	ammo.name = "TallyAmmo"
	ammo.box_name = "Tally Room"
	ammo.position = Vector3(1.8,-10,21.2)
	add_child(ammo)
	device("deep_light","Restore mine power",Vector3(2,-19,6.6))
	device("deep_record","Read the surveyor's last page",Vector3(26,-27,8))
	Props.obox(self,Vector3(2,-17.7,6.53),Vector3(0.81,1.12,0.41),"iron")
	Props.obox(self,Vector3(2,-17.5,6.92),Vector3(0.14,0.62,0.18),"beam",Vector3(33,0,0))
	inscription("PUMP  /  POWER",Vector3(2,-16.76,6.89))
	inscription("19 XII   We stopped the pump.\nI still heard it breathing.\nI cut a root. It bled salt.",Vector3(26,-25.55,8.5))
	inscription("Lower survey  ↓   Break the east seal.",Vector3(16,-17.55,6.64))
	inscription("WELL   ↓",Vector3(10,1.25,40.95)).rotation.y = PI
	inscription("OSSUARY   ↓",Vector3(28,-1.66,-46.8)).rotation.y = -PI/2
	local_lamp = OmniLight3D.new()
	local_lamp.light_color = Color("9db4c4")
	local_lamp.omni_range = 6.7
	local_lamp.light_energy = 1.3
	local_lamp.visible = false
	add_child(local_lamp)
	map.player.set_meta(&"deep",self)
	for p: Player in map.players.values():
		p.set_meta(&"deep",self)
	add_to_group(&"inn_deep")

func inscription(words: String, at: Vector3) -> Label3D:
	var l := Interactable.add_label(self,words,at,35)
	l.rotation.y = 0
	l.double_sided = true
	return l

func device(id: String, title: String, pos: Vector3) -> Node3D:
	var use := Device.new()
	use.deep = self
	use.key = id
	use.title = title
	use.name = id
	use.position = pos
	add_child(use)
	return use

func permitted(k: String) -> bool:
	return k != "ossuary" or (gate != null and gate.is_open and not gate.boss_locked)

func available(k: String) -> bool:
	return permitted(k) and GameState.has_flag(StringName("deep_"+k))

func build_route(k: String, row: Array) -> void:
	var hi: Vector3 = row[0]
	var lo: Vector3 = row[1]
	var link := NavigationLink3D.new()
	link.start_position = lo
	link.end_position = hi
	link.bidirectional = true
	link.enabled = false
	link.navigation_layers = ClimbLink.climb_bit(1)
	link.set_meta(ClimbLink.META,true)
	add_child(link)
	climbs[k] = link
	var ladder := Node3D.new()
	ladder.position = lo
	add_child(ladder)
	var height := hi.y-lo.y
	for x in [-0.36,0.36]:
		Props.pipe(ladder,Vector3(x,0,0.47),Vector3(x,height,0.47),0.038,"beam")
	for i in int(height/0.31):
		Props.obox(ladder,Vector3(0,0.2+i*0.31,0.47),Vector3(0.87,0.07,0.08),"planks")
	if k=="lift":
		for x in [-0.82,0.82]:
			for z in [-0.83,0.83]:
				Props.pipe(ladder,Vector3(x,0,z),Vector3(x,height+2.7,z),0.066)
		for y in [0.0,height]:
			Props.obox(ladder,Vector3(0,y+2.54,0),Vector3(1.83,0.13,1.83),"iron")
			Props.cyl(ladder,Vector3(-0.86,y+1.2,-0.4),0.31,0.43,"iron",Vector3(0,0,90))
	Props.bake(ladder)
	for down: bool in [true,false]:
		var passage := Passage.new()
		passage.route = k
		passage.price = row[2]
		passage.target = row[3]
		passage.deep = self
		passage.climb_s = row[4]
		passage.down = down
		passage.line = Vector2(lo.x,lo.z)
		passage.face_deg = 180
		passage.position = hi if down else lo
		passage.to_pos = lo if down else hi
		passage.name = k + ("_down" if down else "_up")
		paths[passage.name] = passage
		add_child(passage)

func trip(passage: LadderClimb,p: Player) -> void:
	var y := passage.to_pos.y
	if y < -6:
		GameState.open_zone(Generator.zone(y))
	if not p.is_bot:
		for bot: Player in map.players.values():
			if bot.is_bot and not bot.downed and not bot.is_companion and absf(bot.global_position.y-p.global_position.y)<3.5:
				followers[bot.player_id] = passage

func bot_step(p: Player,loco: BotLocomotion) -> bool:
	if errands.has(p.player_id):
		var wall: Node3D = errands[p.player_id]
		if wall.opened or p.downed or wall.crate == null:
			errands.erase(p.player_id)
			return false
		if p.global_position.distance_to(wall.crate.global_position) < 2.2:
			loco.stop()
			wall.buy(p)
			errands.erase(p.player_id)
			wall.asked = wall.opened   # could not pay: a later wait asks again
		else:
			loco.move_to(wall.crate.global_position,0.93,1.2)
		return true
	if not followers.has(p.player_id):
		return false
	var dest: LadderClimb = followers[p.player_id]
	if not dest._open() or p.downed:
		followers.erase(p.player_id)
		return false
	if p.global_position.distance_to(dest.global_position)<follow_range:
		if dest.can_interact(p):
			dest.interact(p)
			followers.erase(p.player_id)
		loco.stop()
	else:
		loco.move_to(dest.global_position,0.93,0.55)
	return true

func _process(delta: float) -> void:
	pulse -= delta
	var at := map.player.global_position
	if local_lamp.visible:
		local_lamp.position = at + Vector3.UP*1.52
	if pulse > 0:
		return
	pulse = 0.15
	for wall: Node in walls.values():
		wall.update(map.player,pulse)
	for k: String in climbs:
		var link: NavigationLink3D = climbs[k]
		if link.enabled != available(k):
			link.enabled = available(k)
	var lit := GameState.has_flag(&"deep_light")
	local_lamp.visible = at.y < -5.2
	for centre: Vector3 in gen.groups:
		var cell: Node3D = gen.groups[centre]
		cell.visible = absf(centre.y-at.y)<5 and centre.distance_squared_to(at)<625
	var shaking := Time.get_ticks_msec()*0.001 < shock_until
	for lamp in gen.lamps:
		if lamp.is_visible_in_tree():
			lamp.light_energy = 3.8 if lit else 0.42
			if shaking and lamp.global_position.distance_to(shock_at) < 16:
				lamp.light_energy *= randf_range(0.15,1.1)
	if at.y < -6:
		if wet(at) and map.player.horizontal_speed() > 1 and not map.player.has_meta(&"deep_splash"):
			AudioDirector.play_3d("water_splash",at)
			map.player.set_meta(&"deep_splash",true)
			if Net.is_authority():
				for z: Zombie in map.director.active_zombies():
					if z.global_position.distance_to(at)<11:
						z.target = map.player
		elif not wet(at):
			map.player.remove_meta(&"deep_splash")
		ambience -= pulse
		if ambience<=0:
			AudioDirector.play_3d(beds[bed%beds.size()],at+Vector3(2.4,1,-2),-6)
			ambience = 4.2
			bed += 1

static func wet(pos: Vector3) -> bool:
	return absf(pos.y+10)<0.55 and pos.x>7.6 and pos.x<13.85 and absf(pos.z-18)<3.85

## Extend only this match's map. Keep all legacy POI and connector indices intact.
func floor_plan(base: MapData) -> MapData:
	var md := MapData.from_dict(base.to_dict())
	md.floors[0].y_min = -6.5
	for row: Array in [["Galleries",-10,-14,-6.5],["Workings",-19,-23,-14],["Bottom",-27,-32,-23]]:
		var idx := md.floors.size()
		md.floors.append({"index":idx,"id":row[0],"name":"−%d  %s" % [idx-base.floors.size()+2,row[0]],"rects":[],
			"y_min":row[2],"y_max":row[3],"base_y":row[1],"cut":row[1]+2,"image":""})
		var img := Image.create(md.image_size.x,md.image_size.y,false,Image.FORMAT_RGBA8)
		img.fill(Color("211f1b"))
		for centre: Vector3 in gen.bays:
			if centre.y != row[1]:
				continue
			var px := Vector2i(md.world_to_pixel(centre))
			for dir in [Vector3.RIGHT,Vector3.BACK]:
				if gen.bays.has(centre+dir*8):
					var end := Vector2i(md.world_to_pixel(centre+dir*8))
					img.fill_rect(Rect2i(px-Vector2i(5,5),end-px+Vector2i(10,10)),Color("ac966e"))
			img.fill_rect(Rect2i(px-Vector2i(12,12),Vector2i(24,24)),Color("c9b590"))
		md._textures[idx] = ImageTexture.create_from_image(img)
	for k: String in ROUTES:
		var a: Vector3 = ROUTES[k][1]
		var b: Vector3 = ROUTES[k][0]
		md.connectors.append({"kind":"lift" if k=="lift" else "ladder","a":a,"b":b,"floor_a":md.floor_at(a),"floor_b":md.floor_at(b)})
	return md

func say(words: String) -> void:
	toast.text = words
	toast.modulate.a = 1
	toast.size = toast.get_minimum_size()
	toast.position.x = (get_viewport().get_visible_rect().size.x-toast.size.x)/2
	if hide_toast!=null:
		hide_toast.kill()
	hide_toast = create_tween()
	hide_toast.tween_interval(2.35)
	hide_toast.tween_property(toast,"modulate:a",0.0,0.6)

## A blast or a cave-in: the lamps near it gutter for `seconds`.
func shock(at: Vector3, seconds: float) -> void:
	shock_at = at
	shock_until = Time.get_ticks_msec()*0.001 + seconds

func dust_screen() -> void:
	veil.color.a = 0.44
	create_tween().tween_property(veil,"color:a",0.0,1.4)

func blast(pid: int,pos: Vector3,kind: String,damage: float,radius: float) -> void:
	if Net.is_client():
		if Net.session!=null:
			Net.session.request_call(self,&"net_by_deep_blast",[pos,kind])
		return
	for wall: Node3D in walls.values():
		var dist := pos.distance_to(wall.global_position)
		if not wall.opened and dist < minf(radius,4.8):
			var q := PhysicsRayQueryParameters3D.create(pos,wall.global_position,1)
			var result := get_world_3d().direct_space_state.intersect_ray(q)
			if result.is_empty() or result.collider==wall.body:
				wall.hit(kind,damage*lerpf(1.0,0.3,dist/radius),pid)

func net_callable() -> Array:
	return ["net_by_deep_blast"]

func net_by_deep_blast(pid: int,pos: Vector3,kind: String) -> void:
	var p: Player = map.players.get(pid)
	if not Net.is_authority() or p==null or not pos.is_finite() or p.global_position.distance_to(pos)>24 or kind=="charge":
		return
	var now := Time.get_ticks_msec()
	if now-int(remote_last.get(pid,-1000))<180:
		return
	remote_last[pid] = now
	var f: Dictionary = GLData.table("weapons").lethal.frag
	var cfg: Dictionary = GLData.table("weapons").weapons.get(kind,{})
	var proj: Dictionary = cfg.get("projectile",{})
	var mult := PerkManager.explosive_mults(pid)
	blast(pid,pos,kind,float(proj.get("splash",f.damage))*mult.x,float(proj.get("radius",f.radius))*mult.y)
