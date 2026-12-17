extends Node3D
## The wall owns the seal, never the underlying room. GameState flags are carried
## in the ordinary 5 Hz snapshot as well as the first snapshot for late joiners.
var row: Dictionary
var hp: float
var body: StaticBody3D
var crate: Interactable
var mark: Label3D
var placards: Array[Label3D] = []
var opened := false
const HALF := Vector3(1.555,1.475,0.22)
var face: Node3D
var broken_edge: Node3D
var stage := 0
var chips: Array[Array] = []
var waiting := 0.0
var hint := false
var dust: GPUParticles3D
var rain: GPUParticles3D
var draft := 2.0
var asked := false
## The side players meet the wall from (its chalk mark and crate); the far side is what it hides.
var front := -1.0

static func remaining(spec: Dictionary, health: float, kind: String, damage: float, one_frag: bool) -> float:
	if kind not in spec.explosives or damage<=0:
		return health
	if kind=="charge" or (kind=="frag" and one_frag):
		return 0.0
	return maxf(0.0,health-damage)

func setup(deep: Node, spec: Dictionary) -> void:
	row = spec
	front = float(row.get("front",-1))
	name = "Seal_"+str(row.id)
	hp = row.hp
	position = Vector3(row.pos[0],row.pos[1],row.pos[2])
	rotation_degrees.y = row.yaw
	deep.add_child(self)
	body = deep.gen.solid(self,Vector3.ZERO,HALF*2,"")
	face = Props.group(body,"Facing",Vector3.ZERO)
	broken_edge = Props.group(self,"Break",Vector3.ZERO)
	broken_edge.visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 2128
	var mat := "brick_cellar" if row.id=="arch" else "rock_dark"
	Props.obox(body,Vector3.ZERO,Vector3(3.08,2.94,0.24),row.look)
	for j in 7:
		var n := 5 + j%2
		var w := 3.11/n
		for i in n:
			var at := Vector3(-1.555+w*(i+0.5),-1.03+j*0.412,0)
			var size := Vector3(w-0.016,0.402,rng.randf_range(0.38,0.56))
			var key: String = mat if rng.randf()>0.28 else row.look
			var angle := Vector3(rng.randf_range(-8,8),rng.randf_range(-7,7),rng.randf_range(-4,4))
			Props.obox(face,at,size,key,angle)
			if (i+j)%2==0 and j<6:
				chips.append([at,size,key,angle])
	for side: float in [-1,1]:
		var prev := Vector3(0.36,1.43,0.306*side)
		for i in 10:
			var tip := Vector3(0.19*cos(4*i)+i*0.07,1.19-i*0.25,0.31*side)
			Props.strut(face,prev,tip,0.042,"char")
			prev = tip
		var board := Props.group(body,"Warning",Vector3(-0.16,0.23,0.329*side),0 if side < 0 else 180)
		Props.obox(board,Vector3.ZERO,Vector3(1.63,0.55,0.091),"beam")
		Props.obox(board,Vector3(0,0,-0.06),Vector3(1.57,0.49,0.04),"enamel:#6b2116")
		for end: float in [-1,1]:
			Props.obox(board,Vector3(0,end*0.216,-0.084),Vector3(1.57,0.059,0.012),"char")
			for i in 17:
				Props.obox(board,Vector3(0.09*(i-8),end*0.216,-0.092),Vector3(0.043,0.06,0.008),"yellow_paint",Vector3(0,0,28))
			Props.cyl(board,Vector3(end*0.723,0,-0.086),0.027,0.022,"brass",Vector3(90,0,0))
		var label := Props.stencil(board,Vector3(0,0.069,-0.082),0,"BLAST",40,Color("fff2ca"))
		Props.stencil(board,Vector3(0,-0.087,-0.082),0,str(row.opens).to_upper(),26,Color("ffca7b"))
		Props.bake(board)
		placards.append(label)
		if side==front:
			mark = label
		for j in 9:
			var at := Vector3(side*(1.47+rng.randf_range(-0.07,0.07)),-1.13+j*0.31,0)
			Props.obox(broken_edge,at,Vector3(0.25,0.39,0.46),mat,Vector3(j*6,j*12,side*j))
		for i in 15:
			var at := Vector3(side*rng.randf_range(1.07,1.53),-1.18,rng.randf_range(-0.68,0.68))
			Props.obox(broken_edge,at,Vector3(0.24,0.23,0.28),mat,Vector3(i*17,i*9,i*23))
		Props.obox(broken_edge,Vector3(side*1.32,1.16,0.2),Vector3(0.12,0.86,0.16),"beam",Vector3(4,0,-side*31))
	Props.bake(face)
	Props.bake(broken_edge)
	# Leave the hatch itself clear of the supply box.
	var pos := Vector3(-1.89,-1.2,1.24*front)
	if row.main:
		# Place the arch crate on the free (south) jamb of the west face.
		crate = deep.device("charge_"+str(row.id),"Use demolition charge · %d" % int(row.price),to_global(pos))
		crate.set_meta(&"wall",self)
		var kit := Props.group(crate,"Plunger",Vector3.ZERO)
		Props.crate(kit,Vector3.ZERO,0.83,0.04,"X")
		Props.obox(kit,Vector3(0,0.907,0),Vector3(0.466,0.155,0.346),"red_paint")
		Props.cyl(kit,Vector3(0,1.067,0),0.043,0.206,"brass")
		Props.cyl(kit,Vector3(0,1.17,0),0.047,0.383,"beam",Vector3(0,0,90))
		for x: float in [-0.183,0.183]:
			Props.cyl(kit,Vector3(x,0.998,0.085),0.026,0.063,"brass")
			Props.cable(kit,Vector3(x,1.022,0.085),Vector3(2.22*x,0.851,0.293),-0.128,0.01,7,"rubber")
		Props.bake(kit)
		var l := Interactable.add_label(crate,"CHARGE",Vector3(0,1.366,0),29)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if DisplayServer.get_name()!="headless":
		dust = GPUParticles3D.new()
		dust.amount = 12
		dust.lifetime = 0.74
		dust.position = Vector3(0.34,1.16,0.37*front)
		var particle := ParticleProcessMaterial.new()
		particle.spread = 38
		particle.direction = Vector3.DOWN
		particle.gravity = Vector3.DOWN*7
		particle.initial_velocity_max = 0.7
		dust.process_material = particle
		var bit := BoxMesh.new()
		bit.size = Vector3.ONE*0.022
		bit.material = Mats.get_mat("dirt")
		dust.draw_pass_1 = bit
		add_child(dust)
		# Dirt that rains from the roof for a few seconds after the blast, over both sides of the wall.
		rain = GPUParticles3D.new()
		rain.amount = 260
		rain.lifetime = 1.1
		rain.emitting = false
		rain.position = Vector3(0,1.35,0)
		var fall := ParticleProcessMaterial.new()
		fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		fall.emission_box_extents = Vector3(2.6,0.05,3.2)
		fall.direction = Vector3.DOWN
		fall.spread = 8
		fall.gravity = Vector3.DOWN*9
		fall.initial_velocity_max = 0.4
		rain.process_material = fall
		var grit := BoxMesh.new()
		grit.size = Vector3.ONE*0.016
		grit.material = Mats.get_mat("dirt")
		rain.draw_pass_1 = grit
		add_child(rain)

## Distance and line of sight use the same point on the oriented face.
func nearest_point(at: Vector3) -> Vector3:
	return to_global(to_local(at).clamp(-HALF,HALF))


func _wound(level: int, fx: bool) -> void:
	if opened or level <= stage:
		return
	stage = level
	face.visible = false
	for board in placards:
		board.text = "CRACKED" if level == 1 else "CRUMBLING"
	var skin := Props.group(body,"Fracture",Vector3.ZERO)
	for side: float in [-1,1]:
		for i in 9:
			var axis := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/9)
			var p := Vector3(0.16,0.19,0.129*side)
			for j in 4:
				var tip := p+axis.rotated(Vector3.BACK,0.48*cos(i+j*13))*0.32
				Props.strut(skin,p,tip,0.07 if level==2 else 0.042,"char")
				p = tip
	Props.bake(skin)
	if fx:
		_shed(4)
		AudioDirector.play_3d("timber_fall",global_position,1)
		get_parent().shock(global_position,0.6)


func _shed(count: int) -> void:
	if DisplayServer.get_name()=="headless":
		return
	for i in mini(count,chips.size()):
		var row_piece := chips[chips.size()-1-i]
		var chip := RigidBody3D.new()
		chip.collision_layer = 0
		chip.collision_mask = 1
		chip.position = row_piece[0]
		var dir := front if i%3 else -front
		chip.position.z = dir*0.43
		chip.rotation_degrees = row_piece[3]
		var cs := CollisionShape3D.new()
		var piece := BoxShape3D.new()
		piece.size = row_piece[1] * (0.43 if count==4 else 0.86)
		cs.shape = piece
		chip.add_child(cs)
		Props.obox(chip,Vector3.ZERO,piece.size,row_piece[2])
		add_child(chip)
		chip.linear_velocity = global_basis*Vector3(sin(i*7)*1.7,0.6+absf(sin(i*3))*2.1,dir*(1.5+absf(cos(i))*2.1))
		chip.angular_velocity = Vector3(i%6,4,-3)
		var settle := chip.create_tween()
		settle.tween_interval(3.2+0.06*i)
		settle.tween_property(chip.get_child(1),"scale",Vector3.ONE*0.005,0.42)
		settle.tween_callback(chip.queue_free)


func buy(p: Player) -> void:
	if opened or not row.main or not Net.is_authority() or not p.is_alive():
		return
	if p.global_position.distance_to(crate.global_position)<3.4 and crate.try_purchase(p,&"deep_charge",int(row.price)):
		hit("charge",row.hp,p.player_id)

func hit(kind: String, amount: float, pid: int) -> void:
	if opened or not Net.is_authority():
		return
	var before := hp
	hp = remaining(row,hp,kind,amount,bool(PerkManager.stat(pid,"one_frag",false)))
	if hp == before:
		return
	if hp>0:
		var level := 2 if hp < float(row.hp)*0.42 else 1
		GameState.set_flag(StringName("fracture_"+str(row.id)),level)
		_wound(level,true)
		return
	if hp<=0:
		GameState.set_flag(StringName("deep_"+str(row.id)))
		unseal(true)
		Net.mirror(self,&"_net_burst")
		if row.buried:
			get_tree().create_timer(0.8).timeout.connect(walled_in)

## Something was sealed in behind it (data `buried`, logged per wall in T-417): one risen comes out of the dust.
## Only while a round is being played: a quiet test map or the intermission stays quiet.
func walled_in() -> void:
	var dir := get_tree().get_first_node_in_group(&"director") as ZombieDirector
	if dir == null or RoundManager.state == RoundManager.State.IDLE or GameState.phase != GameState.Phase.PLAYING:
		return
	dir.spawn_burst([to_global(Vector3(0,-1.3,-1.7*front))],1)

func _net_burst() -> void:
	unseal(true)

func unseal(burst: bool) -> void:
	if opened:
		return
	opened = true
	body.collision_layer = 0
	body.visible = false
	broken_edge.visible = true
	if crate != null:
		crate.area.collision_layer = 0
		crate.visible = false
	if get_parent().gen.links.has(row.id):
		get_parent().gen.links[row.id].enabled = true
	if dust != null:
		dust.emitting = false
	if not burst:
		return
	_shed(chips.size())
	AudioDirector.play_3d("blast_debris",global_position,4)
	AudioDirector.play_3d("timber_fall",global_position+Vector3.UP,1)
	AudioDirector.play_3d("blast_rumble_far",global_position,0)
	if row.buried:
		AudioDirector.play_3d("a1_collapse",to_global(Vector3(0,0,-1.5*front)),-2)
		AudioDirector.play_3d("zombie_breath_close",to_global(Vector3(0,-0.5,-1.6*front)),3)
	get_parent().shock(global_position,3.0)
	var p: Player = get_parent().map.player
	var near := p.global_position.distance_to(global_position)
	if near < 14:
		var k := 1.0-near/14.0
		p.kick_camera(2.4*k,1.2*k,0.0,7.0,0.9*k,0.0)
	if near<4.6 and not bool(PerkManager.stat(p.player_id,"dust_guard",false)):
		p.apply_status(&"shard_slow",1.2)
		get_parent().dust_screen()
	if rain != null:
		rain.emitting = true
	if dust != null:
		dust.amount = 180
		dust.emitting = true
		get_tree().create_timer(3).timeout.connect(stop_dust)

func stop_dust() -> void:
	if dust != null:
		dust.emitting = false
	if rain != null:
		rain.emitting = false

func update(p: Player,dt: float) -> void:
	if opened:
		return
	if GameState.has_flag(StringName("deep_"+str(row.id))):
		unseal(false)
		return
	_wound(int(GameState.flags.get(StringName("fracture_"+str(row.id)),0)),false)
	var d := p.global_position.distance_to(global_position)
	draft -= dt
	if draft <= 0 and d < 9:
		# A faint trickle of earth and a draft behind it: the wall tells you it is thin.
		AudioDirector.play_3d("amb_m1_dust",to_global(Vector3(0.4,0.9,0.3*front)),-13)
		draft = randf_range(5.5,8.5)
	var sense := d < float(PerkManager.stat(p.player_id,"crack_m",0))
	if sense != mark.no_depth_test:
		mark.no_depth_test = sense
	if d < 4.3 and not hint and -p.camera.global_basis.z.dot(p.camera.global_position.direction_to(global_position)) > 0.56:
		hint = true
		AudioDirector.play_3d("amb_m4c_wood_creak",global_position,-7)
		if not get_parent().taught:
			get_parent().taught = true
			get_parent().say("Use grenades or buy the charge to open this wall" if crate else "Use grenades to breach the marked wall")
	if not Net.is_authority() or d>4 or p.downed or p.carry!=null:
		waiting = 0
		return
	waiting += dt
	if waiting<4.5:
		return
	for bot: Player in get_parent().map.players.values():
		if not bot.is_bot or bot.is_companion or bot.downed or bot.carry!=null or bot.global_position.distance_to(global_position)>5:
			continue
		if bot.weapons.grenades>0 and d>3.2:
			var brain: BotBrain
			for member: BotBrain in get_parent().map.squad.brains:
				if member.player==bot:
					brain = member
			if brain!=null:
				get_parent().say("Grenade! Clear the seal!")
				brain.aim.throw_grenade(global_position)
				waiting = 0
				return
	# Nobody near has a grenade: the closest bot fetches the demolition charge (bot_step walks it to the crate).
	if crate != null and not asked:
		for bot: Player in get_parent().map.players.values():
			if bot.is_bot and not bot.is_companion and not bot.downed and bot.carry==null and bot.global_position.distance_to(global_position)<8:
				if bot.weapons.grenades>0:
					return
		for bot: Player in get_parent().map.players.values():
			if bot.is_bot and not bot.is_companion and not bot.downed and bot.carry==null and bot.global_position.distance_to(global_position)<8:
				get_parent().errands[bot.player_id] = self
				get_parent().say("No grenades. I'll set the charge!")
				asked = true
				waiting = 0
				return
