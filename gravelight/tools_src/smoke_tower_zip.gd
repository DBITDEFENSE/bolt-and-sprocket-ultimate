extends Node
## T-294 (the owner: "make it so the player can go up or down ziplines to the watch tower, make sure zombies can get up
## there too"): Map 0's three zip lines and the watchtower, driven the way a person plays: the real Use (the held
## interact action through Player._probe_interactable, the T-293 cone) and the real jump, not interact() called
## directly (smoke_ladders does that part). For each line: the post at the bottom offers the ride up from where a
## player stands round it, looking level at the post or the landing; holding Use there rides up and sets them on the
## top platform; up there, looking level at the line's anchor offers the ride down, holding Use rides it; jump lets
## go both ways. While the tower's yard is shut the post says why. The dead: a pack climbs both ladders to a player on
## the top platform and hits them; a player at each line's landing is reached and hit.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_tower_zip.tscn

const LINES: PackedStringArray = ["YardZip", "InnZip", "BankZip"]

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player


func _ready() -> void:
	ProfileSave.path = "user://_qa_tower_zip_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[tower_zip] %-70s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _zip(name_: String) -> ZipLine:
	for n: Node in get_tree().get_nodes_in_group(&"ziplines"):
		if n.name == name_:
			return n as ZipLine
	return null


func _nav_gap(pos: Vector3) -> Vector2:   # (horizontal, vertical) from the nearest navmesh point
	var near: Vector3 = NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, pos)
	return Vector2(Vector2(pos.x - near.x, pos.z - near.z).length(), pos.y - near.y)


## Stands the player at `at` looking at `pt` (level when `level`).
var _hits: int = 0


func _on_damaged(pid: int, _amount: float) -> void:
	if _p != null and pid == _p.player_id:
		_hits += 1


func _place(at: Vector3, pt: Vector3, level: bool = true) -> void:
	Input.action_release(&"interact")
	Input.action_release(&"jump")
	_p.global_position = at + Vector3(0, 0.05, 0)
	_p.velocity = Vector3.ZERO
	var d: Vector3 = pt - at
	_p.rotation.y = atan2(-d.x, -d.z)
	await _frames(3)
	var eye: Vector3 = _p.camera.global_position
	var dd: Vector3 = pt - eye
	_p.set_look_pitch(0.0 if level else atan2(dd.y, Vector2(dd.x, dd.z).length()))
	await _frames(3)


## Holds the real interact action until `zip` carries the player (or 1.5 s). True when it did.
func _hold_use(zip: ZipLine) -> bool:
	Input.action_press(&"interact")
	var n: int = 0
	while not zip.is_riding(_p) and n < 90:
		await _frames(1)
		n += 1
	Input.action_release(&"interact")
	return zip.is_riding(_p)


func _tap_jump() -> void:
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")


func _until_off(zip: ZipLine, limit_s: float) -> float:
	var n: int = 0
	while zip.is_riding(_p) and n < int(limit_s * 60.0):
		await _frames(1)
		n += 1
	return n / 60.0


func _until_floor(limit_s: float) -> void:
	var n: int = 0
	while not _p.is_on_floor() and n < int(limit_s * 60.0):
		await _frames(1)
		n += 1
	await _frames(20)


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


func _run() -> void:
	Campaign.reset()
	GLBus.player_damaged.connect(_on_damaged)
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	_check(get_tree().get_nodes_in_group(&"ziplines").size() == 3, "three zip lines on Map 0")
	for zn: String in LINES:
		if _zip(zn) == null:
			_check(false, "zip line %s is in the scene" % zn)
			return
	# ---- before the yard is open: the posts say why
	var yz: ZipLine = _zip("YardZip")
	var iz: ZipLine = _zip("InnZip")
	_check(not GameState.is_zone_open(&"YARD"), "the Carters' Yard is shut at the start")
	_check(yz.foot.get_prompt(_p) == yz.top_locked_text and not yz.foot.can_interact(_p), "yard shut: the yard line's post says the winch is locked (%s)" % yz.foot.get_prompt(_p))
	GameState.open_zone(&"GROUNDS")
	await _frames(3)
	await _place(iz.to_pos + Vector3(1.2, 0, 0), Vector3(iz.end_pos.x, 1.6, iz.end_pos.z))
	var it0: Interactable = _p._probe_interactable()
	_check(it0 == iz.foot and _p.prompt_text.contains("winch is locked") and not iz.foot.can_interact(_p),
		"grounds open, yard shut: the inn line's post is found and says why it will not go up (%s)" % _p.prompt_text)
	Input.action_press(&"interact")
	await _frames(40)
	Input.action_release(&"interact")
	_check(not iz.is_riding(_p), "grounds open, yard shut: holding Use there does not skip the yard's door")
	GameState.open_zone(&"YARD")
	await _frames(3)
	for zn2: String in LINES:
		await _line(_zip(zn2))
	await _zombies()
	print("[tower_zip] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[tower_zip]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)


func _line(z: ZipLine) -> void:
	var label: String = String(z.name)
	var deck: Vector3 = z.top_landing()
	_check(deck.is_finite() and absf(deck.y - 12.0) < 0.3, label + ": the ride up's deck is the top platform (%s)" % str(deck))
	_check(z.foot.get_prompt(_p).contains("up to the watchtower"), label + ": the post says 'up to the watchtower' (%s)" % z.foot.get_prompt(_p))
	_check(z.get_prompt(_p).contains("ride the zip line down"), label + ": the anchor says which way it goes (%s)" % z.get_prompt(_p))
	# the post's prompt from round it: 4 distances x 8 sides, looking level at the post and at the landing
	var hits: int = 0
	var tries: int = 0
	var miss: PackedStringArray = []
	for r: float in [0.6, 1.2, 1.8, 2.4]:
		for k: int in 8:
			var ang: float = TAU * k / 8.0
			var at: Vector3 = z.to_pos + Vector3(cos(ang), 0, sin(ang)) * r
			for mode: int in 2:
				var tgt: Vector3 = Vector3(z.end_pos.x, 1.6, z.end_pos.z) if mode == 0 else Vector3(z.to_pos.x, 1.6, z.to_pos.z)
				if Vector2(tgt.x - at.x, tgt.z - at.z).length() < 0.3:
					continue
				await _place(at, tgt)
				if absf(_p.global_position.y - z.to_pos.y) > 0.3 or _p.global_position.distance_to(at) > 0.3:
					continue   # (a fence or a wall stood there)
				tries += 1
				if _p._probe_interactable() == z.foot:
					hits += 1
				else:
					miss.append("%.1f m side %d" % [r, k])
	_check(tries >= 30 and hits == tries, label + ": the post offers the ride up from all round it (%d of %d spots%s)" % [hits, tries, "" if miss.is_empty() else ": missed " + ", ".join(miss)])
	# the real hold at the post, from the side away from the tower, looking at the post: up to the top
	var away: Vector3 = z.end_pos - z.global_position
	away.y = 0.0
	away = away.normalized()
	await _place(z.to_pos + away.rotated(Vector3.UP, 0.6) * 1.6, Vector3(z.end_pos.x, 1.6, z.end_pos.z))
	_check(await _hold_use(z), label + ": holding Use at the post starts the ride up")
	var up_s: float = await _until_off(z, 20.0)
	await _frames(20)
	_check(_p.carry == null and _p.is_on_floor() and _p.global_position.distance_to(deck) < 0.6,
		label + ": rode up in %.1f s and stands on the top platform (%s)" % [up_s, str(_p.global_position.snapped(Vector3(0.01, 0.01, 0.01)))])
	# up there: the anchor is found looking level at it from round the deck spot, and the hold rides down
	var hits2: int = 0
	var tries2: int = 0
	for off: Vector3 in [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
		await _place(deck + off, Vector3(z.global_position.x, deck.y + 1.6, z.global_position.z))
		if absf(_p.global_position.y - deck.y) > 0.3:
			continue
		tries2 += 1
		hits2 += 1 if _p._probe_interactable() == z else 0
	_check(tries2 >= 3 and hits2 == tries2, label + ": on the platform, looking at the line offers the ride down (%d of %d spots)" % [hits2, tries2])
	await _place(deck, Vector3(z.global_position.x, deck.y + 1.6, z.global_position.z))
	_check(await _hold_use(z), label + ": holding Use at the top starts the ride down")
	var down_s: float = await _until_off(z, 20.0)
	await _until_floor(3.0)
	_check(_p.is_on_floor() and _p.global_position.distance_to(z.to_pos) < 0.6, label + ": rode down in %.1f s to its landing" % down_s)
	# jump lets go: on the way down (from the top) and on the way up (from the post)
	await _place(deck, Vector3(z.global_position.x, deck.y + 1.6, z.global_position.z))
	var lg: int = z.let_goes
	if await _hold_use(z):
		await _frames(70)
		await _tap_jump()
		await _until_off(z, 20.0)
		await _until_floor(6.0)
	var gap: Vector2 = _nav_gap(_p.global_position)
	_check(z.let_goes == lg + 1 and _p.is_on_floor() and _p.global_position.y < deck.y - 4.0 and gap.x < 1.4 and gap.y < 1.3,
		label + ": jump on the way down lets go, the rider lands where the dead can reach (at %s, nav gap %s)" % [str(_p.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(gap.snapped(Vector2(0.01, 0.01)))])
	await _place(z.to_pos + away * 1.6, Vector3(z.end_pos.x, 1.6, z.end_pos.z))
	lg = z.let_goes
	if await _hold_use(z):
		await _frames(70)
		await _tap_jump()
		await _until_off(z, 20.0)
		await _until_floor(6.0)
	gap = _nav_gap(_p.global_position)
	_check(z.let_goes == lg + 1 and _p.carry == null and _p.is_on_floor() and gap.x < 1.4 and gap.y < 1.3,
		label + ": jump on the way up lets go, the rider drops back down (at %s)" % str(_p.global_position.snapped(Vector3(0.01, 0.01, 0.01))))


func _zombies() -> void:
	var dir: ZombieDirector = _map.get("director")
	var links: Node = _map.get_node_or_null("ClimbLinks")
	var lower: NavigationLink3D = links.get_node_or_null("Climb_Tower") as NavigationLink3D if links != null else null
	_check(lower != null, "the tower's climb link is in the scene")
	if lower == null:
		return
	var foot: Vector3 = lower.start_position
	var deck: Vector3 = _zip("YardZip").top_landing()
	# a pack of three in the yard, the player on the top platform (rode up there)
	await _place(deck, deck + Vector3(0, 1.6, -3.0))
	# The player stays in god mode: a hit still sends GLBus.player_damaged (amount 0), so the hits are counted without
	# the player ever going down (solo, a downed player ends the match and every later hit is ignored).
	GameState.god_mode = true
	_hits = 0
	var pack: Array[Zombie] = []
	for i: int in 3:
		var zz: Zombie = _raise(foot + Vector3(-2.0 + i * 2.0, 0, -5.0))
		if zz != null:
			pack.append(zz)
	_check(pack.size() == 3, "three zombies rise in the yard")
	var up: Dictionary = {}
	var hit_at: float = -1.0
	var t: float = 0.0
	while t < 120.0 and up.size() < pack.size():
		await _frames(6)
		t += 0.1
		if _hits > 0 and hit_at < 0.0:
			hit_at = t
		for zq: Zombie in pack:
			if zq.is_active() and zq.state != Zombie.State.CLIMB_LINK and absf(zq.global_position.y - deck.y) < 0.6:
				up[zq] = true
	_check(up.size() == pack.size(), "all three dead climbed both ladders onto the top platform (%d of 3 in %.0f s)" % [up.size(), t])
	_check(hit_at > 0.0 and hit_at < 90.0, "the first of them hit the player up there (after %.0f s)" % hit_at)
	dir.kill_all(true)
	await _frames(30)
	# a rider at each landing is reached
	for zn: String in LINES:
		var z: ZipLine = _zip(zn)
		await _place(z.to_pos, z.to_pos + Vector3(0, 1.6, -3.0))
		_hits = 0
		var zl: Zombie = _raise(z.to_pos + (z.global_position - z.to_pos).normalized() * Vector3(1, 0, 1) * 7.0)
		var tl: float = 0.0
		while zl != null and tl < 40.0 and _hits == 0:
			await _frames(6)
			tl += 0.1
		if _hits == 0 and zl != null:
			print("[tower_zip]   diag %s: zombie %s at %s, state %s, %.1f m from the player, downed %s, phase %s" % [zn, zl.enemy_id,
				zl.global_position, zl.state, zl.global_position.distance_to(_p.global_position), _p.downed, GameState.phase])
		_check(_hits > 0, "%s: a zombie reaches a player standing at the landing and hits them (after %.0f s)" % [zn, tl])
		dir.kill_all(true)
		await _frames(30)
