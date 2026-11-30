extends Node
## Meta-progression profile (user://gravelight_profile.json): versioned, migrated step by step, written atomically.
## Rank 1–60 + Commendations (prestige), character dossiers, weapon mastery camos, rotating challenges,
## the Intel Archive, stats, and map unlocks. XP earned during a match is held in `cur_match` and committed
## when the match ends (game over, quitting to the menu, or restarting), so the game-over screen can show it.

const PATH: String = "user://gravelight_profile.json"
const CURRENT_VERSION: int = 4   # v4: UPDATE 22 (T-297, docs/gravelight/MULTIPLAYER_PROGRESSION.md section 4)
const LOCAL_PLAYER: int = 1   # solo player id; in co-op the local id comes from Net (local_id())
## UPDATE 22 (T-298): rolling backups, export / import (docs/u22/t298_profile_sync.md).
const BACKUPS: int = 3                       # gravelight_profile.json.bak1..3, the last 3 good saves
const EXPORT_DIR: String = "user://exports/"
const EXPORT_KEY: String = "gravelight_profile_export"
const EXPORT_FORMAT: int = 1
const IMPORT_MAX_BYTES: int = 2 * 1024 * 1024

var profile: Dictionary = {}
var path: String = PATH   # tests point this elsewhere
## UPDATE 22 (T-298): what load_profile() had to do ("" normally): a damaged main file and the backup it loaded
## instead. Settings > Profile shows it.
var load_note: String = ""
## The match in progress (empty when none). See _on_match_started().
var cur_match: Dictionary = {}
## What the last finished match earned, for the game-over screen.
var last_summary: Dictionary = {}

var _prog: Dictionary = {}
var _dossiers: Dictionary = {}
var _intel: Dictionary = {}     # id -> row
## T-181: this match is an Easter Egg Mode practice match (EggMode): nothing it does reaches the profile (no XP,
## challenges, stats, best round, map unlocks, endings, egg records or egg rewards). Set at match start, cleared
## once the match is committed.
var practice: bool = false
## UPDATE 22 (T-300): Squad Order totals of the match in progress (order id -> squad-wide count). The authority (host, or a
## solo player) counts every human's events; clients take the host's numbers from the state broadcast
## (squad_state / squad_apply). Every peer credits the final totals to its own challenge_board at the match end.
var squad_totals: Dictionary = {}
## Tests pin "today" here ({year, month, day, hour, minute, second}); empty = the system's local clock.
var clock_override: Dictionary = {}
var _active_cache: Dictionary = {}


func _ready() -> void:
	_prog = GLData.load_json("res://data/gravelight/progression.json")
	_dossiers = GLData.load_json("res://data/gravelight/dossiers.json")
	for row: Dictionary in GLData.load_json("res://data/gravelight/intel.json").get("intel", []):
		_intel[str(row["id"])] = row
	_add_cabinet_rows()
	for row: Dictionary in MachineLore.archive_rows():   # maker's plates, the Crucibles, the chalk (T-075)
		_intel[str(row["id"])] = row
	_add_homage_rows()
	_add_hint_rows()
	_add_lazarus_rows()
	load_profile()
	GLBus.match_started.connect(_on_match_started)
	GLBus.game_over.connect(_on_game_over)
	GLBus.round_started.connect(_on_round_started)
	GLBus.round_ended.connect(_on_round_ended)
	GLBus.enemy_killed.connect(_on_enemy_killed)
	GLBus.player_damaged.connect(_on_player_damaged)
	GLBus.player_downed.connect(_on_player_downed)
	GLBus.player_revived.connect(_on_player_revived)
	GLBus.door_opened.connect(_on_door_opened)
	GLBus.perk_bought.connect(_on_perk_bought)
	GLBus.board_repaired.connect(_on_board_repaired)
	GLBus.crate_opened.connect(_on_crate_opened)
	GLBus.powerup_collected.connect(_on_powerup_collected)
	GLBus.weapon_upgraded.connect(_on_weapon_upgraded)
	GLBus.quest_step_completed.connect(_on_quest_step)
	GLBus.quest_completed.connect(_on_quest_completed)
	GLBus.intel_found.connect(_on_intel_found)
	GLBus.player_jumped.connect(_on_player_jumped)
	GLBus.purchase_made.connect(_on_purchase_made)
	GLBus.great_toll.connect(_on_great_toll)
	GLBus.buildable_completed.connect(_on_buildable_completed)


func _process(_delta: float) -> void:
	# Quitting to the menu ends the match without a game-over: commit what was earned.
	if not cur_match.is_empty() and bool(cur_match.get("active", false)) and GameState.phase == GameState.Phase.MENU:
		finish_match()


# ================================================================== profile shape & migrations

static func new_profile() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"xp": 0, "xp_lifetime": 0, "rank": 1, "prestige": 0,
		"dossiers": {"dutch": 0, "peg": 0, "deacon": 0, "wren": 0},
		"weapon_kills": {},
		"maps_unlocked": ["map00_crossroads"],
		"best_round": {},
		"intel": [],
		"stats": _default_stats(),
		"egg_rewards": {},
		"unlocked": [],
		"equipped": {"calling_card": "", "emblem": "", "cap_style": "", "menu_theme": ""},
		"challenges": {},
		"challenge_career": {},
		"challenges_done": [],
		"muster": _default_muster(),
	}.merged(v4_defaults())


## UPDATE 22 (T-297): the keys profile v4 adds, with their defaults (MULTIPLAYER_PROGRESSION.md section 4). Pure.
static func v4_defaults() -> Dictionary:
	var outfits: Dictionary = {}
	for c: String in ["dutch", "peg", "deacon", "wren"]:
		outfits[c] = "default"
	return {
		"card": {"title": "", "tag": "", "showcase": ["", "", ""], "favorite": ""},
		"outfits": outfits,
		"weapon_cosmetics": {},
		"gestures": ["gesture_salute", "gesture_thumbs_up", "gesture_point", "gesture_wave"],
		"chalk": "chalk_kilroy",
		"quick_chat": ["qc_on_me", "qc_need_help", "qc_thanks", "qc_reviving", "qc_low_ammo", "qc_open_door", "qc_power", "qc_follow"],
		"medals": {},
		"veteran_xp": 0,
		"tokens": {"available": 0, "spent": []},
		"deployment": {"id": "", "xp": 0, "claimed": []},
		"map_mastery": {},
		"weapon_xp": {},
		"weapon_challenges": {},
		"challenge_board": {"daily": {"key": "", "progress": {}, "done": []}, "weekly": {"key": "", "progress": {}, "done": []},
			"squad": {}, "career": {}, "sealed_done": []},
		"recent_squad": [],
		"records_opt_in": false,
	}


## The Muster (T-079, Muster): each survivor's sidearm and Field Habits; everyone starts with the M1911, no habits.
static func _default_muster() -> Dictionary:
	var out: Dictionary = {}
	for c: String in ["dutch", "peg", "deacon", "wren"]:
		out[c] = {"pistol": "m1911", "habits": []}
	return out


static func _default_stats() -> Dictionary:
	return {"matches": 0, "kills": 0, "headshots": 0, "downs": 0, "revives": 0, "eggs": 0, "scrip": 0,
		"rounds": 0, "boards": 0, "doors": 0}


## Upgrades an older profile one version at a time. Add a step per schema change.
static func migrate(data: Dictionary) -> Dictionary:
	var v: int = int(data.get("version", 0))
	if v < 1:
		var fresh: Dictionary = new_profile()
		fresh.merge(data, true)
		fresh["version"] = 1
		data = fresh
		v = 1
	if v < 2:
		data = _migrate_to_2(data)
	if int(data.get("version", 0)) < 3:
		data = _migrate_to_3(data)
	if int(data.get("version", 0)) < 4:
		data = _migrate_to_4(data)
	return data


## v2 adds lifetime XP, unlocks/equipped cosmetics, challenges, and full stats. v1 dossier values become XP.
static func _migrate_to_2(data: Dictionary) -> Dictionary:
	var fresh: Dictionary = new_profile()
	for k: String in fresh.keys():
		if not data.has(k):
			data[k] = fresh[k]
	if int(data.get("xp_lifetime", 0)) < int(data.get("xp", 0)):
		data["xp_lifetime"] = int(data.get("xp", 0))
	var stats: Dictionary = data.get("stats", {})
	for sk: String in _default_stats().keys():
		if not stats.has(sk):
			stats[sk] = 0
	data["stats"] = stats
	var dos: Dictionary = data.get("dossiers", {})
	for c: String in ["dutch", "peg", "deacon", "wren"]:
		dos[c] = int(dos.get(c, 0))
	data["dossiers"] = dos
	data["version"] = 2
	return data


## v3 adds the Muster (T-079): every survivor's sidearm and Field Habits, defaulting to the M1911 and none.
static func _migrate_to_3(data: Dictionary) -> Dictionary:
	var m: Dictionary = data.get("muster", {}) if data.get("muster", {}) is Dictionary else {}
	for c: String in ["dutch", "peg", "deacon", "wren"]:
		if not (m.get(c, null) is Dictionary):
			m[c] = {"pistol": "m1911", "habits": []}
	data["muster"] = m
	data["version"] = 3
	return data


## v4 (UPDATE 22, T-297): the squad keys (card, outfits, weapon cosmetics, gestures, chalk, quick chat, medals,
## Veteran XP, tokens, the Deployment, map mastery, weapon XP, the challenge board, recent squadmates). Append-only:
## a key that exists is never touched, so nothing a v3 profile holds is lost (test_profile_v4 with a real v3 fixture).
static func _migrate_to_4(data: Dictionary) -> Dictionary:
	var defs: Dictionary = v4_defaults()
	for k: String in defs.keys():
		if not data.has(k):
			data[k] = defs[k]
		elif defs[k] is Dictionary and data[k] is Dictionary:
			for sk: Variant in (defs[k] as Dictionary).keys():
				if not (data[k] as Dictionary).has(sk):
					data[k][sk] = defs[k][sk]
	data["version"] = 4
	return data


## Loads the profile. UPDATE 22 (T-298): a main file that exists but doesn't parse (a crash, a bad copy, a full disk)
## loads the newest backup that does (.bak1, then .bak2, then .bak3), keeps the broken file as `.corrupt` and says so
## in `load_note` (Settings > Profile shows it). A missing main file is a fresh profile, as before.
func load_profile() -> void:
	load_note = ""
	if not FileAccess.file_exists(path):
		profile = new_profile()
		return
	var parsed: Variant = parse_profile_text(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		profile = migrate(parsed)
		return
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".corrupt"))
	for i: int in range(1, BACKUPS + 1):
		var b: Variant = parse_profile_text(FileAccess.get_file_as_string(backup_path(i)))
		if b is Dictionary:
			profile = migrate(b)
			var when: String = Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(backup_path(i)), true)
			load_note = "Your profile file was damaged, so the game loaded your backup %d from %s. The damaged file was kept as %s." % [
				i, when, (path + ".corrupt").get_file()]
			push_warning("ProfileSave: %s didn't parse; loaded %s" % [path, backup_path(i)])
			return
	profile = new_profile()
	load_note = "Your profile file was damaged and no backup could be read, so a new profile was started. The damaged file was kept as %s." % (path + ".corrupt").get_file()
	push_warning("ProfileSave: %s didn't parse and no backup did either; new profile" % path)


## The JSON of a profile file as a Dictionary, or null when it isn't one (empty, cut short, not JSON, not an object).
static func parse_profile_text(text: String) -> Variant:
	if text.strip_edges().is_empty():
		return null
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data if json.data is Dictionary else null


## `gravelight_profile.json.bak<i>` next to the profile (1 = the newest).
func backup_path(i: int) -> String:
	return "%s.bak%d" % [path, i]


## Before a save replaces the main file: the main file (only if it parses, so a broken file never pushes a good
## backup out) becomes .bak1, .bak1 becomes .bak2, .bak2 becomes .bak3; the old .bak3 goes.
func _rotate_backups() -> void:
	if parse_profile_text(FileAccess.get_file_as_string(path)) == null:
		return
	var g: Callable = func(p: String) -> String: return ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(backup_path(BACKUPS)):
		DirAccess.remove_absolute(g.call(backup_path(BACKUPS)))
	for i: int in range(BACKUPS - 1, 0, -1):
		if FileAccess.file_exists(backup_path(i)):
			DirAccess.rename_absolute(g.call(backup_path(i)), g.call(backup_path(i + 1)))
	DirAccess.copy_absolute(g.call(path), g.call(backup_path(1)))   # a copy: the main file is never missing


# ================================================================== export / import (UPDATE 22, T-298)

## Writes the profile to one file in `dir` (Settings > Profile > Export): {"gravelight_profile_export": 1,
## "exported": <date>, "profile": {...}}. Returns the file's path, "" when it can't be written.
func export_profile(dir: String = EXPORT_DIR) -> String:
	_ensure_shape()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var stamp: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("T", "_")
	var out: String = dir.path_join("gravelight_profile_%s.json" % stamp)
	var n: int = 2
	while FileAccess.file_exists(out):
		out = dir.path_join("gravelight_profile_%s_%d.json" % [stamp, n])
		n += 1
	var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("ProfileSave: cannot write %s" % out)
		return ""
	f.store_string(JSON.stringify({EXPORT_KEY: EXPORT_FORMAT, "exported": Time.get_datetime_string_from_system(false, true),
		"profile": profile}, "  "))
	f.close()
	return out


## The newest .json file in `dir` (the one-click Import option), "" when there is none.
static func newest_export(dir: String = EXPORT_DIR) -> String:
	var best: String = ""
	var best_t: int = -1
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
		return ""
	for fn: String in DirAccess.get_files_at(dir):
		if not fn.ends_with(".json"):
			continue
		var p: String = dir.path_join(fn)
		var t: int = FileAccess.get_modified_time(p)
		if t > best_t or (t == best_t and fn > best.get_file()):
			best_t = t
			best = p
	return best


## Reads and checks a profile file for Import, without touching the current profile: an export file or a plain
## profile file, under 2 MB, a JSON object, a version this game knows (<= CURRENT_VERSION), every known key of the
## right type. Returns {"ok": true, "profile": <migrated>, "summary": {rank, prestige, matches, ...}} or
## {"ok": false, "error": <plain words>}.
static func read_import(file: String) -> Dictionary:
	file = file.strip_edges()
	if file == "" or not FileAccess.file_exists(file):
		return {"ok": false, "error": "No file at %s." % file if file != "" else "Type the path of a profile file first."}
	var f: FileAccess = FileAccess.open(file, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Couldn't open %s." % file}
	var size: int = f.get_length()
	if size >= IMPORT_MAX_BYTES:
		f.close()
		return {"ok": false, "error": "That file is too big for a profile (%d KB, the limit is %d KB)." % [size / 1024, IMPORT_MAX_BYTES / 1024]}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = parse_profile_text(text)
	if parsed == null:
		return {"ok": false, "error": "That file isn't a readable profile (not JSON, or cut short)."}
	var data: Dictionary = parsed
	if data.has(EXPORT_KEY):
		if not (data.get("profile", null) is Dictionary):
			return {"ok": false, "error": "That export file has no profile in it."}
		data = data["profile"]
	var v: Variant = data.get("version", 0)
	if not (v is int or v is float) or int(v) < 0 or float(v) != floorf(float(v)):
		return {"ok": false, "error": "That file has no valid profile version."}
	if int(v) > CURRENT_VERSION:
		return {"ok": false, "error": "That profile is from a newer version of the game (v%d, this one reads up to v%d)." % [int(v), CURRENT_VERSION]}
	if not data.has("xp") and not data.has("stats") and not data.has("rank"):
		return {"ok": false, "error": "That file doesn't look like a GRAVELIGHT profile."}
	var bad: String = shape_error(data)
	if bad != "":
		return {"ok": false, "error": bad}
	var p: Dictionary = migrate(data.duplicate(true))
	bad = shape_error(p)
	if bad != "":
		return {"ok": false, "error": bad}
	return {"ok": true, "profile": p, "summary": import_summary(p), "exported": str((parsed as Dictionary).get("exported", ""))}


## "" when every key a fresh profile has is either missing or of the same JSON type in `p` (numbers are numbers,
## lists are lists, objects are objects); else a plain sentence naming the first bad key.
static func shape_error(p: Dictionary) -> String:
	var fresh: Dictionary = new_profile()
	for k: String in fresh.keys():
		if not p.has(k):
			continue
		var want: Variant = fresh[k]
		var have: Variant = p[k]
		var ok: bool
		if want is int or want is float:
			ok = have is int or have is float
		elif want is bool:
			ok = have is bool
		elif want is String:
			ok = have is String
		elif want is Array:
			ok = have is Array
		elif want is Dictionary:
			ok = have is Dictionary
		else:
			ok = true
		if not ok:
			return "That profile's \"%s\" entry is the wrong kind of value, so it can't be imported." % k
	return ""


## What the Import confirmation shows: rank, prestige, matches played (and a little more).
static func import_summary(p: Dictionary) -> Dictionary:
	var prog: Dictionary = GLData.load_json("res://data/gravelight/progression.json")
	var c: Dictionary = prog.get("rank_curve", {"base": 800, "linear": 120, "quad": 6, "max_rank": 60})
	var st: Dictionary = p.get("stats", {}) if p.get("stats", {}) is Dictionary else {}
	return {"rank": rank_for_xp(int(p.get("xp", 0)), c), "prestige": int(p.get("prestige", 0)),
		"matches": int(st.get("matches", 0)), "kills": int(st.get("kills", 0)),
		"xp_lifetime": int(p.get("xp_lifetime", 0)), "version": int(p.get("version", 0))}


## Replaces the current profile with an imported one (from read_import, after the player confirmed). The current
## profile is saved first and kept as `gravelight_profile.json.pre_import` (and it is .bak1 after the import), so an
## import can always be undone by importing that file.
func import_profile(p: Dictionary) -> bool:
	if p.is_empty() or shape_error(p) != "":
		return false
	_ensure_shape()
	save_profile()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".pre_import"))
	profile = migrate(p.duplicate(true))
	cur_match = {}
	last_summary = {}
	save_profile()
	load_note = ""
	if Net.is_online() and not Net.in_match:
		Net.send_identity()   # the squad sees the imported card at once
	return true


## An ending the player has seen (UPDATE 07 Map 4 Act IV, T-113: "kuendigung" / "renewed"); the list lives in the profile.
func note_ending(ending_id: String) -> void:
	if practice:
		return
	var seen: Array = profile.get("endings_seen", []) if profile.get("endings_seen", []) is Array else []
	if not seen.has(ending_id):
		seen.append(ending_id)
	profile["endings_seen"] = seen
	if ending_id == "kuendigung":
		profile["fernflug_beaten"] = true   # T-144: the main menu's MONDLICHT hook (contract C7)
	save_profile()


## T-144 (contract C7): Fernflug beaten = the plan cancelled on the Moon (the "kuendigung" ending), recorded as the
## profile flag `fernflug_beaten` (older profiles: read from endings_seen).
func fernflug_beaten() -> bool:
	return bool(profile.get("fernflug_beaten", false)) or endings_seen().has("kuendigung")


## T-144: whether the easter egg `quest_id` was ever completed on this profile (every egg is recorded in "eggs_done";
## the progression.json main eggs also in "egg_rewards"; Fernflug's egg is its kuendigung ending).
func egg_done(quest_id: String) -> bool:
	if quest_id == "":
		return false
	if bool((profile.get("eggs_done", {}) as Dictionary).get(quest_id, false)):
		return true
	if bool((profile.get("egg_rewards", {}) as Dictionary).get(quest_id, false)):
		return true
	return quest_id == "map04_kuendigung" and fernflug_beaten()


func endings_seen() -> Array:
	var seen: Variant = profile.get("endings_seen", [])
	return seen if seen is Array else []


## Writes to a temp file then renames, so a crash mid-write can't corrupt the profile. Before the rename the old main
## file (if it parses) rotates into .bak1..3 (UPDATE 22, T-298).
func save_profile() -> void:
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("ProfileSave: cannot write %s" % tmp)
		return
	f.store_string(JSON.stringify(profile, "  "))
	f.close()
	_rotate_backups()   # UPDATE 22 (T-298): the last 3 good saves stay as .bak1..3
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	Net.invalidate_identity()   # UPDATE 22: the next Net.identity(local) read rebuilds from the saved profile


func _ensure_shape() -> void:
	if int(profile.get("version", 0)) < CURRENT_VERSION or not profile.has("challenges"):
		profile = migrate(profile)


# ================================================================== maps

func is_map_unlocked(map_id: StringName) -> bool:
	return (profile.get("maps_unlocked", []) as Array).has(String(map_id))


func unlock_map(map_id: StringName) -> void:
	if practice:
		return
	if not is_map_unlocked(map_id):
		if not profile.has("maps_unlocked"):
			profile["maps_unlocked"] = []
		(profile["maps_unlocked"] as Array).append(String(map_id))
		if not cur_match.is_empty():
			(cur_match["unlocks"] as Array).append("Map unlocked: %s" % map_id)
		save_profile()


func best_round(map_id: StringName) -> int:
	return int((profile.get("best_round", {}) as Dictionary).get(String(map_id), 0))


# ================================================================== rank & prestige

func curve() -> Dictionary:
	return _prog.get("rank_curve", {"base": 800, "linear": 120, "quad": 6, "max_rank": 60})


static func xp_to_next(rank_n: int, c: Dictionary) -> int:
	var k: int = rank_n - 1
	return int(c["base"]) + int(c["linear"]) * k + int(c["quad"]) * k * k


## Total XP needed to reach `rank_n` from rank 1.
static func total_for_rank(rank_n: int, c: Dictionary) -> int:
	var t: int = 0
	for n: int in range(1, rank_n):
		t += xp_to_next(n, c)
	return t


static func rank_for_xp(xp: int, c: Dictionary) -> int:
	var r: int = 1
	var t: int = 0
	var max_r: int = int(c.get("max_rank", 60))
	while r < max_r:
		var need: int = xp_to_next(r, c)
		if t + need > xp:
			break
		t += need
		r += 1
	return r


func rank() -> int:
	return rank_for_xp(int(profile.get("xp", 0)), curve())


func prestige() -> int:
	return int(profile.get("prestige", 0))


## 0..1 progress toward the next rank (1.0 at max rank).
func rank_progress() -> float:
	var c: Dictionary = curve()
	var r: int = rank()
	if r >= int(c["max_rank"]):
		return 1.0
	var into: int = int(profile.get("xp", 0)) - total_for_rank(r, c)
	return clampf(float(into) / float(xp_to_next(r, c)), 0.0, 1.0)


func can_prestige() -> bool:
	return rank() >= int(curve()["max_rank"]) and prestige() < int(_prog.get("max_prestige", 10))


## Resets rank to 1 for the next Commendation emblem. Returns false if not allowed.
func do_prestige() -> bool:
	if not can_prestige():
		return false
	profile["prestige"] = prestige() + 1
	profile["xp"] = 0
	profile["rank"] = 1
	for c: Dictionary in _prog.get("commendations", []):
		if int(c["prestige"]) == prestige():
			_grant_unlock(str(c["id"]))
	save_profile()
	return true


func _apply_xp(amount: int) -> Array:
	var before: int = rank()
	profile["xp"] = int(profile.get("xp", 0)) + amount
	profile["xp_lifetime"] = int(profile.get("xp_lifetime", 0)) + amount
	var after: int = rank()
	profile["rank"] = after
	var ups: Array = []
	for r: int in range(before + 1, after + 1):
		ups.append(r)
		for u: Dictionary in _prog.get("unlocks", []):
			if int(u["rank"]) == r:
				_grant_unlock(str(u["id"]))
		if not cur_match.is_empty() and prestige() == 0:
			(cur_match["unlocks"] as Array).append_array(Array(Muster.unlocks_at_rank(r)))   # sidearms, Field Habits, slots
	return ups


func unlock_rows() -> Array:
	return _prog.get("unlocks", []) + _prog.get("commendations", [])


func is_unlocked(item_id: String) -> bool:
	return (profile.get("unlocked", []) as Array).has(item_id)


func _grant_unlock(item_id: String) -> void:
	if item_id == "" or is_unlocked(item_id):
		return
	(profile["unlocked"] as Array).append(item_id)
	if not cur_match.is_empty():
		(cur_match["unlocks"] as Array).append(_unlock_name(item_id))


func _unlock_name(item_id: String) -> String:
	for u: Dictionary in unlock_rows():
		if str(u["id"]) == item_id:
			return str(u["name"])
	for ch: Dictionary in _challenge_pool():
		if str(ch.get("card", "")) == item_id:
			return "Calling card: " + str(ch["name"])
	for kind: String in ChallengeBoard.KIND_NAMES.keys():   # UPDATE 22: the cards, emblems, titles and charms challenges pay
		var cr: Dictionary = Cosmetics.row(kind, item_id)
		if not cr.is_empty():
			return "%s: %s" % [ChallengeBoard.KIND_NAMES[kind], str(cr.get("name", item_id))]
	return item_id


## XP from quests, challenges etc. During a match it shows on the game-over screen; otherwise it applies now.
func add_xp(amount: int) -> void:
	if amount <= 0 or practice:
		return
	if not cur_match.is_empty() and bool(cur_match.get("active", false)):
		cur_match["xp"] = int(cur_match["xp"]) + amount
	else:
		_apply_xp(amount)


func _xp_table() -> Dictionary:
	return _prog.get("xp", {})


# ================================================================== dossiers

func dossier_thresholds() -> Array:
	return _dossiers.get("xp_levels", [0, 3000, 8000, 15000, 25000, 38000, 55000, 75000, 100000, 130000])


static func dossier_level_for(xp: int, thresholds: Array) -> int:
	var lvl: int = 0
	for t: Variant in thresholds:
		if xp >= int(t):
			lvl += 1
	return clampi(lvl, 1, thresholds.size())


func dossier_xp(character: StringName) -> int:
	return int((profile.get("dossiers", {}) as Dictionary).get(String(character), 0))


func dossier_level(character: StringName) -> int:
	return dossier_level_for(dossier_xp(character), dossier_thresholds())


func dossier_pages(character: StringName) -> Array:
	return (_dossiers.get("characters", {}) as Dictionary).get(String(character), [])


# ================================================================== weapon mastery

static func base_weapon(weapon_id: StringName) -> String:
	return String(weapon_id).trim_suffix("_up")


func weapon_kills(weapon_id: StringName) -> int:
	return int((profile.get("weapon_kills", {}) as Dictionary).get(base_weapon(weapon_id), 0))


static func camo_tier(kills: int, thresholds: Array) -> StringName:
	var best: StringName = &""
	for t: Dictionary in thresholds:
		if kills >= int(t["kills"]):
			best = StringName(t["id"])
	return best


## True once every base weapon has reached Gold.
func nachtglas_unlocked() -> bool:
	var th: Array = _prog["camos"]["thresholds"]
	var gold: int = int(th[th.size() - 1]["kills"])
	var weps: Dictionary = GLData.table("weapons")["weapons"]
	for w: Variant in weps.keys():
		if bool((weps[w] as Dictionary).get("muster_sidearm", false)):
			continue   # the Muster's optional sidearms (T-079) don't hold the meta camo back
		if weapon_kills(StringName(str(w))) < gold:
			return false
	return true


## The best camo earned for a weapon: "" (none), olive_drab … gold, or nachtglas (the meta reward).
func camo_for(weapon_id: StringName) -> StringName:
	if nachtglas_unlocked():
		return &"nachtglas"
	return camo_tier(weapon_kills(weapon_id), _prog["camos"]["thresholds"])


func favorite_weapon() -> String:
	var best: String = ""
	var best_k: int = 0
	var wk: Dictionary = profile.get("weapon_kills", {})
	for w: Variant in wk.keys():
		if int(wk[w]) > best_k:
			best_k = int(wk[w])
			best = str(w)
	return best


# ================================================================== intel

func add_intel(intel_id: StringName) -> void:
	var list: Array = profile.get("intel", [])
	if not list.has(String(intel_id)):
		list.append(String(intel_id))
		profile["intel"] = list


## Helvetia cabinets in the Archive (T&C section 11.2): each machine's fine-print panel ("panel.<perk>", filed
## when read) with the story of the human behind the formula, and its plan-ID stencil ("plan.<perk>", filed when
## an upgraded muzzle flash reveals it). The eight standard perks and Overclock Cordial (in the game since T-034);
## Fine Print Fernet joins when it ships with Helvetia Works.
const CABINET_PERKS: PackedStringArray = ["ironhide_stout", "second_wind", "trigger_tonic", "twin_barrel",
	"marathon_malt", "hawkeye_brandy", "packmule_porter", "blastproof_bock", "overclock_cordial", "skyhook_sekt", "magpie_mead", "ledger_lager", "rocket_man"]


func _add_cabinet_rows() -> void:
	var lore: Dictionary = GLData.load_json("res://data/gravelight/perk_lore.json").get("perks", {})
	var strip: RegEx = RegEx.create_from_string("\\[/?[a-z]+\\]")
	for pid: String in CABINET_PERKS:
		var lo: Dictionary = lore.get(pid, {})
		if lo.is_empty():
			continue
		var panel: String = strip.sub("\n".join(PackedStringArray((lo.get("panel", []) as Array).map(func(x: Variant) -> String: return str(x)))), "", true)
		var story: String = strip.sub(str(lo.get("human_story", "")), "", true)
		_intel["panel." + pid] = {"id": "panel." + pid, "title": "Conditions of Use: %s" % lo.get("name", pid), "type": "PANEL",
			"map": "cabinets", "text": "%s\n\nTHE FORMULA: %s\n%s" % [panel, lo.get("human", ""), story]}
		_intel["plan." + pid] = {"id": "plan." + pid, "title": "Vitality Plan: %s" % str(lo.get("plan_name", "")).split(" (")[0], "type": "STENCIL",
			"map": "cabinets", "text": "%s · %s\n\nA stencil under the enamel of the %s cabinet, matte violet on bare steel.\n\nSee also: The Fine Print, Chapter 3." % [
				lo.get("plan_id", ""), lo.get("plan_name", ""), lo.get("name", pid)]}


## UPDATE 10 (T-159, T-160): the homage bosses' Archive cards and documents (bosses/map01.json and map02.json
## "archive": PAUL's card, his POW card and his letter; THE SLENDER's card and the Watch-Book). Likeness tokens are
## resolved with the sheet's defaults, so no placeholder ever shows.
func _add_homage_rows() -> void:
	for file: String in ["bosses/map01", "bosses/map02"]:
		for b: Variant in (GLData.table(file).get("bosses", {}) as Dictionary).values():
			if not (b is Dictionary):
				continue
			for id: Variant in ((b as Dictionary).get("archive", {}) as Dictionary).keys():
				var a: Variant = (b as Dictionary)["archive"][id]
				if not (a is Dictionary):
					continue
				_intel[str(id)] = {"id": str(id), "title": str(a.get("title", id)), "type": str(a.get("type", "DOC")),
					"map": str(a.get("map", "")), "text": HomageEncounter.fill_tokens(str(a.get("text", "")))}


## T-162: the Archive card each first-time hint files when it is shown (data/gravelight/hints.json "card"): the tide table,
## the ballast order, the wing-walk rule card, the terminator log, the visor notice and the rest.
func _add_hint_rows() -> void:
	var hints: Dictionary = GLData.load_json("res://data/gravelight/hints.json").get("hints", {})
	for k: String in hints:
		var c: Variant = (hints[k] as Dictionary).get("card", null)
		if c is Dictionary:
			var id: String = "ARC_HINT_" + k.to_upper()
			_intel[id] = {"id": id, "title": str(c.get("title", id)), "type": str(c.get("type", "CARD")), "map": str(c.get("map", "")), "text": str(c.get("text", ""))}


## UPDATE 11 (T-200): the Lazarus Archive documents (archive_lazarus.json), filed by their story props on the Archive's
## "lazarus" shelf, in their order. Their story props are placed in story_props.json (docs/U11_CONTRACTS.md C7).
func _add_lazarus_rows() -> void:
	for row: Dictionary in StoryProp.archive_rows():
		_intel[str(row["id"])] = row


func intel_rows() -> Array:
	# the Watch-Book's pages are this profile's own: the last match he logged (SlenderEncounter writes them)
	if _intel.has("INT_HB_04") and (profile.get("watch_book", []) as Array).size() > 0:
		var row: Dictionary = (_intel["INT_HB_04"] as Dictionary).duplicate()
		row["text"] = str(row["text"]) + "\n\n" + "\n".join(PackedStringArray((profile["watch_book"] as Array).map(func(x: Variant) -> String: return str(x))))
		var out: Array = []
		for r: Variant in _intel.values():
			out.append(row if (r as Dictionary).get("id", "") == "INT_HB_04" else r)
		return out
	return _intel.values()


func has_intel(intel_id: String) -> bool:
	return (profile.get("intel", []) as Array).has(intel_id)


func _on_intel_found(intel_id: StringName) -> void:
	if _intel.has(String(intel_id)) and not has_intel(String(intel_id)):
		add_xp(int(_xp_table().get("intel", 150)))
		_challenge_event("intel")
	add_intel(intel_id)


# ================================================================== challenges

func _challenge_pool() -> Array:
	return _prog.get("challenges", {}).get("pool", [])


func challenge_def(cid: String) -> Dictionary:
	for c: Dictionary in _challenge_pool():
		if str(c["id"]) == cid:
			return c
	return {}


## Active challenge ids for a map, topping the list up to 3 from the pool.
func active_challenges(map_id: StringName) -> Array:
	_ensure_shape()
	var key: String = String(map_id)
	var all: Dictionary = profile["challenges"]
	var list: Array = all.get(key, [])
	var want: int = int(_prog.get("challenges", {}).get("active_per_map", 3))
	var done: Array = profile.get("challenges_done", [])
	var candidates: Array = []
	for c: Dictionary in _challenge_pool():
		var maps: Array = c.get("maps", ["any"])
		if (maps.has(key) or maps.has("any")) and not done.has(str(c["id"])) and not list.has(str(c["id"])):
			candidates.append(str(c["id"]))
	candidates.shuffle()
	while list.size() < want and not candidates.is_empty():
		list.append(candidates.pop_back())
	all[key] = list
	return list


## Progress for display: career progress from the profile, match progress from the current match.
func challenge_progress(cid: String) -> int:
	var c: Dictionary = challenge_def(cid)
	if str(c.get("scope", "career")) == "match":
		return int((cur_match.get("challenge_progress", {}) as Dictionary).get(cid, 0)) if not cur_match.is_empty() else 0
	return int((profile.get("challenge_career", {}) as Dictionary).get(cid, 0))


## Pure filter check (tests use it). info: weapon_id, weapon_class, headshot, melee.
static func challenge_matches(c: Dictionary, event: String, info: Dictionary, match_state: Dictionary) -> bool:
	return ChallengeBoard.matches(c, event, info, match_state)   # UPDATE 22: one filter set for every challenge system


func _challenge_event(event: String, info: Dictionary = {}, amount: int = 1) -> void:
	if cur_match.is_empty() or not bool(cur_match.get("active", false)):
		return
	var map_id: StringName = StringName(cur_match["map"])
	for cid: Variant in active_challenges(map_id).duplicate():
		var c: Dictionary = challenge_def(str(cid))
		if c.is_empty() or not challenge_matches(c, event, info, cur_match):
			continue
		var target: int = int(c["target"])
		var value: int
		if str(c.get("scope", "career")) == "match":
			var mp: Dictionary = cur_match["challenge_progress"]
			_touch(str(cid), "map", int(mp.get(cid, 0)))
			value = maxi(int(mp.get(cid, 0)), amount) if event == "round" else int(mp.get(cid, 0)) + amount
			mp[cid] = value
		else:
			var cp: Dictionary = profile["challenge_career"]
			_touch(str(cid), "map", int(cp.get(cid, 0)))
			value = int(cp.get(cid, 0)) + amount
			cp[cid] = value
		if value >= target:
			_complete_challenge(str(cid), map_id)
	_board_event(event, info, amount)


func _complete_challenge(cid: String, map_id: StringName) -> void:
	var c: Dictionary = challenge_def(cid)
	var list: Array = profile["challenges"].get(String(map_id), [])
	list.erase(cid)
	(profile["challenges_done"] as Array).append(cid)
	add_xp(int(c.get("xp", 1000)))
	if c.has("card"):
		_grant_unlock(str(c["card"]))
	(cur_match["challenges"] as Array).append(str(c.get("name", cid)))
	active_challenges(map_id)   # tops the list back up


# ================================================================== the challenge board (UPDATE 22, T-300)
## Daily / weekly / career / Sealed Orders count the local player's events; Squad Orders count everyone's (the authority
## counts, every peer credits the final totals at the match end). Rules and data: ChallengeBoard, challenges.json.

## The profile's challenge board, its shape filled in.
func board() -> Dictionary:
	if not (profile.get("challenge_board", null) is Dictionary):
		profile["challenge_board"] = {}
	return ChallengeBoard.ensure_shape(profile["challenge_board"])


## Today, local time ({year, month, day, hour, minute, second}); tests pin it with clock_override.
func board_now() -> Dictionary:
	return clock_override if not clock_override.is_empty() else Time.get_datetime_dict_from_system()


## The board after the daily / weekly rotation has run (a new day or week starts clean). Cheap: call it freely.
func refresh_board() -> Dictionary:
	var b: Dictionary = board()
	if ChallengeBoard.rotate(b, board_now()):
		_active_cache.clear()
	return b


## The ids of a tab's rows that are live now (the rotated set for daily / weekly).
func board_ids(tab: String) -> Array:
	var b: Dictionary = refresh_board()
	var ck: String = tab
	if tab == "daily" or tab == "weekly":
		ck = "%s|%s" % [tab, str((b[tab] as Dictionary)["key"])]
	if not _active_cache.has(ck):
		_active_cache[ck] = ChallengeBoard.active_ids(tab, b)
	return _active_cache[ck]


func board_progress(tab: String, id: String) -> int:
	return ChallengeBoard.progress_of(board(), tab, id)


func board_done(tab: String, id: String) -> bool:
	if tab == "sealed":
		return (board()["sealed_done"] as Array).has(id)
	return ChallengeBoard.is_done(board(), tab, id)


func _cm_dict(key: String) -> Dictionary:
	if not (cur_match.get(key, null) is Dictionary):
		cur_match[key] = {}
	return cur_match[key]


## Remembers a row's progress the first time this match moves it (the After-Action Report shows before -> after).
func _touch(id: String, tab: String, before: int) -> void:
	var t: Dictionary = _cm_dict("touched")
	if not t.has(id):
		t[id] = {"tab": tab, "before": before}


## A local event against the daily, weekly, career and sealed rows.
func _board_event(event: String, info: Dictionary, amount: int) -> void:
	var b: Dictionary = refresh_board()
	var map_id: String = str(cur_match.get("map", ""))
	var bp: Dictionary = _cm_dict("bp")
	for tab: String in ["daily", "weekly", "career", "sealed"]:
		var store: Dictionary = ChallengeBoard.store_of(b, tab)
		for idv: Variant in board_ids(tab):
			var r: Dictionary = ChallengeBoard.row(str(idv))
			if r.is_empty() or str(r["event"]) != event or not ChallengeBoard.applies(r, map_id) \
					or not ChallengeBoard.matches(r, event, info, cur_match):
				continue
			var before: int = int(store.get(str(idv), 0))
			var res: Dictionary = ChallengeBoard.advance(r, store, bp, event, amount)
			if int(res["after"]) != before:
				_touch(str(idv), tab, before)
			if bool(res["done_now"]):
				_complete_row(tab, r)


## A row reached its target: XP, its cosmetic, the match's "challenge complete" line, the daily / weekly bonus.
func _complete_row(tab: String, r: Dictionary) -> void:
	var b: Dictionary = board()
	var id: String = str(r["id"])
	add_xp(int(r.get("xp", 0)))
	var rw: Dictionary = ChallengeBoard.reward_of(r)
	if not rw.is_empty():
		_grant_unlock(str(rw["id"]))
	if cur_match.has("challenges"):
		var line: String = str(r["name"]) if tab != "sealed" else "Sealed Order opened: " + str(r["name"])
		(cur_match["challenges"] as Array).append(line)
	if tab == "sealed":
		if not (b["sealed_done"] as Array).has(id):
			(b["sealed_done"] as Array).append(id)
	elif tab == "daily" or tab == "weekly":
		var p: Dictionary = b[tab]
		if not (p["done"] as Array).has(id):
			(p["done"] as Array).append(id)
		_check_period_bonus(tab)


## Every row of today's / this week's set done: the bonus XP (and the weekly card), once per period.
func _check_period_bonus(tab: String) -> void:
	var b: Dictionary = board()
	var p: Dictionary = b[tab]
	if bool(p["bonus"]):
		return
	for idv: Variant in board_ids(tab):
		if not (p["done"] as Array).has(str(idv)):
			return
	p["bonus"] = true
	var bonus: Dictionary = ChallengeBoard.rotation().get(tab + "_bonus", {})
	add_xp(int(bonus.get("xp", 0)))
	var rw: Variant = bonus.get("reward", {})
	if rw is Dictionary and (rw as Dictionary).has("id"):
		_grant_unlock(str((rw as Dictionary)["id"]))
	if cur_match.has("challenges"):
		(cur_match["challenges"] as Array).append("%s orders all done" % ChallengeBoard.TAB_NAMES[tab])


## --- Squad Orders -------------------------------------------------------------------------------------------------

## The authority counts `event` for the whole squad (humans only unless challenges.json counts bots). pid 0 = no player.
func _squad_event(event: String, info: Dictionary, amount: int, pid: int) -> void:
	if not _tracked() or not Net.is_authority():
		return
	if pid != 0 and not ChallengeBoard.counts_bots() and not GameState.human_ids().has(pid):
		return
	var map_id: String = str(cur_match.get("map", ""))
	for r: Dictionary in ChallengeBoard.rows("squad"):
		if str(r["event"]) != event or not ChallengeBoard.applies(r, map_id) or not ChallengeBoard.matches(r, event, info, {}):
			continue
		var id: String = str(r["id"])
		squad_totals[id] = maxi(int(squad_totals.get(id, 0)), amount) if event == "round" else int(squad_totals.get(id, 0)) + amount


## The running totals the host shares with the squad (ids and numbers only).
func squad_state() -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in squad_totals.keys():
		if int(squad_totals[id]) > 0:
			out[str(id)] = int(squad_totals[id])
	return out


## A client takes the host's totals (unknown ids and silly numbers are dropped; the host's own copy is never overwritten).
func squad_apply(d: Variant) -> void:
	if Net.is_authority() or not (d is Dictionary):
		return
	var out: Dictionary = {}
	for id: Variant in (d as Dictionary).keys():
		if ChallengeBoard.tab_of(str(id)) == "squad":
			out[str(id)] = clampi(int((d as Dictionary)[id]), 0, 1000000)
	squad_totals = out


## The match's Squad Order totals as rows for a screen: {id, name, desc, total, target, done, progress}.
func squad_rows_now() -> Array:
	var out: Array = []
	var map_id: String = str(cur_match.get("map", GameState.map_id))
	for r: Dictionary in ChallengeBoard.rows("squad"):
		if not ChallengeBoard.applies(r, map_id):
			continue
		var total: int = int(squad_totals.get(str(r["id"]), 0))
		out.append({"id": r["id"], "name": r["name"], "desc": r["desc"], "total": total, "target": int(r["target"]),
			"done": total >= int(r["target"])})
	return out


## The match is ending: credit this match's squad totals to the profile (rewards for the orders they finish).
func _credit_squad_orders() -> Array:
	var out: Array = []
	var b: Dictionary = board()
	var store: Dictionary = b["squad"]
	var map_id: String = str(cur_match.get("map", ""))
	for r: Dictionary in ChallengeBoard.rows("squad"):
		if not ChallengeBoard.applies(r, map_id):
			continue
		var id: String = str(r["id"])
		var total: int = int(squad_totals.get(id, 0))
		var res: Dictionary = ChallengeBoard.credit_squad(r, store, total)
		if bool(res["done_now"]):
			_complete_row("squad", r)
		if total > 0:
			out.append({"id": id, "name": str(r["name"]), "before": int(res["before"]), "after": int(res["after"]),
				"target": int(r["target"]), "done": int(res["after"]) >= int(r["target"]), "total": total})
	return out


## The exfil beacon fired (every peer): the squad's "everyone home" order and the local exfil event.
func note_exfil(all_alive: bool) -> void:
	if not _tracked():
		return
	_squad_event("exfil", {"all_alive": all_alive}, 1, 0)
	_challenge_event("exfil", {"all_alive": all_alive})


## This match's challenge rows for the After-Action Report: [{id, name, before, after, target, done, tab}]. A Sealed Order
## appears only once it is opened (its name is no secret then).
func _progress_rows() -> Array:
	var out: Array = []
	var touched: Dictionary = _cm_dict("touched")
	for idv: Variant in touched.keys():
		var id: String = str(idv)
		var tab: String = str((touched[idv] as Dictionary)["tab"])
		var before: int = int((touched[idv] as Dictionary)["before"])
		var name_s: String
		var target: int
		var after: int
		if tab == "map":
			var c: Dictionary = challenge_def(id)
			if c.is_empty():
				continue
			name_s = str(c["name"])
			target = int(c["target"])
			after = challenge_progress(id)
		else:
			var r: Dictionary = ChallengeBoard.row(id)
			if r.is_empty():
				continue
			name_s = str(r["name"])
			target = int(r["target"])
			after = board_progress(tab, id)
			if tab == "sealed" and after < target:
				continue
		out.append({"id": id, "name": name_s, "before": before, "after": mini(after, target), "target": target,
			"done": after >= target, "tab": tab})
	return out


# ================================================================== match tracking

## The player id whose events count for this profile (1 solo; the local co-op slot online).
func local_id() -> int:
	return Net.local_player_id()


func _tracked() -> bool:
	return not cur_match.is_empty() and bool(cur_match.get("active", false))


func _on_match_started(map_id: StringName) -> void:
	if _tracked():
		finish_match()
	_ensure_shape()
	last_summary = {}
	var no_prog: Array = _prog.get("no_progress_maps", [])
	practice = EggMode.on()
	cur_match = {
		"active": not no_prog.has(String(map_id)) and not practice,
		"map": String(map_id), "character": String(GameState.character_id),
		"xp": 0, "kills": 0, "headshots": 0, "revives": 0, "weapon_kills": {},
		"perks": false, "doors": false, "special": false, "special_damage": false,
		"challenge_progress": {}, "challenges": [], "unlocks": [],
		"bp": {}, "touched": {}, "downed": false, "purchased": false, "jumped": false,
	}
	squad_totals = {}
	if bool(cur_match["active"]):
		active_challenges(map_id)
		refresh_board()
	_apply_egg_rewards(map_id)


## Map 1 main-egg reward: a permanent extra perk slot on that map (the profile key keeps its old "slot_5" name).
func _apply_egg_rewards(map_id: StringName) -> void:
	var eggs: Dictionary = profile.get("egg_rewards", {})
	var has_slot: bool = bool(eggs.get("map01_requiem", false)) or bool(eggs.get("map01_perk_slot_5", false))
	if map_id == &"map01_kaltenbrunn" and has_slot and "_bonus_slots" in PerkManager:
		var slots: Dictionary = PerkManager.get("_bonus_slots")
		slots[local_id()] = 1


func _on_enemy_killed(_enemy_id: StringName, limb: StringName, weapon_id: StringName, by_player: int) -> void:
	if not _tracked():
		return
	_squad_event("kill", _kill_info(weapon_id, limb == &"head"), 1, by_player)
	if by_player != local_id():
		return
	var head: bool = limb == &"head"
	var x: Dictionary = _xp_table()
	cur_match["xp"] = int(cur_match["xp"]) + int(x.get("headshot_kill", 15) if head else x.get("kill", 10))
	cur_match["kills"] = int(cur_match["kills"]) + 1
	if head:
		cur_match["headshots"] = int(cur_match["headshots"]) + 1
	var base: String = base_weapon(weapon_id)
	var weps: Dictionary = GLData.table("weapons")
	var cls: String = ""
	if weps["weapons"].has(base):
		cls = str(weps["weapons"][base].get("class", ""))
	if weps["weapons"].has(base) or weps["melee"].has(base):
		var wk: Dictionary = cur_match["weapon_kills"]
		wk[base] = int(wk.get(base, 0)) + 1
	_challenge_event("kill", _kill_info(weapon_id, head))


## What a kill says to the challenge filters: the weapon (raw and base id), its class, headshot, melee.
func _kill_info(weapon_id: StringName, head: bool) -> Dictionary:
	var base: String = base_weapon(weapon_id)
	var weps: Dictionary = GLData.table("weapons")
	var cls: String = ""
	if (weps["weapons"] as Dictionary).has(base):
		cls = str(weps["weapons"][base].get("class", ""))
	return {"weapon_id": String(weapon_id), "weapon_base": base, "weapon_class": cls, "headshot": head,
		"melee": (weps["melee"] as Dictionary).has(base)}


func _on_round_started(round_number: int, is_special: bool) -> void:
	if practice:
		return
	# Map 1 unlocks on reaching round 10 at the inn (or the radio quest); Map 2 on round 30 at Kaltenbrunn.
	for target: Variant in (_prog.get("map_unlock_rounds", {}) as Dictionary).keys():
		var rule: Dictionary = _prog["map_unlock_rounds"][target]
		if String(GameState.map_id) == str(rule["from"]) and round_number >= int(rule["round"]):
			unlock_map(StringName(str(target)))
	if not _tracked():
		return
	if round_number > 1:
		cur_match["xp"] = int(cur_match["xp"]) + int(_xp_table().get("round_mult", 50)) * (round_number - 1)
	cur_match["special"] = is_special
	cur_match["special_damage"] = false
	_squad_event("round", {}, round_number, 0)
	_challenge_event("round", {}, round_number)


func _on_round_ended(_round_number: int) -> void:
	if _tracked():
		_challenge_event("round_survived")
	if _tracked() and bool(cur_match["special"]) and not bool(cur_match["special_damage"]):
		_challenge_event("special_clean")


func _on_player_damaged(player: int, amount: float) -> void:
	if _tracked() and player == local_id() and amount > 0.0:
		cur_match["special_damage"] = true


func _on_player_downed(player: int) -> void:
	if _tracked() and player == local_id():
		cur_match["downed"] = true   # (the "never down" Sealed Order and weekly)


func _on_player_jumped(player: int, _at: Vector3) -> void:
	if _tracked() and player == local_id():
		cur_match["jumped"] = true


func _on_purchase_made(player: int, _item: StringName, _cost: int) -> void:
	if _tracked() and player == local_id():
		cur_match["purchased"] = true


func _on_great_toll(player: int, _origin: Vector3, _dir: Vector3, _range: float) -> void:
	if player == local_id():
		_challenge_event("great_toll")


func _on_buildable_completed(_id: StringName, by: int) -> void:
	if by == local_id():
		_challenge_event("build")


func _on_board_repaired(_w: StringName, by: int) -> void:
	_squad_event("boards", {}, 1, by)
	if by == local_id():
		_challenge_event("boards")


func _on_crate_opened(p: int) -> void:
	_squad_event("crate", {}, 1, p)
	if p == local_id():
		_challenge_event("crate")


func _on_powerup_collected(_id: StringName, by: int) -> void:
	_squad_event("powerup", {}, 1, by)
	if by == local_id():
		_challenge_event("powerup")


func _on_weapon_upgraded(p: int, _w: StringName) -> void:
	_squad_event("upgrade", {}, 1, p)
	if p == local_id():
		_challenge_event("upgrade")


func _on_quest_step(_q: StringName, _s: StringName) -> void:
	add_xp(int(_xp_table().get("egg_step", 500)))
	_challenge_event("egg_step", {"quest": String(_q)})


func _on_player_revived(player: int, by_player: int) -> void:
	if _tracked() and player != by_player:
		_squad_event("revive", {}, 1, by_player)
		if player == local_id():
			_challenge_event("revived")
	if _tracked() and by_player == local_id() and player != by_player:
		cur_match["xp"] = int(cur_match["xp"]) + int(_xp_table().get("revive", 100))
		cur_match["revives"] = int(cur_match["revives"]) + 1
		_challenge_event("revive")


func _on_door_opened(_door: StringName, by_player: int) -> void:
	if not _tracked():
		return
	cur_match["doors"] = true
	_squad_event("doors", {}, 1, by_player)
	if by_player == local_id():
		cur_match["xp"] = int(cur_match["xp"]) + int(_xp_table().get("door", 25))
		_challenge_event("doors")


func _on_perk_bought(player: int, _perk: StringName) -> void:
	if _tracked() and player == local_id():
		cur_match["perks"] = true
		var have: Array = PerkManager.owned(player)
		_challenge_event("perk", {"owned": have.size() + (0 if have.has(_perk) else 1)})


func _on_quest_completed(quest_id: StringName) -> void:
	_challenge_event("egg_done", {"quest": String(quest_id)})   # (not tracked in a practice match: no progress)
	if practice:
		return   # T-181: a practice egg is no egg on the profile (the map cards, the rewards, the unlock)
	if not profile.has("eggs_done") or not (profile["eggs_done"] is Dictionary):   # T-144: every egg, for the map cards
		profile["eggs_done"] = {}
	if not bool((profile["eggs_done"] as Dictionary).get(String(quest_id), false)):
		profile["eggs_done"][String(quest_id)] = true
		save_profile()
	var eggs: Dictionary = _prog.get("main_eggs", {})
	if not eggs.has(String(quest_id)):
		return
	add_xp(int(_xp_table().get("egg_complete", 10000)))
	if not profile.has("egg_rewards"):
		profile["egg_rewards"] = {}
	profile["egg_rewards"][String(quest_id)] = true
	profile["stats"]["eggs"] = int(profile["stats"].get("eggs", 0)) + 1
	var rule: Dictionary = eggs[String(quest_id)]
	if rule.has("unlock_map"):
		unlock_map(StringName(str(rule["unlock_map"])))
	save_profile()


func _on_game_over(_stats: Dictionary) -> void:
	finish_match()


## Commits the cur_match: stats, best round, mastery, XP → rank/dossier, map unlocks. Fills `last_summary`.
func finish_match() -> void:
	var gstats: Dictionary = GameState.stats
	var map_key: String = String(GameState.map_id)
	var r: int = int(gstats.get(&"round", 0))
	if not profile.has("best_round"):
		profile["best_round"] = {}
	if map_key != "" and r > int(profile["best_round"].get(map_key, 0)) and not practice:
		profile["best_round"][map_key] = r
	if cur_match.is_empty() or not bool(cur_match.get("active", false)):
		if practice:
			last_summary = {"practice": true}
		practice = false
		cur_match = {}
		save_profile()
		return
	var squad_rows: Array = _credit_squad_orders()   # before the match closes: their XP and rewards join this match
	var progress_rows: Array = _progress_rows()
	cur_match["active"] = false
	var st: Dictionary = profile["stats"]
	st["matches"] = int(st.get("matches", 0)) + 1
	st["kills"] = int(st.get("kills", 0)) + int(cur_match["kills"])
	st["headshots"] = int(st.get("headshots", 0)) + int(cur_match["headshots"])
	st["downs"] = int(st.get("downs", 0)) + int(gstats.get(&"downs", 0))
	st["revives"] = int(st.get("revives", 0)) + int(cur_match["revives"])
	st["scrip"] = int(st.get("scrip", 0)) + int(gstats.get(&"scrip_earned", 0))
	st["rounds"] = int(st.get("rounds", 0)) + r
	st["boards"] = int(st.get("boards", 0)) + int(gstats.get(&"boards", 0))
	st["doors"] = int(st.get("doors", 0)) + int(gstats.get(&"doors", 0))
	var wk: Dictionary = profile["weapon_kills"]
	for w: Variant in (cur_match["weapon_kills"] as Dictionary).keys():
		wk[w] = int(wk.get(w, 0)) + int(cur_match["weapon_kills"][w])
	var earned: int = int(cur_match["xp"])
	var rank_before: int = rank()
	var prog_before: float = rank_progress()
	var ch: String = str(cur_match["character"])
	var dos_before: int = dossier_level(StringName(ch))
	var ups: Array = _apply_xp(earned)
	profile["dossiers"][ch] = dossier_xp(StringName(ch)) + earned
	last_summary = {
		"xp": earned, "rank_before": rank_before, "rank_after": rank(), "progress_before": prog_before,
		"progress_after": rank_progress(), "rank_ups": ups, "prestige": prestige(),
		"challenges": (cur_match["challenges"] as Array).duplicate(), "unlocks": (cur_match["unlocks"] as Array).duplicate(),
		"character": ch, "dossier_before": dos_before, "dossier_after": dossier_level(StringName(ch)),
		"challenge_progress": progress_rows, "squad_orders": squad_rows,   # UPDATE 22 section 8 (After-Action Report)
	}
	squad_totals = {}
	cur_match = {}
	save_profile()
