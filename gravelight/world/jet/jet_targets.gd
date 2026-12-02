class_name JetTargets
extends RefCounted
## UPDATE 27 (T-360 contract; T-365 owns and grows this file): everything the jet's weapons can hit and its HUD can
## mark is a node in the group `jet_target` with three methods:
##
##   jet_target_info() -> Dictionary
##       pos: Vector3     world position of its centre
##       vel: Vector3     world velocity (the lead marker, the missile's intercept)
##       radius: float    metres: its hit volume for rounds, the missile's fuse and the bomb sight
##       kind: StringName &"demon", &"v2", &"flak", &"engine", &"gas_cell", &"gondola", &"drogue", &"ground", ...
##       hostile: bool    the HUD marks it with a diamond and its distance (a school drogue is false)
##       lock: bool       a guided missile may lock it
##       lock_mult: float the lock takes this many times longer (a V2: 2.0)
##       air: bool        in the air (false: a ground target, dumb-fire and bombs only)
##       label: String    the HUD's short name ("" = none)
##   take_hit(amount: float, by_player: int, kind: StringName = &"cannon") -> bool
##       true when this hit destroyed it. kinds: &"cannon", &"missile", &"rocket", &"bomb", &"flak", &"explosive"
##   is_alive() -> bool
##
## The owner of a target (the demons, the V2, the airship's parts, the school's drogues) adds it to the group and
## answers these; the weapons, the lock, the HUD and the bots only ever go through this class.

const GROUP: StringName = &"jet_target"


## Every live target in the tree.
static func all(tree: SceneTree) -> Array:
	var out: Array = []
	if tree == null:
		return out
	for n: Node in tree.get_nodes_in_group(GROUP):
		if is_instance_valid(n) and n.is_inside_tree() and n.has_method(&"jet_target_info") \
				and (not n.has_method(&"is_alive") or bool(n.call(&"is_alive"))):
			out.append(n)
	return out


## A target's info with every key present.
static func info(n: Object) -> Dictionary:
	var d: Dictionary = {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "radius": 2.0, "kind": &"", "hostile": true, "lock": true,
		"lock_mult": 1.0, "air": true, "label": ""}
	if n == null or not is_instance_valid(n) or not n.has_method(&"jet_target_info"):
		return d
	var got: Variant = n.call(&"jet_target_info")
	if got is Dictionary:
		for k: Variant in (got as Dictionary).keys():
			d[k] = (got as Dictionary)[k]
	return d


## Hurt a target. True when the hit destroyed it.
static func hit(n: Object, amount: float, by_player: int, kind: StringName = &"cannon") -> bool:
	if n == null or not is_instance_valid(n) or not n.has_method(&"take_hit"):
		return false
	var argc: int = 2
	for m: Dictionary in n.get_method_list():
		if m.get("name", "") == "take_hit":
			argc = (m.get("args", []) as Array).size()
			break
	if argc >= 3:
		return bool(n.call(&"take_hit", amount, by_player, kind))
	return bool(n.call(&"take_hit", amount, by_player))
