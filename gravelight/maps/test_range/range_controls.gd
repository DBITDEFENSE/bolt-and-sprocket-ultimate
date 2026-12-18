extends RefCounted
## Local shooting range commands. Resolve the real scene again on every
## action, so an open or retained menu cannot affect a subsequent match.
const SCENE := "res://gravelight/maps/test_range/test_range.tscn"
const UNAVAILABLE := "Only available in the offline shooting range."
var _cfg := GLData.load_json("res://data/gravelight/range_sandbox.json")


func _map() -> MapRoot:
	if GameState.phase != GameState.Phase.PLAYING or GameState.map_id != &"test_range" or Net.is_online() or not Net.is_authority():
		return null
	var tree := Engine.get_main_loop() as SceneTree
	var dir := tree.get_first_node_in_group(&"director") as ZombieDirector
	if dir == null or dir.puppet_mode:
		return null
	var map := dir.get_parent() as MapRoot
	if map == null or map.is_queued_for_deletion() or map.map_id != &"test_range" or map.scene_file_path != SCENE:
		return null
	if not is_instance_valid(map.player) or not map.player.is_local or map.player.is_bot or map.player.weapons == null:
		return null
	return map


func available() -> bool:
	return _map() != null


func options() -> Dictionary:
	var map := _map()
	if map == null:
		return {}
	var p := map.player
	var gun := p.weapons.current()
	var guns := {}
	var weapons: Dictionary = GLData.table("weapons").weapons
	for key: String in weapons:
		guns[StringName(key)] = str(weapons[key].name)
	var enemies := {}
	for key: String in _cfg.enemies:
		enemies[StringName(key)] = str(_cfg.enemies[key].label)
	return {
		"characters": GameState.range_characters(), "abilities": GameState.range_abilities(),
		"enemies": enemies, "guns": guns,
		"damage": GameState.range_damage, "money": Economy.get_scrip(p.player_id),
		"character": GameState.character_id, "ability": GameState.range_ability,
		"gun": gun.base_id() if gun != null else &"", "tier": gun.tier if gun != null else 0,
		"max_count": int(_cfg.max_count), "max_money": int(_cfg.max_money),
		"min_damage": float(_cfg.min_damage), "max_damage": float(_cfg.max_damage)
	}


func set_damage(value: float) -> String:
	if not available():
		return UNAVAILABLE
	if not is_finite(value):
		return "Choose a finite damage multiplier."
	GameState.range_damage = clampf(snappedf(value, 0.1), _cfg.min_damage, _cfg.max_damage)
	return "Damage  %.1f×" % GameState.range_damage


func set_money(value: int) -> String:
	var map := _map()
	if map == null:
		return UNAVAILABLE
	var pid := map.player.player_id
	# Moving Scrip without a purchase, reward bonus or earnings event.
	Economy.bank_move(pid, clampi(value, 0, int(_cfg.max_money)) - Economy.get_scrip(pid))
	return "%d Scrip" % Economy.get_scrip(pid)


func set_character(id: StringName) -> String:
	var map := _map()
	if map == null:
		return UNAVAILABLE
	if not GameState.range_set_character(map.player, id):
		return "Unable to switch survivor."
	return "Playing as %s" % GameState.range_characters()[id]


func set_ability(id: StringName) -> String:
	var map := _map()
	if map == null:
		return UNAVAILABLE
	if not GameState.range_set_ability(map.player, id):
		return "Unable to switch ability."
	return "Ability  %s" % GameState.range_abilities()[id]


func equip(id: StringName, tier: int) -> String:
	var map := _map()
	if map == null:
		return UNAVAILABLE
	if not GLData.table("weapons").weapons.has(id) or tier < 0 or tier > WeaponInstance.max_tier():
		return "Choose a valid weapon and tier."
	var holder := map.player.weapons
	var gun := WeaponInstance.create(id)
	if tier > 0:
		var upgrade := gun.upgrade_id()
		if upgrade == &"":
			return "This weapon has no upgraded variant."
		gun = WeaponInstance.create(upgrade)
		gun.tier = tier
		gun.refill()
	# A fresh instance also supports downgrading and swapping to the same
	# gun in a different slot. Keep the player's other weapon intact.
	var existing := holder.find_weapon_base(id)
	if existing != null:
		var slot := holder.slots.find(existing)
		holder.slots[slot] = gun
		holder._select(slot)
	else:
		holder.give_instance(gun)
	if holder.current() != gun:
		return "Weapon unavailable."
	return "Equipped %s  •  Tier %d" % [gun.display_name(), gun.tier]


func spawn(id: StringName, count: int) -> String:
	var map := _map()
	if map == null:
		return UNAVAILABLE
	if not _cfg.enemies.has(id) or count < 1:
		return "Choose a valid enemy and count."
	var made := map.director.spawn_range(id, count, _cfg)
	return "Spawned %d of %d  •  %s" % [made, count, _cfg.enemies[id].label]
