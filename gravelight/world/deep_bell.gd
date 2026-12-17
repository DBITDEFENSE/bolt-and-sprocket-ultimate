extends Interactable
## The Drowned Bell. The squad shares the ritual, each survivor chooses when
## to take their own prize. All durable state rides in the match flag snapshot.
const CHAPEL := &"deep_bell_chapel"
const SIDINGS := &"deep_bell_sidings"
const ECHOES := &"deep_bell_echoes"
const GOAL := 5
const REWARD := &"totenglocke"
const PLACES := [
	[Vector3(21.23, -10, 10.91), 0.92, -90.0, "I   •   CHAPEL"],
	[Vector3(18, -19, 21.28), 0.8, 180.0, "II   •   SIDINGS"],
	[Vector3(26, -27, 8), 1.16, 0.0, "III   •   THE BOTTOM"],
]

var stage: int
var bell: Node3D
var crystal: MeshInstance3D
var glow: StandardMaterial3D
var last_active := false
var light: OmniLight3D


static func claim_key(pid: int) -> StringName:
	return StringName("deep_bell_claim_%d" % pid)


static func echoes() -> int:
	return int(GameState.flags.get(ECHOES, 0))


static func step() -> int:
	if not GameState.has_flag(CHAPEL):
		return 0
	if not GameState.has_flag(&"deep_lit_once"):
		return 1
	if not GameState.has_flag(SIDINGS):
		return 2
	if echoes() < GOAL and not GameState.has_flag(&"deep_cache"):
		return 3
	return 4


static func task(pid: int) -> String:
	if GameState.has_flag(claim_key(pid)):
		return ""
	match step():
		0: return "Ring the bell at the Smugglers’ Chapel altar"
		1: return "Take the lift down and restore power in Pump Hall"
		2: return "Follow the rails east and ring the Sidings bell"
		3: return "Echoes  %d / %d    •    Kill enemies below or break the Cache seal" % [echoes(), GOAL]
	return "Take the last shaft down and claim Totenglocke at the Bottom"


func _ready() -> void:
	interact_offset = Vector3.UP * (float(PLACES[stage][1]) + 0.61)
	interact_size = Vector3(1.05, 1.32, 1.05)
	super._ready()
	if stage == 0:
		GLBus.enemy_killed_at.connect(_on_kill)


func _on_kill(_enemy: StringName, at: Vector3, pid: int) -> void:
	if not Net.is_authority() or pid <= 0 or at.y >= -6.5 or not GameState.has_flag(CHAPEL):
		return
	if echoes() < GOAL and not GameState.has_flag(&"deep_cache"):
		GameState.set_flag(ECHOES, echoes() + 1)


func build_greybox() -> void:
	var frame := Node3D.new()
	frame.name = "Visual"
	frame.position.y = PLACES[stage][1]
	add_child(frame)
	if stage == 1:
		Props.obox(frame, Vector3(0,-0.4,0), Vector3(1.0,0.8,0.62), "beam")
	for side: float in [-1.0, 1.0]:
		Props.obox(frame,Vector3(side * 0.4,0.48,0),Vector3(0.085,0.96,0.14),"iron")
	Props.obox(frame,Vector3(0,0.96,0),Vector3(1.03,0.12,0.19),"beam")
	Props.obox(frame,Vector3(0,0.09,0),Vector3(1.08,0.18,0.24),"iron")
	var plate := Interactable.add_label(frame, PLACES[stage][3], Vector3(0,0.095,0.126), 19, Color("f3d593"))
	plate.rotation.y = 0.0
	preload("res://gravelight/world/deep_solids.gd").collect(self, frame)
	Props.bake(frame)
	bell = Node3D.new()
	bell.position.y = 0.91
	frame.add_child(bell)
	Props.cyl(bell,Vector3(0,-0.1,0),0.06,0.21,"iron")
	Props.ball(bell,Vector3(0,-0.26,0),Vector3(0.41,0.34,0.41),"brass")
	for i in 5:
		Props.cyl(bell,Vector3(0,-0.31-i*0.055,0),0.20+0.006*i*i,0.065,"brass")
	Props.cyl(bell,Vector3(0,-0.415,0),0.24,0.032,"iron")
	Props.bake(bell)
	crystal = Props.ball(bell,Vector3(0,-0.605,0),Vector3(0.15,0.17,0.15),"salt_crystal")
	glow = StandardMaterial3D.new()
	glow.emission_enabled = true
	crystal.material_override = glow
	light = OmniLight3D.new()
	light.position = Vector3(0,0.57,0.37)
	light.light_energy = 0.78
	light.omni_range = 2.1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 6
	light.distance_fade_length = 3
	frame.add_child(light)
	_set_glow(false)


func _set_glow(active: bool) -> void:
	last_active = active
	glow.albedo_color = Color("79e2ce") if active else Color("ffc265")
	glow.emission = glow.albedo_color
	light.light_color = glow.albedo_color
	glow.emission_energy_multiplier = 1.7


func refresh(pid: int) -> void:
	var active := GameState.has_flag([CHAPEL, SIDINGS, claim_key(pid)][stage])
	if active != last_active:
		_set_glow(active)


func can_interact(p: Player) -> bool:
	if p == null or p.is_bot or p.spectating or not p.is_alive() or p.downed or p.carry != null:
		return false
	if stage == 2 and (GameState.has_flag(claim_key(p.player_id)) or p.weapons == null):
		return false
	return step() == stage * 2


func get_prompt(p: Player) -> String:
	if not can_interact(p):
		return task(p.player_id) if p != null else ""
	var action := "Ring the Drowned Bell"
	if stage == 2:
		action = "Claim Totenglocke"
		if p.weapons.find_weapon_base(REWARD) != null:
			action = "Refill Totenglocke"
		elif p.weapons.slots.size() >= p.weapons.max_slots():
			action += "  •  Replaces held weapon"
	return "Hold [%s]   %s" % [prompt_key(&"interact"), action]


func hold_time(_p: Player) -> float:
	return 1.1 if stage == 2 else 0.65


func interact(p: Player) -> void:
	if not Net.is_authority() or not can_interact(p) or p.global_position.distance_to(global_position) > 3.2:
		return
	if stage == 2:
		var held := p.weapons.find_weapon_base(REWARD)
		GameState.set_flag(claim_key(p.player_id))
		p.weapons.give_weapon(held.id if held != null else REWARD)
	else:
		GameState.set_flag(CHAPEL if stage == 0 else SIDINGS)
	_toll()
	Net.mirror(self, &"_toll")


func _toll() -> void:
	AudioDirector.play_3d("totenglocke_great" if stage == 2 else "totenglocke_toll", global_position, -5.0)
	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	for angle: float in [0.48, -0.33, 0.21, -0.11, 0.0]:
		swing.tween_property(bell, "rotation:z", angle, 0.16)
