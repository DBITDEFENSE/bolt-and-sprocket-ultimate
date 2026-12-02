extends Node
## GLFeel (UPDATE 25, T-350): feel presets and live tuning over the data tables.
##
## The files under data/gravelight/ (movement.json, player.json, weapons.json, gunfeel.json, melee.json, vfx.json)
## are the "Classic" preset: today's numbers, what every older test, smoke and soak measured. A preset is a list of
## leaf writes `"<table>.<key>[.<key>...]": value` laid over those tables IN PLACE: readers hold the tables' own
## dictionaries (Player._mv / _cfg, the bots, WeaponInstance.data), so a Dictionary is never replaced, only its
## leaves are written. That is also how the tuning panel (F1) changes one number live.
##
## Shipped presets and the panel's slider rows live in data/gravelight/feel/: index.json (the default preset, the
## order, the labels, the list of section files) and one file per section (`{"schema": {path: row}, "presets":
## {"heavy": {path: value}}}`), so each section of the game owns its own file. The player's own presets are
## user://feel_presets/<name>.json (`{"name", "based_on", "set": {path: value}}`: the differences from the files).
##
## Which preset a run starts with: the user argument `--feel=<name>`; else Classic under the unit-test runner
## (tests that want Heavy apply it and reset in after_each); else the `feel_preset` setting; else index.json
## `default`. Online the host's preset is the match's (the lobby's `feel`, wired by the lobby code).
##
## Hot paths should not call f() every frame (it splits the path): keep the section's Dictionary
## (`GLData.table("gunfeel")["sway"]`) and read its keys; it is the same object for the whole run.

signal changed(path: String)   ## "" = many values at once (a preset, a reset)

const DIR: String = "res://data/gravelight/feel/"
const USER_DIR: String = "user://feel_presets/"
const TABLES: PackedStringArray = ["movement", "player", "weapons", "gunfeel", "melee", "vfx", "takedowns", "takedown_fx"]   # T-362: the takedowns page

var _index: Dictionary = {}
var _schema: Dictionary = {}     # path -> {section, label, min, max, step, ...}
var _sets: Dictionary = {}       # shipped preset name -> {path: value}
var _base: Dictionary = {}       # table name -> deep copy taken at start (the files' values)
var _touched: Dictionary = {}    # path -> true: every leaf written since the base
var _current: String = "classic"
var _ab: PackedStringArray = ["classic", "heavy"]
var _ab_held: bool = false


func _ready() -> void:
	_load_files()
	for t: String in TABLES:
		_base[t] = (GLData.table(t) as Dictionary).duplicate(true)
	var boot: String = boot_preset_name()
	if boot != "classic":
		apply_preset(boot)


## The preset this run starts with (see the header).
func boot_preset_name() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--feel="):
			return _known_or_default(a.trim_prefix("--feel="))
	for a: String in OS.get_cmdline_args():
		if a.contains("gut_cmdln"):
			return "classic"
	var s: String = str(GLSettings.values.get("feel_preset", ""))
	if s != "":
		return _known_or_default(s)
	return default_preset()


func default_preset() -> String:
	return str(_index.get("default", "classic"))


func _known_or_default(preset: String) -> String:
	return preset if has_preset(preset) else default_preset()


func _load_files() -> void:
	_index = GLData.load_json(DIR + "index.json")
	_schema.clear()
	_sets.clear()
	for name_v: Variant in (_index.get("order", ["classic", "heavy"]) as Array):
		_sets[str(name_v)] = {}
	for file_v: Variant in (_index.get("files", []) as Array):
		var d: Dictionary = GLData.load_json(DIR + str(file_v) + ".json")
		var schema: Dictionary = d.get("schema", {})
		for path: String in schema.keys():
			if path.begins_with("_"):
				continue
			var row: Dictionary = (schema[path] as Dictionary).duplicate()
			if not row.has("section"):
				row["section"] = str(d.get("section", str(file_v)))
			_schema[path] = row
		var presets: Dictionary = d.get("presets", {})
		for preset: String in presets.keys():
			if not _sets.has(preset):
				_sets[preset] = {}
			var set_d: Dictionary = presets[preset]
			for path: String in set_d.keys():
				if not path.begins_with("_"):
					(_sets[preset] as Dictionary)[path] = set_d[path]


# ---- reading ----

## A number at `path` (`"movement.accel_time"`, `"weapons.weapons.mp40.ads_time"`, `"gunfeel.sway.pos_m"`,
## an array element by index `"weapons.feel.classes.pistol.hip.0"`).
func f(path: String, default: float = 0.0) -> float:
	var v: Variant = value(path, null)
	if v == null or v is Dictionary or v is Array or v is String:
		return default
	return float(v)


func value(path: String, default: Variant = null) -> Variant:
	return _read(_tables_root(), path, default)


func has_path(path: String) -> bool:
	return _read(_tables_root(), path, _MISSING) is not _Missing


## The files' value at `path` (what "Classic" has), whatever is live now.
func base_value(path: String, default: Variant = null) -> Variant:
	return _read(_base, path, default)


## Is a spring / animation layer switched on (gunfeel.json `layers.<name>.on`; the panel's layer switches)?
func layer_on(layer: String) -> bool:
	var layers: Dictionary = (GLData.table("gunfeel") as Dictionary).get("layers", {})
	return bool((layers.get(layer, {}) as Dictionary).get("on", true))


## 1.0 when the layer is on, 0.0 when off: multiply a layer's output by it.
func layer_k(layer: String) -> float:
	return 1.0 if layer_on(layer) else 0.0


# ---- writing ----

## One leaf, live. Returns false when the path does not lead to a leaf's parent (nothing is created above a leaf).
func set_live(path: String, v: Variant) -> bool:
	if not _write(path, v):
		return false
	_touched[path] = true
	changed.emit(path)
	return true


## Back to the files' values (Classic). Emits changed("").
func reset() -> void:
	_restore()
	_current = "classic"
	changed.emit("")


## The files' values, then the preset's writes. A shipped name or a saved user preset. False = unknown name.
func apply_preset(preset: String) -> bool:
	var set_d: Dictionary = preset_set(preset)
	if set_d.is_empty() and not has_preset(preset):
		return false
	_restore()
	for path: String in set_d.keys():
		if _write(path, set_d[path]):
			_touched[path] = true
		else:
			push_warning("GLFeel: preset '%s' names a path that is not in the tables: %s" % [preset, path])
	_current = preset
	changed.emit("")
	return true


## The files' values, then these writes (the panel's A/B of unsaved edits, a preset pasted as JSON).
func apply_set(set_d: Dictionary, label: String = "custom") -> void:
	_restore()
	for path: String in set_d.keys():
		if _write(str(path), set_d[path]):
			_touched[str(path)] = true
	_current = label
	changed.emit("")


func current() -> String:
	return _current


func has_preset(preset: String) -> bool:
	return _sets.has(preset) or FileAccess.file_exists(_user_path(preset))


## Shipped presets in index.json's order, then the player's saved ones by name.
func presets() -> PackedStringArray:
	var out: PackedStringArray = []
	for name_v: Variant in (_index.get("order", []) as Array):
		out.append(str(name_v))
	for preset: String in _sets.keys():
		if not out.has(preset):
			out.append(preset)
	for preset: String in user_presets():
		if not out.has(preset):
			out.append(preset)
	return out


func user_presets() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(USER_DIR)
	if dir == null:
		return out
	for file: String in dir.get_files():
		if file.ends_with(".json"):
			out.append(file.trim_suffix(".json"))
	out.sort()
	return out


func is_user_preset(preset: String) -> bool:
	return not _sets.has(preset) and FileAccess.file_exists(_user_path(preset))


func preset_label(preset: String) -> String:
	return str((_index.get("labels", {}) as Dictionary).get(preset, preset.capitalize()))


func preset_about(preset: String) -> String:
	return str((_index.get("about", {}) as Dictionary).get(preset, ""))


## The writes of a preset (a copy): shipped, or read from user://.
func preset_set(preset: String) -> Dictionary:
	if _sets.has(preset):
		return (_sets[preset] as Dictionary).duplicate(true)
	var p: String = _user_path(preset)
	if FileAccess.file_exists(p):
		return (GLData.load_json(p).get("set", {}) as Dictionary).duplicate(true)
	return {}


## path -> live value, for every written leaf that differs from the files.
func diff() -> Dictionary:
	var out: Dictionary = {}
	for path: String in _touched.keys():
		var now: Variant = value(path, null)
		if not _same(now, base_value(path, null)):
			out[path] = now
	return out


## "Copy as JSON": the diff, sorted by path, pretty.
func to_json() -> String:
	var d: Dictionary = diff()
	var keys: Array = d.keys()
	keys.sort()
	var sorted: Dictionary = {}
	for k: Variant in keys:
		sorted[k] = d[k]
	return JSON.stringify(sorted, "  ")


## Saves the live differences as user://feel_presets/<name>.json and returns the path ("" = could not write).
func save_user_preset(preset: String) -> String:
	var slug: String = _slug(preset)
	if slug == "" or _sets.has(slug):
		return ""
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var file: FileAccess = FileAccess.open(_user_path(slug), FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify({"name": preset, "based_on": _current, "set": diff()}, "  "))
	file.close()
	_current = slug
	return _user_path(slug)


func delete_user_preset(preset: String) -> bool:
	if not is_user_preset(preset):
		return false
	return DirAccess.remove_absolute(_user_path(preset)) == OK


## The A/B pair: `a` is what plays, `b` shows while the A/B key is held.
func set_ab(a: String, b: String) -> void:
	_ab = [a, b]


func ab() -> PackedStringArray:
	return _ab


func hold_b(on: bool) -> void:
	if on == _ab_held:
		return
	_ab_held = on
	apply_preset(_ab[1] if on else _ab[0])


# ---- the panel's rows ----

## The slider row of a path: {section, label, min, max, step, ...}; {} when the path has none.
func describe(path: String) -> Dictionary:
	return _schema.get(path, {})


## Every path that has a slider row, in file order.
func schema_paths() -> PackedStringArray:
	return PackedStringArray(_schema.keys())


## The panel's sections in index.json's order (move, camera, sway, bob, ads, recoil, brass, melee, ...).
func sections() -> PackedStringArray:
	var out: PackedStringArray = []
	for s: Variant in (_index.get("sections", []) as Array):
		out.append(str(s))
	for path: String in _schema.keys():
		var sec: String = str((_schema[path] as Dictionary).get("section", "misc"))
		if not out.has(sec):
			out.append(sec)
	return out


# ---- the panel's gate and what a changed value means (UPDATE 25 section 8, T-357) ----

## A dev run: the process started on the dev launcher scene (DevLauncher.used), or the user argument `--dev`, or the
## environment variable GL_DEV. Not OS.has_feature("editor"): that is true for every player (Play.bat runs the editor
## binary on a clone).
func dev_run() -> bool:
	if DevLauncher.used or OS.get_environment("GL_DEV") != "":
		return true
	return OS.get_cmdline_user_args().has("--dev")


## May the tuning panel (F1, F2) work now? Offline: a dev run or the `tuning_panel` setting. Online: only in a
## private lobby whose host switched "cheats" on (the lobby screen shows it to everyone, joining it is the consent);
## a public lobby never, and a session without a lobby row (LAN / direct) only when it carries cheats and is not public.
func panel_allowed() -> bool:
	if Net.is_online():
		var lob: Dictionary = Net.lobby
		return bool(lob.get("cheats", false)) and not bool(lob.get("is_public", Net.is_webrtc()))
	return dev_run() or bool(GLSettings.values.get("tuning_panel", false))


func is_shipped(preset: String) -> bool:
	return _sets.has(preset)


## A preset's value at `path`: its own write, else the files' value.
func preset_value(preset: String, path: String) -> Variant:
	var set_d: Dictionary = preset_set(preset)
	if set_d.has(path):
		return set_d[path]
	return base_value(path, null)


## How many values differ from preset `preset` (by path; the panel's "N changed").
func differing(preset: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var seen: Dictionary = {}
	var set_d: Dictionary = preset_set(preset)
	for path: Variant in diff().keys():
		seen[str(path)] = true
	for path2: Variant in set_d.keys():
		seen[str(path2)] = true
	for p: String in seen.keys():
		if not _same(value(p, null), preset_value(preset, p)):
			out.append(p)
	out.sort()
	return out


## True when what plays is not a shipped preset as shipped: a saved (user) preset, or any value off its preset.
## Such a match is a practice match (ProfileSave.practice) and shows the TUNING tag.
func deviates() -> bool:
	if is_user_preset(_current):
		return true
	if _sets.has(_current):
		return not differing(_current).is_empty()
	return not diff().is_empty()


# ---- internals ----

class _Missing:
	extends RefCounted

var _MISSING: _Missing = _Missing.new()


func _tables_root() -> Dictionary:
	var root: Dictionary = {}
	for t: String in TABLES:
		root[t] = GLData.table(t)
	return root


func _user_path(preset: String) -> String:
	return USER_DIR + _slug(preset) + ".json"


static func _slug(preset: String) -> String:
	var out: String = ""
	for ch: String in preset.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		elif ch == " ":
			out += "_"
	return out.left(40)


static func _same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	return a == b


static func _step(node: Variant, seg: String) -> Variant:
	if node is Dictionary:
		var d: Dictionary = node
		return d[seg] if d.has(seg) else null
	if node is Array and seg.is_valid_int():
		var arr: Array = node
		var i: int = seg.to_int()
		return arr[i] if i >= 0 and i < arr.size() else null
	return null


func _read(root: Dictionary, path: String, default: Variant) -> Variant:
	var node: Variant = root
	for seg: String in path.split("."):
		if node is Dictionary and not (node as Dictionary).has(seg):
			return default
		if node is Array and (not seg.is_valid_int() or seg.to_int() < 0 or seg.to_int() >= (node as Array).size()):
			return default
		if not (node is Dictionary or node is Array):
			return default
		node = _step(node, seg)
	return node


## Writes one leaf into the live tables. The parent must exist (a Dictionary takes a new key; an Array only an
## index it has). Never replaces a Dictionary with another: a Dictionary value is merged leaf by leaf.
func _write(path: String, v: Variant) -> bool:
	var segs: PackedStringArray = path.split(".")
	if segs.size() < 2 or not TABLES.has(segs[0]):
		return false
	var node: Variant = GLData.table(segs[0])
	for i: int in range(1, segs.size() - 1):
		node = _step(node, segs[i])
		if not (node is Dictionary or node is Array):
			return false
	var last: String = segs[segs.size() - 1]
	if node is Dictionary:
		var d: Dictionary = node
		if v is Dictionary and d.get(last) is Dictionary:
			var ok: bool = true
			for k: Variant in (v as Dictionary).keys():
				ok = _write(path + "." + str(k), (v as Dictionary)[k]) and ok
			return ok
		d[last] = v.duplicate(true) if (v is Dictionary or v is Array) else v
		return true
	if node is Array and last.is_valid_int():
		var arr: Array = node
		var idx: int = last.to_int()
		if idx < 0 or idx >= arr.size():
			return false
		arr[idx] = v
		return true
	return false


## Puts every written leaf back to the files' value (or removes a key the files do not have).
func _restore() -> void:
	for path: String in _touched.keys():
		var b: Variant = _read(_base, path, _MISSING)
		if b is _Missing:
			_erase(path)
		else:
			_write(path, b.duplicate(true) if (b is Dictionary or b is Array) else b)
	_touched.clear()


func _erase(path: String) -> void:
	var segs: PackedStringArray = path.split(".")
	var node: Variant = GLData.table(segs[0])
	for i: int in range(1, segs.size() - 1):
		node = _step(node, segs[i])
		if not (node is Dictionary or node is Array):
			return
	if node is Dictionary:
		(node as Dictionary).erase(segs[segs.size() - 1])
