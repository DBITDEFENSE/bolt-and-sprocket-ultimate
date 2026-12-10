class_name StoreBackend
extends RefCounted
## UPDATE 30 (T-399, docs/STORE.md): THE SEAM. Everything the Store screen, the wallet badge and the match setup know
## about the store goes through one StoreBackend: the catalogue, the wallet, what is owned, and purchase().
##
## Today there is exactly one implementation, LocalStoreBackend: the currency is earned by playing and everything
## lives in the player's own profile file. That is honest for an earned currency and NOT acceptable for anything paid
## with real money (the file can be edited, there are no accounts, nothing can be proven or refunded).
##
## >>> A REAL-MONEY STORE PLUGS IN HERE, AND ONLY HERE. <<<
## It would be a second class (say ServerStoreBackend) that extends this one and asks a server that owns the wallet
## and the entitlements; StoreBackend.use(that) switches the whole game over. It needs things this game does not
## have yet: accounts, that server, a payment provider or a platform's store, receipts, refunds, tax, age ratings and
## a privacy policy. docs/STORE.md lists them as steps. Until all of it exists, do not add a way to pay: no payment
## code, no price in a real currency, no "buy Coupons" button, and never a random paid item.
##
## The contract every backend keeps (test_u30_store pins it on the local one):
##   - purchase() is idempotent: buying what you own succeeds, charges nothing and says "already".
##   - a failed purchase takes nothing and grants nothing.
##   - the wallet never goes below 0.
##   - every change to the wallet is written to the ledger.

static var _active: StoreBackend = null


## The backend the game uses (LocalStoreBackend unless use() put another in).
static func current() -> StoreBackend:
	if _active == null:
		_active = LocalStoreBackend.new()
	return _active


## Switches the backend (a server-backed one, or a test double). null = back to the local one.
static func use(b: StoreBackend) -> void:
	_active = b


## True only for a backend that takes real money. The local one never does; the Store screen shows no way to pay
## unless a backend says true here AND supplies the flow itself.
func takes_real_money() -> bool:
	return false


## The item ids on the shelves, in catalogue order.
func catalogue() -> Array:
	return []


## Coupons in hand.
func wallet() -> int:
	return 0


## The store item ids the player owns.
func owned() -> Array:
	return []


func owns(item_id: String) -> bool:
	return StoreCatalog.is_owned(item_id, owned())


## What `item_id` costs this player now (bundle parts already owned and this week's Featured row counted).
func price(item_id: String) -> int:
	return StoreCatalog.price_of(item_id, owned())


## Buys `item_id`. Returns {ok, reason, item, charged, balance, already, granted (item ids), short (Coupons missing),
## price (what it costs now)}.
## reason: "" (bought), "already" (owned: ok, nothing charged), "unknown" (no such item on the shelves),
## "funds" (not enough: `short` says how many more), "price" (T-403: `expected_price` was given and the price is no
## longer that, e.g. the week turned on Monday between the confirm and the click: nothing taken, `price` is the new
## one), "unavailable" (the backend cannot sell now). `expected_price` -1 = buy at whatever it costs now.
func purchase(_item_id: String, _expected_price: int = -1) -> Dictionary:
	return result(false, "unavailable", _item_id)


## UPDATE 32 (T-405): what making a custom calling card ("calling_card") or emblem from a moment costs now.
func custom_price(kind: String) -> int:
	return CustomCards.price(kind)


## UPDATE 32 (T-405): the Your Moments shelf's purchase: the darkroom makes a calling card or an emblem from one of
## the player's own best-moment stills (`request` = CustomCards.request_for(moment, kind, crop)). The same contract
## as purchase(): idempotent (the same moment, kind and crop again: ok, "already", nothing charged, `made` names the
## item it made the first time), all or nothing (no file and no item without the Coupons, no Coupons without both),
## never below 0, one ledger line, and `expected_price` refused with "price" when it moved. Extra reasons: "cap"
## (the profile keeps at most CustomCards.cap() custom items: `cap`), "missing" (the still is gone or unreadable:
## nothing taken), "write" (the picture could not be written: nothing taken). The result also carries `made` (the
## new item's id, "" on failure). The picture never leaves the PC (CustomCards).
func make_custom(_request: Dictionary, _expected_price: int = -1) -> Dictionary:
	var r: Dictionary = result(false, "unavailable", "moment")
	r["made"] = ""
	return r


## The ledger, newest last (a copy).
func ledger() -> Array:
	return []


## A finished, tracked match (the earn hook in ProfileSave.finish_match): pays the wallet and returns
## {survived, rounds, challenges, daily, total, capped, balance}, or {} when this backend pays nothing here (a
## server one would be told the match and pay on its side). T-403: `round_from` is the round the match's count
## started on (1 from the start; a campaign map's resumed round), so the rounds paid are round_reached - round_from.
func pay_match(_round_reached: int, _challenges_done: int, _round_from: int = 1) -> Dictionary:
	return {}


## This week's Featured row (item ids).
func featured() -> Array:
	return []


static func result(ok: bool, reason: String, item_id: String, charged: int = 0, balance: int = 0, granted: Array = [], short: int = 0) -> Dictionary:
	return {"ok": ok, "reason": reason, "item": item_id, "charged": charged, "balance": balance, "already": reason == "already",
		"granted": granted, "short": short}
