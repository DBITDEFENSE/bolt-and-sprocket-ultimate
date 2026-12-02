class_name TotenvogelFx
extends Node3D
## UPDATE 27 section 9 (T-369): what the airship's attacks look like (TotenvogelAttacks' tells and hits), every peer.
## Built once when the ship comes and pooled: the turret lamps (a cone from each turret, swung onto the jet it is
## after and narrowing over the tell), the flak puffs (a pool of dark blooms with a short flash at the burst), the
## broadside's running lamps, the vent's glow and its dust curtain, the bay doors' red glow, the crew's canopies,
## the burning ribs. No light casts a shadow; nothing here is allocated per attack except the canopies and the ribs
## (a handful, freed when they land or burn out).

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const PUFFS: int = 40
const LAMP_LEN_M: float = 420.0

var attacks: Node3D = null              # TotenvogelAttacks
var _c: Dictionary = {}
var _lamps: Dictionary = {}             # turret slot -> {mi, pid, t, dur}
var _puffs: Array = []                  # {mi, mat, t, warn, r, flash}
var _puff_next: int = 0
var _side: Array = []                   # the broadside lamps (MeshInstance3D)
var _side_t: float = -1.0
var _side_dur: float = 1.5
var _side_sign: int = 1
var _vent: MeshInstance3D = null
var _vent_t: float = -1.0
var _bay: MeshInstance3D = null
var _bay_t: float = -1.0
var _curtains: Array = []               # {mi, mat, t, dur}
var _drops: Array = []                  # {node, from, to, t, dur}
var _ribs: Array = []                   # {node, piece}
var _lamp_mat: StandardMaterial3D = null
var _glow_mat: StandardMaterial3D = null
var _bay_mat: StandardMaterial3D = null
var _vent_mat: StandardMaterial3D = null
var _canopy_mat: StandardMaterial3D = null
var _rib_mat: StandardMaterial3D = null
var _t: float = 0.0


func _ready() -> void:
	_c = R.cfg()
	var m: Dictionary = R.sec("model", _c)
	_lamp_mat = _unshaded(_col(m.get("lamp_color", [1.0, 0.85, 0.55]), 0.16), true)
	_glow_mat = _unshaded(_col(m.get("lamp_color", [1.0, 0.85, 0.55]), 1.0), false)
	_bay_mat = _unshaded(_col(m.get("bay_glow", [1.0, 0.12, 0.08]), 1.0), false)
	_vent_mat = _unshaded(_col(m.get("vent_glow", [0.85, 0.85, 0.75]), 1.0), false)
	_canopy_mat = StandardMaterial3D.new()
	_canopy_mat.albedo_color = Color(0.78, 0.74, 0.64)
	_canopy_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rib_mat = StandardMaterial3D.new()
	_rib_mat.albedo_color = Color(0.12, 0.1, 0.08)
	_rib_mat.emission_enabled = true
	_rib_mat.emission = _col(m.get("glow_color", [1.0, 0.45, 0.15]), 1.0)
	_rib_mat.emission_energy_multiplier = 1.4
	for i: int in PUFFS:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		mi.mesh = q
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = Color(0.09, 0.08, 0.08, 0.0)
		mat.albedo_texture = _puff_tex()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true
		add_child(mi)
		_puffs.append({"mi": mi, "mat": mat, "t": -1.0, "warn": 0.5, "r": 10.0})


static func _col(a: Variant, alpha: float) -> Color:
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]), alpha)
	return Color(1, 1, 1, alpha)


static func _unshaded(c: Color, additive: bool) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = false
	return m


static var _tex: GradientTexture2D = null


## A soft round puff (a radial gradient, built once).
static func _puff_tex() -> GradientTexture2D:
	if _tex != null:
		return _tex
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.75))
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 64
	_tex.height = 64
	return _tex


func _ship() -> Node3D:
	return attacks.get(&"ship") as Node3D if attacks != null else null


func _part(slot: int) -> Node3D:
	var s: Node3D = _ship()
	if s == null:
		return null
	var parts: Array = s.get(&"parts")
	return parts[slot] as Node3D if slot >= 0 and slot < parts.size() else null


func _jet_pos(pid: int) -> Vector3:
	var hub: JetHub = JetHub.find(get_tree())
	if hub == null or not hub.flights.has(pid) or not is_instance_valid(hub.flights[pid]):
		return Vector3.INF
	var n: Node = hub.flights[pid]
	if n is JetFlight:
		return (n as JetFlight).s.pos
	return (n as Node3D).global_position


# ================================================================== the tells

func lamp_on(slot: int, pid: int, dur: float) -> void:
	var p: Node3D = _part(slot)
	if p == null:
		return
	var l: Dictionary = _lamps.get(slot, {})
	if l.is_empty():
		var mi: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = 1.0
		cm.height = 1.0
		cm.radial_segments = 12
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		mi.mesh = cm
		mi.material_override = _lamp_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		add_child(mi)
		var bulb: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.9
		sm.height = 1.8
		bulb.mesh = sm
		bulb.material_override = _glow_mat
		bulb.top_level = true
		add_child(bulb)
		l = {"mi": mi, "bulb": bulb}
		_lamps[slot] = l
	l["pid"] = pid
	l["t"] = 0.0
	l["dur"] = dur
	(l["mi"] as Node3D).visible = true
	(l["bulb"] as Node3D).visible = true


func side_lamps(side: int, dur: float) -> void:
	var s: Node3D = _ship()
	if s == null:
		return
	if _side.is_empty():
		for i: int in 10:
			var mi: MeshInstance3D = MeshInstance3D.new()
			var sm: SphereMesh = SphereMesh.new()
			sm.radius = 1.2
			sm.height = 2.4
			mi.mesh = sm
			mi.material_override = _glow_mat
			mi.visible = false
			s.add_child(mi)
			_side.append(mi)
	_side_sign = side
	_side_t = 0.0
	_side_dur = dur
	var r: float = R.f("ship", "radius_m", 13.5)
	var half: float = R.f("ship", "length_m", 170.0) * 0.4
	for i: int in _side.size():
		var mi: MeshInstance3D = _side[i]
		var z: float = lerpf(-half, half, float(i) / float(_side.size() - 1))
		mi.position = Vector3(float(side) * (r + 0.4), -2.0, z)
		mi.visible = false


func vent_glow(dur: float) -> void:
	var s: Node3D = _ship()
	if s == null:
		return
	if _vent == null:
		_vent = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(10.0, 1.0, 14.0)
		_vent.mesh = bm
		_vent.material_override = _vent_mat
		_vent.position = Vector3(0.0, R.f("ship", "vent_y", -9.0) - 1.0, R.f("ship", "vent_z", 72.0) - 8.0)
		s.add_child(_vent)
	_vent.visible = true
	_vent_t = dur


func bay_glow(dur: float) -> void:
	var s: Node3D = _ship()
	if s == null:
		return
	if _bay == null:
		var bz: Array = R.sec("ship", _c).get("bay_z", [-14.0, 10.0])
		_bay = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(7.0, 0.6, absf(float(bz[1]) - float(bz[0])))
		_bay.mesh = bm
		_bay.material_override = _bay_mat
		_bay.position = Vector3(0.0, R.f("ship", "bay_y", -13.0) - 0.2, (float(bz[0]) + float(bz[1])) * 0.5)
		s.add_child(_bay)
	_bay.visible = true
	_bay_t = dur


# ================================================================== the hits

func puff(at: Vector3, radius: float, warn: float) -> void:
	var p: Dictionary = _puffs[_puff_next]
	_puff_next = (_puff_next + 1) % _puffs.size()
	p["t"] = 0.0
	p["warn"] = maxf(0.05, warn)
	p["r"] = radius
	var mi: MeshInstance3D = p["mi"]
	mi.global_position = at
	mi.scale = Vector3.ONE * 0.1
	mi.visible = true


func curtain(xf: Transform3D, size: Vector3, dur: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.52, 0.46, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_transform = xf
	_curtains.append({"mi": mi, "mat": mat, "t": 0.0, "dur": dur})


func canopies(from: Vector3, to: PackedVector3Array, times: PackedFloat32Array) -> void:
	for i: int in mini(to.size(), times.size()):
		var n: Node3D = Node3D.new()
		var can: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 3.2
		sm.height = 3.2
		sm.is_hemisphere = true
		can.mesh = sm
		can.material_override = _canopy_mat
		can.position = Vector3(0.0, 6.0, 0.0)
		n.add_child(can)
		var body: MeshInstance3D = MeshInstance3D.new()
		var cap: CapsuleMesh = CapsuleMesh.new()
		cap.radius = 0.3
		cap.height = 1.7
		body.mesh = cap
		body.material_override = _rib_mat
		n.add_child(body)
		n.top_level = true
		add_child(n)
		n.global_position = from
		_drops.append({"node": n, "from": from + Vector3(float(i) * 1.5 - 3.0, 0.0, 0.0), "to": to[i], "t": 0.0, "dur": maxf(1.0, times[i])})


func debris_piece(piece: Dictionary) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 9.0)
	mi.mesh = bm
	mi.material_override = _rib_mat
	mi.top_level = true
	add_child(mi)
	mi.global_position = piece["p0"]
	_ribs.append({"node": mi, "piece": piece, "spin": Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))})


# ================================================================== the clock

func _process(delta: float) -> void:
	_t += delta
	var fc: Dictionary = R.sec("attacks", _c).get("flak", {})
	var from_deg: float = float(fc.get("beam_narrow_from_deg", 14.0))
	var to_deg: float = float(fc.get("beam_narrow_to_deg", 3.0))
	for slot: Variant in _lamps.keys():
		var l: Dictionary = _lamps[slot]
		if not (l["mi"] as Node3D).visible:
			continue
		l["t"] = float(l["t"]) + delta
		var p: Node3D = _part(int(slot))
		var jp: Vector3 = _jet_pos(int(l["pid"]))
		var dead: bool = p == null or bool(p.get(&"dead"))
		if dead or not jp.is_finite() or float(l["t"]) > float(l["dur"]) + 0.6:
			(l["mi"] as Node3D).visible = false
			(l["bulb"] as Node3D).visible = false
			continue
		var k: float = clampf(float(l["t"]) / maxf(0.1, float(l["dur"])), 0.0, 1.0)
		var ang: float = deg_to_rad(lerpf(from_deg, to_deg, k))
		var o: Vector3 = p.global_position
		var dir: Vector3 = (jp - o)
		var len: float = minf(dir.length(), LAMP_LEN_M)
		dir = dir.normalized()
		var mi: MeshInstance3D = l["mi"]
		var b: Basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		# the cylinder's axis is +Y: lay it along the beam, its wide end at the jet
		b = b * Basis(Vector3.RIGHT, -PI * 0.5)
		var wide: float = tan(ang) * len
		mi.global_transform = Transform3D(b.scaled_local(Vector3(wide, len, wide)), o + dir * len * 0.5)
		(l["bulb"] as Node3D).global_position = o + dir * 1.2
	for p: Dictionary in _puffs:
		if float(p["t"]) < 0.0:
			continue
		p["t"] = float(p["t"]) + delta
		var tt: float = float(p["t"])
		var warn: float = float(p["warn"])
		var r: float = float(p["r"])
		var mi: MeshInstance3D = p["mi"]
		var mat: StandardMaterial3D = p["mat"]
		var life: float = warn + 2.6
		if tt >= life:
			p["t"] = -1.0
			mi.visible = false
			continue
		if tt < warn:
			# the bloom before it hurts: dark, growing
			mi.scale = Vector3.ONE * lerpf(r * 0.3, r * 1.1, tt / warn)
			mat.albedo_color = Color(0.09, 0.08, 0.08, 0.85)
		elif tt < warn + 0.12:
			# the burst: a flash
			mi.scale = Vector3.ONE * r * 1.6
			mat.albedo_color = Color(1.0, 0.62, 0.25, 0.95)
		else:
			var k2: float = (tt - warn) / 2.6
			mi.scale = Vector3.ONE * r * lerpf(1.6, 2.6, k2)
			mat.albedo_color = Color(0.1, 0.09, 0.09, 0.85 * (1.0 - k2))
	if _side_t >= 0.0:
		_side_t += delta
		var n: int = _side.size()
		for i: int in n:
			var on_at: float = _side_dur * float(i) / float(n)
			(_side[i] as Node3D).visible = _side_t >= on_at and _side_t < _side_dur + 1.0
		if _side_t > _side_dur + 1.0:
			_side_t = -1.0
	if _vent_t > -1.0:
		_vent_t -= delta
		if _vent != null:
			_vent.visible = _vent_t > 0.0 and fmod(_t, 0.4) < 0.28
		if _vent_t <= 0.0:
			_vent_t = -1.0
			if _vent != null:
				_vent.visible = false
	if _bay_t > -1.0:
		_bay_t -= delta
		if _bay != null:
			_bay.visible = _bay_t > 0.0
		if _bay_t <= 0.0:
			_bay_t = -1.0
	for c: Dictionary in _curtains.duplicate():
		c["t"] = float(c["t"]) + delta
		var k3: float = float(c["t"]) / maxf(0.1, float(c["dur"]))
		var a: float = 0.32 * clampf(float(c["t"]) / 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, k3))
		(c["mat"] as StandardMaterial3D).albedo_color.a = a
		if k3 >= 1.0:
			(c["mi"] as Node).queue_free()
			_curtains.erase(c)
	for d: Dictionary in _drops.duplicate():
		d["t"] = float(d["t"]) + delta
		var k4: float = clampf(float(d["t"]) / float(d["dur"]), 0.0, 1.0)
		var n4: Node3D = d["node"]
		if not is_instance_valid(n4):
			_drops.erase(d)
			continue
		n4.global_position = (d["from"] as Vector3).lerp(d["to"], k4) + Vector3(sin(_t * 0.7 + k4 * 6.0) * 2.0, 0.0, 0.0) * (1.0 - k4)
		if k4 >= 1.0:
			n4.queue_free()
			_drops.erase(d)
	var g: float = float((R.sec("attacks", _c).get("debris", {}) as Dictionary).get("gravity", 9.8))
	var life2: float = float((R.sec("attacks", _c).get("debris", {}) as Dictionary).get("life_s", 12.0))
	var now: float = float(attacks.get(&"t")) if attacks != null else 0.0
	for r2: Dictionary in _ribs.duplicate():
		var nd: Node3D = r2["node"]
		var pc: Dictionary = r2["piece"]
		if not is_instance_valid(nd) or now - float(pc["t0"]) > life2:
			if is_instance_valid(nd):
				nd.queue_free()
			_ribs.erase(r2)
			continue
		nd.global_position = TotenvogelAttacks.debris_at(pc, now, g)
		nd.rotation += (r2["spin"] as Vector3) * delta
