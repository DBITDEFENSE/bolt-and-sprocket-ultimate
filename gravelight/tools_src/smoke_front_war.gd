extends Node
## A live warning and impact on the east runway. Introduce cover and move
## actors during the warning. Only a normal zombie still exposed at impact
## should die. The presentation-only mirror must never damage a second time.
const War := preload("res://gravelight/world/front_war.gd")
const AT := Vector3(470,0.05,181)
var map: MapRoot
var failed := false


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[war] ", "PASS " if ok else "FAIL ", label)
	failed = failed or not ok


func _zombie(at: Vector3, kind: StringName = &"ganger") -> Zombie:
	var spec := RoundManager.take_extra_spawn()
	spec.enemy_id = kind
	var z := map.director.activate_reserved(spec, at)
	z.set_physics_process(false)
	z._enter(Zombie.State.CHASE)
	z.global_position = at
	z.velocity = Vector3.ZERO
	return z


func _run() -> void:
	ProfileSave.path = "user://_qa_front_war.json"
	GLSettings.path = "user://_qa_front_war.cfg"
	GameState.bot_count = 0
	Campaign.reset()
	map = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	for i in 40:
		await get_tree().physics_frame
	RoundManager.stop()
	map.director.set_physics_process(false)
	var p := map.player
	p.set_physics_process(false)
	p.global_position = AT + Vector3.LEFT*15
	GameState.god_mode = false
	var war := map.get_node_or_null("FrontWar") as War
	if war == null:
		print("RESULT smoke_front_war FAIL missing battery")
		get_tree().quit(1)
		return
	RoundManager.current_round = 1
	await get_tree().physics_frame
	_check(war.sky.wrecks.is_empty() and not war.target.is_finite(), "quiet at match start")
	_check(not war._open_air(p.global_position).is_finite(), "no direct targeting of a player")
	RoundManager.current_round = 25
	var exposed := _zombie(AT)
	war.next_salvo = 0.0
	RoundManager.state = RoundManager.State.ROUND
	var tank := map.get_node("FrontArmour")
	tank.pending = true
	await get_tree().physics_frame
	_check(not war.target.is_finite() and war.next_salvo > 0.0, "tank warning takes priority")
	tank.pending = false
	war.next_salvo = 0.0
	for i in 3:
		await get_tree().physics_frame
	_check(war.target.distance_to(AT) < 0.2 and war.warning_left > 2, "scheduler spotted the exposed walker")
	_check(war.sky._mark.visible and war.sky._flare.visible, "timed ground mark and airborne flare")
	_check(is_instance_valid(war.sky.flight) and war.sky.flight.planes.size() == 5, "late bomber flight")
	_check(war.sky.wrecks.size() == war.cfg.wrecks.size(), "all wreck sites lit")
	var nav := map.get_world_3d().navigation_map
	for w in war.sky.wrecks:
		var foot := NavigationServer3D.map_get_closest_point(nav,w.global_position)
		_check(foot.distance_to(w.global_position)>w.scale.x*0.5, "%s clear of navigation" % w.name)
	var sheltered := _zombie(AT + Vector3.BACK*3.4)
	var escaped := _zombie(AT + Vector3.LEFT*5.6)
	var rare := _zombie(AT + Vector3.RIGHT*2.1, &"glasshide")
	var cover := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.5,2.4,0.28)
	var collider := CollisionShape3D.new()
	collider.shape = box
	cover.add_child(collider)
	map.add_child(cover)
	cover.global_position = AT + Vector3(0,1.2,1.8)
	p.global_position = AT + Vector3.FORWARD*1.7
	var hp: float = p.hp
	var cash := Economy.get_scrip(p.player_id)
	var before := RoundManager.alive
	await get_tree().create_timer(war.cfg.warning_s - 0.32).timeout
	_check(exposed.is_active() and war.strikes == 0, "no early damage")
	await get_tree().create_timer(0.65).timeout
	_check(not exposed.is_active() and war.strikes == 1 and war.kills == 1, "impact killed the exposed walker")
	_check(not war.sky._mark.visible, "warning expired on impact")
	_check(RoundManager.alive == before-1, "living count %d to %d" % [before, RoundManager.alive])
	_check(sheltered.is_active() and escaped.is_active() and rare.is_active(), "cover, range and special enemies respected")
	_check(p.hp == hp and Economy.get_scrip(p.player_id) == cash, "player inside ring unharmed and unpaid")
	war.net_warning(escaped.global_position, 0, 2)
	war.net_impact(escaped.global_position)
	_check(escaped.is_active() and war.kills == 1, "presentation replay does not deal damage")
	await get_tree().create_timer(war.cfg.flare_fall_s + 0.25).timeout
	_check(not war.sky.is_processing() and not war.sky._light.visible, "flare and local processing expired")
	print("RESULT smoke_front_war ", "FAIL" if failed else "PASS")
	get_tree().quit(int(failed))
