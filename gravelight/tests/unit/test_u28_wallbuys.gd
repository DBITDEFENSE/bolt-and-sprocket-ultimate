extends GutTest
## UPDATE 28 (T-384, the owner's list item 7): four crate guns on one wall each. The FG 42 on Werk Thalbach (Map 4a),
## the Mosin-Nagant on Kaltenbrunn (Map 1), the Bren on Totenhafen (Map 2), the Sten in the Crossroads Inn's Old Cellar
## (Map 0). Each: the WallBuy node in the scene (its chalk outline is built from it), a wall price on the bot tier curve,
## ammo at half by the existing rule, a chalk line, the map's json list where it has one, and a minimap POI with the price.
## Bots buy them through the map's own wall-buys (BotEconomy reads WallBuy.price()), so there is no bot table to change.

const NEW: Dictionary = {
	"sten": {"map": "map00_crossroads", "scene": "res://gravelight/maps/map00_crossroads/map00.tscn", "price": 900, "json": ""},
	"mosin_nagant": {"map": "map01_kaltenbrunn", "scene": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn", "price": 300, "json": ""},
	"bren": {"map": "map02_totenhafen", "scene": "res://gravelight/maps/map02_totenhafen/map02.tscn", "price": 1800, "json": "res://data/gravelight/map02.json"},
	"fg42": {"map": "map04a_thalbach", "scene": "res://gravelight/maps/map04_fernflug/map04a.tscn", "price": 1500, "json": "res://data/gravelight/map04a.json"},
}
## Their neighbours on the tier curve (economy.json weapon_tiers): a new gun's price sits between the wall prices of the
## guns just below and just above it.
const CURVE: Dictionary = {
	"mosin_nagant": ["kar98k", "m1_garand"],
	"sten": ["gewehr43", "mp40"],
	"fg42": ["stg44", "bar"],
	"bren": ["bar", "bar"],
}
const FORBIDDEN: Array[String] = ["enfield", "bsa", "rheinmetall", "krieghoff", "izhevsk", "tula", "lithgow", "inglis", "zb ", "brno"]


func _w() -> Dictionary:
	return GLData.table("weapons")["weapons"]


func test_prices_and_ammo_by_the_rule() -> void:
	var frac: float = float(GLData.table("economy")["wallbuy_ammo_fraction"])
	assert_almost_eq(frac, 0.5, 0.0001, "ammo is half the wall price")
	for id: String in NEW.keys():
		var wb: WallBuy = autofree(WallBuy.new())
		wb.weapon_id = StringName(id)
		assert_eq(wb.price(), int(NEW[id]["price"]), id + " wall price")
		var p: Player = autofree(Player.new())
		p.player_id = 1
		p.weapons = autofree(WeaponHolder.new())   # empty hands: the gun is bought, not owned upgraded
		assert_eq(wb.ammo_price(p), int(round(int(NEW[id]["price"]) * 0.5)), id + " ammo at half")


func test_prices_sit_on_the_tier_curve() -> void:
	var tiers: Dictionary = BotAIData.table("economy").get("weapon_tiers", {})
	for id: String in CURVE.keys():
		var lo: String = CURVE[id][0]
		var hi: String = CURVE[id][1]
		assert_true(float(tiers[id]) >= float(tiers[lo]) and float(tiers[id]) <= float(tiers[hi]), "%s's tier between %s and %s" % [id, lo, hi])
		var price: int = int(_w()[id]["wall_price"])
		assert_true(price >= int(_w()[lo]["wall_price"]) and price <= int(_w()[hi]["wall_price"]), "%s's price between %s and %s" % [id, lo, hi])


## Bots buy them: BotEconomy.gun_wanted, fed the wall price exactly as the squad reads it off the WallBuy node, picks
## each new gun over the start pistol (round 4, 5000 Scrip, the usual 750 reserve).
func test_bots_want_them() -> void:
	var eco: Dictionary = BotAIData.table("economy")
	var pistol_only: Array = [{"id": "m1911", "tier": 0.5, "q": 0}]
	for id: String in NEW.keys():
		var wb: WallBuy = autofree(WallBuy.new())
		wb.weapon_id = StringName(id)
		var walls: Dictionary = {id: wb.price()}
		var classes: Dictionary = {id: str(_w()[id]["class"])}
		assert_eq(BotEconomy.gun_wanted(eco, pistol_only, walls, classes, {}, 4, 5000, 750, true), StringName(id), id + " is bought by a bot")
		assert_eq(BotEconomy.gun_wanted(eco, pistol_only, walls, classes, {}, 4, wb.price() + 100, 750, true), &"", id + " not below the reserve")


func test_each_hangs_on_its_map_only() -> void:
	for id: String in NEW.keys():
		for other: String in NEW.keys():
			var text: String = FileAccess.get_file_as_string(str(NEW[other]["scene"]))
			var has: bool = text.contains("[node name=\"WallBuy_%s\" type=\"Node3D\" parent=\"Gameplay\"" % id)
			assert_eq(has, other == id, "%s on %s: %s" % [id, NEW[other]["map"], "yes" if other == id else "no"])
		var scene: String = FileAccess.get_file_as_string(str(NEW[id]["scene"]))
		assert_true(scene.contains("weapon_id = &\"%s\"" % id), id + " node carries its weapon id")


func test_chalk_lines_json_and_minimap() -> void:
	for id: String in NEW.keys():
		var mid: StringName = StringName(NEW[id]["map"])
		assert_ne(MachineLore.plate(mid, "chalk." + id), "", id + " has a chalk line")
		var jp: String = str(NEW[id]["json"])
		if jp != "":
			var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(jp))
			assert_true((cfg["wall_buys"] as Array).has(id), id + " in the map's wall_buys list")
		MapData.clear_cache()
		var md: MapData = MapData.for_map(mid)
		var found: Dictionary = {}
		for poi: Dictionary in md.pois:
			if str(poi.get("type", "")) == "wall_buy" and str((poi.get("data", {}) as Dictionary).get("weapon_id", "")) == id:
				found = poi
		assert_false(found.is_empty(), id + " is on the minimap")
		assert_eq(int(found.get("price", 0)), int(NEW[id]["price"]), id + "'s minimap price")
		assert_eq(str(found.get("label", "")), str(_w()[id]["name"]), id + " keeps the game's name")


## The chalk outline and the mounted gun of each new board (the owner's "wall guns all fucked up" rule, T-247):
## both built from the gun's model, kept on the board and centred.
func test_chalk_outline_and_gun_sit_on_the_board() -> void:
	var board: Mesh = WorldArt.part_mesh("wall_mount", "Board")
	if board == null:
		pending("the painted board is not built in this checkout")
		return
	var half: float = board.get_aabb().size.x * 0.5
	for id: String in NEW.keys():
		var wb: WallBuy = WallBuy.new()
		wb.weapon_id = StringName(id)
		add_child_autofree(wb)
		var gun: Node3D = wb.get_node_or_null("MountedGun") as Node3D
		assert_not_null(gun, "%s has its gun mounted" % id)
		if gun == null:
			continue
		var ga: AABB = gun.transform * WorldArt.local_aabb(gun)
		assert_true(ga.position.x >= -half and ga.end.x <= half, "%s: the gun (%.2f..%.2f) stays on the board" % [id, ga.position.x, ga.end.x])
		assert_almost_eq(ga.get_center().x, 0.0, 0.05, "%s is centred on the board" % id)
		assert_gt(ga.size.x, 0.5, "%s reads as a long gun, not a speck" % id)


func test_no_maker_names_in_the_new_text() -> void:
	for id: String in NEW.keys():
		var t: String = (str(_w()[id]["name"]) + " " + MachineLore.plate(StringName(NEW[id]["map"]), "chalk." + id)).to_lower()
		for f: String in FORBIDDEN:
			assert_false(t.contains(f), "%s's text has no maker's name (%s)" % [id, f.strip_edges()])
