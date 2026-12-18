extends GutTest
## UPDATE 28 (T-384, the owner's list item 10): power lights that stayed lit on a map loaded after one with the power
## on. The cause: GameState outlives a map, and a map's children are ready before its root, so every lever, tonic
## machine, door, jukebox and the Kranich's cabin read the map before's power_on before MapRoot._ready reset it.
## MapRoot now resets the match state in _enter_tree. Here on a small map (a MapRoot whose own _ready is skipped: only
## its _enter_tree and the children's _ready run): one with the power thrown, then a fresh one, every power light read.
## The real maps, the way the game loads them (Kaltenbrunn -> Crossroads -> Totenhafen, Fernflug I -> II):
## smoke_u28_power_carry.

## A map root that does only what happens before its children are ready (the whole match start is not wanted here).
class _BareMap:
	extends MapRoot
	func _ready() -> void:
		pass


const LIGHTS: int = 4


func before_each() -> void:
	GameState.reset_match(&"test", "Test", &"A")


func after_all() -> void:
	GameState.reset_match(&"test", "Test", &"A")


func _map(id: StringName) -> _BareMap:
	var m: _BareMap = _BareMap.new()
	m.map_id = id
	m.start_zone = &"A"
	for i: int in LIGHTS:
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "PowerLight_%d" % i
		l.light_energy = 2.0   # as a hand-placed lamp: lit in the scene until the switch darkens it
		l.set_meta("zone", "A")
		l.add_to_group(&"power_lights", true)
		m.add_child(l)
	var sw: PowerSwitch = PowerSwitch.new()
	sw.name = "PowerSwitch"
	sw.zone_order = PackedStringArray(["A"])
	m.add_child(sw)
	return m


func _lit(m: Node) -> int:
	var n: int = 0
	for l: Node in m.find_children("PowerLight_*", "OmniLight3D", true, false):
		if (l as Light3D).visible and (l as Light3D).light_energy > 0.01:
			n += 1
	return n


func test_a_fresh_map_after_one_with_the_power_on_is_dark() -> void:
	var first: _BareMap = _map(&"first")
	add_child(first)
	assert_eq(_lit(first), 0, "the first map loads dark")
	(first.get_node("PowerSwitch") as PowerSwitch)._thrown = true
	GameState.power_on = true   # what run_sequence sets (its timers and the burst are not wanted here)
	GameState.set_flag(&"power_on", true)
	(first.get_node("PowerSwitch") as PowerSwitch)._light_zone(&"A")
	await wait_seconds(0.6)   # the flicker tween settles on the lamp's energy
	assert_eq(_lit(first), LIGHTS, "its switch lights it")
	first.free()
	assert_true(GameState.power_on, "the power stays on in GameState between maps (the menu, the loading screen)")
	var fresh: _BareMap = _map(&"fresh")
	add_child_autofree(fresh)
	assert_false(GameState.power_on, "the fresh map's nodes see the power off")
	assert_false(GameState.has_flag(&"power_on"))
	assert_eq(GameState.map_id, &"fresh", "and their own map")
	assert_eq(_lit(fresh), 0, "every power light of the fresh map is dark")
	var sw: PowerSwitch = fresh.get_node("PowerSwitch") as PowerSwitch
	assert_true(sw.can_interact(null), "its switch can be thrown")
	var lamps: Array = sw.get("_lamps")
	assert_eq(lamps.size(), 2)
	if lamps.size() == 2:
		assert_eq((lamps[0] as MeshInstance3D).material_override, Mats.get_mat("emergency_red"), "the AUS lamp burns")
		assert_eq((lamps[1] as MeshInstance3D).material_override, Mats.get_mat("lamp_green_off"), "the EIN lamp is out")


func test_the_reset_comes_before_the_children_are_ready() -> void:
	var src: String = FileAccess.get_file_as_string("res://gravelight/maps/map_root.gd")
	var enter: int = src.find("func _enter_tree()")
	var ready: int = src.find("func _ready()")
	assert_gt(enter, -1)
	var body: String = src.substr(enter, ready - enter) if ready > enter else src.substr(enter)
	# Both entries share the reset so world_links and the two district
	# starts are restored together. Assert the call and its actual effect.
	var reset := body.find("\n\t_reset_world()")
	assert_gt(reset, -1, "an unconditional reset runs during tree entry")
	assert_gt(body.find(".mount(self, links)"), reset, "reset before adding the valley's children")
	var helper := src.get_slice("func _reset_world() -> void:", 1).get_slice("\nfunc ", 0)
	assert_true(helper.strip_edges().begins_with("GameState.reset_match("),
		"the common reset clears last match's power before any mode-specific state")
