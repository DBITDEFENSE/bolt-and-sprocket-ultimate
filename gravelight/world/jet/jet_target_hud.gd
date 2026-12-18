class_name JetTargetHud
extends Control
## UPDATE 27 (T-365): the jet's target marks, the lock ring, the lead markers and the weapons panel, the local pilot's
## only (JetWeapons adds it under the flight's JetHud from jet_start; JetHud then leaves its own demon brackets, lead
## marker and bomb box out: targets_drawn_elsewhere). Drawn with JetHud's colours and sizes (JetHud.sz: never under the
## Small text floor). Numbers: jet_weapons.json `marks`.
##   every hostile jet_target   a diamond and its distance in view (red in the air, amber on the ground); an arrow at
##                              the screen's edge toward one out of view; brackets round the selected one
##   a friendly target          a pale ring (the school's drogues)
##   the lock                   a ring closing from ring_from_px to ring_to_px round the target being locked, drawn as
##                              much of a circle as the lock has progressed; solid and red with LOCK when it holds
##   the lead                   where a round fired now meets each hostile air target in the cannon's lead range
##                              (setting jet_lead_indicator), tied to it by a dashed line
##   the bomb point             a small square where a bomb dropped now lands (hot red when a hostile is in the blast),
##                              DROP over it on the levels that cue it, the last stick's result at the top
##   a group (T-369)            targets whose info carries the same `group` (the airship's sixteen parts) are drawn as
##                              ONE mark at `group_pos` ("<group_label> <range>", and the selected part's label when it
##                              is one of them) while their marks would lie closer than group_px (about 40 px) apart on
##                              average; each part's own mark comes back as they separate; one edge arrow for the group
##   the panel                  bottom right, over the cannon and bombs: IRRLICHT and HAGEL with what is left, the one in
##                              hand bright, the lock's state, the keys

const PAPER: Color = JetHud.PAPER
const DIM: Color = JetHud.DIM
const GOLD: Color = JetHud.GOLD
const AMBER: Color = JetHud.AMBER
const RED: Color = JetHud.RED
const DARK: Color = JetHud.DARK
const DEMON: Color = JetHud.DEMON
const REARM_LABEL_STEP_M: float = 10.0   # T-392: the rearm mark's range is shown to ten metres
const REARM_RING_GROW_PX: float = 2.0    # ... its ring this much larger than a hostile's diamond
const REARM_ARROW_IN: float = 0.05       # ... its edge arrow this share of the screen inside the hostiles' arrows
const REARM_LABEL_W: float = 420.0       # ... the width its label is centred in beside the arrow

var weapons: Node = null                 # the JetWeapons mod
var marks_drawn: int = 0                 # diamonds drawn last frame (tests, captures)
var groups_drawn: int = 0                # collapsed group marks drawn last frame (T-369)
var arrows_drawn: int = 0
var leads_drawn: int = 0
var rearm_drawn: bool = false            # T-392: the airfield's rearm mark was drawn last frame
var _pc: Dictionary = {}                 # jet_weapons.json rearm_pass
var _rearm_label: String = ""
var _rearm_tens: int = -1
var _rearm_high: bool = false
var _wait_label: String = ""
var _wait_s: int = -1
var mc: Dictionary = {}
var _mono: Font = null
var _type: Font = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc = GLData.table("jet_weapons").get("marks", {})
	_pc = GLData.table("jet_weapons").get("rearm_pass", {})
	_mono = MenuKit.mono_font()
	_type = MenuKit.type_font()


func _process(_delta: float) -> void:
	queue_redraw()


func _flight() -> JetFlight:
	if weapons == null or not is_instance_valid(weapons):
		return null
	var f: Variant = weapons.get(&"flight")
	return f as JetFlight if f is JetFlight and is_instance_valid(f) else null


func _text(at: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null, width: float = -1.0) -> void:
	var fnt: Font = font if font != null else _mono
	var size_px: int = JetHud.sz(px)
	draw_string_outline(fnt, at, s, align, width, size_px, 5, DARK)
	draw_string(fnt, at, s, align, width, size_px, col)


func _line(a: Vector2, b: Vector2, col: Color, w: float = 2.0) -> void:
	draw_line(a, b, DARK, w + 2.0)
	draw_line(a, b, col, w)


func _diamond(c: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	var pts: PackedVector2Array = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)])
	draw_polyline(pts, DARK, w + 2.0)
	draw_polyline(pts, col, w)


func _draw() -> void:
	marks_drawn = 0
	groups_drawn = 0
	arrows_drawn = 0
	leads_drawn = 0
	var f: JetFlight = _flight()
	if f == null or f.phase == JetFlight.Phase.DONE:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vp: Vector2 = get_viewport_rect().size
	var m: Vector2 = MenuKit.hud_margin(vp)
	if cam != null:
		_marks(f, cam, vp)
		_lock_ring(f, cam)
		_leads(f, cam)
		_rocket_pip(cam)
		_bomb(f, cam, vp)
		_rearm_mark(f, cam, vp)
	_panel(f, Vector2(vp.x - m.x, vp.y - m.y))


# ---------------------------------------------------------------- the marks

func _marks(f: JetFlight, cam: Camera3D, vp: Vector2) -> void:
	var reach: float = float(mc.get("max_range_m", 2600.0))
	var dk: float = float(mc.get("diamond_px", 10.0))
	var bk: float = float(mc.get("bracket_px", 20.0))
	var picked: Variant = weapons.get(&"_selected")
	var centre: Vector2 = vp * 0.5
	var targets: Array = weapons.call(&"targets")
	var collapsed: Dictionary = _collapsed_groups(targets, f, cam, vp, reach, picked)
	var arrowed: Dictionary = {}
	for n: Variant in targets:
		if not JetTargets.alive(n):
			continue
		var d: Dictionary = JetTargets.info(n)
		var grp: String = str(d.get("group", ""))
		if grp != "" and collapsed.has(grp):
			continue   # (drawn once, as the group's mark)
		var p: Vector3 = d["pos"]
		var dist: float = p.distance_to(f.s.pos)
		if dist > reach:
			continue
		var hostile: bool = bool(d["hostile"])
		var col: Color = (DEMON if bool(d["air"]) else AMBER) if hostile else Color(PAPER.r, PAPER.g, PAPER.b, 0.7)
		var on_screen: bool = not cam.is_position_behind(p)
		var s2: Vector2 = cam.unproject_position(p) if on_screen else Vector2.ZERO
		if on_screen and Rect2(Vector2.ZERO, vp).has_point(s2):
			if hostile:
				_diamond(s2, dk, col)
				marks_drawn += 1
				var label: String = str(d.get("label", ""))
				_text(s2 + Vector2(dk + 6.0, 5.0), ("%s %d m" % [label, int(dist)]).strip_edges(), int(mc.get("label_px", 16)), col)
			else:
				draw_arc(s2, dk, 0.0, TAU, 20, DARK, 4.0)
				draw_arc(s2, dk, 0.0, TAU, 20, col, 2.0)
			if n == picked:
				for cc: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var corner: Vector2 = s2 + cc * bk
					_line(corner, corner - Vector2(cc.x * 8.0, 0.0), GOLD)
					_line(corner, corner - Vector2(0.0, cc.y * 8.0), GOLD)
			continue
		if not hostile:
			continue
		if grp != "":
			if arrowed.has(grp):
				continue
			arrowed[grp] = true
		# out of view: an arrow at the edge toward it
		var local: Vector3 = cam.global_transform.affine_inverse() * p
		var dir2: Vector2 = Vector2(local.x, -local.y).normalized()
		if dir2 == Vector2.ZERO:
			dir2 = Vector2.DOWN
		var at: Vector2 = centre + dir2 * minf(vp.x, vp.y) * float(mc.get("arrow_r", 0.4))
		var perp: Vector2 = Vector2(-dir2.y, dir2.x)
		var tri: PackedVector2Array = PackedVector2Array([at + dir2 * 14.0, at - dir2 * 6.0 + perp * 9.0, at - dir2 * 6.0 - perp * 9.0])
		draw_colored_polygon(tri, GOLD if n == picked else col)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), DARK, 1.5)
		arrows_drawn += 1


## T-392: with the Irrlicht or the cannon empty and the ground crew ready, the airfield is marked: a pale ring over
## the runway with "REARM <range>" (and the height to come under while the jet is too high), an arrow at the screen's
## edge when it is out of view (JetWeapons.pass_wanted; jet_weapons.json rearm_pass). The label is rebuilt only when
## the range's ten metres or the "too high" change, not every frame.
func _rearm_mark(f: JetFlight, cam: Camera3D, vp: Vector2) -> void:
	rearm_drawn = false
	if weapons == null or not weapons.has_method(&"pass_wanted") or not bool(weapons.call(&"pass_wanted")) or f.strip.is_empty():
		return
	var p: Vector3 = f.strip.get("center", Vector3.ZERO)
	p.y += float(_pc.get("mark_up_m", 30.0))
	var top: float = float(_pc.get("max_agl_m", 100.0))
	var tens: int = int(JetWeapons.gate_dist(f.s.pos, f.strip) / REARM_LABEL_STEP_M)
	var high: bool = f.agl > top
	if tens != _rearm_tens or high != _rearm_high or _rearm_label == "":
		_rearm_tens = tens
		_rearm_high = high
		_rearm_label = "%s %d m" % [str(_pc.get("mark_text", "REARM")), tens * int(REARM_LABEL_STEP_M)]
		if high:
			_rearm_label += str(_pc.get("mark_low_text", "")) % int(top)
	var dk: float = float(mc.get("diamond_px", 10.0)) + REARM_RING_GROW_PX
	var lpx: int = int(mc.get("label_px", 16))
	rearm_drawn = true
	if not cam.is_position_behind(p):
		var s2: Vector2 = cam.unproject_position(p)
		if Rect2(Vector2.ZERO, vp).has_point(s2):
			draw_arc(s2, dk, 0.0, TAU, 20, DARK, 4.0)
			draw_arc(s2, dk, 0.0, TAU, 20, PAPER, 2.0)
			_text(s2 + Vector2(dk + 6.0, 5.0), _rearm_label, lpx, PAPER)
			return
	# out of view: an open arrowhead at the edge toward it (inside the hostiles' arrows), the label beside it
	var local: Vector3 = cam.global_transform.affine_inverse() * p
	var dir2: Vector2 = Vector2(local.x, -local.y)
	dir2 = dir2.normalized() if dir2.length() > 0.0001 else Vector2.DOWN
	var at: Vector2 = vp * 0.5 + dir2 * minf(vp.x, vp.y) * (float(mc.get("arrow_r", 0.4)) - REARM_ARROW_IN)
	var perp: Vector2 = Vector2(-dir2.y, dir2.x)
	_line(at + dir2 * 14.0, at - dir2 * 6.0 + perp * 9.0, PAPER)
	_line(at + dir2 * 14.0, at - dir2 * 6.0 - perp * 9.0, PAPER)
	_text(Vector2(at.x - REARM_LABEL_W * 0.5, at.y - dir2.y * 34.0 + (26.0 if dir2.y <= 0.0 else -14.0)), _rearm_label, lpx, PAPER, HORIZONTAL_ALIGNMENT_CENTER, null, REARM_LABEL_W)


## T-369: the groups (a `group` key in the targets' info) whose on-screen marks lie closer than group_px apart on
## average (the mean distance to the nearest other mark): each drawn here as one diamond at `group_pos` with
## "<group_label> <range>" and the selected member's label under it. Returns the groups drawn this way.
func _collapsed_groups(targets: Array, f: JetFlight, cam: Camera3D, vp: Vector2, reach: float, picked: Variant) -> Dictionary:
	var by: Dictionary = {}
	for n: Variant in targets:
		if not JetTargets.alive(n):
			continue
		var d: Dictionary = JetTargets.info(n)
		var g: String = str(d.get("group", ""))
		if g == "" or not bool(d.get("hostile", false)):
			continue
		var p: Vector3 = d["pos"]
		if p.distance_to(f.s.pos) > reach or cam.is_position_behind(p):
			continue
		if not by.has(g):
			by[g] = {"pts": [], "info": d, "picked": null}
		(by[g]["pts"] as Array).append(cam.unproject_position(p))
		if n == picked:
			by[g]["picked"] = d
	var out: Dictionary = {}
	var gpx: float = float(mc.get("group_px", 40.0))
	var dk: float = float(mc.get("diamond_px", 10.0))
	var bk: float = float(mc.get("bracket_px", 20.0))
	for g: String in by.keys():
		var pts: Array = by[g]["pts"]
		var mean_nn: float = INF
		if pts.size() >= 2:
			var sum: float = 0.0
			for i: int in pts.size():
				var nn: float = INF
				for j: int in pts.size():
					if i != j:
						nn = minf(nn, (pts[i] as Vector2).distance_to(pts[j]))
				sum += nn
			mean_nn = sum / float(pts.size())
		if mean_nn >= gpx:
			continue
		var d: Dictionary = by[g]["info"]
		var gp: Vector3 = d.get("group_pos", d["pos"])
		if cam.is_position_behind(gp):
			continue
		var s2: Vector2 = cam.unproject_position(gp)
		if not Rect2(Vector2.ZERO, vp).has_point(s2):
			continue
		out[g] = true
		var col: Color = DEMON if bool(d.get("air", true)) else AMBER
		_diamond(s2, dk * 1.3, col)
		groups_drawn += 1
		marks_drawn += 1
		var px: int = int(mc.get("label_px", 16))
		_text(s2 + Vector2(dk * 1.3 + 6.0, 5.0), ("%s %d m" % [str(d.get("group_label", g)), int(gp.distance_to(f.s.pos))]).strip_edges(), px, col)
		var pk: Variant = by[g]["picked"]
		if pk != null:
			_text(s2 + Vector2(dk * 1.3 + 6.0, 5.0 + float(JetHud.sz(px)) + 2.0), str((pk as Dictionary).get("label", "")), px, GOLD)
			for cc: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner: Vector2 = s2 + cc * bk
				_line(corner, corner - Vector2(cc.x * 8.0, 0.0), GOLD)
				_line(corner, corner - Vector2(0.0, cc.y * 8.0), GOLD)
	return out


func _lock_ring(f: JetFlight, cam: Camera3D) -> void:
	var lk: JetLock = weapons.get(&"lock") as JetLock
	if lk == null or lk.target == null or not JetTargets.alive(lk.target):
		return
	var p: Vector3 = JetTargets.info(lk.target)["pos"]
	if cam.is_position_behind(p):
		return
	var c: Vector2 = cam.unproject_position(p)
	var r0: float = float(mc.get("ring_from_px", 72.0))
	var r1: float = float(mc.get("ring_to_px", 24.0))
	if lk.locked:
		draw_arc(c, r1, 0.0, TAU, 40, DARK, 6.0)
		draw_arc(c, r1, 0.0, TAU, 40, RED, 4.0)
		var key := JetFlight.key(&"jet_missile", GLSettings.using_pad)
		var cue := "LOCKED   [%s] FIRE" % key if key != "" else "MISSILE LOCKED"
		var width := _type.get_string_size(cue, HORIZONTAL_ALIGNMENT_LEFT, -1.0, JetHud.sz(18)).x + 22.0
		var origin := c + Vector2(-width * 0.5, r1 + 12.0)
		draw_rect(Rect2(origin, Vector2(width, 30.0)), DARK)
		_text(origin + Vector2(0, 22), cue, 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, _type, width)
		return
	var r: float = lerpf(r0, r1, lk.progress)
	var sweep: float = TAU * maxf(0.04, lk.progress)
	draw_arc(c, r, -PI * 0.5, -PI * 0.5 + sweep, 40, DARK, 4.0)
	draw_arc(c, r, -PI * 0.5, -PI * 0.5 + sweep, 40, GOLD, 2.0)
	# the rest of the circle faint, so the ring's size reads from the first instant
	draw_arc(c, r, -PI * 0.5 + sweep, -PI * 0.5 + TAU, 40, Color(GOLD.r, GOLD.g, GOLD.b, 0.25), 1.0)


func _leads(f: JetFlight, cam: Camera3D) -> void:
	if not bool(GLSettings.values.get("jet_lead_indicator", true)) or f.phase != JetFlight.Phase.AIR:
		return
	for l: Dictionary in f.guns().leads(f.xf_drawn(), f.s.vel):   # (T-373: from the drawn jet, as the gun marker)
		var meet: Vector3 = l["meet"]
		var of: Vector3 = l["pos"]
		if cam.is_position_behind(meet):
			continue
		var l2: Vector2 = cam.unproject_position(meet)
		if not cam.is_position_behind(of):
			var o2: Vector2 = cam.unproject_position(of)
			if o2.distance_to(l2) > 26.0:
				draw_dashed_line(o2 + (l2 - o2).normalized() * 14.0, l2 - (l2 - o2).normalized() * 10.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.5, 6.0)
		draw_circle(l2, 7.0, DARK)
		draw_arc(l2, 6.0, 0.0, TAU, 16, GOLD, 2.0)
		draw_circle(l2, 1.8, GOLD)
		leads_drawn += 1


func _rocket_pip(cam: Camera3D) -> void:
	var p: Vector3 = weapons.get(&"rocket_impact")
	var f: JetFlight = _flight()
	if p.is_finite() and f != null:
		var d: Vector3 = f.drawn_shift()   # (T-373: with the drawn jet, as the bomb sight's point)
		p += Vector3(d.x, 0.0, d.z)
	if not p.is_finite() or cam.is_position_behind(p):
		return
	var c: Vector2 = cam.unproject_position(p)
	var r: float = float(mc.get("rocket_pip_px", 9.0))
	draw_arc(c, r, 0.0, TAU, 20, DARK, 4.0)
	draw_arc(c, r, 0.0, TAU, 20, AMBER, 2.0)
	_line(c + Vector2(-r - 7.0, 0.0), c + Vector2(-r + 2.0, 0.0), AMBER)
	_line(c + Vector2(r - 2.0, 0.0), c + Vector2(r + 7.0, 0.0), AMBER)
	_line(c + Vector2(0.0, r - 2.0), c + Vector2(0.0, r + 7.0), AMBER)


func _bomb(f: JetFlight, cam: Camera3D, vp: Vector2) -> void:
	var sight: JetBombsight = weapons.get(&"sight") as JetBombsight
	if sight == null:
		return
	if sight.result_left > 0.0 and sight.result_text != "":
		_text(Vector2(vp.x * 0.5 - 300.0, 190.0), "BOMBS: " + sight.result_text, 30, GOLD if sight.result_good else DIM, HORIZONTAL_ALIGNMENT_CENTER, _type, 600.0)
	if sight.view_on:
		_text(Vector2(vp.x * 0.5 - 300.0, vp.y - 150.0), "BOMB VIEW  [%s]" % JetFlight.key(&"jet_bomb_view", GLSettings.using_pad), 20, DIM, HORIZONTAL_ALIGNMENT_CENTER, _type, 600.0)
	var p: Vector3 = sight.impact_drawn()   # (T-373: where the drawn frame has it)
	if not p.is_finite() or cam.is_position_behind(p):
		return
	var b: Vector2 = cam.unproject_position(p)
	var col: Color = RED if sight.hot else AMBER
	draw_rect(Rect2(b - Vector2(9, 9), Vector2(18, 18)), DARK, false, 4.0)
	draw_rect(Rect2(b - Vector2(8, 8), Vector2(16, 16)), col, false, 2.0)
	if sight.drop_cue():
		var blink: bool = fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.32
		_text(b + Vector2(-80.0, -26.0), "DROP", 30, RED if blink else GOLD, HORIZONTAL_ALIGNMENT_CENTER, _type, 160.0)


# ---------------------------------------------------------------- the panel

func _panel(f: JetFlight, br: Vector2) -> void:
	var r: Dictionary = weapons.call(&"readout")
	var px: int = int(mc.get("panel_px", 20))
	var x: float = br.x - 300.0
	var y: float = br.y - 330.0   # (over JetHud's airframe line and silhouette)
	var in_hand: int = int(r["mode"])
	var mcol: Color = (GOLD if in_hand == JetWeapons.Mode.MISSILE else DIM) if int(r["missiles"]) > 0 else Color(RED.r, RED.g, RED.b, 0.7)
	var rcol: Color = (GOLD if in_hand == JetWeapons.Mode.ROCKET else DIM) if int(r["rockets"]) > 0 else Color(RED.r, RED.g, RED.b, 0.7)
	_text(Vector2(x - 18.0, y - 30.0), ">" if in_hand == JetWeapons.Mode.MISSILE else "", px, GOLD)
	_text(Vector2(x, y - 30.0), "IRRLICHT", px - 2, mcol, HORIZONTAL_ALIGNMENT_LEFT, _type)
	# one pip per missile carried
	var cap: int = int(r["capacity"])
	for k: int in cap:
		var pr: Rect2 = Rect2(x + 120.0 + 16.0 * k, y - 44.0, 10.0, 16.0)
		draw_rect(pr.grow(1.5), DARK)
		draw_rect(pr, mcol if k < int(r["missiles"]) else Color(0.2, 0.19, 0.18, 0.9))
	_text(Vector2(x - 18.0, y), ">" if in_hand == JetWeapons.Mode.ROCKET else "", px, GOLD)
	_text(Vector2(x, y), "HAGEL", px - 2, rcol, HORIZONTAL_ALIGNMENT_LEFT, _type)
	_text(Vector2(x, y), "%d" % int(r["rockets"]), px + 4, rcol, HORIZONTAL_ALIGNMENT_RIGHT, null, 172.0)
	if in_hand == JetWeapons.Mode.MISSILE and int(r["missiles"]) > 0:
		var st: String = "MISSILE LOCKED" if bool(r["locked"]) else ("HOLD AIM FOR LOCK" if r["lock_target"] != null else "NO LOCK  •  FIRES STRAIGHT")
		_text(Vector2(x, y + 26.0), st, 16, RED if bool(r["locked"]) else (GOLD if r["lock_target"] != null else DIM), HORIZONTAL_ALIGNMENT_LEFT, _type)
	elif int(r["missiles"]) <= 0 and bool(_pc.get("on", false)) and f.phase == JetFlight.Phase.AIR:
		# (T-392: out of Irrlicht: where the next load is, or how long the crew still needs)
		var cd: int = ceili(float(weapons.get(&"pass_cd")))
		if cd <= 0:
			_text(Vector2(x, y + 26.0), str(_pc.get("panel_text", "")), 16, GOLD, HORIZONTAL_ALIGNMENT_LEFT, _type)
		else:
			if cd != _wait_s:
				_wait_s = cd
				_wait_label = str(_pc.get("panel_wait_text", "%d")) % cd
			_text(Vector2(x, y + 26.0), _wait_label, 16, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	if JetKeyHints.showing(f):
		return   # (UPDATE 27b, T-374: the key strip shows these keys; the line comes back when the strip is off)
	var pad: bool = GLSettings.using_pad
	var keys: String = "[%s] fire  [%s] switch  [%s] next  [%s] nearest  [%s] bomb view" % [
		JetFlight.key(&"jet_missile", pad), JetFlight.key(&"jet_weapon_mode", pad), JetFlight.key(&"jet_target_next", pad),
		JetFlight.key(&"jet_target_nearest", pad), JetFlight.key(&"jet_bomb_view", pad)]
	_text(Vector2(br.x - 760.0, br.y + 22.0), keys, 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT, _type, 760.0)
