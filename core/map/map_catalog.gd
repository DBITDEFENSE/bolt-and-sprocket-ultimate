class_name MapCatalog
extends RefCounted
## The list of playable levels that must ship with map data (Update 04 section 1, DECISIONS T-065). It is read
## from tables the project already keeps, so a new level is required automatically the moment it is added:
##   - GRAVELIGHT: the campaign chain (data/gravelight/campaign.json "chain" + "scenes" + "display_names");
## A future table (Helvetia Works, the Colosseum, side-mode arenas) only needs a row in one of those, or a new
## source added to playable_levels(); the bake config (data/maps/bake_config.json) is optional per map.

const CAMPAIGN: String = "res://data/gravelight/campaign.json"


## [{map_id, game ("gravelight"), scene, display_name}] in campaign order.
static func playable_levels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var camp: Dictionary = _json(CAMPAIGN)
	var scenes: Dictionary = camp.get("scenes", {})
	var names: Dictionary = camp.get("display_names", {})
	for id: Variant in camp.get("chain", []):
		var sid: String = str(id)
		var scene: String = str(scenes.get(sid, ""))
		if scene == "":
			continue
		out.append({"map_id": StringName(sid), "game": "gravelight", "scene": scene, "display_name": str(names.get(sid, sid))})
	# levels built and playable from the launcher before they join the chain (UPDATE 07: Map 4's acts as they land)
	for id2: Variant in camp.get("standalone", []):
		var sid2: String = str(id2)
		var scene3: String = str(scenes.get(sid2, ""))
		if scene3 == "" or (camp.get("chain", []) as Array).has(sid2):
			continue
		out.append({"map_id": StringName(sid2), "game": "gravelight", "scene": scene3, "display_name": str(names.get(sid2, sid2))})
	return out


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for l: Dictionary in playable_levels():
		out.append(l["map_id"] as StringName)
	return out


## The catalog row for one map id ({} when it is not a playable level).
static func level(map_id: StringName) -> Dictionary:
	for l: Dictionary in playable_levels():
		if l["map_id"] == map_id:
			return l
	return {}


static func _json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var v: Variant = JSON.parse_string(text)
	return v if v is Dictionary else {}
