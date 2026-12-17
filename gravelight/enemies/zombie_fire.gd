class_name ZombieFire
extends Node3D
## T-320 (the owner: "the flamethrower sucks make it better and actully light the zombies on fire"). The flames on a
## burning zombie: before, Zombie.ignite only built up a char tint and spat blood, so nothing looked on fire. One node
## per zombie body, made the first time it burns and kept with the pooled body: flames up the legs, torso and head (the
## fire zombie's Props.flames), embers and a little smoke, a flickering light (at most LIGHT_CAP lit at once: unshadowed,
## but every light costs on Map 0, see the omni-shadow notes) and a crackle when it catches. Runs on the host and on
## co-op clients alike (Zombie._tick_fire_fx: the host's burn, a client's ZF_BURN snapshot bit or its own ignite).
## Headless builds the node without particles, so tests can still read is_on().

const LIGHT_CAP: int = 4

static var lit: int = 0          # lights burning right now (all bodies)
static var catches: int = 0      # times a body caught fire (tests, smokes)

var _on: bool = false
var _flames: Array[GPUParticles3D] = []
var _light: OmniLight3D
var _has_light: bool = false
var _low: bool = false           # crawler: the flames sit low
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func for_zombie(z: Node3D) -> ZombieFire:
	var f: ZombieFire = z.get_node_or_null("ZombieFire") as ZombieFire
	if f == null:
		f = ZombieFire.new()
		f.name = "ZombieFire"
		z.add_child(f)
	return f


func _ready() -> void:
	_rng.randomize()
	if DisplayServer.get_name() == "headless":
		return
	_flames.append(Props.flames(self, Vector3(0, 1.05, 0), 0.6, 1.0, 26))
	_flames.append(Props.flames(self, Vector3(0, 0.45, 0), 0.5, 0.7, 16))
	_flames.append(Props.flames(self, Vector3(0, 1.55, 0), 0.35, 0.8, 12))
	Props.embers(self, Vector3(0, 1.4, 0), 0.35, 14)
	Props.smoke(self, Vector3(0, 1.9, 0), 0.18, 1.0, 6, false)
	for c: Node in get_children():
		if c is GPUParticles3D:
			(c as GPUParticles3D).emitting = false


func is_on() -> bool:
	return _on


## Burning or not; `low` puts the flames at a crawler's height.
func set_on(on: bool, low: bool = false) -> void:
	if low != _low and not _flames.is_empty():
		_low = low
		var ys: Array = [0.35, 0.15, 0.5] if low else [1.05, 0.45, 1.55]
		for i: int in _flames.size():
			_flames[i].position.y = float(ys[i])
	if on == _on:
		return
	_on = on
	for c: Node in get_children():
		if c is GPUParticles3D and c.name == &"Smoke":
			if on:
				Effects.smoke_budget.start(c)
			else:
				Effects.smoke_budget.stop(c)
		elif c is GPUParticles3D:
			(c as GPUParticles3D).emitting = on
	if on:
		catches += 1
		if DisplayServer.get_name() != "headless" and AudioDirector.has_sound("fire_crackle"):
			AudioDirector.play_3d("fire_crackle", global_position + Vector3.UP * 1.2, -4.0, 0.1)
		if lit < LIGHT_CAP:
			lit += 1
			_has_light = true
			if _light == null:
				_light = OmniLight3D.new()
				_light.light_color = Color(1.0, 0.5, 0.18)
				_light.omni_range = 4.5
				_light.shadow_enabled = false
				add_child(_light)
			_light.position = Vector3(0, 0.6 if _low else 1.3, 0)
			_light.visible = true
	else:
		_drop_light()


func _drop_light() -> void:
	if _has_light:
		_has_light = false
		lit = maxi(0, lit - 1)
	if _light != null:
		_light.visible = false


func _process(_delta: float) -> void:
	if _has_light and _light != null:
		_light.light_energy = _rng.randf_range(1.4, 2.3)


func _exit_tree() -> void:
	_drop_light()
	_on = false
