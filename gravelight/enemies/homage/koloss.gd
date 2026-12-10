class_name Koloss
extends HomageBoss
## DER KOLOSS (T-409; the owner asked for a huge brute boss zombie that comes every now and then; data
## data/gravelight/bosses/koloss.json "der_koloss"). An original creature, not anyone's licensed character: Versuchstraeger 7
## of Projekt Wiederkehr, a soldier the serum swelled into a 2.8 m brute until it failed. It is grey-violet dead
## flesh, not green; there is no costume to recognise, only the torn tunic it outgrew, the restraint cuffs it broke
## and the Nachtglas growth it was injected through, still glowing between its shoulder blades (its weak point).
## KolossRound (koloss_round.gd) brings it on a boss round every few rounds on Map 0 and Map 1.
##
## The body is the shared MZ rig (the soldier kit, heavy build) scaled 1.5x and bulked per bone through the
## HomagePoseMod layer (uniform scales, so the shared clips bend without shearing: a barrel chest, arms to its knees,
## a small head), with muscle masses, cuffs, a collar and the growth as costume pieces on bone attachments, so every
## clip, the foot IK, the look-at, the flinches and the hitboxes work unchanged. Its eyes are its own amber beads
## (BossFx.EyeGlow); the skin shader's eye glow is off on it (inst_terror.x = 0), the rot and the wet stay.
##
## Moves (every one telegraphs: pose + sound + light, never under 0.5 s):
##   stalk    a slow walk at the nearest player (its collision is a zombie-sized 1.8 m capsule, so it goes where the
##            horde goes; the body above stoops under low ceilings);
##   punch    a long swing at whoever is in reach: damage + knockback;
##   slam     both fists overhead (the rings on the floor show where), then down: the inner ring hurts and knocks
##            down, the outer ring knocks down only a player on the ground (jump it); the dead in it are thrown back;
##            enraged, an aftershock ring follows;
##   charge   it roars and paws, the line locks, then it runs: whoever is in the lane is hit, thrown aside and
##            knocked down, the dead in the lane are bowled aside; a wall stops it dead and staggers it (it takes
##            stagger.damage_mult: the boss takedown's window);
##   grab     a hand closes on whoever stands right in front, it lifts them and throws them; the held player's melee,
##            teammates' fire or hits on the growth break it (it drops them and staggers).
## Under enrage_fraction it roars, gets faster (enrage_speed_step), slams with an aftershock and its eyes burn hotter.
## Death: it pitches forward onto its face (the thud shakes the ground), the growth bursts, gore on Full.
## Pure rules are static for the tests (test_brute_boss.gd).

const SKIN: Color = Color(0.5, 0.48, 0.54)          # grey-violet dead flesh
const SKIN_DARK: Color = Color(0.36, 0.33, 0.4)
const VEIN: Color = Color(0.62, 0.3, 1.0)           # Nachtglas violet
const IRON: Color = Color(0.2, 0.2, 0.21)
const RUST: Color = Color(0.36, 0.18, 0.1)
const CLOTH: Color = Color(0.24, 0.25, 0.2)
const TROUSER: Color = Color(0.42, 0.42, 0.39)
const STITCH: Color = Color(0.12, 0.08, 0.08)
const EYE: Color = Color(1.0, 0.55, 0.16)           # its own amber, not the horde's eyes
const EYE_HOT: Color = Color(1.0, 0.32, 0.08)
const TELE_AMBER: Color = Color(1.0, 0.6, 0.25)
const TELE_RED: Color = Color(1.0, 0.3, 0.12)

const POSE_BONES: PackedStringArray = ["Spine", "Chest", "Neck", "Head", "Jaw", "LeftUpperArm", "RightUpperArm",
	"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]

var kc: Dictionary = {}                 # this boss's block
var enraged: bool = false
var spawn_t: float = 0.0
var stoop: float = 0.0                   # 0..1: how far it bends under a low ceiling
var moves_log: Array = []                # [move id, telegraph seconds] (tests, the smoke)
var punches: int = 0
var slams: int = 0
var aftershocks: int = 0
var charges: int = 0
var charge_hits: int = 0
var zombies_bowled: int = 0
var wall_stuns: int = 0
var grabs_done: int = 0
var throws: int = 0
var grabs_broken: int = 0
var last_grab_end: String = ""          # why the last grab ended ("throw", "mash", "weak", "team", "down", "time")
var growth_box: Hitbox = null
var _move_s: float = 0.5                 # the current telegraph's / recovery's / stagger's length
var _aim: Vector3 = Vector3.FORWARD
var _locked: bool = false
var _slam_at: Vector3 = Vector3.ZERO
var _charge_from: Vector3 = Vector3.ZERO
var _charge_hit: Dictionary = {}
var _grab: Dictionary = {}
var _stagger_mult: float = 1.0
var _move_rot: Dictionary = {}           # bone -> extra rotation for the current move
var _stoop_t: float = 0.0
var _stoop_want: float = 0.0
var _warn_t: float = 0.0
var _breath_t: float = 3.0
var _thud_done: bool = false
var _eyes: Node3D = null
var _growth_mat: StandardMaterial3D = null
var _growth_light: OmniLight3D = null
var _pulse: float = 0.0
var _ring_in: MeshInstance3D = null
var _ring_out: MeshInstance3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# ================================================================== data, pure rules (unit-tested)

static func table() -> Dictionary:
	return GLData.table("bosses/koloss")


static func block_cfg() -> Dictionary:
	return (table().get("bosses", {}) as Dictionary).get("der_koloss", {})


func boss_cfg() -> Dictionary:
	return block_cfg()


## Its health on round `r` for `players` (the round scaling's count): health_per_round x max(r, hp_min_round) x the
## homage bosses' player step (the Foreman's 1.0 / 1.75 / 2.5 / 3.25).
static func health_for(r: int, players: int, c: Dictionary) -> float:
	var per: float = float(c.get("health_per_round", 2000.0))
	var rr: int = maxi(r, int(c.get("hp_min_round", 10)))
	return HomageBoss.scaled_hp(per * float(rr), players, float(c.get("hp_player_step", 0.75)))


## What the slam does at `dist` metres from where the fists land: [damage, knockdown seconds]. The inner ring hits
## everyone; the outer ring only a player on the ground (a jump clears it); past it nothing.
static func slam_hit(dist: float, grounded: bool, s: Dictionary) -> Array:
	if dist <= float(s.get("radius_in", 3.0)):
		return [float(s.get("damage_in", 70)), float(s.get("knockdown_in", 1.4))]
	if dist <= float(s.get("radius_out", 6.5)) and grounded:
		return [float(s.get("damage_out", 30)), float(s.get("knockdown_out", 0.9))]
	return [0.0, 0.0]


## Is a body at `p` in the charge's lane: within `width` of the front of the runner (flat), not far above or below.
static func in_charge_lane(front: Vector3, p: Vector3, width: float) -> bool:
	return Vector2(p.x - front.x, p.z - front.z).length() <= width and absf(p.y - front.y) < 2.0


## The push a body in the lane takes: half along the run, half out to its side (never straight back at the runner).
static func bowl_dir(aim: Vector3, from_runner: Vector3) -> Vector3:
	var a: Vector3 = Vector3(aim.x, 0.0, aim.z).normalized()
	var side: Vector3 = Vector3(from_runner.x, 0.0, from_runner.z)
	side = side - a * side.dot(a)
	if side.length() < 0.05:
		side = a.cross(Vector3.UP)
	return (a * 0.5 + side.normalized()).normalized()


static func enrage_due(hp_frac: float, already: bool, c: Dictionary) -> bool:
	return not already and hp_frac <= float(c.get("enrage_fraction", 0.4))


## The throw's direction: forward and off to one side (`side` +1 / -1), flat.
static func throw_dir(fwd: Vector3, side: float) -> Vector3:
	var f: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized()
	return (f + f.cross(Vector3.UP) * 0.6 * signf(side if side != 0.0 else 1.0)).normalized()


## How far it bends for a ceiling `h` metres over its feet (INF = open sky): 0 at clear_m and above, 1 at
## clear_m - range_m and below.
static func stoop_for(h: float, st: Dictionary) -> float:
	if not is_finite(h):
		return 0.0
	return clampf((float(st.get("clear_m", 2.95)) - h) / maxf(0.1, float(st.get("range_m", 1.0))), 0.0, 1.0)


# ================================================================== setup

func _init() -> void:
	name = "DerKoloss"   # the console and the capture cameras find it by name


func _ready() -> void:
	super._ready()
	boss_key = "der_koloss"
	ecfg = table()
	kc = block_cfg()
	bcfg = kc
	_rng.seed = hash("koloss_%d" % Time.get_ticks_usec())
	if fx != null:
		fx.configure(kc.get("dread", {}))   # the kit was made from the base's cousins table in super._ready()
		fx.dread_id = &"der_koloss"
	_apply_collision()
	_tele_light.omni_range = 6.0


## Its capsule (bosses/koloss.json collision): zombie-sized in height so it goes wherever the navmesh goes (baked for
## a 0.5 m radius, 1.75 m high agent), the body above it stoops under low ceilings.
func _apply_collision() -> void:
	var col: Dictionary = kc.get("collision", {})
	var cap: CapsuleShape3D = _collision.shape as CapsuleShape3D
	if cap == null:
		cap = CapsuleShape3D.new()
		_collision.shape = cap
	cap.radius = float(col.get("radius", 0.48))
	cap.height = float(col.get("height", 1.8))
	_collision.position = Vector3(0, cap.height * 0.5, 0)
	_agent.radius = float(col.get("agent_radius", 0.5))
	_agent.height = cap.height


## It never crawls: the base's crawl pose would put the ganger's capsule back.
func _set_crawl_pose(_crawl: bool) -> void:
	_apply_collision()


func modelled() -> bool:
	return false


func person_id() -> String:
	return "der_koloss"


## Comes up out of the ground at `at` with `health` (already scaled); KolossRound.adopt calls this.
func spawn_homage(at: Vector3, health: float) -> void:
	super.spawn_homage(at, health)
	enemy_id = &"der_koloss"
	_force_female = 0
	_apply_variant("soldier")
	_force_female = -1
	for g: MeshInstance3D in _gear:
		g.hide()   # no helmet, no sling: it outgrew them
	_female = false
	_build = "heavy"
	_body.mesh = ZombieBody.build_skinned("soldier", "heavy", false)
	set_posture("none", 0.0)
	_pivot.scale = Vector3.ONE * float(kc.get("height", 1.5))
	_set_inst("inst_tint", Color(0.9, 0.86, 0.97, 1.0))   # grey-violet, never green
	_set_inst("inst_dirt", 0.55)
	_set_inst("inst_terror", Vector4(0.0, 0.75, 0.85, 0.0))   # no shader eye glow (its own beads), heavy wet and rot
	_add_weak_hitboxes()
	_pose.rate = 12.0
	enraged = false
	spawn_t = 0.0
	stoop = 0.0
	_stoop_want = 0.0
	_stagger_mult = 1.0
	_move_rot.clear()
	_thud_done = false
	_grab = {}
	if _eyes != null:
		(_eyes as BossFx.EyeGlow).color = EYE
		(_eyes as BossFx.EyeGlow).lit = true
	if _growth_light != null:
		_growth_light.light_energy = 1.2
	_pivot.position.y = -3.2
	_go(B.ARRIVE)
	_move_s = float((kc.get("arrival", {}) as Dictionary).get("rise_s", 1.6))
	_apply_pose(true)
	_rise_fx()


## The growth between its shoulder blades: the weak point (limb "growth", every damage kind takes its multiplier).
func _add_weak_hitboxes() -> void:
	if growth_box != null:
		return
	var chest: Node3D = bone_attachment("Chest")
	growth_box = Hitbox.new()
	growth_box.name = "Growth"
	growth_box.setup(self, &"growth", Vector3(0.3, 0.26, 0.16))
	growth_box.bone = "Chest"
	growth_box.position = Vector3(0, 0.24, 0.17)
	(chest if chest != null else self).add_child(growth_box)
	_hitboxes.append(growth_box)


## The muscle it grew, what it broke and the growth (primitives on bone attachments, HOMAGE_BOSSES 3.4).
func _build_costume() -> void:
	# the swollen shoulders and the hump of muscle over them, the chest bursting the tunic
	costume("Chest", [
		sph(0.16, Vector3(0, 0.3, 0.07), SKIN, Vector3(1.65, 0.75, 1.0)),
		sph(0.1, Vector3(-0.085, 0.17, -0.11), SKIN, Vector3(1.25, 0.9, 0.7)),
		sph(0.1, Vector3(0.085, 0.17, -0.11), SKIN, Vector3(1.25, 0.9, 0.7)),
		sph(0.09, Vector3(-0.17, 0.1, 0.06), SKIN_DARK, Vector3(0.8, 1.5, 1.0)),
		sph(0.09, Vector3(0.17, 0.1, 0.06), SKIN_DARK, Vector3(0.8, 1.5, 1.0)),
	])
	costume("Spine", [sph(0.13, Vector3(0, 0.08, -0.06), SKIN_DARK, Vector3(1.2, 0.9, 0.8))])
	for side: String in ["Left", "Right"]:
		var sx: float = -1.0 if side == "Left" else 1.0
		costume(side + "UpperArm", [
			sph(0.085, Vector3(0, -0.12, -0.01), SKIN, Vector3(1.25, 1.9, 1.2)),
			sph(0.06, Vector3(0.02 * sx, -0.04, 0.03), SKIN_DARK, Vector3(1.0, 1.2, 1.0)),
		])
		costume(side + "LowerArm", [
			sph(0.075, Vector3(0, -0.1, 0), SKIN, Vector3(1.3, 2.0, 1.25)),
			cyl(0.07, 0.07, 0.07, Vector3(0, -0.23, 0), IRON),   # the restraint cuff it tore out of the wall
			cyl(0.074, 0.074, 0.02, Vector3(0, -0.205, 0), RUST),
		])
		costume(side + "Hand", [sph(0.07, Vector3(0, -0.06, -0.01), SKIN_DARK, Vector3(1.2, 1.0, 0.9))])
		# legs to carry it: thighs straining the trousers, calves burst out of them
		costume(side + "UpperLeg", [sph(0.095, Vector3(0, -0.19, -0.01), TROUSER, Vector3(1.15, 1.9, 1.15))])
		costume(side + "LowerLeg", [sph(0.07, Vector3(0, -0.12, 0.02), SKIN, Vector3(1.1, 1.8, 1.15))])
		chain(side + "LowerArm", Vector3(0.07 * sx, -0.25, 0.0), Vector3(0.09 * sx, -0.44, 0.03), 4, 0.032, IRON, 0.7)
		# Nachtglas veins up the arms: thin glowing welts on the muscle (stretched beads, not the kit's crack lines,
		# which stand off a limb this bulked)
		costume(side + "UpperArm", [
			sph(0.011, Vector3(0.07 * sx, -0.1, -0.06), VEIN, Vector3(1.0, 7.0, 1.0)),
			sph(0.009, Vector3(0.1 * sx, -0.16, 0.02), VEIN, Vector3(1.0, 6.0, 1.0)),
			sph(0.009, Vector3(-0.04 * sx, -0.14, -0.1), VEIN, Vector3(1.0, 5.0, 1.0)),
		], 1.6)
		costume(side + "LowerArm", [
			sph(0.009, Vector3(0.06 * sx, -0.08, -0.07), VEIN, Vector3(1.0, 6.0, 1.0)),
			sph(0.008, Vector3(-0.05 * sx, -0.12, -0.08), VEIN, Vector3(1.0, 5.0, 1.0)),
		], 1.6)
	# the iron collar with its bolts (the experiment's restraint), and the surgical seams
	costume("Neck", [
		cyl(0.09, 0.1, 0.07, Vector3(0, 0.02, 0), IRON),
		sph(0.012, Vector3(0.0, 0.03, -0.1), RUST),
		sph(0.012, Vector3(0.08, 0.03, -0.06), RUST),
		sph(0.012, Vector3(-0.08, 0.03, -0.06), RUST),
	])
	# the brow ridge pushed forward over small eyes; the jaw hangs heavy
	costume("Head", [sph(0.1, Vector3(0, 0.13, -0.07), SKIN_DARK, Vector3(1.15, 0.35, 0.6))])
	costume("Jaw", [sph(0.06, Vector3(0, -0.03, -0.06), SKIN, Vector3(1.3, 0.6, 1.0))])
	# the growth between its shoulder blades: a cluster of Nachtglas swellings round a broken injection port, tubes
	# running from it into its neck and down each shoulder
	_growth_mat = StandardMaterial3D.new()
	_growth_mat.albedo_color = Color(0.4, 0.16, 0.6)
	_growth_mat.roughness = 0.3
	_growth_mat.emission_enabled = true
	_growth_mat.emission = VEIN
	_growth_mat.emission_energy_multiplier = 2.0
	var g: MeshInstance3D = costume("Chest", [
		sph(0.075, Vector3(0, 0.25, 0.19), VEIN),
		sph(0.055, Vector3(0.07, 0.3, 0.17), VEIN),
		sph(0.05, Vector3(-0.07, 0.2, 0.18), VEIN),
		sph(0.04, Vector3(-0.05, 0.33, 0.16), VEIN),
		sph(0.035, Vector3(0.06, 0.18, 0.18), VEIN),
	])
	if g != null and g.mesh != null:
		g.mesh.surface_set_material(0, _growth_mat)
	costume("Chest", [
		cyl(0.06, 0.07, 0.03, Vector3(0, 0.25, 0.25), IRON, Vector3(PI * 0.5, 0, 0)),
		boxp(Vector3(0.012, 0.09, 0.012), Vector3(0.03, 0.31, 0.24), Color(0.7, 0.45, 1.0), Vector3(0.3, 0, 0.4)),
		boxp(Vector3(0.012, 0.07, 0.012), Vector3(-0.04, 0.2, 0.25), Color(0.7, 0.45, 1.0), Vector3(-0.4, 0, -0.5)),
	])
	# glowing welts running from it into the neck and over each shoulder
	costume("Chest", [
		sph(0.013, Vector3(0.01, 0.37, 0.15), VEIN, Vector3(1.0, 5.0, 1.0)),
		sph(0.012, Vector3(0.13, 0.3, 0.16), VEIN, Vector3(6.0, 1.0, 1.0)),
		sph(0.012, Vector3(-0.13, 0.3, 0.16), VEIN, Vector3(6.0, 1.0, 1.0)),
	], 1.4)
	var chest: Node3D = bone_attachment("Chest")
	if chest != null:
		_growth_light = OmniLight3D.new()
		_growth_light.name = "GrowthLight"
		_growth_light.light_color = VEIN
		_growth_light.light_energy = 1.2
		_growth_light.omni_range = 3.0
		_growth_light.shadow_enabled = false
		_growth_light.position = Vector3(0, 0.25, 0.32)
		chest.add_child(_growth_light)
		BossFx.emitter("motes", chest, Vector3(0, 0.28, 0.24), 0.5)
	# the torn tunic hanging off its belt, strips at the shoulders
	strips("Hips", Vector3(0.0, -0.02, 0.14), 4, 0.36, 0.06, CLOTH, 0.3, 51)
	strips("Hips", Vector3(0.0, -0.02, -0.15), 3, 0.3, 0.06, CLOTH, 0.26, 52)
	strips("Chest", Vector3(-0.22, 0.28, 0.0), 2, 0.22, 0.05, CLOTH, 0.1, 53)
	_eyes = eye_glow(EYE, 2.2, 4.0)
	# the slam's rings on the floor (top level: they stay where the fists will land)
	_ring_out = _make_ring(Color(1.0, 0.35, 0.1, 0.11))
	_ring_in = _make_ring(Color(1.0, 0.28, 0.08, 0.26))


func _make_ring(c: Color) -> MeshInstance3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 32
	cm.rings = 1
	cm.material = m
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


# ================================================================== the pose layer: bulk, hunch, stoop, the moves

## Every bone it touches gets its bulk (a uniform scale) and its rotation: the hunch, the stoop under a low ceiling
## and the current move's own.
func _apply_pose(snap_now: bool = false) -> void:
	var bulk: Dictionary = kc.get("bulk", {})
	var hunch: Dictionary = kc.get("hunch", {})
	var st: Dictionary = kc.get("stoop", {})
	for b: String in POSE_BONES:
		var rot: Vector3 = Vector3(float(hunch.get(b, 0.0)) + float(st.get(b, 0.0)) * stoop, 0.0, 0.0)
		rot += _move_rot.get(b, Vector3.ZERO) as Vector3
		_pose.set_bone(b, rot, Vector3.ZERO, Vector3.ONE * float(bulk.get(b, 1.0)))
	if snap_now:
		_pose.snap()


func _set_move_pose(rots: Dictionary) -> void:
	_move_rot = rots.duplicate()


## A ray up from its shoulders: under a ceiling lower than its full height it bends forward.
func _tick_stoop(delta: float) -> void:
	var st: Dictionary = kc.get("stoop", {})
	_stoop_t -= delta
	if _stoop_t <= 0.0 and is_inside_tree():
		_stoop_t = float(st.get("check_s", 0.15))
		var from: Vector3 = global_position + Vector3.UP * 1.0
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 2.3, LAYER_WORLD | LAYER_DOOR, [get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		_stoop_want = stoop_for((hit["position"] as Vector3).y - global_position.y if not hit.is_empty() else INF, st)
	stoop = move_toward(stoop, _stoop_want, delta * 3.0)


# ================================================================== the brain

func _tick(delta: float) -> void:
	spawn_t += delta
	_tick_stoop(delta)
	_tick_growth(delta)
	if global_position.y < -30.0:
		print("[koloss] fell out of the world at %s: gone" % str(global_position.snapped(Vector3.ONE)))
		_vanish()
		return
	if enrage_due(hp_fraction(), enraged, kc) and bstate != B.ARRIVE:
		_enrage_now()
	if fx != null:
		fx.extra_dread = 0.25 if bstate == B.TELEGRAPH else 0.0
	match bstate:
		B.ARRIVE:
			_tick_rise(delta)
		B.MOVE:
			_tick_stalk(delta)
		B.TELEGRAPH:
			_tick_telegraph(delta)
		B.ACTIVE:
			stand(delta, false)
			if _bt >= _move_s:
				_recover(float((kc.get(move_id, {}) as Dictionary).get("recover", 0.8)))
		B.SPECIAL:
			if move_id == "charge":
				_tick_charge(delta)
			elif move_id == "grab":
				_tick_grab(delta)
			else:
				_go(B.MOVE)
		B.RECOVER, B.STAGGER:
			stand(delta, false)
			if _bt >= _move_s:
				_stagger_mult = 1.0
				_set_move_pose({})
				pose_anim()   # back to its feet (idle) until the stalk walks it on
				_go(B.MOVE)
	_apply_pose()


func _tick_rise(delta: float) -> void:
	stand(delta, false)
	var k: float = clampf(_bt / maxf(0.1, _move_s), 0.0, 1.0)
	_pivot.position.y = lerpf(-3.2, 0.0, 1.0 - pow(1.0 - k, 2.0))
	_set_move_pose({"LeftUpperArm": Vector3(2.4, 0, 0.4), "RightUpperArm": Vector3(2.4, 0, -0.4), "Jaw": Vector3(0.45 * k, 0, 0), "Neck": Vector3(-0.3, 0, 0)})
	if k >= 1.0:
		_pivot.position.y = 0.0
		_set_move_pose({})
		sfx("boss_roar_low", 6.0, 0.85)
		if fx != null:
			fx.shake_all(global_position, 0.5, 20.0)
		_go(B.MOVE)


func _rise_fx() -> void:
	sfx("boss_bone_crack", 4.0, 0.6)
	BossFx.burst("dust", global_position + Vector3.UP * 0.3, get_tree(), 3.0, 2.0)
	BossFx.burst("chips", global_position + Vector3.UP * 0.2, get_tree(), 2.0, 1.4)
	Effects.dirt_burst(global_position + Vector3.UP * 0.1, "earth", 2.2, Vector3.UP, 24)
	if fx != null:
		fx.shake_all(global_position, 0.7, 24.0)


func _tick_stalk(delta: float) -> void:
	if target == null:
		stand(delta, false)
		return
	var d: float = dist_to(target)
	var gr: Dictionary = kc.get("grab", {})
	var pc: Dictionary = kc.get("punch", {})
	var sl: Dictionary = kc.get("slam", {})
	var ch: Dictionary = kc.get("charge", {})
	var in_front: bool = facing().dot(_flat(target.global_position - global_position)) > 0.5
	if cd_ready("grab") and d <= float(gr.get("range", 2.2)) and in_front and can_grab(target):
		if _rng.randf() < float(gr.get("chance", 0.45)):
			_start("grab")
			return
		set_cd("grab", 3.0)   # not this time: ask again in a few seconds
	var near_in: int = _players_within(global_position + facing() * float(sl.get("front_m", 1.6)), float(sl.get("radius_in", 3.0)))
	if cd_ready("slam") and d <= float(sl.get("max_range", 5.5)) and (d > float(pc.get("range", 3.0)) * 0.8 or near_in >= 2):
		_start("slam")
	elif cd_ready("punch") and d <= float(pc.get("range", 3.0)):
		_start("punch")
	elif cd_ready("charge") and d >= float(ch.get("min_range", 7.0)) and d <= float(ch.get("max_range", 22.0)) and _line_clear(target):
		_start("charge")
	elif d > float(pc.get("range", 3.0)) * 0.7:
		walk_to(target.global_position, delta)
	else:
		stand(delta)


func facing() -> Vector3:
	return -global_basis.z


static func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


func _players_within(at: Vector3, r: float) -> int:
	var n: int = 0
	for p: Player in alive_players():
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() <= r:
			n += 1
	return n


## A straight run to `p` with nothing solid in it.
func _line_clear(p: Player) -> bool:
	if p == null:
		return false
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9,
		p.global_position + Vector3.UP * 0.9, LAYER_WORLD | LAYER_DOOR, [get_rid(), p.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---- the moves

func _start(id: String) -> void:
	var m: Dictionary = kc.get(id, {})
	var secs: float = tele_len(float(m.get("telegraph", 0.5)))
	_locked = false
	if target != null:
		_aim = _flat(target.global_position - global_position)
	match id:
		"punch":
			var clips: PackedStringArray = ["swipe_r", "swipe_l", "swipe_over"]
			attack_anim(clips[_rng.randi() % clips.size()], secs)
			sfx("boss_breath", 2.0, 0.65)
			if fx != null:
				fx.tele(TELE_AMBER, 2.5, secs)
		"slam":
			pose_anim()
			_slam_at = global_position + _aim * float(m.get("front_m", 1.6))
			_set_move_pose({"LeftUpperArm": Vector3(2.9, 0, 0.3), "RightUpperArm": Vector3(2.9, 0, -0.3),
				"LeftLowerArm": Vector3(0.5, 0, 0), "RightLowerArm": Vector3(0.5, 0, 0), "Spine": Vector3(-0.25, 0, 0), "Jaw": Vector3(0.4, 0, 0)})
			sfx("boss_roar_low", 3.0, 1.1)
			_show_rings(true)
			if fx != null:
				fx.tele(TELE_RED, 4.0, secs)
		"charge":
			pose_anim()
			_set_move_pose({"Spine": Vector3(0.45, 0, 0), "LeftUpperArm": Vector3(-0.5, 0, 0.35), "RightUpperArm": Vector3(-0.5, 0, -0.35),
				"Neck": Vector3(-0.35, 0, 0), "Jaw": Vector3(0.5, 0, 0)})
			sfx("boss_roar_low", 6.0, 0.9)
			if fx != null:
				fx.tele(TELE_RED, 4.5, secs)
		"grab":
			secs = tele_len(float(m.get("reach_s", 0.5)))
			attack_anim("grab", secs)
			sfx("boss_breath", 3.0, 0.8)
			if fx != null:
				fx.tele(TELE_AMBER, 3.0, secs)
	_move_s = secs
	moves_log.append([id, secs])
	_go(B.TELEGRAPH, id)


func _tick_telegraph(delta: float) -> void:
	var k: float = clampf(_bt / maxf(0.05, _move_s), 0.0, 1.0)
	match move_id:
		"punch", "grab":
			stand(delta, k < 0.6)
		"slam":
			stand(delta, false)
			if k < 0.5 and target != null:
				_aim = _flat(target.global_position - global_position)
				_slam_at = global_position + _aim * float((kc.get("slam", {}) as Dictionary).get("front_m", 1.6))
			_face(global_position + _aim)
			_tick_rings(k)
			_warn_disc(delta, _slam_at, float((kc.get("slam", {}) as Dictionary).get("radius_out", 6.5)))
		"charge":
			stand(delta, false)
			if not _locked:
				if target != null:
					_aim = _flat(target.global_position - global_position)
				if k >= 0.75:
					_locked = true   # the line is set: a side-step from here is a dodge
			_face(global_position + _aim)
			_warn_lane(delta, float((kc.get("charge", {}) as Dictionary).get("max_m", 20.0)), float((kc.get("charge", {}) as Dictionary).get("width", 1.6)) + 0.6)
			if fmod(_bt, 0.45) < delta and fx != null:
				fx.stomp(global_position + facing() * 0.5, 0.25)   # it paws the ground
	if _bt >= _move_s:
		_begin_move()


func _begin_move() -> void:
	match move_id:
		"punch":
			var m: Dictionary = kc.get("punch", {})
			punches += 1
			set_cd("punch", float(m.get("cooldown", 1.8)))
			if target != null and dist_to(target) <= float(m.get("range", 3.0)) + 0.5 and facing().dot(_flat(target.global_position - global_position)) > 0.3 \
					and absf(target.global_position.y - global_position.y) < 2.2:
				hit_player(target, float(m.get("damage", 45)))
				target.apply_knockback(_flat(target.global_position - global_position) * float(m.get("knockback", 7.0)))
				sfx("boss_hit_flesh", 2.0, 0.8, target.global_position + Vector3.UP)
			_recover(float(m.get("recover", 0.6)))
		"slam":
			_do_slam()
		"charge":
			var m2: Dictionary = kc.get("charge", {})
			charges += 1
			set_cd("charge", float(m2.get("cooldown", 11.0)))
			_charge_from = global_position
			_charge_hit.clear()
			_set_move_pose({"Spine": Vector3(0.55, 0, 0), "LeftUpperArm": Vector3(-0.3, 0, 0.3), "RightUpperArm": Vector3(-0.3, 0, -0.3), "Neck": Vector3(-0.45, 0, 0)})
			_go(B.SPECIAL, "charge")
		"grab":
			var g: Dictionary = kc.get("grab", {})
			set_cd("grab", float(g.get("cooldown", 14.0)))
			if target != null and dist_to(target) <= float(g.get("range", 2.2)) + 0.5 and can_grab(target) \
					and facing().dot(_flat(target.global_position - global_position)) > 0.3:
				_grab = grab_start(target, "koloss", {"mash": int(g.get("break_melee", 5)), "team": float(g.get("break_team_damage", 300.0)),
					"weak": float(g.get("break_weak_damage", 250.0)), "max": float(g.get("max_hold", 2.0))}, [&"growth"], "grab")
				grabs_done += 1
				_set_move_pose({"LeftUpperArm": Vector3(1.6, 0, 0.15), "RightUpperArm": Vector3(1.9, 0, -0.1), "Spine": Vector3(-0.1, 0, 0)})
				_go(B.SPECIAL, "grab")
			else:
				_recover(0.5)
		_:
			_recover(0.5)


func _do_slam() -> void:
	var s: Dictionary = kc.get("slam", {})
	slams += 1
	set_cd("slam", float(s.get("cooldown", 9.0)))
	_set_move_pose({"LeftUpperArm": Vector3(1.0, 0, 0.1), "RightUpperArm": Vector3(1.0, 0, -0.1), "Spine": Vector3(0.7, 0, 0), "Neck": Vector3(-0.3, 0, 0)})
	attack_anim("swipe_double", 0.2)
	_slam_ring(_slam_at, s, float(s.get("radius_in", 3.0)), float(s.get("radius_out", 6.5)), 1.0)
	_show_rings(false)
	if enraged:
		aftershocks += 1
		get_tree().create_timer(float(s.get("aftershock_delay", 0.7))).timeout.connect(_aftershock.bind(_slam_at))   # (a method: the timer lets go if it is freed)
	_move_s = 0.35
	_go(B.ACTIVE, "slam")


## One ring of the slam at `at`: players by slam_hit (the aftershock's own numbers when `scale` < 1), the dead thrown
## back, the dust, the crack, the shake.
func _slam_ring(at: Vector3, s: Dictionary, r_in: float, r_out: float, scale: float) -> void:
	var rules: Dictionary = s.duplicate()
	rules["radius_in"] = r_in
	rules["radius_out"] = r_out
	if scale < 1.0:
		rules["damage_in"] = float(s.get("aftershock_damage", 20))
		rules["damage_out"] = float(s.get("aftershock_damage", 20))
		rules["knockdown_in"] = float(s.get("knockdown_out", 0.9))
	for p: Player in alive_players():
		if absf(p.global_position.y - at.y) > 2.2:
			continue
		var hit: Array = slam_hit(Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length(), p.is_on_floor(), rules)
		if float(hit[0]) > 0.0:
			hit_player(p, float(hit[0]))
			p.apply_status(&"knockdown", float(hit[1]))
	if director != null:
		for z: Zombie in (director as ZombieDirector).active_zombies():
			if z == self or z is HomageBoss:
				continue
			var to_z: Vector3 = z.global_position - at
			if Vector2(to_z.x, to_z.z).length() <= r_out and absf(to_z.y) < 2.2:
				z.external_push(_flat(to_z) * float(s.get("zombie_push", 6.0)) * scale + Vector3.UP * 2.0, 0.4, 0, &"", 0.0)
	sfx("boss_stomp", 8.0 * scale, 0.6, at)
	sfx("boss_bone_crack", 2.0 * scale, 0.7, at)
	BossFx.burst("dust", at + Vector3.UP * 0.1, get_tree(), 3.0 * scale, 2.0)
	BossFx.burst("chips", at + Vector3.UP * 0.1, get_tree(), 2.0 * scale, 1.3)
	Effects.dust_puff(at + Vector3.UP * 0.05, "ground", 16)
	if fx != null:
		fx.shake_all(at, float(s.get("shake", 0.9)) * scale, float(s.get("shake_radius", 24.0)))


func _aftershock(at: Vector3) -> void:
	if not is_active():
		return
	var s: Dictionary = kc.get("slam", {})
	_slam_ring(at, s, 0.0, float(s.get("aftershock_radius", 9.0)), 0.6)


func _show_rings(on: bool) -> void:
	for r: MeshInstance3D in [_ring_in, _ring_out]:
		if r != null:
			r.visible = on
	if on:
		_tick_rings(0.0)


func _tick_rings(k: float) -> void:
	var s: Dictionary = kc.get("slam", {})
	var at: Vector3 = _slam_at
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 2.0, LAYER_WORLD, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else {}
	if not hit.is_empty():
		at = hit["position"]
	var grow: float = lerpf(0.6, 1.0, k)
	if _ring_out != null:
		_ring_out.global_position = at + Vector3.UP * 0.04
		var ro: float = float(s.get("radius_out", 6.5)) * grow
		_ring_out.scale = Vector3(ro, 1.0, ro)
	if _ring_in != null:
		_ring_in.global_position = at + Vector3.UP * 0.05
		var ri: float = float(s.get("radius_in", 3.0)) * grow
		_ring_in.scale = Vector3(ri, 1.0, ri)


## The run: down the line it set; whoever is in the lane is hit once, thrown aside and knocked down; the dead in the
## lane are bowled aside; a wall stops it dead and staggers it.
func _tick_charge(delta: float) -> void:
	var m: Dictionary = kc.get("charge", {})
	var spd: float = float(m.get("speed", 11.0)) * squad_speed_mult * speed_mult()
	state = State.CHASE
	rotation.y = atan2(-_aim.x, -_aim.z)
	velocity = Vector3(_aim.x * spd, -4.0 if is_on_floor() else velocity.y - GameState.g_zombie() * delta, _aim.z * spd)
	move_and_slide()
	var front: Vector3 = global_position + _aim * 0.9
	for p: Player in alive_players():
		if _charge_hit.has(p.player_id):
			continue
		if in_charge_lane(front, p.global_position, float(m.get("width", 1.6))):
			_charge_hit[p.player_id] = true
			charge_hits += 1
			hit_player(p, float(m.get("damage", 65)))
			p.apply_knockback(bowl_dir(_aim, p.global_position - global_position) * float(m.get("knockback", 10.0)))
			p.apply_status(&"knockdown", float(m.get("knockdown", 1.2)))
			sfx("boss_hit_flesh", 4.0, 0.7, p.global_position + Vector3.UP)
	if director != null:
		for z: Zombie in (director as ZombieDirector).active_zombies():
			if z == self or z is HomageBoss or z.is_pushed():
				continue
			if z.global_position.distance_to(front) < 1.5:
				zombies_bowled += 1
				z.external_push(bowl_dir(_aim, z.global_position - global_position) * float(m.get("zombie_push", 7.5)) + Vector3.UP * 2.5, 0.5, 0, &"", float(m.get("zombie_land_damage", 60.0)))
	for i: int in get_slide_collision_count():
		var c: KinematicCollision3D = get_slide_collision(i)
		var n: Vector3 = c.get_normal()
		if absf(n.y) < 0.5 and n.dot(_aim) < -0.55 and not (c.get_collider() is Player) and not (c.get_collider() is Zombie) and _bt > 0.15:
			_hit_wall(c.get_position(), c.get_collider() as Node)
			return
	var travelled: float = Vector2(global_position.x - _charge_from.x, global_position.z - _charge_from.z).length()
	if travelled >= float(m.get("max_m", 20.0)) or _bt >= float(m.get("max_s", 3.0)):
		velocity = Vector3.ZERO
		_recover(float(m.get("recover", 1.0)))


## It ran into something solid: stopped dead, staggered, open to more damage (and to the boss takedown).
func _hit_wall(at: Vector3, what: Node = null) -> void:
	var sc: Dictionary = kc.get("stagger", {})
	wall_stuns += 1
	velocity = Vector3.ZERO
	sfx("boss_bone_crack", 6.0, 0.8, at)
	sfx("boss_stomp", 6.0, 0.5, at)
	BossFx.burst("dust", at, get_tree(), 2.5, 1.8)
	BossFx.burst("chips", at, get_tree(), 1.8, 1.2)
	if fx != null:
		fx.shake_all(global_position, 0.8, 18.0)
	_stagger(float(sc.get("wall_seconds", 2.8)), float(sc.get("damage_mult", 1.6)))
	print("[koloss] ran into %s %.1f m into the charge (at %s, %.2f m up): staggered %.1f s" % [what.name if what != null else "a wall",
		Vector2(global_position.x - _charge_from.x, global_position.z - _charge_from.z).length(), str(at.snapped(Vector3.ONE * 0.1)), at.y - global_position.y, _move_s])


func _stagger(seconds: float, mult: float) -> void:
	_move_s = seconds
	_stagger_mult = mult
	pose_anim()
	_set_move_pose({"Spine": Vector3(0.75, 0, 0), "Neck": Vector3(0.3, 0, 0), "LeftUpperArm": Vector3(0.2, 0, 0.15), "RightUpperArm": Vector3(0.25, 0, -0.15), "Jaw": Vector3(0.35, 0, 0)})
	_go(B.STAGGER)


func _recover(seconds: float) -> void:
	_move_s = seconds
	_show_rings(false)
	_go(B.RECOVER)


## The grab: the held player is lifted in front of it for hold_s, then thrown.
func _tick_grab(delta: float) -> void:
	stand(delta, false)
	var g: Dictionary = kc.get("grab", {})
	if _grab.is_empty() or not grabs().has(_grab):
		grabs_broken += 1
		_grab = {}
		sfx("boss_roar_low", 0.0, 1.3)
		_stagger(float(g.get("broken_stagger_s", 1.2)), 1.0)
		return
	var p: Player = _grab["p"]
	drag_player(p, global_position + facing() * 1.3, 10.0, delta, 0.5)
	if _bt >= float(g.get("hold_s", 1.4)):
		var dir: Vector3 = throw_dir(facing(), -1.0 if _rng.randf() < 0.5 else 1.0)
		var held: Dictionary = _grab
		_grab = {}
		grab_release(held, "throw")
		throws += 1
		hit_player(p, float(g.get("throw_damage", 40)))
		p.apply_knockback(dir * float(g.get("throw_mps", 11.0)))
		p.apply_status(&"knockdown", float(g.get("throw_knockdown", 1.5)))
		attack_anim("swipe_double", 0.25)
		sfx("boss_roar_low", 4.0, 1.15)
		sfx("boss_hit_flesh", 4.0, 0.7, p.global_position + Vector3.UP)
		_set_move_pose({})
		_recover(float(g.get("recover", 0.9)))


func _on_grab_released(g: Dictionary, reason: String) -> void:
	last_grab_end = reason
	super._on_grab_released(g, reason)


## Dev / smoke: a grab on `p` now.
func debug_grab(p: Player) -> void:
	target = p
	_cds.erase("grab")
	_start("grab")


## Dev / smoke: one move now at the current target ("punch", "slam", "charge", "grab").
func debug_move(id: String) -> void:
	if not is_active():
		return
	_cds.erase(id)
	if bstate == B.ARRIVE:
		_pivot.position.y = 0.0
	_start(id)


func damage_taken_mult() -> float:
	return _stagger_mult if bstate == B.STAGGER else 1.0


# ---- what the squad's bots are told (BotBlackboard.add_danger, as the horse does)

func _blackboard() -> Object:
	var map: Node = get_tree().current_scene
	var squad: Object = map.get("squad") if map != null else null
	if squad == null or not squad.has_method("time"):
		return null
	var bb: Object = squad.get("blackboard")
	return bb if bb != null and bb.has_method("add_danger") else null


func _warn_lane(delta: float, length: float, half_width: float) -> void:
	_warn_t -= delta
	if _warn_t > 0.0:
		return
	_warn_t = 0.25
	var bb: Object = _blackboard()
	if bb == null:
		return
	var now: float = float(get_tree().current_scene.get("squad").call("time"))
	var n: int = int(ceil(length / (half_width * 1.5)))
	for i: int in n:
		bb.call("add_danger", global_position + _aim * (half_width + float(i) * half_width * 1.5), half_width + 0.6, 6.0, now + 0.8, "koloss_lane:%d:%d" % [get_instance_id(), i])


func _warn_disc(delta: float, at: Vector3, radius: float) -> void:
	_warn_t -= delta
	if _warn_t > 0.0:
		return
	_warn_t = 0.25
	var bb: Object = _blackboard()
	if bb != null:
		bb.call("add_danger", at, radius + 0.5, 6.0, float(get_tree().current_scene.get("squad").call("time")) + 0.8, "koloss_disc:%d" % get_instance_id())


## The bots' aim (BotAim._update_weak_point): the growth when `eye` is behind it and can see it, else null (the head).
func weak_point_for(eye: Vector3) -> Hitbox:
	if growth_box == null or not is_active():
		return null
	var to_eye: Vector3 = _flat(eye - global_position)
	if facing().dot(to_eye) > -0.35:
		return null
	return growth_box


# ================================================================== enrage, presentation

func _enrage_now() -> void:
	enraged = true
	enrage()
	sfx("boss_roar_low", 8.0, 0.75)
	if _eyes != null:
		(_eyes as BossFx.EyeGlow).color = EYE_HOT
		(_eyes as BossFx.EyeGlow).energy = 3.4
		(_eyes as BossFx.EyeGlow).lit = true
	if fx != null:
		fx.lights_flicker(2.0, 0.6)
		fx.shake_all(global_position, 0.6, 22.0)
	BossFx.burst("motes", global_position + Vector3.UP * 2.4, get_tree(), 2.0, 1.5)
	if event != null and event.has_method("say"):
		event.call("say", "koloss_enrage", self)
	print("[koloss] enraged at %.0f%% health" % (hp_fraction() * 100.0))


## The growth breathes violet (faster enraged; it flares when hit there).
func _tick_growth(delta: float) -> void:
	_pulse += delta * (2.4 if enraged else 1.1)
	var k: float = 0.5 + 0.5 * sin(_pulse * TAU * 0.5)
	if _growth_mat != null:
		_growth_mat.emission_energy_multiplier = lerpf(1.4, 3.6, k)
	if _growth_light != null:
		_growth_light.light_energy = lerpf(0.7, 2.0, k)


func _on_damaged(amount: float, limb: StringName, by_player: int, kind: StringName) -> void:
	super._on_damaged(amount, limb, by_player, kind)
	if limb == &"growth" and _growth_light != null and hit_feedback_kind(kind):
		_growth_light.light_energy = 4.0
		if ZombieGore.blood_allowed():
			Effects.gore_burst(growth_box.global_position, facing() * -1.0 + Vector3.UP * 0.3, false)


## Breath and a low growl now and then (not the Cousins' hum).
func _update_audio(delta: float) -> void:
	if not is_active():
		return
	_breath_t -= delta
	if _breath_t <= 0.0:
		_breath_t = _rng.randf_range(4.0, 7.0)
		sfx("boss_breath", -2.0, 0.6)


func _tele_glow() -> float:
	return 3.0 if bstate == B.TELEGRAPH else 0.0


# ================================================================== death

func _boss_die(limb: StringName, weapon_id: StringName, by_player: int, kind: StringName) -> void:
	_show_rings(false)
	_release_all_grabs("death")
	_grab = {}
	_move_rot.clear()
	_apply_pose()
	super._boss_die(limb, weapon_id, by_player, kind)
	_thud_done = false
	sfx("boss_bone_crack", 6.0, 0.55)
	sfx("boss_roar_low", 4.0, 0.6)
	var gp: Vector3 = growth_box.global_position if growth_box != null else global_position + Vector3.UP * 2.2
	BossFx.burst("motes", gp, get_tree(), 3.0, 1.6)
	if ZombieGore.blood_allowed():
		Effects.gore_burst(gp, -facing() + Vector3.UP * 0.8, true)
		Effects.gore_burst(global_position + Vector3.UP * 1.8, facing() + Vector3.UP * 0.4, true)
	if _growth_light != null:
		_growth_light.light_energy = 6.0
		var tw: Tween = create_tween()
		tw.tween_property(_growth_light, "light_energy", 0.0, 3.0)
	if _eyes != null:
		var e: BossFx.EyeGlow = _eyes as BossFx.EyeGlow
		var tw2: Tween = create_tween()
		tw2.tween_property(e, "energy", 0.0, 2.0)
		tw2.tween_callback(func() -> void:
			if is_instance_valid(e):
				e.lit = false)
	print("[koloss] down (round %d, %.0f s after it came up)" % [RoundManager.current_round, spawn_t])


## It pitches forward onto its face, slowly: no ragdoll, a body that size falls like a tree.
func _start_authored_death() -> void:
	_tree_play("Death", "death_faceplant", 0.7)


func _hold_after() -> float:
	return ZombieClips.DEATH_SECONDS / 0.7 + 0.1


func _death_tick(_delta: float) -> void:
	if not _thud_done and _death_t >= ZombieClips.DEATH_SECONDS / 0.7 * 0.7:
		_thud_done = true
		var at: Vector3 = global_position + facing() * 1.8
		sfx("boss_stomp", 10.0, 0.45, at)
		BossFx.burst("dust", at + Vector3.UP * 0.2, get_tree(), 3.5, 2.2)
		Effects.dust_puff(at + Vector3.UP * 0.05, "ground", 18)
		if fx != null:
			fx.shake_all(at, 1.0, 26.0)
		if ZombieGore.blood_allowed():
			Effects.gore_burst(at + Vector3.UP * 0.4, Vector3.UP + facing() * 0.5, true)


## The fail-safe: it sinks back into the ground (the base sinks the pivot); the round's director says when it returns.
func _on_retreat() -> void:
	_show_rings(false)
	sfx("boss_roar_low", 2.0, 0.7)
	BossFx.burst("dust", global_position + Vector3.UP * 0.3, get_tree(), 3.0, 2.0)
	Effects.dirt_burst(global_position + Vector3.UP * 0.1, "earth", 1.6, Vector3.UP, 20)
