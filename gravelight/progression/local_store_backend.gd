class_name LocalStoreBackend
extends StoreBackend
## UPDATE 30 (T-399, docs/STORE.md): the only StoreBackend there is. The wallet, what is owned and the ledger live in
## the local profile (ProfileSave.profile["store"], profile v6) through StoreWallet; the catalogue is
## data/gravelight/store.json through StoreCatalog. The currency is earned by playing and NEVER bought.
##
## Trust: the profile is a file on the player's own disk and the game believes it, as it does for rank and unlocks.
## Someone who edits it gets cosmetics they did not earn; nobody else is hurt and no match changes. That is the
## whole reason paid goods cannot use this class (docs/STORE.md, "The trust model").

## Tests pin the clock: unix seconds (0 = the system clock) and the local date {year, month, day} ({} = today).
var now_override: int = 0
var date_override: Dictionary = {}
## False in tests that check the profile in memory only.
var save_after: bool = true


func _now() -> int:
	return now_override if now_override > 0 else int(Time.get_unix_time_from_system())


func today() -> Dictionary:
	if not date_override.is_empty():
		return date_override
	if not ProfileSave.clock_override.is_empty():
		return ProfileSave.clock_override
	return Time.get_datetime_dict_from_system()


func day_key() -> String:
	var d: Dictionary = today()
	return "%04d-%02d-%02d" % [int(d.get("year", 1970)), int(d.get("month", 1)), int(d.get("day", 1))]


func week() -> int:
	return StoreCatalog.week_index(today())


func _ledger_max() -> int:
	return int(StoreCatalog.cfg().get("ledger_max", StoreWallet.LEDGER_MAX_DEFAULT))


## The profile's store part, shaped, with the one-time gift by rank worked out the first time anything reads it
## (store.json "grant": a profile that already has matches is not starting from nothing).
func _store() -> Dictionary:
	var prof: Dictionary = ProfileSave.profile
	var s: Dictionary = StoreWallet.shape(prof)
	if not bool(s["grant_done"]):
		StoreWallet.grant_once(prof, StoreCatalog.cfg().get("grant", {}), ProfileSave.rank(), ProfileSave.prestige(), _now(), _ledger_max())
	return s


func catalogue() -> Array:
	return StoreCatalog.ids()


func wallet() -> int:
	return int(_store()["wallet"])


func owned() -> Array:
	return (_store()["owned"] as Array).duplicate()


func ledger() -> Array:
	_store()
	return StoreWallet.ledger(ProfileSave.profile)


func price(item_id: String) -> int:
	return StoreCatalog.price_of(item_id, owned(), week())


func featured() -> Array:
	return StoreCatalog.featured_ids(week())


## Buys with Coupons. Idempotent; all or nothing; the wallet never goes below 0; one ledger line per purchase.
## T-403: with `expected_price` (the price the confirm showed) a different price now is refused ("price").
func purchase(item_id: String, expected_price: int = -1) -> Dictionary:
	var s: Dictionary = _store()
	if not StoreCatalog.ids().has(item_id):
		return StoreBackend.result(false, "unknown", item_id, 0, int(s["wallet"]))
	var have: Array = s["owned"]
	if StoreCatalog.is_owned(item_id, have):
		if not have.has(item_id):
			StoreWallet.own(ProfileSave.profile, [item_id])   # a bundle whose parts were all bought one by one
		return StoreBackend.result(true, "already", item_id, 0, int(s["wallet"]))
	var cost: int = StoreCatalog.price_of(item_id, have, week())
	if expected_price >= 0 and cost != expected_price:
		var changed: Dictionary = StoreBackend.result(false, "price", item_id, 0, int(s["wallet"]))
		changed["price"] = cost
		return changed
	if cost > int(s["wallet"]):
		return StoreBackend.result(false, "funds", item_id, 0, int(s["wallet"]), [], cost - int(s["wallet"]))
	var granted: Array = []
	for p: Variant in StoreCatalog.parts_of(item_id):
		if not have.has(p):
			granted.append(p)
	if not StoreWallet.debit(ProfileSave.profile, cost, item_id, _now(), _ledger_max()):
		return StoreBackend.result(false, "funds", item_id, 0, int(s["wallet"]), [], maxi(0, cost - int(s["wallet"])))
	var take: Array = granted.duplicate()
	if not take.has(item_id):
		take.append(item_id)
	StoreWallet.own(ProfileSave.profile, take)
	if save_after:
		ProfileSave.save_profile()
	return StoreBackend.result(true, "", item_id, cost, int(s["wallet"]), granted)


## UPDATE 32 (T-405): a custom calling card or emblem from one of the player's own moments, for Coupons. Order: the
## checks that take nothing (kind, already made, the cap, the price, the wallet), then the picture is made and written
## (a missing still or a failed write stops here: nothing taken), then the Coupons are taken (failing that, the file
## is deleted again), then the item goes into the profile and the profile is saved.
func make_custom(request: Dictionary, expected_price: int = -1) -> Dictionary:
	var s: Dictionary = _store()
	var prof: Dictionary = ProfileSave.profile
	var kind: String = str(request.get("kind", ""))
	var ref: String = "moment_" + kind
	if not CustomCards.KINDS.has(kind):
		return _made(StoreBackend.result(false, "unknown", ref, 0, int(s["wallet"])), "")
	var key: String = CustomCards.request_key(request)
	var have: String = CustomCards.find_by_source(prof, key)
	if have != "":
		return _made(StoreBackend.result(true, "already", have, 0, int(s["wallet"])), have)
	if CustomCards.count(prof) >= CustomCards.cap():
		var full: Dictionary = _made(StoreBackend.result(false, "cap", ref, 0, int(s["wallet"])), "")
		full["cap"] = CustomCards.cap()
		return full
	var cost: int = custom_price(kind)
	if expected_price >= 0 and cost != expected_price:
		var changed: Dictionary = _made(StoreBackend.result(false, "price", ref, 0, int(s["wallet"])), "")
		changed["price"] = cost
		return changed
	if cost > int(s["wallet"]):
		return _made(StoreBackend.result(false, "funds", ref, 0, int(s["wallet"]), [], cost - int(s["wallet"])), "")
	var made: Dictionary = CustomCards.make(prof, request, day_key())
	if not bool(made.get("ok", false)):
		return _made(StoreBackend.result(false, str(made.get("reason", "missing")), ref, 0, int(s["wallet"])), "")
	var id: String = str(made["id"])
	if not StoreWallet.debit(prof, cost, id, _now(), _ledger_max()):
		CustomCards.discard_file(made["item"])
		return _made(StoreBackend.result(false, "funds", ref, 0, int(s["wallet"]), [], maxi(0, cost - int(s["wallet"]))), "")
	CustomCards.add(prof, made["item"])
	if save_after:
		ProfileSave.save_profile()
	return _made(StoreBackend.result(true, "", id, cost, int(s["wallet"])), id)


func _made(r: Dictionary, id: String) -> Dictionary:
	r["made"] = id
	return r


## The earn hook (ProfileSave.finish_match, beside the XP award): pays a finished, tracked match. Returns
## StoreWallet.pay_match's dictionary; the caller saves the profile.
func pay_match(round_reached: int, challenges_done: int, round_from: int = 1) -> Dictionary:
	_store()
	return StoreWallet.pay_match(ProfileSave.profile, StoreCatalog.cfg().get("earn", {}), round_reached, challenges_done, day_key(), _now(), _ledger_max(), round_from)
