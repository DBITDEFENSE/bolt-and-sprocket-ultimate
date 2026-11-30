class_name JetCamera
extends Camera3D
## T-295: the pilot's camera while the Ho 229 flies (the pilot's machine only; JetFlight makes it current and frees it).
##   chase    behind and above the jet, eased after it (a little lag sells the speed), rolling with a share of its bank,
##            the FOV widening with speed.
##   cockpit  at the pilot's eye in the canopy, fixed to the airframe.
## The viewmodel's render layer is left out (WeaponHolder.VM_LAYER), as TankCamera does.

const CHASE_BACK: float = 15.0
const CHASE_UP: float = 4.2
const LOOK_AHEAD: float = 30.0

var cockpit: bool = false
var eye: Vector3 = Vector3(0.0, 1.55, -1.25)
var base_fov: float = 75.0
var aim: Vector3 = Vector3.ZERO      # T-332 mouse-aim: the camera looks along the pilot's aim (ZERO: along the nose)
var look: Vector2 = Vector2.ZERO     # T-332 free look: (yaw, pitch) off that, radians
var _pos: Vector3 = Vector3.INF
var _up: Vector3 = Vector3.UP
var _dir: Vector3 = Vector3.ZERO


func _init() -> void:
	cull_mask = cull_mask & ~WeaponHolder.VM_LAYER
	near = 0.05
	far = 6000.0
	add_to_group(&"flight_camera")   # (T-334: MapRoot's flight render profile looks for this group)


func begin(from: Camera3D) -> void:
	if from != null:
		global_transform = from.global_transform
		base_fov = from.fov
	fov = base_fov
	make_current()


func toggle() -> void:
	cockpit = not cockpit
	_pos = Vector3.INF


## Follows the jet's (interpolated) transform `xf` at `speed` m/s.
func follow(xf: Transform3D, speed: float, delta: float) -> void:
	var fwd: Vector3 = -xf.basis.z
	if cockpit:
		var cb: Basis = xf.basis
		if look != Vector2.ZERO:
			cb = cb * Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
		global_transform = Transform3D(cb, xf * eye)
		fov = base_fov
		return
	# the view's direction: the aim in mouse-aim (the aim circle sits in the middle of the screen and the jet drifts
	# in the frame as it comes round to it), else the nose; free look turns it without touching the aim
	var want_dir: Vector3 = aim.normalized() if aim.length() > 0.5 else fwd
	if look != Vector2.ZERO:
		var a: Vector2 = JetInstructor.angles_of(want_dir)
		want_dir = JetInstructor.dir_of(a.x + look.x, clampf(a.y + look.y, -1.45, 1.45))
	if _dir == Vector3.ZERO:
		_dir = want_dir
	_dir = _dir.slerp(want_dir, 1.0 - exp(-14.0 * delta)).normalized() if _dir.angle_to(want_dir) > 0.0005 else want_dir
	var flat_up: Vector3 = Vector3.UP.lerp(xf.basis.y, 0.15 if aim.length() > 0.5 else 0.35).normalized()
	var want: Vector3 = xf.origin - _dir * CHASE_BACK + flat_up * CHASE_UP
	if not _pos.is_finite():
		_pos = want
	var k: float = 1.0 - exp(-10.0 * delta)
	_pos = _pos.lerp(want, k)
	_up = _up.lerp(flat_up, k).normalized()
	if absf(_dir.dot(_up)) < 0.995:
		global_transform = Transform3D(Basis.looking_at(_dir, _up), _pos)
	fov = base_fov + clampf((speed - 50.0) * 0.14, 0.0, 14.0)
