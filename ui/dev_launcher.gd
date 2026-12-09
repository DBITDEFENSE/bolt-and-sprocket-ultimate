class_name DevLauncher
extends Control
## The morning dev menu (PLAY.bat): one button per playable thing, with a skip-to-round field, god mode, the
## survivor, the bot squad and the local-AI bot for GRAVELIGHT. The full game menus are one button away.
## Choices are remembered in the GRAVELIGHT settings file where they already live there (bots, bot_local_ai).

const GL_MAPS: Array = [
	["CLAUDE ZOMBIES — Crossroads Inn (Map 0)", "res://gravelight/maps/map00_crossroads/map00.tscn"],
	["CLAUDE ZOMBIES — Kaltenbrunn (Map 1)", "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"],
	["CLAUDE ZOMBIES — Totenhafen (Map 2)", "res://gravelight/maps/map02_totenhafen/map02.tscn"],
	["CLAUDE ZOMBIES — Map 4 Fernflug, Act I: Werk Thalbach", "res://gravelight/maps/map04_fernflug/map04a.tscn"],
	["CLAUDE ZOMBIES — Test Range (dev)", "res://gravelight/maps/test_range/test_range.tscn"],
	["CLAUDE ZOMBIES — Gun feel gym (checker map)", "res://gravelight/maps/test_gym/test_gym.tscn"],
]
## [label, scene, round, boss id] boss tests: a GRAVELIGHT map started at a late round, the boss summoned in
## front of the player a few seconds in (QuestManager.summon_boss, like the console's `boss`).
const BOSS_TESTS: Array = [
	["Boss test — The Foreman (Kaltenbrunn, round 12)", "res://gravelight/maps/map01_kaltenbrunn/map01.tscn", 12, "foreman"],
	["Boss test — The Screamer (Crossroads Inn, round 8)", "res://gravelight/maps/map00_crossroads/map00.tscn", 8, "screamer"],
	["Boss test — The Cousins (Crossroads Inn, round 10)", "res://gravelight/maps/map00_crossroads/map00.tscn", 10, "cousins"],
]
const BS_LEVELS: Array = [
	["Bolt & Sprocket — Scrapheap Junction", "res://bs/planets/scrapheap/scrapheap.tscn"],
	["Bolt & Sprocket — Rustvane Canyon", "res://bs/planets/rustvane/rustvane.tscn"],
	["Bolt & Sprocket — Nova Plaza", "res://bs/planets/nova_plaza/nova_plaza.tscn"],
	["Bolt & Sprocket — Verdant Sink", "res://bs/planets/verdant/verdant.tscn"],
]
const CHARACTERS: Array = ["dutch", "peg", "deacon", "wren"]

## T-357: this process started on the dev launcher scene: a dev run (GLFeel.dev_run opens the tuning panel).
static var used: bool = false
static var _pending_round: int = 0
static var _pending_god: bool = false
static var _pending_scrip: int = 0
static var _pending_boss: String = ""
static var _pending_squad: bool = false   # T-142: force a relief squad on the next round
static var _pending_power: bool = false   # T-145: power on once the map is up
static var _pending_setpiece: String = ""
static var _egg_before: String = "off"   # U12 "walk the wreck": the egg_mode setting to put back   # UPDATE 10 section 9: a set-piece forced a few seconds after the map is up

## UPDATE 09 section 8 (T-145): the targets of the "Update 09 — online, web, rebuilt maps" buttons, as data so
## smoke_launcher can check that every scene exists and every flag parses without opening a window.
const MAIN_MENU_NEW: String = "res://gravelight/ui/main_menu.tscn"
const MAP02: String = "res://gravelight/maps/map02_totenhafen/map02.tscn"
const MOCK_PORT: int = 28500
const WEB_PORT: int = 8060
const WEB_URL: String = "http://127.0.0.1:8060/"
## [label, act map id, start round] (the round numbers are the same as the "skip to Act" buttons above)
const U09_ACTS: Array = [["Act I", "map04a_thalbach", 1], ["Act II", "map04b_kranich", 15],
	["Act III", "map04c_groomlake", 21], ["Act IV", "map04d_mondlicht", 30]]
const MAP01: String = "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"
## UPDATE 10 section 9: [label, hint, kind, target, round, bots, power, setpiece]. kind "gl" starts `target` (a scene)
## with _start_gl, "act" starts the act id with _start_act, "egg" spawns play_ee_full on the map in `target`. The
## setpiece names what _on_match_started forces a few seconds in (see _force_setpiece); smoke_launcher checks the
## scenes resolve and every setpiece name is known.
const U10_BUTTONS: Array = [
	["Totenhafen — Spring Tide (round 9)", "Map 2 at round 9 with 3 bots, power on: the ninth round is a spring tide (the aprons go under, the piers stay dry; the Pumpenschalter crank shortens it).", "gl", MAP02, 9, 3, true, "spring"],
	["Totenhafen — Letzte Fahrt (watch bots)", "Bot mode plays you with 3 Full Partner bots on Totenhafen: they run the whole egg (power, the cipher, the diesel holds, the key, the curtain, the sail). F6 or any input takes over.", "egg", "map02", 1, 3, true, ""],
	["Totenhafen — sailing finale", "Map 2, power on, the egg skipped to the curtain with the key turned: pull the curtain lever in the pen hall, then use U-1047's helm to cast off; the searchlight tracks her, boarders climb the tanks, the dive at the depth mark.", "gl", MAP02, 5, 3, true, "sail"],
	["PAUL (Kaltenbrunn round 15)", "Kaltenbrunn at round 15 with 3 bots: the reserved round, the headframe shakes, he arrives. Bottles cool him; the clock past 6:00 sends him off until a later round.", "gl", MAP01, 15, 3, false, ""],
	["The Slender (Totenhafen)", "Map 2 at round 25 with 3 bots, power on: the Hafenwaechter's round (keys from everywhere, the lantern at the end of the west catwalk; stay in the lamp pools).", "gl", MAP02, 25, 3, true, ""],
	["Fernflug Act I air raid", "Werk Thalbach at act round 8 (3 bots from the field above): the raid starts 8 s in; sirens, flak, the bomb walk, the roof bay comes down, the breach into the test stands opens.", "act", "map04a_thalbach", 8, -1, false, "air_raid"],
	["Fernflug Act II wing walk", "Der Kranich at act round 18: 5 s in the breach panel tears off and the wing walk opens; climb out of the hatch (UNCLIPPED), clip to a tether post before the next tilt; the wingtip locker.", "act", "map04b_kranich", 18, -1, false, "wing_walk"],
	["Fernflug Act III dust storm", "Groom Lake at act round 24: 10 s in the storm closes the fog to 15 m; the stalkers hunt by sound (walk; a sprint or a shot is heard three times as far).", "act", "map04c_groomlake", 24, -1, false, "dust_storm"],
	["Fernflug Act IV terminator", "Mondlicht at act round 33: 5 s in the terminator stands at 55% (the yard, the concourse and reception are night; the store still day). The heater switch halves the suit strain.", "act", "map04d_mondlicht", 33, -1, false, "terminator"],
]
const U10_SETPIECES: Array = ["spring", "sail", "air_raid", "wing_walk", "dust_storm", "terminator"]
## UPDATE 11 FINISH (T-203): [label, hint, kind, target]. kind "cut" plays a LAZARUS cutscene on its own scene
## (CinemaTheatre, back to this launcher's menu); "crash" starts Map 0 with the rebuilt GRAVELIGHT ONE forced before
## the match start; "hard_truth" starts Map 0 at round 2 with the rule on and a bot bleeding out a few seconds in;
## "review" opens the voice review page (the ElevenLabs takes are marked AI there). smoke_launcher checks the targets.
const U11_MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const U11_BUTTONS: Array = [
	["Prologue — Lazarus Saturday", "Chetverodnevo, April 1930 (about 4 min): the prologue the game plays once before the main menu on first launch. Hold to skip.", "cut", "lazarus_saturday"],
	["Cutscene — Fourth Day (1944)", "East Prussia, October 1944 (about 1:45): the opening of a new campaign, before Map 0's crash.", "cut", "fourth_day"],
	["Cutscene — Staub", "Kaltenbrunn, 20 December 1944 (about 1:15): the campaign's arrival at Kaltenbrunn.", "cut", "staub"],
	["Map 0 — new crash intro", "GRAVELIGHT ONE rebuilt (about 1:25): the C-47 over the front, the dead walking west below, the violet column, the crash; then the inn's match start with 3 bots.", "crash", U11_MAP0],
	["Hard Truth test (bleed-out rises)", "Map 0 at round 2, 3 bots, the fourth-day rule on: 8 s in a bot goes down and bleeds out; 4 s later its body gets up. Put it down for its death crate.", "hard_truth", U11_MAP0],
	["Voice review (ElevenLabs takes)", "The voice review page in your browser: every line with its take; the ElevenLabs takes are marked AI. Your own recordings still replace them line by line.", "review", ""],
]
## UPDATE 12 FINISH (s3, T-209): [label, hint, kind, target]; kind "cut" plays the id on CinemaTheatre (back to this
## launcher). The reel: ids are the archive-reel versions (CinemaArchive: the built clips where they exist, the
## in-engine shots through the film treatment where not). smoke_launcher checks the targets.
const U12_BUTTONS: Array = [
	["Cutscene — Lazarus Saturday (reel)", "The 1930 prologue as an archive film reel (about 4 min): generated clips where you have dropped them in (assets/user_supplied/cutscenes, then tools/cinema/archive_reel.py build), the in-engine shots through the same film look where not. Hold to skip.", "cut", "reel:lazarus_saturday"],
	["Cutscene — Fourth Day (reel)", "October 1944 as an archive film reel (about 1:45): the soft shells, the field graves, the walk west. Clips where they exist, in-engine stand-ins elsewhere.", "cut", "reel:fourth_day"],
	["Cutscene — Staub (reel)", "Kaltenbrunn, 20 December 1944, as an archive film reel (about 1:15): the dust mill, the launch, the wind turning. Clips where they exist, in-engine stand-ins elsewhere.", "cut", "reel:staub"],
	["Look test — every map's style frame", "Tours the UPDATE 12 style-frame camera on every map and the menu with today's grades (data/look/), saving each frame to your user folder (logs/look_test) and opening it at the end. Takes a few minutes; a window opens per map.", "look", "u12_look"],
	["Map 0 — GRAVELIGHT ONE crash intro", "The new C-47 in flight (UPDATE 11 + 12): the dead walking west below, the violet column, the crash; then the inn's match start with 3 bots.", "crash", U11_MAP0],
	["Map 0 — walk the wreck", "Map 0 with no zombies, no bots and god mode, starting in the field by the crashed C-47: walk round it, into the cabin and up to the cockpit.", "walk_wreck", U11_MAP0],
]
## UPDATE 25 (T-357): [label, hint, mode]. Each opens the Gun Feel Gym (map id test_gym) through play_u25.tscn, which
## puts the player where the mode says: "gym" at the spawn; "panel" with Heavy playing, Classic on F2 and the tuning
## panel open; "shield" at the dummy bay next to the staggered dummy (a body shield can be tried); "dive" on a run-up
## to the pit's ledge. smoke_launcher checks that the scene and the modes resolve.
const GYM_SCENE: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const U25_PLAY_SCENE: String = "res://gravelight/tools_src/play_u25.tscn"
const U25_MODES: Array = ["gym", "panel", "shield", "dive"]
const U25_BUTTONS: Array = [
	["Gun feel gym (checker map)", "The grey checker test map: corridor, open room, a ledge over a pit, kerbs and stairs, low walls to mantle, a wall-run wall, a 10 / 25 / 50 m firing lane, a pad for every footstep sound, every gun and perk, five resettable dummy zombies. F1 opens the tuning panel here.", "gym"],
	["Tuning panel — Heavy vs Classic", "The gym with Heavy playing, Classic on the A/B key (hold F2) and the tuning panel open: move a slider and walk, turn and shoot to feel it. F1 closes the panel, F3 gives it the mouse back.", "panel"],
	["Body shield test", "The gym at the dummy bay, a staggered dummy a step away: shove it (Alt) and grab it as a body shield. The dummies reset from the red board (hold use).", "shield"],
	["Dive test", "The gym with a 16 m run-up to the ledge over the 7 m pit: sprint and dive (P, or sprint + hold crouch). The ramp leads back out; the red board resets the dummies.", "dive"],
]
## UPDATE 27 (T-371): [label, hint, mode], each through play_u27.tscn (the takedown gym on the checker map; the others
## on Map 0 with no zombies, the field open, the Ho 229 repaired and the player already in the air on Easy). Flight
## school has no button: section 6 was not built (DECISIONS T-366). smoke_launcher checks the scene and the modes.
const U27_PLAY_SCENE: String = "res://gravelight/tools_src/play_u27.tscn"
const U27_MODES: Array = ["takedown_gym", "jet_easy", "autoland", "v2", "airship", "fall", "flak", "bot_jet", "airship_flak"]
const U27_BUTTONS: Array = [
	["Takedown gym", "The checker map at the takedown dummies: an open (staggered) one, a crippled one, one with its back turned, one each by a wall, a ledge, a table, a brazier and a window, and a row of five to chain. Press the takedown key (4) on an open one, then again in the window. The red board resets them.", "takedown_gym"],
	["Jet — Easy mode, airborne", "Map 0 with no zombies: you are in the Ho 229 at 150 m over the airfield on Easy. Point with the mouse and the jet flies there; K cycles Easy / Assisted / Direct. Demons come: cannon on the lead marker, R fires a missile on a lock, M is the bomb view.", "jet_easy"],
	["Auto-land test", "Map 0 with no zombies or demons: the jet is on a long final to the strip from the village side. Press L and let go: it flies the approach, flares, lands and brakes. The stick or L again takes over.", "autoland"],
	["V2 launch (intercept it)", "Map 0 with no zombies: you are in the air heading for the rocket site and the launch sequence has begun (about 35 s). Shoot the rocket down in its slow climb for a free tonic; miss and a dust cloud covers one zone next round.", "v2"],
	["Airship boss", "Map 0 with no zombies: you are in the air on Easy and the airship Totenvogel is called. Engines first, then the gondola; bombs on the spine.", "airship"],
	# UPDATE 27b (T-379)
	["Eject — the fall", "Map 0 with no zombies: you are at 500 m on Assisted with demons up. Hold Space to eject. Under the canopy the demons come at you one or two at a time: shoot them off, and hammer melee if one lands on you.", "fall"],
	["Flak at the edge", "Map 0 with no zombies: you are on Assisted over the west end of the strip, heading out of the map. Warning bursts, then aimed fire; turn back and it stops.", "flak"],
	["Bot mode flies the jet", "Map 0 with no zombies: as the Easy flight, with bot mode (F6) switched on: it fights the demons and goes home to land. Any real input takes the jet back.", "bot_jet"],
	# UPDATE 29 (T-394)
	["Airship — the flak line bought", "Map 0 with no zombies: you stand by the Inn's flak emplacement, all three emplacements are crewed and the airship Totenvogel is called. The guns turn and fire on it by themselves; with all three and nobody flying it comes down in the air in about seven minutes.", "airship_flak"],
]
## the user args of the two windows of "Host a test lobby (local)": [host, guest]
const HOST_ARGS: Array = ["--mock-online-serve=28500", "--open=online", "--auto-host"]
const GUEST_ARGS: Array = ["--mock-online=28500", "--open=online", "--auto-join"]

var _round: SpinBox
var _god: CheckBox
var _bots: OptionButton
var _ai: CheckBox
var _char: OptionButton
var _status: Label


func _ready() -> void:
	used = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.06, 0.055, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 60
	scroll.offset_top = 30
	scroll.offset_right = -60
	scroll.offset_bottom = -20
	add_child(scroll)
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	col.add_child(MenuKit.label("DEV LAUNCHER", 54, MenuKit.GOLD, true))
	col.add_child(MenuKit.para("Pick something to play. The options below apply to CLAUDE ZOMBIES maps. Esc in a match opens the pause menu; ` (backquote) opens the dev console.", 16, MenuKit.DIM))

	# ---- options row
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	row.add_child(MenuKit.label("Start at round", 18))
	_round = SpinBox.new()
	_round.min_value = 1
	_round.max_value = 100
	_round.value = 1
	_round.custom_minimum_size = Vector2(110, 0)
	row.add_child(_round)
	_god = CheckBox.new()
	_god.text = "God mode"
	row.add_child(_god)
	row.add_child(MenuKit.label("Survivor", 18))
	_char = OptionButton.new()
	for c: String in CHARACTERS:
		_char.add_item(c.capitalize())
	_char.select(0)
	row.add_child(_char)
	row.add_child(MenuKit.label("Bots", 18))
	_bots = OptionButton.new()
	for n: int in 4:
		_bots.add_item("%d" % n)
	_bots.select(clampi(int(GLSettings.values.get("bots", 2)), 0, 3))
	row.add_child(_bots)
	_ai = CheckBox.new()
	_ai.text = "One bot plans its own objectives (Bot AI brain: Settings > Gameplay)"
	_ai.button_pressed = bool(GLSettings.values.get("bot_local_ai", true))
	row.add_child(_ai)

	# ---- the things to play
	col.add_child(_header(Game.GAME_MODE_NAME))
	var first: Button = null
	for m: Array in GL_MAPS:
		var scene: String = str(m[1])
		var mb: Button = MenuKit.button(str(m[0]), func() -> void: _start_gl(scene, int(_round.value)), 22, "ui_confirm")
		col.add_child(mb)
		if first == null:
			first = mb
	col.add_child(_header("Map 4 — Fernflug (campaign mode: the act beacons, carry-over, act-relative rounds)"))
	col.add_child(MenuKit.button("Map 4 — Fernflug (full run: Act I from round 1)", func() -> void: _start_act("map04a_thalbach", 1), 22, "ui_confirm"))
	for act: Array in [["Map 4 — skip to Act II: der Kranich (round 15)", "map04b_kranich", 15], ["Map 4 — skip to Act III: Groom Lake (round 21)", "map04c_groomlake", 21],
			["Map 4 — skip to Act IV: Mondlicht (round 30)", "map04d_mondlicht", 30]]:
		var aid: String = str(act[1])
		var ar: int = int(act[2])
		var built: bool = Campaign.scene_exists(StringName(aid))
		var ab: Button = MenuKit.button(str(act[0]) + ("" if built else "   (not built yet)"), func() -> void: _start_act(aid, ar), 22, "ui_confirm")
		ab.disabled = not built
		col.add_child(ab)
	col.add_child(_header("Boss tests"))
	for b: Array in BOSS_TESTS:
		var bscene: String = str(b[1])
		var br: int = int(b[2])
		var boss: String = str(b[3])
		col.add_child(MenuKit.button(str(b[0]), func() -> void: _start_gl(bscene, br, boss), 22, "ui_confirm"))
	col.add_child(_header("Update 02 tests"))
	col.add_child(MenuKit.button("Map 0 — round 5 (Jakub: the Old Cellar is open, his cage breaks at round 5)", func() -> void: _start_jakub(), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Map 0 — round 10 (the Cousins)", func() -> void: _start_gl("res://gravelight/maps/map00_crossroads/map00.tscn", 10, "cousins"), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Weapon range — ADS check  ( [ / ] cycle guns )", func() -> void: AdsRange.launch(get_tree()), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Kaltenbrunn — Totenglocke test (round 15, god mode)", func() -> void: get_tree().change_scene_to_file("res://gravelight/tools_src/range_totenglocke.tscn"), 22, "ui_confirm"))
	col.add_child(_header("Update 03 bot tests"))
	var map0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
	col.add_child(MenuKit.button("Bot test — Map 0 round 15 (3 bots, you play)", func() -> void: _start_gl(map0, 15, "", 3), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Bot test — Map 0 round 15 (watch: chase camera + AI labels)", func() -> void: _spawn_tool("res://gravelight/tools_src/clip_bots.tscn", ["--shot=train"], false), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Bot test — Cousins round (3 bots, you play)", func() -> void: _start_gl(map0, 10, "cousins", 3), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Bot test — Cousins round (watch)", func() -> void: _spawn_tool("res://gravelight/tools_src/clip_bots.tscn", ["--shot=cousins"], false), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Bot soak (headless, writes CSV to logs/ai_runs/)", func() -> void: _spawn_tool("res://tools_src/ai_soak.tscn", ["--scenario=player3", "--runs=3"], true), 22, "ui_confirm"))
	col.add_child(_header("Update 04 tests"))
	col.add_child(MenuKit.button("Map 0 — Pause map & marks test (3 bots, marks placed, the map open)", func() -> void: _start_tool_scene("res://gravelight/tools_src/play_marks.tscn"), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Kaltenbrunn — Bots Full Partner EE test (3 bots work the egg)", func() -> void: _start_tool_scene("res://gravelight/tools_src/play_ee_full.tscn"), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Armorer's Bench test (Map 0, at the bench, 20,000 Scrip, power on)", func() -> void:
		Engine.set_meta(&"bench_play_map", "map00")
		_start_tool_scene("res://gravelight/tools_src/bench_shots.tscn"), 22, "ui_confirm"))
	col.add_child(_header("Update 05 — art slice (Crossroads Inn)"))
	col.add_child(MenuKit.button("Map 0 — art slice (round 1)", func() -> void: _start_gl(map0, 1), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Map 0 — art slice (round 12, 3 bots)", func() -> void: _start_gl(map0, 12, "", 3), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Weapon viewer — every gun in hand  ( [ / ] cycle guns )", func() -> void: AdsRange.launch(get_tree()), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Character lineup — renders the squad, Jakub, the Cousins, patrons and faces to morning/screenshots/u05/people/", func() -> void:
		_spawn_tool("res://gravelight/tools_src/shots_lineup.tscn", ["--out=" + ProjectSettings.globalize_path("res://morning/screenshots/u05/people")], false), 22, "ui_confirm"))
	col.add_child(_header("Update 06 — voice acting (your recordings replace the computer voices line by line)"))
	col.add_child(MenuKit.button("Voice review page (opens in your browser; close its console window to stop)", func() -> void: _open_voice_review(), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Map 0 — voice test (round 1–3; logs each line's source to logs/voice_test.txt)", func() -> void:
		GLVO.voice_test = true
		_start_gl("res://gravelight/maps/map00_crossroads/map00.tscn", 1), 22, "ui_confirm"))
	col.add_child(_header("Update 08 — tier IV perks, the bots' late kit, bots finish the egg"))
	col.add_child(MenuKit.button("Kaltenbrunn — bots finish the egg (watch: bot mode plays you, 3 Full Partner bots)", func() -> void:
		_spawn_tool("res://gravelight/tools_src/play_ee_full.tscn", ["--botmode", "--bots=3"], false), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Perk tier IV test (50,000 Scrip, power on, round 15)", func() -> void: _start_tool_scene("res://gravelight/tools_src/play_tier4.tscn"), 22, "ui_confirm"))
	col.add_child(MenuKit.button("Round 25 bot kit test (Map 0, round 25, 3 bots)", func() -> void: _start_gl(map0, 25, "", 3), 22, "ui_confirm"))
	col.add_child(_header("Update 09 — a living war (relief squads from the map edge)"))
	col.add_child(MenuKit.button("Relief squad test (Map 0, round 6, a squad forced on the next round)", func() -> void:
		_pending_squad = true
		_start_gl(map0, 6), 22, "ui_confirm"))
	col.add_child(_header("Update 09 — Ledger Lager and the bank on every map"))
	col.add_child(MenuKit.button("Ledger Lager test (Map 0, 20,000 Scrip, power on, round 10)", func() -> void: _start_tool_scene("res://gravelight/tools_src/play_ledger.tscn"), 22, "ui_confirm"))
	col.add_child(_header("Update 09 — online, the web build, the rebuilt maps"))
	_add_u09_buttons(col, map0)
	col.add_child(_header("Update 10 — beyond the inn (Totenhafen's systems, the homage bosses, the Fernflug set-pieces)"))
	_add_u10_buttons(col)
	col.add_child(_header("Update 11 — LAZARUS (the new cutscenes, the fourth-day rule, the ElevenLabs voices)"))
	_add_u11_buttons(col)
	col.add_child(_header("Update 12 — THE LOOK (the archive reels; %s)" % CinemaArchive.summary()))
	_add_u12_buttons(col)
	col.add_child(_header("Update 25 — HEAVY HANDS (the gun feel gym, the live tuning panel, shove, body shield, dive)"))
	_add_u25_buttons(col)
	col.add_child(_header("Update 27 — FINISH HIM, THEN FLY (takedowns, the easier jet, missiles, rocket intercepts, the airship)"))
	_add_u27_buttons(col)
	col.add_child(_header("Muster (your sidearm and Field Habits; saved per survivor, used by every match)"))
	col.add_child(MenuKit.button("Muster — pick the sidearm and Field Habits for the survivor above", func() -> void: add_child(MenuMuster.new(CHARACTERS[_char.selected])), 22, "ui_confirm"))
	col.add_child(_header("Bot mode (an AI plays your survivor; F6 or any input takes over)"))
	col.add_child(MenuKit.button("Bot mode — Map 0 (bots from the field above)", func() -> void:
		GameState.bot_count = BotConfig.clamp_bots(BotConfig.cfg(), _bots.selected)
		_start_tool_scene("res://gravelight/tools_src/play_botmode.tscn"), 22, "ui_confirm"))
	col.add_child(_header("Bolt & Sprocket"))
	for l: Array in BS_LEVELS:
		var lscene: String = str(l[1])
		col.add_child(MenuKit.button(str(l[0]), func() -> void: _start_bs(lscene), 22, "ui_confirm"))
	col.add_child(_header("Menus"))
	col.add_child(MenuKit.button("The full game menu (Terms & Conditions hub)", func() -> void: get_tree().change_scene_to_file("res://ui/main_menu.tscn"), 22))
	col.add_child(MenuKit.button(Game.GAME_MODE_NAME + " menu (characters, campaign, archive)", func() -> void: get_tree().change_scene_to_file("res://gravelight/ui/main_menu.tscn"), 22))
	col.add_child(MenuKit.button("Quit", func() -> void: get_tree().quit(), 22, "ui_back"))
	_status = MenuKit.para("", 16, MenuKit.VIOLET)
	col.add_child(_status)
	first.grab_focus.call_deferred()


## One hint label under each button, so the launcher says what a button does without opening it.
func _hinted(col: Control, text: String, hint: String, action: Callable) -> Button:
	var b: Button = MenuKit.button(text, action, 22, "ui_confirm")
	b.tooltip_text = hint
	col.add_child(b)
	col.add_child(MenuKit.para(hint, 16, MenuKit.DIM))
	return b


## UPDATE 09 section 8 (T-145).
func _add_u09_buttons(col: Control, _map0: String) -> void:
	_hinted(col, "Online lobby", "The new main menu opened straight on Play > Online (Quick Match, Create, Browse, Join by code).", func() -> void:
		MenuLobby.open_request = "online"
		get_tree().change_scene_to_file(MAIN_MENU_NEW))
	_hinted(col, "Host a test lobby (local)", "Two windows on this PC: one serves a local lobby relay and creates a lobby, the other opens Browse. No internet needed.",
		func() -> void: _host_test_lobby())
	_hinted(col, "Web build (serve locally)", "Builds build/web if it is missing (the first build takes minutes), serves it on %s and opens your browser there." % WEB_URL,
		func() -> void: _serve_web())
	_hinted(col, "Totenhafen — rebuilt", "Map 2 at round 5 with 3 bots, power on (the rebuilt harbour: walk the new routes).", func() -> void:
		_pending_power = true
		_start_gl(MAP02, 5, "", 3))
	col.add_child(MenuKit.label("Fernflug — rebuilt (each act; bots, survivor and god mode from the fields above)", 20, MenuKit.PAPER, false))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for act: Array in U09_ACTS:
		var aid: String = str(act[1])
		var ar: int = int(act[2])
		var ab: Button = MenuKit.button("%s (round %d)" % [str(act[0]), ar], func() -> void: _start_act(aid, ar), 22, "ui_confirm")
		ab.tooltip_text = "Fernflug %s as rebuilt, in campaign mode with the act's arrival kit." % str(act[0])
		ab.disabled = not Campaign.scene_exists(StringName(aid))
		row.add_child(ab)
	col.add_child(MenuKit.para("Each act opens in campaign mode with its arrival kit; Acts II to IV start with the launcher's Scrip for that round.", 16, MenuKit.DIM))
	_hinted(col, "Main menu (new)", "The rebuilt CLAUDE ZOMBIES main menu (the 3D inn scene, Play / Muster / Archive / Extras).",
		func() -> void: get_tree().change_scene_to_file(MAIN_MENU_NEW))


## UPDATE 11 FINISH: the six buttons the work order names, from U11_BUTTONS.
func _add_u11_buttons(col: Control) -> void:
	for b: Array in U11_BUTTONS:
		var btn: Button = _hinted(col, str(b[0]), str(b[1]), func() -> void: _press_u11(b))
		if str(b[2]) in ["crash", "hard_truth"]:
			btn.disabled = not ResourceLoader.exists(str(b[3]))


func _press_u11(b: Array) -> void:
	var kind: String = str(b[2])
	var target: String = str(b[3])
	match kind:
		"cut":
			CinemaTheatre.play_ids(get_tree(), [target], "launcher")
		"crash":
			LazarusCinema.force_ids = ["gravelight_one"]
			_start_gl(target, 1, "", 3)
		"hard_truth":
			GLSettings.values[HardTruth.SETTING] = "on"   # this session only (not saved)
			_pending_setpiece = "hard_truth"
			_start_gl(target, 2, "", 3)
		"review":
			_open_voice_review()


## UPDATE 25 (T-357): the four gym buttons, from U25_BUTTONS (in this process, through play_u25.tscn).
func _add_u25_buttons(col: Control) -> void:
	for b: Array in U25_BUTTONS:
		var btn: Button = _hinted(col, str(b[0]), str(b[1]), func() -> void: _press_u25(str(b[2])))
		btn.disabled = not ResourceLoader.exists(GYM_SCENE) or not ResourceLoader.exists(U25_PLAY_SCENE)


func _press_u25(mode: String) -> void:
	Engine.set_meta(&"u25_play", mode)
	used = true
	_start_tool_scene(U25_PLAY_SCENE)


## UPDATE 27 (T-371): the buttons from U27_BUTTONS (in this process, through play_u27.tscn).
func _add_u27_buttons(col: Control) -> void:
	for b: Array in U27_BUTTONS:
		var btn: Button = _hinted(col, str(b[0]), str(b[1]), func() -> void: _press_u27(str(b[2])))
		btn.disabled = not ResourceLoader.exists(U27_PLAY_SCENE) or not ResourceLoader.exists(GYM_SCENE if str(b[2]) == "takedown_gym" else U11_MAP0)


func _press_u27(mode: String) -> void:
	Engine.set_meta(&"u27_play", mode)
	used = true
	_start_tool_scene(U27_PLAY_SCENE)


## UPDATE 12 FINISH: the buttons from U12_BUTTONS ("cut" plays on the theatre like the U11 ones).
func _add_u12_buttons(col: Control) -> void:
	for b: Array in U12_BUTTONS:
		var btn: Button = _hinted(col, str(b[0]), str(b[1]), func() -> void: _press_u12(b))
		if str(b[2]) == "cut":
			btn.disabled = not CinemaArchive.is_known(str(b[3]))
		elif str(b[2]) in ["crash", "walk_wreck"]:
			btn.disabled = not ResourceLoader.exists(str(b[3]))


func _press_u12(b: Array) -> void:
	match str(b[2]):
		"look":
			# The capture tool in its own (visible) window: the style-frame set, frames into user://look_test.
			var out: String = ProjectSettings.globalize_path("user://look_test")
			OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"),
				"res://tools_src/capture.tscn", "--", "--set=%s" % str(b[3]), "--out=%s" % out, "--open-after"])
			_status.text = "Look test running in its own window; the frames land in %s" % out
		"walk_wreck":
			_egg_before = str(GLSettings.values.get("egg_mode", "off"))
			GLSettings.values["egg_mode"] = "none"   # this match only (T-181 Easter Egg Mode: no zombies); put back below
			_pending_setpiece = "walk_wreck"
			_start_gl(str(b[3]), 1, "", 0)
		_:
			_press_u11(b)


## UPDATE 10 section 9: one button per set-piece the work order names, from U10_BUTTONS.
func _add_u10_buttons(col: Control) -> void:
	for b: Array in U10_BUTTONS:
		var kind: String = str(b[2])
		var target: String = str(b[3])
		var btn: Button = _hinted(col, str(b[0]), str(b[1]), func() -> void: _press_u10(b))
		if kind == "act":
			btn.disabled = not Campaign.scene_exists(StringName(target))
		elif kind == "gl":
			btn.disabled = not ResourceLoader.exists(target)


func _press_u10(b: Array) -> void:
	var kind: String = str(b[2])
	var target: String = str(b[3])
	var rnd: int = int(b[4])
	var bots: int = int(b[5])
	var power: bool = bool(b[6])
	var piece: String = str(b[7])
	if kind == "gl":
		_pending_power = power
		_pending_setpiece = piece
		_start_gl(target, rnd, "", bots)
	elif kind == "act":
		_pending_setpiece = piece
		_start_act(target, rnd)
	elif kind == "egg":
		var args: Array = ["--botmode", "--bots=%d" % bots, "--map=" + target]
		if power:
			args.append("--power")
		if _god.button_pressed:
			args.append("--god")
		_spawn_tool("res://gravelight/tools_src/play_ee_full.tscn", args, false)


## The set-piece a U10 button asked for, forced a few seconds after the map is up (the same entry points the
## smokes use): the spring tide, the egg skipped to the curtain, the air raid, the wing walk, the dust storm, the
## terminator at 55%.
static func _force_setpiece(piece: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	match piece:
		"walk_wreck":   # U12: stand in the field west of GRAVELIGHT ONE (the capture set's "wreck" camera spot)
			GLSettings.values["egg_mode"] = _egg_before   # the match already took "none" at its start
			for n: Node in tree.get_nodes_in_group(&"players"):
				if (n as Player).is_local:
					(n as Player).global_position = Vector3(40.0, 1.0, 6.0)
		"spring":
			var tide: TideController = tree.get_first_node_in_group(&"tide") as TideController
			if tide != null:
				tide.force_stage(&"spring", 240.0)
		"sail":
			QuestManager.debug_skipto(&"map02_letzte_fahrt", &"s8_curtain")
			GameState.set_flag(&"lf_key_turned", true)
			var hud: Node = tree.get_first_node_in_group(&"hud")
			if hud != null and hud.has_method("show_banner"):
				hud.call("show_banner", "LETZTE FAHRT: pull the curtain lever, then the helm", 5.0)
		"air_raid":
			var raid: Node = tree.get_first_node_in_group(&"a1_raid")
			if raid != null and raid.has_method("start_raid"):
				raid.call("start_raid")
		"wing_walk":
			var ww: Node = tree.get_first_node_in_group(&"wing_walks")
			if ww != null and ww.has_method("open_now"):
				ww.call("open_now")
		"dust_storm":
			var gc: Node = tree.get_first_node_in_group(&"groom_controller")
			if gc != null and gc.has_method("debug_storm_on"):
				gc.call("debug_storm_on")
		"terminator":
			var t: Node = tree.get_first_node_in_group(&"terminator")
			if t != null and t.has_method("debug_progress"):
				t.call("debug_progress", 0.55)
		"hard_truth":
			_force_hard_truth(tree)


## UPDATE 11: a squad bot (not a companion) goes down and its bleed-out clock runs out, so the fourth-day rule lays its
## body; nobody needs to stand by. The same steps as smoke_hard_truth.
static func _force_hard_truth(tree: SceneTree) -> void:
	var root: MapRoot = tree.current_scene as MapRoot
	if root == null or root.session == null:
		return
	var bot: Player = null
	for n: Node in tree.get_nodes_in_group(&"bots"):
		var p: Player = n as Player
		if p != null and not p.is_companion and root.session.coop.is_alive(p.player_id):
			bot = p
			break
	if bot == null:
		return
	var god: bool = GameState.god_mode
	GameState.god_mode = false
	bot.take_hit(99999.0, null)
	GameState.god_mode = god
	tree.create_timer(0.5).timeout.connect(func() -> void:
		if root.session.coop.is_downed(bot.player_id):
			(root.session.coop.players[bot.player_id] as Dictionary)["bleed"] = 0.05
			(root.session.coop.players[bot.player_id] as Dictionary)["reviver"] = 0
		var hud: Node = tree.get_first_node_in_group(&"hud")
		if hud != null and hud.has_method("show_banner"):
			hud.call("show_banner", "HARD TRUTH: a teammate bled out. The fourth second...", 5.0))


## Two game windows over the local mock relay: the host serves the relay and creates a public lobby, the guest
## (started 3 s later, once the relay listens) opens Browse. Both use the main menu with the --open=online /
## --auto-host / --auto-join flags (MenuLobby), silent only if you mute them: these are real windows.
func _host_test_lobby() -> void:
	var host_pid: int = _spawn_main_menu(HOST_ARGS)
	if host_pid <= 0:
		_status.text = "Could not start the host window."
		return
	_status.text = "Host window started (pid %d, relay on port %d); the guest window opens in 3 s." % [host_pid, MOCK_PORT]
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		var gp: int = _spawn_main_menu(GUEST_ARGS)
		_status.text = ("Host pid %d and guest pid %d are open: the guest is in Browse, join the lobby from there." % [host_pid, gp]) \
			if gp > 0 else "Could not start the guest window.")


func _spawn_main_menu(args: Array) -> int:
	var argv: PackedStringArray = ["--path", ProjectSettings.globalize_path("res://"), MAIN_MENU_NEW, "--"]
	for a: Variant in args:
		argv.append(str(a))
	return OS.create_process(OS.get_executable_path(), argv, false)


## The shell command that builds (when build/web/index.html is missing) and serves the web build: for a console window.
static func web_command(have_build: bool) -> String:
	return ("" if have_build else "tools/build_web.sh && ") + "tools/serve_web.sh --port=%d" % WEB_PORT


func _bash_path() -> String:
	for p: String in ["C:/Program Files/Git/bin/bash.exe", "C:/Program Files/Git/usr/bin/bash.exe"]:
		if FileAccess.file_exists(p):
			return p
	return "bash"


## Builds if needed, serves build/web in a console window and opens the browser once the port answers (polled for
## up to 30 minutes, since the first build takes minutes).
func _serve_web() -> void:
	var root: String = ProjectSettings.globalize_path("res://")
	var have: bool = FileAccess.file_exists(root.path_join("build/web/index.html"))
	var cmd: String = "cd \"%s\" && %s" % [root, web_command(have)]
	var pid: int = OS.create_process(_bash_path(), ["-c", cmd], true)
	if pid <= 0:
		_status.text = "Could not start bash (Git Bash is needed): run tools/build_web.sh and tools/serve_web.sh by hand."
		return
	_status.text = ("Serving build/web on %s (console pid %d); the browser opens when it answers." % [WEB_URL, pid]) if have \
		else "Building the web build (first time: minutes, see the console, pid %d); the browser opens at %s when it is served." % [pid, WEB_URL]
	_open_when_up()


func _open_when_up() -> void:
	for i: int in 900:
		await get_tree().create_timer(2.0).timeout
		if not is_inside_tree():
			return
		var p: StreamPeerTCP = StreamPeerTCP.new()
		if p.connect_to_host("127.0.0.1", WEB_PORT) == OK:
			for k: int in 5:
				await get_tree().create_timer(0.1).timeout
				p.poll()
				if p.get_status() != StreamPeerTCP.STATUS_CONNECTING:
					break
			var up: bool = p.get_status() == StreamPeerTCP.STATUS_CONNECTED
			p.disconnect_from_host()
			if up:
				OS.shell_open(WEB_URL)
				_status.text = "Opened %s in your browser." % WEB_URL
				return


func _header(text: String) -> Label:
	var l: Label = MenuKit.label(text, 26, MenuKit.INK, true)
	return l


func _start_gl(scene: String, start_round: int, boss: String = "", force_bots: int = -1) -> void:
	if not ResourceLoader.exists(scene):
		_status.text = "Missing scene: %s" % scene
		return
	var bots: int = _bots.selected if force_bots < 0 else force_bots
	GLSettings.set_value("bots", bots)
	GLSettings.set_value("bot_local_ai", _ai.button_pressed)
	GameState.character_id = StringName(CHARACTERS[_char.selected])
	GameState.bot_count = BotConfig.clamp_bots(BotConfig.cfg(), bots)
	GameState.bot_skill = str(GLSettings.values.get("bot_skill", "regular"))
	GameState.bot_ai_mode = BotConfig.ai_mode_from_settings(GLSettings.values, GameState.bot_count)
	Campaign.reset()
	LazarusCinema.skip_next = true   # T-203: the quick map buttons drop you straight in (the crash intro has its own button)
	_pending_round = start_round
	_pending_god = _god.button_pressed
	_pending_scrip = scrip_for_round(start_round)
	_pending_boss = boss
	if not GLBus.match_started.is_connected(DevLauncher._on_match_started):
		GLBus.match_started.connect(DevLauncher._on_match_started, CONNECT_ONE_SHOT)
	get_tree().change_scene_to_file(scene)


## UPDATE 07: a Map 4 act in campaign mode (Campaign.begin_at): the act's beacon exists, the rounds are
## act-relative, and a skip past round 1 lands with the act's arrival kit (campaign.json "arrival_kits") plus
## the launcher's Scrip for that round. Bots, survivor and god mode from the fields above.
func _start_act(map_id: String, start_round: int) -> void:
	var scene: String = Campaign.scene_for(StringName(map_id))
	if not ResourceLoader.exists(scene):
		_status.text = "Missing scene: %s" % scene
		return
	var bots: int = _bots.selected
	GLSettings.set_value("bots", bots)
	GLSettings.set_value("bot_local_ai", _ai.button_pressed)
	GameState.character_id = StringName(CHARACTERS[_char.selected])
	GameState.bot_count = BotConfig.clamp_bots(BotConfig.cfg(), bots)
	GameState.bot_skill = str(GLSettings.values.get("bot_skill", "regular"))
	GameState.bot_ai_mode = BotConfig.ai_mode_from_settings(GLSettings.values, GameState.bot_count)
	var kit: Dictionary = Campaign.arrival_kit(StringName(map_id)) if start_round > 1 else {}
	if not kit.is_empty() and not kit.has("scrip"):
		kit["scrip"] = scrip_for_round(start_round)
	Campaign.begin_at(StringName(map_id), start_round, kit)
	_pending_round = 0
	_pending_scrip = 0
	_pending_boss = ""
	_pending_god = _god.button_pressed
	if not GLBus.match_started.is_connected(DevLauncher._on_match_started):
		GLBus.match_started.connect(DevLauncher._on_match_started, CONNECT_ONE_SHOT)
	get_tree().change_scene_to_file(scene)


func _start_bs(scene: String) -> void:
	if not ResourceLoader.exists(scene):
		_status.text = "Missing scene: %s" % scene
		return
	BS.god_mode = _god.button_pressed
	BSLevel.pending_cutscene = ""
	get_tree().change_scene_to_file(scene)


## Map 0 with the Old Cellar open, round 4 next (Jakub's breakout is round 5): the survivor, bots and god mode
## from the fields above (gravelight/tools_src/play_jakub.gd reads them from GameState).
func _start_jakub() -> void:
	var bots: int = _bots.selected
	GLSettings.set_value("bots", bots)
	GameState.character_id = StringName(CHARACTERS[_char.selected])
	GameState.bot_count = BotConfig.clamp_bots(BotConfig.cfg(), bots)
	GameState.god_mode = _god.button_pressed
	Campaign.reset()
	get_tree().change_scene_to_file("res://gravelight/tools_src/play_jakub.tscn")


## Opens an Update 04 test scene in this process with the survivor and god mode from the fields above (each scene
## sets its own bots, Scrip and setup).
## Serves voice_review/ on http://127.0.0.1:8765 (a console window; close it to stop) and opens the browser (T-101).
func _open_voice_review() -> void:
	var root: String = ProjectSettings.globalize_path("res://")
	var py: String = root.path_join("tools/venv/Scripts/python.exe")
	if not FileAccess.file_exists(py):
		py = root.path_join("tools/venv/bin/python")
	if not FileAccess.file_exists(py):
		py = "python"
	OS.create_process(py, [root.path_join("tools/voice/review.py")], true)


func _start_tool_scene(scene: String) -> void:
	GameState.character_id = StringName(CHARACTERS[_char.selected])
	GameState.god_mode = _god.button_pressed
	Campaign.reset()
	get_tree().change_scene_to_file(scene)


## Runs a tool scene in a second Godot process (this one keeps the launcher): windowed to watch it, or
## headless and silent for a soak (its results land in the project's logs/ folder).
func _spawn_tool(scene: String, args: Array, headless: bool) -> void:
	var argv: PackedStringArray = []
	if headless:
		argv.append_array(["--headless", "--audio-driver", "Dummy", "--fixed-fps", "60"])
	argv.append_array(["--path", ProjectSettings.globalize_path("res://"), scene, "--"])
	for a: Variant in args:
		argv.append(str(a))
	if not headless and OS.get_cmdline_user_args().has("--frame-log"):
		argv.append("--frame-log")   # the frame logger follows a watched window too
	var pid: int = OS.create_process(OS.get_executable_path(), argv, false)
	if pid <= 0:
		_status.text = "Could not start %s" % scene
	elif headless:
		_status.text = "Soak running in the background (pid %d): results in logs/ai_runs/ when it finishes (about 15-30 min)." % pid
	else:
		_status.text = "Opened %s in a new window." % scene.get_file()


## Late-round Scrip so a skipped-to round can be played like one: about what a good player has by then (pure).
static func scrip_for_round(r: int) -> int:
	return 0 if r <= 1 else mini(60000, 900 * (r - 1) + 60 * (r - 1) * (r - 1))


## After the map's _ready: god mode, the round skip (the round manager started at round 1 in the same frame,
## so the skip goes in deferred), and the Scrip for it, for everyone.
static func _on_match_started(_map_id: StringName) -> void:
	GameState.god_mode = _pending_god
	if _pending_round > 1:
		RoundManager.debug_set_round.call_deferred(_pending_round)
	if _pending_scrip > 0:
		for pid: int in GameState.player_ids:
			Economy.grant.call_deferred(pid, _pending_scrip)
	_pending_round = 0
	_pending_scrip = 0
	if _pending_power:
		_pending_power = false
		GameState.set_deferred("power_on", true)
		GLBus.power_activated.emit.call_deferred()
	if _pending_setpiece != "":
		var piece: String = _pending_setpiece
		_pending_setpiece = ""
		var delay: float = float({"spring": 3.0, "sail": 2.0, "air_raid": 8.0, "wing_walk": 5.0, "dust_storm": 10.0, "terminator": 5.0}.get(piece, 5.0))
		(Engine.get_main_loop() as SceneTree).create_timer(delay).timeout.connect(func() -> void: _force_setpiece(piece))
	if _pending_squad:
		_pending_squad = false
		var t2: SceneTree = Engine.get_main_loop() as SceneTree
		t2.process_frame.connect(func() -> void:
			var rs: ReliefSquad = ReliefSquad.instance(t2)
			if rs != null:
				rs.force_next = true, CONNECT_ONE_SHOT)
	if _pending_boss == "cousins":
		_pending_boss = ""   # round 10 on Map 0 is the Cousins Round itself (HB1): nothing to summon
	if _pending_boss != "":
		var boss: StringName = StringName(_pending_boss)
		_pending_boss = ""
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		tree.create_timer(6.0).timeout.connect(func() -> void:
			var p: Player = tree.get_first_node_in_group(&"local_player") as Player
			if p == null:
				for n: Node in tree.get_nodes_in_group(&"players"):
					if (n as Player).is_local:
						p = n as Player
			if p != null:
				QuestManager.summon_boss(boss, p.global_position - p.global_basis.z * 8.0))
