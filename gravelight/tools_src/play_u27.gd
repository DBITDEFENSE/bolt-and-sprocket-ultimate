extends Node
## The dev launcher's UPDATE 27 buttons (T-371). The mode comes from Engine meta "u27_play" (DevLauncher._press_u27)
## or `--mode=`:
##   takedown_gym  the Gun Feel Gym at the takedown dummies (open, crippled, back turned, the row of five to chain)
##   jet_easy      Map 0, no zombies: in the Ho 229 on Easy, 150 m over the field heading west (the demons come)
##   autoland      Map 0, no zombies, no demons: on a long final to the strip from the village side; the auto-land key
##   v2            Map 0, no zombies: in the air west of the field heading for the rocket site, the launch sequence begun
##   airship       Map 0, no zombies: in the air on Easy and the airship called (when T-369's encounter is in the build)
##   airship_flak  Map 0, no zombies, on foot by the Inn's flak emplacement: the three emplacements crewed (T-394) and the airship called
## (Flight school has no mode: section 6 was not built, DECISIONS T-366.)
## Scene: res://gravelight/tools_src/play_u27.tscn   Args (after --): --mode=<mode> --god --probe

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const MODES: Dictionary = {
	"takedown_gym": {"scene": GYM, "pos": Vector3(15.0, 0.05, 25.5), "yaw": 0.0},
	"jet_easy": {"scene": MAP0, "jet": true, "back_m": -170.0, "up_m": 150.0, "speed": 80.0, "demons": true},
	"autoland": {"scene": MAP0, "jet": true, "back_m": 750.0, "up_m": 90.0, "speed": 70.0, "demons": false},
	"v2": {"scene": MAP0, "jet": true, "back_m": -170.0, "up_m": 170.0, "speed": 80.0, "demons": false, "east": true},
	"airship": {"scene": MAP0, "jet": true, "back_m": -170.0, "up_m": 180.0, "speed": 80.0, "demons": false},
	# UPDATE 27b (T-379): the fall (500 m over the field on Assisted, demons up: hold the eject key), flak (over the strip's
	# west end at 300 m on Assisted, heading out of the map), bot mode in the jet (as jet_easy, with bot mode switched on)
	"fall": {"scene": MAP0, "jet": true, "back_m": -170.0, "up_m": 500.0, "speed": 90.0, "demons": true, "level": "assisted"},
	"flak": {"scene": MAP0, "jet": true, "back_m": -330.0, "up_m": 300.0, "speed": 100.0, "demons": false, "level": "assisted"},
	"bot_jet": {"scene": MAP0, "jet": true, "back_m": -170.0, "up_m": 150.0, "speed": 80.0, "demons": true, "bot": true},
	# UPDATE 29 (T-394): the flak line bought, the airship called, the player on foot by the emplacement `at` to watch
	"airship_flak": {"scene": MAP0, "flak_line": true, "at": "inn"},
}
const ZONES: Array = [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]
const SETTLE_S: float = 1.6
const BANNER_S: float = 8.0

static var _mode: String = "takedown_gym"
static var _god: bool = false
static var _probe: bool = false   # --probe: print what the mode set up and quit (a headless check)


func _ready() -> void:
	_god = GameState.god_mode
	_mode = str(Engine.get_meta(&"u27_play", "takedown_gym"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			_mode = a.substr(7)
		elif a == "--god":
			_god = true
		elif a == "--probe":
			_probe = true
	if _probe:   # T-380: a headless check must never write the owner's own profile (three --probe runs had bumped its hint counters)
		ProfileSave.path = "user://_qa_play_u27_profile.json"
		ProfileSave.profile = ProfileSave.new_profile()
	if not MODES.has(_mode):
		_mode = "takedown_gym"
	GameState.bot_count = 0
	Campaign.reset()
	DevLauncher.used = true
	if not GLBus.match_started.is_connected(_on_match_started):
		GLBus.match_started.connect(_on_match_started, CONNECT_ONE_SHOT)
	get_tree().change_scene_to_file.call_deferred(str((MODES[_mode] as Dictionary)["scene"]))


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
	var said: String = ""
	if row.has("pos"):
		p.global_position = row["pos"]
		p.rotation.y = deg_to_rad(float(row["yaw"]))
		p.velocity = Vector3.ZERO
		said = "Takedown gym: the dummy ahead is staggered. %s takes it down; press again in the window to chain along the row. The red board resets them." % GLSettings.binding_label(&"takedown", false)
	elif bool(row.get("jet", false)):
		var f: JetFlight = await _airborne(tree, p, row)
		if f == null:
			said = "The Ho 229 could not be boarded."
		else:
			said = _jet_mode(tree, f)
	elif bool(row.get("flak_line", false)):
		said = _flak_line_mode(tree, p, str(row.get("at", "")))
	if _probe:
		var fl: JetFlight = p.carry as JetFlight
		print("[play_u27] mode=%s pos=%s flying=%s level=%s banner=%s" % [_mode, str(p.global_position.snapped(Vector3(0.1, 0.1, 0.1))),   # literal-ok: a probe print
			str(fl != null and fl.phase == JetFlight.Phase.AIR), str(JetAssist.of(fl)) if fl != null else "-", said])
		tree.quit(0)
		return
	var hud: Node = tree.get_first_node_in_group(&"hud")
	if hud != null and hud.has_method("show_banner") and said != "":
		hud.call("show_banner", said, BANNER_S)


## Map 0 with the field open and the jet repaired, the player seated and the jet put in the air where the row says
## (back_m metres before the west-landing threshold along the strip's line, negative = over the strip; up_m over it).
static func _airborne(tree: SceneTree, p: Player, row: Dictionary) -> JetFlight:
	RoundManager.stop()
	var hub: JetHub = JetHub.find(tree)
	var af: Ho229Airframe = tree.current_scene.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if hub == null or af == null:
		return null
	for zn: StringName in ZONES:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	hub.set_turnaround(af, 0.0)
	GLSettings.values["jet_assist_level"] = str(row.get("level", "easy"))
	await tree.physics_frame
	await tree.physics_frame
	p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2   # literal-ok: beside the cockpit, as the smokes board
	await tree.physics_frame
	af.interact(p)
	await tree.physics_frame
	await tree.physics_frame
	var f: JetFlight = p.carry as JetFlight
	if f == null:
		return null
	var strip: Dictionary = af.runway()
	var land: Vector3 = JetAssist.flat(strip["dir"])                      # the take-off heading = landing west on 27
	var thr: Vector3 = (strip["center"] as Vector3) - land * float(strip["length"]) * 0.5
	var fwd: Vector3 = -land if bool(row.get("east", false)) else land
	f.demons_enabled = bool(row.get("demons", true))
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = thr - land * float(row["back_m"]) + Vector3.UP * float(row["up_m"])
	f.s.basis = Basis.looking_at(fwd, Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, float(row["speed"]), f.fm)
	f.s.throttle = 0.6   # literal-ok: a cruise lever for the start; Easy takes the throttle over at once
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * f.s.throttle
	f.s.eng_n = [n, n]
	f.aim_dir = fwd
	f.health = 100.0
	return f


static func _jet_mode(tree: SceneTree, f: JetFlight) -> String:
	match _mode:
		"jet_easy":
			return "Easy: point where you want to go; the jet flies itself there. %s cycles Easy / Assisted / Direct. Demons form up ahead: fire on the lead marker." % JetFlight.key(&"jet_assist_cycle", false)
		"autoland":
			return "Auto-land test: the strip is ahead. Press %s and let go; touch the stick or press it again to take over." % JetFlight.key(&"jet_autoland", false)
		"v2":
			var rl: RocketLaunch = tree.current_scene.find_child("RocketLaunch", true, false) as RocketLaunch
			if rl == null:
				return "The rocket site is not on this map."
			rl.begin_launch(false)
			return "The rocket lifts off in about %d s from the clearing ahead (east). Shoot it down in its slow climb for a free tonic: cannon, or %s for a missile." % [int(float(rl.cfg.get("liftoff_at", 35.0))), JetFlight.key(&"jet_missile", false)]
		"airship":
			return _call_airship(tree)
		"fall":
			return "The fall: hold %s to eject. The canopy opens, then they come: shoot them off with the gun in your hand, and hammer melee if one lands on you." % JetFlight.key(&"jet_bail", false)
		"flak":
			return "Flak: you are on Assisted, heading out of the map. Warning bursts first, then aimed fire; turn back and it stops. On Easy the jet turns home by itself."
		"bot_jet":
			var pb: PlayerBot = PlayerBot.of(tree)
			if pb == null or not pb.set_on(true, "launcher"):
				return "Bot mode could not be switched on here."
			return "Bot mode is flying. %s or any real input takes the jet back." % GLSettings.binding_label(PlayerBot.ACTION, false)
	return ""


## UPDATE 29 (T-394): no zombies, the field open, every flak emplacement crewed at no charge, the player on foot two
## stands out from the emplacement `at` looking up the airship's way in, and the airship called.
static func _flak_line_mode(tree: SceneTree, p: Player, at: String) -> String:
	RoundManager.stop()
	for zn: StringName in ZONES:
		GameState.open_zone(zn)
	var line: FlakLine = FlakLine.find(tree)
	if line == null:
		return "The flak line is not on this map."
	var n: int = FlakLine.dev_buy(tree)
	var g: FlakEmplacement = line.gun_by_id(at)
	if g != null:
		var from: Vector3 = g.stand_point() + g.front() * g.stand_point().distance_to(g.global_position)
		var way_in: Vector3 = (TotenvogelRules.path_point(0.0)[0] as Vector3) - from
		p.global_position = from
		p.rotation.y = atan2(-way_in.x, -way_in.z)
		p.velocity = Vector3.ZERO
	var called: String = _call_airship(tree)
	if not called.begins_with("The airship is coming"):
		return called
	return "The flak line is crewed: %d emplacements fire on the airship by themselves. It comes from the north-east; with all three it comes down in the air in about seven minutes." % n


## The airship's encounter, through its own start call when T-369's class is in the build (looked up by name so this
## file loads without it).
static func _call_airship(tree: SceneTree) -> String:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "TotenvogelEncounter":
			var scr: Script = load(str(c["path"])) as Script
			if scr != null and scr.has_method("dev_start"):
				scr.call("dev_start", tree)
				return "The airship is coming. Bring it down: engines first, then the gondola; bombs on its spine."
	return "The airship is not in this build."
