extends SceneTree
## T-361 (UPDATE 27 section 1): lists the candidate takedown spots of each map (tables, bars, counters and desks; open
## fires, braziers, stoves and live cables) from the map scenes' node names, for mapNN.json "takedown_spots". Read
## only: no scene, navmesh or collision changes. Window barricades (group barricades), the hazard traps (group traps),
## walls (a ray) and the shove ledges are found at run time and are not listed here.
## Usage: godot --headless --audio-driver Dummy --path . --script res://gravelight/tools_src/probe_takedown_spots.gd
## Prints one "[spots] mapNN [...]" JSON line per map.

const MAPS: Dictionary = {
	"map00": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
## Name fragments (lower case) per spot kind.
const KINDS: Dictionary = {
	"table": ["table", "bar_counter", "barcounter", "counter", "desk", "workbench", "bench_work", "tresen", "theke"],
	"hazard": ["fire", "brazier", "stove", "furnace", "ofen", "cable_live", "live_wire", "livewire", "sparking"],
}
## Fragments that disqualify a name (a fire extinguisher is no fire, a timetable no table).
const NOT: Array = ["extinguish", "timetable", "stable", "portable", "_fit", "firebreak", "fx", "hull", "light", "lamp", "glow", "smoke", "sound", "audio", "fireplace_off", "marker", "decal", "sign", "poster", "fireman", "firing", "spawn"]
## Spots closer than this to one already listed are the same spot (m).
const MERGE_M: float = 1.6
const RADIUS: Dictionary = {"table": 0.9, "hazard": 1.0}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: String in MAPS.keys():
		var path: String = MAPS[id]
		if not ResourceLoader.exists(path):
			print("[spots] %s missing %s" % [id, path])
			continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var rows: Array = []
		_walk(scene, Transform3D.IDENTITY, rows)
		print("[spots] %s %s" % [id, JSON.stringify(rows)])
		scene.free()
	quit(0)


func _walk(n: Node, parent_xf: Transform3D, rows: Array) -> void:
	var xf: Transform3D = parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
		var name_l: String = String(n.name).to_lower()
		var kind: String = _kind(name_l)
		if kind != "" and (n is MeshInstance3D or n is StaticBody3D or n is CSGShape3D or n.get_child_count() > 0):
			_add(rows, kind, xf.origin, String(n.name))
	for c: Node in n.get_children():
		_walk(c, xf, rows)


func _kind(name_l: String) -> String:
	for bad: String in NOT:
		if name_l.contains(bad):
			return ""
	for k: String in KINDS.keys():
		for frag: String in KINDS[k]:
			if name_l.contains(frag):
				return k
	return ""


func _add(rows: Array, kind: String, at: Vector3, from: String) -> void:
	for r: Variant in rows:
		var d: Dictionary = r as Dictionary
		var a: Array = d["at"] as Array
		if str(d["kind"]) == kind and Vector3(float(a[0]), float(a[1]), float(a[2])).distance_to(at) < MERGE_M:
			return
	rows.append({"kind": kind, "at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)], "r": RADIUS[kind], "from": from})
