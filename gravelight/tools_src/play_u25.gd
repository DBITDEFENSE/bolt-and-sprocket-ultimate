extends Node
## The dev launcher's UPDATE 25 buttons (T-357): the Gun Feel Gym with the player put where the mode says (the mode
## comes from Engine meta "u25_play", set by DevLauncher._press_u25).
##   gym     the spawn
##   panel   Heavy plays, Classic is on the A/B key (hold F2), the tuning panel is open
##   shield  the dummy bay, a step from the staggered dummy
##   dive    a 16 m run-up to the ledge over the 7 m pit (facing it)
## Scene: res://gravelight/tools_src/play_u25.tscn   Args (after --): --mode=<gym|panel|shield|dive> --god

const MODES: Dictionary = {
	"gym": {},
	"panel": {},
	"shield": {"pos": Vector3(23.0, 0.05, 25.6), "yaw": 180.0},
	"dive": {"pos": Vector3(20.0, 0.05, 12.5), "yaw": -90.0},
}
const SETTLE_S: float = 1.6
const BANNER_S: float = 5.0

static var _mode: String = "gym"
static var _god: bool = false
static var _probe: bool = false   # --probe: print where the mode put the player and quit (a headless check)


func _ready() -> void:
	_god = GameState.god_mode
	_mode = str(Engine.get_meta(&"u25_play", "gym"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			_mode = a.substr(7)
		elif a == "--god":
			_god = true
		elif a == "--probe":
			_probe = true
	if not MODES.has(_mode):
		_mode = "gym"
	GameState.bot_count = 0
	Campaign.reset()
	DevLauncher.used = true
	if not GLBus.match_started.is_connected(_on_match_started):
		GLBus.match_started.connect(_on_match_started, CONNECT_ONE_SHOT)
	get_tree().change_scene_to_file.call_deferred(DevLauncher.GYM_SCENE)


static func _on_match_started(_map_id: StringName) -> void:
	GameState.god_mode = _god
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.create_timer(SETTLE_S).timeout.connect(_apply)


static func _local_player(tree: SceneTree) -> Player:
	for n: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_local and not p.is_bot:
			return p
	return null


static func _apply() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var p: Player = _local_player(tree)
	if p == null:
		return
	var row: Dictionary = MODES.get(_mode, {})
	if row.has("pos"):
		p.global_position = row["pos"]
		p.rotation.y = deg_to_rad(float(row["yaw"]))
		p.velocity = Vector3.ZERO
	if _mode == "panel":
		GLFeel.apply_preset("heavy")
		GLFeel.set_ab("heavy", "classic")
		var panel: TuningPanel = tree.get_first_node_in_group(TuningPanel.GROUP) as TuningPanel
		if panel != null:
			panel.open()
	if _probe:
		var panel2: TuningPanel = tree.get_first_node_in_group(TuningPanel.GROUP) as TuningPanel
		print("[play_u25] mode=%s pos=%s yaw=%.0f preset=%s panel_open=%s ab=%s" % [_mode, str(p.global_position.snapped(Vector3(0.01, 0.01, 0.01))),   # literal-ok: a probe print
			rad_to_deg(p.rotation.y), GLFeel.current(), str(panel2 != null and panel2.is_open()), str(GLFeel.ab())])
		tree.quit(0)
		return
	var hud: Node = tree.get_first_node_in_group(&"hud")
	if hud != null and hud.has_method("show_banner"):
		var text: String = {
			"gym": "Gun feel gym: F1 opens the tuning panel. The red board resets the dummies.",
			"panel": "Heavy plays; hold F2 for Classic. Sliders change the feel live (F3 gives the panel the mouse).",
			"shield": "Body shield test: the dummy ahead is staggered. Shove (Alt), then grab it.",
			"dive": "Dive test: sprint toward the pit and dive (P, or sprint + hold crouch). The ramp leads out.",
		}.get(_mode, "")
		hud.call("show_banner", text, BANNER_S)
