extends GutTest
## The church walk and the mine are different passages. Both use the same
## stable WallBuy paths the host resolves for an interaction.

const MAP := &"map00_crossroads"
const STOCK := {
	"WallBuy_Lamplighter": ["lamplighter", 700],
	"WallBuy_NorthRun": ["sten", 900],
	"WallBuy_Bellwether": ["bellwether", 1800],
	"WallBuy_WellDrift": ["fg42", 1500],
	"WallBuy_RailGallery": ["bren", 1800],
}


func _build() -> Node3D:
	var root := Node3D.new()
	add_child_autofree(root)
	WallBuy.spawn_all(root, MAP)
	return root


func test_each_tunnel_board_has_one_stable_path_and_mounted_art() -> void:
	var host := _build()
	var joiner := _build()
	var rows: Dictionary = GLData.table("weapons")["weapons"]
	for key: String in STOCK:
		var node_path := NodePath("WallBuys/" + key)
		var wb := host.get_node(node_path) as WallBuy
		var copy := joiner.get_node(node_path) as WallBuy
		var id: String = STOCK[key][0]
		assert_eq(wb.weapon_id, StringName(id))
		assert_eq(copy.weapon_id, wb.weapon_id)
		assert_eq(copy.global_transform, wb.global_transform)
		assert_eq(wb.price(), int(STOCK[key][1]))
		assert_eq(wb.price(), int(rows[id]["wall_price"]))
		assert_ne(MachineLore.plate(MAP, "chalk." + id), "")
		assert_not_null(wb.get_node_or_null("MountedGun"))
		assert_not_null(WeaponBar.icon(wb.weapon_id))
		var approach := wb.position - wb.basis.z
		# Points on the open side of the wall, on the right level.
		if wb.position.y > -3.0:
			assert_between(approach.x, 21.4, 22.0, key + " faces into the church passage")
		elif wb.position.y > -12.0:
			var axis := 18.0 if wb.position.z < 0.0 else 10.0
			assert_almost_eq(absf(wb.position.x - axis), 2.72, 0.01, key + " sits 4 cm off the wall")
			assert_almost_eq(absf(approach.x - axis), 1.72, 0.01, key + " faces the four-metre lane")
		else:
			assert_lt(approach.z, 21.0, "below the Rail Gallery pipe tray")


func test_shop_exclusives_restock_and_replicate_before_and_after_crucible() -> void:
	var saved := GameState.player_ids.duplicate()
	GameState.player_ids = [1]
	PerkManager.reset_match()
	Economy.reset(GameState.player_ids)
	var root := _build()
	var p := Player.new()
	p.player_id = 1
	add_child_autofree(p)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	p.is_local = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var copy: WeaponHolder = autofree(WeaponHolder.new())
	Economy.grant_raw(1, 10000)
	for key: String in ["WallBuy_Lamplighter", "WallBuy_Bellwether"]:
		var wb := root.get_node("WallBuys/" + key) as WallBuy
		var id := wb.weapon_id
		assert_true(NetMatch.INV_OPS.has("give_weapon"))
		assert_true(NetMatch.INV_OPS.has("refill_weapon"))
		assert_true(AudioDirector.has_sound("fire_" + str(id)))
		var before := Economy.get_scrip(1)
		wb.interact(p)
		assert_eq(before - Economy.get_scrip(1), wb.price())
		var w := p.weapons.find_weapon_base(id)
		assert_not_null(w)
		if w == null:
			continue
		w.reserve -= 5
		var refill := wb.ammo_price(p)
		assert_eq(refill, roundi(wb.price() * 0.5))
		assert_true(wb.can_interact(p))
		wb.interact(p)
		assert_eq(before - Economy.get_scrip(1), wb.price() + refill)
		assert_true(w.is_full())
		copy.apply_net(p.weapons.to_net())
		assert_not_null(copy.find_weapon_base(id))
		var upgraded := WeaponInstance.create(w.upgrade_id())
		p.weapons.slots[p.weapons.slots.find(w)] = upgraded
		copy.apply_net(p.weapons.to_net())
		assert_true(copy.find_weapon_base(id).upgraded)
		assert_eq(wb.ammo_price(p), int(GLData.table("economy")["wallbuy_upgraded_ammo"]))
	GameState.player_ids = saved
	PerkManager.reset_match()
	Economy.reset(saved)
