extends GutTest
## The GLB masters must resolve in exported builds. Aim, hit sockets and
## the model origin stay fixed even when the camera crosses a detail cut.
const Art := preload("res://gravelight/world/front_armour_art.gd")


func test_heavy_assets_have_matching_hierarchies_and_floor() -> void:
	var configs := GLData.load_json(Art.DATA)
	for kind: String in ["tiger", "is2"]:
		var cfg: Dictionary = configs[kind]
		var folder := Art.FOLDER + kind + "/"
		for file: String in ["LICENSE.txt", "SOURCE.txt"]:
			assert_true(FileAccess.file_exists(folder + file), kind + " " + file)
		var host := Node3D.new()
		add_child_autofree(host)
		var art := Art.build(host,kind) as Art
		assert_not_null(art.model,kind)
		assert_eq(art._levels.size(),3,kind)
		if art.model == null or art._levels.size()!=3:
			continue
		assert_eq(art.wheels.instance_count,2 * int(cfg.wheel_count))
		assert_eq(art.tracks.instance_count,2 * int(cfg.link_count))
		assert_almost_eq(art.muzzle.global_position,Vector3(0,cfg.mantlet[1],cfg.muzzle_z),Vector3.ONE*.002)
		assert_almost_eq(art.rear.global_position,Vector3(0,1.18,cfg.rear_z),Vector3.ONE*.002)
		var rest := art.muzzle.global_position
		art.turret.rotation.y = .52
		art.mantlet.rotation.x = .19
		var aimed := art.muzzle.global_position
		assert_gt(aimed.distance_to(rest),1.)
		var previous := 99999
		for index in 3:
			art._set_level(index)
			assert_almost_eq(aimed,art.muzzle.global_position,Vector3.ONE*.001)
			assert_almost_eq(WorldArt.local_aabb(art.model).position.y,0.0,.003)
			assert_eq(art.tracks.visible_instance_count, -1 if not index else 0)
			var surfaces := 0
			var mapped := true
			for mesh: Mesh in art._levels[index].values():
				surfaces += mesh.get_surface_count()
				mapped = mapped and mesh.has_meta("wo_mapped")
			assert_true(mapped)
			assert_lte(surfaces,int(cfg.lod_surfaces[index]))
			var triangles := WorldArt.triangles(art.model)
			assert_gt(triangles,0)
			assert_lt(triangles,previous)
			assert_lte(triangles,int(cfg.lod_tris[index]))
			previous = triangles
		art._set_level(0)
		art.drive(4.2,.5)
		assert_almost_eq(art._travel,2.1,.0001)
		art.drive(-4.2,.5)
		assert_almost_eq(art._travel,0.,.0001)
