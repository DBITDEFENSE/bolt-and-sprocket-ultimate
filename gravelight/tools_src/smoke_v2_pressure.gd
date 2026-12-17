extends Node
## Test the actual directed descent across an entire dropped frame. Put a
## thin body in its path *after* the chart survey. Exercise normal score/HP.
const Desk := preload("res://gravelight/world/rocket/launch_desk.gd")
const SITE := Vector3(-285,0,66)
var failed := 0

func _ready() -> void:
	ProfileSave.path = "user://_qa_pressure.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_pressure.cfg"
	GLSettings.values["bot_local_ai"] = false
	Campaign.reset()
	GameState.bot_count = 0
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	print("[pressure] ", "PASS " if ok else "FAIL ",why)
	if not ok:
		failed += 1

func box(body: PhysicsBody3D, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.78,0.035,0.95)
	cs.shape = shape
	body.add_child(cs)
	body.position = at
	add_child(body)

func run() -> void:
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	for i in 32:
		await get_tree().physics_frame
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	map.get_node("Gameplay/Door_Airfield").open(1)
	var p := map.player
	p.set_physics_process(false)
	p.global_position = SITE + Vector3.RIGHT*12
	var desk := map.get_node("LaunchDesk") as Desk
	var site := Desk.Cycle.surface(map,Vector2(SITE.x,SITE.z))
	desk.set_process(false)
	desk.who = p.player_id
	desk._descend(site)
	var roof := StaticBody3D.new()
	box(roof,SITE+Vector3.UP*4)
	var prop := RigidBody3D.new()
	box(prop,SITE+Vector3(4,1,0))
	var actors: Array[Zombie] = []
	for x: float in [8,26,42]:
		var z := map.director.activate_reserved(RoundManager.take_extra_spawn(),SITE + Vector3(x,0.05,0))
		z.set_physics_process(false)
		z._enter(Zombie.State.CHASE)
		z.max_hp = 3000
		z.hp = 3000
		actors.append(z)
	for i in 4:
		await get_tree().physics_frame
	GameState.god_mode = false
	GameState.input_blocked = false
	var cash := Economy.get_scrip(p.player_id)
	var remaining := RoundManager.remaining()
	var hp := p.hp
	desk._process(1.0)
	check(desk.history.size()==1 and absf(desk.history[0].y-4.0175)<0.02,"first contact on 35 mm roof in one dropped frame")
	check(p.hp < hp and p.hp > 0, "nearby player takes falloff damage, hp %s" % p.hp)
	check(not actors[0].is_active() and actors[0].death_direction.x > 0.8, "core kill goes outward")
	print("[pressure] outer hp ",actors[1].hp," state ",Zombie.State.keys()[actors[1].state]," push ",actors[1].is_pushed())
	check(actors[1].hp > 0 and actors[1].hp < 3000 and actors[1].state in [Zombie.State.STAGGER,Zombie.State.KNOCKDOWN] and actors[1].is_pushed(),"outer survivor damaged and staggered")
	check(actors[2].hp == 3000, "outside the blast")
	check(Economy.get_scrip(p.player_id) > cash and RoundManager.remaining()==remaining-1, "one kill credited, remaining count down by one")
	for i in 3:
		await get_tree().physics_frame
	check(prop.linear_velocity.x > 1.0, "positive impulse on loose prop")
	desk._process(1.0)
	check(desk.history.size()==1, "no duplicate impact")
	print("[pressure] RESULT ", "PASS" if failed == 0 else "FAIL")
	get_tree().quit(failed)
