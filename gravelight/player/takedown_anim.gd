class_name TakedownAnim
extends RefCounted
## UPDATE 27 (T-360 contract; **T-362 owns and fills this file**): how a takedown looks. The rules (T-361, Takedowns)
## call these four on every machine that shows the move; they never decide anything. `mover` is the Player doing it
## (local: first-person arms and the off-hand through WeaponHolder.set_offhand; remote: the RemoteBody's pose), `body`
## the Zombie, `move_id` a key of takedowns.json `moves` and `move` its row.
##
##   begin(mover, body, move_id, move)            the move starts (the mover has been snapped to reach.snap_m)
##   step(mover, body, move_id, k, delta)         every physics tick while it runs; k runs 0..1 through the move
##                                                (the same k at any frame rate: it is the move's own clock / seconds)
##   impact(mover, body, move_id)                 the impact frame (timing.impact_frac): the kill lands this tick
##   finish(mover, body, move_id, cancelled)      the move is over or was cancelled in its last third: give the arms
##                                                and the off-hand back
##
## Until T-362 lands these do nothing: the body is killed at the impact and ragdolls as any kill does.


static func begin(_mover: Node, _body: Node, _move_id: StringName, _move: Dictionary) -> void:
	pass


static func step(_mover: Node, _body: Node, _move_id: StringName, _k: float, _delta: float) -> void:
	pass


static func impact(_mover: Node, _body: Node, _move_id: StringName) -> void:
	pass


static func finish(_mover: Node, _body: Node, _move_id: StringName, _cancelled: bool) -> void:
	pass
