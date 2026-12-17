extends Interactable
## T-418 (Claude Zombies UPDATE 36 §5): a pile of soft, freshly turned earth in the Deep. Only a Mole Rat Rum holder
## (effect `dig`) can dig it: hold Use, a short dig with the knife hand. Without the perk the prompt says what it is and
## nothing happens. The host decides what comes up and the pile is a GameState flag (deep_dug_<index>, carried in the
## state snapshot), so every peer and a late joiner see it dug. The Deep fills the piles in again every
## `regrow_rounds` rounds (inn_deep.gd). Rewards (map00.json "dig"): Scrip, the held gun's ammo, a frag, rarely a
## power-up; under Tunnel Rat (III, `dig_pistol`) a chance at the tunnel rat's Webley.
const Rewards := ["scrip", "ammo", "grenade", "powerup"]

var index := 0
var cfg: Dictionary = {}
var mound: Node3D
var _was_dug := false


func _ready() -> void:
	interact_size = Vector3(1.5, 1.2, 1.5)
	interact_offset = Vector3(0, 0.45, 0)
	super._ready()
	add_to_group(&"dig_spots")


func build_greybox() -> void:
	mound = Node3D.new()
	mound.name = "Visual"
	add_child(mound)
	# A low heap of turned earth, darker clods on it, and the broken shaft of somebody's spade: it reads as "dug before".
	Props.cyl(mound, Vector3(0, 0.07, 0), 0.66, 0.14, "dirt")
	Props.cyl(mound, Vector3(0.05, 0.17, -0.04), 0.44, 0.12, "dirt")
	Props.cyl(mound, Vector3(-0.04, 0.26, 0.02), 0.22, 0.08, "dirt")
	for i in 7:
		var a := float(i) * 0.9
		Props.obox(mound, Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5), Vector3(0.14, 0.1, 0.12), "dirt", Vector3(i * 20, i * 33, 0))
	Props.obox(mound, Vector3(0.28, 0.42, -0.18), Vector3(0.045, 0.72, 0.045), "beam", Vector3(14, 0, -24))


func flag() -> StringName:
	return StringName("deep_dug_%d" % index)


func dug() -> bool:
	return GameState.has_flag(flag())


func _process(_delta: float) -> void:
	var now := dug()
	if now != _was_dug:
		_was_dug = now
		if mound != null:
			mound.scale = Vector3(1.0, 0.35, 1.0) if now else Vector3.ONE


static func can_dig(pid: int) -> bool:
	return bool(PerkManager.stat(pid, "dig", false))


func get_prompt(p: Player) -> String:
	if dug():
		return "Already dug  |  Empty for now"
	if not can_dig(p.player_id):
		return "Dig for supplies  |  Requires Mole Rat Rum"
	return "Hold [%s] to dig for Scrip or supplies" % prompt_key(&"interact")


func can_interact(p: Player) -> bool:
	return p != null and not dug() and p.is_alive() and not p.downed and can_dig(p.player_id)


func hold_time(_p: Player) -> float:
	return float(cfg.get("hold_s", 1.6))


func hold_changed(p: Player, active: bool) -> void:
	if active and p != null and p.is_local:
		AudioDirector.play_3d("emerge_dig_earth", global_position, -4.0)


func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p) or p.global_position.distance_to(global_position) > 3.2:
		return
	GameState.set_flag(flag())
	# Send the actual payout. A full grenade pouch changes the outcome.
	var result := give(p, roll(p, randf()))
	Net.mirror(self, &"_net_dug", [result])
	_net_dug(result)


## What comes up for `p` from a roll `r` in [0, 1): pure, so the test can walk the table.
func roll(p: Player, r: float) -> String:
	var pistol: float = float(cfg.get("pistol_chance", 0.15))
	var eligible := bool(PerkManager.stat(p.player_id, "dig_pistol", false)) and p.weapons.find_weapon_base(&"webley") == null
	if eligible and r < pistol:
		return "webley"
	if eligible:
		r = (r - pistol) / maxf(0.001, 1.0 - pistol)   # the rest of the roll over the ordinary table
	var w: Dictionary = cfg.get("weights", {"scrip": 0.4, "ammo": 0.25, "grenade": 0.25, "powerup": 0.1})
	var total := 0.0
	for k: String in Rewards:
		total += float(w.get(k, 0.0))
	var at := r * total
	for k: String in Rewards:
		at -= float(w.get(k, 0.0))
		if at < 0.0:
			return k
	return "scrip"


func give(p: Player, got: String) -> String:
	match got:
		"webley":
			p.weapons.give_weapon(&"webley")
			return "Dug up a Webley Mk VI"
		"ammo":
			var held: WeaponInstance = p.weapons.current()
			if held != null and not held.is_full():
				p.weapons.refill_weapon(held.base_id())
				return "Dug up ammunition  |  %s refilled" % held.display_name()
		"grenade":
			if p.weapons.gift_grenade():
				return "Dug up a frag grenade  |  +1"
		"powerup":
			var id := PowerupManager._next_type()
			if PowerupManager.spawn(id, global_position + Vector3.UP * 0.2) != null:
				return "Dug up %s  |  Walk over it to collect" % PowerupManager.display_name(id)
	var earned := Economy.award(p.player_id, int(cfg.get("scrip", 200)))
	return "Dug up coins  |  +%d Scrip" % earned


func _net_dug(got: String) -> void:
	AudioDirector.play_3d("emerge_burst_earth", global_position, -2.0)
	var deep: Node = get_tree().get_first_node_in_group(&"inn_deep")
	if deep == null or deep.map == null or deep.map.player == null:
		return
	if deep.map.player.global_position.distance_to(global_position) < 4.0:
		deep.say(got)
