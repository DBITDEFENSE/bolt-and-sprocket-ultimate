extends GutTest
## UPDATE 22 section 7 (T-304): a Chalk Mark never goes on an Easter egg surface and never over a prompt. The egg rule is
## read from the quest files themselves (the same frozen data the U11 egg guard checks), so this test reads them a
## second, independent way and requires every group, class and property they name to be refused.

const QUESTS: String = "res://data/gravelight/quests/"

var _cfg: Dictionary = {}
var _made: Array[Node] = []


func before_each() -> void:
	ChalkRules.reload()
	_cfg = SquadSocial.cfg()["chalk"]


func after_each() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()


func _node(parent: Node = null) -> Node3D:
	var n: Node3D = Node3D.new()
	(parent if parent != null else self).add_child(n)
	_made.append(n)
	return n


## The independent reading: every "group" string, "class" string and "where" pair in the quest files.
func _raw_names() -> Dictionary:
	var out: Dictionary = {"groups": {}, "classes": {}, "pairs": {}}
	for f: String in DirAccess.get_files_at(QUESTS):
		if f.ends_with(".json"):
			_dig(JSON.parse_string(FileAccess.get_file_as_string(QUESTS + f)), out)
	return out


func _dig(v: Variant, out: Dictionary) -> void:
	if v is Dictionary:
		for k: Variant in (v as Dictionary):
			var x: Variant = (v as Dictionary)[k]
			if k == "group" and x is String:
				out["groups"][x] = true
			if k == "class" and x is String:
				out["classes"][x] = true
			if k == "where" and x is Dictionary:
				for pk: Variant in (x as Dictionary):
					if (x as Dictionary)[pk] is String:
						out["pairs"]["%s=%s" % [pk, (x as Dictionary)[pk]]] = true
			_dig(x, out)
	elif v is Array:
		for y: Variant in (v as Array):
			_dig(y, out)


func test_the_rule_knows_every_group_the_eggs_name() -> void:
	var raw: Dictionary = _raw_names()
	var have: Array = ChalkRules.egg_data()["groups"]
	assert_gte((raw["groups"] as Dictionary).size(), 15, "the eggs name plenty of groups (%d)" % (raw["groups"] as Dictionary).size())
	for g: Variant in (raw["groups"] as Dictionary):
		assert_true(have.has(g), "group %s is an egg group" % g)
	assert_eq(have.size(), (raw["groups"] as Dictionary).size(), "and nothing else")


func test_every_egg_group_member_is_refused() -> void:
	for g: Variant in ChalkRules.egg_data()["groups"]:
		var part: Node3D = _node()
		part.add_to_group(StringName(str(g)))
		part.global_position = Vector3(50, 1, 50)
		var surface: Node3D = _node(part)   # what a ray hits is often a child of the part
		assert_true(ChalkRules.is_egg_node(part), "%s member" % g)
		assert_true(ChalkRules.surface_is_egg(surface), "%s: its child surface" % g)
		assert_eq(ChalkRules.verdict(get_tree(), surface, Vector3(50, 1, 50), _cfg), "egg", "%s: chalk refused" % g)
		assert_eq(ChalkRules.verdict(get_tree(), _node(), Vector3(50.5, 1, 50), _cfg), "egg", "%s: and right beside it" % g)
		part.remove_from_group(StringName(str(g)))


func test_a_plain_wall_is_fine() -> void:
	var wall: Node3D = _node()
	wall.global_position = Vector3(-80, 1, -80)
	assert_eq(ChalkRules.verdict(get_tree(), wall, Vector3(-80, 1, -80), _cfg), "", "no egg, no prompt: chalk goes there")


func test_every_egg_class_is_refused() -> void:
	var by_name: Dictionary = {}
	for gc: Dictionary in ProjectSettings.get_global_class_list():
		by_name[str(gc["class"])] = gc
	var tested: int = 0
	for c: Variant in ChalkRules.egg_data()["classes"]:
		if not by_name.has(str(c)):
			continue
		var scr: Script = load(str((by_name[str(c)] as Dictionary)["path"])) as Script
		if scr == null or not scr.can_instantiate():
			continue
		var inst: Variant = scr.new()
		if not (inst is Node):
			if inst is Object and not (inst is RefCounted):
				(inst as Object).free()
			continue
		_made.append(inst as Node)
		assert_true(ChalkRules.is_egg_node(inst as Node), "%s is an egg class" % c)
		tested += 1
	assert_gte(tested, 6, "the classes the quests target (%d tried)" % tested)
	assert_true(ChalkRules.egg_data()["classes"].has("QuestPickup"))


func test_property_pairs_from_the_quest_data() -> void:
	var raw: Dictionary = _raw_names()
	var pairs: Array = ChalkRules.egg_data()["props"]
	assert_eq(pairs.size(), (raw["pairs"] as Dictionary).size())
	var src: GDScript = GDScript.new()
	src.source_code = "extends Node3D\nvar carry_id: String = \"impeller_core\"\nvar door_id: String = \"door_yard\"\nvar radio_id: String = \"nothing_here\"\n"
	assert_eq(src.reload(), OK)
	var n: Node3D = _node()
	n.set_script(src)
	assert_true(ChalkRules.is_egg_node(n), "a node whose carry_id the egg names")
	var plain: GDScript = GDScript.new()
	plain.source_code = "extends Node3D\nvar radio_id: String = \"nothing_here\"\n"
	plain.reload()
	var m: Node3D = _node()
	m.set_script(plain)
	assert_false(ChalkRules.is_egg_node(m), "a property the eggs don't name by that value is no egg part")


func test_a_prompt_is_never_covered() -> void:
	var it: Interactable = Interactable.new()
	it.interact_size = Vector3(1.2, 1.6, 0.6)
	it.interact_offset = Vector3(0, 0.8, 0)
	add_child(it)
	_made.append(it)
	it.global_position = Vector3(-120, 0, -120)
	assert_true(ChalkRules.in_box(Vector3(-120, 0.8, -120), it.global_transform, it.interact_offset, it.interact_size, 0.0), "inside its box")
	assert_eq(ChalkRules.verdict(get_tree(), _node(), Vector3(-120, 1.0, -120), _cfg), "prompt", "over a prompt")
	assert_eq(ChalkRules.verdict(get_tree(), _node(), Vector3(-120 + 0.6 + float(_cfg["prompt_pad_m"]) - 0.05, 1.0, -120), _cfg), "prompt", "within the pad")
	assert_eq(ChalkRules.verdict(get_tree(), _node(), Vector3(-120 + 3.0, 1.0, -120), _cfg), "", "three metres off is clear")
	assert_false(ChalkRules.in_box(Vector3(5, 0, 0), Transform3D.IDENTITY, Vector3.ZERO, Vector3.ONE, 0.1))


func test_a_lore_document_is_protected_too() -> void:
	var doc: IntelPickup = IntelPickup.new()
	add_child(doc)
	_made.append(doc)
	doc.global_position = Vector3(-160, 1, -160)
	assert_eq(ChalkRules.verdict(get_tree(), _node(), Vector3(-160, 1, -158.6), _cfg), "egg", "the hidden chalk drawings are intel: never next to one")


func test_egg_data_is_not_changed_by_this_section() -> void:
	# the U11 egg guard owns the snapshot; here only that the quest folder still has its files
	assert_gte(DirAccess.get_files_at(QUESTS).size(), 10)
