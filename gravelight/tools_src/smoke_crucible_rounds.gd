extends Node
## Fire an actual upgraded rifle in the range, then force each roll separately
## so the checks don't depend on a favourable seed.
const R := preload("res://gravelight/weapons/crucible_effects.gd")
const H := preload("res://gravelight/weapons/crucible_hit.gd")
const KEYS := [&"burn",&"shock",&"freeze",&"blast",&"turn"]
var fails := 0

func _ready() -> void:
	ProfileSave.path = "user://_qa_elements.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_elements.cfg"
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("[rounds] ",label," PASS" if ok else " FAIL")
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func run() -> void:
	GameState.bot_count = 0
	Campaign.reset()
	var map: MapRoot = load("res://gravelight/maps/test_range/test_range.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await frames(30)
	GameState.god_mode = true
	var p: Player = map.player
	p.global_position = Vector3(13,0.04,12) # Clear firing lane alongside the crate
	p.reset_physics_interpolation()
	var dir: ZombieDirector = map.director
	dir.debug_spawn_kind(&"ganger",3)
	await frames(20)
	var group := dir.active_zombies()
	check(group.size() == 3, "three live victims")
	if group.size() != 3:
		get_tree().quit(1)
		return
	var z: Zombie = group[0]
	var neighbor: Zombie = group[1]
	for i in group.size():
		var actor: Zombie = group[i]
		actor.global_position = Vector3(13+i*1.25,0.03,8)
		actor.hp = 100000
		actor.max_hp = actor.hp
		actor._enter(Zombie.State.CHASE)
		actor.set_physics_process(false)
		actor.reset_physics_interpolation()
	var w := p.weapons
	w.give_weapon(&"mp40_up",1)
	await frames(15)
	var gun := w.current()
	var c := R.cfg()
	var saved := c.duplicate(true)
	c.wild_chance = 1.0
	for k: StringName in KEYS:
		c[k].chance = 1.0 if k == &"burn" else 0.0
	var eye := p.camera.global_position
	var chest := z.global_position + Vector3.UP * 1.1
	p.camera.look_at(chest)
	var before := z.hp
	w._fire(gun)
	check(z.hp < before and z.is_burning() and neighbor.is_burning(),"live MP40 ignites by bullet")
	check(H.confirmed(p,gun,z,before,eye,chest) == &"", "same effect rate limited")
	var sig := w.net_signature()
	w.give_weapon(gun.id,3)
	check(gun.tier == 3 and gun.mag == gun.mag_size() and w.net_signature()!=sig, "re-teach, refill and propagate")
	var copy := WeaponHolder.new()
	copy.apply_net(w.to_net())
	check(copy.current().tier == 3, "remote snapshot")
	copy.free()
	var base := WeaponInstance.create(&"mp40")
	for k: StringName in KEYS:
		R.clear(p)
		if k == &"turn":
			# The previous blast can knock every target down. New hits can
			# convert only a standing zombie with a live, standing opponent.
			for actor: Zombie in group:
				actor._enter(Zombie.State.CHASE)
				actor.is_crawler = false
		for effect: StringName in KEYS:
			c[effect].chance = float(effect == k)
		before = z.hp
		var old := neighbor.hp
		check(H.confirmed(p, gun, z, before, eye, chest) == &"", "zero damage excluded "+str(k))
		z.take_damage(1.0,&"torso",gun.id,p.player_id)
		check(H.confirmed(p, base, z, before, eye, chest) == &"", "base excluded "+str(k))
		check(H.confirmed(p, gun, z, before, eye, chest) == k, "proc "+str(k))
		if DisplayServer.get_name() != "headless":
			await frames(3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/rounds_"+str(k)+".jpg",0.92)
		if k == &"shock" or k == &"blast":
			check(neighbor.hp < old, "nearby victim "+str(k))
		elif k == &"freeze":
			check(z.frost_speed_mult() < 1, "chilled")
			await frames(120)
			check(z.hp < before-1.0, "shattered")
		elif k == &"turn":
			check(z.is_turned(), "converted")
		await frames(10)
	c.merge(saved,true)
	print("[rounds] RESULT ", "PASS" if fails==0 else "FAIL", " (",fails,")")
	get_tree().quit(int(fails>0))
