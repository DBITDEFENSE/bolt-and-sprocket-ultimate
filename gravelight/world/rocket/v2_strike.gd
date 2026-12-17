class_name V2Strike
extends Node3D
## UPDATE 27 section 7 (T-367): the STAUB strike's dust cloud (data/gravelight/v2_intercept.json "strike"). When the
## Wiederkehr rocket gets away, a zone lies under a violet-brown dust cloud for the next round: it HIDES (a haze over
## the view of whoever stands in it, a fog volume and drifting dust over the zone) and SLOWS (slow_mult on the speed
## of every player inside). It does no damage at all, so it can never kill nor be the last hit on a player, and it
## ends by itself with the round (RocketLaunch ends it; max_s is the backstop). Every peer builds the same cloud from
## the host's mirrored call; the slowing and the haze are each peer's own players (a client's own body, the host's
## own and its bots).

const SOURCE: StringName = &"v2_dust"

var zone_id: StringName = &""
var rect: Rect2 = Rect2()           # the zone's footprint (x, z), the union of its ZoneVolume boxes
var floor_y: float = 0.0
var age: float = 0.0
var ending: bool = false
var end_age: float = 0.0
var active: bool = false
var cfg: Dictionary = {}
var slowed: Dictionary = {}         # player instance id -> true while the slow is on them
var haze_k: float = 0.0             # the local player's haze, 0..1 (moves at a fixed rate)
var _poll: float = 0.0
var _fog: FogVolume
var _fog_mat: FogMaterial
var _dust: GPUParticles3D
var _layer: CanvasLayer
var _haze: ColorRect


## The zone's footprint and floor from its ZoneVolume boxes; an empty Rect2 when the map has none under that id.
static func zone_rect(tree: SceneTree, id: StringName) -> Rect2:
	var out: Rect2 = Rect2()
	var first: bool = true
	if tree == null:
		return out
	for n: Node in tree.get_nodes_in_group(&"zone_volumes"):
		var zv: ZoneVolume = n as ZoneVolume
		if zv == null or zv.zone_id != id or zv.size.y < 2.0:   # (the little pits under the floor are not the zone)
			continue
		var r: Rect2 = Rect2(zv.global_position.x - zv.size.x * 0.5, zv.global_position.z - zv.size.z * 0.5, zv.size.x, zv.size.z)
		out = r if first else out.merge(r)
		first = false
	return out


static func zone_floor(tree: SceneTree, id: StringName) -> float:
	var y: float = INF
	if tree == null:
		return 0.0
	for n: Node in tree.get_nodes_in_group(&"zone_volumes"):
		var zv: ZoneVolume = n as ZoneVolume
		if zv != null and zv.zone_id == id and zv.size.y >= 2.0:
			y = minf(y, zv.global_position.y)
	return 0.0 if y == INF else y


## Is `p` inside the cloud (the zone's footprint and the cloud's height above its floor)?
func contains(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z)) and p.y >= floor_y - 1.0 and p.y <= floor_y + float(cfg.get("height_m", 14.0))


## 0..1: how thick the cloud is now (fades in, fades out).
func thickness() -> float:
	if not active:
		return 0.0
	var fin: float = clampf(age / maxf(float(cfg.get("fade_in_s", 6.0)), 0.01), 0.0, 1.0)
	if not ending:
		return fin
	return minf(fin, clampf(1.0 - (age - end_age) / maxf(float(cfg.get("fade_out_s", 8.0)), 0.01), 0.0, 1.0))


## Starts the cloud over `id` (every peer). False when the map has no such zone.
func begin(id: StringName) -> bool:
	cfg = V2Schedule.sec("strike")
	zone_id = id
	rect = zone_rect(get_tree(), id)
	if rect.size == Vector2.ZERO:
		return false
	floor_y = zone_floor(get_tree(), id)
	top_level = true
	global_position = Vector3(rect.get_center().x, floor_y, rect.get_center().y)
	age = 0.0
	ending = false
	active = true
	_build_visuals()
	set_process(true)
	return true


## Starts it fading out (the round is over); `at_once` clears it now (the match is over, a test).
func finish(at_once: bool = false) -> void:
	if not active:
		return
	if at_once:
		_clear()
		return
	ending = true
	end_age = age


func _process(delta: float) -> void:
	if not active:
		return
	age += delta
	var k: float = thickness()
	if _fog_mat != null:
		_fog_mat.density = clampf(float(cfg.get("fog_density", 0.02)), 0.0, 0.025) * k
	if _dust != null:
		_dust.amount_ratio = clampf(k, 0.01, 1.0)
	_poll -= delta
	if _poll <= 0.0:
		_poll = float(cfg.get("poll_s", 0.25))
		_apply_slow(k)
	_tick_haze(delta, k)
	if ending and age - end_age >= float(cfg.get("fade_out_s", 8.0)) or age >= float(cfg.get("max_s", 330.0)):
		_clear()


## Every player body on this machine (the local one, the host's bots): slowed while inside a cloud that has begun to
## thicken, released the moment they step out or it ends.
func _apply_slow(k: float) -> void:
	var mult: float = float(cfg.get("slow_mult", 0.82))
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or not (p.is_local or p.is_bot):
			continue
		var id: int = p.get_instance_id()
		if k > 0.0 and p.is_alive() and contains(p.global_position):
			p.set_move_mult(SOURCE, mult)
			slowed[id] = true
		elif slowed.has(id):
			p.set_move_mult(SOURCE, 1.0)
			slowed.erase(id)


## The haze over the local player's view while they stand in the cloud: it comes up and goes at a fixed rate
## (frame-rate independent), scaled by how thick the cloud is.
func _tick_haze(delta: float, k: float) -> void:
	if _haze == null:
		return
	var me: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_local and not p.is_bot:
			me = p
			break
	var inside: bool = me != null and contains(me.global_position + Vector3.UP * 1.5)
	haze_k = move_toward(haze_k, 1.0 if inside else 0.0, delta / 1.5)
	var c: Color = _color("fog_color")
	_haze.color = Color(c.r, c.g, c.b, clampf(float(cfg.get("haze_alpha", 0.12)), 0.0, 0.15) * haze_k * k)


func _color(key: String) -> Color:
	var a: Array = cfg.get(key, [0.66, 0.52, 0.6, 1.0])
	return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 1.0)


func _build_visuals() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var h: float = float(cfg.get("height_m", 14.0))
	_fog = FogVolume.new()
	_fog.name = "Dust"
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog.size = Vector3(rect.size.x, h, rect.size.y)
	_fog_mat = FogMaterial.new()
	var c: Color = _color("fog_color")
	_fog_mat.albedo = c
	_fog_mat.emission = Color(c.r * 0.08, c.g * 0.06, c.b * 0.1)
	_fog_mat.density = 0.0
	_fog_mat.height_falloff = 0.0
	_fog.material = _fog_mat
	add_child(_fog)
	_fog.position = Vector3(0, h * 0.5, 0)
	_dust = _make_dust(h)
	if _dust != null:
		add_child(_dust)
		_dust.position = Vector3(0, h * 0.35, 0)
		Effects.smoke_budget.start(_dust)
	_layer = CanvasLayer.new()
	_layer.layer = 11
	_haze = ColorRect.new()
	_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.color = Color(c.r, c.g, c.b, 0.0)
	_layer.add_child(_haze)
	add_child(_layer)


## Slow billows over the whole footprint (the count follows the area).
func _make_dust(h: float) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "Billows"
	p.amount = clampi(int(rect.get_area() / 100.0), 8, 36)
	p.lifetime = 6.0
	p.local_coords = true
	p.visibility_aabb = AABB(Vector3(-rect.size.x, -4.0, -rect.size.y), Vector3(rect.size.x * 2.0, h * 2.0, rect.size.y * 2.0))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(rect.size.x * 0.5, h * 0.35, rect.size.y * 0.5)
	pm.direction = Vector3(1, 0.1, 0.3)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3.ZERO
	pm.damping_min = 0.2
	pm.damping_max = 0.6
	pm.scale_min = 0.8
	pm.scale_max = 1.4
	pm.scale_curve = Props._curve_tex([[0.0, 0.2], [0.3, 1.0], [1.0, 1.2]])
	var c: Color = _color("fog_color")
	pm.color_ramp = Props._ramp_tex([[0.0, Color(c.r, c.g, c.b, 0.0)], [0.2, Color(c.r, c.g, c.b, 0.13)], [0.8, Color(c.r, c.g, c.b, 0.1)], [1.0, Color(c.r, c.g, c.b, 0.0)]])
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(10, 10)
	q.material = Props._particle_mat(Color(0, 0, 0), Color(0, 0, 0), 0.0, false)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _clear() -> void:
	active = false
	for n: Node in get_tree().get_nodes_in_group(&"players") if is_inside_tree() else []:
		var p: Player = n as Player
		if p != null and slowed.has(p.get_instance_id()):
			p.set_move_mult(SOURCE, 1.0)
	slowed.clear()
	for c: Node in get_children():
		c.queue_free()
	_fog = null
	_fog_mat = null
	_dust = null
	_layer = null
	_haze = null
	haze_k = 0.0
	set_process(false)


func _exit_tree() -> void:
	if active:
		for n: Node in get_tree().get_nodes_in_group(&"players") if get_tree() != null else []:
			var p: Player = n as Player
			if p != null and slowed.has(p.get_instance_id()):
				p.set_move_mult(SOURCE, 1.0)
