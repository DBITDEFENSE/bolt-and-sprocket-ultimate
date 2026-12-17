extends Node
## Headless sweep of both grip frames, magazine travel and the return from reload.
const AdsCheck = preload("res://gravelight/tools_src/ads_check.gd")
var _failed := 0
var _samples := 0


func _ready() -> void:
	var fake := Player.new()
	fake.camera = Camera3D.new()
	add_child(fake.camera)
	var h := WeaponHolder.new()
	fake.camera.add_child(h)
	h.setup(fake)
	h.steady = true
	var ids := AdsCheck.all_weapon_ids()
	for id: String in ids:
		h.slots.clear()
		h.give_weapon(StringName(id))
		h._swap_t = 0.0
		h.tick(1.0 / 60.0, {})
		var model := h._model
		var home := (model.get_node("LeftHand") as Node3D).position
		var right: Transform3D = model.get_meta("grip_r")
		var failed := false
		h._reloading = true
		h._reload_started_empty = true
		h._reload_total = 2.0
		for i: int in 101:
			h._reload_t = 2.0 * (1.0 - i * 0.01)
			h._animate(0.02, false)
			var left := model.to_local(h._hand_l.global_position)
			var firing := model.to_local(h._hand_r.global_position)
			var ok := firing.distance_to(right.origin) < 0.001 and left.is_finite()
			if i == 0 or i == 100:
				ok = ok and left.distance_to(home) < 0.001
			if h._reload_kind == "undertow":
				var travel := h._part("Pump").position - (h._rest["Pump"] as Transform3D).origin
				ok = ok and left.distance_to(home + travel) < 0.001
			if h._reload_kind in ["mag", "pistol", "drum", "capsule"] and h._part("Mag") != null:
				if i >= 7 and i <= 23:
					ok = ok and absf(left.distance_to(h._part("Mag").position) - 0.04) < 0.001
				if i >= 51 and i <= 79:
					ok = ok and h._prop != null and absf(left.distance_to(h._prop.position) - 0.04) < 0.001
			if not ok and not failed:
				print("[grips] FAIL ", id, " ", h._reload_kind, " ", i, "% L=", left, " home=", home, " R=", firing, " grip=", right.origin)
				failed = true
				_failed += 1
			_samples += 1
		h._cancel_reload()
		await get_tree().process_frame
	fake.camera.queue_free()
	await get_tree().process_frame
	fake.free()
	print("[grips] %d weapons, %d poses, %d failed" % [ids.size(), _samples, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
