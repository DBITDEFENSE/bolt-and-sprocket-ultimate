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
##       remote: bool     (optional, T-365) this node is a mirror of a target another machine simulates (the host, or
##                        the pilot whose demons they are): a hit on it is not applied here but sent through the map's
##                        JetHub (send_target_hit) to the machine that owns it. Such a node must have the same name and
##                        path under the map on every peer.
##   take_hit(amount: float, by_player: int, kind: StringName = &"cannon") -> bool
##       true when this hit destroyed it. kinds: &"cannon", &"missile", &"rocket", &"bomb", &"flak", &"explosive"
##   is_alive() -> bool
##   jet_target_killed() -> void   (optional) a remote mirror's owner says it was destroyed (JetHub.net_target_killed)
##
## The owner of a target (the demons, the V2, the airship's parts, the school's drogues) adds it to the group and
## answers these; the weapons, the lock, the HUD and the bots only ever go through this class.
##
## T-365: the cannon (JetGunnery) resolves its rounds against every target here as well as the dead on the ground; a
## burst (a bomb, a rocket, a missile) calls burst(), which hits every target within its radius plus the target's own;
## the lock (JetLock), the marks (JetTargetHud) and the lead markers read the same list.

const GROUP: StringName = &"jet_target"
const MASK_LOS: int = 1 | (1 << 8)   # the world and the doors (JetFlight.MASK_GROUND): what hides a target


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


## Every live target plus the nodes of `extra` that answer jet_target_info (today's demon list, for a demon added
## before it joined the group), without repeats.
static func all_with(tree: SceneTree, extra: Array) -> Array:
	var out: Array = all(tree)
	for v: Variant in extra:
		if is_instance_valid(v) and v is Node and not out.has(v) and (v as Node).has_method(&"jet_target_info") \
				and (not (v as Node).has_method(&"is_alive") or bool((v as Node).call(&"is_alive"))):
			out.append(v)
	return out


## A target's info with every key present.
static func info(n: Variant) -> Dictionary:
	var d: Dictionary = {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "radius": 2.0, "kind": &"", "hostile": true, "lock": true,
		"lock_mult": 1.0, "air": true, "label": "", "remote": false}
	if not is_instance_valid(n) or not n.has_method(&"jet_target_info"):
		return d
	var got: Variant = n.call(&"jet_target_info")
	if got is Dictionary:
		for k: Variant in (got as Dictionary).keys():
			d[k] = (got as Dictionary)[k]
	return d


static func alive(n: Variant) -> bool:
	if not is_instance_valid(n) or not (n is Node) or not (n as Node).is_inside_tree():
		return false
	return not n.has_method(&"is_alive") or bool(n.call(&"is_alive"))


## Is this node a mirror of a target simulated on another machine (its hits go through the JetHub)?
static func is_remote(n: Variant) -> bool:
	if not is_instance_valid(n) or not n.has_method(&"jet_target_info"):
		return false
	var got: Variant = n.call(&"jet_target_info")
	return got is Dictionary and bool((got as Dictionary).get("remote", false))


## Hurt a target. True when the hit destroyed it (a remote mirror's hit is sent to its owner: false here).
static func hit(n: Variant, amount: float, by_player: int, kind: StringName = &"cannon") -> bool:
	if not is_instance_valid(n) or not n.has_method(&"take_hit"):
		return false
	if is_remote(n) and n is Node:
		var h: JetHub = JetHub.find((n as Node).get_tree())
		if h != null:
			h.send_target_hit(n as Node, amount, by_player, kind)
		return false
	return apply_hit(n, amount, by_player, kind)


## The hit itself on this machine's copy (the hub's handler calls this for a hit that came from another peer).
static func apply_hit(n: Variant, amount: float, by_player: int, kind: StringName = &"cannon") -> bool:
	if not is_instance_valid(n) or not n.has_method(&"take_hit"):
		return false
	var argc: int = 2
	for m: Dictionary in n.get_method_list():
		if m.get("name", "") == "take_hit":
			argc = (m.get("args", []) as Array).size()
			break
	if argc >= 3:
		return bool(n.call(&"take_hit", amount, by_player, kind))
	return bool(n.call(&"take_hit", amount, by_player))


## A burst at `at` (a bomb, a rocket, a missile): every live target within `radius` plus its own radius takes
## `amount` (kind: &"bomb", &"rocket", &"missile", ...). `skip` is left out (the target a missile already hit).
## Vector2i(targets hit, targets destroyed).
static func burst(tree: SceneTree, at: Vector3, radius: float, amount: float, by_player: int, kind: StringName, skip: Object = null) -> Vector2i:
	var hits: int = 0
	var kills: int = 0
	for n: Variant in all(tree):
		if n == skip:
			continue
		var d: Dictionary = info(n)
		if (d["pos"] as Vector3).distance_to(at) <= radius + float(d["radius"]):
			hits += 1
			if hit(n, amount, by_player, kind):
				kills += 1
	return Vector2i(hits, kills)


## Can `from` see `to` (the world, the doors and the open country between)? A world hit within `near_m` of `to`
## counts as seen (a target with its own collider: the airship's parts). `samples`: points along the line at which
## the open country's height is checked (a terrain map's ridges have no colliders).
static func line_clear(ctx: Node3D, from: Vector3, to: Vector3, near_m: float = 2.0, samples: int = 8, exclude: Array = []) -> bool:
	if ctx == null or not ctx.is_inside_tree():
		return true
	var tree: SceneTree = ctx.get_tree()
	var h: JetHub = JetHub.find(tree)
	if h != null and h.terrain:
		for i: int in range(1, samples):
			var p: Vector3 = from.lerp(to, float(i) / float(samples))
			JetPerf.terrain += 1
			if p.y < LandscapeTerrain.ground_height(p.x, p.z):
				return false
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, MASK_LOS)
	if not exclude.is_empty():
		q.exclude = exclude
	var got: Dictionary = ctx.get_world_3d().direct_space_state.intersect_ray(q)
	JetPerf.rays += 1
	if got.is_empty():
		return true
	if (got["position"] as Vector3).distance_to(to) <= near_m:
		return true
	var body := got.get("collider") as AnimatableBody3D
	var owner_node := body.get_parent() if body != null else null
	return owner_node != null and owner_node.has_method(&"jet_lock_point") and bool(owner_node.call(&"jet_lock_point", to))
