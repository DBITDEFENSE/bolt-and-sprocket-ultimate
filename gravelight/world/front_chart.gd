extends RefCounted
## Combine both survey sheets in metres. Compose only floors the user opens.
## Work on match-local copies. The cached classic sheets are always immutable.
const Region := preload("res://gravelight/world/front_stream.gd")
const FLOORS := [5,4,1,2] # Vault/Workings, Chapel/Galleries, surface, upper
var inn: MapData
var mine: MapData
var cfg: Dictionary
var offset: Vector3
var bounds: Rect2
var ppm: float
var size: Vector2i

static func compose(base: MapData, links: Dictionary) -> MapData:
	var chart = new()
	return chart._build(base,links)

func _build(base: MapData, links: Dictionary) -> MapData:
	cfg = links
	inn = base
	mine = MapData.for_map(&"map01_kaltenbrunn")
	var sheet := MapData.from_dict(inn.to_dict())
	offset = ClimbLink._v3(links.valley_origin)
	var flat := Vector2(offset.x,offset.z)
	var valley_rect := Rect2(mine.world_rect.position+flat,mine.world_rect.size)
	bounds = inn.world_rect.merge(valley_rect).merge(Region.rect(links.strip_rect).grow(cfg.chart.pad_m))
	ppm = float(cfg.chart.pixels_per_m)
	size = Vector2i((bounds.size*ppm).ceil())
	sheet.display_name = str(links.name)
	sheet.world_rect = bounds
	sheet.image_size = size
	sheet.px_per_m = ppm
	# GDScript method Callables do not retain the RefCounted atlas.
	sheet.set_meta(&"front_chart",self)
	sheet.floor_source = texture
	sheet.floor_lookup = floor_index
	for i in FLOORS.size():
		sheet.floors[FLOORS[i]].name = str(links.chart.names[i])
	for zone: Dictionary in mine.zones:
		var z := zone.duplicate(true)
		for j in z.polys.size():
			var pts: PackedVector2Array = z.polys[j]
			z.polys[j] = Transform2D(0.0,flat) * pts
		sheet.zones.append(z)
	for item: Dictionary in mine.pois:
		var poi := item.duplicate(true)
		poi.id = "Kaltenbrunn/" + str(poi.id)
		if poi.get("node_path","") != "":
			poi.node_path = "Kaltenbrunn/" + str(poi.node_path)
		poi.pos += offset
		poi.floor = FLOORS[int(poi.floor)]
		sheet.pois.append(poi)
		sheet._poi_index[poi.id] = poi
	for link: Dictionary in mine.connectors:
		var copy := link.duplicate(true)
		copy.a += offset
		copy.b += offset
		copy.floor_a = FLOORS[int(copy.floor_a)]
		copy.floor_b = FLOORS[int(copy.floor_b)]
		sheet.connectors.append(copy)
	for key in ["road","train","bomber","fighter"]:
		var route: Array = links[key].points
		var a := ClimbLink._v3(route[0])
		var b := ClimbLink._v3(route[-1])
		sheet.connectors.append({"a":a,"b":b,"kind":key,"floor_a":floor_index(a),"floor_b":floor_index(b)})
	return sheet

func floor_index(at: Vector3) -> int:
	if Region.rect(cfg.valley_rect).has_point(Vector2(at.x,at.z)):
		return FLOORS[mine.floor_at(at-offset)]
	return inn.floor_at(at)

func _place(canvas: Image, source: MapData, i: int, shift: Vector2) -> void:
	var tex := source.floor_texture(i)
	if tex == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var dims := Vector2i((source.world_rect.size*ppm).round())
	img.resize(dims.x,dims.y,Image.INTERPOLATE_BILINEAR)
	canvas.blit_rect(img,Rect2i(Vector2i.ZERO,dims),Vector2i(((source.world_rect.position+shift-bounds.position)*ppm).round()))

func _stroke(canvas: Image, route: Array, r: int, col: Color) -> void:
	var prev := Vector2.ZERO
	for i in route.size():
		var point := (Vector2(route[i][0], route[i][2])-bounds.position)*ppm
		if i:
			var n := maxi(1,ceili(point.distance_to(prev)))
			for step in n+1:
				var p := Vector2i(prev.lerp(point,float(step)/n))
				canvas.fill_rect(Rect2i(p-Vector2i(r,r),Vector2i.ONE*(2*r+1)),col)
		prev = point

func texture(i: int) -> Texture2D:
	var canvas := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	canvas.fill(Color("211f1b"))
	_place(canvas,inn,i,Vector2.ZERO)
	var local := FLOORS.find(i)
	if local >= 0:
		_place(canvas,mine,local,Vector2(offset.x,offset.z))
	if i == FLOORS[2] or i == FLOORS[1]:
		var path: Array = cfg.road.points if i == FLOORS[2] else cfg.train.points
		_stroke(canvas,path,int(cfg.chart.stroke),Color("ac966e"))
		_stroke(canvas,path,1,Color("453928"))
	if i == FLOORS[2]:
		var service := GLData.load_json("res://data/gravelight/front_express.json")
		_stroke(canvas,service.points,int(cfg.chart.stroke),Color("d4b877"))
		_stroke(canvas,service.points,1,Color("593d2c"))
		var strip := Region.rect(cfg.strip_rect)
		canvas.fill_rect(Rect2i(Vector2i((strip.position-bounds.position)*ppm),Vector2i(strip.size*ppm)),Color("ac966e"))
	return ImageTexture.create_from_image(canvas)
