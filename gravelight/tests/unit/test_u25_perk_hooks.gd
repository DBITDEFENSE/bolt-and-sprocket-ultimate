extends GutTest
## UPDATE 25 section 7 (T-356): the new perk stat keys, added to perks.json and nothing else changed.
## Readers (dive, shove, shield) are other sections; here the keys resolve through PerkManager.stat per tier.

const PID: int = 1

## The existing effect values of the seven perks section 7 names, tier by tier (base + each tier's own keys as
## they were before T-356). A change to any of them fails here: "Don't change any existing perk effect".
const FROZEN: Dictionary = {
	"marathon_malt": {
		1: {"unlimited_sprint": true, "move_speed_mult": 1.1, "climb_max_h": 3.0},
		2: {"move_speed_mult": 1.13, "sprint_out_mult": 0.35},
		3: {"sprint_dodge_cooldown": 8.0, "sprint_dodge_boost_mult": 1.15, "sprint_dodge_boost_seconds": 1.5},
		4: {"sprint_knockdown_radius": 1.4, "sprint_knockdown_cooldown": 2.0}},
	"blastproof_bock": {
		1: {"self_explosive_immune": true, "fall_damage_immune": true, "slide_shockwave_damage": 450, "slide_shockwave_radius": 3.3},
		2: {"blast_heal": 25, "slide_shockwave_damage": 675},
		3: {"slide_shockwave_round_mult": 0.6, "slide_shockwave_stagger": true, "slide_shockwave_radius": 3.8},
		4: {"slide_shockwave_mult": 2.0, "slide_shockwave_radius": 5.0, "slide_kills_crawlers": true}},
	"ironhide_stout": {
		1: {"max_health": 275},
		2: {"max_health": 330, "regen_delay_mult": 0.6},
		3: {"iron_skin_threshold": 0.3, "iron_skin_seconds": 2.0, "iron_skin_cooldown": 40.0},
		4: {"last_stand_invuln_seconds": 3.0}},
	"trigger_tonic": {
		1: {"reload_time_mult": 0.45},
		2: {"reload_time_mult": 0.4, "swap_time_mult": 0.6},
		3: {"fresh_clip_seconds": 2.0, "fresh_clip_damage_mult": 1.3},
		4: {"shock_reload_frac": 0.34, "shock_rounds": 6, "shock_damage_mult": 1.6, "shock_stagger": true}},
	"twin_barrel": {
		1: {"fire_rate_mult": 1.5},
		2: {"fire_rate_mult": 1.6, "recoil_mult": 0.7},
		3: {"ammo_save_chance": 0.25},
		4: {"double_hit_every": 10}},
	"hawkeye_brandy": {
		1: {"sway_mult": 0.45, "ads_time_mult": 0.7, "head_damage_mult": 1.4},
		2: {"headshot_kill_refund": 1},
		3: {"patience_seconds": 1.2, "patience_damage_mult": 1.75},
		4: {"headshot_chain_mult": 0.5, "headshot_chain_range": 15.0}},
	"packmule_porter": {
		1: {"weapon_slots": 3, "grenade_bonus": 1},
		2: {"ammo_price_mult": 0.5, "grenade_bonus": 2},
		3: {"round_resupply_frac": 0.2, "round_resupply_grenades": 1},
		4: {"round_resupply_frac": 0.3, "round_resupply_mags": true}},
}

## key -> perk -> value per tier I..IV (the contract's table).
const NEW_KEYS: Dictionary = {
	"shove_stamina_mult": {"perk": "marathon_malt", "default": 1.0, "tiers": [0.0, 0.0, 0.0, 0.0]},
	"dive_getup_mult": {"perk": "marathon_malt", "default": 1.0, "tiers": [0.7, 0.6, 0.5, 0.4]},
	"dive_shockwave_damage": {"perk": "blastproof_bock", "default": 0, "tiers": [450, 450, 450, 450]},
	"dive_shockwave_radius": {"perk": "blastproof_bock", "default": 0.0, "tiers": [3.3, 3.3, 3.3, 3.3]},
	"dive_shockwave_min_fall_m": {"perk": "blastproof_bock", "default": 0.0, "tiers": [2.0, 2.0, 2.0, 2.0]},
	"shield_health_mult": {"perk": "ironhide_stout", "default": 1.0, "tiers": [1.5, 1.75, 2.0, 2.5]},
}


func before_each() -> void:
	GameState.player_ids = [PID]
	GameState.power_on = true
	RoundManager.current_round = 20
	PerkManager.reset_match()
	PerkManager.meta_gate_override = 0
	GLSettings.values["classic_rules"] = false
	Economy.reset([PID])
	Economy.grant(PID, 200000)


func after_each() -> void:
	PerkManager.meta_gate_override = -1
	PerkManager.reset_match()


func after_all() -> void:
	GameState.power_on = false
	RoundManager.current_round = 0


func _own(perk: StringName, tier: int) -> void:
	PerkManager.reset_match()
	PerkManager.grant(PID, perk)
	if tier > 1:
		PerkManager.set_tier(PID, perk, tier)


func test_each_new_key_resolves_per_tier() -> void:
	for key: String in NEW_KEYS.keys():
		var row: Dictionary = NEW_KEYS[key]
		for t: int in range(1, 5):
			_own(StringName(row["perk"]), t)
			var got: Variant = PerkManager.stat(PID, key, row["default"])
			assert_almost_eq(float(got), float((row["tiers"] as Array)[t - 1]), 0.0001, "%s tier %d" % [key, t])


func test_without_the_perk_the_default_comes_back() -> void:
	PerkManager.reset_match()
	for key: String in NEW_KEYS.keys():
		var row: Dictionary = NEW_KEYS[key]
		assert_eq(PerkManager.stat(PID, key, row["default"]), row["default"], key + " default")
	# another perk does not leak the key either
	_own(&"trigger_tonic", 1)
	for key2: String in NEW_KEYS.keys():
		assert_eq(PerkManager.stat(PID, key2, -1), -1, key2 + " absent on Trigger Tonic")


func test_one_perk_per_new_key() -> void:
	var perks: Dictionary = GLData.table("perks")["perks"]
	for key: String in NEW_KEYS.keys():
		var holders: Array = []
		for pk: Variant in perks.keys():
			var pd: Dictionary = perks[pk]
			var has: bool = (pd.get("effects", {}) as Dictionary).has(key)
			for t: Variant in (pd.get("tiers", {}) as Dictionary).keys():
				if (((pd["tiers"] as Dictionary)[t] as Dictionary).get("effects", {}) as Dictionary).has(key):
					has = true
			if has:
				holders.append(String(pk))
		assert_eq(holders, [NEW_KEYS[key]["perk"]], "%s lives on one perk only" % key)


func test_existing_effects_unchanged() -> void:
	for pk: String in FROZEN.keys():
		for t: int in range(1, 5):
			var want: Dictionary = (FROZEN[pk] as Dictionary)[t]
			var now: Dictionary = PerkManager.effects_for(StringName(pk), t)
			for k: String in want.keys():
				# a tier only re-states the keys it changes; the merged view must carry the frozen value
				assert_true(now.has(k), "%s tier %d keeps %s" % [pk, t, k])
				assert_eq(now[k], want[k], "%s tier %d %s unchanged" % [pk, t, k])


func test_untouched_perks_gain_no_new_keys() -> void:
	var perks: Dictionary = GLData.table("perks")["perks"]
	for pk: String in ["trigger_tonic", "twin_barrel", "hawkeye_brandy", "packmule_porter"]:
		for t: int in range(1, 5):
			var now: Dictionary = PerkManager.effects_for(StringName(pk), t)
			var allowed: Dictionary = {}
			for i: int in range(1, t + 1):
				allowed.merge((FROZEN[pk] as Dictionary)[i])
			for k: String in now.keys():
				assert_true(allowed.has(k), "%s tier %d has only its old keys (%s)" % [pk, t, k])
	assert_true(perks.has("ironhide_stout"))


func test_blastproof_keeps_fall_immunity_and_perk_text_keeps_its_markers() -> void:
	assert_true(bool(PerkManager.effects_for(&"blastproof_bock", 1).get("fall_damage_immune", false)))
	assert_true(str(PerkManager.perk_data(&"marathon_malt").get("desc", "")).contains("climb"))
	assert_true(str(PerkManager.tier_data(&"marathon_malt", 4).get("desc", "")).begins_with("Permanent"))
	assert_true(str(PerkManager.tier_data(&"blastproof_bock", 4).get("desc", "")).begins_with("Permanent"))
	assert_true(str(PerkManager.tier_data(&"ironhide_stout", 4).get("desc", "")).begins_with("Permanent"))
