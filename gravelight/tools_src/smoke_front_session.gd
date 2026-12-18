extends Node
## Split combat fixture. The three bot slots stand still for the measurement.
## Their movement across the paid gates and on the train has separate smokes.
const Region := preload("res://gravelight/world/front_stream.gd")
var map: MapRoot
var camera: Camera3D
var bad := false
var rendered := false


func _ready() -> void:
	ProfileSave.path = "user://_front_session.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_front_session.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["homage_bosses"] = true
	rendered = DisplayServer.get_name() != "headless"
	if rendered:
		GLSettings.set_preset("low")
	Engine.max_fps = 0
	GameState.bot_count = 3
	Campaign.reset()
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func check(ok: bool, label: String) -> void:
	print("[front] ", "PASS " if ok else "FAIL ",label)
	bad = bad or not ok

func show_view(key: String, eye: Vector3, aim: Vector3, count: int) -> void:
	camera.global_position = eye
	camera.look_at(aim)
	map.get_node("FrontStream")._refresh()
	await frames(35)
	if not rendered:
		return
	var times := PackedFloat32Array()
	var calls := 0
	var last := Time.get_ticks_usec()
	for i in count:
		await get_tree().process_frame
		var t := Time.get_ticks_usec()
		times.append((t-last)*0.001)
		last = t
		calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	times.sort()
	print("[front] %s wall p50 %.2f p95 %.2f ms calls %d resolution %s" % [key,times[count/2],times[floori(count*0.95)],calls/count,get_viewport().size])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/front_%s.jpg"%key,0.94)

func run() -> void:
	seed(39)
	map = (load("res://gravelight/maps/front_valley.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	map.director.set_physics_process(false)
	map.squad.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Player in map.players.values():
		p.set_physics_process(false)
	await frames(45)
	check(map.players.size()==4 and map.player.global_position.x>180,"four slots at Minehead")
	check(map.director.homage != null and map.director.cousins != null,"both boss schedules")
	check(QuestManager.has_quest(&"map00_radio") and QuestManager.has_quest(&"map01_requiem"),"both quest graphs")
	var md := MapState.current().data
	check(md.floor_at(Vector3(210,-18,252))==5 and md.floor_at(Vector3(174,-12,227))==4,"charted mine and train")
	check(md.world_to_uv(Vector3(605,0,180)).x<1.0 and md.floor_texture(1)!=null and md.floor_texture(4)!=null,"whole chart")
	check(map.valley.find_child("ShadowProxy_*",true,false) != null,"valley contributes merged depth geometry")
	camera = Camera3D.new()
	camera.cull_mask &= ~WeaponHolder.VM_LAYER
	# Sample the same occlusion path as a player instead of spectator mode.
	map.player.add_child(camera)
	camera.top_level = true
	camera.current = true
	map.hud.hide()
	map.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var stream = map.get_node("FrontStream")
	await show_view("minehead",Vector3(198,2.7,173),Vector3(211,5,160),24)
	check(not stream._resident[0] and stream._resident[1] and stream._static[0].size()>0 and stream._static[0][0].get_parent()==null,"static inn batches detached")
	await show_view("inn",Vector3(11,1.9,8),Vector3(6,1.6,1),24)
	check(stream._resident[0] and not stream._resident[1] and stream._static[0][0].get_parent()!=null,"inn restored on return")
	await show_view("switch",Vector3(93,7,85),Vector3(110,2,94),24)
	for id in [3,4]:
		map.players[id].global_position = Vector3(6+id,0.05,5)
	RoundManager.debug_set_round(25)
	RoundManager.advance_round()
	RoundManager.to_spawn = 24
	for i in 80:
		if map.director.living_count() >= 24:
			break
		map.director._spawn_one()
	var counts := [0,0,0]
	for z: Zombie in map.director.active_zombies():
		counts[Region.district(z.global_position,map.links)] += 1
	check(counts==[12,12,0],"round 25 standing occupancy "+str(counts))
	await show_view("split",Vector3(202,1.8,175),Vector3(206,1,170),120)
	if rendered and not GLSettings.is_compat():
		check(get_viewport().use_occlusion_culling and not map.valley.find_children("*","OccluderInstance3D",true,false).is_empty(),"valley occlusion on the player camera")
	# Simulate a split after a full wave has spawned, with no further kills.
	# Only the distant walkers may move. A close walker remains in combat.
	var pool := map.director.active_zombies()
	var here := map.players[3].global_position as Vector3
	var staged := 0
	var close: Zombie
	for z: Zombie in pool:
		if Region.district(z.global_position,map.links) == 0 and close == null:
			close = z
			z.recover_at(here + Vector3.RIGHT)
		elif Region.district(z.global_position,map.links) == 1 and staged < 4:
			z.recover_at(Vector3(-150,0.1,66+staged))
			staged += 1
	check(staged == 4 and close != null,"stage a 16/8 split")
	for j in 30:
		map.director._front.tick(map.director,float(map.links.horde.redistribute_s),pool,map.links)
	counts = [0,0,0]
	for z: Zombie in pool:
		counts[Region.district(z.global_position,map.links)] += 1
	check(counts == [12,12,0] and map.director.living_count()==24,"late split restored without kills "+str(counts))
	check(close != null and close.global_position.is_equal_approx(here+Vector3.RIGHT),"no move within combat range")
	get_tree().quit(1 if bad else 0)
	print("RESULT front_session ", "FAIL" if bad else "PASS")
