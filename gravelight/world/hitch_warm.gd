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

static var on: bool = OS.get_environment("CZ_T385_OFF") == ""
## What the last map's warm-up did and cost (hitch_probe prints it): {"cards": n, "cards_ms": ms}.
static var last_stats: Dictionary = {}


## The map-load warm-up (RenderWarm._ready calls it, after the players and the squad are in).
static func run(_map_root: Node) -> void:
	last_stats = {}
	if not on:
		return
	var t0: int = Time.get_ticks_usec()
	var n: int = warm_cards()
	last_stats = {"cards": n, "cards_ms": snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)}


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
