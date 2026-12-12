extends GutTest
## The 2026-12-11 cleanup's efficiency changes keep behaviour:
## - WeaponHolder._copy_part (the dropped mag and the fresh mag of a reload, without Node.duplicate()'s render-thread
##   wait) builds the same tree as duplicate() for every gun's Mag / Rocket, and still uses duplicate() for a part
##   whose shader holds per-instance values (the Ashlight's capsule).
## - ZoneVolume's cached lookups give the first volume in tree order, and follow volumes entering and leaving.


func _same_tree(a: Node, b: Node, path: String) -> void:
	assert_eq(a.get_class(), b.get_class(), path + " class")
	assert_eq(String(a.name), String(b.name), path + " name")
	var a3: Node3D = a as Node3D
	var b3: Node3D = b as Node3D
	if a3 != null and b3 != null:
		assert_true(a3.transform.is_equal_approx(b3.transform), path + " transform")
		assert_eq(a3.visible, b3.visible, path + " visible")
	if a is MeshInstance3D:
		var am: MeshInstance3D = a as MeshInstance3D
		var bm: MeshInstance3D = b as MeshInstance3D
		assert_eq(am.mesh, bm.mesh, path + " mesh")
		assert_eq(am.material_override, bm.material_override, path + " material_override")
		assert_eq(am.material_overlay, bm.material_overlay, path + " material_overlay")
		assert_eq(am.cast_shadow, bm.cast_shadow, path + " cast_shadow")
		assert_eq(am.layers, bm.layers, path + " layers")
		assert_eq(am.transparency, bm.transparency, path + " transparency")
		assert_eq(am.get_surface_override_material_count(), bm.get_surface_override_material_count(), path + " surfaces")
		for i: int in mini(am.get_surface_override_material_count(), bm.get_surface_override_material_count()):
			assert_eq(am.get_surface_override_material(i), bm.get_surface_override_material(i), path + " surface %d" % i)
	assert_eq(a.get_meta_list().size(), b.get_meta_list().size(), path + " metas")
	for k: StringName in b.get_meta_list():
		assert_eq(a.get_meta(k, null), b.get_meta(k), path + " meta " + String(k))
	assert_eq(a.get_child_count(), b.get_child_count(), path + " children")
	for i: int in mini(a.get_child_count(), b.get_child_count()):
		_same_tree(a.get_child(i), b.get_child(i), path + "/" + String(b.get_child(i).name))


func test_copy_part_matches_duplicate_for_every_gun() -> void:
	var ids: Array = (GLData.table("weapons").get("weapons", {}) as Dictionary).keys()
	assert_gt(ids.size(), 20, "the weapon table")
	var fast: int = 0
	var parts: int = 0
	for id: Variant in ids:
		var model: Node3D = WeaponModels.build(StringName(str(id)))
		add_child_autofree(model)
		for part: String in ["Mag", "Rocket"]:
			var src: Node3D = model.get_node_or_null(part) as Node3D
			if src == null:
				continue
			parts += 1
			if WeaponHolder._plain_part(src):
				fast += 1
			var mine: Node3D = WeaponHolder._copy_part(src)
			var theirs: Node3D = src.duplicate() as Node3D
			_same_tree(mine, theirs, "%s/%s" % [id, part])
			mine.free()
			theirs.free()
	assert_gt(parts, 10, "guns with a Mag or Rocket part")
	assert_gt(fast, parts / 2, "most parts take the copy without duplicate() (%d of %d)" % [fast, parts])


func test_capsule_with_instance_uniforms_keeps_duplicate() -> void:
	var model: Node3D = WeaponModels.build(&"ashlight")
	add_child_autofree(model)
	var mag: Node3D = model.get_node_or_null("Mag") as Node3D
	assert_not_null(mag, "the Ashlight's capsule")
	if mag == null:
		return
	var any_uniform: bool = false
	for c: Node in mag.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		any_uniform = any_uniform or WeaponHolder._has_instance_uniforms(mi.material_override)
		if mi.mesh != null:
			for i: int in mi.mesh.get_surface_count():
				any_uniform = any_uniform or WeaponHolder._has_instance_uniforms(mi.get_surface_override_material(i)) \
					or WeaponHolder._has_instance_uniforms(mi.mesh.surface_get_material(i))
	if any_uniform:
		assert_false(WeaponHolder._plain_part(mag), "a capsule with per-instance shader values still goes through duplicate()")
	var copy: Node3D = WeaponHolder._copy_part(mag)
	var dup: Node3D = mag.duplicate() as Node3D
	_same_tree(copy, dup, "ashlight/Mag")
	copy.free()
	dup.free()


func _zone(parent: Node, id: StringName, at: Vector3, sz: Vector3, vacuum: bool = false) -> ZoneVolume:
	var z: ZoneVolume = ZoneVolume.new()
	z.zone_id = id
	z.size = sz
	z.vacuum = vacuum
	z.position = at
	parent.add_child(z)
	return z


func test_zone_cache_order_and_changes() -> void:
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	host.position = Vector3(5000, 0, 5000)   # clear of anything else in the test tree
	var p: Vector3 = host.position + Vector3(0, 1, 0)
	var a: ZoneVolume = _zone(host, &"CLEANUP_A", Vector3.ZERO, Vector3(10, 4, 10))
	_zone(host, &"CLEANUP_B", Vector3.ZERO, Vector3(20, 4, 20), true)
	assert_eq(ZoneVolume.zone_at(get_tree(), p), &"CLEANUP_A", "the first volume in tree order wins")
	assert_false(ZoneVolume.vacuum_at(get_tree(), p), "the first volume's flags")
	host.remove_child(a)
	assert_eq(ZoneVolume.zone_at(get_tree(), p), &"CLEANUP_B", "a volume leaving the tree is dropped")
	assert_true(ZoneVolume.vacuum_at(get_tree(), p), "the next volume's flags")
	host.add_child(a)
	host.move_child(a, 0)
	a.queue_free()
	await get_tree().process_frame
	assert_eq(ZoneVolume.zone_at(get_tree(), p), &"CLEANUP_B", "a freed volume is dropped")
	_zone(host, &"CLEANUP_C", Vector3(0, 0, 30), Vector3(4, 4, 4))
	assert_eq(ZoneVolume.zone_at(get_tree(), host.position + Vector3(0, 1, 30)), &"CLEANUP_C", "a new volume is found")
	assert_eq(ZoneVolume.zone_at(get_tree(), host.position + Vector3(0, 1, 300)), &"", "outside every volume")
	assert_not_null(get_tree().get_first_node_in_group(&"zone_volumes"), "the any-zones check")
