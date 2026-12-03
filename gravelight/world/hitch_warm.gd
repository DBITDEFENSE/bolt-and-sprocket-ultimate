class_name HitchWarm
extends RefCounted
## T-385 (UPDATE 28 item 1): the one-off hitches found by gravelight/tools_src/hitch_probe.gd, paid at map load (the
## map's first frame, behind the loading screen's cut, with RenderWarm) instead of in the middle of a fight.
## `on` is the switch for the before / after from one build (hitch_probe --ab=t385_off, or the environment variable
## CZ_T385_OFF=1).
##
## - The squad feed's player cards. The first feed line about a survivor (down, revived, a door they opened) composed
##   that survivor's small Player Card in the frame of the event: 15 to 24 ms each (PlayerCard.compose: the art
##   loaded and scaled, the glyphs copied), once per survivor per match. That was the "survivor getting back up"
##   hitch (the revive's line names the reviver), and the same one on a bot's first down and first door. Now every
##   survivor with a card has it composed at load.
## - The far country's long jobs. On a map the jet flies over, FlightView prepares the far country a few ms a frame
##   from 3 s after load, but two of its jobs are one call each: the ridge skirts (17 ms) and the clouds' noise images
##   (26 ms) were 17 and 29 ms frames ~5 s into Map 0. They are made here (FarCountry.prepare_long_jobs).

## - A squad bot's first shot's visuals. The software-rendered bench (tools/gpu_bench.sh --wsl) counted pipelines
##   compiled while drawing in the frames just after the first bot shot (3 at once, then 1 and 1): the remote body's
##   muzzle flash and the tracer are first drawn there. Both are drawn for RenderWarm's frames at load (the flash mesh
##   and both tracer looks, sub-pixel in front of the camera).

static var on: bool = OS.get_environment("CZ_T385_OFF") == ""
## What the last map's warm-up did and cost (hitch_probe prints it): {"cards": n, "cards_ms": ms}.
static var last_stats: Dictionary = {}


## The map-load warm-up (RenderWarm._ready calls it, after the players and the squad are in).
static func run(_map_root: Node, warm: Node = null) -> void:
	last_stats = {}
	if not on:
		return
	if warm is RenderWarm:
		last_stats["draws"] = warm_draws(warm as RenderWarm)
	var t0: int = Time.get_ticks_usec()
	var n: int = warm_cards()
	last_stats = {"cards": n, "cards_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)}
	if (GLData.table("jet").get("maps", []) as Array).has(String(GameState.map_id)):
		t0 = Time.get_ticks_usec()
		FarCountry.prepare_long_jobs()
		last_stats["far_ms"] = snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)


## Composes the squad feed's small card of every survivor in the match that has one (CoopHud.has_card: the local
## player and the bots offline, the roster online). Returns how many were asked for (a cached card costs nothing).
static func warm_cards() -> int:
	var pids: Array = GameState.player_ids.duplicate()
	if Net.is_online():
		for k: Variant in Net.roster.keys():
			if not pids.has(int(k)):
				pids.append(int(k))
	var n: int = 0
	for pid: Variant in pids:
		if CoopHud.has_card(int(pid)):
			PlayerCard.for_pid(int(pid), PlayerCard.Size.SMALL, 0.0)
			n += 1
	return n



## The first bot shot's visuals, drawn with RenderWarm for its frames. Returns how many were added. (The brass needs
## nothing: every family's MultiMesh is drawn all the time, its instances zero-sized until a case is thrown.)
static func warm_draws(w: RenderWarm) -> int:
	var n: int = 0
	w.add_mesh(WeaponModels.muzzle_flash_mesh())   # the remote body's flash (its material is in the mesh)
	n += 1
	var fx: Node = Effects
	var tracers: Array = fx.get("_tracers")
	var mats: Dictionary = fx.get("_tracer_mats")
	if not tracers.is_empty() and (tracers[0] as Node).get_child_count() >= 2:
		var core: MeshInstance3D = (tracers[0] as Node).get_child(0) as MeshInstance3D
		var glow: MeshInstance3D = (tracers[0] as Node).get_child(1) as MeshInstance3D
		for look: StringName in mats.keys():
			var pair: Array = mats[look]
			w.add_mesh(core.mesh, pair[0])
			w.add_mesh(glow.mesh, pair[1])
			n += 2
	return n
