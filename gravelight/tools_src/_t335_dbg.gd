extends SceneTree


func _init() -> void:
	var inst: Node3D = WorldArt.instance("ho229", "M")
	var n: MeshInstance3D = inst.find_child("Airframe", true, false) as MeshInstance3D
	for s: int in n.mesh.get_surface_count():
		var m: Material = n.mesh.surface_get_material(s)
		if m is StandardMaterial3D:
			var sm: StandardMaterial3D = m
			print(s, " ", sm.resource_name, " alb=", sm.albedo_color, " tex=", sm.albedo_texture, " met=", sm.metallic, " mtex=", sm.metallic_texture, " mch=", sm.metallic_texture_channel,
				" rough=", sm.roughness, " rtex=", sm.roughness_texture, " rch=", sm.roughness_texture_channel, " nrm=", sm.normal_enabled, " spec=", sm.metallic_specular, " ao=", sm.ao_enabled)
		else:
			print(s, " ", m)
	quit()
