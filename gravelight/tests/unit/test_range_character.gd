extends GutTest

var _saved: Dictionary
var _player: Player


func before_each() -> void:
	_saved = {}
	for key in ["map_id", "phase", "character_id", "characters", "range_ability", "range_damage",
			"_range_original", "_range_roster_entry"]:
		_saved[key] = GameState.get(key)
	GameState.map_id = &"test_range"
	GameState.phase = GameState.Phase.PLAYING
	GameState.character_id = &"dutch"
	GameState.characters = {1: &"dutch", 2: &"wren"}
	GameState.range_ability = &"dutch"
	GameState._range_original = &""
	GameState._range_roster_entry = &""
	_player = autofree(Player.new())
	_player.weapons = autofree(WeaponHolder.new())
	_player.weapons.player = _player


func after_each() -> void:
	for key in _saved:
		GameState.set(key, _saved[key])


func test_survivor_and_ability_are_independent() -> void:
	assert_true(GameState.range_set_character(_player, &"peg"))
	assert_eq(_player.character_id, &"peg")
	assert_eq(GameState.character_of(1), &"peg")
	assert_eq(GameState.character_of(2), &"wren")
	assert_true(GameState.has_trait(&"dutch"))
	assert_false(GameState.has_trait(&"peg"))
	for id: StringName in GameState.range_characters():
		assert_true(GameState.range_set_ability(_player, id))
		assert_true(GameState.has_trait(id))
		assert_true(GameState.player_has_trait(1, id))
		assert_eq(_player.character_id, &"peg")
	assert_true(GameState.range_set_ability(_player, &"none"))
	for id: StringName in GameState.range_characters():
		assert_false(GameState.player_has_trait(1, id))


func test_peg_changes_real_grenade_capacity_and_clamps_on_removal() -> void:
	var w := _player.weapons
	var capacity := w.grenade_max()
	w.grenades = capacity
	assert_true(GameState.range_set_ability(_player, &"peg"))
	assert_eq(w.grenade_max(), capacity + 1)
	assert_eq(w.grenades, capacity + 1)
	assert_true(GameState.range_set_ability(_player, &"wren"))
	assert_eq(w.grenade_max(), capacity)
	assert_eq(w.grenades, capacity)


func test_range_exit_restores_survivor_and_damage() -> void:
	GameState.range_damage = 5.0
	assert_true(GameState.range_set_character(_player, &"wren"))
	assert_true(GameState.range_set_character(_player, &"peg"))
	GameState.range_end()
	assert_eq(GameState.character_id, &"dutch")
	assert_eq(GameState.character_of(1), &"dutch")
	assert_eq(GameState.range_damage, 1.0)
	assert_eq(GameState.range_ability, &"none")


func test_invalid_target_and_other_maps_rejected() -> void:
	assert_false(GameState.range_set_character(_player, &"unknown"))
	assert_false(GameState.range_set_ability(_player, &"unknown"))
	_player.is_local = false
	assert_false(GameState.range_set_character(_player, &"peg"))
	_player.is_local = true
	GameState.map_id = &"map00_crossroads"
	assert_false(GameState.range_set_character(_player, &"peg"))
	assert_false(GameState.range_set_ability(_player, &"peg"))
	assert_eq(GameState.character_id, &"dutch")
	assert_eq(GameState.range_ability, &"dutch")
