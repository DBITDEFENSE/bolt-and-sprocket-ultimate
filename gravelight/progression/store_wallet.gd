class_name StoreWallet
extends RefCounted
## UPDATE 30 (T-399, docs/STORE.md): the Store's part of a profile, and the only code that changes it. Pure: every
## function works on a profile dictionary handed to it (no autoload reads), so the tests pin each rule and
## ProfileSave._migrate_to_6 can call it.
##
## profile v6 adds one key:
##   "store": {
##     "wallet": 0,           Coupons in hand; never below 0
##     "owned": [],           store item ids (a bundle's parts and the bundle itself)
##     "ledger": [],          newest last, at most store.json ledger_max lines:
##                            {"t": unix seconds, "kind": "earn" | "grant" | "buy", "ref": what, "delta": +/-n, "balance": n}
##     "grant_done": false,   the one-time gift by rank has been worked out (even when it was 0)
##     "earned": 0,           every Coupon this profile ever got (matches and the gift)
##     "spent": 0,            every Coupon it ever spent; wallet == earned - spent
##     "last_earn_day": ""    "YYYY-MM-DD" of the last match that paid the first-match-of-the-day bonus
##   }
## NO REAL MONEY: nothing here is bought. The wallet lives in the player's own profile file, which the player can
## edit; that is fine for a currency you earn and is the reason paid goods need a server (docs/STORE.md).

const KEY: String = "store"
const LEDGER_MAX_DEFAULT: int = 100


static func defaults() -> Dictionary:
	return {"wallet": 0, "owned": [], "ledger": [], "grant_done": false, "earned": 0, "spent": 0, "last_earn_day": ""}


## What profile v6 adds to a profile (ProfileSave.new_profile and _migrate_to_6).
static func profile_defaults() -> Dictionary:
	return {KEY: defaults()}


## The profile's store dictionary with every key present and of the right type (a hand-edited or older file is
## repaired in place, never thrown away): the wallet a whole number at or above 0, owned and ledger lists.
static func shape(prof: Dictionary) -> Dictionary:
	if not (prof.get(KEY, null) is Dictionary):
		prof[KEY] = defaults()
	var s: Dictionary = prof[KEY]
	var d: Dictionary = defaults()
	for k: String in d.keys():
		if not s.has(k) or typeof(s[k]) != typeof(d[k]):
			if s.has(k) and (d[k] is int) and (s[k] is float):
				s[k] = int(s[k])   # JSON numbers load as floats
			else:
				s[k] = d[k]
	s["wallet"] = maxi(0, int(s["wallet"]))
	s["earned"] = maxi(0, int(s["earned"]))
	s["spent"] = maxi(0, int(s["spent"]))
	return s


static func balance(prof: Dictionary) -> int:
	var s: Variant = prof.get(KEY, null)
	return maxi(0, int((s as Dictionary).get("wallet", 0))) if s is Dictionary else 0


## The store item ids this profile owns (a copy).
static func owned(prof: Dictionary) -> Array:
	var s: Variant = prof.get(KEY, null)
	if not (s is Dictionary) or not ((s as Dictionary).get("owned", null) is Array):
		return []
	return ((s as Dictionary)["owned"] as Array).duplicate()


static func owns(prof: Dictionary, item_id: String) -> bool:
	if item_id == "":
		return false
	var s: Variant = prof.get(KEY, null)
	return s is Dictionary and ((s as Dictionary).get("owned", null) is Array) and ((s as Dictionary)["owned"] as Array).has(item_id)


## Adds Coupons (a match's pay, the one-time gift). `amount` at or below 0 changes nothing. Returns the new balance.
static func credit(prof: Dictionary, amount: int, kind: String, ref: String, now_unix: int, ledger_max: int = LEDGER_MAX_DEFAULT) -> int:
	var s: Dictionary = shape(prof)
	if amount <= 0:
		return int(s["wallet"])
	s["wallet"] = int(s["wallet"]) + amount
	s["earned"] = int(s["earned"]) + amount
	_log(s, kind, ref, amount, now_unix, ledger_max)
	return int(s["wallet"])


## Takes `amount` Coupons for `ref`. All or nothing: with too few in the wallet (or a bad amount) nothing changes and
## it returns false, so the wallet can never go below 0.
static func debit(prof: Dictionary, amount: int, ref: String, now_unix: int, ledger_max: int = LEDGER_MAX_DEFAULT) -> bool:
	var s: Dictionary = shape(prof)
	if amount < 0 or amount > int(s["wallet"]):
		return false
	if amount == 0:
		return true
	s["wallet"] = int(s["wallet"]) - amount
	s["spent"] = int(s["spent"]) + amount
	_log(s, "buy", ref, -amount, now_unix, ledger_max)
	return true


## Marks item ids as owned (each once).
static func own(prof: Dictionary, item_ids: Array) -> void:
	var s: Dictionary = shape(prof)
	for id: Variant in item_ids:
		if str(id) != "" and not (s["owned"] as Array).has(str(id)):
			(s["owned"] as Array).append(str(id))


static func ledger(prof: Dictionary) -> Array:
	var s: Variant = prof.get(KEY, null)
	if not (s is Dictionary) or not ((s as Dictionary).get("ledger", null) is Array):
		return []
	return ((s as Dictionary)["ledger"] as Array).duplicate(true)


static func _log(s: Dictionary, kind: String, ref: String, delta: int, now_unix: int, ledger_max: int) -> void:
	var l: Array = s["ledger"]
	l.append({"t": now_unix, "kind": kind, "ref": ref, "delta": delta, "balance": int(s["wallet"])})
	while l.size() > maxi(1, ledger_max):
		l.pop_front()


# ================================================================== earning (store.json "earn")

## What one finished, tracked match pays (pure): {rounds, challenges, daily, total, capped}. `round_reached` is the
## round the match ended on (the rounds survived are one fewer); `first_today` adds the first-match-of-the-day bonus.
## T-403: `round_from` is the round the match's count started on: 1 from the start, a campaign map's resumed round
## otherwise (that round was paid by the map before it), so the rounds paid are round_reached - round_from.
static func match_award(cfg: Dictionary, round_reached: int, challenges_done: int, first_today: bool, round_from: int = 1) -> Dictionary:
	var survived: int = maxi(0, round_reached - maxi(1, round_from))
	var rounds: int = survived * maxi(0, int(cfg.get("per_round_survived", 0)))
	var chal: int = maxi(0, challenges_done) * maxi(0, int(cfg.get("per_challenge", 0)))
	var daily: int = maxi(0, int(cfg.get("first_match_of_day", 0))) if first_today else 0
	var raw: int = rounds + chal + daily
	var cap: int = int(cfg.get("match_cap", 0))
	var total: int = mini(raw, cap) if cap > 0 else raw
	return {"survived": survived, "rounds": rounds, "challenges": chal, "daily": daily, "total": total, "capped": total < raw}


## Pays a finished match into the wallet (the earn hook, ProfileSave.finish_match). `day` is "YYYY-MM-DD" (local).
## Returns match_award's dictionary plus "balance".
## T-403: the day's bonus goes only to a LATER day than the last one that had it (ISO dates sort as strings, so
## moving the clock back and forth cannot pay it twice), and only to a match that earned something from rounds or
## challenges (a match quit on round 1 neither pays the bonus nor uses it up).
static func pay_match(prof: Dictionary, cfg: Dictionary, round_reached: int, challenges_done: int, day: String, now_unix: int, ledger_max: int = LEDGER_MAX_DEFAULT, round_from: int = 1) -> Dictionary:
	var s: Dictionary = shape(prof)
	var earned: Dictionary = match_award(cfg, round_reached, challenges_done, false, round_from)
	var first: bool = day != "" and day > str(s["last_earn_day"]) and int(earned["rounds"]) + int(earned["challenges"]) > 0
	var a: Dictionary = match_award(cfg, round_reached, challenges_done, first, round_from) if first else earned
	if first:
		s["last_earn_day"] = day
	a["balance"] = credit(prof, int(a["total"]), "earn", "match", now_unix, ledger_max)
	return a


# ================================================================== the one-time gift (store.json "grant")

## What a profile of this rank and Prestige gets, once (pure): 0 for a profile with fewer than min_matches matches.
static func grant_amount(cfg: Dictionary, rank: int, prestige: int, matches: int) -> int:
	if matches < int(cfg.get("min_matches", 1)):
		return 0
	var n: int = maxi(0, rank - 1) * maxi(0, int(cfg.get("per_rank", 0))) + maxi(0, prestige) * maxi(0, int(cfg.get("per_prestige", 0)))
	var cap: int = int(cfg.get("cap", 0))
	return mini(n, cap) if cap > 0 else n


## Gives the gift if this profile has not had it worked out yet; returns what was given (0 the second time, always).
static func grant_once(prof: Dictionary, cfg: Dictionary, rank: int, prestige: int, now_unix: int, ledger_max: int = LEDGER_MAX_DEFAULT) -> int:
	var s: Dictionary = shape(prof)
	if bool(s["grant_done"]):
		return 0
	s["grant_done"] = true
	var stats: Variant = prof.get("stats", {})
	var matches: int = int((stats as Dictionary).get("matches", 0)) if stats is Dictionary else 0
	var n: int = grant_amount(cfg, rank, prestige, matches)
	credit(prof, n, "grant", "rank %d, prestige %d" % [rank, prestige], now_unix, ledger_max)
	return n
