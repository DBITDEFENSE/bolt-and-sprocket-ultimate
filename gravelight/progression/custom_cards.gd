class_name CustomCards
extends RefCounted
## UPDATE 32 (T-405, docs/u32/t405_moment_cards.md): calling cards and emblems a player makes from one of their own
## best moments (T-402's stills under user://moments/), bought in the Store with Coupons.
##
## What a purchase makes: the still, cropped (a calling card in the card's own 5:1 shape, an emblem square) and scaled
## to the size the game draws it (store.json "moments": card 1000 x 200 like the stock card art, emblem 256 x 256),
## COPIED as a JPEG into the player's own folder of custom cosmetics (user://custom_cards/<id>.jpg beside the profile,
## never inside moments/, whose folders are pruned), and one item in the profile:
##   "custom_cosmetics": {
##     "next": 1,                       the next number; never goes back, so an id is never reused
##     "items": [{"id": "custom_card_3" | "custom_emblem_4", "kind": "calling_card" | "emblem", "file": "<id>.jpg",
##                "line": the moment's line, "map_id", "map_name", "date": the match's day (YYYY-MM-DD),
##                "made": the purchase day, "crop": the crop position, "source": the request key (idempotency)}]
##   }
## The key is added lazily (shape()); a profile without it simply has none, so no profile version step was needed.
##
## THE PICTURE NEVER LEAVES THE PC. Only ids and numbers travel between players (co-op identity, the lobby row, the
## friends service). PlayerIdentity.build_local() (every outgoing path starts there) sends public_id(): a custom id
## becomes the stock stand-in, STAND_IN ("Field Photo"), a known id every sanitizer already accepts. The picture is
## drawn only on this player's own screen: PlayerCard asks local_view() to swap the stand-in back for the local
## player's equipped custom id. Sending and moderating pictures between players is the owner's decision and is not
## built (the note says what it would take).
##
## A missing or unreadable file never breaks anything: image() returns null and PlayerCard draws the stock default.

const KEY: String = "custom_cosmetics"
const KINDS: PackedStringArray = ["calling_card", "emblem"]
const PREFIX: Dictionary = {"calling_card": "custom_card_", "emblem": "custom_emblem_"}
## The stock stand-in each custom kind travels as (rows in data/gravelight/cosmetics/cards.json).
const STAND_IN: Dictionary = {"calling_card": "card_field_photo", "emblem": "emblem_field_photo"}
const REAL_DIR: String = "user://custom_cards/"
const QA_DIR: String = "user://_qa_custom_cards/"
const LINE_MAX: int = 200
const CFG_DEFAULTS: Dictionary = {"card_price": 500, "emblem_price": 300, "cap": 24, "emblem_size": 256, "jpg_quality": 0.9,
	"card_crops": {"high": 0.3, "middle": 0.42, "low": 0.62}, "emblem_crops": {"left": 0.22, "centre": 0.5, "right": 0.78},
	"default_card_crop": "middle", "default_emblem_crop": "centre", "emblem_v": 0.45}

## Tests point the folders elsewhere ("" = the rule in dir() / MatchMoments.default_root()).
static var dir_override: String = ""
static var moments_root_override: String = ""
static var _images: Dictionary = {}      # id -> Image (RGBA8) or null
static var _sig_frame: int = -1
static var _sig_local: String = ""


# ================================================================== the numbers (store.json "moments")

static func cfg() -> Dictionary:
	var c: Variant = StoreCatalog.cfg().get("moments", {})
	var out: Dictionary = CFG_DEFAULTS.duplicate(true)
	if c is Dictionary:
		for k: Variant in (c as Dictionary).keys():
			out[str(k)] = (c as Dictionary)[k]
	return out


## What making one of `kind` costs, in Coupons (0 for an unknown kind).
static func price(kind: String) -> int:
	match kind:
		"calling_card":
			return maxi(0, int(cfg().get("card_price", 0)))
		"emblem":
			return maxi(0, int(cfg().get("emblem_price", 0)))
	return 0


## How many custom items one profile keeps.
static func cap() -> int:
	return maxi(1, int(cfg().get("cap", 24)))


## The pixel size of the file: a card is the Player Card's unit card (cards.json layout "unit", 1000 x 200, the exact
## shape every card size is drawn in); an emblem a square of emblem_size (the stock emblems are 256).
static func file_size(kind: String) -> Vector2i:
	if kind == "calling_card":
		var u: Array = PlayerCard.layout_cfg().get("unit", [1000, 200])
		return Vector2i(int(u[0]), int(u[1]))
	var s: int = clampi(int(cfg().get("emblem_size", 256)), 32, 1024)
	return Vector2i(s, s)


## The crop positions offered for a kind, in order (the card's band moves up and down: a 5:1 band from a 16:9 still
## spans its whole width; the emblem's square moves left and right).
static func crops(kind: String) -> PackedStringArray:
	var d: Dictionary = cfg().get("card_crops" if kind == "calling_card" else "emblem_crops", {})
	return PackedStringArray(d.keys())


static func default_crop(kind: String) -> String:
	var c: String = str(cfg().get("default_card_crop" if kind == "calling_card" else "default_emblem_crop", ""))
	return c if crops(kind).has(c) else (crops(kind)[0] if not crops(kind).is_empty() else "")


static func crop_word(pos: String) -> String:
	match pos:
		"high":
			return "Higher"
		"middle":
			return "Middle"
		"low":
			return "Lower"
		"left":
			return "Left"
		"centre":
			return "Centre"
		"right":
			return "Right"
	return pos.capitalize()


static func kind_word(kind: String) -> String:
	return "calling card" if kind == "calling_card" else "emblem"


# ================================================================== the crop (pure)

## The region of a still of `src` pixels that becomes a `kind` at crop position `pos`: a card is the widest band of
## the card's shape (centred on the position's height: "middle" is a little above the centre); an emblem the largest
## square (centred on the position's width, a little above the middle in height). Always inside the still.
static func crop_rect(src: Vector2i, kind: String, pos: String) -> Rect2i:
	if src.x < 1 or src.y < 1:
		return Rect2i()
	var c: Dictionary = cfg()
	if kind == "calling_card":
		var fs: Vector2i = file_size("calling_card")
		var aspect: float = float(fs.x) / float(fs.y)
		var w: int = src.x
		var h: int = roundi(float(w) / aspect)
		if h > src.y:
			h = src.y
			w = mini(src.x, roundi(float(h) * aspect))
		var f: float = float((c.get("card_crops", {}) as Dictionary).get(pos, (c.get("card_crops", {}) as Dictionary).get(default_crop(kind), 0.42)))
		var y: int = clampi(roundi(f * src.y - h * 0.5), 0, src.y - h)
		return Rect2i((src.x - w) / 2, y, w, h)
	var side: int = mini(src.x, src.y)
	var fx: float = float((c.get("emblem_crops", {}) as Dictionary).get(pos, (c.get("emblem_crops", {}) as Dictionary).get(default_crop(kind), 0.5)))
	var x: int = clampi(roundi(fx * src.x - side * 0.5), 0, src.x - side)
	var y2: int = clampi(roundi(float(c.get("emblem_v", 0.45)) * src.y - side * 0.5), 0, src.y - side)
	return Rect2i(x, y2, side, side)


## The picture a purchase makes (RGB8, at file_size), from a still. null for an empty still.
static func make_image(still: Image, kind: String, pos: String) -> Image:
	if still == null or still.is_empty():
		return null
	var src: Image = still.duplicate()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGB8)
	var r: Rect2i = crop_rect(src.get_size(), kind, pos)
	if r.size.x < 1 or r.size.y < 1:
		return null
	var out: Image = src.get_region(r)
	var fs: Vector2i = file_size(kind)
	out.resize(fs.x, fs.y, Image.INTERPOLATE_LANCZOS if fs.x < r.size.x else Image.INTERPOLATE_CUBIC)
	return out


# ================================================================== the moments on disk (read only)

static func moments_root() -> String:
	return moments_root_override if moments_root_override != "" else MatchMoments.default_root()


## Every saved moment that still has its picture, newest match first (capture order inside a match):
## [{key, match_id, dir, file, path, kind, line, round, score, map_id, map_name, date}]. Reads match.json files only.
static func list_moments(root: String = "") -> Array:
	var r: String = root if root != "" else moments_root()
	var out: Array = []
	var d: DirAccess = DirAccess.open(r)
	if d == null:
		return out
	var names: Array = []
	for dn: String in d.get_directories():
		if MatchMoments.is_match_dir(dn):
			names.append(dn)
	names.sort()
	names.reverse()
	for mid: Variant in names:
		var dir: String = r.trim_suffix("/") + "/" + str(mid) + "/"
		if not FileAccess.file_exists(dir + "match.json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "match.json"))
		if not (parsed is Dictionary):
			continue
		var rec: Dictionary = parsed
		for m: Variant in rec.get("moments", []):
			if not (m is Dictionary):
				continue
			var f: String = str((m as Dictionary).get("file", ""))
			if not _plain_jpg_name(f) or not FileAccess.file_exists(dir + f):
				continue
			out.append({"key": str(mid) + "/" + f, "match_id": str(mid), "dir": dir, "file": f, "path": dir + f,
				"kind": str((m as Dictionary).get("kind", "")), "line": str((m as Dictionary).get("line", "")).left(LINE_MAX),
				"round": int((m as Dictionary).get("round", 0)), "score": float((m as Dictionary).get("score", 0.0)),
				"map_id": str(rec.get("map_id", "")), "map_name": str(rec.get("map_name", "")),
				"date": str(rec.get("date", "")).left(10)})
	return out


## A file name straight inside a match folder ("03_takedown.jpg"), nothing that climbs out of it.
static func _plain_jpg_name(f: String) -> bool:
	return f != "" and f.get_extension().to_lower() == "jpg" and not f.contains("/") and not f.contains("\\") and not f.contains("..")


## The still's pixels (RGBA8), or null when the file is gone or is not a readable JPEG (never an engine error).
static func load_still(path: String) -> Image:
	return _read_jpg(path)


static func _read_jpg(path: String) -> Image:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 4 or bytes[0] != 0xFF or bytes[1] != 0xD8 or bytes[2] != 0xFF:
		return null
	var img: Image = Image.new()
	if img.load_jpg_from_buffer(bytes) != OK or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


# ================================================================== the profile's items

static func shape(prof: Dictionary) -> Dictionary:
	if not (prof.get(KEY, null) is Dictionary):
		prof[KEY] = {"next": 1, "items": []}
	var s: Dictionary = prof[KEY]
	if not (s.get("items", null) is Array):
		s["items"] = []
	s["next"] = maxi(1, int(s.get("next", 1)) if (s.get("next", 1) is int or s.get("next", 1) is float) else 1)
	var good: Array = []
	for v: Variant in s["items"]:
		if v is Dictionary and is_custom_id(str((v as Dictionary).get("id", ""))) and KINDS.has(str((v as Dictionary).get("kind", ""))) \
				and kind_of_id(str((v as Dictionary)["id"])) == str((v as Dictionary)["kind"]):
			good.append(v)
	s["items"] = good
	return s


## The profile's item rows (shaped when the key is there; a profile without it is not given one by a read).
static func _rows(prof: Dictionary) -> Array:
	return shape(prof)["items"] if prof.get(KEY, null) is Dictionary else []


## The custom items of a profile (copies), of one kind or all, oldest first.
static func items(prof: Dictionary, kind: String = "") -> Array:
	var out: Array = []
	for v: Variant in _rows(prof):
		if kind == "" or str((v as Dictionary)["kind"]) == kind:
			out.append((v as Dictionary).duplicate())
	return out


static func item(prof: Dictionary, id: String) -> Dictionary:
	if not is_custom_id(id):
		return {}
	for v: Variant in _rows(prof):
		if str((v as Dictionary)["id"]) == id:
			return v
	return {}


static func owns(prof: Dictionary, id: String) -> bool:
	return not item(prof, id).is_empty()


static func count(prof: Dictionary) -> int:
	return _rows(prof).size()


## The unlock rule {"custom": kind} (the stand-ins): this profile has made at least one of that kind.
static func has_kind(prof: Dictionary, kind: String) -> bool:
	return not items(prof, kind).is_empty()


static func is_custom_id(id: String) -> bool:
	return Cosmetics.is_id(id) and kind_of_id(id) != ""


static func kind_of_id(id: String) -> String:
	for k: String in KINDS:
		var p: String = str(PREFIX[k])
		if id.begins_with(p) and id.length() > p.length() and id.substr(p.length()).is_valid_int():
			return k
	return ""


## The item made from this request already (its id), "" when none: a second click never makes a second one.
static func find_by_source(prof: Dictionary, source: String) -> String:
	for v: Variant in _rows(prof):
		if str((v as Dictionary).get("source", "")) == source:
			return str((v as Dictionary)["id"])
	return ""


## The request a Store purchase sends through StoreBackend.make_custom: {moment (a list_moments row), kind, crop}.
static func request_for(moment: Dictionary, kind: String, crop: String) -> Dictionary:
	return {"moment": moment, "kind": kind, "crop": crop if crops(kind).has(crop) else default_crop(kind)}


## What makes two requests the same purchase: the moment, the kind and the crop.
static func request_key(req: Dictionary) -> String:
	var m: Dictionary = req.get("moment", {}) if req.get("moment", {}) is Dictionary else {}
	var src: String = str(m.get("key", "")) if str(m.get("key", "")) != "" else str(m.get("path", ""))
	return "%s|%s|%s" % [src, str(req.get("kind", "")), str(req.get("crop", ""))]


# ================================================================== the files

## The folder of this profile's custom pictures: the real one only for a windowed run on the real profile.
static func dir() -> String:
	if dir_override != "":
		return dir_override
	if ProfileSave.path == ProfileSave.PATH and not ProfileSave.is_headless_run():
		return REAL_DIR
	return QA_DIR


static func path_of(it: Dictionary) -> String:
	var f: String = str(it.get("file", ""))
	return dir().path_join(f) if _plain_jpg_name(f) else ""


## Makes the picture for a request and writes its file; the profile is NOT changed (add() does that once the Coupons
## are taken). Returns {ok, reason ("" / "unknown" / "missing" / "write"), id, item}.
static func make(prof: Dictionary, req: Dictionary, today: String) -> Dictionary:
	var kind: String = str(req.get("kind", ""))
	if not KINDS.has(kind):
		return {"ok": false, "reason": "unknown"}
	var m: Dictionary = req.get("moment", {}) if req.get("moment", {}) is Dictionary else {}
	var crop: String = str(req.get("crop", default_crop(kind)))
	var still: Image = load_still(str(m.get("path", "")))
	if still == null:
		return {"ok": false, "reason": "missing"}
	var pic: Image = make_image(still, kind, crop)
	if pic == null:
		return {"ok": false, "reason": "missing"}
	var n: int = int(shape(prof)["next"])
	var id: String = str(PREFIX[kind]) + str(n)
	while owns(prof, id):
		n += 1
		id = str(PREFIX[kind]) + str(n)
	var folder: String = dir()
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
	if not DirAccess.dir_exists_absolute(folder):
		return {"ok": false, "reason": "write"}
	var file: String = id + ".jpg"
	if pic.save_jpg(folder.path_join(file), clampf(float(cfg().get("jpg_quality", 0.9)), 0.3, 1.0)) != OK:
		return {"ok": false, "reason": "write"}
	_images.erase(id)
	var it: Dictionary = {"id": id, "kind": kind, "file": file, "line": str(m.get("line", "")).left(LINE_MAX),
		"map_id": str(m.get("map_id", "")), "map_name": str(m.get("map_name", "")), "date": str(m.get("date", "")).left(10),
		"made": today, "crop": crop, "source": request_key(req), "n": n}
	return {"ok": true, "reason": "", "id": id, "item": it}


## Puts a made item into the profile (after the Coupons were taken). The number moves past it.
static func add(prof: Dictionary, it: Dictionary) -> void:
	var s: Dictionary = shape(prof)
	var row: Dictionary = it.duplicate()
	var n: int = int(row.get("n", 0))
	row.erase("n")
	(s["items"] as Array).append(row)
	s["next"] = maxi(int(s["next"]), n + 1)


## A made file whose purchase did not go through.
static func discard_file(it: Dictionary) -> void:
	var p: String = path_of(it)
	if p != "" and FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_images.erase(str(it.get("id", "")))


## Deletes a custom item: its file, its row, and it comes off the card when it was worn (the stock default shows).
## Coupons are not refunded. Returns false for an id this profile does not have. The caller saves and sends.
static func remove(prof: Dictionary, id: String) -> bool:
	var it: Dictionary = item(prof, id)
	if it.is_empty():
		return false
	discard_file(it)
	(shape(prof)["items"] as Array).erase(it)
	var eq: Variant = prof.get("equipped", null)
	if eq is Dictionary and str((eq as Dictionary).get(str(it["kind"]), "")) == id:
		(eq as Dictionary)[str(it["kind"])] = ""
	return true


## A custom item's picture (RGBA8, cached), or null: no such item in the local profile, the file gone or unreadable.
static func image(id: String, prof: Variant = null) -> Image:
	var p: Dictionary = prof if prof is Dictionary else ProfileSave.profile
	var it: Dictionary = item(p, id)
	if it.is_empty():
		return null
	if _images.has(id):
		return _images[id]
	var img: Image = _read_jpg(path_of(it))
	_images[id] = img
	return img


static func clear_cache() -> void:
	_images.clear()
	_sig_frame = -1


static func display_name(prof: Dictionary, id: String) -> String:
	var it: Dictionary = item(prof, id)
	if it.is_empty():
		return id
	var where: String = str(it.get("map_name", ""))
	return "Your moment" + ((": " + where) if where != "" else "")


# ================================================================== what leaves the PC, and what this screen draws

## The id that may leave this PC for an equipped id: a custom id becomes its kind's stand-in; anything else as it is.
static func public_id(kind: String, id: String) -> String:
	if is_custom_id(id):
		return str(STAND_IN.get(kind_of_id(id), STAND_IN.get(kind, "")))
	return id


## The identity as THIS screen draws it: when it shows a stand-in and the local profile wears a custom item of that
## kind, and the identity is the local player's (`force`, or the same card, tag, friend code, outfits, chalk and
## wheel as the local profile's), the stand-in becomes the custom id. A copy; the identity given is never changed.
## Anyone else's identity, and a local one that wears no custom item, comes back as it is.
static func local_view(identity: Dictionary, force: bool = false, prof: Variant = null) -> Dictionary:
	var card: Variant = identity.get("card", null)
	if not (card is Dictionary):
		return identity
	var want_bg: bool = str((card as Dictionary).get("bg", "")) == str(STAND_IN["calling_card"])
	var want_em: bool = str((card as Dictionary).get("emblem", "")) == str(STAND_IN["emblem"])
	if not want_bg and not want_em:
		return identity
	var p: Dictionary = prof if prof is Dictionary else ProfileSave.profile
	var eq: Dictionary = p.get("equipped", {}) if p.get("equipped", {}) is Dictionary else {}
	var cbg: String = str(eq.get("calling_card", "")) if want_bg else ""
	var cem: String = str(eq.get("emblem", "")) if want_em else ""
	if not (kind_of_id(cbg) == "calling_card" and owns(p, cbg)):
		cbg = ""
	if not (kind_of_id(cem) == "emblem" and owns(p, cem)):
		cem = ""
	if cbg == "" and cem == "":
		return identity
	if not force and not is_local_identity(identity, p):
		return identity
	var out: Dictionary = identity.duplicate(true)
	if cbg != "":
		(out["card"] as Dictionary)["bg"] = cbg
	if cem != "":
		(out["card"] as Dictionary)["emblem"] = cem
	return out


## Whether a (sanitized) identity is the local player's: the fields only Customize changes (not rank or the stat
## numbers, which move during a match before the squad's copy is sent again) match the local profile's.
static func is_local_identity(identity: Dictionary, prof: Variant = null) -> bool:
	var mine: String
	if prof is Dictionary and not is_same(prof, ProfileSave.profile):
		mine = _sig(PlayerIdentity.sanitize(PlayerIdentity.build_local(prof as Dictionary)))
	else:
		# once per frame at most: a scoreboard asks for every row's card every frame
		var f: int = Engine.get_process_frames()
		if f != _sig_frame or _sig_local == "":
			_sig_local = _sig(PlayerIdentity.sanitize(PlayerIdentity.build_local(ProfileSave.profile)))
			_sig_frame = f
		mine = _sig_local
	return _sig(identity) == mine


static func _sig(identity: Dictionary) -> String:
	var card: Dictionary = identity.get("card", {}) if identity.get("card", {}) is Dictionary else {}
	return JSON.stringify([str(identity.get("tag", "")), str(identity.get("friend_code", "")), str(card.get("title", "")),
		str(card.get("favorite", "")), card.get("showcase", []), identity.get("outfits", {}), str(identity.get("chalk", "")),
		identity.get("gestures", []), identity.get("quick_chat", [])])
