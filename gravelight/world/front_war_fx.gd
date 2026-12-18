extends Node3D
## Local presentation. One crossing formation, one drifting flare, two
## range rings and one shadowless light shared by all battery shots.
var cfg: Dictionary
var flight: SkyFlight
var wrecks: Array[Node3D] = []
var _mark: Node3D
var _clock: MeshInstance3D
var _flare: MeshInstance3D
var _light: OmniLight3D
var _age := 0.0
var _db := 0.0
var _at := Vector3.ZERO
var _drift := Vector3.ZERO


func setup(config: Dictionary) -> void:
	cfg = config
	set_process(false)
	_mark = Node3D.new()
	_mark.name = "BarrageMarker"
	add_child(_mark)
	_mark.hide()
	_ring(Color(1.0,0.36,0.05),0.09)
	_clock = _ring(Color(1.0,0.85,0.42),0.055)
	_flare = MeshInstance3D.new()
	_flare.name = "Signal"
	var pellet := SphereMesh.new()
	pellet.radius = 0.14
	pellet.height = 0.42
	pellet.radial_segments = 8
	pellet.rings = 4
	_flare.mesh = pellet
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare.material_override = _glow(Color(1.0,0.28,0.04),7.0)
	add_child(_flare)
	_flare.hide()
	_light = OmniLight3D.new()
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 0.0
	_light.light_color = Color(1.0,0.38,0.12)
	_light.light_energy = 0.0
	_light.omni_range = 28.0
	add_child(_light)
	_light.hide()


func _glow(color: Color, power: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = power
	return mat


func _ring(color: Color, thickness: float) -> MeshInstance3D:
	var geo := TorusMesh.new()
	geo.inner_radius = cfg.radius_m - thickness
	geo.outer_radius = cfg.radius_m
	geo.rings = 48
	geo.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.mesh = geo
	ring.material_override = _glow(color,1.6)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(ring)
	return ring


func advance(number: int) -> void:
	# These sites are outside the playable perimeter. Never put a solid
	# or a particle cloud on the road or across an existing nav path.
	while wrecks.size() < cfg.wrecks.size():
		var row: Dictionary = cfg.wrecks[wrecks.size()]
		if number < row.round:
			break
		var wreck := MeshInstance3D.new()
		wreck.name = "Downed%d" % wrecks.size()
		wreck.mesh = PlaneModels.fighter()
		wreck.position = Vector3(row.x, LandscapeTerrain.ground_height(row.x, row.z)+0.24, row.z)
		wreck.rotation_degrees = Vector3(-24.0, row.yaw, 19.0)
		wreck.scale = Vector3.ONE * float(row.span)
		wreck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wreck.visibility_range_end = 240.0
		var charred := StandardMaterial3D.new()
		charred.albedo_color = Color(0.16,0.12,0.11)
		charred.roughness = 0.94
		wreck.material_override = charred
		add_child(wreck)
		wrecks.append(wreck)
		var fire := Props.flames(self, wreck.position+Vector3.UP*0.26, 2.7, 4.6, 15)
		fire.visibility_range_end = 190.0


func warn(at: Vector3, row: Dictionary, seed_v: int) -> void:
	_db = row.db
	_at = at
	_age = 0.0
	_mark.global_position = at + Vector3.UP*0.06
	_mark.show()
	var direction := Vector3.RIGHT.rotated(Vector3.UP, float(seed_v % 360) * PI/180.0)
	_drift = direction * 0.88
	_flare.show()
	_light.show()
	_process(0.0)
	set_process(true)
	AudioDirector.play_3d("war_flare_pop", _flare.global_position, _db-3.0)
	AudioDirector.play_3d("a1_bomb_whistle", at + Vector3.UP*6.0, _db+2.0)
	var planes: Dictionary = cfg.aircraft.duplicate()
	planes.volume_db = _db
	var length: float = planes.path_m
	var start := at + Vector3.UP * float(row.altitude) - direction * length * 0.5
	if is_instance_valid(flight):
		flight.queue_free()
	flight = SkyFlight.new()
	add_child(flight)
	flight.setup_bombers(planes, start, direction, length, int(row.planes), seed_v)


func _process(delta: float) -> void:
	_age += delta
	var u := clampf(_age / float(cfg.flare_fall_s), 0.0, 1.0)
	_flare.global_position = _at + Vector3.UP * lerpf(cfg.flare_height,8.0,u) + _drift*_age
	_light.global_position = _flare.global_position
	_light.light_energy = (1.0-smoothstep(0.65,1.0,u)) * (2.0+0.2*sin(_age*16.5))
	if _mark.visible:
		_clock.scale = Vector3.ONE * maxf(0.04, 1.0 - _age/float(cfg.warning_s))
	elif _age < cfg.warning_s + 0.18:
		_light.global_position = _at + Vector3.UP*1.4
		_light.light_energy = 6.0
	if u >= 1.0:
		_light.hide()
		_flare.hide()
		_mark.hide()
		set_process(false)


func land(at: Vector3) -> void:
	_mark.hide()
	# Only sparks, a quick earth spurt and a scorch. No blast smoke,
	# sustained hit effects or follow-up damage in the player's sight line.
	AudioDirector.play_3d("war_artillery_near", at + Vector3.UP, _db + 4.0)
	Effects.scorch(at, cfg.radius_m)
	Effects.dirt_burst(at, "earth", 1.6, Vector3.UP, 15)
	BossFx.burst("sparks", at + Vector3.UP*0.35, get_tree(), 0.75, 1.1)
