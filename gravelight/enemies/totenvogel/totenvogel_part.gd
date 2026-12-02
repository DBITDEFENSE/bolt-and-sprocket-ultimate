class_name TotenvogelPart
extends Node3D
## UPDATE 27 section 9 (T-369): one part of the airship (a flak turret, an engine pod, a gas cell, the gondola) as a
## jet_target (JetTargets; docs/u27/CONTRACT.md). A child of the TotenvogelShip at the same path on every peer
## ("Flak_0", "Engine_2", "GasCell_4", "Gondola_0"). Its health and its end are the HOST's: a client's copy answers
## "remote", so T-365's weapons send the hit through the JetHub to the host, which applies it here (take_hit ->
## TotenvogelShip.host_hit) and mirrors the kill. Hidden parts (the gas cells before phase 3) and dead ones answer
## is_alive() false, so the weapons, the lock and the HUD never see them.

const NAMES: Dictionary = {&"flak": "Flak", &"engine": "Engine", &"gas_cell": "GasCell", &"gondola": "Gondola"}

var ship: Node3D = null              # TotenvogelShip (untyped: the classes reference each other)
var kind: StringName = &""
var index: int = 0                   # its place among the parts of its kind
var slot: int = 0                    # its place in the ship's parts list (the net index)
var hp: float = 1.0
var max_hp: float = 1.0
var dead: bool = false
var forced: bool = false             # given out by a fail-safe, not shot
var damagers: Dictionary = {}        # player id -> damage dealt (host)
var hits: int = 0                    # hits that did damage (host; tests, the note's numbers)
var visual: Node3D = null            # its look (the model's node for it; hidden or blackened at its end)


static func node_name(k: StringName, i: int) -> String:
	return "%s_%d" % [str(NAMES.get(k, "Part")), i]


func _ready() -> void:
	add_to_group(JetTargets.GROUP)


func _cfg() -> Dictionary:
	return TotenvogelRules.part_cfg(kind)


func exposed() -> bool:
	return ship != null and is_instance_valid(ship) and TotenvogelRules.exposed(kind, int(ship.get(&"phase")))


func jet_target_info() -> Dictionary:
	var pc: Dictionary = _cfg()
	var names: Array = pc.get("names", [])
	var label: String = str(pc.get("label", ""))
	if index < names.size() and kind == &"flak":
		label = str(names[index])
	return {
		"pos": global_position,
		"vel": ship.get(&"vel") if ship != null and is_instance_valid(ship) else Vector3.ZERO,
		"radius": float(pc.get("radius", 4.0)),
		"kind": kind,
		"hostile": true,
		"lock": bool(pc.get("lock", true)),
		"lock_mult": 1.0,
		"air": true,
		"label": label,
		# (T-369 second round: the target HUD draws the sixteen parts as one mark while they lie on one spot at range)
		"group": "totenvogel",
		"group_label": str(TotenvogelRules.cfg().get("name", "TOTENVOGEL")),
		"group_pos": ship.global_position if ship != null and is_instance_valid(ship) else global_position,
		"remote": ship != null and is_instance_valid(ship) and bool(ship.get(&"puppet")),
	}


func is_alive() -> bool:
	return not dead and exposed()


func hp_fraction() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)


## Host: a hit from a jet weapon (or the airfield's flak gun). True when it destroyed the part. A client's copy never
## applies one (the JetHub sent it to the host first).
func take_hit(amount: float, by_player: int, hit_kind: StringName = &"cannon") -> bool:
	if ship == null or not is_instance_valid(ship) or bool(ship.get(&"puppet")) or dead:
		return false
	return bool(ship.call(&"host_hit", self, amount, by_player, hit_kind))


## A mirror's owner says it was destroyed (JetHub.net_target_killed): the ship's own mirrored call shows it.
func jet_target_killed() -> void:
	pass
