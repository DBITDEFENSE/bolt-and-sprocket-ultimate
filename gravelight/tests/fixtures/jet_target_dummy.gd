extends Node3D
## UPDATE 27 (T-365): a plain jet_target for the tests and smokes (the JetTargets contract and nothing else): it sits
## still or flies straight at `vel`, takes hits until its health is gone and remembers every hit it took.

var hp: float = 100.0
var vel: Vector3 = Vector3.ZERO
var radius: float = 3.0
var kind: StringName = &"dummy"
var hostile: bool = true
var lockable: bool = true
var lock_mult: float = 1.0
var air: bool = true
var remote: bool = false
var moving: bool = false                 # true: flies on at vel every physics tick
var hits: Array = []                     # [[amount, by_player, kind], ...]
var killed_remotely: bool = false


func _ready() -> void:
	add_to_group(JetTargets.GROUP)


func _physics_process(delta: float) -> void:
	if moving:
		global_position += vel * delta


func jet_target_info() -> Dictionary:
	return {"pos": global_position, "vel": vel, "radius": radius, "kind": kind, "hostile": hostile, "lock": lockable,
		"lock_mult": lock_mult, "air": air, "label": "", "remote": remote}


func take_hit(amount: float, by_player: int, k: StringName = &"cannon") -> bool:
	if hp <= 0.0:
		return false
	hits.append([amount, by_player, k])
	hp -= amount
	return hp <= 0.0


func is_alive() -> bool:
	return hp > 0.0 and not killed_remotely


func jet_target_killed() -> void:
	killed_remotely = true
