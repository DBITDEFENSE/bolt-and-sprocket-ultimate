extends Node
## T-383 (UPDATE 28, the owner: "a chest-high collider nobody can see stands in front of the Crucible on every map"):
## loads one map headless, finds its Crucible and walks a player's capsule at it from 4 m out in front (three lanes:
## the middle and 0.6 m to either side), fires a shot ray and a grenade's sphere at chest height, and prints where each
## stops in the machine's own frame (local -Z is its front; the model's plinth and buttresses stand out to z -1.17, the
## mouth is recessed at -0.81). `--old` refits the
## Crucible's collider the way it was before T-383 (every mesh under the node, the hidden offer holder included), so
## one build shows before and after.
## Prints "[snag] ..." lines and "[snag] RESULT: PASS/FAIL" (PASS: every lane reaches within NEAR_Z of the face).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/crucible_snag_probe.tscn -- --map=map01 [--old]

const MAPS: Dictionary = {
	"map00": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
	"test_range": "res://gravelight/maps/test_range/test_range.tscn",
}
## A capsule that stops further out than this (local z) was stopped by something in front of the machine.
const NEAR_Z: float = -1.55
## A shot or a grenade that stops further out than this hit air.
const SHOT_Z: float = -1.2
const START_Z: float = -4.0
const GRENADE_MASK: int = 1 | (1 << 5) | (1 << 8)

var _key: String = "map01"
var _old: bool = false
var _map: Node3D


func _ready() -> void:
	ProfileSave.path = "user://_qa_snag_probe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_snag_probe_settings.cfg"
	GameState.bot_count = 0
	Campaign.reset()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			_key = a.substr(6)
		elif a == "--old":
			_old = true
	_map = (load(str(MAPS.get(_key, MAPS["map01"]))) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred()


func _run() -> void:
	for i: int in 12:
		await get_tree().physics_frame
	var cr: Crucible = get_tree().get_first_node_in_group(&"crucible") as Crucible
	if cr == null:
		print("[snag] %s: no Crucible" % _key)
		print("[snag] RESULT: FAIL")
		get_tree().quit(1)
		return
	var body: StaticBody3D = null
	for c: Node in cr.get_children():
		if c is StaticBody3D:
			body = c as StaticBody3D
	if _old and body != null:
		ArtCollider.fit(cr, cr, body)   # pre-T-383: no skip
		for i2: int in 3:
			await get_tree().physics_frame
	var lo: float = INF
	var proud: PackedStringArray = []
	for c2: Node in body.get_children():
		var cs: CollisionShape3D = c2 as CollisionShape3D
		if cs == null or cs.is_queued_for_deletion() or not (cs.shape is ConvexPolygonShape3D):
			continue
		var pts: PackedVector3Array = (cs.shape as ConvexPolygonShape3D).points
		var ab: AABB = AABB(cs.transform * pts[0], Vector3.ZERO)
		for p: Vector3 in pts:
			ab = ab.expand(cs.transform * p)
		lo = minf(lo, ab.position.z)
		if ab.position.z < -0.9:
			proud.append("z %.2f..%.2f y %.2f..%.2f x %.2f..%.2f" % [ab.position.z, ab.end.z, ab.position.y, ab.end.y, ab.position.x, ab.end.x])
	if OS.get_cmdline_user_args().has("--hulls"):
		for s: String in proud:
			print("[snag]   a hull out past z -0.9: %s" % s)
	print("[snag] %s%s: Crucible at %s, %d hulls, the collider's front at local z %.2f" % [_key, " (old fit)" if _old else "", cr.global_position, body.get_child_count(), lo])
	var space: PhysicsDirectSpaceState3D = cr.get_world_3d().direct_space_state
	var xf: Transform3D = cr.global_transform
	var ok: bool = true
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	for x: float in [-0.6, 0.0, 0.6]:
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = Player.MASK_MOVE
		q.transform = Transform3D(xf.basis, xf * Vector3(x, 0.93, START_Z))
		q.motion = xf.basis * Vector3(0, 0, -START_Z + 0.5)
		var r: PackedFloat32Array = space.cast_motion(q)
		var stop_z: float = START_Z + (-START_Z + 0.5) * (r[0] if r.size() > 0 else 1.0)
		var good: bool = stop_z >= NEAR_Z
		ok = ok and good
		var who: String = ""
		if r.size() > 1 and r[1] < 1.0:
			var q2: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q2.shape = cap
			q2.collision_mask = Player.MASK_MOVE
			q2.transform = Transform3D(xf.basis, xf * Vector3(x, 0.93, START_Z + (-START_Z + 0.5) * r[1]))
			var info: Dictionary = space.get_rest_info(q2)
			if not info.is_empty():
				var obj: Object = instance_from_id(int(info["collider_id"]))
				var lp: Vector3 = xf.affine_inverse() * (info["point"] as Vector3)
				who = " by %s at local (%.2f, %.2f, %.2f)" % [(obj as Node).get_path() if obj is Node else "?", lp.x, lp.y, lp.z]
		print("[snag]   capsule lane x %+.1f: stops at local z %.2f (the plinth is at -1.17 + the capsule's 0.35)%s  %s" % [x, stop_z, who, "ok" if good else "SNAG"])
	for y: float in [1.0, 1.2, 1.4]:
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(xf * Vector3(0.0, y, START_Z), xf * Vector3(0.0, y, 1.0), WeaponHolder.MASK_SHOT & ~(1 << 3))
		var hit: Dictionary = space.intersect_ray(rq)
		var hz: float = (xf.affine_inverse() * (hit["position"] as Vector3)).z if not hit.is_empty() else 99.0
		var hn: String = str((hit.get("collider") as Node).name) if not hit.is_empty() and hit.get("collider") is Node else "-"
		print("[snag]   shot at %.1f m: hits local z %.2f (%s)" % [y, hz, hn])
		ok = ok and hz >= SHOT_Z
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.06
	var gq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	gq.shape = sph
	gq.collision_mask = GRENADE_MASK
	gq.transform = Transform3D(xf.basis, xf * Vector3(0.0, 1.2, START_Z))
	gq.motion = xf.basis * Vector3(0, 0, -START_Z + 1.0)
	var gr: PackedFloat32Array = space.cast_motion(gq)
	var gz: float = START_Z + (-START_Z + 1.0) * (gr[0] if gr.size() > 0 else 1.0)
	print("[snag]   grenade at 1.2 m: stops at local z %.2f" % gz)
	ok = ok and gz >= SHOT_Z
	print("[snag] RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
