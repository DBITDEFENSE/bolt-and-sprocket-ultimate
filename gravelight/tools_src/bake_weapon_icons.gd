extends Node
## UPDATE 25 section 7 (T-356): bakes the weapon bar's silhouettes, headless, from the game's own weapon models.
## Every gun of weapons.json (31), the melee weapons and the grenades are built with WeaponModels.build(id), their
## triangles collected (as SightPicture._tris does), projected side-on (the barrel, -Z in the model, along +X), filled
## into a supersampled coverage mask and written as a white-on-transparent 256 x 96 PNG:
##   assets/ours/ui/weapon_bar/<id>.png   (an upgraded row uses its base picture: WeaponInstance.base_id())
## Usage:  godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/bake_weapon_icons.tscn [-- --sheet=<png>]
## then `godot --headless --path . --import` for the new PNGs. --sheet writes one contact sheet of all of them.

const OUT_DIR: String = "res://assets/ours/ui/weapon_bar"
const W: int = 256
const H: int = 96
const SS: int = 3            # supersampling per axis
const PAD: float = 3.0       # px kept clear around the picture
const EXTRA: PackedStringArray = ["trench_knife", "bowie", "etool", "frag", "gramophone"]
const GAMMA: float = 0.55    # alpha = coverage ^ GAMMA: thin parts (a knife's edge, a barrel's rim) stay readable


## Every id that gets a picture: the base weapons, the melee weapons and the two grenades.
static func ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for k: Variant in (GLData.table("weapons")["weapons"] as Dictionary).keys():
		out.append(String(k))
	for e: String in EXTRA:
		out.append(e)
	return out


func _ready() -> void:
	var sheet: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sheet="):
			sheet = a.substr(8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var made: Array[Image] = []
	var names: PackedStringArray = []
	for id: String in ids():
		var img: Image = bake(StringName(id))
		if img == null:
			printerr("bake_weapon_icons: no picture for %s" % id)
			continue
		var path: String = ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, id])
		img.save_png(path)
		made.append(img)
		names.append(id)
		print("baked %s  (%d px covered)" % [id, _covered(img)])
	if sheet != "":
		_write_sheet(made, names, sheet)
	print("RESULT bake_weapon_icons: %d pictures" % made.size())
	get_tree().quit(0 if made.size() == ids().size() else 1)


## The picture of one weapon / melee / grenade id; null when the model has no triangles.
static func bake(id: StringName) -> Image:
	var model: Node3D = WeaponModels.build(id)
	var tris: PackedVector2Array = project(model)
	model.free()
	if tris.size() < 3:
		return null
	return fill(tris)


## Side-on triangles (x forward = -z of the model, y up) of every visible mesh under `model`, model space.
static func project(model: Node3D) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or not _shown(mi, model) or String(mi.name).contains("Flash"):
			continue
		var xf: Transform3D = _rel(mi, model)
		for s: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n_idx: int = vs.size() if ids.is_empty() else ids.size()
			for i: int in n_idx - n_idx % 3:
				var v: Vector3 = xf * (vs[i] if ids.is_empty() else vs[ids[i]])
				out.append(Vector2(-v.z, v.y))
	return out


## Coverage mask of the triangles, fitted into W x H (aspect kept, centred), as a white RGBA8 image.
static func fill(tris: PackedVector2Array) -> Image:
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for p: Vector2 in tris:
		lo = lo.min(p)
		hi = hi.max(p)
	var ext: Vector2 = (hi - lo).max(Vector2(0.001, 0.001))
	var k: float = minf((float(W) - PAD * 2.0) / ext.x, (float(H) - PAD * 2.0) / ext.y)
	var off: Vector2 = Vector2((float(W) - ext.x * k) * 0.5, (float(H) - ext.y * k) * 0.5)
	var gw: int = W * SS
	var gh: int = H * SS
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(gw * gh)
	for t: int in range(0, tris.size() - 2, 3):
		var a: Vector2 = _to_px(tris[t], lo, hi, k, off, SS)
		var b: Vector2 = _to_px(tris[t + 1], lo, hi, k, off, SS)
		var c: Vector2 = _to_px(tris[t + 2], lo, hi, k, off, SS)
		_raster(mask, gw, gh, a, b, c)
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var inv: float = 1.0 / float(SS * SS)
	for y: int in H:
		for x: int in W:
			var sum: int = 0
			for sy: int in SS:
				var row: int = (y * SS + sy) * gw + x * SS
				for sx: int in SS:
					sum += mask[row + sx]
			var cov: float = float(sum) * inv
			img.set_pixel(x, y, Color(1, 1, 1, pow(cov, GAMMA) if cov > 0.0 else 0.0))
	return img


## Model plane (x forward, y up) to supersampled pixels (y down).
static func _to_px(p: Vector2, lo: Vector2, hi: Vector2, k: float, off: Vector2, ss: int) -> Vector2:
	return Vector2((off.x + (p.x - lo.x) * k) * float(ss), (off.y + (hi.y - p.y) * k) * float(ss))


## Fills one triangle into the mask (pixel centres, either winding).
static func _raster(mask: PackedByteArray, gw: int, gh: int, a: Vector2, b: Vector2, c: Vector2) -> void:
	var x0: int = maxi(0, int(floor(minf(a.x, minf(b.x, c.x)))))
	var x1: int = mini(gw - 1, int(ceil(maxf(a.x, maxf(b.x, c.x)))))
	var y0: int = maxi(0, int(floor(minf(a.y, minf(b.y, c.y)))))
	var y1: int = mini(gh - 1, int(ceil(maxf(a.y, maxf(b.y, c.y)))))
	var area: float = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	if absf(area) < 1e-9:
		# a sliver edge-on to the view: a hair-thin line so a blade or a barrel seen end-on is not lost
		return
	var inv: float = 1.0 / area
	for y: int in range(y0, y1 + 1):
		var py: float = float(y) + 0.5
		for x: int in range(x0, x1 + 1):
			var px: float = float(x) + 0.5
			var w0: float = ((b.x - px) * (c.y - py) - (b.y - py) * (c.x - px)) * inv
			var w1: float = ((c.x - px) * (a.y - py) - (c.y - py) * (a.x - px)) * inv
			if w0 >= 0.0 and w1 >= 0.0 and w0 + w1 <= 1.0:
				mask[y * gw + x] = 1


static func _covered(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return n


static func _shown(n: Node, top: Node) -> bool:
	var c: Node = n
	while c != null:
		if c is Node3D and not (c as Node3D).visible:
			return false
		if c == top:
			break
		c = c.get_parent()
	return true


## `n`'s transform relative to `top` (top's own transform left out).
static func _rel(n: Node, top: Node) -> Transform3D:
	var rel: Transform3D = Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != top:
		if c is Node3D:
			rel = (c as Node3D).transform * rel
		c = c.get_parent()
	return rel


func _write_sheet(imgs: Array[Image], names: PackedStringArray, path: String) -> void:
	var cols: int = 4
	var rows: int = ceili(float(imgs.size()) / float(cols))
	var sheet: Image = Image.create(cols * (W + 8), rows * (H + 8), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.1, 0.08, 1.0))
	for i: int in imgs.size():
		var dx: int = (i % cols) * (W + 8) + 4
		var dy: int = (i / cols) * (H + 8) + 4
		sheet.fill_rect(Rect2i(dx, dy, W, H), Color(0.2, 0.17, 0.13, 1.0))
		sheet.blend_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(dx, dy))
	sheet.save_png(path)
	print("sheet: %s  (%s)" % [path, ", ".join(names)])
