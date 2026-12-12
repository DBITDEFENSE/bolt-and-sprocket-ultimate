class_name ZoneVolume
extends Node3D
## An axis-aligned box that names the zone a position is in (spawn weighting, hints, stats).

@export var zone_id: StringName = &""
@export var size: Vector3 = Vector3(10, 4, 10)
## Open ground (T-080, Map 0's GROUNDS round the inn): zombies out here go for a player standing in it instead of
## their window, and leave a chase they can't finish for the nearest window (Zombie._roam_*).
@export var roam: bool = false
## No air (UPDATE 07 Map 4 Act IV, T-112): players in here breathe from their AIR gauge (Player.air) unless they
## stand at an AirPost; only vacuum-rated dead (enemies.json `vacuum_only`) spawn in here.
@export var vacuum: bool = false


## 2026-12-11 cleanup: the lookups below run for every zombie's roam check, each player each frame in a holdout,
## each spawn and each bot think; Map 0 has ~100 volumes. They walk one cached list (the group's own tree order, so
## the first volume containing a point still wins) instead of copying the group and calling contains() per volume.
## The list is rebuilt after any volume enters, joins the group or leaves the tree.
static var _cache: Array[ZoneVolume] = []
static var _cache_dirty: bool = true


func _enter_tree() -> void:
	_cache_dirty = true


func _ready() -> void:
	add_to_group(&"zone_volumes")
	_cache_dirty = true


func _exit_tree() -> void:
	_cache_dirty = true


func contains(p: Vector3) -> bool:
	var local: Vector3 = p - global_position
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 and local.y >= -0.5 and local.y <= size.y


## Every volume in the tree, in the group's order (cached; see above).
static func volumes(tree: SceneTree) -> Array[ZoneVolume]:
	if _cache_dirty:
		_cache_dirty = false
		_cache.clear()
		for n: Node in tree.get_nodes_in_group(&"zone_volumes"):
			var zv: ZoneVolume = n as ZoneVolume
			if zv != null:
				_cache.append(zv)
	return _cache


## The first volume containing `p` (null outside every one).
static func first_at(tree: SceneTree, p: Vector3) -> ZoneVolume:
	for zv: ZoneVolume in volumes(tree):
		var local: Vector3 = p - zv.global_position
		var sz: Vector3 = zv.size
		if absf(local.x) <= sz.x * 0.5 and absf(local.z) <= sz.z * 0.5 and local.y >= -0.5 and local.y <= sz.y:
			return zv
	return null


static func zone_at(tree: SceneTree, p: Vector3) -> StringName:
	var zv: ZoneVolume = first_at(tree, p)
	return zv.zone_id if zv != null else &""


## True when the first zone volume containing `p` is open ground (roam).
static func roam_at(tree: SceneTree, p: Vector3) -> bool:
	var zv: ZoneVolume = first_at(tree, p)
	return zv != null and zv.roam


## True when the first zone volume containing `p` has no air.
static func vacuum_at(tree: SceneTree, p: Vector3) -> bool:
	var zv: ZoneVolume = first_at(tree, p)
	return zv != null and zv.vacuum
