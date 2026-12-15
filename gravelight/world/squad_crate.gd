class_name SquadCrate
extends AmmoBox
## T-142: a relief squad's ammunition crate, left where a soldier fell (or the survivor's gift): an ammo box that
## costs nothing, good for `uses_left` refills (squads.json loot.crate_uses), then gone. It also goes after
## `seconds_left` (loot.loot_seconds) so the floor does not fill up with crates over a long match.

@export var uses_left: int = 4
@export var seconds_left: float = 90.0


## The navigation mesh is raised above the real floor. Use its horizontal
## position, then find support before creating the crate's own solid body.
## The host sends this final position to every peer.
static func ground_point(world: World3D, at: Vector3) -> Vector3:
	var nav := world.navigation_map
	var point := at
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		var near := NavigationServer3D.map_get_closest_point(nav, at)
		if near.is_finite() and near.distance_to(at) < 3.0:
			point = near
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.45, point + Vector3.DOWN * 1.5, 1)
	var hit := world.direct_space_state.intersect_ray(query)
	return point if hit.is_empty() else hit.position


func _ready() -> void:
	box_name = "relief squad crate"
	super._ready()
	add_to_group(&"squad_loot")


func _process(delta: float) -> void:
	if not Net.is_authority():
		return
	seconds_left -= delta
	if seconds_left <= 0.0:
		queue_free()


func get_prompt(player: Player) -> String:
	var q: Dictionary = quote(player.weapons, cfg(), 0.0)
	if not bool(q["refill_weapon"]) and not bool(q["refill_grenades"]):
		return "Ammo full"
	var left: float = cooldown_left(player.player_id)
	if left > 0.0:
		return "Restocking... %.0f" % ceilf(left)
	return "Hold [%s] for the relief squad's ammunition (free, %d left)" % [prompt_key(&"interact"), uses_left]


func can_interact(player: Player) -> bool:
	var q: Dictionary = quote(player.weapons, cfg(), 0.0)
	return uses_left > 0 and (bool(q["refill_weapon"]) or bool(q["refill_grenades"])) and cooldown_left(player.player_id) <= 0.0


func interact(player: Player) -> void:
	if not can_interact(player):
		return
	if use_holder(player.weapons, player.player_id, player.player_id, 0.0) == &"ok":
		uses_left -= 1
		feedback_2d(player, "reload_end")
		if uses_left <= 0:
			queue_free()
