class_name ZipLineFoot
extends Interactable
## T-292 (the owner: "make sure you can go up the ziplines aswell"): the use spot at a zip line's low post. Holding Use
## there hangs the player from the trolley and the line's winch hauls them up to the tower deck (ZipLine.ride with
## up = true). Made by its ZipLine; it only forwards.

var line: ZipLine = null


func _ready() -> void:
	interact_size = Vector3(1.6, 1.9, 1.6)
	interact_offset = Vector3(0, 0.95, 0)
	super._ready()


func get_prompt(player: Player) -> String:
	if line == null or not is_instance_valid(line):
		return ""
	if not line.is_open():
		return line.locked_text
	if not line.can_ride_up(player, false):
		return ""
	return "Hold [%s] to ride the zip line %s" % [prompt_key(&"interact"), line.up_target]


func can_interact(player: Player) -> bool:
	return line != null and is_instance_valid(line) and line.can_ride_up(player, true)


func hold_time(_player: Player) -> float:
	return 0.35


func interact(player: Player) -> void:
	if can_interact(player):
		line.ride(player, true)


func net_local() -> bool:
	return true
