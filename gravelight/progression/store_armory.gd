class_name StoreArmory
extends RefCounted
## UPDATE 30 (T-399, docs/STORE.md "Weapons"): how a weapon from the Store reaches a match WITHOUT making its buyer
## stronger than the squad. A store weapon is an entitlement: when the HOST of the match owns it (solo: you), the
## weapon joins the Requisition Crate's pool for everyone, at the crate's normal Scrip price, with the stats its
## weapons.json row already has. The pipe: store.json item (kind "weapon") -> the host's profile (store.owned) ->
## the host's match setup (CrateManager.reset_match -> host_rows) -> the crate's pool (CrateManager.pool).
##
## The host check lives here, beside the Loadout's (Muster.sanitize_kits): only the authority's OWN profile is ever
## read. Nothing a client sends (its kits, its identity, a profile that says it owns the item) can add a weapon: the
## crate is rolled on the host from the host's pool, and a client's own pool never gets a store row.
## Classic Rules turn store weapons off with the Loadout: the plain crate.

## The crate rows the store adds for THIS match, on this peer: [] on a client, [] under Classic Rules, else the rows
## of the weapon items the local profile owns that the base pool does not already hold.
static func host_rows(base_pool: Array) -> Array:
	if not Net.is_authority() or Muster.classic_rules():
		return []
	return rows_for(StoreBackend.current().owned(), base_pool)


## Pure: the rows `owned` adds to `base_pool` (a weapon the pool already has is never added twice).
static func rows_for(owned: Array, base_pool: Array) -> Array:
	var have: Dictionary = {}
	for e: Variant in base_pool:
		if e is Dictionary:
			have[str((e as Dictionary).get("id", ""))] = true
	var out: Array = []
	for r: Dictionary in StoreCatalog.crate_rows(owned):
		if not have.has(str(r["id"])):
			have[str(r["id"])] = true
			out.append(r)
	return out


## What a peer may NOT do: a list of store weapon ids that came over the wire is worth nothing. Always [] (the
## function exists so the rule has a name and a test: test_u30_store "a client cannot bring a store weapon").
static func sanitize_client_claim(_claim: Variant) -> Array:
	return []
