extends GutTest
## MZ zombie animation upgrade (T-041): anim.json shape, the shared rig and BoneMap, the baked clip library
## (root motion = tier speed), the skinned kits (no laborer), dismemberment on a live zombie, the gore setting.

var anim: Dictionary
var enemies: Dictionary


func before_all() -> void:
	anim = GLData.load_json("res://data/gravelight/anim.json")
	enemies = GLData.load_json("res://data/gravelight/enemies.json")


func test_anim_json_clip_counts() -> void:
	var loco: Dictionary = anim["clips"]["locomotion"]
	assert_eq((loco["shamble"] as Array).size(), 3)
	assert_eq((loco["walk"] as Array).size(), 3)
	assert_eq((loco["jog"] as Array).size(), 2)
	assert_eq((loco["run"] as Array).size(), 3)
	assert_eq((loco["sprint"] as Array).size(), 2)
	assert_eq((loco["crawl"] as Array).size(), 2)
	assert_gte((anim["clips"]["death"] as Array).size(), 8, "8+ authored deaths")
	assert_eq((anim["clips"]["attack"]["swipe"] as Array).size(), 4)
	assert_eq((anim["clips"]["tear"] as Array).size(), 3)
	assert_eq((anim["clips"]["vault"] as Array).size(), 2)
	assert_gte((anim["clips"]["emerge"]["ground"] as Array).size(), 4, "the staged ground rises (T-085)")
	assert_eq(str(anim["clips"]["emerge"]["crawler"]), "emerge_crawler")
	assert_gte((anim["clips"]["postures"] as Array).size(), 6)
	for k: String in ["foot_ik", "look_at", "lod", "ragdoll", "gore", "kits", "builds", "footsteps", "knockdown"]:
		assert_true(anim.has(k), "anim.json has " + k)


func test_rig_is_humanoid_profile_with_bone_map() -> void:
	var names: PackedStringArray = ZombieRig.bone_names()
	for b: String in ["Root", "Hips", "Spine", "Chest", "Neck", "Head", "Jaw", "LeftUpperArm", "RightLowerArm", "LeftHand", "LeftUpperLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]:
		assert_true(names.has(b), "rig has " + b)
	assert_gte(ZombieRig.mapped_profile_bones(), 15, "BoneMap covers the core humanoid profile bones")
	assert_eq(ZombieRig.legacy_name("sh_l"), "LeftUpperArm")
	assert_eq(ZombieRig.legacy_name("Head"), "Head")
	assert_eq(ZombieRig.parent_of("LeftFoot"), "LeftLowerLeg")
	var sk: Skeleton3D = ZombieRig.build_skeleton()
	assert_eq(sk.get_bone_count(), names.size())
	assert_eq(sk.get_bone_parent(sk.find_bone("Hips")), sk.find_bone("Root"))
	sk.free()


func test_clip_library_has_every_clip_and_root_motion_matches_tier_speed() -> void:
	var lib: AnimationLibrary = ZombieClips.library()
	for n: String in ZombieClips.all_clip_names():
		assert_true(lib.has_animation(n), "clip " + n)
	assert_true(lib.has_animation("walk_a_lean_l"))
	assert_true(lib.has_animation("posture_none"))
	var loco: Dictionary = anim["clips"]["locomotion"]
	for gait: String in ["shamble", "walk", "jog", "run", "sprint"]:
		var want: float = float(anim["gait"][gait]["speed"])
		for clip: String in loco[gait]:
			var a: Animation = lib.get_animation(clip)
			assert_eq(a.loop_mode, Animation.LOOP_LINEAR, clip + " loops")
			var ti: int = a.find_track(NodePath("Skel:Root"), Animation.TYPE_POSITION_3D)
			assert_gte(ti, 0, clip + " has a Root track")
			var end: Vector3 = a.position_track_interpolate(ti, a.length)
			var speed: float = end.length() / a.length
			assert_almost_eq(speed, want, want * 0.01, "%s root motion %.2f m/s vs tier %.2f" % [clip, speed, want])
			assert_lt(end.z, 0.0, clip + " moves forward (-Z)")
	var d: Animation = lib.get_animation("death_back")
	assert_eq(d.loop_mode, Animation.LOOP_NONE)
	assert_gt(d.length, 1.0)


func test_tree_root_has_every_state() -> void:
	var root: AnimationNodeBlendTree = ZombieClips.build_tree_root()
	var sm: AnimationNodeStateMachine = root.get_node("SM") as AnimationNodeStateMachine
	for s: String in ZombieClips.STATES:
		assert_true(sm.has_node(s), "state " + s)
	assert_true(root.has_node("Posture") and root.has_node("Flinch"))
	assert_true(sm.has_transition("Attack", "Locomotion"))
	assert_true(sm.has_transition("Death", "Locomotion"))
	assert_eq(ZombieClips.attack_index("swipe_l"), 0.0)
	assert_gt(ZombieClips.attack_index("crawl_bite"), 4.0)


func test_kits_skinned_and_laborer_retired() -> void:
	assert_false(ZombieBody.KITS.has("laborer"), "forced laborers are never zombies")
	assert_false((anim["kits"] as Dictionary).has("laborer"))
	var v: Dictionary = enemies["enemies"]["ganger"]["variants"]
	assert_false(v.has("laborer"))
	assert_true(v.has("villager"), "Map 0 villager kit takes the slot")
	var by_map: Dictionary = enemies["enemies"]["ganger"]["variants_by_map"]
	assert_true((by_map["map01_kaltenbrunn"] as Dictionary).has("technician"), "Map 1 technician kit")
	for m: String in by_map.keys():
		if m == "_doc":
			continue
		for kit: String in (by_map[m] as Dictionary).keys():
			assert_true((anim["kits"] as Dictionary).has(kit), "%s kit %s exists" % [m, kit])
	for kit: String in v.keys():
		assert_true((anim["kits"] as Dictionary).has(kit), "kit " + kit)
	var mesh: ArrayMesh = ZombieBody.build_skinned("villager", "medium", true)
	assert_eq(mesh.get_surface_count(), 2, "skin + kit surfaces (two draw calls per body)")
	var arrays: Array = mesh.surface_get_arrays(0)
	assert_false((arrays[Mesh.ARRAY_BONES] as PackedInt32Array).is_empty(), "skin surface is weighted")
	assert_eq((arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size(), (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	assert_true(mesh.surface_get_material(0) is ShaderMaterial, "the infection shader on the skin")
	assert_same(ZombieBody.build_skinned("villager", "medium", true), mesh, "cached per kit/build/sex")
	var piece: ArrayMesh = ZombieBody.piece_mesh("soldier", "medium", false, "LeftLowerArm")
	assert_gt(piece.get_surface_count(), 0)
	assert_eq(str(ZombieBody.gear_mesh("helmet")[0]), "Head")


func test_live_zombie_rig_tree_and_dismemberment() -> void:
	GLSettings.values["gore"] = "full"
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	var z: Zombie = Zombie.new()
	host.add_child(z)
	assert_not_null(z.skeleton())
	assert_gt(z.skeleton().get_bone_count(), 15)
	assert_not_null(z.bone_attachment("LeftLowerArm"))
	assert_eq(z.bone_attachment("el_l"), z.bone_attachment("LeftLowerArm"), "legacy names map to the same attachment")
	var sp: ZombieSpawn = ZombieSpawn.new()
	sp.kind = &"ground"
	host.add_child(sp)
	z.activate({"enemy_id": "ganger", "tier": "run", "health": 300, "variant": "miner"}, sp, null)
	assert_eq(z.state, Zombie.State.EMERGE)
	assert_eq(z.kit_name(), "miner")
	assert_eq(z.arms_lost(), 0)
	z.sever_limb("LeftLowerArm")
	assert_true(z.is_severed("LeftLowerArm"))
	assert_eq(z.arms_lost(), 1)
	var bi: int = z.skeleton().find_bone("LeftHand")
	assert_lt(z.skeleton().get_bone_pose_scale(bi).x, 0.01, "the chain under a severed bone collapses")
	z.sever_limb("RightUpperArm")
	assert_eq(z.arms_lost(), 2)
	assert_eq(z._pick_attack(), "headbutt", "armless zombies headbutt")
	# the pool reuses the body clean
	z.deactivate()
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 150, "variant": "villager"}, sp, null)
	assert_false(z.is_severed("LeftLowerArm"))
	assert_eq(z.skeleton().get_bone_pose_scale(bi), Vector3.ONE)
	assert_eq(z.arms_lost(), 0)
	# gore off: the limb stays on, the gameplay side still counts
	GLSettings.values["gore"] = "off"
	z.sever_limb("LeftLowerArm")
	assert_false(z.is_severed("LeftLowerArm"), "gore off keeps the limb")
	assert_eq(z.arms_lost(), 1, "...but the attack set changes")
	GLSettings.values["gore"] = "full"
	z.deactivate()


func test_targeted_cuts_survive_movement_crawl_and_ragdoll() -> void:
	var host := Node3D.new()
	add_child_autofree(host)
	var sp := ZombieSpawn.new()
	host.add_child(sp)
	var z := Zombie.new()
	host.add_child(z)
	z.activate({"enemy_id":"ganger", "tier":"run", "health":300, "variant":"soldier"}, sp, null)
	z._enter(Zombie.State.CHASE)
	z.set_process(false)
	z.set_physics_process(false)
	z.velocity = Vector3.FORWARD * 3.0
	z.last_hit_bone = "el_l"
	z.take_damage(100.0, &"arms", &"", 0)
	assert_true(z.is_severed("LeftHand"))
	assert_false(z.is_severed("LeftUpperArm"))
	var piece: RigidBody3D = ZombieGore._pieces.back()
	assert_true((piece.get_child(0) as CollisionShape3D).shape is CapsuleShape3D)
	assert_true(piece.continuous_cd)
	assert_lt(piece.linear_velocity.z, -3.0)
	z.sever_limb("LeftLowerArm")
	assert_same(piece, ZombieGore._pieces.back(), "no duplicate")
	z._set_emerge_hitboxes(true)
	for hb: Hitbox in z._hitboxes:
		assert_eq(hb.collision_layer == 0, hb.bone == "LeftLowerArm", hb.bone)
	for i: int in 20:
		z._animate(1.0 / 60.0)
		assert_lt(z._skel.get_bone_pose_scale(z._skel.find_bone("LeftLowerArm")).x, 0.01)
	z.last_hit_bone = "RightLowerLeg"
	z.take_damage(120.0, &"legs", &"", 0)
	assert_true(z.is_crawler)
	assert_true(z.is_severed("RightFoot"))
	assert_false(z.is_severed("LeftUpperLeg"))
	z._enter(Zombie.State.CHASE)
	for i: int in 20:
		z._animate(1.0 / 60.0)
	z.last_hit_bone = "RightUpperArm"
	assert_true(z.take_damage(100.0, &"arms", &"", 0))
	assert_true(z.is_severed("RightUpperArm"), "killing hit still cuts")
	var sim: PhysicalBoneSimulator3D = ZombieRagdoll.start(z._skel)
	assert_not_null(sim)
	if sim != null:
		assert_false(sim.has_node("PB_LeftLowerArm"))
		assert_false(sim.has_node("PB_RightUpperArm"))
		assert_false(sim.has_node("PB_RightLowerLeg"))
		assert_true(sim.has_node("PB_LeftLowerLeg"))
		ZombieRagdoll.stop(sim)
		ZombieRagdoll.clear_parked()
	z.deactivate()


func test_custom_gait_loops_and_contacts() -> void:
	var lib: AnimationLibrary = ZombieClips.library()
	for tier: String in anim["clips"]["locomotion"]:
		for clip: String in anim["clips"]["locomotion"][tier]:
			var a: Animation = lib.get_animation(clip)
			if tier != "crawl":
				assert_eq(ZombieClips.footstep_events(clip).size(), 2, clip)
			for track: int in a.get_track_count():
				if a.track_get_type(track) == Animation.TYPE_ROTATION_3D:
					var first: Quaternion = a.track_get_key_value(track, 0)
					var last: Quaternion = a.track_get_key_value(track, a.track_get_key_count(track) - 1)
					assert_lt(first.angle_to(last), 0.002, clip + " " + str(a.track_get_path(track)))


func test_gore_setting_default() -> void:
	assert_eq(str(GLSettings.values.get("gore", "")), "full")


func test_rakes_contact_and_network_selection() -> void:
	var z := Zombie.new()
	add_child_autofree(z)
	var sp := ZombieSpawn.new()
	add_child_autofree(sp)
	z.activate({"tier":"walk","health":200,"variant":"miner"},sp,null)
	var names := ZombieClips.attack_names()
	assert_eq(names.size(),11)
	for clip: String in ["swipe_rake_l","swipe_rake_r","swipe_double","swipe_over"]:
		z._enter(Zombie.State.ATTACK,false,clip)
		var sub := z.net_sub_state()
		assert_eq(names[sub-Zombie.ATTACK_SUB_BASE],clip)
		z._enter(Zombie.State.CHASE)
		z._puppet_enter(Zombie.State.ATTACK,sub)
		assert_eq(z._attack_clip,clip)
		assert_ne(z._pick_attack(),clip)
		var side := "Left" if clip.ends_with("_l") else "Right"
		var early := ZombieClips._attack_pose(clip,ZombieClips.ATTACK_WINDUP*0.5)
		var strike := ZombieClips._attack_pose(clip,ZombieClips.ATTACK_WINDUP)
		assert_gt((early[side+"UpperArm"] as Vector3).distance_to(strike[side+"UpperArm"]),0.45)
	z.sever_limb("LeftLowerArm")
	for i: int in 6:
		z._enter(Zombie.State.ATTACK)
		assert_true(z._attack_clip.ends_with("_r"), "uses the surviving arm")
	z.sever_limb("RightUpperArm")
	assert_eq(z._pick_attack(),"headbutt")
	z.deactivate()


func test_committed_rush_and_swipe_arcs() -> void:
	for rushing: bool in [true,false]:
		assert_true(Zombie._in_strike_arc(Vector3.FORWARD,Vector3.FORWARD,rushing))
		assert_false(Zombie._in_strike_arc(Vector3.BACK,Vector3.FORWARD,rushing))
		assert_false(Zombie._in_strike_arc(Vector3.RIGHT,Vector3.FORWARD,rushing))
	var edge := Vector3(0.9,0,-0.4)
	assert_true(Zombie._in_strike_arc(edge,Vector3.FORWARD,false))
	assert_false(Zombie._in_strike_arc(edge,Vector3.FORWARD,true))
