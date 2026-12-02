class_name DemonMirror
extends RefCounted
## UPDATE 27 (T-368): the demons in co-op. The machine of the pilot being hunted simulates the Nachtmahre (as since
## T-295: its cannon, its airframe). Every other machine draws a mirror of each: a Nachtmahr with `remote` set, the
## same node name under the map on every peer, no brain, following the owner's snapshots; it is a jet_target (so the
## partner's cannon, lock and marks see it) whose info says "remote": a hit on it goes through JetHub.send_target_hit
## to the owner's machine (T-365's path). The owner sends a compact snapshot a few times a second (JetHub.
## send_demon_snap) and tells when one is gone (send_demon_gone).
##
## snapshot := Array of [name: String, pos: Vector3, vel: Vector3, state: int, hp_frac: float]
## (positions to the centimetre, velocities to a tenth, health to a hundredth: about 60 bytes a demon.)

const GONE_KILLED: int = 1
const GONE_LEFT: int = 0


## One demon as it goes on the wire.
static func pack_one(d: Nachtmahr) -> Array:
	var p: Vector3 = d.global_position
	var v: Vector3 = d.vel
	return [String(d.name), Vector3(snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)),
		Vector3(snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)), d.state, snappedf(d.hp / maxf(1.0, d.max_hp), 0.01)]


## Every live demon of `demons` (nodes that are not mirrors).
static func pack(demons: Array) -> Array:
	var out: Array = []
	for v: Variant in demons:
		if is_instance_valid(v) and v is Nachtmahr and not (v as Nachtmahr).remote and (v as Nachtmahr).is_alive():
			out.append(pack_one(v as Nachtmahr))
	return out


## Is `e` a well-formed entry (the host does not trust a client's bytes)?
static func valid(e: Variant) -> bool:
	if not (e is Array) or (e as Array).size() != 5:
		return false
	var a: Array = e
	return a[0] is String and a[1] is Vector3 and a[2] is Vector3 and a[3] is int and (a[4] is float or a[4] is int) \
			and (a[1] as Vector3).is_finite() and (a[2] as Vector3).is_finite() and String(a[0]).length() <= 40


## Applies a snapshot from machine `owner_pid` under `parent` (the map): makes the mirrors it names that are not here
## yet, moves the rest. `now` is the receiving machine's clock in seconds (a mirror not seen again for mirror_ttl_s
## goes). Returns the mirrors it touched.
static func apply(parent: Node, owner_pid: int, snap: Array, cfg: Dictionary, now: float) -> Array:
	var touched: Array = []
	if parent == null:
		return touched
	var cap: int = int(cfg.get("cap", 6)) * 2
	for e: Variant in snap:
		if touched.size() >= cap:
			break
		if not valid(e):
			continue
		var a: Array = e
		var nm: String = a[0]
		var n: Nachtmahr = parent.get_node_or_null(NodePath(nm)) as Nachtmahr
		if n == null:
			if not nm.begins_with("Demon_"):
				continue
			n = Nachtmahr.new()
			n.remote = true
			n.name = nm
			n.cfg = cfg
			n.owner_pid = owner_pid
			n.max_hp = 1.0
			n.hp = 1.0
			parent.add_child(n)
			n.global_position = a[1]
			n.vel = a[2]
			if (a[2] as Vector3).length() > 1.0:
				n.look_at(n.global_position + (a[2] as Vector3), Vector3.UP)
		if n.remote:
			n.apply_snapshot(a[1], a[2], int(a[3]), float(a[4]), now)
			touched.append(n)
	return touched


## A mirror's owner says demon `nm` is gone: shot down (it tumbles and bursts here too) or simply no longer there.
static func gone(parent: Node, nm: String, killed: bool) -> void:
	if parent == null:
		return
	var n: Nachtmahr = parent.get_node_or_null(NodePath(nm)) as Nachtmahr
	if n == null or not n.remote:
		return
	if killed:
		n.jet_target_killed()
	else:
		n.queue_free()
