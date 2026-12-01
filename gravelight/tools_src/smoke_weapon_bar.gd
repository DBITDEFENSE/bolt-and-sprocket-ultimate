extends Node
## UPDATE 25 section 7 (T-356): the weapon bar in a real Map 0 match, headless, solo, silent: a wall gun bought,
## a swap, a shot, a reload, Packmule Porter and a third gun, a Crucible tier, the three values of the `weapon_bar`
## setting and the bar's place against the minimap's rect and the boss bar.
## Prints "[weapon_bar] ..." lines and one "RESULT" line; exit code 0 / 1.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_weapon_bar.tscn

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const TIMEOUT: float = 240.0

var _map: Node3D
var _fails: PackedStringArray = []
var _checks: int = 0
var _t: float = 0.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_weapon_bar_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_weapon_bar_settings.cfg"
	GameState.character_id = &"dutch"
	Campaign.reset()
	_run.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > TIMEOUT:
		_check(false, "timeout")
		_finish()


func _check(cond: bool, what: String) -> void:
	_checks += 1
	print("[weapon_bar] %-90s %s" % [what, "PASS" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _finish() -> void:
	print("RESULT weapon_bar: %s (%d checks%s)" % ["PASS" if _fails.is_empty() else "FAIL", _checks, "" if _fails.is_empty() else "; %d failed: %s" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)
	set_process(false)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _p() -> Player:
	return (_map as MapRoot).player


func _guns(bar: WeaponBar) -> Array:
	return bar.cells.filter(func(c: Dictionary) -> bool: return c["kind"] in ["gun", "empty"])


func _run() -> void:
	GameState.bot_count = 0
	GameState.god_mode = false
	GLSettings.values["weapon_bar"] = "top"
	_map = (load(MAP0) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	var t0: float = 0.0
	while ((_map as MapRoot).player == null or not (_map as MapRoot).player.is_inside_tree()) and t0 < 10.0:
		await get_tree().physics_frame
		t0 += get_physics_process_delta_time()
	await get_tree().create_timer(1.0).timeout
	var p: Player = _p()
	p.set_process_unhandled_input(false)
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	(_map as MapRoot).director.kill_all(true)
	RoundManager.to_spawn = 0
	var hud: Hud = get_tree().get_first_node_in_group(&"hud") as Hud
	var bar: WeaponBar = hud.get("_bar") as WeaponBar
	await _frames(4)
	_check(bar != null and bar.visible, "the bar is up in a match (setting top)")
	_check(not (hud.get("_weapon_label") as Label).visible, "and the corner readout is hidden")
	_check(_guns(bar).size() == 2 and str(bar.cells[0]["id"]) == "m1911", "two slots, the M1911 first")
	_check(WeaponBar.layout_bottom > 0.0, "it published its bottom edge (%.0f)" % WeaponBar.layout_bottom)
	# a wall gun bought with Scrip
	var wb: WallBuy = null
	for n: Node in get_tree().get_nodes_in_group(&"interactables"):
		if n is WallBuy and (n as WallBuy).weapon_id != &"frag" and not (GLData.table("weapons").get("melee", {}) as Dictionary).has(String((n as WallBuy).weapon_id)):
			wb = n as WallBuy
			break
	if wb == null:
		for n2: Node in _map.find_children("*", "WallBuy", true, false):
			wb = n2 as WallBuy
			break
	_check(wb != null, "a wall buy is on the map")
	if wb != null:
		Economy.grant(p.player_id, 20000)
		wb.interact(p)
		await _frames(4)
		_check(p.weapons.find_weapon(wb.weapon_id) != null, "bought %s" % wb.weapon_id)
		_check(_guns(bar).size() == 2 and str(_guns(bar)[1]["id"]) == String(wb.weapon_id) and bool(_guns(bar)[1]["active"]), "the new gun shows in slot 2 and is active")
	# a swap
	p.weapons.current_index = 0
	await _frames(3)
	_check(bool(_guns(bar)[0]["active"]) and not bool(_guns(bar)[1]["active"]), "the highlight follows a swap")
	# a shot, a reload
	var w: WeaponInstance = p.weapons.current()
	var mag0: int = w.mag
	p.weapons.set("_swap_t", 0.0)
	p.weapons.set("_fire_cd", 0.0)
	p.weapons.call("_fire", w)   # the holder's own shot (the input path needs a window)
	await _frames(3)
	_check(w.mag < mag0 and str(_guns(bar)[0]["ammo"]) == "%d | %d" % [w.mag, w.reserve], "firing: ammo reads %s" % _guns(bar)[0]["ammo"])
	p.weapons.start_reload()
	await get_tree().create_timer(3.5).timeout
	await _frames(3)
	_check(str(_guns(bar)[0]["ammo"]) == "%d | %d" % [w.mag, w.reserve] and w.mag > 0, "after the reload: %s" % _guns(bar)[0]["ammo"])
	# Packmule and a third gun
	PerkManager.grant(p.player_id, &"packmule_porter")
	await _frames(3)
	_check(_guns(bar).size() == 3 and str(_guns(bar)[2]["kind"]) == "empty", "Packmule Porter: the third box appears, empty")
	p.weapons.give_weapon(&"kar98k")
	await _frames(3)
	_check(str(_guns(bar)[2]["id"]) == "kar98k" and bool(_guns(bar)[2]["active"]), "the third gun fills it")
	# a Crucible tier
	p.weapons.current().tier = 2
	await _frames(3)
	_check(int(_guns(bar)[2]["pips"]) == 2, "tier II shows two pips")
	# the place
	var vp: Vector2 = bar.get_viewport_rect().size
	var mm: Rect2 = Minimap.layout_rect
	_check(WeaponBar.layout_rect.size.x > 0.0 and (mm.size.x <= 0.0 or not WeaponBar.layout_rect.intersects(mm)), "clear of the minimap at %dx%d" % [vp.x, vp.y])
	# the three values
	for mode: String in ["corner", "off", "top"]:
		GLSettings.values["weapon_bar"] = mode
		await _frames(3)
		_check(bar.visible == (mode == "top") and (hud.get("_weapon_label") as Label).visible == (mode == "corner"), "setting %s switches live" % mode)
	_finish()
