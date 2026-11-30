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
var _pos: Vector3 = Vector3.INF
var _up: Vector3 = Vector3.UP


func _init() -> void:
	cull_mask = cull_mask & ~WeaponHolder.VM_LAYER
	near = 0.05
	far = 2100.0   # T-334: 900 m out and 700 m up the map's far side is ~1,450 m away (FlightView sets flight_view.json far_m)
	add_to_group(&"flight_camera")   # T-334: FlightView draws the map for the air while this camera is current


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
		global_transform = Transform3D(xf.basis, xf * eye)
		fov = base_fov
		return
	var flat_up: Vector3 = Vector3.UP.lerp(xf.basis.y, 0.35).normalized()
	var want: Vector3 = xf.origin - fwd * CHASE_BACK + flat_up * CHASE_UP
	if not _pos.is_finite():
		_pos = want
	var k: float = 1.0 - exp(-10.0 * delta)
	_pos = _pos.lerp(want, k)
	_up = _up.lerp(flat_up, k).normalized()
	var look: Vector3 = xf.origin + fwd * LOOK_AHEAD
	if _pos.distance_to(look) > 0.1:
		global_transform = Transform3D(Basis.looking_at(look - _pos, _up), _pos)
	fov = base_fov + clampf((speed - 40.0) * 0.18, 0.0, 14.0)
