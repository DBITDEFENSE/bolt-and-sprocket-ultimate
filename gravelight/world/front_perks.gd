extends RefCounted
## The two districts have different spot namespaces. Keep the normal Inn
## deal keyed by perk id and use the same id for its independent valley twin.
static func mount(root: Node, pins: Dictionary, stand: Callable) -> Dictionary:
	var hall := root.get_node("Kaltenbrunn/Gameplay")
	var spots := {}
	for n: Node in hall.get_children():
		if n is PerkSpot:
			spots[String(n.spot_id)] = n
	var inn := {}
	for id: String in pins:
		inn[id] = pins[id].inn
		var place: String = pins[id].valley
		var name := "Perk_" + id
		var machine := hall.get_node_or_null(name) as PerkMachine
		if place == name and machine != null:
			continue # switchgear, pay office and Core Vault are integral mounts
		var spot := spots.get(place) as PerkSpot
		if spot == null:
			push_error("No Kaltenbrunn tonic site %s for %s" % [place,id])
			continue
		if machine == null:
			machine = PerkMachine.new()
			machine.name = name
			machine.perk_id = StringName(id)
			machine.add_to_group(&"front_valley_perks")
			hall.add_child(machine)
		stand.call(machine, spot)
		spots.erase(place)
	for unused: PerkSpot in spots.values():
		unused.set_machine(null)
	return inn


## The joined atlas is a private copy. Supply markers only for machines
## missing from either baked sheet and keep discoveries across reapplications.
static func complete_chart(ms: MapState) -> void:
	var md := ms.data
	if md == null:
		return
	var existing := {}
	for item: Dictionary in md.pois:
		if item.type == "perk":
			existing[item.node_path] = true
	for m: PerkMachine in ms.get_tree().get_nodes_in_group(&"perk_machines"):
		if not ms.level_root.is_ancestor_of(m):
			continue
		var path := String(ms.level_root.get_path_to(m))
		if existing.has(path):
			continue
		var row := MapScan._gl_poi(m, path, path, ms.level_root, {}, GLData.table("perks").perks, {}, {}, 0)
		row.floor = md.floor_at(m.global_position + Vector3.UP*0.3)
		md.pois.append(row)
		md._poi_index[row.id] = row
