extends GutTest
## The whole mine has one static body. A change of floor finish must not
## require a new collider or a second ray on every actor's footfall.
const Line := preload("res://gravelight/world/crossroads_line.gd")


class Walker extends Player:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED


class Ganger extends Zombie:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED


func _fixture() -> Line:
	var line := Line.new()
	line.cfg = {"cart":true,"lift":true}
	for i in Line.PITS:
		var b: Array = Line.BAYS[i]
		line.upper.append(Rect2(b[0],b[1],b[2]-b[0],b[3]-b[1]))
	line.lower.append(Rect2(-6,54,32,14))
	add_child_autofree(line)
	line.add_to_group(&"gallery_surfaces")
	return line


func test_floor_cues_change_across_one_headframe_collider() -> void:
	var line := _fixture()
	var shell := StaticBody3D.new()
	shell.name = "Headframe"
	line.add_child(shell)
	var player := Walker.new()
	player.is_local = false
	line.add_child(player)
	var zombie := Ganger.new()
	line.add_child(zombie)
	var teammate := RemoteBody.new()
	line.add_child(teammate)
	var cases := {
		Vector3(10,-10,61):"wood", Vector3(10,-13.85,61):"stone",
		Vector3(-3,-11.925,58.5):"wood", Vector3(23,-11.925,58.5):"wood",
		Vector3(3.5,-10,54.3):"metal", Vector3(3.5,-10,56):"wood",
		Vector3(-34,-10,61):"metal", Vector3(-37,-10,62):"water",
		Vector3(67,-10,61):"stone", Vector3(69.91,-10,66.3):"metal",
		Vector3(40,-10,71):"stone", Vector3(40,-9.915,71.52):"metal",
		Vector3(40,-10,72):"wood", Vector3(40,-9.915,72.48):"metal",
		Vector3(-65,-9.63,72):"metal", Vector3(40,-10,73):"stone",
	}
	for pos: Vector3 in cases:
		player.position = pos
		zombie.position = pos
		teammate.position = pos
		var sound := "footstep_" + str(cases[pos])
		assert_true(AudioDirector.has_sound(sound), sound)
		assert_eq(SurfaceTable.footstep_key(player._floor_surface(shell)),sound,"player at %s" % pos)
		assert_eq(SurfaceTable.footstep_key(zombie._floor_surface()),sound,"ganger at %s" % pos)
		assert_eq(SurfaceTable.footstep_key(SurfaceTable.gallery_under(teammate)),sound,"teammate at %s" % pos)


func test_surface_override_respects_hall_bounds_and_optional_equipment() -> void:
	var line := _fixture()
	for pos: Vector3 in [Vector3(10,0,61),Vector3(10,-10,41),Vector3(10,-16,61),Vector3(43,-10,61)]:
		assert_eq(line.surface_at(pos),"","original surface lookup at %s" % pos)
	line.cfg.cart = false
	line.cfg.lift = false
	assert_eq(line.surface_at(Vector3(-35,-10,72.48)),"stone")
	assert_eq(line.surface_at(Vector3(3.5,-13.85,56)),"stone")
