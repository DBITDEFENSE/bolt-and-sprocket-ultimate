class_name GunBlood
extends Node
## T-386: blood on the weapon in the player's own hands (docs/u28/t386_gore.md; data vfx.json gore.weapon). A child
## of the local player's WeaponHolder (never a teammate's mirror, never a bot): close kills, melee and takedowns put
## blood on the gun and the melee weapon, more with each; it wears off with time, each shot takes a little off, a
## reload wipes some of it, and it dries from a wet red to a brown crust. The hands get their share through
## GoreFx.hands (the arms shader's gl_hand_blood). Third person and teammates' views stay clean.
##
## How it is drawn: one overlay material per slot (the gun, the melee weapon), gun_blood.gdshader, set as
## material_overlay on every mesh of the viewmodel's gun or melee model (WeaponHolder calls dress() after it builds
## one), so no gun is done by hand. The overlay is on the meshes only while there is blood to show (gore.weapon.min):
## a clean weapon costs nothing. The first viewmodel build draws it invisibly for a few frames (warm_frames) so its
## shader compiles while the map loads, not at the first close kill.
##
## Frame-rate independent: an amount is kept as (value, time) and read as value * exp(-(now - time) / wear_seconds);
## dryness is (now - the last fresh blood) / dry_seconds. Every event rebases the pair. Blood is kept per weapon (the
## gun's id, the melee weapon's id), so a gun put away keeps its blood and wears it off meanwhile.
## The Gore setting gates it: only "full" bleeds (GoreFx.enabled()); switched off, it is wiped at once.

const SHADER: String = "res://gravelight/world/vfx/gun_blood.gdshader"
enum { GUN, MELEE, SLOTS }

var cfg: Dictionary = {}
var mats: Array[ShaderMaterial] = []
## Events seen (tests, the dev overlay).
var stats: Dictionary = {"close_kills": 0, "melee": 0, "takedowns": 0, "shots": 0, "reloads": 0}

var _now: float = 0.0
var _blood: Dictionary = {}                 # weapon key (StringName) -> PackedFloat32Array [value, at, fresh_at]
var _key: Array[StringName] = [&"", &""]    # the key on each slot
var _meshes: Array = [[], []]               # GeometryInstance3D per slot
var _on: PackedByteArray = PackedByteArray([0, 0])
var _warm_left: int = 0
var _warmed: bool = false
var _wear: float = 90.0
var _dry_s: float = 45.0
var _min: float = 0.02
var _eye_k: float = 1.0


func setup(c: Dictionary) -> void:
	cfg = c
	_wear = maxf(1.0, float(c.get("wear_seconds", 90.0)))
	_dry_s = maxf(0.1, float(c.get("dry_seconds", 45.0)))
	_min = float(c.get("min", 0.02))
	var sh: Shader = load(SHADER) as Shader
	for i: int in SLOTS:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("wet_color", _col(c.get("wet", [0.24, 0.012, 0.014])))
		m.set_shader_parameter("dry_color", _col(c.get("dry", [0.09, 0.03, 0.02])))
		for k: String in ["cover", "scale", "near_m", "far_m", "clear_radius", "clear_soft"]:
			if c.has(k):
				m.set_shader_parameter(k, float(c[k]))
		m.set_shader_parameter("amount", 0.0)
		mats.append(m)
	set_process(false)


static func _col(v: Variant) -> Color:
	var a: Array = v if v is Array and (v as Array).size() >= 3 else [0.3, 0.02, 0.02]
	return Color(float(a[0]), float(a[1]), float(a[2]))


## The weapon meshes under `root` now carry slot `slot` (GUN or MELEE) for weapon `key`. Called after every rebuild.
## The viewmodel rig is shrunk toward the eye (WeaponHolder VM_COMPRESS, D-062): the shader's eye distances and
## spatter size are in real-gun metres, so it is told the factor (1 / compress) to undo it.
func set_eye_scale(k: float) -> void:
	k = maxf(0.01, k)
	if is_equal_approx(k, _eye_k):
		return   # called every frame by the rig: only a change reaches the materials
	_eye_k = k
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("eye_scale", k)


func dress(root: Node, key: StringName, slot: int) -> void:
	if slot < 0 or slot >= SLOTS:
		return
	if _on[slot] == 1:
		_attach(slot, false)   # whatever still carries the old weapon's overlay lets go of it
	var list: Array = []
	if root != null:
		if root is GeometryInstance3D:
			list.append(root)
		for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
			if n is MeshInstance3D or n is MultiMeshInstance3D:
				list.append(n)
	_meshes[slot] = list
	_key[slot] = key
	_on[slot] = 0
	if not _warmed and not list.is_empty():
		_warmed = true
		_warm_left = maxi(0, int(cfg.get("warm_frames", 3)))
		if _warm_left > 0:
			mats[slot].set_shader_parameter("amount", 0.0)
			_attach(slot, true)
			set_process(true)
			return
	_refresh(slot)


## The blood on weapon `key` now (0..1).
func amount_of(key: StringName) -> float:
	var b: Variant = _blood.get(key)
	if b == null:
		return 0.0
	var r: PackedFloat32Array = b
	return r[0] * exp(-(_now - r[1]) / _wear)


func amount(slot: int) -> float:
	return amount_of(_key[slot])


## 0 fresh .. 1 dried, for weapon `key`.
func dryness_of(key: StringName) -> float:
	var b: Variant = _blood.get(key)
	if b == null:
		return 1.0
	return clampf((_now - (b as PackedFloat32Array)[2]) / _dry_s, 0.0, 1.0)


## True while slot `slot`'s meshes carry the overlay (tests: no cost when clean).
func shown(slot: int) -> bool:
	return _on[slot] == 1


func _store(key: StringName, value: float, fresh: bool) -> void:
	if key == &"":
		return
	var old: Variant = _blood.get(key)
	var fresh_at: float = _now if fresh or old == null else (old as PackedFloat32Array)[2]
	if value <= 0.0005 and not fresh:
		_blood.erase(key)
		return
	_blood[key] = PackedFloat32Array([clampf(value, 0.0, 1.0), _now, fresh_at])


func _add(slot: int, a: float) -> void:
	if a <= 0.0 or not GoreFx.enabled():
		return
	_store(_key[slot], amount(slot) + a, true)
	set_process(true)
	_refresh(slot)


## A kill at `pos` by the gun in hand, seen from `eye`: within close_m it splashes the gun and the hands.
func kill_at(pos: Vector3, eye: Vector3) -> void:
	var close_m: float = float(cfg.get("close_m", 2.2))
	var d: float = eye.distance_to(pos)
	if d > close_m:
		return
	stats["close_kills"] = int(stats["close_kills"]) + 1
	var k: float = lerpf(1.0, float(cfg.get("close_k_far", 0.45)), clampf(d / maxf(0.01, close_m), 0.0, 1.0))
	var a: float = float(cfg.get("per_close_kill", 0.34)) * k
	_add(GUN, a)
	_hands(a)


## A melee hit (the melee weapon in hand); `killed`: it was the killing blow.
func melee(killed: bool) -> void:
	stats["melee"] = int(stats["melee"]) + 1
	var a: float = float(cfg.get("per_melee_kill" if killed else "per_melee_hit", 0.3 if killed else 0.12))
	_add(MELEE, a)
	_hands(a)


## A takedown's final blow: the gun and the melee weapon both.
func takedown() -> void:
	stats["takedowns"] = int(stats["takedowns"]) + 1
	var a: float = float(cfg.get("per_takedown", 0.4))
	_add(GUN, a)
	_add(MELEE, a)
	_hands(a)


func _hands(a: float) -> void:
	if Effects.gore != null:
		Effects.gore.hands(a * float(cfg.get("hands", 0.6)))


## The gun in hand fired: a little shakes off.
func fired() -> void:
	var a: float = amount(GUN)
	if a <= 0.0:
		return
	stats["shots"] = int(stats["shots"]) + 1
	_store(_key[GUN], a - float(cfg.get("per_shot", 0.012)), false)
	_refresh(GUN)


## A reload started: the hands wipe some of it off.
func reload() -> void:
	var a: float = amount(GUN)
	if a <= 0.0:
		return
	stats["reloads"] = int(stats["reloads"]) + 1
	_store(_key[GUN], a * float(cfg.get("reload_keep", 0.55)), false)
	_refresh(GUN)


## T-391: forgets the blood of every weapon not in `keys` (WeaponHolder passes the weapons still held at each
## rebuild of the gun in hand: blood is kept per weapon id, so a gun that is given up must take its entry along).
func keep_only(keys: Array[StringName]) -> void:
	for k: Variant in _blood.keys():
		if not keys.has(k):
			_blood.erase(k)


## A new match: every weapon clean.
func clear() -> void:
	_blood.clear()
	for i: int in SLOTS:
		_refresh(i)


## Advances the wear clock by `dt` (the frame's delta; tests call it with any step).
func advance(dt: float) -> void:
	_now += dt
	if _warm_left > 0:
		_warm_left -= 1
		if _warm_left == 0:
			for i: int in SLOTS:
				_refresh(i)
	if not GoreFx.enabled() and not _blood.is_empty():
		clear()
	var any: bool = _warm_left > 0
	for i: int in SLOTS:
		if _on[i] == 1:
			_refresh(i)
			any = any or _on[i] == 1
	if not any and _blood.is_empty():
		set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Shows slot `slot`'s blood on its meshes (the overlay on, its numbers set), or takes the overlay off when clean.
func _refresh(slot: int) -> void:
	if _warm_left > 0:
		return
	var a: float = amount(slot)
	var want: bool = a >= _min and GoreFx.enabled()
	if want:
		mats[slot].set_shader_parameter("amount", a)
		mats[slot].set_shader_parameter("dry", dryness_of(_key[slot]))
	if want != (_on[slot] == 1):
		_attach(slot, want)


func _attach(slot: int, on: bool) -> void:
	_on[slot] = 1 if on else 0
	var m: Material = mats[slot] if on else null
	for g: Variant in _meshes[slot]:
		if is_instance_valid(g):
			(g as GeometryInstance3D).material_overlay = m
