class_name FirePatch
extends Node3D
## A patch of burning ground left by a fire zombie's burst (T-249; sherman.json "fire_zombie": patch_radius,
## patch_seconds, patch_player_dps, patch_zombie_burn_frac). Low flames, a scorch, a light. On the host it hurts a player
## standing in it (twice a second) and sets the dead walking through it alight (Zombie.ignite). It dies down at the end.

var radius: float = 2.2
var seconds: float = 7.0
var player_dps: float = 16.0
var burn_frac: float = 0.02
var host: bool = true
var _t: float = 0.0
var _tick: float = 0.0
var _light: OmniLight3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _pooled := false
var _active := false
var _smoke: GPUParticles3D
var _flames: Array[GPUParticles3D] = []
static var live: int = 0
static var player_ticks: int = 0


## Cold particle variants are expensive even with a warm blast pool.
## Keep a few fields asleep on this map. A rare overflow still deals damage.
static func prepare(map: Node, warm: RenderWarm, count: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in count:
		var f := FirePatch.new()
		f._pooled = true
		map.add_child(f)
	for kind in ["embers", "sparks", "smoke"]:
		var sample := BossFx.emitter(kind, warm, Vector3.ZERO, 1.6 if kind != "sparks" else 1.2)
		sample.amount = 1
		sample.local_coords = true
		sample.scale = Vector3.ONE * RenderWarm.SCALE
		sample.emitting = true


static func spawn(tree: SceneTree, at: Vector3, c: Dictionary, is_host: bool) -> FirePatch:
	if tree == null or tree.current_scene == null:
		return null
	var f: FirePatch
	for node in tree.get_nodes_in_group(&"fire_patch_pool"):
		if node is FirePatch and not node._active and tree.current_scene.is_ancestor_of(node):
			f = node
			break
	if f == null:
		f = FirePatch.new()
		f.name = "FirePatch"
		tree.current_scene.add_child(f)
	f.radius = float(c.get("patch_radius", 2.2))
	f.seconds = float(c.get("patch_seconds", 7.0))
	f.player_dps = float(c.get("patch_player_dps", 16.0))
	f.burn_frac = float(c.get("patch_zombie_burn_frac", 0.02))
	f.host = is_host
	f.global_position = Vector3(at.x, at.y - 0.35, at.z)
	f._light.omni_range = f.radius * 3.0
	f._t = 0.0
	f._tick = 0.0
	f._active = true
	live += 1
	f.show()
	f.set_physics_process(true)
	Effects.scorch(f.global_position + Vector3.UP * 0.05, f.radius)
	for flame in f._flames:
		flame.scale = Vector3.ONE * (f.radius / 2.2)
		flame.restart()
		flame.emitting = true
	if f._smoke != null:
		Effects.smoke_budget.start(f._smoke, true)
	return f


func _ready() -> void:
	if _pooled:
		add_to_group(&"fire_patch_pool")
	hide()
	set_physics_process(false)
	_rng.randomize()
	if DisplayServer.get_name() != "headless":
		# Two overlapping strips cover the damaging area, with one shared plume.
		for i in 2:
			var fire := Props.flames(self, Vector3.ZERO, radius * 1.4, 0.65, 16)
			fire.rotation.y = i * PI * 0.5
			fire.emitting = false
			_flames.append(fire)
		_smoke = Props.smoke(self, Vector3(0, 0.6, 0), radius * 0.3, 1.0, 8, false)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.8, 0)
	_light.light_color = Color(1.0, 0.5, 0.16)
	_light.light_energy = 2.0
	_light.omni_range = radius * 3.0
	_light.shadow_enabled = false
	add_child(_light)


func _exit_tree() -> void:
	if _active:
		live = maxi(0, live - 1)


func _retire() -> void:
	_active = false
	live = maxi(0, live - 1)
	for flame in _flames:
		flame.emitting = false
	if _smoke != null:
		Effects.smoke_budget.stop(_smoke)
	hide()
	set_physics_process(false)
	if not _pooled:
		queue_free()


## True when `p` stands in a patch of radius `r` at `c` (flat, within 1.5 m of its height).
static func inside(c: Vector3, p: Vector3, r: float) -> bool:
	return Vector2(p.x - c.x, p.z - c.z).length() <= r and absf(p.y - c.y) <= 1.5


func _physics_process(delta: float) -> void:
	_t += delta
	var fade: float = clampf((seconds - _t) / 1.5, 0.0, 1.0)
	if _light != null:
		_light.light_energy = _rng.randf_range(1.5, 2.4) * fade
	if _t >= seconds:
		_retire()
		return
	if not host:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_alive() and inside(global_position, p.global_position, radius):
			p.take_hit(player_dps * 0.5, null)
			player_ticks += 1
	var dir: ZombieDirector = get_tree().get_first_node_in_group(&"director") as ZombieDirector
	if dir == null:
		return
	var dps: float = float(RoundManager.current_health()) * burn_frac
	for z: Zombie in dir.active_zombies():
		if z.is_active() and not z.is_burning() and inside(global_position, z.global_position, radius):
			z.ignite(dps, 3.0, 0)
