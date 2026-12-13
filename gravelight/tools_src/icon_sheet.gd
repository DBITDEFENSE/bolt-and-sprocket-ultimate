extends SceneTree
## UPDATE 37 (T-432): a contact sheet of the icon set (assets/ours/ui/icons) rasterized by Godot's own SVG renderer
## (ThorVG, what GLIcons uses in the game), each icon at 96, 32 and 16 px, light on the ledger's dark ink and dark on
## its paper. Headless, no window:
##   godot --headless --audio-driver Dummy --path . -s res://gravelight/tools_src/icon_sheet.gd -- --out=docs/u37/icon_sheet.png
## The order of the cells (left to right, top to bottom) is printed.

const DIR: String = "res://assets/ours/ui/icons/"
const CELL: Vector2i = Vector2i(176, 120)
const COLS: int = 8
const INK: Color = Color("#1c1714")
const PAPER: Color = Color("#e6dcc4")


func _init() -> void:
	var out: String = "res://docs/u37/icon_sheet.png"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var ids: PackedStringArray = []
	for fn: String in DirAccess.get_files_at(DIR):
		if fn.ends_with(".svg") and not fn.ends_with("_accent.svg"):
			ids.append(fn.get_basename())
	ids.sort()
	var rows: int = int(ceil(float(ids.size()) / COLS))
	var sheet: Image = Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(PAPER)
	for k: int in ids.size():
		var at: Vector2i = Vector2i(k % COLS, k / COLS) * CELL
		var dark: bool = (k / COLS + k % COLS) % 2 == 0
		sheet.fill_rect(Rect2i(at, CELL), INK if dark else PAPER)
		var tint: Color = PAPER if dark else INK
		var x: int = at.x + 6
		for px: int in [96, 32, 16]:
			var img: Image = raster(ids[k], px)
			if img == null:
				print("[icons] FAILED ", ids[k])
				continue
			_blend_tinted(sheet, img, Vector2i(x, at.y + (CELL.y - px) / 2), tint)
			x += px + 8
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	sheet.save_png(ProjectSettings.globalize_path(out))
	print("[icons] %d icons -> %s" % [ids.size(), out])
	for r: int in rows:
		print("[icons] row %d: %s" % [r, ", ".join(ids.slice(r * COLS, mini(ids.size(), (r + 1) * COLS)))])
	quit()


static func raster(id: String, px: int) -> Image:
	var svg: String = FileAccess.get_file_as_string(DIR + id + ".svg")
	if svg == "":
		return null
	var img: Image = Image.new()
	if img.load_svg_from_string(svg, float(px) / 24.0) != OK:
		return null
	return img


static func _blend_tinted(dst: Image, src: Image, at: Vector2i, tint: Color) -> void:
	for y: int in src.get_height():
		for x: int in src.get_width():
			var a: float = src.get_pixel(x, y).a
			if a <= 0.0:
				continue
			var p: Vector2i = at + Vector2i(x, y)
			if p.x < 0 or p.y < 0 or p.x >= dst.get_width() or p.y >= dst.get_height():
				continue
			dst.set_pixelv(p, dst.get_pixelv(p).lerp(tint, a))
