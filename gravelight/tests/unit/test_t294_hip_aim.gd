extends GutTest
## T-294: the owner: "the wonder weapon ray gun is not right when its in hip fire mode its pointed at a weird angle
## make sure its pointing straight where the hipfire crosshairs are". The Ashlight's hip_rot yaw of 22 degrees turned
## its barrel 31.6 degrees left of the crosshair while its bolt flies from the camera straight at it. Measured by
## tools_src/hip_aim_check (bore vs the line to the crosshair's point 15 m ahead).

const HipAim: GDScript = preload("res://gravelight/tools_src/hip_aim_check.gd")

var _cam: Camera3D
var _h: WeaponHolder


func before_each() -> void:
	_cam = Camera3D.new()
	add_child_autofree(_cam)
	var fake: Player = Player.new()
	autofree(fake)
	fake.camera = _cam
	_h = WeaponHolder.new()
	_cam.add_child(_h)
	_h.setup(fake)
	_h.steady = true


func test_the_ray_gun_points_at_the_crosshair() -> void:
	for id: StringName in [&"ashlight", &"ashlight_up"]:
		var r: Dictionary = HipAim.hip_error(_h, id)
		assert_false(r.is_empty(), "%s has sight markers" % id)
		if r.is_empty():
			continue
		assert_lt(absf(float(r["yaw"])), 5.0, "%s: the barrel's yaw off the crosshair (%.1f deg)" % [id, r["yaw"]])
		assert_lt(absf(float(r["pitch"])), 5.0, "%s: the barrel's pitch off the crosshair (%.1f deg)" % [id, r["pitch"]])
		var px: Vector2 = r["px"]
		assert_gt(px.x, 20.0, "%s: the gun sits right of the crosshair, not over it" % id)
		assert_gt(px.y, 0.0, "%s: and below it" % id)


func test_every_wonder_weapon_is_within_the_rifles_cant() -> void:
	# the rifles lean about 9 degrees in at the hip; no wonder weapon may lean past 16 (the Ashlight was 31.6)
	var t: Dictionary = GLData.table("weapons")
	for k: Variant in (t["weapons"] as Dictionary).keys():
		if str((t["weapons"][k] as Dictionary).get("class", "")) != "wonder":
			continue
		var r: Dictionary = HipAim.hip_error(_h, StringName(str(k)))
		if r.is_empty():
			continue
		assert_lt(absf(float(r["yaw"])), 16.0, "%s leans %.1f deg off the crosshair at the hip" % [k, r["yaw"]])
