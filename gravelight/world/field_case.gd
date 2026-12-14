extends Interactable
## Local lid state follows each survivor's own claim in the shared snapshot.
const SPOTS := [
	["Crew",Vector3(-82.57,0.71,18.15),90,275,"resupply"],
	["Dispatch",Vector3(-119.37,0.89,25.3),0,525,"payroll"],
	["Watch",Vector3(89.94,1.02,28.62),-90,250,"resupply"],
	["Archive",Vector3(117.68,1.05,24.54),0,450,"payroll"],
	["Crypt",Vector3(20.07,-3.2,-51.12),0,350,"relics"],
	["Stores",Vector3(24.12,-3.2,-15.43),-90,300,"resupply"],
	["Cache",Vector3(27.42,-9.09,20.94),180,800,"resupply"],
	["Survey",Vector3(16.14,-17.97,7.06),0,375,"payroll"]
]
var info: Array
var lid: Node3D
var contents: Node3D
var glow: OmniLight3D
var owner_id := 1
var claimed := false


static func populate(map: MapRoot) -> void:
	for spec: Array in SPOTS:
		var box := new()
		box.name = "Case_"+str(spec[0])
		box.info = spec
		box.owner_id = map.player.player_id
		box.position = spec[1]
		box.rotation_degrees.y = spec[2]
		map.add_child(box)


func _ready() -> void:
	interact_size = Vector3(0.92,0.72,0.65)
	interact_offset = Vector3(0,0.29,0)
	super._ready()
	GLBus.flag_changed.connect(_flag)
	if GameState.has_flag(key(owner_id)):
		_open(false)


func build_greybox() -> void:
	var base := Props.group(self,"Visual",Vector3.ZERO)
	if info[0]=="Crew":
		Props.obox(base,Vector3(0,-0.04,-0.04),Vector3(1.04,0.08,0.59),"planks")
		for x: float in [-0.4,0.4]:
			Props.strut(base,Vector3(x,-0.53,-0.35),Vector3(x,-0.08,0.19),0.061,"iron")
	var paint := "furniture" if info[4]=="relics" else "enamel_green"
	Props.obox(base,Vector3(0,0.142,0),Vector3(0.78,0.284,0.451),paint)
	Props.obox(base,Vector3(0,0.284,0),Vector3(0.69,0.01,0.36),"char")
	Props.obox(base,Vector3(0,0.15,0.237),Vector3(0.39,0.131,0.024),"paint_cream")
	Props.stencil(base,Vector3(0,0.15,0.254),180,"%s" % str(info[4]).to_upper(),19,Color("292116"),0.0031)
	lid = Props.group(self,"Lid",Vector3(0,0.288,-0.235))
	Props.obox(lid,Vector3(0,0.055,0.235),Vector3(0.813,0.11,0.468),paint)
	for x: float in [-0.293,0.293]:
		Props.obox(base,Vector3(x,0.138,0),Vector3(0.061,0.276,0.463),"leather")
		Props.obox(lid,Vector3(x,0.059,0.235),Vector3(0.063,0.121,0.479),"leather")
		Props.obox(lid,Vector3(x,-0.004,0.476),Vector3(0.081,0.109,0.023),"brass")
	Props.obox(lid,Vector3(0,0.122,0.235),Vector3(0.39,0.024,0.055),"brass")
	contents = Props.group(self,"Reward",Vector3.ZERO)
	for i in 5:
		Props.obox(contents,Vector3(-0.24+0.12*i,0.322,0.017*sin(i)),Vector3(0.107,0.05,0.22),"paper_old" if i%2 else "brass")
	Props.obox(contents,Vector3(0,0.33,0.244),Vector3(0.23,0.031,0.014),"bulb_warm")
	glow = OmniLight3D.new()
	contents.add_child(glow)
	glow.position = Vector3(0,0.59,0.29)
	glow.light_color = Color("ffce7b")
	glow.light_energy = 1.42
	glow.omni_range = 2.55
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 10
	glow.distance_fade_length = 5
	for part: Node3D in [base,lid,contents]:
		Props.bake(part)


func key(pid: int) -> StringName:
	return StringName("loot_%s_%d" % [info[0],pid])


func can_interact(p: Player) -> bool:
	return p != null and p.is_alive() and not p.spectating and p.carry==null and not GameState.has_flag(key(p.player_id)) and (info[0]!="Cache" or GameState.has_flag(&"deep_cache"))


func get_prompt(p: Player) -> String:
	if not can_interact(p):
		return ""
	return "Hold [%s]   Search %s   /   %d Scrip%s" % [prompt_key(&"interact"),info[0],info[3]," + ammo" if info[4]=="resupply" else ""]


func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p) or p.global_position.distance_to(global_position)>3.15:
		return
	var eye := p.global_position+Vector3.UP*1.35
	var query := PhysicsRayQueryParameters3D.create(eye,global_position+Vector3.UP*0.29,1 | (1<<8))
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	GameState.set_flag(key(p.player_id))
	Economy.grant_raw(p.player_id,int(info[3]))
	if info[4]=="resupply" and p.weapons.current()!=null:
		p.weapons.refill_weapon(p.weapons.current().base_id())


func _flag(flag: StringName, value: Variant) -> void:
	if flag==key(owner_id) and bool(value) and not claimed:
		_open(true)


func _open(animate: bool) -> void:
	claimed = true
	area.collision_layer = 0
	contents.visible = false
	if animate:
		AudioDirector.play_3d("buy",global_position,-4)
		create_tween().tween_property(lid,"rotation:x",-1.46,0.39).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		lid.rotation.x = -1.46
