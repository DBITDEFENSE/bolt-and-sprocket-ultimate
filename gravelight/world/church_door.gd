extends Node3D
## T-411: the church's drawn doors on Map 0 (gen_map00_church.gd), swung by their GateDoor (swing_node), as the inn's
## front door is: the bought door's own collider fills the doorway until it is bought, this node only draws and swings.
##   style "oak":    the south porch door, two heavy oak leaves with an arched head panel, iron strap hinges with
##                   fleur-de-lis ends, studs and a ring pull.
##   style "grille": the crypt stair's wrought-iron gate, two barred leaves with a scroll top and a padlock.
## Origin: the sill's centre on the wall's middle plane; local +X along the wall, local +Z the side the leaves swing to
## (the GateDoor's swing_out picks the sign). Our own geometry; no text, no emblems.

@export var width: float = 1.8
@export var height: float = 2.6
@export var style: StringName = &"oak"

var is_open: bool = false
var held_open: bool = false
var _hinges: Array[Node3D] = []
var _tween: Tween


func _ready() -> void:
	var lw: float = width * 0.5 - 0.02
	for i: int in 2:
		var h: Node3D = Node3D.new()
		h.name = "Hinge%d" % i
		var sgn: float = -1.0 if i == 0 else 1.0
		h.position = Vector3(sgn * (width * 0.5 - 0.01), 0, 0)
		add_child(h)
		_hinges.append(h)
		var d: float = -sgn   # toward the middle of the opening
		if style == &"grille":
			_grille_leaf(h, lw, d, i)
		else:
			_oak_leaf(h, lw, d, i)
		# All the fittings on a leaf share its pivot. Batch per material so
		# both sets of doors can swing without drawing every stud separately.
		Props.bake(h)
		for part: Node in h.get_children():
			part.set_meta("keep", true)


func _oak_leaf(h: Node3D, lw: float, d: float, i: int) -> void:
	var t: float = 0.09
	var top: float = height - 0.02
	# vertical boards with a dark joint between each (drawn as slightly proud planks)
	var n: int = 6
	for k: int in n:
		var x0: float = lw * float(k) / float(n)
		var x1: float = lw * float(k + 1) / float(n) - 0.012
		_block(h, Vector3(d * x0, 0.01, -t * 0.5), Vector3(d * x1, top, t * 0.5), "board_wood_v")
	# Raised panels framed by dark stiles, with a brass lozenge in the top rail.
	for x: float in [0.075, lw - 0.075]:
		_block(h, Vector3(d * x - 0.04, 0.04, -0.062), Vector3(d * x + 0.04, top, -0.043), "walnut")
	for y: float in [0.1, top - 0.1]:
		_block(h, Vector3(d * 0.11, y - 0.045, -0.061), Vector3(d * (lw - 0.11), y + 0.045, -0.043), "walnut")
	var inset := Vector3(d * lw * 0.5, 1.78, -0.056)
	Props.obox(h, inset, Vector3(0.41, 0.41, 0.023), "walnut", Vector3(0, 0, 45))
	Props.obox(h, inset + Vector3.FORWARD * 0.02, Vector3(0.29, 0.29, 0.02), "board_wood_v2", Vector3(0, 0, 45))
	Props.cyl(h, inset + Vector3.FORWARD * 0.042, 0.079, 0.024, "brass", Vector3(90, 0, 0))
	# ledges and a brace on the inside face
	for y: float in [0.35, height * 0.5, height - 0.4]:
		_block(h, Vector3(d * 0.04, y - 0.08, t * 0.5), Vector3(d * (lw - 0.04), y + 0.08, t * 0.5 + 0.04), "beam")
	# strap hinges on the outside face: a long strap, a fleur end (three short bars), studs along it
	for hy: float in [0.42, height * 0.5 + 0.1, height - 0.45]:
		_block(h, Vector3(0.0, hy - 0.035, -t * 0.5 - 0.02), Vector3(d * (lw * 0.86), hy + 0.035, -t * 0.5), "iron")
		var tip: float = lw * 0.86
		_block(h, Vector3(d * tip, hy - 0.11, -t * 0.5 - 0.02), Vector3(d * (tip + 0.04), hy + 0.11, -t * 0.5), "iron")
		_block(h, Vector3(d * (tip + 0.04), hy - 0.02, -t * 0.5 - 0.02), Vector3(d * (tip + 0.1), hy + 0.02, -t * 0.5), "iron")
		var sx: float = 0.12
		while sx < tip - 0.05:
			_block(h, Vector3(d * sx - 0.012, hy - 0.012, -t * 0.5 - 0.035), Vector3(d * sx + 0.012, hy + 0.012, -t * 0.5 - 0.015), "iron")
			sx += 0.16
	# a row of studs across the middle rail and the ring pull on the meeting stile
	for k2: int in 5:
		var px: float = lw * (0.15 + 0.17 * float(k2))
		_block(h, Vector3(d * px - 0.015, 1.18, -t * 0.5 - 0.03), Vector3(d * px + 0.015, 1.21, -t * 0.5), "iron")
	var rx: float = lw - 0.14
	_block(h, Vector3(d * rx - 0.05, 1.02, -t * 0.5 - 0.02), Vector3(d * rx + 0.05, 1.12, -t * 0.5), "iron")
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.rings = 16
	tm.ring_segments = 6
	tm.inner_radius = 0.06
	tm.outer_radius = 0.08
	ring.mesh = tm
	ring.material_override = Mats.get_mat("brass")
	ring.position = Vector3(d * rx, 0.96, -t * 0.5 - 0.035)
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	ring.set_meta("keep", true)
	h.add_child(ring)
	if i == 0:   # the meeting stile's cover strip on the first leaf
		_block(h, Vector3(d * (lw - 0.03), 0.02, -t * 0.5 - 0.025), Vector3(d * (lw + 0.03), top - 0.02, -t * 0.5), "beam")


func _grille_leaf(h: Node3D, lw: float, d: float, i: int) -> void:
	var top: float = height - 0.08
	for y: float in [0.08, 1.05, top - 0.1]:
		_block(h, Vector3(0.0, y - 0.025, -0.025), Vector3(d * lw, y + 0.025, 0.025), "iron")
	_block(h, Vector3(0.0, 0.05, -0.03), Vector3(d * 0.05, top, 0.03), "iron")
	_block(h, Vector3(d * (lw - 0.05), 0.05, -0.03), Vector3(d * lw, top, 0.03), "iron")
	var x: float = 0.15
	while x < lw - 0.08:
		_block(h, Vector3(d * x - 0.012, 0.05, -0.012), Vector3(d * x + 0.012, top + 0.16, 0.012), "iron")
		_block(h, Vector3(d * x - 0.03, top + 0.13, -0.03), Vector3(d * x + 0.03, top + 0.2, 0.03), "iron")   # spear heads
		x += 0.13
	# two scrolls in the top panel (short diagonal bars)
	for k: int in 2:
		var cx: float = lw * (0.3 + 0.4 * float(k))
		var s: MeshInstance3D = _block(h, Vector3(d * cx - 0.1, top - 0.42, -0.01), Vector3(d * cx + 0.1, top - 0.4, 0.01), "iron")
		s.rotation.z = deg_to_rad(35.0 * d)
	if i == 1:   # the padlock and its chain stub on the second leaf's meeting stile
		_block(h, Vector3(d * (lw - 0.02) - 0.05, 0.92, -0.06), Vector3(d * (lw - 0.02) + 0.05, 1.02, -0.03), "brass")
		_block(h, Vector3(d * (lw - 0.02) - 0.07, 1.02, -0.05), Vector3(d * (lw - 0.02) + 0.07, 1.06, -0.03), "iron")


func _block(parent: Node3D, a: Vector3, b: Vector3, key: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Props.unit_box()
	mi.scale = (b - a).abs().max(Vector3(0.002, 0.002, 0.002))
	mi.position = (a + b) * 0.5
	mi.material_override = Mats.get_mat(key)
	mi.set_meta("keep", true)
	parent.add_child(mi)
	return mi


## The GateDoor calls this once bought: both leaves swing `deg` toward local +Z (turn the node to pick the side).
func open(deg: float = 100.0, seconds: float = 0.7) -> void:
	is_open = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	for i: int in _hinges.size():
		var sgn: float = 1.0 if i == 0 else -1.0
		_tween.tween_property(_hinges[i], "rotation:y", deg_to_rad(-deg * sgn), maxf(0.05, seconds * 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	AudioDirector.play_3d("door_creak" if AudioDirector.has_sound("door_creak") else "door_open", global_position + Vector3(0, 1.4, 0), 0.0)


func close(seconds: float = 0.45) -> void:
	if held_open:
		return
	is_open = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	for h: Node3D in _hinges:
		_tween.tween_property(h, "rotation:y", 0.0, maxf(0.05, seconds)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
