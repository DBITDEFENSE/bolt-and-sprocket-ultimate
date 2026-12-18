extends RefCounted
## The named pivots stay in place while their meshes change. One set of
## immutable meshes per flavour shared by the two sites, including overrides
## on each individual sign, drawer, hatch and delivery bottle.
var cfg: Dictionary
var level := 0
var levels: Array[Dictionary] = []
var pieces: Array[MeshInstance3D] = []
var stage := 0
var _next := 0.0
var _animate := true
var _root: Node3D
var _light: OmniLight3D
var _parts := {}
var _rest := {}
var _hatch: Tween
var _pulse: Tween
var _powered := false

func install(root: Node3D,folder: String,light: OmniLight3D) -> void:
	cfg = GLData.load_json("res://data/gravelight/front_cabinets.json")
	_root = root
	_light = light
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = float(cfg.light_end_m)-float(cfg.light_fade_m)
	_light.distance_fade_length = float(cfg.light_fade_m)
	var marker := WorldArt.part(root,"LampAnchor")
	if marker!=null:
		_light.position = marker.position
	for key: String in ["Hatch","Drawer","Fins","Knife","Valve"]:
		var part := WorldArt.part(root,key)
		if part!=null:
			_parts[key] = part
			_rest[key] = part.transform
	var original := {}
	for mi: MeshInstance3D in WorldArt.meshes(root):
		if mi.mesh!=null:
			original[root.get_path_to(mi)] = mi.mesh
			pieces.append(mi)
	levels.append(original)
	for index in [1,2]:
		var path := WorldArt.glb_path(folder).replace("model.glb","model_lod%d.glb"%index)
		if not ResourceLoader.exists(path):
			return
		var source := load(path) as PackedScene
		if not source.has_meta(&"front_meshes"):
			var lod := source.instantiate() as Node3D
			var bundle := {}
			for item: MeshInstance3D in WorldArt.meshes(lod):
				if item.mesh!=null:
					WorldArt._map_mesh(item.mesh)
					bundle[lod.get_path_to(item)] = item.mesh
			source.set_meta(&"front_meshes",bundle)
			lod.free()
		levels.append(source.get_meta(&"front_meshes"))
	_next = randf()*float(cfg.sight_poll_s)

func set_level(index: int) -> void:
	index = clampi(index,0,levels.size()-1)
	if level==index:
		return
	level = index
	for mi: MeshInstance3D in pieces:
		var path := _root.get_path_to(mi)
		var mesh: Mesh = levels[index].get(path,levels[0][path])
		if mi.mesh!=mesh:
			mi.mesh = mesh

func tick(delta: float) -> bool:
	_next -= delta
	if _next<=0:
		_next = float(cfg.sight_poll_s)
		var eye := _root.get_viewport().get_camera_3d()
		if eye!=null:
			var dist := eye.global_position.distance_to(_root.global_position)
			var desired := level
			while desired < levels.size()-1 and dist > float(cfg.lod_m[desired])+float(cfg.hysteresis_m):
				desired += 1
			while desired>0 and dist < float(cfg.lod_m[desired-1])-float(cfg.hysteresis_m):
				desired -= 1
			set_level(desired)
			_animate = dist<float(cfg.animate_m)
			_light.visible = _powered and dist<float(cfg.light_end_m)
			var cast := dist<float(cfg.shadow_end_m)
			if cast!=_cast:
				_cast = cast
				for mi: MeshInstance3D in pieces:
					# PropShadows transfers the draw to a depth-only child. Hiding a
					# proxy must never turn it into an opaque duplicate of its parent.
					if mi.has_meta(PropShadows.BASE):
						var shadow := mi.get_node_or_null(NodePath(PropShadows.NAME)) as MeshInstance3D
						if shadow != null:
							shadow.visible = cast
							continue
					if not mi.has_meta(&"close_shadow"):
						mi.set_meta(&"close_shadow",mi.cast_shadow)
					mi.cast_shadow = mi.get_meta(&"close_shadow") if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _animate

var _cast := true

func refresh(on: bool,panel: StandardMaterial3D) -> void:
	_powered = on
	if on:
		panel.emission_energy_multiplier = float(cfg.backlight_energy)
	else:
		panel.emission = Color(cfg.dead_colour)
		panel.emission_energy_multiplier = float(cfg.dead_energy)
		_light.hide()
	_next = 0

func vend() -> void:
	if not _powered or not _parts.has("Hatch"):
		return
	if _hatch!=null and _hatch.is_valid():
		_hatch.kill()
	stage += 1
	_hatch = _root.create_tween()
	_hatch.tween_method(_swing,0.0,1.0,float(cfg.open_s)).set_trans(Tween.TRANS_SINE)
	_hatch.tween_interval(float(cfg.vend_s))
	_hatch.tween_method(_swing,1.0,0.0,float(cfg.close_s)).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if _pulse!=null and _pulse.is_valid():
		_pulse.kill()
	_pulse = _light.create_tween()
	_pulse.tween_property(_light,"light_energy",float(cfg.wake_energy),float(cfg.open_s))
	_pulse.tween_property(_light,"light_energy",_light.light_energy,float(cfg.close_s))

func _swing(k: float) -> void:
	for key: String in _parts:
		var xf: Transform3D = _rest[key]
		match key:
			"Hatch": xf = xf.rotated_local(Vector3.RIGHT,float(cfg.tilt)*k)
			"Drawer": xf.origin.z -= float(cfg.drawer_m)*k
			"Fins": xf.origin.y -= float(cfg.kick_m)*k
			"Knife": xf.origin.y -= float(cfg.knife_m)*k
			"Valve": xf = xf.rotated_local(Vector3.BACK,float(cfg.turn_rad)*k)
		_parts[key].transform = xf

func gild(drum: Node3D) -> void:
	var mi := WorldArt.mesh_of(drum)
	if mi!=null:
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(cfg.gold)
		gold.metallic = float(cfg.gold_metal)
		gold.roughness = float(cfg.gold_roughness)
		mi.material_override = gold

func pulsing() -> bool:
	return _pulse!=null and _pulse.is_valid() and _pulse.is_running()
