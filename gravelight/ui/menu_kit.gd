class_name MenuKit
extends RefCounted
## Shared look for GRAVELIGHT's menus and HUD (T-096): ledger-paper colours, the bundled period fonts, the type
## scale and the text outlines from data/gravelight/ui.json, the Theme resource (gravelight_theme.tres) applied at
## every HUD / menu root, and widget builders. Every builder returns a focusable control so menus work with a
## controller.
##
## Fonts by role (ui.json "fonts" / "roles"): stamp = Stardos Stencil (the round stamp, zone stamp, boss names,
## titles), type = Special Elite (headings, buttons, prompts, the Ledger's typed lines), body = IBM Plex Sans
## (paragraphs, descriptions, captions), mono = IBM Plex Mono (Scrip / ammo counters, stat grids, the dev console).
## Each is a bundled file under assets/third_party/google_fonts; the system font named in ui.json is the declared
## fallback, used only when the file fails to load (test_ui_theme checks the files load).

const INK: Color = Color(0.62, 0.09, 0.08)
const PAPER: Color = Color(0.93, 0.89, 0.8)
const DIM: Color = Color(0.62, 0.6, 0.56)
const VIOLET: Color = Color(0.62, 0.45, 0.85)
const GOLD: Color = Color(0.95, 0.86, 0.55)
const BRASS: Color = Color(0.72, 0.55, 0.25)
const BRASS_DARK: Color = Color(0.4, 0.33, 0.25)

const UI_PATH: String = "res://data/gravelight/ui.json"
const THEME_PATH: String = "res://gravelight/ui/gravelight_theme.tres"
## The scale keys every build must define (test_ui_theme).
const SIZE_KEYS: PackedStringArray = ["fine", "caption", "body", "body_large", "button", "subheading", "heading", "title_small",
	"title", "display", "wordmark", "hud_stamp", "hud_scrip", "hud_ammo", "hud_weapon", "hud_nade", "hud_prompt", "hud_banner",
	"hud_toast", "hud_pop", "hud_debug", "hud_subtitle", "hud_powerup", "hud_zone_stamp", "hud_floor", "boss_name", "boss_card",
	"boss_card_small", "boss_card_date", "coop_row", "coop_banner"]
const FONT_KEYS: PackedStringArray = ["stamp", "stamp_light", "type", "body", "body_bold", "mono", "mono_bold"]
## 'wght' as an OpenType tag (FontVariation.variation_opentype key).
const WGHT: int = 2003265652

static var _cfg: Dictionary = {}
static var _fonts: Dictionary = {}       # font key -> Font
static var _fallback_used: Dictionary = {}   # font key -> true when the system fallback stood in
static var _theme: Theme = null


# ================================================================== data

## The UI table (data/gravelight/ui.json), loaded once.
static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = GLData.load_json(UI_PATH)
		if _cfg.is_empty():
			_cfg = {"_missing": true}
	return _cfg


## Drops the caches (tests, the dev console's `ui reload`).
static func reset() -> void:
	_cfg = {}
	_fonts = {}
	_fallback_used = {}
	_theme = null


## T-264: the smallest text size in use (0 = the scale as designed). The UI is laid out for 1920x1080 and shrinks
## with the window: on a 1280x800 handheld the scale's 13 is under 9 real pixels and its 15 is 10. GLSettings sets
## this from the "Small text" setting (ui_text_floor); size() and px() never return less. Text built before a
## change keeps its size until its screen is opened again.
static var text_floor: int = 0


## A size of the type scale by key (ui.json "scale"); an unknown key is an error and gives the body size.
static func size(key: String) -> int:
	var scale: Dictionary = cfg().get("scale", {})
	if scale.has(key):
		return maxi(int(scale[key]), text_floor)
	push_error("MenuKit.size: no scale key '%s' in ui.json" % key)
	return int(scale.get("body", 18))


## Snaps a free pixel size onto the scale's steps (nearest; ties go up), so every label lands on the same few sizes.
static func px(n: int) -> int:
	var steps: Array = cfg().get("scale", {}).get("steps", [])
	if steps.is_empty():
		return n
	var best: int = int(steps[0])
	for s: Variant in steps:
		var v: int = int(s)
		if absi(v - n) < absi(best - n) or (absi(v - n) == absi(best - n) and v > best):
			best = v
	return maxi(best, text_floor)


## A HUD layout number (ui.json "hud"), with a default.
static func hud(key: String, default: Variant = 0.0) -> Variant:
	return cfg().get("hud", {}).get(key, default)


## T-100 (ultrawide): how far a 16:9 frame centred in the viewport sits from its left edge (0 at 16:9 or narrower).
static func frame_inset(vp: Vector2) -> float:
	return maxf(0.0, (vp.x - vp.y * 16.0 / 9.0) * 0.5)


## T-100: keeps a full-rect MarginContainer's page inside a centred 16:9 frame on a wider screen (side margins =
## `base` + the inset), following the viewport as it resizes. Menus centre on 21:9 / 32:9 instead of stretching.
static func keep_centred(margin: MarginContainer, base: float) -> void:
	var fit: Callable = func() -> void:
		# T-397: by the screen, never by the page's own size. A page whose content was wider than the screen made the
		# margin wider than 16:9, so the inset grew, so the margin grew: the script stack overflowed every frame.
		var inset: float = frame_inset(margin.get_viewport_rect().size if margin.is_inside_tree() else margin.size)
		var want: int = int(base + inset)
		# T-144: only on a change; an unsized parent made this feed back (margins -> min size -> resized -> margins)
		if margin.get_theme_constant("margin_left") == want and margin.get_theme_constant("margin_right") == want:
			return
		margin.add_theme_constant_override("margin_left", want)
		margin.add_theme_constant_override("margin_right", want)
	margin.resized.connect(fit)
	fit.call()


## The HUD margin for a viewport: ui.json hud.margin, never under safe_frac of the viewport (the TV safe area).
## T-100: on a screen wider than hud.max_aspect (21:9 = 2.4; a 32:9 monitor) the side margins grow so the HUD keeps
## to a centred 21:9 frame instead of the far corners of the player's peripheral vision.
static func hud_margin(vp: Vector2) -> Vector2:
	var m: Array = hud("margin", [56.0, 44.0])
	var f: float = float(hud("safe_frac", 0.03))
	var mx: float = maxf(float(m[0]), vp.x * f)
	var ma: float = float(hud("max_aspect", 0.0))
	if ma > 0.0 and vp.y > 0.0 and vp.x > vp.y * ma:
		mx = (vp.x - vp.y * ma) * 0.5 + maxf(float(m[0]), vp.y * ma * f)
	return Vector2(mx, maxf(float(m[1]), vp.y * f))


# ================================================================== fonts

## The font for a key of ui.json "fonts" (stamp, stamp_light, type, body, body_bold, mono, mono_bold): the bundled
## file (a FontVariation at the given weight on a variable file) with the system fallback behind it.
static func font(key: String) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var fonts: Dictionary = cfg().get("fonts", {})
	var d: Dictionary = fonts.get(key, {})
	var names: PackedStringArray = PackedStringArray(d.get("fallback", ["Courier New", "Consolas"]))
	var sys: SystemFont = SystemFont.new()   # the declared fallback (the only SystemFont left in gravelight/ui)
	sys.font_names = names
	if key.begins_with("mono") or key == "type":
		sys.font_weight = 700
	var out: Font = sys
	var path: String = str(d.get("file", ""))
	var file: Font = (load(path) as Font) if path != "" and ResourceLoader.exists(path) else null
	if file != null:
		var fv: FontVariation = FontVariation.new()
		fv.base_font = file
		fv.fallbacks = [sys]
		if d.has("weight"):
			fv.variation_opentype = {WGHT: int(d["weight"])}
		out = fv
	else:
		_fallback_used[key] = true
		if path != "":
			push_warning("MenuKit: font file missing, using the system fallback for '%s' (%s)" % [key, path])
	_fonts[key] = out
	return out


## Whether the bundled file loaded for every font key (false when any system fallback stood in).
static func fonts_bundled() -> bool:
	for k: String in FONT_KEYS:
		font(k)
	return _fallback_used.is_empty()


static func stamp_font() -> Font:
	return font("stamp")


static func type_font() -> Font:
	return font("type")


static func body_font() -> Font:
	return font("body")


static func mono_font() -> Font:
	return font("mono")


## The font for a role (ui.json "roles": display, stamp, title, heading, subheading, button, body, caption, mono,
## counter...).
static func role_font(role: String) -> Font:
	return font(str(cfg().get("roles", {}).get(role, "type")))


# ================================================================== theme

## The shared Theme (gravelight_theme.tres): default body font and size, the typewriter on buttons, a visible
## gold focus outline, the ledger panels, sliders, popups and tooltips.
static func theme() -> Theme:
	if _theme == null:
		_theme = load(THEME_PATH) as Theme
		if _theme == null:
			push_error("MenuKit: theme missing at " + THEME_PATH)
			_theme = Theme.new()
	return _theme


## Applies the theme at a HUD / menu root (every Control under it inherits it).
static func apply_theme(root: Control) -> void:
	if root != null and root.theme != theme():
		root.theme = theme()


## The dark outline + drop shadow of a kind from ui.json "outline" (menu, hud, prompt, banner, subtitle, stamp;
## paper = none) on a Label, Button or RichTextLabel.
static func outline(c: Control, kind: String = "menu") -> void:
	var o: Dictionary = cfg().get("outline", {}).get(kind, {"size": 3, "color": [0, 0, 0, 0.7], "shadow": [1, 1, 0.35]})
	var col: Array = o.get("color", [0, 0, 0, 0.7])
	var oc: Color = Color(float(col[0]), float(col[1]), float(col[2]), float(col[3]) if col.size() > 3 else 1.0)
	var sh: Array = o.get("shadow", [0, 0, 0])
	var sc: Color = Color(0, 0, 0, float(sh[2]) if sh.size() > 2 else 0.0)
	c.add_theme_constant_override("outline_size", int(o.get("size", 0)))
	c.add_theme_color_override("font_outline_color", oc)
	if c is Label:
		c.add_theme_color_override("font_shadow_color", sc)
		c.add_theme_constant_override("shadow_offset_x", int(sh[0]) if sh.size() > 0 else 0)
		c.add_theme_constant_override("shadow_offset_y", int(sh[1]) if sh.size() > 1 else 0)
	elif c is RichTextLabel:
		c.add_theme_color_override("font_shadow_color", sc)
		c.add_theme_constant_override("shadow_offset_x", int(sh[0]) if sh.size() > 0 else 0)
		c.add_theme_constant_override("shadow_offset_y", int(sh[1]) if sh.size() > 1 else 0)


# ================================================================== builders

## A label in the typewriter (or the stencil with `stamp`); `size` is snapped onto the scale, -1 = body.
static func label(text: String, size: int = -1, color: Color = PAPER, stamp: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", stamp_font() if stamp else type_font())
	l.add_theme_font_size_override("font_size", px(size) if size > 0 else MenuKit.size("body"))
	l.add_theme_color_override("font_color", color)
	outline(l, "menu")
	return l


## A label by role: display / stamp / title (stencil), heading / subheading / button (typewriter), body / body_large
## / caption / fine (sans), mono / counter (mono). The size is the role's scale entry.
static func text(role: String, text_str: String, color: Color = PAPER, outline_kind: String = "menu") -> Label:
	var l: Label = Label.new()
	l.text = text_str
	l.add_theme_font_override("font", role_font(role))
	l.add_theme_font_size_override("font_size", MenuKit.size(role))
	l.add_theme_color_override("font_color", color)
	outline(l, outline_kind)
	return l


const WORDMARK_PATH: String = "res://gravelight/ui/wordmark/claude_zombies.png"


## The CLAUDE ZOMBIES wordmark (T-140) as a TextureRect, height_px tall, aspect kept (the png is 2048 x 940).
static func wordmark(height_px: float) -> Control:
	var tr: TextureRect = TextureRect.new()
	tr.name = "Wordmark"
	if ResourceLoader.exists(WORDMARK_PATH):
		tr.texture = load(WORDMARK_PATH) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(height_px * 2048.0 / 940.0, height_px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## T-144: a letter-spaced copy of a font (the menu's caps: "P L A Y"), cached per (font, spacing).
static var _spaced: Dictionary = {}


static func spaced(base: Font, spacing: int) -> Font:
	var key: String = "%d|%d" % [base.get_instance_id(), spacing]
	if _spaced.has(key):
		return _spaced[key]
	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	_spaced[key] = fv
	return fv


## T-144: programmatic focus (a menu building its column) stays silent until this tick time.
static var _quiet_until: int = 0


static func quiet(msec: int = 250) -> void:
	_quiet_until = Time.get_ticks_msec() + msec


static func is_quiet() -> bool:
	return Time.get_ticks_msec() < _quiet_until


## T-144: the main menu's large column button (Special Elite, letter-spaced caps). Hover and focus are one state:
## the label slides LINK_SLIDE px right, a violet glow comes up behind it and the typewriter ticks; a press stamps.
const LINK_SLIDE: float = 12.0
const LINK_MARGIN: float = 16.0


static func menu_link(text_str: String, cb: Callable, size_px: int = 38) -> Button:
	var b: Button = Button.new()
	b.name = "Link_" + text_str.to_upper().replace(" ", "_").replace("&", "AND")
	b.text = text_str.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", spaced(type_font(), 5))
	b.add_theme_font_size_override("font_size", size_px)
	b.add_theme_color_override("font_color", PAPER.darkened(0.12))
	b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_color_override("font_focus_color", PAPER)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", DIM.darkened(0.3))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.0)
	sb.shadow_color = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.0)
	sb.shadow_size = 18
	sb.border_color = Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.0)
	sb.border_width_left = 3
	sb.set_corner_radius_all(2)
	sb.content_margin_left = LINK_MARGIN
	sb.content_margin_right = 24
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.custom_minimum_size = Vector2(0, size_px * 1.55)
	b.set_meta("link_box", sb)
	var lit: Callable = func(on: bool) -> void:
		if not b.is_inside_tree():
			return
		var tw: Tween = b.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sb, "content_margin_left", LINK_MARGIN + (LINK_SLIDE if on and not MenuMotion.reduced() else 0.0), 0.16)
		tw.tween_property(sb, "bg_color:a", 0.07 if on else 0.0, 0.16)
		tw.tween_property(sb, "shadow_color:a", 0.12 if on else 0.0, 0.16)
		tw.tween_property(sb, "border_color:a", 1.0 if on else 0.0, 0.16)
	b.focus_entered.connect(func() -> void:
		lit.call(true)
		if not is_quiet():
			AudioDirector.play_2d("ui_tick", 0.0, 0.06))
	b.focus_exited.connect(lit.bind(false))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	b.pressed.connect(func() -> void: AudioDirector.play_2d("ui_stamp", 0.0, 0.03))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## T-144: a thin vertical violet rule (left of the main menu's column).
static func rule(height: float, width: float = 2.0, color: Color = VIOLET) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.name = "Rule"
	r.color = Color(color.r, color.g, color.b, 0.85)
	r.custom_minimum_size = Vector2(width, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## T-144: a screen comes in: 0.25 s cross-fade with a 20 px slide (from the right; dir -1 from the left). The control
## must not sit in a container (the container would put it back).
static func transition_in(c: Control, dir: float = 1.0, secs: float = MenuMotion.SCREEN_S, px_off: float = MenuMotion.SLIDE_PX) -> void:
	MenuMotion.slide_in(c, dir, secs, px_off)   # T-267: every menu tween lives in MenuMotion (and obeys "Reduce motion")


## T-144: the reverse; `done` runs when it has faded.
static func transition_out(c: Control, done: Callable = Callable(), dir: float = -1.0, secs: float = MenuMotion.OUT_S, px_off: float = MenuMotion.SLIDE_PX) -> void:
	MenuMotion.slide_out(c, done, dir, secs, px_off)


## A readable paragraph in the body face, word-wrapped.
static func para(text_str: String, size: int = -1, color: Color = PAPER) -> Label:
	var l: Label = Label.new()
	l.text = text_str
	l.add_theme_font_override("font", body_font())
	l.add_theme_font_size_override("font_size", px(size) if size > 0 else MenuKit.size("body"))
	l.add_theme_color_override("font_color", color)
	outline(l, "menu")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## `sound`: the bank key played on press ("ui_click", "ui_confirm", "ui_back"; "" for none).
static func button(text_str: String, cb: Callable, size: int = 24, sound: String = "ui_click") -> Button:
	var b: Button = Button.new()
	b.text = text_str
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", type_font())
	b.add_theme_font_size_override("font_size", px(size))
	b.custom_minimum_size = Vector2(0, px(size) * 1.9)
	b.focus_mode = Control.FOCUS_ALL
	if sound != "":
		b.pressed.connect(func() -> void: AudioDirector.play_2d(sound, 0.0, 0.0))
	if cb.is_valid():
		b.pressed.connect(cb)
	MenuMotion.feedback(b)   # T-267: hover / focus / press feedback on every menu button
	return b


static func panel(min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, 0.86)
	sb.border_color = BRASS_DARK
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = min_size
	return p


## The ledger page: cream paper with a dark brown rule, for the pause tabs and tooltips.
static func paper_box(alpha: float = 0.96) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.81, 0.69, alpha)
	sb.border_color = Color(0.36, 0.25, 0.16)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(8)
	return sb


static func bar(value: float, width: float = 320.0, color: Color = INK) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = 1.0
	pb.value = value
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(width, 10)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	pb.add_theme_stylebox_override("fill", fill)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	pb.add_theme_stylebox_override("background", bg)
	return pb


## The left inset that puts a row's label under a button's text (the theme's 3 px rule + 14 px margin; T-218).
const ROW_INSET: float = 17.0
## How much of a row's width the control may take (the rest stays empty, so a slider is not 1,400 px long).
const ROW_CONTROL_SHARE: float = 0.72


## A label and its control on one line. A slider gets its value printed after it (slider_text, T-218). The label
## lines up with the text of the buttons and switches above and below it.
static func row(label_text: String, control: Control, label_width: float = 300.0) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l: Label = label(label_text, 20)
	l.custom_minimum_size = Vector2(label_width, 0)
	var inset: StyleBoxEmpty = StyleBoxEmpty.new()
	inset.content_margin_left = ROW_INSET
	l.add_theme_stylebox_override("normal", inset)
	h.add_child(l)
	var body: Control = control
	if control is HSlider:
		var s: HSlider = control as HSlider
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(s)
		var v: Label = label(slider_text(s.value, s.min_value, s.max_value, s.step, str(s.get_meta("fmt", ""))), 19, GOLD)
		v.add_theme_font_override("font", mono_font())
		v.custom_minimum_size = Vector2(px(19) * 4.2, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.name = "Value"
		hb.add_child(v)
		s.value_changed.connect(func(x: float) -> void: v.text = slider_text(x, s.min_value, s.max_value, s.step, str(s.get_meta("fmt", ""))))
		body = hb
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_stretch_ratio = ROW_CONTROL_SHARE
	h.add_child(body)
	var rest: Control = Control.new()
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest.size_flags_stretch_ratio = 1.0 - ROW_CONTROL_SHARE
	rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rest)
	return h


## `fmt`: how row() prints the value: "pct" (0..1 as a percent), "x" (a multiplier, 1.25x), "deg" (degrees), or
## a format string with one placeholder ("%d%%"); "" picks one from the range (T-218).
static func slider(lo: float, hi: float, step: float, value: float, cb: Callable, fmt: String = "") -> HSlider:
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(280, 28)
	s.focus_mode = Control.FOCUS_ALL
	s.set_meta("fmt", fmt)
	s.value_changed.connect(cb)
	return s


## A slider's value as row() prints it (pure, unit-tested). With no fmt: 0..1 -> a percent, whole steps -> an
## integer, anything else -> two decimals.
static func slider_text(v: float, lo: float, hi: float, step: float, fmt: String = "") -> String:
	match fmt:
		"pct":
			return "%d%%" % roundi(v * 100.0)
		"x":
			return "%.2fx" % v
		"deg":
			return "%d°" % roundi(v)
		"":
			if lo >= 0.0 and hi <= 1.0:
				return "%d%%" % roundi(v * 100.0)
			if step >= 1.0:
				return "%d" % roundi(v)
			return "%.2f" % v
	return fmt % (roundi(v) if fmt.contains("%d") else v)


static func check(text_str: String, value: bool, cb: Callable) -> CheckButton:
	var c: CheckButton = CheckButton.new()
	c.text = text_str
	c.button_pressed = value
	c.add_theme_font_override("font", type_font())
	c.add_theme_font_size_override("font_size", MenuKit.size("body_large"))
	c.focus_mode = Control.FOCUS_ALL
	# T-218: a switch that reads at a glance: off was a lone dot on the dark panel
	c.add_theme_icon_override("checked", switch_icon(true, false))
	c.add_theme_icon_override("unchecked", switch_icon(false, false))
	c.add_theme_icon_override("checked_disabled", switch_icon(true, true))
	c.add_theme_icon_override("unchecked_disabled", switch_icon(false, true))
	c.toggled.connect(cb)
	MenuMotion.feedback(c)
	return c


## An on/off setting laid out like row(): the label in the label column, the switch at the end of the control
## column, so it lines up with the sliders' values and the dropdowns' arrows (T-218).
static func switch_row(text_str: String, value: bool, cb: Callable) -> HBoxContainer:
	var c: CheckButton = check("", value, cb)
	c.name = "Switch"
	c.tooltip_text = text_str
	var r: HBoxContainer = row(text_str, c)
	var l: Label = r.get_child(0) as Label
	l.mouse_filter = Control.MOUSE_FILTER_STOP   # the label toggles it too
	l.gui_input.connect(func(e: InputEvent) -> void:
		# T-404: not a greyed one (the Cheats switch of a public lobby read ON after a click on its words, cheats off)
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
				and not c.disabled:
			c.button_pressed = not c.button_pressed)
	return r


static var _switch_icons: Dictionary = {}


## A 52 x 26 px switch drawn once (T-218): on = a red pill with a paper knob on the right; off = an outlined pill
## with a dim knob on the left. Disabled ones are faded.
static func switch_icon(on: bool, disabled: bool) -> Texture2D:
	var key: String = "%s%s" % [on, disabled]
	if _switch_icons.has(key):
		return _switch_icons[key]
	var w: int = 52
	var h: int = 26
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r: float = h * 0.5 - 1.0
	var track: Color = INK.lightened(0.1) if on else Color(0.1, 0.09, 0.1, 0.9)
	var edge: Color = INK.lightened(0.35) if on else DIM
	var knob: Color = PAPER if on else DIM.darkened(0.15)
	var kx: float = (w - r - 1.0) if on else (r + 1.0)
	for y: int in h:
		for x: int in w:
			var px_c: Vector2 = Vector2(x + 0.5, y + 0.5)
			var cx: float = clampf(px_c.x, r + 1.0, w - r - 1.0)
			var d: float = px_c.distance_to(Vector2(cx, h * 0.5))   # distance to the pill's spine
			var col: Color = Color(0, 0, 0, 0)
			var a_pill: float = clampf(r + 0.5 - d, 0.0, 1.0)
			if a_pill > 0.0:
				col = track
				col.a *= a_pill
				var a_edge: float = clampf(1.5 - absf(d - (r - 0.75)), 0.0, 1.0)
				col = col.lerp(Color(edge, col.a), a_edge)
			var dk: float = px_c.distance_to(Vector2(kx, h * 0.5))
			var a_knob: float = clampf(r - 3.5 + 0.5 - dk, 0.0, 1.0)
			if a_knob > 0.0:
				col = col.lerp(Color(knob, maxf(col.a, a_knob)), a_knob)
			if disabled:
				col.a *= 0.4
			img.set_pixel(x, y, col)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_switch_icons[key] = tex
	return tex


## A heading that opens a group of settings rows: some air above, the title in gold, a short rule (T-218).
static func section(title: String) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var air: Control = Control.new()
	air.custom_minimum_size = Vector2(0, 10)
	v.add_child(air)
	var l: Label = label(title.to_upper(), 19, GOLD)
	l.add_theme_font_override("font", spaced(type_font(), 3))
	var inset: StyleBoxEmpty = StyleBoxEmpty.new()
	inset.content_margin_left = ROW_INSET
	l.add_theme_stylebox_override("normal", inset)
	v.add_child(l)
	var r: ColorRect = rule(1.0, 1.0, BRASS_DARK)
	r.custom_minimum_size = Vector2(0, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(r)
	return v


## The explanation under a setting: readable size, indented under the row it explains (T-218).
static func help(text_str: String) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(ROW_INSET))
	m.add_theme_constant_override("margin_right", 40)
	m.add_theme_constant_override("margin_bottom", 4)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(para(text_str, 17, DIM.lightened(0.12)))
	return m


static func options(items: PackedStringArray, selected: int, cb: Callable) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for it: String in items:
		o.add_item(it)
	o.selected = clampi(selected, 0, items.size() - 1)
	o.add_theme_font_override("font", type_font())
	o.add_theme_font_size_override("font_size", MenuKit.size("body_large"))
	o.focus_mode = Control.FOCUS_ALL
	o.item_selected.connect(cb)
	MenuMotion.feedback(o)
	return o


## Grabs focus on the first focusable control under `root` (for controller users).
static func focus_first(root: Node) -> void:
	var c: Control = _first_focusable(root)
	if c != null:
		c.grab_focus()


## T-264: every focusable control under `root`, in on-screen order (MenuScreen.rebuild keeps the focus's place by it).
static func focusables(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch: Node in root.get_children():
		var c: Control = ch as Control
		if c != null and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			out.append(c)
		focusables(ch, out)
	return out


## T-264: letter buttons that type into `field`, for a player with only a controller (a handheld in game mode has
## no keyboard; the system's on-screen keyboard also works where there is one). `chars` are the keys; Del removes
## the last character, Clear all of them. Mouse and keyboard players never see it (see MenuKit.wants_pad_keys).
static func pad_keys(field: LineEdit, chars: String, per_row: int = 13) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var grid: GridContainer = GridContainer.new()
	grid.columns = per_row
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	var put: Callable = func(ch: String) -> void:
		if not is_instance_valid(field):
			return
		if ch == "<":
			field.text = field.text.left(maxi(0, field.text.length() - 1))
		elif ch == "":
			field.text = ""
		elif field.max_length <= 0 or field.text.length() < field.max_length:
			field.text += ch
		field.caret_column = field.text.length()
	for i: int in chars.length():
		var k: Button = button(chars[i], put.bind(chars[i]), 20)
		k.alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.custom_minimum_size = Vector2(46, 42)
		grid.add_child(k)
	var tail: HBoxContainer = HBoxContainer.new()
	tail.add_theme_constant_override("separation", 4)
	box.add_child(tail)
	for pair: Array in [["Del", "<"], ["Clear", ""]]:
		var b: Button = button(str(pair[0]), put.bind(str(pair[1])), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(96, 42)
		tail.add_child(b)
	return box


## T-264: true when text fields should offer pad_keys: the last input came from a controller, or this is a Deck.
static func wants_pad_keys() -> bool:
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GLSettings")
	return gs != null and (bool(gs.get("using_pad")) or bool(gs.call("on_steam_deck")))


## Depth-first in tree (= on-screen) order. find_children would list a direct child (the Muster's bottom spacer)
## before the buttons nested in an earlier row, and the page opened scrolled to the end.
static func _first_focusable(n: Node) -> Control:
	for ch: Node in n.get_children():
		var c: Control = ch as Control
		if c != null and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			return c
		var deeper: Control = _first_focusable(ch)
		if deeper != null:
			return deeper
	return null


# ================================================================== T-397: one design for every menu
#
# The scales, by name. Every gap, margin and padding in a menu is a step of ui.json "space" (gap()); every text size a
# key of ui.json "scale" (size()); every layout number of a menu a key of ui.json "menu" (menu()).
#   space   xs 4 · s 8 · m 12 · l 16 · xl 24 · xxl 40
#   type    fine 13 · caption 15 · body 18 · body_large 20 · button 24 · subheading 26 · heading 30 · title_small 38 ·
#           title 46 · display 64   (body is the smallest size for a sentence a player must read over the 3D scene)
# The colours, by job: PAPER text; DIM secondary text; BLOOD the focus (the one accent of a screen); GOLD what is
# chosen or earned (the open tab, your pick, the join code); VIOLET the brand's rule; BRASS structure (borders);
# READY the squad's green tick.
# The pieces: button() the ordinary action · primary() the one filled action of a screen · quiet_button() a text-only way
# out · tile() a big choice with its plain line · row_button() a list row that is one button · chip() a small state
# word · card() a group inside a page · panel() the page · plate() the dark backing for text straight over the 3D
# scene · heading() a group's caps line · notice() what went wrong and what to do next · empty_state() a list with
# nothing in it · key_hints() the keys or pad buttons for the device in hand, in one place.

const SPACE_KEYS: PackedStringArray = ["xs", "s", "m", "l", "xl", "xxl"]
## The type steps a menu uses, small to large (keys of ui.json "scale").
const TYPE_KEYS: PackedStringArray = ["fine", "caption", "body", "body_large", "button", "subheading", "heading", "title_small", "title", "display"]
const BLOOD: Color = Color(0.66, 0.07, 0.05)
const BLOOD_EDGE: Color = Color(0.9, 0.24, 0.18)
const READY: Color = Color(0.55, 0.85, 0.35)


## A spacing step by name (ui.json "space"); an unknown step is an error and gives "m".
static func gap(step: String) -> int:
	var sp: Dictionary = cfg().get("space", {})
	if sp.has(step):
		return int(sp[step])
	push_error("MenuKit.gap: no space step '%s' in ui.json" % step)
	return int(sp.get("m", 12))


## A menu layout number (ui.json "menu"), with a default.
static func menu(key: String, default: Variant = 0.0) -> Variant:
	return cfg().get("menu", {}).get(key, default)


static func _flat(bg: Color, border: Color = Color(0, 0, 0, 0), border_px: int = 0, pad_x: float = 16.0, pad_y: float = 8.0, radius: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static var _styles: Dictionary = {}


## The styleboxes of a piece, made once and shared (a hundred rows share six boxes).
static func _style(key: String, make: Callable) -> StyleBox:
	if not _styles.has(key):
		_styles[key] = make.call()
	return _styles[key]


## A label kept to one line, cut with an ellipsis when its box is too narrow (a 24-letter name, the longest map
## name): a line that cannot grow never pushes a row wider than the screen.
static func one_line(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A group's caps line inside a page ("SQUAD 2 / 4", "YOUR CHARACTER"): quiet, letter-spaced, with a little air above.
static func heading(text_str: String) -> Label:
	var l: Label = Label.new()
	l.text = text_str.to_upper()
	l.add_theme_font_override("font", spaced(type_font(), 3))
	l.add_theme_font_size_override("font_size", MenuKit.size("body"))
	l.add_theme_color_override("font_color", PAPER.darkened(0.3))
	var air: StyleBoxEmpty = StyleBoxEmpty.new()
	air.content_margin_top = float(gap("s"))
	l.add_theme_stylebox_override("normal", air)
	outline(l, "menu")
	return l


## The one filled action of a screen (Start, Ready, Host, Join, OK): dried blood, centred, bigger than the rest. A
## screen has at most one, so the eye and the thumb go to it first.
static func primary(text_str: String, cb: Callable, sound: String = "ui_confirm") -> Button:
	var b: Button = button(text_str, cb, MenuKit.size("subheading"), sound)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(float(menu("primary_w", 280.0)), float(menu("primary_h", 60.0)))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.set_meta("kind", "primary")
	b.add_theme_stylebox_override("normal", _style("primary_normal", func() -> StyleBox:
		return _flat(Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.78), Color(BLOOD_EDGE.r, BLOOD_EDGE.g, BLOOD_EDGE.b, 0.9), 1, 28.0)))
	b.add_theme_stylebox_override("hover", _style("primary_hover", func() -> StyleBox:
		return _flat(Color(BLOOD.r * 1.18, BLOOD.g * 1.3, BLOOD.b * 1.3, 0.92), PAPER, 1, 28.0)))
	b.add_theme_stylebox_override("pressed", _style("primary_pressed", func() -> StyleBox:
		return _flat(Color(BLOOD.r * 0.7, BLOOD.g, BLOOD.b, 0.95), PAPER, 1, 28.0)))
	b.add_theme_stylebox_override("disabled", _style("primary_disabled", func() -> StyleBox:
		return _flat(Color(0.1, 0.09, 0.1, 0.6), Color(DIM.r, DIM.g, DIM.b, 0.3), 1, 28.0)))
	b.add_theme_stylebox_override("focus", _style("primary_focus", func() -> StyleBox:
		var sb: StyleBoxFlat = _flat(Color(1, 1, 1, 0.07), PAPER, 2, 28.0)
		sb.set_expand_margin_all(3.0)
		return sb))
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_disabled_color", Color(DIM.r, DIM.g, DIM.b, 0.55))
	return b


## A text-only action (Back, Change name, Leave): there, findable with a controller, and out of the way.
static func quiet_button(text_str: String, cb: Callable, sound: String = "ui_click") -> Button:
	var b: Button = button(text_str, cb, MenuKit.size("body_large"), sound)
	b.set_meta("kind", "quiet")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_stylebox_override("normal", _style("quiet_normal", func() -> StyleBox: return _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 14.0, 6.0)))
	b.add_theme_stylebox_override("disabled", _style("quiet_normal", func() -> StyleBox: return _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 14.0, 6.0)))
	b.add_theme_color_override("font_color", DIM.lightened(0.25))
	return b


## A big choice with the plain line that says what it does under its name (Co-op's four ways in). The name is the
## button's own text; the line is drawn under it and takes no input.
static func tile(title: String, line: String, cb: Callable, sound: String = "ui_click") -> Button:
	var b: Button = button(title, cb, MenuKit.size("heading"), sound)
	b.set_meta("kind", "tile")
	var h: float = float(menu("tile_h", 116.0))
	var line_px: int = MenuKit.size("body")
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:   # the theme's boxes, with room under the name
		var base: StyleBoxFlat = theme().get_stylebox(st, "Button") as StyleBoxFlat
		if base == null:
			continue
		b.add_theme_stylebox_override(st, _style("tile_" + st, func() -> StyleBox:
			var sb: StyleBoxFlat = base.duplicate() as StyleBoxFlat
			sb.content_margin_left = 22.0
			sb.content_margin_right = 22.0
			sb.content_margin_top = 14.0
			sb.content_margin_bottom = 14.0 + line_px * 1.7
			return sb))
	var l: Label = Label.new()
	l.name = "Line"
	l.text = line
	l.add_theme_font_override("font", body_font())
	l.add_theme_font_size_override("font_size", line_px)
	l.add_theme_color_override("font_color", DIM.lightened(0.18))
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = 25.0
	l.offset_right = -22.0
	l.offset_top = -(14.0 + line_px * 1.55)
	l.offset_bottom = -14.0
	b.add_child(l, false, Node.INTERNAL_MODE_BACK)
	b.set_meta("line", line)
	return b


## A list row that is one button (a public game, a friend): build its columns into row_body(). No text of its own.
static func row_button(cb: Callable, sound: String = "ui_click") -> Button:
	var b: Button = button("", cb, MenuKit.size("button"), sound)
	b.set_meta("kind", "row")
	b.custom_minimum_size = Vector2(0, float(menu("row_h", 92.0)))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## The line of columns inside a row_button (takes no input: the row is the button).
static func row_body(b: Button) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.name = "Body"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", gap("l"))
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = float(gap("m"))
	line.offset_right = -float(gap("l"))
	line.offset_top = float(gap("s"))
	line.offset_bottom = -float(gap("s"))
	b.add_child(line)
	return line


## Marks a button as the current pick of its group (your character, your vote): gold, with a gold edge.
static func mark_chosen(b: Button) -> void:
	b.set_meta("chosen", true)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_stylebox_override("normal", _style("chosen_normal", func() -> StyleBox:
		var sb: StyleBoxFlat = _flat(Color(GOLD.r, GOLD.g, GOLD.b, 0.1), Color(GOLD.r, GOLD.g, GOLD.b, 0.85), 1, 14.0, 6.0)
		sb.border_width_left = 3
		return sb))


## A small state word (READY, HOST, YOU, a lobby tag): `filled` for the one state a row is read for.
static func chip(text_str: String, color: Color = DIM, filled: bool = false) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sb: StyleBoxFlat = _flat(Color(color.r, color.g, color.b, 0.9 if filled else 0.08), Color(color.r, color.g, color.b, 0.0 if filled else 0.55), 0 if filled else 1, 9.0, 2.0, 3)
	p.add_theme_stylebox_override("panel", sb)
	var l: Label = Label.new()
	l.name = "Text"
	l.text = text_str.to_upper()
	l.add_theme_font_override("font", spaced(font("body_bold"), 1))
	l.add_theme_font_size_override("font_size", MenuKit.size("caption"))
	l.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05) if filled else color.lightened(0.15))
	p.add_child(l)
	p.set_meta("text", text_str)
	return p


## A group inside a page (the room's code strip, a squad seat): a faint lighter box, `pad` a space step.
static func card(pad: String = "l") -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var g: float = float(gap(pad))
	p.add_theme_stylebox_override("panel", _style("card_" + pad, func() -> StyleBox:
		return _flat(Color(1, 1, 1, 0.035), Color(BRASS_DARK.r, BRASS_DARK.g, BRASS_DARK.b, 0.55), 1, g, g * 0.75, 3)))
	return p


## The dark backing for text that sits straight on the 3D scene (the main menu's player strip): no border, soft
## corners, dark enough that body text reads over snow and sky.
static func plate(pad: String = "l") -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g: float = float(gap(pad))
	p.add_theme_stylebox_override("panel", _style("plate_" + pad, func() -> StyleBox:
		return _flat(Color(0.02, 0.015, 0.02, float(menu("plate_alpha", 0.74))), Color(0, 0, 0, 0), 0, g, g, 4)))
	return p


## What happened, and under it what to do next. kind: "error" (dried blood), "ok" (green), "info" (violet).
static func notice(text_str: String, kind: String = "error", next: String = "") -> PanelContainer:
	var col: Color = BLOOD_EDGE
	match kind:
		"ok":
			col = READY
		"info":
			col = VIOLET
	var p: PanelContainer = PanelContainer.new()
	p.name = "Notice"
	p.set_meta("kind", kind)
	var sb: StyleBoxFlat = _flat(Color(col.r, col.g, col.b, 0.12), Color(col.r, col.g, col.b, 0.9), 0, 16.0, 10.0, 2)
	sb.border_width_left = 4
	p.add_theme_stylebox_override("panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", gap("xs"))
	p.add_child(v)
	var t: Label = para(text_str, MenuKit.size("body_large"), PAPER)
	t.name = "What"
	t.add_theme_font_override("font", font("body_bold"))
	v.add_child(t)
	if next != "":
		var n: Label = para(next, MenuKit.size("body"), PAPER.darkened(0.15))
		n.name = "Next"
		v.add_child(n)
	return p


## A list with nothing in it: says so in a heading, and what the player can do about it in a line.
static func empty_state(title: String, line: String = "") -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Empty"
	v.add_theme_constant_override("separation", gap("s"))
	var top: Control = Control.new()
	top.custom_minimum_size = Vector2(0, gap("xxl"))
	v.add_child(top)
	var t: Label = text("heading", title, PAPER.darkened(0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if line != "":
		var l: Label = para(line, MenuKit.size("body_large"), DIM.lightened(0.12))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var bottom: Control = Control.new()
	bottom.custom_minimum_size = Vector2(0, gap("l"))
	v.add_child(bottom)
	return v


## The buttons of one row, wired left to right for the D-pad and the arrow keys; the ends stop. (Left alone, the
## engine's guess goes from a small button to the wide row above it instead of to the button beside it.) Call it when
## the row and its buttons are in the tree.
static func wire_row(row: Node) -> void:
	var list: Array[Control] = []
	_row_focusables(row, list)
	for i: int in list.size():
		var c: Control = list[i]
		c.focus_neighbor_left = c.get_path_to(list[maxi(0, i - 1)])
		c.focus_neighbor_right = c.get_path_to(list[mini(list.size() - 1, i + 1)])


static func _row_focusables(n: Node, out: Array[Control]) -> void:
	for ch: Node in n.get_children():
		var c: Control = ch as Control
		if c != null and c.visible and c.focus_mode == Control.FOCUS_ALL:
			out.append(c)
		_row_focusables(ch, out)


# ---------------------------------------------------------------- key and pad hints, in one place

## What each hint is called on a keyboard and on a pad.
const HINT_KEYS: Dictionary = {"accept": ["ENTER", "A"], "back": ["ESC", "B"], "tab": ["Q / E", "LB / RB"], "scroll": ["WHEEL", "R STICK"],
	"move": ["ARROWS", "D-PAD"]}
## The hints every menu shows unless it asks for others.
const HINTS_DEFAULT: Array = [["accept", "select"], ["back", "back"]]


## The hints as one line of text for the device in hand: "ENTER  select      ESC  back" (pure, tested).
static func hint_text(pad: bool, pairs: Array = HINTS_DEFAULT) -> String:
	var parts: PackedStringArray = []
	for p: Variant in pairs:
		var names: Array = HINT_KEYS.get(str((p as Array)[0]), [str((p as Array)[0]), str((p as Array)[0])])
		parts.append("%s  %s" % [names[1 if pad else 0], str((p as Array)[1])])
	return "      ".join(parts)


## The hint line of a menu: a key cap and its word per pair, following the device in hand (GLSettings.using_pad).
## Every menu takes its hints from here, so they look and read the same everywhere.
static func key_hints(pairs: Array = HINTS_DEFAULT) -> KeyHints:
	var k: KeyHints = KeyHints.new()
	k.pairs = pairs
	return k


class KeyHints extends HBoxContainer:
	var pairs: Array = []
	var pad: int = -1

	func _init() -> void:
		name = "KeyHints"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", MenuKit.gap("xl"))

	func _ready() -> void:
		_refresh()

	func _process(_delta: float) -> void:
		_refresh()

	func _refresh() -> void:
		var now: int = 1 if MenuKit.using_pad() else 0
		if now == pad:
			return
		pad = now
		for c: Node in get_children():
			remove_child(c)
			c.queue_free()
		for p: Variant in pairs:
			var names: Array = MenuKit.HINT_KEYS.get(str((p as Array)[0]), [str((p as Array)[0]), str((p as Array)[0])])
			var one: HBoxContainer = HBoxContainer.new()
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			one.add_theme_constant_override("separation", MenuKit.gap("s"))
			add_child(one)
			var cap: PanelContainer = PanelContainer.new()
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.add_theme_stylebox_override("panel", MenuKit._style("keycap", func() -> StyleBox:
				return MenuKit._flat(Color(0, 0, 0, 0.45), Color(MenuKit.PAPER.r, MenuKit.PAPER.g, MenuKit.PAPER.b, 0.5), 1, 8.0, 1.0, 4)))
			one.add_child(cap)
			var k: Label = Label.new()
			k.text = str(names[now])
			k.add_theme_font_override("font", MenuKit.mono_font())
			k.add_theme_font_size_override("font_size", MenuKit.size("caption"))
			k.add_theme_color_override("font_color", MenuKit.PAPER.darkened(0.1))
			cap.add_child(k)
			var w: Label = Label.new()
			w.text = str((p as Array)[1])
			w.add_theme_font_override("font", MenuKit.spaced(MenuKit.type_font(), 1))
			w.add_theme_font_size_override("font_size", MenuKit.size("body"))
			w.add_theme_color_override("font_color", MenuKit.DIM.lightened(0.15))
			MenuKit.outline(w, "menu")
			one.add_child(w)

	## The line as text (tests, screen readers).
	func text() -> String:
		return MenuKit.hint_text(pad == 1, pairs)


## True while the last input came from a controller (false when GLSettings is not there: bare unit tests).
static func using_pad() -> bool:
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GLSettings")
	return gs != null and bool(gs.get("using_pad"))


# ---------------------------------------------------------------- places kept for what other sections build

## T-397: frames only. With this on, the places kept for the Friends strip and the Store's wallet show a labelled
## box (tools pass --slots); off (the game), each is an empty Control that takes no room.
static var show_slots: bool = false


## The place for the friends strip (T-398: who is online, an invite toast): the main menu's top right corner and the
## lobby room's side. An empty box; the lead puts the strip in it (`MenuKit.slot_friends().add_child(strip)` at the
## call site, or swaps the call for the strip).
static func slot_friends() -> Control:
	return _slot("SlotFriends", "FRIENDS", "who is online, invites (T-398)", Vector2(360, 96))


## The place for the Store's wallet balance (T-399): beside the player's card on the main menu.
static func slot_store() -> Control:
	return _slot("SlotStore", "STORE", "wallet balance (T-399)", Vector2(360, 56))


static func _slot(node_name: String, title: String, line: String, min_size: Vector2) -> Control:
	var c: VBoxContainer = VBoxContainer.new()
	c.name = node_name
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not show_slots:
		return c
	var p: PanelContainer = PanelContainer.new()
	p.name = "Placeholder"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = min_size
	p.add_theme_stylebox_override("panel", _flat(Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.08), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.7), 1, 12.0, 8.0, 2))
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var t: Label = Label.new()
	t.text = "%s  (place kept)" % title
	t.add_theme_font_override("font", spaced(type_font(), 2))
	t.add_theme_font_size_override("font_size", MenuKit.size("body"))
	t.add_theme_color_override("font_color", VIOLET.lightened(0.3))
	v.add_child(t)
	var l: Label = Label.new()
	l.text = line
	l.add_theme_font_override("font", body_font())
	l.add_theme_font_size_override("font_size", MenuKit.size("caption"))
	l.add_theme_color_override("font_color", DIM)
	v.add_child(l)
	c.add_child(p)
	return c
