class_name ZipLineFoot
extends Interactable
## T-292 (the owner: "make sure you can go up the ziplines aswell"): the use spot at a zip line's low post. Holding Use
## there hangs the player from the trolley and the line's winch hauls them up to the tower deck (ZipLine.ride with
## up = true). Made by its ZipLine; it only forwards.
## T-294 (the owner: "make it so the player can go up or down ziplines to the watch tower"): the use box reaches over
## the post itself (a player who walks up to the post and looks at it was refused: the post stood between the eye and
## the box, and the Use cone wants a clear line; a hit inside the thing's own box counts as clear), and while the deck
## up there is shut the post says why instead of offering nothing.

const PAD: float = 1.6            # the box's width round the landing and the post (m)

var line: ZipLine = null


func _ready() -> void:
	interact_size = Vector3(PAD, 1.9, PAD)
	interact_offset = Vector3(0, 0.95, 0)
	if line != null:
		var d: Vector3 = line.end_pos - line.to_pos   # the foot is never rotated (ZipLine sets global_rotation 0)
		d.y = 0.0
		if d.length() < 3.0:
			interact_size = Vector3(PAD + absf(d.x), 1.9, PAD + absf(d.z))
			interact_offset = Vector3(d.x * 0.5, 0.95, d.z * 0.5)
	super._ready()


func get_prompt(player: Player) -> String:
	if line == null or not is_instance_valid(line):
		return ""
	if not line.is_open():
		return line.locked_text
	if not line.top_open():
		return line.top_locked_text if line.top_landing().is_finite() else ""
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
