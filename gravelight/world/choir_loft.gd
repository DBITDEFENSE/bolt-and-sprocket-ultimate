extends Node3D
## The host observes the landing. A client climbs locally, so a signal from the
## ladder alone would miss the first person up when the host stays in the nave.
const LANDING := Vector3(9.75, 4.2, -43.1)
const ORGAN := Vector3(9.65, 4.23, -47.25)
const AISLE := Vector3(12.35, 0.05, -46.8)
const FLAG := &"choir_awakened"

var map: MapRoot
var boss: Foreman
var lamp := OmniLight3D.new()
var away := 0.0
var check_in := 0.0


func _ready() -> void:
	map = get_parent() as MapRoot
	# The top lamp is hidden behind the deck from the nave. Light the
	# rungs independently so the route reads before the climb starts.
	var guide := OmniLight3D.new()
	guide.position = Vector3(11.67, 2.73, -44.13)
	guide.light_color = Color("ffc47d")
	guide.light_energy = 3.0
	guide.omni_range = 4.6
	guide.distance_fade_enabled = true
	guide.distance_fade_begin = 12.0
	guide.distance_fade_length = 6.0
	add_child(guide)
	Props.lantern(self, Vector3(10.41, 2.73, -44.13), 3.98)
	Props.obox(self, Vector3(10.83,3.73,-44.53), Vector3(0.085,0.28,1.23), "beam")
	var plate := Interactable.add_label(self, "CHOIR LOFT", Vector3(10.88,3.73,-44.53), 37, Color("ffe2ab"))
	plate.rotation.y = PI/2
	lamp.position = Vector3(10.26, 5.92, -44.02)
	lamp.light_color = Color("ffba69")
	lamp.light_energy = 2.6
	lamp.omni_range = 6.25
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 17.0
	lamp.distance_fade_length = 6.0
	add_child(lamp)
	set_physics_process(Net.is_authority())


func _physics_process(delta: float) -> void:
	check_in -= delta
	if check_in > 0.0 or not GameState.is_zone_open(&"KIRCHE"):
		return
	check_in = 0.1
	var awake := GameState.has_flag(FLAG)
	if awake and (not is_instance_valid(boss) or boss.gone or boss.hp <= 0.0):
		set_physics_process(false)
		return
	for p: Player in map.players.values():
		if not is_instance_valid(p) or not p.is_alive() or p.spectating:
			continue
		var at := p.global_position
		if not awake:
			if p.carry is Horse or p.carry is Motorcycle:
				at = p.carry.global_position
			elif p.carry != null:
				continue
			if arrived(p, at):
				return
		elif at.y > 3.4 and at.x >= 7.4 and at.x < 11.7 and at.z < -41.7 and at.z > -52.0:
			away = 0.0
			return
	if not awake:
		return
	# The Foreman cannot use a human ladder. Do not strand a round-counting
	# enemy upstairs when everyone escapes. He drops to the open centre aisle.
	away += check_in
	if away >= 2.5:
		if boss.global_position.y > 3.4:
			boss.global_position = AISLE
			boss.velocity = Vector3.ZERO
			boss.reset_physics_interpolation()
			AudioDirector.play_3d("boss_stomp", AISLE)
			Net.sfx_all("boss_stomp", AISLE)
		set_physics_process(false)


func arrived(p: Player, at: Vector3) -> bool:
	if not Net.is_authority() or GameState.has_flag(FLAG) or not GameState.is_zone_open(&"KIRCHE"):
		return false
	if p.is_bot or p.is_companion or p.noclip or not p.is_alive() or p.spectating:
		return false
	# Ignore a body still on the rungs or passing beneath the deck.
	if at.x >= 10.1 or absf(at.y - LANDING.y) >= 0.16 or at.distance_squared_to(LANDING) >= 1.0:
		return false
	_awaken(p)
	return true


func _awaken(p: Player) -> void:
	boss = map.director.summon_boss(&"foreman", ORGAN) as Foreman
	if boss == null:
		return
	GameState.set_flag(FLAG)
	boss.ambush(p.global_position)
	_net_toll()
	Net.mirror(self, &"_net_toll")


func _net_toll() -> void:
	AudioDirector.play_3d("amb_church_bell_far", ORGAN, 0.0, 0.0)
	lamp.light_energy = 0.0
	lamp.light_color = Color("dd5736")
	var tween := create_tween()
	tween.tween_interval(0.33)
	tween.tween_property(lamp, "light_energy", 4.2, 0.18)
	tween.tween_property(lamp, "light_color", Color("ffba69"), 2.2)
	tween.parallel().tween_property(lamp, "light_energy", 2.6, 2.2)
