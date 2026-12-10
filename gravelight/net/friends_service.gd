class_name FriendsService
extends Node
## UPDATE 30 (T-398; docs/ONLINE.md "Friends", docs/u30/t398_friends.md). The autoload `Friends`: the friends list
## across sessions. No accounts: on its first online use a profile gets a player id and a friend code from the
## service and proves itself with a secret it made itself (FriendsRules.make_secret; kept in the profile, never in an
## export, the identity or a log; the service keeps only its hash). Friendship needs a yes from both sides and lives
## on the service (`supabase/migrations/0004_friends.sql`).
##
## One call does almost everything: the heartbeat (`beat`) reports what this player is doing and brings back the
## friends' presence, the requests and the invites. It runs every heartbeat.menu_s / lobby_s (20 s) in the menus and
## in a lobby, every match_s (60 s) in a match, never while online features are off, and not while the game sits in
## the background longer than background_stop_s outside an online lobby or match. A profile that never used an online
## feature never calls at all: the hub wakes when the Friends page is opened or an online lobby is joined.
##
## Backends, as LobbyService: SupabaseFriendsBackend or MockFriendsService; it follows `Lobbies` (Lobbies.use_mock()
## switches this one too), and a run without a window never talks to the live service.
##
## Everything that arrives is cleaned before it is kept (FriendsRules.clean_*): names through the name filter, cards
## through PlayerIdentity.sanitize. The lists are cached in the profile so the page still shows them when the service
## cannot be reached.

## The lists or the presence changed: redraw.
signal friends_changed
## A new invite from a friend ({code, name, card, lobby, map}). It also stays in `invites` until it lapses.
signal invite_received(invite: Dictionary)
## The hub's own state changed (status, the line the page shows).
signal status_changed
## join_lobby() handed a code to Lobbies.join: the menu should show the lobby screen.
signal join_started(lobby_code: String)
## An action's outcome in plain words (the page shows it under the tabs).
signal notice(text: String, good: bool)

enum Status { OFF, IDLE, STARTING, OK, UNREACHABLE, UNAVAILABLE, MOVED }
const ERR_MOVE_REFUSED: String = "move_refused"

var status: Status = Status.IDLE
## The short key of the last failure ("" = none); FriendsRules.friendly() turns it into the page's line.
var last_error: String = ""
var friends: Array = []
var incoming: Array = []
var outgoing: Array = []
var blocked: Array = []
## code -> presence row, for friends that are online now (absent = offline).
var presence: Dictionary = {}
var invites: Array = []
var backend: Node = null
var backend_kind: String = ""
## Requests handed to the backend, by function name (tests: "online off makes no call").
var calls: Array[String] = []
## The last notice (tests, the page when it opens).
var last_notice: String = ""
var last_copied: String = ""
## True after the service said this profile's code had expired and a new one was made (the page says so once).
var code_renewed: bool = false
## A second client beside the autoload (tests, the smoke): its own profile dictionary (never saved), name, card and
## what it is doing. The autoload itself leaves these empty and reads ProfileSave, Lobbies, Net and GameState.
var profile_override: Variant = null
var name_override: String = ""
var card_override: Dictionary = {}
var state_override: Dictionary = {}
## Tests: a run without a window may use the Supabase backend object (with a URL nothing answers on). Never set in the game.
var allow_live_headless: bool = false

var _port: int = -1
var _active: bool = false
var _busy: bool = false
var _t: float = 0.0            # seconds until the next tick
var _since_call: float = 999.0
var _fails: int = 0
var _rev: String = ""
var _sent_sig: int = 0         # hash of the name + card the service last got from us
var _seen_invites: Dictionary = {}
var _dismissed: Dictionary = {}
var _bg_t: float = -1.0        # seconds in the background (-1 = in front)
var _claim_failed: bool = false
var _cache_dirty_t: float = -1.0
var _prof_ref: Dictionary = {}
var _prof_f: Dictionary = {}
var _prof_set: bool = false
var _sent_invites: Dictionary = {}   # friend code -> the lobby they were invited to
## T-404 (review G): which profile an answer belongs to. Bumped when the profile is swapped (an import) and by
## start_over(); an answer whose call went out under another number is dropped (and never touches _busy again).
var _gen: int = 0
var _status_sig: String = "-"     # T-404 (review D1): status_changed only when what it describes changed
var _sent_state: String = ""      # T-404 (review C): my_state() as the last heartbeat that worked sent it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_cache()
	if profile_override == null:
		Lobbies.joined.connect(func(_l: Dictionary) -> void: activate())
		Lobbies.changed.connect(_on_lobby_changed)
		Lobbies.left.connect(func(_why: String) -> void: _on_lobby_changed())
		GLBus.match_started.connect(func(_m: StringName) -> void: poke(true))
	_refresh_status()


# ================================================================== the profile

## The profile's `friends` block (FriendsRules.ensure, once per profile: a swapped profile, an import or a test's
## fresh one, is noticed here and the lists are read again from its cache).
func prof() -> Dictionary:
	var p: Dictionary = ProfileSave.profile
	if profile_override is Dictionary:
		p = profile_override
	if not is_same(p, _prof_ref) or not is_same(p.get("friends"), _prof_f):
		var swapped: bool = _prof_set
		_prof_ref = p
		_prof_f = FriendsRules.ensure(p)
		_prof_set = true
		if swapped:
			_on_profile_swapped()
	return _prof_f


func _on_profile_swapped() -> void:
	_gen += 1          # an answer still on its way belongs to the old profile: dropped when it comes
	_busy = false
	_sent_state = ""
	_sent_invites = {}
	_load_cache()
	presence = {}
	invites = []
	_rev = ""
	_sent_sig = 0
	_fails = 0
	_claim_failed = false
	code_renewed = false
	last_error = ""
	_seen_invites = {}
	_dismissed = {}
	_active = false
	status = Status.IDLE
	_t = 0.0
	_refresh_status.call_deferred()
	friends_changed.emit.call_deferred()


func _save() -> void:
	_cache_dirty_t = -1.0
	if profile_override == null:
		ProfileSave.save_profile()


func setting(key: String) -> bool:
	return bool((prof()["settings"] as Dictionary).get(key, false))


func online_on() -> bool:
	return setting("online")


func is_registered() -> bool:
	return str(prof()["id"]) != "" and FriendsRules.is_secret(str(prof()["secret"]))


## This profile's friend code ("" until it has one), and as it is shown.
func my_code() -> String:
	return str(prof()["code"])


func my_code_text() -> String:
	return FriendsRules.format_code(my_code())


func _load_cache() -> void:
	var c: Dictionary = prof()["cache"]
	var lim: int = FriendsRules.limit("friends_max", 100)
	friends = FriendsRules.clean_people(c.get("friends", []), lim)
	incoming = FriendsRules.clean_people(c.get("incoming", []), FriendsRules.limit("pending_in_max", 50))
	outgoing = FriendsRules.clean_people(c.get("outgoing", []), FriendsRules.limit("pending_out_max", 20))
	blocked = FriendsRules.clean_people(c.get("blocked", []), FriendsRules.limit("blocks_max", 100))


## The lists into the profile's cache. A changed list is saved at once; a friend's new name or card alone waits
## (heartbeat.cache_save_s), so the profile's rolling backups are not spent on other people's card edits.
func _store_cache(membership_changed: bool) -> void:
	var slim: Callable = func(list: Array) -> Array:
		var out: Array = []
		for p: Dictionary in list:
			out.append({"code": p["code"], "name": p["name"], "card": PlayerIdentity.lobby_card(p["card"])})
		return out
	prof()["cache"] = {"friends": slim.call(friends), "incoming": slim.call(incoming), "outgoing": slim.call(outgoing),
		"blocked": slim.call(blocked), "at": int(Time.get_unix_time_from_system())}
	if membership_changed:
		_save()
	elif _cache_dirty_t < 0.0:
		_cache_dirty_t = float(FriendsRules.beat_cfg().get("cache_save_s", 600))


# ================================================================== backends

func _sync_backend() -> void:
	var kind: String = Lobbies.backend_kind
	var port: int = Lobbies.mock_port if kind == "mock" else 0
	if backend != null and is_instance_valid(backend) and kind == backend_kind and port == _port:
		return
	if backend != null and is_instance_valid(backend):
		backend.queue_free()
	if kind == "mock":
		backend = MockFriendsService.new(port)
	elif ProfileSave.is_headless_run() and not allow_live_headless:
		backend = SupabaseFriendsBackend.new("", "")   # a run without a window never talks to the live service
	else:
		backend = SupabaseFriendsBackend.new(str(Lobbies.cfg().get("supabase_url", "")), str(Lobbies.cfg().get("supabase_anon_key", "")))
	backend.name = "Backend"
	backend_kind = kind
	_port = port
	add_child(backend)


## Every call goes through here. With online features off nothing is sent: the answer is "off".
func _call(fn: String, args: Dictionary, cb: Callable) -> void:
	if not online_on():
		cb.call(false, null, "off")
		return
	_sync_backend()
	calls.append(fn)
	_since_call = 0.0
	backend.call("request", fn, args, cb)


func _auth(extra: Dictionary = {}) -> Dictionary:
	var a: Dictionary = {"id": str(prof()["id"]), "secret": str(prof()["secret"])}
	a.merge(extra, true)
	return a


# ================================================================== the heartbeat

## Wakes the hub (the Friends page opened, an online lobby joined): from here on it registers this profile if it has
## no friend code yet and keeps the list current. Does nothing while online features are off.
func activate() -> void:
	prof()   # (a profile swapped this frame is noticed first: it resets the hub)
	_active = true
	if status == Status.UNAVAILABLE or status == Status.UNREACHABLE:
		return
	_t = minf(_t, 0.0)
	_refresh_status()


## Try again now (the page's Retry): clears a "not reachable" / "not switched on" state and a failed move.
func retry() -> void:
	prof()
	_active = true
	_fails = 0
	_claim_failed = false
	last_error = ""
	if status != Status.MOVED:
		status = Status.IDLE
	_t = 0.0
	_refresh_status()


## Ask for a fresh list soon (a lobby was joined or left, a match started): not sooner than heartbeat.min_gap_s
## after the last call. T-404 (review C): `Lobbies.changed` fires on every Find a Game refresh (5 s) and on every
## roster change, so a poke only counts when what the heartbeat would report of this player differs from what the
## last one sent (`force`: a match started, the window came back), and never while calls are failing (the backoff
## decides when the next one goes).
func poke(force: bool = false) -> void:
	if _fails > 0:
		return
	if not force and _state_key() == _sent_state:
		return
	_t = minf(_t, maxf(0.0, float(FriendsRules.beat_cfg().get("min_gap_s", 5)) - _since_call))


## What a heartbeat would report of this player now, as one string (the poke compares it with the last one sent).
func _state_key() -> String:
	return JSON.stringify(my_state())


## True when an answer's call went out for another profile (or before start_over). prof() first: a profile swapped
## since is noticed there and bumps _gen.
func _stale(g: int) -> bool:
	prof()
	return g != _gen


func _soon() -> void:
	_t = minf(_t, maxf(float(FriendsRules.beat_cfg().get("action_gap_s", 1.2)) - _since_call, 0.05))


## Whether the hub may call the service at all right now.
func wants_calls() -> bool:
	if not online_on() or status == Status.UNAVAILABLE or status == Status.MOVED:
		return false
	if not (_active or is_registered() or _has_ticket()):
		return false
	return not background_stopped()


func _has_ticket() -> bool:
	return str(prof()["move"]) != "" and str(prof()["id"]) != "" and not FriendsRules.is_secret(str(prof()["secret"]))


## True while the game has been in the background longer than background_stop_s and is not in an online lobby or
## match (a host waiting for friends with the window behind another keeps its presence).
func background_stopped() -> bool:
	if _bg_t < float(FriendsRules.beat_cfg().get("background_stop_s", 60)):
		return false
	var st: String = str(my_state().get("status", "menu"))
	return st == "menu" or not _in_online_session()


func _in_online_session() -> bool:
	return profile_override == null and Net.is_online()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_background(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_background(false)


## The window went to the background / came back (tests call it; `elapsed`: seconds already spent there).
func set_background(on: bool, elapsed: float = 0.0) -> void:
	var was_stopped: bool = background_stopped()
	_bg_t = elapsed if on else -1.0
	if not on and was_stopped:
		poke(true)


## The seconds between two heartbeats for what this player is doing now.
func interval() -> float:
	var b: Dictionary = FriendsRules.beat_cfg()
	match str(my_state().get("status", "menu")):
		"match":
			return float(b.get("match_s", 60))
		"lobby":
			return float(b.get("lobby_s", 20))
	return float(b.get("menu_s", 20))


func _process(delta: float) -> void:
	_since_call += delta
	if _bg_t >= 0.0:
		_bg_t += delta
	if _cache_dirty_t >= 0.0:
		_cache_dirty_t -= delta
		if _cache_dirty_t < 0.0:
			_save()
	if _busy or not wants_calls():
		return
	_t -= delta
	if _t <= 0.0:
		_tick()


func _tick() -> void:
	if _has_ticket():
		if not _claim_failed:
			_claim()
		return
	if not is_registered():
		_register()
		return
	_beat()


func _backoff() -> float:
	_fails += 1
	return minf(interval() * pow(2.0, float(mini(_fails, 6))), float(FriendsRules.beat_cfg().get("backoff_max_s", 300)))


## A failure every call can meet. Returns true when it was handled here.
func _common_failure(e: String) -> bool:
	last_error = e
	match e:
		"off":
			pass
		"not_applied", "not_configured":
			status = Status.UNAVAILABLE   # nothing more is sent until retry()
		"bad_secret":
			status = Status.MOVED
		"no_player":
			# the service no longer knows this profile (not heard from for player_ttl_days): start again with a new code
			var f: Dictionary = prof()
			f["id"] = ""
			f["code"] = ""
			f["secret"] = ""
			code_renewed = true
			_rev = ""
			_save()
			if profile_override == null:
				Net.invalidate_identity()
			_t = 0.0
			status = Status.STARTING
		"slow_down":
			_t = 2.0
		_:
			status = Status.UNREACHABLE
			_t = _backoff()
	_refresh_status()
	return true


func _my_name() -> String:
	return name_override if name_override != "" else Lobbies.display_name()


## The small card the service keeps for this player (what a lobby row shows of a host): ids and numbers only.
func _my_card() -> Dictionary:
	if not card_override.is_empty():
		return PlayerIdentity.lobby_card(PlayerIdentity.sanitize(card_override))
	return PlayerIdentity.lobby_card(PlayerIdentity.sanitize(PlayerIdentity.build_local()))


func _register() -> void:
	var f: Dictionary = prof()
	if not FriendsRules.is_secret(str(f["secret"])):
		f["secret"] = FriendsRules.make_secret()
		_save()   # before the call: an answer that gets lost is found again with the same secret
	_busy = true
	status = Status.STARTING
	_refresh_status()
	var g: int = _gen
	_call("register", {"secret": str(f["secret"]), "name": _my_name(), "card": _my_card()}, func(ok: bool, result: Variant, e: String) -> void:
		if _stale(g):
			return
		_busy = false
		if not ok or not (result is Dictionary) or FriendsRules.clean_code((result as Dictionary).get("code", "")) == "":
			_common_failure(e if e != "" else "network")
			return
		var p: Dictionary = prof()
		p["id"] = str((result as Dictionary)["id"])
		p["code"] = FriendsRules.clean_code((result as Dictionary)["code"])
		_save()
		_fails = 0
		last_error = ""
		status = Status.OK
		_t = 0.05
		if profile_override == null and Net.is_online() and not Net.in_match:
			Net.send_identity()   # the squad gets the new code
		_refresh_status()
		friends_changed.emit())


## An imported profile: trade the export's one-use ticket for a new secret of this PC's own.
## T-404 (review A): the new secret is made once and kept in the profile (`move_secret`) BEFORE the call, and every
## try sends that same one: a claim the service took whose answer was lost (the timeout, a blip, the game closed) is
## then not lost. A service with 0005 answers the same claim again with the player; one with only 0004 answers
## move_refused (the ticket is spent), so before calling a move failed the hub asks the service whether the kept
## secret already opens this profile (a heartbeat with it). "rate_limited", "slow_down", network and http errors
## are "try again later" (the backoff), never a failed move.
func _claim() -> void:
	var f: Dictionary = prof()
	if not FriendsRules.is_secret(str(f["move_secret"])):
		f["move_secret"] = FriendsRules.make_secret()
		_save()   # before the call: a lost answer is tried again with this same secret
	var fresh: String = str(f["move_secret"])
	_busy = true
	status = Status.STARTING
	_refresh_status()
	var g: int = _gen
	_call("move_claim", {"code": str(f["code"]), "token": str(f["move"]), "secret": fresh}, func(ok: bool, result: Variant, e: String) -> void:
		if _stale(g):
			return
		_busy = false
		if ok and result is Dictionary and FriendsRules.clean_code((result as Dictionary).get("code", "")) != "":
			_claimed(str((result as Dictionary).get("id", "")), str((result as Dictionary)["code"]), fresh)
			return
		if ok or e == "" or e == ERR_MOVE_REFUSED:
			_check_claim(fresh)
			return
		_common_failure(e))   # network, http_*, rate_limited, slow_down, not_applied, ...: later, never a failed move


## The service said move_refused: maybe because it already took this very claim (0004 answers a repeated one so).
## A heartbeat with the kept secret tells: it works -> the list is here; bad_secret / no_player -> the move really
## failed; anything else -> try again later.
func _check_claim(fresh: String) -> void:
	var f: Dictionary = prof()
	if str(f["id"]) == "":
		_claim_refused(ERR_MOVE_REFUSED)
		return
	var st: Dictionary = my_state()
	st["next_s"] = int(interval())
	_busy = true
	var g: int = _gen
	_call("beat", {"id": str(f["id"]), "secret": fresh, "state": st, "have": ""}, func(ok: bool, result: Variant, e: String) -> void:
		if _stale(g):
			return
		_busy = false
		if ok and result is Dictionary:
			_claimed(str(prof()["id"]), str((result as Dictionary).get("code", prof()["code"])), fresh)
			return
		if e == "bad_secret" or e == "no_player":
			_claim_refused(ERR_MOVE_REFUSED)
			return
		_common_failure(e if e != "" else "network"))


func _claimed(id: String, code: String, fresh: String) -> void:
	var p: Dictionary = prof()
	if id != "":
		p["id"] = id
	if FriendsRules.clean_code(code) != "":
		p["code"] = FriendsRules.clean_code(code)
	p["secret"] = fresh
	p["move"] = ""
	p["move_secret"] = ""
	_save()
	_fails = 0
	_claim_failed = false
	last_error = ""
	status = Status.OK
	_t = 0.05
	_say("Your friends list moved to this PC.", true)
	_refresh_status()


func _claim_refused(e: String) -> void:
	_claim_failed = true
	last_error = ERR_MOVE_REFUSED if e == "" or e == ERR_MOVE_REFUSED else e
	status = Status.IDLE
	_refresh_status()


## What this player is doing, as the heartbeat reports it: {status, map, round, players, slots, lobby, hidden, next_s}.
## lobby (the join code) only goes out from an open lobby while "Friends can join me without asking" is on.
func my_state() -> Dictionary:
	var out: Dictionary = {"status": "menu", "map": "", "round": 0, "players": 0, "slots": 0, "lobby": ""}
	if not state_override.is_empty():
		out.merge(state_override, true)
	elif profile_override == null:
		if Lobbies.state == LobbyService.State.IN_LOBBY and Net.is_online() and not Net.in_match:
			out["status"] = "lobby"
			out["map"] = str(Net.lobby.get("map_id", Lobbies.current.get("map_id", "")))
			out["players"] = Net.player_ids().size()
			out["slots"] = Net.max_slots()
			if setting("open_join"):
				out["lobby"] = FriendsRules.clean_lobby(str(Net.lobby.get("code", Lobbies.current.get("code", ""))))
		elif GameState.phase == GameState.Phase.PLAYING:
			out["status"] = "match"
			out["map"] = String(GameState.map_id)
			out["round"] = RoundManager.current_round
			out["players"] = Net.human_pids().size() if Net.is_online() else 1
			out["slots"] = Net.max_slots() if Net.is_online() else 0
	out["hidden"] = setting("appear_offline")
	return out


func _beat() -> void:
	var st: Dictionary = my_state()
	match str(st.get("status", "menu")):
		"match":
			st["next_s"] = int(FriendsRules.beat_cfg().get("match_s", 60))
		"lobby":
			st["next_s"] = int(FriendsRules.beat_cfg().get("lobby_s", 20))
		_:
			st["next_s"] = int(FriendsRules.beat_cfg().get("menu_s", 20))
	var nm: String = _my_name()
	var card: Dictionary = _my_card()
	var sig: int = (nm + JSON.stringify(card)).hash()
	if sig != _sent_sig:
		st["name"] = nm
		st["card"] = card
	_busy = true
	var g: int = _gen
	var key: String = _state_key()
	_call("beat", _auth({"state": st, "have": _rev}), func(ok: bool, result: Variant, e: String) -> void:
		if _stale(g):
			return
		_busy = false
		if not ok or not (result is Dictionary):
			_common_failure(e if e != "" else "network")
			return
		_sent_sig = sig
		_sent_state = key
		_fails = 0
		last_error = ""
		status = Status.OK
		_t = interval()
		_apply(result as Dictionary)
		_refresh_status()
		_after_beat())


func _apply(r: Dictionary) -> void:
	var changed: bool = false
	if r.get("people", null) is Dictionary:
		var p: Dictionary = r["people"]
		var before: String = _membership()
		friends = FriendsRules.clean_people(p.get("friends", []), FriendsRules.limit("friends_max", 100))
		incoming = FriendsRules.clean_people(p.get("incoming", []), FriendsRules.limit("pending_in_max", 50))
		outgoing = FriendsRules.clean_people(p.get("outgoing", []), FriendsRules.limit("pending_out_max", 20))
		blocked = FriendsRules.clean_people(p.get("blocked", []), FriendsRules.limit("blocks_max", 100))
		_rev = str(r.get("rev", ""))
		_store_cache(_membership() != before)
		changed = true
	var pres: Dictionary = {}
	var mine: Dictionary = {}
	for f: Dictionary in friends:
		mine[f["code"]] = true
	if r.get("presence", null) is Array:
		for v: Variant in r["presence"]:
			var row: Dictionary = FriendsRules.clean_presence(v)
			if not row.is_empty() and mine.has(row["code"]):
				pres[row["code"]] = row
	if pres != presence:
		presence = pres
		changed = true
	var live: Array = []
	var keys: Dictionary = {}
	if r.get("invites", null) is Array:
		for v2: Variant in r["invites"]:
			var iv: Dictionary = FriendsRules.clean_invite(v2)
			if iv.is_empty() or not mine.has(iv["code"]):
				continue
			var key: String = "%s|%s" % [iv["code"], iv["lobby"]]
			keys[key] = true
			if _dismissed.has(key):
				continue
			live.append(iv)
	for k: Variant in _dismissed.keys():
		if not keys.has(k):
			_dismissed.erase(k)
	var fresh: Array = []
	for iv2: Dictionary in live:
		var key2: String = "%s|%s" % [iv2["code"], iv2["lobby"]]
		if not _seen_invites.has(key2):
			fresh.append(iv2)
	_seen_invites = keys
	if live != invites:
		invites = live
		changed = true
	if changed:
		friends_changed.emit()
	for iv3: Dictionary in fresh:
		invite_received.emit(iv3)


func _membership() -> String:
	var parts: PackedStringArray = []
	for list: Array in [friends, incoming, outgoing, blocked]:
		var codes: PackedStringArray = []
		for p: Dictionary in list:
			codes.append(str(p["code"]))
		parts.append(",".join(codes))
	return "|".join(parts)


## After a good heartbeat: tell the service about an export's ticket, once.
func _after_beat() -> void:
	var h: String = str(prof()["move_arm"])
	if h == "" or _busy:
		return
	_busy = true
	var g: int = _gen
	_call("move_arm", _auth({"token_hash": h}), func(ok: bool, _r: Variant, _e: String) -> void:
		if _stale(g):
			return
		_busy = false
		if ok and str(prof()["move_arm"]) == h:
			prof()["move_arm"] = ""
			_save())


func _on_lobby_changed() -> void:
	if is_registered() or _active:
		poke()


func _refresh_status() -> void:
	if not online_on():
		status = Status.OFF
	elif status == Status.OFF:
		status = Status.IDLE
	# T-404 (review D1): only when something the page or the strip shows of the hub changed (it ran after every
	# heartbeat, and the lobby's Invite list rebuilt its rows, and lost a controller's focus, every 20 s)
	var sig: String = JSON.stringify([status, last_error, _claim_failed, code_renewed, my_code(), is_registered(), online_on()])
	if sig == _status_sig:
		return
	_status_sig = sig
	status_changed.emit()


## The plain line the page shows above the list ("" when all is well).
func status_line() -> String:
	if not online_on():
		return FriendsRules.friendly("off")
	if status == Status.MOVED:
		return FriendsRules.friendly("bad_secret")
	if _claim_failed:
		return FriendsRules.friendly(last_error if last_error != "" else "move_refused")
	if status == Status.UNAVAILABLE or status == Status.UNREACHABLE:
		return FriendsRules.friendly(last_error if last_error != "" else "network")
	if status == Status.STARTING and my_code() == "":
		return "Getting your friend code..."
	if code_renewed:
		return FriendsRules.friendly("no_player") + " This is your new one; your friends will need it."
	return ""


## Whether the page should offer "Start a new friend code" (the list moved away, or a move here failed).
func can_start_over() -> bool:
	return status == Status.MOVED or _claim_failed


# ================================================================== what the page asks

func online_friends() -> Array:
	var out: Array = []
	for f: Dictionary in FriendsRules.sorted_friends(friends, presence):
		if presence.has(f["code"]):
			out.append(f)
	return out


func online_count() -> int:
	return presence.size()


func sorted_friends() -> Array:
	return FriendsRules.sorted_friends(friends, presence)


func presence_of(code: String) -> Dictionary:
	return presence.get(code, {})


## "self", "friend", "incoming", "outgoing", "blocked" or "" for a code.
func relation(code: String) -> String:
	if code != "" and code == my_code():
		return "self"
	var lists: Dictionary = {"friend": friends, "incoming": incoming, "outgoing": outgoing, "blocked": blocked}
	for k: String in lists.keys():
		for p: Dictionary in lists[k]:
			if str(p["code"]) == code:
				return k
	return ""


func name_of(code: String) -> String:
	for list: Array in [friends, incoming, outgoing, blocked]:
		for p: Dictionary in list:
			if str(p["code"]) == code:
				return str(p["name"])
	return FriendsRules.format_code(code)


## The lobby this player could invite a friend to right now ("" = none).
func invite_lobby() -> String:
	if not state_override.is_empty():
		return FriendsRules.clean_lobby(str(state_override.get("invite_lobby", state_override.get("lobby", ""))))
	if profile_override == null and Lobbies.state == LobbyService.State.IN_LOBBY and Net.is_online() and not Net.in_match:
		return FriendsRules.clean_lobby(str(Net.lobby.get("code", Lobbies.current.get("code", ""))))
	return ""


func _say(text: String, good: bool) -> void:
	last_notice = text
	notice.emit(text, good)


## One action: needs a friend code of our own first; says the outcome; asks for a fresh list right after.
func _act(fn: String, args: Dictionary, good_text: Callable) -> void:
	if not online_on():
		_say(FriendsRules.friendly("off"), false)
		return
	if not is_registered():
		activate()
		_say("One moment: your friend code is being made. Try again in a few seconds.", false)
		return
	var g: int = _gen
	_call(fn, _auth(args), func(ok: bool, result: Variant, e: String) -> void:
		if _stale(g):
			return   # asked for another profile (an import came in meanwhile): not this one's answer
		if not ok:
			if e == "bad_secret" or e == "no_player" or e == "not_applied" or e == "not_configured":
				_common_failure(e)
			_say(FriendsRules.friendly(e if e != "" else "network"), false)
			return
		_say(str(good_text.call(result if result is Dictionary else {})), true)
		_soon())


## Add a friend by the code they gave you (any case, with or without dashes).
func add(code_text: String) -> void:
	var c: String = FriendsRules.clean_code(code_text)
	if c == "":
		_say(FriendsRules.friendly("bad_code"), false)
		return
	if c == my_code():
		_say(FriendsRules.friendly("self"), false)
		return
	_act("request", {"code": c}, func(r: Dictionary) -> String:
		var nm: String = PlayerIdentity.clean_name(str(r.get("name", ""))) if r.get("name", "") is String else "that player"
		return "You and %s are now friends." % nm if str(r.get("state", "")) == "friends" else "Request sent to %s. They need to say yes." % nm)


func accept(code: String) -> void:
	var nm: String = name_of(code)
	_act("accept", {"code": code}, func(_r: Dictionary) -> String: return "You and %s are now friends." % nm)


func decline(code: String) -> void:
	_act("remove", {"code": code}, func(_r: Dictionary) -> String: return "Request declined.")


func cancel(code: String) -> void:
	_act("remove", {"code": code}, func(_r: Dictionary) -> String: return "Request cancelled.")


func remove(code: String) -> void:
	var nm: String = name_of(code)
	_act("remove", {"code": code}, func(_r: Dictionary) -> String: return "%s is no longer on your friends list." % nm)


## Block a player: no more requests or invites from them. They are not told.
func block(code: String) -> void:
	var nm: String = name_of(code)
	_act("block", {"code": code, "on": true}, func(_r: Dictionary) -> String: return "%s is blocked. They are not told." % nm)


func unblock(code: String) -> void:
	_act("block", {"code": code, "on": false}, func(_r: Dictionary) -> String: return "Unblocked.")


## Invite a friend to the lobby this player is in.
func invite(code: String) -> void:
	if not online_on():
		_say(FriendsRules.friendly("off"), false)
		return
	var lobby: String = invite_lobby()
	if lobby == "":
		_say(FriendsRules.friendly("no_lobby"), false)
		return
	var nm: String = name_of(code)
	# T-404 (review D5): "Invited" only once the service took it (a failed invite leaves the button usable)
	_act("invite", {"code": code, "lobby": lobby}, func(_r: Dictionary) -> String:
		_sent_invites[code] = lobby
		return "Invite sent to %s." % nm)


## Whether this friend was already invited to the lobby this player is in now (the Invite button reads "Invited").
func was_invited(code: String) -> bool:
	return invite_lobby() != "" and str(_sent_invites.get(code, "")) == invite_lobby()


## Dismiss an invite (it goes from the list at once; the service is told).
func dismiss_invite(inv: Dictionary) -> void:
	var key: String = "%s|%s" % [str(inv.get("code", "")), str(inv.get("lobby", ""))]
	_dismissed[key] = true
	var kept: Array = []
	for iv: Dictionary in invites:
		if "%s|%s" % [iv["code"], iv["lobby"]] != key:
			kept.append(iv)
	if kept.size() != invites.size():
		invites = kept
		friends_changed.emit()
	if is_registered() and online_on():
		_call("invite_clear", _auth({"code": str(inv.get("code", ""))}), func(_a: bool, _b: Variant, _c: String) -> void: pass)


## Join the lobby an invite names (through the existing join-by-code path).
func accept_invite(inv: Dictionary) -> void:
	var lobby: String = FriendsRules.clean_lobby(inv.get("lobby", ""))
	dismiss_invite(inv)
	if lobby != "":
		join_lobby(lobby)


## Join a friend who is in a lobby that can be joined. False when they are not.
func join_friend(code: String) -> bool:
	var p: Dictionary = presence_of(code)
	if not FriendsRules.joinable(p):
		_say("%s can't be joined right now." % name_of(code), false)
		return false
	join_lobby(str(p["lobby"]))
	return true


func join_lobby(lobby_code: String) -> void:
	if profile_override != null:
		return
	Lobbies.join(lobby_code)
	join_started.emit(lobby_code)
	poke()


func copy_code() -> String:
	last_copied = my_code_text()
	if last_copied != "" and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(last_copied)
	return last_copied


# ================================================================== settings

## Online features on / off. Off: no call is made at all, the list stays as last known, the squad no longer gets
## this profile's friend code.
func set_online(on: bool) -> void:
	(prof()["settings"] as Dictionary)["online"] = on
	_save()
	if on:
		status = Status.IDLE
		_fails = 0
		last_error = ""
		_t = 0.0
	else:
		presence = {}
		invites = []
		_rev = ""
		friends_changed.emit()
	_refresh_status()


## Appear offline: friends see you as offline; you still see them.
func set_appear_offline(on: bool) -> void:
	(prof()["settings"] as Dictionary)["appear_offline"] = on
	_save()
	_soon()


## "Friends can join me without asking": friends see your lobby's code and a Join button while it has room.
func set_open_join(on: bool) -> void:
	(prof()["settings"] as Dictionary)["open_join"] = on
	_save()
	_soon()


## After "moved to another PC" or a move that could not be made: drop the old code and get a new one.
func start_over() -> void:
	var f: Dictionary = prof()
	for k: String in ["id", "code", "secret", "move", "move_arm", "move_secret"]:
		f[k] = ""
	_gen += 1          # an answer still on its way was for the code that is gone
	_busy = false
	_sent_state = ""
	_sent_invites = {}
	friends = []
	incoming = []
	outgoing = []
	blocked = []
	presence = {}
	invites = []
	_rev = ""
	_claim_failed = false
	last_error = ""
	status = Status.IDLE
	_store_cache(true)
	if profile_override == null:
		Net.invalidate_identity()
	_active = true
	_t = 0.0
	_refresh_status()
	friends_changed.emit()


## Remove this profile from the service (its code, its list, its requests and blocks) and forget it here.
func forget() -> void:
	if not is_registered() or not online_on():
		start_over()
		_active = false
		return
	var g: int = _gen
	_call("forget", _auth(), func(ok: bool, _r: Variant, e: String) -> void:
		if _stale(g):
			return
		if not ok and e != "no_player":
			_say(FriendsRules.friendly(e if e != "" else "network"), false)
			return
		start_over()
		_active = false
		_say("Your friend code and your list were removed from the service.", true))
