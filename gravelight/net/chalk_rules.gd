class_name ChalkRules
extends RefCounted
## UPDATE 22 section 7 (T-304): where a Chalk Mark may and may not go. Pure over what it is handed (a node, a point,
## a tree), no autoload state, so it is unit-tested against the real Easter egg data (test_chalk_rules).
##   NEVER on an Easter egg surface: the eggs are frozen (data/gravelight/quests/*.json, the U11 egg guard), so the
##   rule reads that data instead of a list kept beside it. Every `group`, every target `class` and every
##   `where {property: "value"}` the quest files name marks a node as an egg part; so does MapState.is_quest_node
##   (notes, pickups, radios, bells, pylons, the altar, phonographs, buildable parts, switchboards). A surface is
##   an egg surface when the thing hit, or one of its parents (UP_LEVELS up), is an egg part, and a point is too
##   close to an egg part (egg_pad_m) or to a lore document (an IntelPickup: the hidden chalk drawings are theirs).
##   NEVER over a prompt: any Interactable's use box (the area its prompt is read from) grown by prompt_pad_m.
## Both refusals say the same thing to the player ("You can't chalk here."): the egg is never hinted at.

const QUESTS_DIR: String = "res://data/gravelight/quests/"
const UP_LEVELS: int = 6

static var _egg: Dictionary = {}


## What the quest files name: {groups: [String], classes: [String], props: [[property, value]]}. Built once.
static func egg_data() -> Dictionary:
	if not _egg.is_empty():
		return _egg
	var groups: Dictionary = {}
	var classes: Dictionary = {}
	var props: Dictionary = {}
	var files: PackedStringArray = DirAccess.get_files_at(QUESTS_DIR)
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUESTS_DIR + f))
		_walk(d, groups, classes, props)
	var plist: Array = []
	for k: Variant in props.keys():
		plist.append(k)
	plist.sort()
	_egg = {"groups": groups.keys(), "classes": classes.keys(), "props": plist.map(func(k: Variant) -> Array: return (k as String).split("\u0001"))}
	(_egg["groups"] as Array).sort()
	(_egg["classes"] as Array).sort()
	return _egg


static func reload() -> void:
	_egg = {}


static func _walk(v: Variant, groups: Dictionary, classes: Dictionary, props: Dictionary) -> void:
	if v is Dictionary:
		var d: Dictionary = v
		for k: Variant in d.keys():
			var x: Variant = d[k]
			if str(k) == "group" and x is String and (x as String) != "":
				groups[x] = true
			elif str(k) == "class" and x is String and (x as String) != "":
				classes[x] = true
			elif str(k) == "where" and x is Dictionary:
				for pk: Variant in (x as Dictionary).keys():
					var pv: Variant = (x as Dictionary)[pk]
					if pv is String and (pv as String) != "":
						props["%s\u0001%s" % [pk, pv]] = true
			_walk(x, groups, classes, props)
	elif v is Array:
		for x2: Variant in (v as Array):
			_walk(x2, groups, classes, props)


## True when `n` is a part of an Easter egg by the quest data (or the engine's own quest-node list).
static func is_egg_node(n: Node) -> bool:
	if n == null:
		return false
	if MapState.is_quest_node(n):
		return true
	var ed: Dictionary = egg_data()
	for g: Variant in ed["groups"]:
		if n.is_in_group(StringName(str(g))):
			return true
	var sc: Variant = n.get_script()
	var names: Dictionary = {}
	while sc is Script:
		var gn: String = (sc as Script).get_global_name()
		if gn != "":
			names[gn] = true
		sc = (sc as Script).get_base_script()
	for c: Variant in ed["classes"]:
		if names.has(str(c)) or n.is_class(str(c)):
			return true
	for pr: Variant in ed["props"]:
		var arr: Array = pr
		if arr.size() == 2 and str(n.get(StringName(str(arr[0])))) == str(arr[1]) and n.get(StringName(str(arr[0]))) != null:
			return true
	return false


## True when the thing a ray hit, or one of its parents, is an egg part.
static func surface_is_egg(collider: Node) -> bool:
	var probe: Node = collider
	for _i: int in UP_LEVELS:
		if probe == null:
			break
		if is_egg_node(probe):
			return true
		probe = probe.get_parent()
	return false


## Whether `point` lies inside a box (centre offset, size) in the space of `xf`, grown by `pad` on every side.
static func in_box(point: Vector3, xf: Transform3D, offset: Vector3, size: Vector3, pad: float) -> bool:
	var local: Vector3 = xf.affine_inverse() * point - offset
	var half: Vector3 = size * 0.5 + Vector3.ONE * pad
	return absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z


## Whether `point` is inside any Interactable's use box (the prompt's area), grown by `pad`.
static func near_prompt(tree: SceneTree, point: Vector3, pad: float) -> bool:
	for n: Node in tree.get_nodes_in_group(&"interactables"):
		var it: Interactable = n as Interactable
		if it == null or not it.is_inside_tree():
			continue
		if in_box(point, it.global_transform, it.interact_offset, it.interact_size, pad):
			return true
	return false


## Whether `point` is within `pad` of an egg part (a node in an egg group or an egg class) or of a lore document.
static func near_egg(tree: SceneTree, point: Vector3, pad: float) -> bool:
	var seen: Dictionary = {}
	for g: Variant in egg_data()["groups"]:
		for n: Node in tree.get_nodes_in_group(StringName(str(g))):
			seen[n] = true
	for n2: Node in tree.get_nodes_in_group(&"interactables"):
		if n2 is IntelPickup or is_egg_node(n2):
			seen[n2] = true
	for k: Variant in seen.keys():
		var n3: Node3D = k as Node3D
		if n3 != null and n3.is_inside_tree() and n3.global_position.distance_to(point) <= pad:
			return true
	return false


## The verdict for a chalk at `point` on `collider`: "" fine, "egg" (an egg surface or next to one), "prompt" (over an
## Interactable's prompt). `cfg` is squad_social.json "chalk".
static func verdict(tree: SceneTree, collider: Node, point: Vector3, cfg: Dictionary) -> String:
	if surface_is_egg(collider) or near_egg(tree, point, float(cfg.get("egg_pad_m", 1.5))):
		return "egg"
	if near_prompt(tree, point, float(cfg.get("prompt_pad_m", 0.7))):
		return "prompt"
	return ""
