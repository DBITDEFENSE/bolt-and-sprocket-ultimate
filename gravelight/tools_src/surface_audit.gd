extends Node
## T-354: what every map's floors resolve to in the shared SurfaceTable (footsteps and brass). Loads each map scene
## without running it, walks its static bodies and adds up the up-facing collision area per (surface, how it was
## decided): "meta" (a surface meta), "body" (a moving body), "rule" (a name rule), "default" (nothing matched, the
## map's default floor), "ground" (an open-air Ground collider, settled by the sky at run time). Prints the share per
## surface and the biggest bodies that fell to the default or to ground, which is where a wrong sound hides.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/surface_audit.tscn [-- map00 map01 ...]

const MAPS: Dictionary = {
	"map00": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
const MIN_AREA: float = 0.5
const TOP: int = 45


func _ready() -> void:
	var only: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args():
		only.append(a)
	for key: String in MAPS.keys():
		if not only.is_empty() and not only.has(key):
			continue
		_audit(key, str(MAPS[key]))
	get_tree().quit(0)


func _audit(key: String, path: String) -> void:
	var ps: PackedScene = load(path) as PackedScene
	var root: Node = ps.instantiate()
	var map_id: StringName = StringName(str(root.get("map_id")))
	var totals: Dictionary = {}     # "surface|how" -> area
	var groups: Dictionary = {}     # "name pattern|surface|how" -> area
	var no_collider: int = 0
	_walk(root, Transform3D.IDENTITY, map_id, totals, groups)
	print("==== %s (%s)" % [key, map_id])
	var keys: Array = totals.keys()
	keys.sort()
	var sum: float = 0.0
	for k: String in keys:
		sum += float(totals[k])
	for k: String in keys:
		print("  %-18s %9.1f m2  %4.1f %%" % [k, float(totals[k]), 100.0 * float(totals[k]) / maxf(sum, 0.001)])
	var rows: Array = []
	for g: String in groups.keys():
		var parts: PackedStringArray = g.split("|")
		if parts[2] in ["default", "ground", "rule"]:
			rows.append([float(groups[g]), g])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for i: int in mini(TOP, rows.size()):
		print("    %8.1f m2  %s" % [float((rows[i] as Array)[0]), str((rows[i] as Array)[1])])
	root.free()
	if no_collider > 0:
		print("  (no collider %d)" % no_collider)


func _walk(n: Node, parent_xf: Transform3D, map_id: StringName, totals: Dictionary, groups: Dictionary) -> void:
	var xf: Transform3D = parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is StaticBody3D or n is AnimatableBody3D:
		var area: float = _up_area(n, xf)
		if area >= MIN_AREA:
			var how: String = _how(n, map_id)
			var surf: String = SurfaceTable.classify(n, map_id)
			if surf == SurfaceTable.GROUND:
				how = "ground"
				surf = SurfaceTable.settle_ground(Vector3.ZERO, null, [], map_id) + "?"
			var tk: String = "%s|%s" % [surf, how]
			totals[tk] = float(totals.get(tk, 0.0)) + area
			var pat: String = _pattern(String(n.name))
			var par: Node = n.get_parent()
			if par != null:
				pat = _pattern(String(par.name)) + "/" + pat
			var gk: String = "%s|%s|%s" % [pat, surf, how]
			groups[gk] = float(groups.get(gk, 0.0)) + area
	for c: Node in n.get_children():
		_walk(c, xf, map_id, totals, groups)


func _how(n: Node, map_id: StringName) -> String:
	for m: Node in [n, n.get_parent()]:
		if m != null and m.has_meta("surface"):
			if SurfaceTable.canonical(str(m.get_meta("surface"))) != "":
				return "meta"
	if n is AnimatableBody3D:
		return "body"
	var lname: String = String(n.name).to_lower()
	var rules: Array = ((SurfaceTable.cfg()["map_rules"] as Dictionary).get(String(map_id), []) as Array) + (SurfaceTable.cfg()["rules"] as Array)
	for r: Variant in rules:
		for h: Variant in (r as Dictionary).get("contains", []):
			if lname.contains(str(h)):
				return "rule"
		for b: Variant in (r as Dictionary).get("begins", []):
			if lname.begins_with(str(b)):
				return "rule"
	return "default"


func _pattern(s: String) -> String:
	var rx: RegEx = RegEx.new()
	rx.compile("\\d+")
	return rx.sub(s, "N", true)


## Up-facing collision area (a floor you could stand on) of a body's shapes.
func _up_area(body: Node, body_xf: Transform3D) -> float:
	var area: float = 0.0
	for c: Node in body.get_children():
		var cs: CollisionShape3D = c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var xf: Transform3D = body_xf * cs.transform
		if cs.shape is BoxShape3D:
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var up: Vector3 = xf.basis.y.normalized()
			if up.y > 0.7:
				area += sz.x * xf.basis.x.length() * sz.z * xf.basis.z.length()
		elif cs.shape is ConcavePolygonShape3D:
			var f: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
			var i: int = 0
			while i + 2 < f.size():
				var a: Vector3 = xf * f[i]
				var b: Vector3 = xf * f[i + 1]
				var d: Vector3 = xf * f[i + 2]
				var nrm: Vector3 = (b - a).cross(d - a)
				var len: float = nrm.length()
				if len > 0.0001 and nrm.y / len > 0.7:
					area += len * 0.5
				i += 3
	return area
