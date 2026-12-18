extends GutTest
## Every detail level must preserve the same rigid sockets even when the
## dispenser is animating. Use the imported scenes to catch stale presets.
const EXTRAS := {
	"barrel":["Arm","SteamAnchor"], "cabinet":["Dome","Bellows"], "crate":["Paws"],
	"twin":["PompL","PompR","FlashL","FlashR"], "teardrop":["Belt","RollerL","RollerR"],
	"periscope":["Head","EyePlate"], "wagon":["Sign","Gear"], "safe":["Burst","Wheel"],
	"coil":["Arc","Needle","Coil"], "glider":["Prop"], "bandit":["Lever","Reels","ReelL","ReelC","ReelR"],
	"register":["Drum","Drawer"], "rocket":["Fins"], "reliquary":["Knife"], "pumpbox":["Valve"]}


func test_all_fifteen_shells_and_their_moving_parts_at_every_level() -> void:
	var ids: Dictionary = GLData.table("perks").perks
	var found := {}
	for id: String in ids:
		var shape: String = ids[id].shape
		assert_true(EXTRAS.has(shape),id)
		assert_false(found.has(shape),id)
		found[shape] = id
		var size := PerkMachine._shape_footprint(shape)
		var layout := InteractableArt.perk_layout(shape,size)
		var folder := "res://assets/ours/world/front_perk_" + id + "/"
		for file: String in ["SOURCE.txt","LICENSE.txt"]:
			assert_true(FileAccess.file_exists(folder+file),id+" "+file)
		var pivots := {}
		var last := 3001
		for level in 3:
			var file := folder + ("model.glb" if level == 0 else "model_lod%d.glb" % level)
			assert_true(ResourceLoader.exists(file),file)
			if not ResourceLoader.exists(file):
				continue
			var model := (load(file) as PackedScene).instantiate() as Node3D
			var count := WorldArt.triangles(model)
			assert_lt(count,last,file)
			assert_gt(count,0,file)
			assert_lte(count,[3000,1500,600][level],file)
			last = count
			var bounds := WorldArt.local_aabb(model)
			assert_almost_eq(bounds.position.y,0.0,.003,file)
			assert_lte(bounds.end.y,size.y+.95,file)
			var slack := .44 if shape=="wagon" else .26
			assert_lte(maxf(absf(bounds.position.x),bounds.end.x),size.x*.5+slack+.001,file)
			assert_lte(maxf(absf(bounds.position.z),bounds.end.z),size.z*.5+.27,file)
			assert_true(model.find_children("*","CollisionObject3D",true,false).is_empty(),file)
			for key: String in ["Body","Neon","Backlight","Dispense","Hatch","LampAnchor","CapAnchor"] + EXTRAS[shape]:
				var part := WorldArt.part(model,key)
				assert_not_null(part,file+" "+key)
				if part == null:
					continue
				var path := model.get_path_to(part)
				if level == 0:
					pivots[path] = part.transform
				else:
					assert_eq(part.transform,pivots.get(path),file+" "+key)
				if key=="LampAnchor":
					assert_almost_eq(part.position,layout.lamp,Vector3.ONE*.002,file)
				if key=="CapAnchor":
					assert_almost_eq(part.position.y,layout.sign.y,.002,file)
				if key=="Hatch":
					assert_almost_eq(part.position.y,layout.hatch.y+.11,.002,file)
			model.free()
	assert_eq(found.size(),15)
