class_name FlakEmplacement
extends Interactable
## UPDATE 29 (T-394): one flak emplacement of Map 0's flak line (data/gravelight/flak_line.json; the rules in
## FlakLine). Until it is bought it is a tarpaulin over a gun in a ring of sandbags with a price board: Use (hold) at
## the board buys it for the table's price (Economy.spend on the host, as every purchase: a client's hold reaches the
## host through Player.use_interactable). Bought, it has its own crew and stays for the match:
##   no ship      the barrels rest pointing up
##   a visit      it takes a live part of the current phase's kind it can bear on (FlakLine.pick: one in a
##                searchlight's beam first, else the nearest), turns its barrels onto the led aim at track_deg_s and
##                fires salvos of time-fused shells; a shell that bursts on its part does `damage` through
##                JetTargets.hit (kind flak) on the HOST, so the part's armour by phase, the beam's bonus and the
##                co-op rules all hold exactly as for the airfield's free gun
##   manned       a human takes over the same mount and the crew resumes when the player leaves
## Every peer runs the same aim and draws its own tracers and bursts (pooled: nothing is allocated per shot); only
## the host's shells hurt. A bought emplacement is a GameState flag, so clients and late joiners see it bought.
## Solid: the ring and the gun are a StaticBody3D on the world layer (cover; bodies slide round it).

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const GROUP: StringName = &"flak_emplacements"

var spot: Dictionary = {}                # the table's row (id, label, pos, y, front_deg)
var spot_id: String = ""
var bought: bool = false
var buyer_id: int = 0                    # who bought it (0: the console, the launcher, a late joiner's catch-up)
var yaw: float = 0.0                     # the barrels' world yaw (radians, 0 = -Z)
var pitch: float = 0.0                   # and elevation
var target: Node3D = null                # the part it is on
var shots: int = 0                       # shells fired (this machine)
var shell_hits: int = 0                  # shells that burst on their part (this machine)
var damage_done: float = 0.0             # host: health its shells took off parts
var fx_on: bool = true                   # tracers, bursts, the flash and the sound (a fast simulation turns them off)
var model: FlakEmplacementModel = null
var manual: TotenvogelStation
var _manual_shots: int = 0
var _manual_marker: Label3D
var marker_id: int = -1
var _c: Dictionary = {}
var _g: Dictionary = {}
var _ship: Node3D = null
var _ship_t: float = 0.0
var _dmg_k: float = 1.0                  # the damage factor for the ship it found (FlakLine.damage_scale: the ship's health scale)
var _retarget_t: float = 0.0
var _cool: float = 0.0
var _salvo_i: int = 0
var _barrel: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _s_pos: PackedVector3Array = PackedVector3Array()
var _s_vel: PackedVector3Array = PackedVector3Array()
var _s_life: PackedFloat32Array = PackedFloat32Array()   # < 0: a free slot
var _s_tgt: Array = []
var _s_live: int = 0
var _grounded: bool = false


func _ready() -> void:
	_c = FlakLine.cfg()
	_g = FlakLine.sec("gun", _c)
	var m: Dictionary = FlakLine.sec("model", _c)
	spot_id = str(spot.get("id", name))
	var p2: Vector2 = R.v2(spot.get("pos", [0.0, 0.0]))
	position = Vector3(p2.x, float(spot.get("y", 0.0)), p2.y)
	# local -Z is the front (the side the price board and the buyer are on); front_deg 0 = south (+z), 90 = east
	rotation.y = deg_to_rad(float(spot.get("front_deg", 0.0))) + PI
	interact_size = R.v3(m.get("use_size", [1.6, 1.5, 1.1]), Vector3(1.6, 1.5, 1.1))
	interact_offset = Vector3(0.0, interact_size.y * 0.5, -float(m.get("use_m", 3.05)))
	yaw = rotation.y
	pitch = 0.0
	_rng.seed = hash("%d:%s" % [int(_g.get("seed", 394)), spot_id])
	_alloc()
	super._ready()
	add_to_group(GROUP)
	_build_solid(m)
	# Identical node paths on all peers, even if the purchase flag arrives late.
	# The emplacement already supplies the model, collision and interaction area.
	manual = TotenvogelStation.new()
	manual.name = "Manual"
	manual.embedded = true
	manual.rotation.y = PI
	manual.custom_seat = Vector3(0, float(m.get("collider_h_m", 1.15)) + 0.02, float(m.get("pedestal_r_m", 1.1)) + 0.45)
	add_child(manual)
	set_physics_process(false)
	GLBus.flag_changed.connect(_on_flag)
	if bool(GameState.flags.get(FlakLine.flag_of(spot_id, _c), false)):
		_apply_bought(0, false)
	_mark.call_deferred()


func build_greybox() -> void:
	model = FlakEmplacementModel.new()
	model.name = "Model"
	model.setup(_c, hash(spot_id))
	add_child(model)
	model.set_bought(false)
	model.set_aim(0.0, 0.0)


func _alloc() -> void:
	var n: int = maxi(4, int(_g.get("pool", 16)))
	_s_pos.resize(n)
	_s_vel.resize(n)
	_s_life.resize(n)
	_s_tgt.resize(n)
	for i: int in n:
		_s_life[i] = -1.0
		_s_tgt[i] = null


## The ring and the gun as solids on the world layer (a body slides round a cylinder; nothing to catch on).
func _build_solid(m: Dictionary) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	for spec: Array in [[float(m.get("ring_r_m", 2.6)) + float(m.get("bag_w_m", 0.45)), float(m.get("collider_h_m", 1.15))],
			[float(m.get("pedestal_r_m", 1.1)), float(m.get("pedestal_h_m", 2.0))]]:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = float(spec[0])
		cyl.height = float(spec[1])
		cs.shape = cyl
		cs.position = Vector3(0.0, float(spec[1]) * 0.5, 0.0)
		body.add_child(cs)
	add_child(body)


## Where the buyer stands (in front of the price board, on the ground).
func stand_point() -> Vector3:
	return global_position + front() * float(FlakLine.sec("model", _c).get("stand_m", 4.3))


## The flat unit vector out of the ring's opening.
func front() -> Vector3:
	return (global_basis * Vector3(0.0, 0.0, -1.0)).normalized()


# ================================================================== the minimap

func _mark() -> void:
	var tell: Dictionary = FlakLine.sec("tell", _c)
	if not bool(tell.get("minimap", true)) or not is_inside_tree():
		return
	var ms: MapState = MapState.current()
	if ms == null or ms.data == null:
		return
	var col: Vector3 = R.v3(tell.get("mark_color", [0.85, 0.72, 0.38]), Vector3(0.85, 0.72, 0.38))
	marker_id = ms.add_marker({"pos": global_position, "kind": "buy", "label": _mark_label(), "color": Color(col.x, col.y, col.z), "owner": 0, "target": "me"})


func _mark_label() -> String:
	# (the world label over a mark is cut at 24 letters, WorldMarks.label_text: both forms stay under that)
	var label: String = str(spot.get("label", "Flak gun"))
	if bought:
		return str(spot.get("label_bought", "%s (%s)" % [label, str(FlakLine.sec("tell", _c).get("mark_bought", "crewed"))]))
	return label


func _update_mark() -> void:
	var ms: MapState = MapState.current()
	if ms != null and marker_id >= 0:
		ms.update_marker(marker_id, {"label": _mark_label(), "kind": "note" if bought else "buy"})


# ================================================================== buying

func needs_power() -> bool:
	return bool(_c.get("needs_power", false)) and not GameState.power_on


func get_prompt(player: Player) -> String:
	if bought:
		if engaged_ship() != null:
			if manual.operator_id != 0:
				return "Flak gun in use"
			return "Hold [%s] to man the flak gun" % prompt_key(&"interact")
		return str(_c.get("prompt_bought", ""))
	if needs_power():
		return str(_c.get("prompt_power", ""))
	return str(_c.get("prompt", "Hold [%s] to crew the flak emplacement [%s]")) % [prompt_key(&"interact"), price_str(player, FlakLine.price(_c))] \
		+ "\n" + str(_c.get("prompt_small", ""))


func can_interact(player: Player) -> bool:
	if not bought:
		return not needs_power()
	if player == null or player.is_bot or engaged_ship() == null or not manual.can_interact(player):
		return false
	# The host validates the client's use at the rim, not the distant centre.
	var reach := float(GLData.table("player").get("interact", {}).get("range", 2.8))
	return player.global_position.distance_to(global_position) <= absf(interact_offset.z) + reach + interact_size.z * 0.5


func hold_time(_player: Player) -> float:
	if bought:
		return manual.hold_time(_player)
	return float(_c.get("hold_s", 1.0))


func interact(player: Player) -> void:
	if not Net.is_authority() or player == null or not can_interact(player):
		return
	if bought:
		manual.interact(player)
		return
	if try_purchase(player, StringName(str(_c.get("item_id", "flak_emplacement"))), FlakLine.price(_c)):
		buy(player.player_id)


## Host: it is crewed from now on (the price was charged by the caller; the console and the launcher charge none).
func buy(pid: int) -> void:
	if not Net.is_authority() or bought:
		return
	_apply_bought(pid, true)
	GameState.set_flag(FlakLine.flag_of(spot_id, _c), true)
	if Net.replicating():
		Net.mirror(self, &"net_bought", [pid])
	print("[flakline] %s crewed (bought by %d; %d on the line)" % [spot_id, pid, _line_count()])


func net_bought(pid: int) -> void:
	if not Net.is_authority():
		_apply_bought(pid, true)


## A client (and a late joiner): the host's flags say it is bought.
func _on_flag(flag: StringName, value: Variant) -> void:
	if not bought and bool(value) and flag == FlakLine.flag_of(spot_id, _c):
		_apply_bought(0, false)


func _line_count() -> int:
	var fl: FlakLine = get_parent() as FlakLine
	return fl.bought_count() if fl != null else int(bought)


## `live`: it was bought just now (the Tower says so); false for a catch-up from the flags.
func _apply_bought(pid: int, live: bool) -> void:
	if pid != 0:
		buyer_id = pid
	if not bought:
		bought = true
		# The price board is on one side only. Once purchased, let the player
		# reach the controls from any side of the sandbag ring.
		var reach := BoxShape3D.new()
		var diameter := 2.0 * absf(interact_offset.z)
		reach.size = Vector3(diameter * tan(PI / 8.0), 2.0, diameter)
		for i in 4:
			var use := CollisionShape3D.new()
			use.shape = reach
			use.position.y = reach.size.y * 0.5
			use.rotation.y = i * PI / 4.0
			area.add_child(use)
		_manual_marker = add_label(self, "[%s]  FLAK" % prompt_key(&"interact"), Vector3.UP * 3.5, 42, Hud.SCRIP_COL, SurfaceText.FLOAT)
		_manual_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_manual_marker.visibility_range_end = 36.0
		_manual_marker.hide()
		pitch = deg_to_rad(float(_g.get("idle_elev_deg", 68.0)))
		if model != null:
			model.set_bought(true)
			model.set_aim(yaw - global_rotation.y, pitch)
		set_physics_process(true)
		_update_mark()
	if live:
		var fl: FlakLine = get_parent() as FlakLine
		if fl != null:
			fl.on_bought(self)


# ================================================================== the gun

func muzzle() -> Vector3:
	return global_position + R.v3(_g.get("muzzle", [0.0, 1.55, 0.0]), Vector3(0.0, 1.55, 0.0))


func aim_forward() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, -1.0)).normalized()


## The ship it would fire on now: up, not down and not leaving.
func engaged_ship() -> TotenvogelShip:
	# 2026-12-11 cleanup: validity first; casting a freed ship is a script error (one a tick in the owner's logs)
	if not is_instance_valid(_ship):
		return null
	var s: TotenvogelShip = _ship as TotenvogelShip
	if s == null or s.is_queued_for_deletion() or s.departing or s.phase >= R.DOWN:
		return null
	return s


func _physics_process(delta: float) -> void:
	if not _grounded:
		_grounded = true
		_snap_to_ground()
	step(delta)


## The floor under it (once, on the first physics frame: the table's y is the probed height, this is the check).
func _snap_to_ground() -> void:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 30.0, global_position + Vector3.DOWN * 20.0, 1)   # literal-ok: a ray through the spot, the world layer
	var solid: Node = get_node_or_null(^"Solid")
	if solid is CollisionObject3D:
		q.exclude = [(solid as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and absf((hit["position"] as Vector3).y - global_position.y) < 1.5:   # literal-ok: a floor near the table's height, not a roof over it
		global_position.y = (hit["position"] as Vector3).y


## One tick of a bought emplacement: its shells, its target, its barrels, its fire.
# The ship always owns the battery while it is attackable. Between raids,
# paid guns screen a flight against real airborne hostiles only.
func _screen_safe(at: Vector3) -> bool:
	var cfg: Dictionary = GLData.table("vehicle_bots").front_flak
	return preload("res://gravelight/bots/front_pilot.gd").clear_shot(muzzle(),at,JetBotPilot.friend_points(get_tree(),null),float(cfg.clearance_m)) and JetTargets.line_clear(self,muzzle(),at)

func _screen_target() -> Node3D:
	if not is_inside_tree():
		return null
	var h := JetHub.find(get_tree())
	var transport := get_tree().get_first_node_in_group(&"front_bomber")
	if (h == null or not h.any_flight()) and (transport == null or not transport.active_flight()):
		return null
	var cfg: Dictionary = GLData.table("vehicle_bots").front_flak
	var best := float(cfg.range_m)
	var chosen: Node3D
	for d: Node3D in get_tree().get_nodes_in_group(&"nachtmahr"):
		if not JetTargets.alive(d) or d.global_position.y < muzzle().y+float(cfg.min_height_m):
			continue
		var distance := muzzle().distance_to(d.global_position)
		if distance < best and _screen_safe(d.global_position):
			chosen = d
			best = distance
	return chosen


func step(delta: float) -> void:
	if not bought or delta <= 0.0:
		return
	if _s_live > 0:
		_step_shells(delta)
	_ship_t -= delta
	if _ship_t <= 0.0 or (_ship != null and not is_instance_valid(_ship)):
		_ship_t = float(_g.get("ship_poll_s", 1.0))
		_ship = FlakLine.ship_of(get_tree()) if is_inside_tree() else null
		_dmg_k = FlakLine.damage_scale((_ship as TotenvogelShip).humans, _c) if _ship is TotenvogelShip else 1.0
	var want_yaw: float = yaw
	var want_pitch: float = deg_to_rad(float(_g.get("idle_elev_deg", 68.0)))
	var lead: Vector3 = Vector3.ZERO
	var s: TotenvogelShip = engaged_ship()
	var encounter: Node = s.encounter if s != null else null
	if manual.encounter != encounter:
		if encounter == null:
			if Net.is_authority() and manual.operator_id != 0:
				manual.leave()
			manual.release_all()
			manual.set_physics_process(false)
		manual.encounter = encounter
	_manual_marker.visible = encounter != null and manual.operator_id == 0
	if manual.operator_id != 0:
		# Let the crew's last shells finish, but never fire two streams.
		target = null
		_retarget_t = 0.0
		yaw = manual.yaw
		pitch = manual.pitch
		if model != null:
			model.set_aim(yaw - global_rotation.y, pitch)
			if fx_on:
				model.step_fx(delta)
				if _manual_shots != manual.shots:
					model.flash(manual.shots % 4)
					_manual_shots = manual.shots
		return
	_retarget_t -= delta
	if s != null:
		if _retarget_t <= 0.0 or not JetTargets.alive(target) or target is Nachtmahr:
			_retarget_t = float(_g.get("retarget_s", 0.5))
			target = FlakLine.pick(muzzle(), s.parts, s.phase, s.lit_fn, _c)
	else:
		if not JetTargets.alive(target) or not target is Nachtmahr:
			target = null
		if _retarget_t <= 0.0:
			_retarget_t = float(_g.get("retarget_s", 0.5))
			target = _screen_target()
	if target != null:
		var vel: Vector3 = s.vel if s != null else JetTargets.info(target).vel
		lead = R.lead_point(muzzle(), target.global_position, vel, float(_g.get("shell_mps", 620.0)), float(_g.get("lead", 1.0)))
		var a: Vector2 = TotenvogelStation.aim_of(muzzle(), lead)
		want_yaw = a.x
		want_pitch = a.y
	var rate: float = deg_to_rad(float(_g.get("track_deg_s", 28.0))) * delta
	yaw = wrapf(yaw + clampf(wrapf(want_yaw - yaw, -PI, PI), -rate, rate), -PI, PI)
	pitch = move_toward(pitch, want_pitch, rate)
	if model != null:
		model.set_aim(yaw - global_rotation.y, pitch)
		if fx_on:
			model.step_fx(delta)
	# the salvo: `salvo` shells shell_gap_s apart, then salvo_gap_s (the timer carries its remainder: the rate is the
	# table's at any frame rate)
	_cool -= delta
	if _cool > 0.0:
		return
	if target == null or aim_forward().angle_to((lead - muzzle()).normalized()) > deg_to_rad(float(_g.get("fire_cone_deg", 2.5))):
		_cool = 0.0
		return
	if target is Nachtmahr and not _screen_safe(lead):
		_cool = float(_g.get("retarget_s", 0.5))
		return
	_fire(target, lead)
	_salvo_i += 1
	if _salvo_i >= maxi(1, int(_g.get("salvo", 4))):
		_salvo_i = 0
		_cool += float(_g.get("salvo_gap_s", 2.6))
	else:
		_cool += float(_g.get("shell_gap_s", 0.12))


func _fire(part: Node3D, lead: Vector3) -> void:
	shots += 1
	_barrel = (_barrel + 1) % maxi(1, int(_g.get("salvo", 4)))
	var fwd: Vector3 = aim_forward()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(fwd).normalized()
	var from: Vector3 = muzzle() + fwd * float(_g.get("barrel_len_m", 2.2))
	var to: Vector3 = lead + FlakLine.scatter(_rng.randf(), _rng.randf(), right, up, _c)
	var mps: float = maxf(1.0, float(_g.get("shell_mps", 620.0)))
	for i: int in _s_life.size():
		if _s_life[i] < 0.0:
			_s_pos[i] = from
			_s_vel[i] = (to - from).normalized() * mps
			_s_life[i] = from.distance_to(to) / mps   # the fuse: it bursts at its aim point
			_s_tgt[i] = part
			_s_live += 1
			break
	if fx_on:
		if model != null:
			model.flash(_barrel)
		var key: String = str(FlakLine.sec("sounds", _c).get("fire", ""))
		if key != "" and AudioDirector.has_sound(key):
			AudioDirector.play_3d(key, from, float(FlakLine.sec("sounds", _c).get("fire_db", -3.0)))


func _step_shells(delta: float) -> void:
	var host: bool = Net.is_authority()
	for i: int in _s_life.size():
		if _s_life[i] < 0.0:
			continue
		var p0: Vector3 = _s_pos[i]
		var step_s: float = minf(delta, _s_life[i])
		var p1: Vector3 = p0 + _s_vel[i] * step_s
		_s_pos[i] = p1
		_s_life[i] -= delta
		var part: Node3D = _s_tgt[i] as Node3D if is_instance_valid(_s_tgt[i]) else null
		var on_part: bool = false
		if part != null and is_instance_valid(part) and bool(part.call(&"is_alive")):
			var pr: float = float(JetTargets.info(part).radius) if part is Nachtmahr else float(R.part_cfg(StringName(str(part.get(&"kind")))).get("radius", 4.0))
			on_part = FlakLine.bursts_on(p0, p1, part.global_position, pr, _c)
		if on_part:
			shell_hits += 1
			if host:
				var before: float = float(part.get(&"hp"))
				JetTargets.hit(part, float(_g.get("damage", 10.5)) * _dmg_k, buyer_id, &"flak")
				damage_done += maxf(0.0, before - float(part.get(&"hp")))
		if on_part or _s_life[i] <= 0.0:
			_s_life[i] = -1.0
			_s_tgt[i] = null
			_s_live -= 1
			if fx_on and model != null:
				model.burst(p1)
				model.tracer(i, p1, Vector3.ZERO, false)
		elif fx_on and model != null:
			model.tracer(i, p1, _s_vel[i], true)
