extends Node3D
## Joined maps only. The strip is a live destination even when the squad
## has not yet bought the rail yard from the Minehead side.
const Cuts := preload("res://gravelight/world/rocket/surface_damage.gd")
const Art := preload("res://gravelight/world/front_strip_art.gd")
const ZONE := &"EAST_STRIP"
const YARD := &"B_RAILYARD"
const EDGE := 1 << 10

var runway: Rect2
var apron: Rect2
var gate: Vector3
var _cfg: Dictionary
var _keep_out: Array[Rect2] = []


static func build(root: Node3D, links: Dictionary) -> Node3D:
	var strip = new()
	strip.name = "FrontStrip"
	strip._assemble(root, links)
	root.add_child(strip)
	return strip


func _assemble(root: Node3D, links: Dictionary) -> void:
	_cfg = GLData.load_json("res://data/gravelight/front_strip.json")
	runway = _rect(links.strip_rect)
	apron = _rect(_cfg.apron)
	gate = Vector3(apron.position.x,0,_cfg.gate_z)
	_open_wall(root.get_node("Kaltenbrunn"))
	# The decks touch along one continuous coplanar seam. The existing snow
	# slab ends inside the apron, short of both wings and the far threshold.
	_deck(apron)
	_deck(Rect2(apron.end.x,runway.position.y,runway.end.x-apron.end.x,runway.size.y))
	_perimeter()
	var adj: Dictionary = root.get("zone_adjacency")
	adj[ZONE] = [YARD]
	adj[YARD].append(ZONE)
	var extra: Array = root.get("drop_extra")
	extra.append(apron)
	extra.append(runway)
	for key: String in ["pilot", "fighter", "boarding", "bomber"]:
		_mark(key.capitalize(), ClimbLink._v3(_cfg[key]))
	for i in _cfg.wingmen.size():
		_mark("Wingman%d" % (i+1), ClimbLink._v3(_cfg.wingmen[i]))
	_mark("Threshold09", Vector3(runway.position.x,0,runway.get_center().y))
	_mark("Threshold27", Vector3(runway.end.x,0,runway.get_center().y))
	Art.runway(self, runway, _cfg)
	Art.apron(self, apron, runway, gate, _cfg)
	for label: String in ["operations", "bowser", "supplies"]:
		var at := ClimbLink._v3(_cfg[label])
		var size := Art.service(self, label, at)
		_box(at+Vector3.UP*size.y*0.5,size)
		_reserve(at,Vector2(size.x,size.z))
	# Pilots can come from either direction without first entering the
	# minehead. Make the yard surface available from the apron but keep the
	# link across the paid yard door strictly on the original unlock bit.
	var yard_layer := 1 << (int(root.get("nav_zone_bits")[YARD])-1)
	for region in root.get_node("Kaltenbrunn/Navigation").get_children():
		if region is NavigationRegion3D and region.navigation_layers == yard_layer:
			region.navigation_layers |= 1
	_navigation()
	for xz: Array in _cfg.spawns:
		var spawn := ZombieSpawn.new()
		spawn.name = "Snow%d" % int(xz[0])
		spawn.position = Vector3(xz[0],0.04,xz[1])
		spawn.kind = &"ground"
		spawn.zone_id = ZONE
		spawn.player_zone_only = true
		add_child(spawn)


static func _rect(a: Array) -> Rect2:
	return Rect2(a[0],a[1],a[2],a[3])


func _mark(label: String, at: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = at
	add_child(marker)


func _box(at: Vector3, size: Vector3, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = layer
	body.collision_mask = 0
	body.set_meta(&"no_mantle",true)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _deck(r: Rect2) -> void:
	var zone := ZoneVolume.new()
	zone.position = Vector3(r.get_center().x,0,r.get_center().y)
	zone.size = Vector3(r.size.x,6,r.size.y)
	zone.zone_id = ZONE
	zone.roam = true
	add_child(zone)
	_box(zone.position-Vector3.UP*0.18,Vector3(r.size.x,0.36,r.size.y))


## The only clear gap is between the ore carts and boxcar. Do not erase
## either wall buy, cut the deck, or mutate the packed standalone scene.
func _open_wall(valley: Node3D) -> void:
	var old := valley.get_node("Geometry/RailE_end") as StaticBody3D
	var size: Vector3 = (old.get_child(0) as CollisionShape3D).shape.size
	old.collision_layer = 0
	var mid := valley.position+old.position
	var half := float(_cfg.gate_width)*0.5
	for side: int in [-1,1]:
		var edge := mid.z+side*size.z*0.5
		var jamb := gate.z+side*half
		_box(Vector3(mid.x,mid.y,(edge+jamb)*0.5),Vector3(size.x,size.y,absf(jamb-edge)))
	_box(gate+Vector3.UP*3.55,Vector3(size.x,0.9,half*2))
	var hole := AABB(gate-valley.position-Vector3(0.24,-0.003,half), Vector3(0.48,3.1,half*2))
	var changed := false
	for item in valley.get_node("StaticBatches").get_children():
		var mi := item as MeshInstance3D
		if mi == null or not (mi.transform * mi.get_aabb()).intersects(hole):
			continue
		var arrays := mi.mesh.surface_get_arrays(0)
		if not Cuts.cut_triangles(arrays,mi.transform,hole):
			continue
		changed = true
		if arrays[Mesh.ARRAY_INDEX].is_empty():
			mi.hide()
		else:
			var copy := ArrayMesh.new()
			copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mi.mesh = copy
	assert(changed, "Missing east rail yard dressing")


## Body-only rails protect walkers without intercepting a low approach,
## a take-off roll or a cannon round. Keep the full gate open.
func _perimeter() -> void:
	var a := apron.position
	var b := apron.end
	var half := float(_cfg.gate_width)*0.5
	var outline: Array[Vector2] = [
		Vector2(a.x,gate.z-half),a,Vector2(b.x,a.y),Vector2(b.x,runway.position.y),
		Vector2(runway.end.x,runway.position.y),runway.end,Vector2(b.x,runway.end.y),
		b,Vector2(a.x,b.y),Vector2(a.x,gate.z+half)]
	for i in outline.size()-1:
		var c := (outline[i]+outline[i+1])*0.5
		var span := (outline[i]-outline[i+1]).abs()
		_box(Vector3(c.x,2.75,c.y),Vector3(span.x+0.16,6,span.y+0.16),EDGE)


func _reserve(at: Vector3, size: Vector2) -> void:
	_keep_out.append(Rect2(Vector2(at.x,at.z)-size*0.5,size).grow(float(_cfg.edge_m)))


## A single tessellation shares edges from the apron to the end of the
## runway. Leave circulation space even while both aircraft are parked.
func _navigation() -> void:
	var fighter := ClimbLink._v3(_cfg.fighter)
	for box: Array in Ho229Airframe.BODY_BOXES:
		var size: Vector3 = box[1]
		_reserve(fighter+Basis(Vector3.UP,PI*0.5)*box[0],Vector2(size.z,size.x))
	for wheel: Array in _cfg.ground_fittings:
		_reserve(Vector3(wheel[0],0,wheel[1]),Vector2(wheel[2],wheel[3]))
	var margin := float(_cfg.edge_m)
	var pad := apron.grow(-margin)
	var deck := runway.grow(-margin)
	var xs: Array[float] = [pad.position.x,pad.end.x,deck.end.x]
	var zs: Array[float] = [pad.position.y,pad.end.y,deck.position.y,deck.end.y]
	for exclusion in _keep_out:
		for x: float in [exclusion.position.x,exclusion.end.x]:
			if not xs.has(x):
				xs.append(x)
		for z: float in [exclusion.position.y,exclusion.end.y]:
			if not zs.has(z):
				zs.append(z)
	xs.sort()
	zs.sort()
	var nav := NavigationMesh.new()
	var vertices := PackedVector3Array()
	for x: float in xs:
		for z: float in zs:
			vertices.append(Vector3(x,0.04,z))
	nav.vertices = vertices
	for i in xs.size()-1:
		for j in zs.size()-1:
			var a := i*zs.size()+j
			var b := a+zs.size()
			var mid := (vertices[a]+vertices[b+1])*0.5
			var point := Vector2(mid.x,mid.z)
			if not (pad.has_point(point) or deck.has_point(point)):
				continue
			var clear := true
			for area in _keep_out:
				if area.has_point(point):
					clear = false
					break
			if clear:
				nav.add_polygon(PackedInt32Array([a,b,b+1,a+1]))
	var region := NavigationRegion3D.new()
	region.name = "StripNavigation"
	region.navigation_layers = 1
	region.navigation_mesh = nav
	add_child(region)
	var seam := NavigationLink3D.new()
	seam.name = "RailSeam"
	seam.start_position = gate+Vector3(-1.55,0.08,0)
	seam.end_position = gate+Vector3(1.55,0.04,0)
	seam.navigation_layers = 1
	seam.bidirectional = true
	add_child(seam)
