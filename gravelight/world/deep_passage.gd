extends LadderClimb
## A purchase is shared. Movement belongs to the owning peer, as on the bar ladder.
var route: String
var price: int
var deep: Node
var hatch_top := false

func _ready() -> void:
	super._ready()
	remove_from_group(&"ladders") # available to bots through the Deep's gated routes
	interact_size = Vector3(1.55,2.1,1.3)
	if hatch_top:
		# Aim at the cover, not the empty air over the adjacent exit pad.
		interact_size = Vector3(1.8,0.84,1.8)
		interact_offset = Vector3.UP * 0.4
		area.get_child(0).position = interact_offset
	(area.get_child(0).shape as BoxShape3D).size = interact_size

func _open() -> bool:
	return deep.available(route)

func net_local() -> bool:
	return false

func get_prompt(p: Player) -> String:
	if not deep.permitted(route):
		return deep.lock_prompt(route)
	if not _open():
		if route == "dynamo":
			return "Sealed from the other side"
		if price == 0:
			return "Blast the marked wall with grenades or a demolition charge"
		if not down:
			return "Bolted from above"
		if route in ["well", "ossuary", "lift"]:
			return "Hold [%s]   %s   /   %s   \u2022   Totenglocke quest" % [prompt_key(&"interact"), target, price_str(p,price)]
		return "Hold [%s] to open %s · %s" % [prompt_key(&"interact"), target, price_str(p,price)]
	return "Hold [%s] to %s %s" % [prompt_key(&"interact"),"descend" if down else "ascend",target]

func can_interact(p: Player) -> bool:
	return p != null and p.can_be_caught() and not p.downed and deep.permitted(route) and (_open() or (price > 0 and down))

func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p) or p.global_position.distance_to(global_position)>3.25:
		return
	if not _open():
		if not try_purchase(p,StringName("deep_"+route),price):
			return
		GameState.set_flag(StringName("deep_"+route))
	deep.trip(self,p)
	_net_ride(p.player_id)
	Net.mirror(self,&"_net_ride",[p.player_id])

func _net_ride(pid: int) -> void:
	var p: Player = deep.map.players.get(pid)
	if p != null and (p.is_local or p.is_bot) and p.carry == null:
		climb(p)
		if route == "lift":
			AudioDirector.play_3d("ore_cart_rumble",global_position,1.0)

func _tick(pid: Variant, st: Dictionary, delta: float) -> void:
	var p: Player = st.p
	# A down can clear the carry before the ladder receives its next tick.
	# Resolve onto a landing in either order, never into solid rock.
	if is_instance_valid(p) and p.downed and (p.carry == self or p.carry == null):
		p.global_position = to_pos if float(st.t) > ride_seconds(st.from.y)/2 else st.from
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
	super._tick(pid,st,delta)
	if is_instance_valid(p) and p.carry == self and p.is_local:
		p.carry_roll *= p.camera_motion_scale()
		p.carry_head *= p.camera_motion_scale()
		p.carry_pitch *= p.camera_motion_scale()
