extends GutTest
## UPDATE 25 (T-357): "no magic numbers left in the scripts". Greps the scripts this update touched, function by
## function, for a literal that is a tunable and should be in a data table. The scope (file, functions or line ranges)
## is gravelight/tests/unit/data/u25_magic_scope.json: every worker adds a line for each file it touched.
##
## What is NOT a tunable (so not flagged): 0, 1, 2, 0.5 (a midpoint), 90 / 180 / 360 (angles), 100 / 1000 (percent,
## milliseconds), an array index `x[3]`, a number in a string or a comment, a `const NAME = value` line (a named, single-
## place number; an entry may set strict_const to flag those too), and a line tagged `# literal-ok: <why>`.
## A `.get("key", fallback)` or `GLFeel.f("path", fallback)` fallback is checked against the data: it must EQUAL the
## table's value (fail when they differ, or when the key is in no table); a neutral fallback (0, 1, 0.5, ...) is exempt.

const SCOPE: String = "res://gravelight/tests/unit/data/u25_magic_scope.json"
const ALLOWED: Array = [0.0, 1.0, 2.0, 0.5, 90.0, 180.0, 360.0, 100.0, 1000.0]
const NUM_RE: String = "(?<![\\w.#&])(\\d+\\.\\d+|\\d+)(?![\\w.])"
const GET_RE: String = "\\.get\\(\\s*\"(\\w+)\"\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\)"
const FEEL_RE: String = "GLFeel\\.f\\(\\s*\"([\\w.]+)\"\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\)"
const INDEX_RE: String = "\\[\\s*-?\\d+\\s*\\]"

var _index: Dictionary = {}   # key -> Array of every number the data tables hold under that key


func before_all() -> void:
	for t: String in GLData.TABLES:
		_collect(GLData.table(t), _index)
	for extra: Variant in GLData.load_json(SCOPE).get("extra_data", []):   # data files read by tools and scripts outside GLData
		_collect(GLData.load_json("res://" + str(extra)), _index)


func _collect(node: Variant, into: Dictionary) -> void:
	if node is Dictionary:
		for k: Variant in (node as Dictionary).keys():
			var v: Variant = (node as Dictionary)[k]
			if v is float or v is int:
				if not into.has(str(k)):
					into[str(k)] = []
				(into[str(k)] as Array).append(float(v))
			else:
				_collect(v, into)
	elif node is Array:
		for e: Variant in node:
			_collect(e, into)


# ---------------------------------------------------------------- the scanner (also unit-tested below)

## The in-scope line numbers (1-based) of `text` for one scope entry; names a missing function in `missing`.
func scope_lines(lines: PackedStringArray, entry: Dictionary, missing: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	if bool(entry.get("all", false)):
		for i: int in lines.size():
			out[i + 1] = true
	for r: Variant in entry.get("lines", []):
		for i2: int in range(int((r as Array)[0]), int((r as Array)[1]) + 1):
			out[i2] = true
	var rx: RegEx = RegEx.new()
	for fn: Variant in entry.get("funcs", []):
		rx.compile("^(static )?func %s\\(" % str(fn))
		var found: bool = false
		for i3: int in lines.size():
			if rx.search(lines[i3]) == null:
				continue
			found = true
			out[i3 + 1] = true
			var j: int = i3 + 1
			while j < lines.size():
				var ln: String = lines[j]
				if ln != "" and not ln.begins_with("\t") and not ln.begins_with(" ") and not ln.begins_with("#"):
					break   # the next top-level line ends the body
				out[j + 1] = true
				j += 1
			break
		if not found:
			missing.append(str(fn))
	return out


## `code` without strings and the trailing comment.
static func strip(code: String) -> String:
	var out: String = ""
	var in_s: String = ""
	var i: int = 0
	while i < code.length():
		var ch: String = code[i]
		if in_s != "":
			if ch == "\\":
				i += 2
				continue
			if ch == in_s:
				in_s = ""
				out += "\"\""
			i += 1
			continue
		if ch == "\"" or ch == "'":
			in_s = ch
		elif ch == "#":
			break
		else:
			out += ch
		i += 1
	return out


## The findings of one scoped line: ["literal 0.035", "fallback ... differs"].
func scan_line(raw: String, allow_extra: Array, strict_const: bool) -> PackedStringArray:
	var found: PackedStringArray = []
	var t: String = raw.strip_edges()
	if t == "" or t.begins_with("#") or raw.contains("# literal-ok"):
		return found
	if t.begins_with("const ") and not strict_const:
		return found
	var rx_get: RegEx = RegEx.create_from_string(GET_RE)
	for m: RegExMatch in rx_get.search_all(raw):
		var verdict: String = fallback_verdict(m.get_string(1), float(m.get_string(2)))
		if verdict != "":
			found.append(verdict)
	var rx_feel: RegEx = RegEx.create_from_string(FEEL_RE)
	for m2: RegExMatch in rx_feel.search_all(raw):
		var live: Variant = GLFeel.value(m2.get_string(1), null)
		if live == null or not (live is float or live is int):
			found.append("GLFeel.f(\"%s\", %s): that path holds no number" % [m2.get_string(1), m2.get_string(2)])
		elif not is_equal_approx(float(live), float(m2.get_string(2))) and not ALLOWED.has(float(m2.get_string(2))):
			found.append("GLFeel.f(\"%s\", %s): the table holds %s" % [m2.get_string(1), m2.get_string(2), str(live)])
	var code: String = strip(raw)
	code = RegEx.create_from_string(GET_RE.replace("\"(\\w+)\"", "\"\"")).sub(code, ".get()", true)   # the fallbacks were judged above
	code = RegEx.create_from_string(FEEL_RE.replace("\"([\\w.]+)\"", "\"\"")).sub(code, "GLFeel.f()", true)
	code = RegEx.create_from_string(INDEX_RE).sub(code, "[]", true)
	var rx_num: RegEx = RegEx.create_from_string(NUM_RE)
	for m3: RegExMatch in rx_num.search_all(code):
		var v: float = float(m3.get_string(1))
		if ALLOWED.has(v) or allow_extra.has(v):
			continue
		found.append("literal %s" % m3.get_string(1))
	return found


## "" when the fallback is fine: neutral, or equal to a number the tables hold under that key.
func fallback_verdict(key: String, fb: float) -> String:
	if ALLOWED.has(fb):
		return ""
	if not _index.has(key):
		return ".get(\"%s\", %s): the key is in no data table (a hidden tunable)" % [key, str(fb)]
	for v: Variant in (_index[key] as Array):
		if is_equal_approx(float(v), fb):
			return ""
	return ".get(\"%s\", %s): the tables hold %s (the fallback must equal the data)" % [key, str(fb), str((_index[key] as Array).slice(0, 4))]


func scan_file(entry: Dictionary) -> PackedStringArray:
	var path: String = "res://" + str(entry["file"])
	var out: PackedStringArray = []
	if not FileAccess.file_exists(path):
		out.append("%s: the file is gone (update the scope)" % path)
		return out
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var missing: PackedStringArray = []
	var scope: Dictionary = scope_lines(lines, entry, missing)
	for fn: String in missing:
		out.append("%s: function %s not found (renamed? update the scope)" % [str(entry["file"]), fn])
	for ln: Variant in scope.keys():
		for f: String in scan_line(lines[int(ln) - 1], entry.get("allow", []), bool(entry.get("strict_const", false))):
			out.append("%s:%d: %s   | %s" % [str(entry["file"]), int(ln), f, lines[int(ln) - 1].strip_edges().left(110)])
	return out


# ---------------------------------------------------------------- the tests

func test_the_touched_scripts_hold_no_tunable_literals() -> void:
	var scope: Dictionary = GLData.load_json(SCOPE)
	var files: Array = scope.get("files", [])
	assert_gt(files.size(), 3, "the scope lists the files")
	var all: PackedStringArray = []
	for entry: Variant in files:
		all.append_array(scan_file(entry as Dictionary))
	for f: String in all:
		fail_test(f)
	assert_eq(all.size(), 0, "%d straggler(s): move the number to its data table (or tag the line `# literal-ok: why`)" % all.size())


func test_every_scope_entry_is_well_formed() -> void:
	for entry: Variant in GLData.load_json(SCOPE).get("files", []):
		var e: Dictionary = entry
		assert_true(e.has("file") and (e.has("funcs") or e.has("lines") or bool(e.get("all", false))), "%s names its scope" % str(e.get("file", "?")))
		assert_true(FileAccess.file_exists("res://" + str(e.get("file", ""))), "%s exists" % str(e.get("file", "?")))


func test_the_scanner_flags_a_hidden_number_and_lets_the_non_tunables_through() -> void:
	assert_eq(scan_line("\tvar k: float = x * 0.035", [], false).size(), 1, "a tunable literal")
	assert_eq(scan_line("\tvar k: float = clampf(x, 0.0, 1.0) * 0.5 + 2", [], false).size(), 0, "0, 1, 2, 0.5 are not tunables")
	assert_eq(scan_line("\tvar a: float = deg_to_rad(90.0) + PI * 0.5", [], false).size(), 0, "angles and PI fractions")
	assert_eq(scan_line("\treturn arr[3] + other[12]", [], false).size(), 0, "an array index")
	assert_eq(scan_line("\tvar s: String = \"speed 4.5 m/s\"  # about 4.5", [], false).size(), 0, "a string and a comment")
	assert_eq(scan_line("const FLASH_S: float = 0.18", [], false).size(), 0, "a named const")
	assert_eq(scan_line("const FLASH_S: float = 0.18", [], true).size(), 1, "unless the entry is strict")
	assert_eq(scan_line("\tvar k: float = x * 0.035   # literal-ok: a pixel size", [], false).size(), 0, "tagged")
	assert_eq(scan_line("\tvar k: float = x * 7.5", [7.5], false).size(), 0, "an entry's own allow-list")
	assert_eq(scan_line("\tfunc_name(a, 3, 1000)", [], false).size(), 1, "an int literal other than the allowed ones")


func test_a_get_fallback_must_equal_the_table_and_a_missing_key_is_a_hidden_tunable() -> void:
	var mv: Dictionary = GLData.table("movement")
	var good: float = float(mv["accel_time"])
	assert_eq(scan_line("\tvar a: float = float(_mv.get(\"accel_time\", %s))" % str(good), [], false).size(), 0, "equal to the table: fine")
	assert_eq(scan_line("\tvar a: float = float(_mv.get(\"accel_time\", %s))" % str(good + 0.37), [], false).size(), 1, "differs from the table: flagged")
	assert_eq(scan_line("\tvar a: float = float(_mv.get(\"no_such_key_anywhere_t357\", 3.3))", [], false).size(), 1, "a key in no table: flagged")
	assert_eq(scan_line("\tvar a: float = float(_mv.get(\"accel_time\", 0.0))", [], false).size(), 0, "a neutral fallback is exempt")
	var walk: float = float(GLData.table("player")["walk_speed"])
	assert_eq(scan_line("\tvar w: float = GLFeel.f(\"player.walk_speed\", %s)" % str(walk), [], false).size(), 0, "GLFeel.f with the table's value")
	assert_eq(scan_line("\tvar w: float = GLFeel.f(\"player.walk_speed\", %s)" % str(walk + 1.0), [], false).size(), 1, "GLFeel.f with a different one")
	assert_eq(scan_line("\tvar w: float = GLFeel.f(\"player.no_such_t357\", 3.3)", [], false).size(), 1, "GLFeel.f with a path that holds nothing")


func test_the_scope_reader_finds_functions_by_name_and_reports_a_missing_one() -> void:
	var lines: PackedStringArray = "extends Node\nconst A: int = 5\n\nfunc one() -> void:\n\tvar x: int = 7\n\nfunc two() -> void:\n\tvar y: int = 9\n\nstatic func three(a: int) -> int:\n\treturn a + 11\n".split("\n")
	var missing: PackedStringArray = []
	var s: Dictionary = scope_lines(lines, {"funcs": ["one", "three", "four"]}, missing)
	assert_true(s.has(4) and s.has(5), "one's body")
	assert_false(s.has(8), "two is out of scope")
	assert_true(s.has(10) and s.has(11), "a static function")
	assert_eq(missing, PackedStringArray(["four"]))
	assert_true(scope_lines(lines, {"lines": [[2, 2]]}, missing).has(2), "a line range")
