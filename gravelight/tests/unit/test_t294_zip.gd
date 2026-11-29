extends GutTest
## T-294: the zip lines to the watchtower: the prompts say which way, the post at the bottom is used from round it
## (its use box covers the post), and while the deck up there has nowhere to land the post offers nothing.
## The rest (the real Use on Map 0, the dead on the tower) is smoke_tower_zip.


func test_map00_prompts_say_which_way() -> void:
	var rows: Array = GLData.load_json("res://data/gravelight/map00.json").get("ziplines", [])
	assert_eq(rows.size(), 3)
	for row: Dictionary in rows:
		assert_true(str(row.get("target", "")).begins_with("down"), "%s: the anchor's prompt goes down" % row.get("name"))
		assert_eq(str(row.get("up_target", "")), "up to the watchtower", "%s: the post's prompt names the watchtower" % row.get("name"))
		assert_true(str(row.get("top_locked_text", "")).contains("locked"), "%s: the post says why while the yard is shut" % row.get("name"))


func _line(host: Node3D) -> ZipLine:
	var z: ZipLine = ZipLine.new()
	z.end_pos = Vector3(10.9, 2.75, 0.0)
	z.to_pos = Vector3(10.0, 0.0, 0.0)
	z.position = Vector3(0, 14, 0)
	host.add_child(z)
	return z


func test_the_post_is_inside_the_foot_box() -> void:
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	var z: ZipLine = _line(host)
	assert_not_null(z.foot)
	var cs: CollisionShape3D = null
	for c: Node in z.foot.area.get_children():
		if c is CollisionShape3D:
			cs = c
	assert_not_null(cs)
	var box: BoxShape3D = cs.shape as BoxShape3D
	for pt: Vector3 in [Vector3(10.9, 1.0, 0.0), Vector3(10.0, 1.0, 0.0), Vector3(9.4, 0.3, 0.6)]:
		var loc: Vector3 = cs.global_transform.affine_inverse() * pt
		assert_true(absf(loc.x) <= box.size.x * 0.5 and absf(loc.y) <= box.size.y * 0.5 and absf(loc.z) <= box.size.z * 0.5,
			"%s is inside the post's use box (size %s)" % [str(pt), str(box.size)])


func test_no_deck_no_prompt() -> void:
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	var z: ZipLine = _line(host)   # nothing under the anchor: no deck to land on
	await get_tree().physics_frame
	assert_false(z.top_landing().is_finite())
	assert_eq(z.foot.get_prompt(null), "", "no deck: the post offers nothing")
	assert_false(z.foot.can_interact(null))
