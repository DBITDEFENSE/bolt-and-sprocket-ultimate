extends Node
## T-380: the owner's crash on getting into the Ho 229 in a real round (heap corruption, Windows, the separate render
## thread; the log ended before FlightView's "flight profile on"). A real round on Map 0 with the squad's bots, some
## fighting first (bodies, casings, gore, patrols), then every GeometryInstance3D's box is asked for with its path
## printed BEFORE the call (the last line names the node if the engine dies there), then the pilot boards.
## Rendered: WSL + Xvfb only.   -- [--secs=75] [--round=7] [--bots=3] [--nowalk]

var _map: Node3D = null
var _p: Player = null
var secs: float = 75.0
var rnd: int = 7
var bots: int = 3
var walk: bool = true


func _ready() -> void:
	ProfileSave.path = "user://_qa_board_crash_profile.json"   # (never the owner's own profile)
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--round="):
			rnd = int(a.get_slice("=", 1))
		elif a.begins_with("--bots="):
			bots = int(a.get_slice("=", 1))
		elif a == "--nowalk":
			walk = false
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = bots
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	GameState.god_mode = true
	if rnd > 1:
		RoundManager.debug_set_round(rnd)
	print("[probe] round %d, %d bots, fighting for %.0f s" % [RoundManager.round_number if "round_number" in RoundManager else -1, bots, secs])
	await get_tree().create_timer(secs).timeout
	var hub: JetHub = JetHub.find(get_tree())
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	await _frames(5)
	if walk:
		var seen: Dictionary = {}
		var stack: Array[Node] = [_map]
		var n: int = 0
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for ch: Node in node.get_children():
				stack.append(ch)
			var gi: GeometryInstance3D = node as GeometryInstance3D
			if gi == null:
				continue
			var cls: String = gi.get_class()
			if not seen.has(cls):
				seen[cls] = 0
			seen[cls] += 1
			print("[probe] aabb %s %s" % [cls, str(gi.get_path())])
			var box: AABB = gi.global_transform * (gi as VisualInstance3D).get_aabb()
			n += 1
			if not box.size.is_finite():
				print("[probe]   NOT FINITE: %s" % str(box))
		print("[probe] walk done: %d geometry instances, by class %s" % [n, str(seen)])
	await _frames(3)
	hub.set_turnaround(af, 0.0)
	await _frames(2)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	print("[probe] boarding")
	af.interact(_p)
	await _frames(3)
	print("[probe] carried by %s" % str(_p.carry))
	await get_tree().create_timer(8.0).timeout
	print("[probe] RESULT survived the boarding and 8 s")
	get_tree().quit(0)
