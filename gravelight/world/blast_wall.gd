extends Node3D
## The wall owns the seal, never the underlying room. GameState flags are carried
## in the ordinary 5 Hz snapshot as well as the first snapshot for late joiners.
var row: Dictionary
var hp: float
var body: StaticBody3D
var crate: Interactable
var mark: Label3D
var opened := false
var waiting := 0.0
var hint := false
var dust: GPUParticles3D

static func remaining(spec: Dictionary, health: float, kind: String, damage: float, one_frag: bool) -> float:
	if kind not in spec.explosives or damage<=0:
		return health
	if kind=="charge" or (kind=="frag" and one_frag):
		return 0.0
	return maxf(0.0,health-damage)

func setup(deep: Node, spec: Dictionary) -> void:
	row = spec
	name = "Seal_"+str(row.id)
	hp = row.hp
	position = Vector3(row.pos[0],row.pos[1],row.pos[2])
	rotation_degrees.y = row.yaw
	deep.add_child(self)
	body = deep.gen.solid(self,Vector3.ZERO,Vector3(3.11,2.95,0.44),row.look)
	for i in 15:
		var p := Vector3(1.26*sin(4*i),-1.08+(i%4)*0.086,0.24 if row.id=="arch" else -0.24)
		Props.obox(body,p,Vector3(0.51,0.34,0.41),"stone" if i%3 else "beam",Vector3(i*14,11,i*37))
	for side in [-1,1]:
		var prev := Vector3(0.2,1.46,0.235*side)
		for i in 9:
			var tip := Vector3(0.15*cos(4*i)+i*0.07,1.2-i*0.26,0.24*side)
			Props.pipe(body,prev,tip,0.027,"iron")
			prev = tip
		var label := Interactable.add_label(body,"✕   BLAST",Vector3(-0.39,0.24,0.26*side),55)
		label.rotation.y = PI if side < 0 else 0
		if (side==1)==(row.id=="arch"):
			mark = label
	var pos := Vector3(-1.86,-1.2,1.24 if row.id=="arch" else -1.24)
	if row.main:
		# Place the arch crate on the free (south) jamb of the west face.
		crate = deep.device("charge_"+str(row.id),"Use demolition charge · %d" % int(row.price),to_global(pos))
		crate.set_meta(&"wall",self)
		Props.crate(crate,Vector3.ZERO,0.83,0.04,"X")
		var l := Interactable.add_label(crate,"CHARGE",Vector3(0,0.98,0),29)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if DisplayServer.get_name()!="headless":
		dust = GPUParticles3D.new()
		dust.amount = 12
		dust.lifetime = 0.74
		dust.position = Vector3(0.34,1.16,0.37 if row.id=="arch" else -0.37)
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

func buy(p: Player) -> void:
	if opened or not row.main or not Net.is_authority() or not p.is_alive():
		return
	if p.global_position.distance_to(crate.global_position)<3.4 and crate.try_purchase(p,&"deep_charge",int(row.price)):
		hit("charge",row.hp,p.player_id)

func hit(kind: String, amount: float, pid: int) -> void:
	if opened or not Net.is_authority():
		return
	hp = remaining(row,hp,kind,amount,bool(PerkManager.stat(pid,"one_frag",false)))
	if hp<=0:
		GameState.set_flag(StringName("deep_"+str(row.id)))
		unseal(true)
		Net.mirror(self,&"_net_burst")

func _net_burst() -> void:
	unseal(true)

func unseal(burst: bool) -> void:
	if opened:
		return
	opened = true
	body.collision_layer = 0
	body.visible = false
	if crate != null:
		crate.area.collision_layer = 0
		crate.visible = false
	if get_parent().gen.links.has(row.id):
		get_parent().gen.links[row.id].enabled = true
	if dust != null:
		dust.emitting = false
	if not burst:
		return
	AudioDirector.play_3d("ore_cart_rumble",global_position,2)
	if row.buried:
		AudioDirector.play_3d("zombie_breath_close",global_position,3)
	var p: Player = get_parent().map.player
	if p.global_position.distance_to(global_position)<4.6 and not bool(PerkManager.stat(p.player_id,"dust_guard",false)):
		p.apply_status(&"shard_slow",1.2)
		get_parent().dust_screen()
	if dust != null:
		dust.amount = 180
		dust.emitting = true
		get_tree().create_timer(3).timeout.connect(stop_dust)
		for i in 13:
			var chip := RigidBody3D.new()
			chip.collision_layer = 0
			chip.collision_mask = 1
			add_child(chip)
			chip.position = Vector3(sin(i*2.4),cos(i*4),0)
			var cs := CollisionShape3D.new()
			var piece := BoxShape3D.new()
			piece.size = Vector3(0.14,0.18,0.45 if i%2 else 0.17)
			cs.shape = piece
			chip.add_child(cs)
			Props.obox(chip,Vector3.ZERO,piece.size,"beam" if i%2 else "dirt")
			chip.linear_velocity = global_basis*Vector3(sin(i),1.8,2.2*cos(i))
			chip.angular_velocity = Vector3(i,5,-2)
			get_tree().create_timer(3.4).timeout.connect(chip.queue_free)

func stop_dust() -> void:
	if dust != null:
		dust.emitting = false

func update(p: Player,dt: float) -> void:
	if opened:
		return
	if GameState.has_flag(StringName("deep_"+str(row.id))):
		unseal(false)
		return
	var d := p.global_position.distance_to(global_position)
	var sense := d < float(PerkManager.stat(p.player_id,"crack_m",0))
	if sense != mark.no_depth_test:
		mark.no_depth_test = sense
	if d<3.6 and not hint:
		hint = true
		AudioDirector.play_3d("amb_m4c_wood_creak",global_position,-7)
		if not get_parent().taught:
			get_parent().taught = true
			get_parent().say("Loose earth · an explosion would open it")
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
		elif bot.weapons.grenades==0 and crate!=null and bot.global_position.distance_to(crate.global_position)<3:
			buy(bot)
			waiting = 0
			return
