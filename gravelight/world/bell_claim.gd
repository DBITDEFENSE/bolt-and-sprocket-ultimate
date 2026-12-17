extends RefCounted
## A match seat survives a bleed-out and a token-authenticated reconnect.
## Requiem and practice have their own acquisition rules and no Deep seal.
const KEY := &"deep_bell_owner"
const BELL := &"totenglocke"


static func owner() -> int:
	return int(GameState.flags.get(KEY, 0))


static func sealed(id: StringName) -> bool:
	return id in [BELL, &"totenglocke_up"] and owner() > 0


static func permits(pid: int, id: StringName) -> bool:
	return not sealed(id) or owner() == pid


static func can_claim(p: Player) -> bool:
	if not GameState.has_flag(&"deep_bell_bottom") or not is_instance_valid(p) or p.is_bot or p.is_companion:
		return false
	if p.spectating or not p.is_alive() or p.downed or p.carry != null or p.weapons == null:
		return false
	if p.player_id <= 0 or not permits(p.player_id, BELL):
		return false
	if p.weapons.find_weapon_base(BELL) != null:
		return false
	var entry := WeaponLocker.stored(p.player_id)
	if not entry.is_empty() and sealed(StringName(entry[0])):
		return false
	if owner() > 0 and p.is_inside_tree():
		for forge: Node in p.get_tree().get_nodes_in_group(&"crucible"):
			if sealed(forge.get("_result")):
				return false
	return true


static func claim(p: Player) -> bool:
	if not Net.is_authority() or not can_claim(p):
		return false
	if owner() == 0:
		GameState.set_flag(KEY, p.player_id)
	p.weapons.give_weapon(BELL)
	GLBus.weapon_acquired.emit(p.player_id, BELL, &"deep_bell")
	return true
