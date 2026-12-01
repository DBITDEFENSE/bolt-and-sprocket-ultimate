class_name GymTarget
extends Node3D
## UPDATE 25 section 8 (T-357): a firing-lane target of the Gun Feel Gym that shows its hits. The shot ray passes
## through decor volumes (DecorHit), so a target never shields anything behind it; every hit leaves a mark on the
## board, flashes it, and counts (head / body) on its sign. clear_hits() wipes the board (the reset board does).

const GROUP: StringName = &"gym_targets"
const MAX_MARKS: int = 40
const FLASH_S: float = 0.18
const BOARD_COLOR: Color = Color(0.82, 0.8, 0.74)
const FLASH_COLOR: Color = Color(1.0, 0.55, 0.2)
const MARK_COLOR: Color = Color(0.05, 0.05, 0.05)
const MARK_RADIUS: float = 0.035

@export var dist_m: float = 10.0   # literal-ok: the generator sets it per target

var hits: int = 0
var head_hits: int = 0
var last_hit: Vector3 = Vector3.INF
var _marks: Array[MeshInstance3D] = []
var _label: Label3D
var _flash: float = 0.0
var _board_mat: StandardMaterial3D
var _board_base: Color = BOARD_COLOR


func _ready() -> void:
	add_to_group(GROUP)
	_label = get_node_or_null("Sign") as Label3D
	var board: MeshInstance3D = get_node_or_null("Board") as MeshInstance3D
	if board != null:
		_board_mat = board.material_override as StandardMaterial3D
		if _board_mat != null:
			_board_base = _board_mat.albedo_color
	_update_label()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		if _board_mat != null:
			_board_mat.albedo_color = _board_base.lerp(FLASH_COLOR, clampf(_flash / FLASH_S, 0.0, 1.0))


## DecorHit protocol: a bullet went through one of this target's hit volumes.
func on_decor_shot(col: Area3D, at: Vector3, _dir: Vector3) -> void:
	hits += 1
	if String(col.name) == "HeadHit":
		head_hits += 1
	last_hit = at
	_flash = FLASH_S
	var m: MeshInstance3D = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = MARK_RADIUS
	s.height = MARK_RADIUS * 2.0
	m.mesh = s
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = MARK_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	add_child(m)
	m.global_position = at
	_marks.append(m)
	while _marks.size() > MAX_MARKS:
		_marks.pop_front().queue_free()
	_update_label()


func clear_hits() -> void:
	hits = 0
	head_hits = 0
	last_hit = Vector3.INF
	for m: MeshInstance3D in _marks:
		m.queue_free()
	_marks.clear()
	_update_label()


func _update_label() -> void:
	if _label != null:
		_label.text = "%d m\nhits %d  (head %d)" % [roundi(dist_m), hits, head_hits]
