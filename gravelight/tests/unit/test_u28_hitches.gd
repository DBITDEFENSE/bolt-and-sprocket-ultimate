extends GutTest
## T-385 (UPDATE 28 item 1, "hold 60 FPS and above, always"): the one-off hitches hitch_probe found, and the tools.
## The squad feed's player cards: PlayerCard read cards.json from disk on every call (1.6 ms for a card already
## made, on every feed line) and composed a survivor's card in the frame of their first line (15 to 27 ms); cards.json
## is read once now and every survivor's card is made at map load. The GPU bench never opens a window unasked.

const PROBE: String = "res://gravelight/tools_src/hitch_probe.gd"
const BENCH: String = "res://tools/gpu_bench.sh"
const HitchProbe: GDScript = preload("res://gravelight/tools_src/hitch_probe.gd")

var _ids: Array = []
var _bots: Array = []
var _chars: Dictionary = {}


func before_each() -> void:
	_ids = GameState.player_ids.duplicate()
	_bots = GameState.bot_ids.duplicate()
	_chars = GameState.characters.duplicate()
	HitchWarm.on = true


func after_each() -> void:
	GameState.player_ids = _ids
	GameState.bot_ids = _bots
	GameState.characters = _chars
	HitchWarm.on = true
	PlayerCard.clear_cache()


func test_cards_json_is_read_once() -> void:
	PlayerCard.clear_cache()
	var a: Dictionary = PlayerCard.data()
	assert_false(a.is_empty(), "cards.json read")
	assert_same(PlayerCard.data(), a, "the second ask is the same dictionary, not a new read and parse")
	assert_true(a.has("layout"), "the layout block is there")
	PlayerCard.clear_cache()
	assert_not_same(PlayerCard.data(), a, "clear_cache() reads it again")


func test_the_before_side_reads_it_every_time() -> void:
	HitchWarm.on = false   # hitch_probe --ab=t385_off: the old behaviour, for the before / after from one build
	var a: Dictionary = PlayerCard.data()
	assert_not_same(PlayerCard.data(), a, "switched off, every call reads the file (as before T-385)")


func test_a_made_card_costs_a_lookup_only() -> void:
	PlayerCard.clear_cache()
	var id: Dictionary = PlayerIdentity.bot_identity(2, "peg")
	var t0: Texture2D = PlayerCard.texture_at(id, "Peg", PlayerCard.Size.SMALL, 0.0)
	var n: int = PlayerCard.composed
	var us0: int = Time.get_ticks_usec()
	for i: int in 20:
		assert_same(PlayerCard.texture_at(id, "Peg", PlayerCard.Size.SMALL, 0.0), t0)
	var each_ms: float = (Time.get_ticks_usec() - us0) / 20000.0
	assert_eq(PlayerCard.composed, n, "no composition for a card already made")
	assert_lt(each_ms, 1.0, "a lookup is well under a millisecond (it was 1.6 ms: cards.json read and parsed each time)")


func test_every_survivor_with_a_card_has_it_made_at_load() -> void:
	PlayerCard.clear_cache()
	GameState.player_ids = [1, 2, 3]
	GameState.bot_ids = [2, 3]
	GameState.characters = {1: &"dutch", 2: &"peg", 3: &"deacon"}
	assert_eq(HitchWarm.warm_cards(), 3, "the local player and both bots")
	var n: int = PlayerCard.composed
	for pid: int in [1, 2, 3]:
		PlayerCard.for_pid(pid, PlayerCard.Size.SMALL, 0.0)   # what SquadFeed.add asks for
	assert_eq(PlayerCard.composed, n, "the feed's first line about anyone composes nothing")


func test_switched_off_the_warm_up_does_nothing() -> void:
	HitchWarm.on = false
	HitchWarm.run(null)
	assert_eq(HitchWarm.last_stats, {}, "no warm-up on the before side")
	HitchWarm.on = true
	GameState.player_ids = [1]
	GameState.bot_ids = []
	HitchWarm.run(null)
	assert_eq(int(HitchWarm.last_stats.get("cards", -1)), 1)


func test_the_probe_never_writes_the_owners_save() -> void:
	var src: String = FileAccess.get_file_as_string(PROBE)
	var ready_at: int = src.find("func _ready() -> void:")
	var body: String = src.substr(ready_at, 400)
	assert_gt(ready_at, 0)
	assert_string_contains(body, "ProfileSave.path = \"user://_qa_hitch_probe_profile.json\"")
	assert_string_contains(body, "ProfileSave.profile = ProfileSave.new_profile()")
	assert_string_contains(body, "GLSettings.path = \"user://_qa_")


func test_the_bench_opens_no_window_unasked() -> void:
	var sh: String = FileAccess.get_file_as_string(BENCH)
	assert_false(sh.is_empty())
	assert_string_contains(sh, "GPU_BENCH_OK", "a rendered run needs the owner's leave")
	assert_string_contains(sh, "--position -4000,-4000", "off-screen")
	assert_string_contains(sh, "--audio-driver Dummy", "silent")
	assert_string_contains(sh, "wsl_render.lock", "the WSL check takes the render lock")
	assert_string_contains(sh, "--render", "the probe in its rendered form")


func test_percentiles() -> void:
	var a: Array = [1000, 2000, 3000, 4000, 20000]
	assert_almost_eq(HitchProbe._pct(a, 0.5), 3.0, 0.001)
	assert_almost_eq(HitchProbe._pct(a, 1.0), 20.0, 0.001)
	assert_almost_eq(HitchProbe._pct([], 0.5), 0.0, 0.001)


func test_the_far_country_long_jobs_are_made_at_load() -> void:
	var maps: Array = GLData.table("jet").get("maps", [])
	assert_false(maps.is_empty(), "a map the jet flies over")
	var was: StringName = GameState.map_id
	GameState.map_id = StringName(str(maps[0]))
	FarCountry._early.clear()
	GameState.player_ids = []
	HitchWarm.run(null)
	GameState.map_id = was
	assert_true(HitchWarm.last_stats.has("far_ms"), "the warm-up made them on a jet map")
	assert_true(FarCountry._early.has("skirts") and FarCountry._early.has("cloud_images"))
	var b: FarCountry.Builder = FarCountry.Builder.new({})
	b.step(1 << 62)
	assert_true(b.done())
	assert_eq(FarCountry._early, {}, "the Builder took them (nothing kept twice)")
	assert_eq((b.data.get("cloud_images", []) as Array).size(), 2)
	assert_false((b.data.get("skirts", []) as Array).is_empty())


func test_the_first_shot_visuals_are_drawn_at_load() -> void:
	var w: RenderWarm = RenderWarm.new()
	add_child_autofree(w)
	var before: int = w.get_child_count()
	var n: int = HitchWarm.warm_draws(w)
	assert_eq(n, 1 + 2 * (Effects.get("_tracer_mats") as Dictionary).size(), "the flash and each tracer look (core and glow)")
	assert_eq(w.get_child_count(), before + n, "drawn as RenderWarm's sub-pixel meshes, freed with it")
