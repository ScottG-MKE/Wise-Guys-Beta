extends CanvasLayer
## All on-screen UI, built in code: money, heat stars, clock, prompts, subtitles,
## vibe choices, the analog radio dial, letterbox/title cards and the ledger.

const AMBER := Color(1.0, 0.78, 0.35)
const CREAM := Color(0.97, 0.93, 0.82)

class FlameBar extends Control:
	## Heat: up to five flames. They flicker, and blink while the cops have lost sight of you.
	var heat = 0
	var blink = false
	var t = 0.0
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _flame(c: Vector2, sc: float, outer: Color, inner: Color, ph: float) -> void:
		var pts = PackedVector2Array()
		var wob = sin(t * 9.0 + ph) * 2.0
		for k in 24:
			var a = float(k) / 24.0 * TAU
			# teardrop: round bottom, pointed flickering top
			var r = 1.0
			var x = sin(a)
			var y = -cos(a)
			if y < 0.0:
				r = 1.0 + (-y) * (0.9 + 0.25 * sin(t * 11.0 + ph + a * 3.0))
				x *= (1.0 - (-y) * 0.55)
			pts.append(c + Vector2(x * 9.0 + (wob * -y if y < 0 else 0.0), y * 9.0 * r) * sc)
		draw_colored_polygon(pts, outer)
		var pts2 = PackedVector2Array()
		for p in pts:
			pts2.append(c + (p - c) * 0.55 + Vector2(0, 3.5 * sc))
		draw_colored_polygon(pts2, inner)
	func _draw() -> void:
		for i in 5:
			var c = Vector2(size.x - 18 - (4 - i) * 34, 24)
			var lit = i < heat
			if lit and not (blink and fmod(t, 0.8) < 0.4):
				_flame(c, 1.15, Color(0.95, 0.3, 0.05), Color(1.0, 0.85, 0.25), i * 1.7)
			elif lit:
				_flame(c, 1.15, Color(0.5, 0.18, 0.05), Color(0.6, 0.4, 0.15), i * 1.7)
			else:
				_flame(c, 1.0, Color(0.25, 0.25, 0.25, 0.45), Color(0.32, 0.32, 0.32, 0.45), 0.0)

class Minimap extends Control:
	## GTA-style radar: rotates with the camera, player arrow in the middle.
	var full = false
	var meters_per_px = 0.75
	var t = 0.0
	func _process(d: float) -> void:
		t += d
		if visible:
			queue_redraw()
	func _xf(p: Vector3, center: Vector3, yaw: float, mid: Vector2, scale: float) -> Vector2:
		var dx = p.x - center.x
		var dz = p.z - center.z
		if full:
			return mid + Vector2(dx, dz) * scale
		return mid + Vector2(dx * cos(yaw) - dz * sin(yaw), dx * sin(yaw) + dz * cos(yaw)) * scale
	func _rect(r: Rect2, center: Vector3, yaw: float, mid: Vector2, scale: float, col: Color) -> void:
		var pts = PackedVector2Array()
		for c in [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]:
			pts.append(_xf(Vector3(c.x, 0, c.y), center, yaw, mid, scale))
		draw_colored_polygon(pts, col)
	func _draw() -> void:
		var w = Game.world
		var p = Game.active_char
		if w == null or p == null:
			return
		var mid = size * 0.5
		var center: Vector3 = Game.vehicle.global_position if Game.vehicle else p.global_position
		var me: Vector3 = center
		var yaw: float = Game.cam.yaw if Game.cam and not full else 0.0
		var scale = 1.0 / meters_per_px
		if full:
			center = Vector3(30, 0, 68)
			scale = min(size.x / 570.0, size.y / 370.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.14, 0.16, 0.92))
		# water
		_rect(Rect2(-400, -700, 1100, 589), center, yaw, mid, scale, Color(0.12, 0.25, 0.38))
		# airport tarmac
		_rect(Rect2(140, -100, 160, 200), center, yaw, mid, scale, Color(0.2, 0.21, 0.2))
		for r in w.map_sidewalks:
			_rect(r, center, yaw, mid, scale, Color(0.32, 0.32, 0.33))
		for r in w.map_buildings:
			_rect(r, center, yaw, mid, scale, Color(0.55, 0.47, 0.38))
		var font = ThemeDB.fallback_font
		for ic in w.map_icons:
			var sp = _xf(ic[0], center, yaw, mid, scale)
			draw_circle(sp, 8.0, Color(0, 0, 0, 0.75))
			draw_string(font, sp + Vector2(-5, 5), ic[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ic[2])
		# police
		for c in get_tree().get_nodes_in_group("police_car"):
			var cp = _xf(c.global_position, center, yaw, mid, scale)
			var col = Color(1, 0.15, 0.1) if fmod(t, 0.5) < 0.25 else Color(0.2, 0.4, 1.0)
			draw_circle(cp, 4.5, col if c.siren_on else Color(0.5, 0.6, 1.0))
		for n in get_tree().get_nodes_in_group("npc"):
			if n.role in ["cop", "guard"] and n.alive and (n.hostile or Game.police.heat > 0):
				draw_circle(_xf(n.global_position, center, yaw, mid, scale), 3.0, Color(1, 0.3, 0.3))
		# heat search area
		if Game.police and Game.police.heat > 0:
			draw_arc(_xf(Game.police.last_known, center, yaw, mid, scale), (30.0 + Game.police.heat * 12.0) * scale, 0, TAU, 40, Color(1, 0.25, 0.15, 0.5), 2.0)
		# objective marker (clamped to the edge)
		if Game.main and Game.main._marker and Game.main._marker.visible:
			var mp = _xf(Game.main._marker.global_position, center, yaw, mid, scale)
			if not full:
				var off = mp - mid
				var lim = mid.x - 10.0
				if off.length() > lim:
					mp = mid + off.normalized() * lim
			draw_circle(mp, 7.0, Color(0, 0, 0, 0.8))
			draw_circle(mp, 5.0, Color(1.0, 0.85, 0.2))
		# player arrow
		var ap = _xf(me, center, yaw, mid, scale)
		var heading: float = (Game.vehicle.rotation.y if Game.vehicle else p.rotation.y)
		var rel = 0.0 if not full else 0.0
		rel = -(heading - yaw) if not full else -heading
		var tri = PackedVector2Array([Vector2(0, -9), Vector2(6, 7), Vector2(0, 3), Vector2(-6, 7)])
		draw_circle(ap, 10.0, Color(0, 0, 0, 0.5))
		var out = PackedVector2Array()
		for v in tri:
			out.append(ap + v.rotated(rel))
		draw_colored_polygon(out, Color(1, 1, 1))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.75, 0.4), false, 2.0)
		if not full:
			draw_string(font, Vector2(size.x * 0.5 - 4, 14), "N" if false else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

class Crosshair extends Control:
	var aiming = false
	var on_target = false
	func _draw() -> void:
		var c = size * 0.5
		var col = Color(1, 0.25, 0.2) if on_target else Color(1, 1, 1, 0.9)
		if aiming:
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(c + d * 5.0, c + d * 13.0, Color(0, 0, 0, 0.7), 4.0)
				draw_line(c + d * 5.0, c + d * 13.0, col, 2.0)
		draw_circle(c, 2.5, col)

class RadioDial extends Control:
	var dial = 101.5
	var station = -1
	var on = true
	var stations: Array = []
	func _draw() -> void:
		var r = Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.13, 0.08, 0.05, 0.92))
		draw_rect(r.grow(-6), Color(0.95, 0.72, 0.38, 0.9 if on else 0.25))
		draw_rect(r, Color(0.6, 0.6, 0.6), false, 3.0)
		var x0 = 24.0
		var x1 = size.x - 24.0
		var font = ThemeDB.fallback_font
		for f in range(88, 109):
			var x: float = lerp(x0, x1, (f - 88) / 20.0)
			var tall = f % 2 == 0
			draw_line(Vector2(x, 14), Vector2(x, 14 + (16 if tall else 9)), Color(0.15, 0.08, 0.03), 2.0)
			if tall:
				draw_string(font, Vector2(x - 10, 46), str(f), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.15, 0.08, 0.03))
		for s in stations:
			var sx: float = lerp(x0, x1, (s["freq"] - 88.0) / 20.0)
			draw_string(font, Vector2(sx - 18, 66), s["call"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.45, 0.1, 0.05))
		var nx: float = lerp(x0, x1, (dial - 88.0) / 20.0)
		draw_line(Vector2(nx, 8), Vector2(nx, size.y - 8), Color(0.85, 0.05, 0.02), 3.0)
		draw_string(font, Vector2(8, size.y - 6), "FM", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.15, 0.08, 0.03))

var root: Control
var money_lbl: Label
var flash_lbl: Label
var clock_lbl: Label
var char_lbl: Label
var stars: FlameBar
var minimap: Minimap
var hint_lbl: Label
var _hint_t = 0.0
var _hint_armed_t = 0.0
var notify_lbl: Label
var objective_lbl: Label
var prompt_lbl: Label
var sub_lbl: RichTextLabel
var choices_box: VBoxContainer
var crosshair: Crosshair
var health_bar: ProgressBar
var weapon_lbl: Label
var radio_box: Control
var radio_dial: RadioDial
var radio_info: Label
var radio_talk_lbl: Label
var chatter_lbl: Label
var top_bar: ColorRect
var bot_bar: ColorRect
var title_lbl: Label
var fade: ColorRect
var big_lbl: Label
var big_sub: Label
var progress_bar: ProgressBar
var progress_lbl: Label
var ledger: PanelContainer
var ledger_lbl: Label
var title_screen: Control
var hurt: ColorRect
var help_lbl: Label
var _notify_t = 0.0
var _flash_t = 0.0
var _chatter_t = 0.0
var _title_t = 0.0
var _progress_t = 0.0
var _choice_cb: Callable
var _choice_count = 0
var obj_bg: TextureRect
var film: ColorRect
var name_lbl: Label
var role_lbl: Label
var react_lbl: Label
var _react_t = 0.0
var _convo = false
var choice_panel: PanelContainer
const FILM_SHADER = """
shader_type canvas_item;
// Film grade over the 3D view during scenes, without reading the screen: multiply blend gives a
// warm 70s print tint, a vignette and a little moving grain.
render_mode blend_mul;
uniform float amount = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5));
	float vig = mix(1.0, smoothstep(0.86, 0.32, d) * 0.5 + 0.5, 0.85);
	float g = 1.0 - h(floor(uv * vec2(800.0, 450.0)) + fract(TIME * 13.0) * 100.0) * 0.07;
	vec3 tint = vec3(1.0, 0.95, 0.85) * vig * g;
	COLOR = vec4(mix(vec3(1.0), tint, amount), 1.0);
}
"""

## Anchors a control and sets its offsets explicitly (position is relative to the anchor).
func _place(c: Control, preset: int, pos: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + sz.x
	c.offset_bottom = pos.y + sz.y

func _lbl(text: String, size: int, color := CREAM, parent: Control = null) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	(parent if parent else root).add_child(l)
	return l

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hurt = ColorRect.new()
	hurt.color = Color(0.6, 0, 0, 0)
	hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt)

	# top right: stars, money, clock
	stars = FlameBar.new()
	_place(stars, Control.PRESET_TOP_RIGHT, Vector2(-210, 16), Vector2(190, 50))
	root.add_child(stars)
	money_lbl = _lbl("", 26, Color(0.55, 0.9, 0.5))
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(money_lbl, Control.PRESET_TOP_RIGHT, Vector2(-520, 58), Vector2(500, 70))
	flash_lbl = _lbl("", 22, AMBER)
	flash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(flash_lbl, Control.PRESET_TOP_RIGHT, Vector2(-520, 128), Vector2(500, 30))
	clock_lbl = _lbl("", 22, CREAM)
	clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(clock_lbl, Control.PRESET_TOP_RIGHT, Vector2(-520, 160), Vector2(500, 30))

	# top left: character + objective, on a soft dark backing so it reads over bright streets
	obj_bg = TextureRect.new()
	var gt = GradientTexture2D.new()
	var gr = Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.62))
	gr.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = gr
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 8
	obj_bg.texture = gt
	obj_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	obj_bg.stretch_mode = TextureRect.STRETCH_SCALE
	obj_bg.position = Vector2(0, 8)
	obj_bg.size = Vector2(760, 120)
	obj_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(obj_bg)
	char_lbl = _lbl("", 22, AMBER)
	char_lbl.position = Vector2(24, 18)
	objective_lbl = _lbl("", 21, CREAM)
	objective_lbl.position = Vector2(24, 50)
	objective_lbl.size = Vector2(620, 200)
	objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# left middle: notifications and police radio chatter
	notify_lbl = _lbl("", 21, CREAM)
	notify_lbl.position = Vector2(24, 300)
	notify_lbl.size = Vector2(560, 120)
	notify_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chatter_lbl = _lbl("", 19, Color(0.55, 0.75, 1.0))
	chatter_lbl.position = Vector2(24, 430)
	chatter_lbl.size = Vector2(560, 120)
	chatter_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# bottom left: health and weapon
	health_bar = ProgressBar.new()
	_place(health_bar, Control.PRESET_BOTTOM_LEFT, Vector2(24, -100), Vector2(260, 18))
	health_bar.show_percentage = false
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.75, 0.15, 0.1)
	health_bar.add_theme_stylebox_override("fill", sb)
	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	health_bar.add_theme_stylebox_override("background", bg)
	root.add_child(health_bar)
	weapon_lbl = _lbl("", 20, CREAM)
	_place(weapon_lbl, Control.PRESET_BOTTOM_LEFT, Vector2(24, -78), Vector2.ZERO)
	help_lbl = _lbl("ESC menu   H hint (lowers Respect)   T center on target   V first person   M map   TAB ledger   7/8/9 crew", 14, Color(1, 1, 1, 0.55))
	_place(help_lbl, Control.PRESET_BOTTOM_LEFT, Vector2(24, -40), Vector2.ZERO)

	# center
	crosshair = Crosshair.new()
	crosshair.size = Vector2(40, 40)
	_place(crosshair, Control.PRESET_CENTER, Vector2(-20, -20), Vector2.ZERO)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	minimap = Minimap.new()
	_place(minimap, Control.PRESET_BOTTOM_LEFT, Vector2(24, -330), Vector2(240, 220))
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	hint_lbl = _lbl("", 21, Color(0.75, 0.95, 1.0))
	_place(hint_lbl, Control.PRESET_CENTER_TOP, Vector2(-450, 120), Vector2(900, 120))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress_lbl = _lbl("", 22, AMBER)
	_place(progress_lbl, Control.PRESET_CENTER, Vector2(-300, 60), Vector2(600, 30))
	progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_bar = ProgressBar.new()
	_place(progress_bar, Control.PRESET_CENTER, Vector2(-150, 95), Vector2(300, 14))
	progress_bar.show_percentage = false
	progress_bar.max_value = 1.0
	progress_bar.visible = false
	root.add_child(progress_bar)

	# bottom center: prompt, subtitles, choices
	prompt_lbl = _lbl("", 22, AMBER)
	_place(prompt_lbl, Control.PRESET_CENTER_BOTTOM, Vector2(-400, -300), Vector2(800, 90))
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sub_lbl = RichTextLabel.new()
	sub_lbl.bbcode_enabled = true
	sub_lbl.fit_content = true
	sub_lbl.scroll_active = false
	_place(sub_lbl, Control.PRESET_CENTER_BOTTOM, Vector2(-560, -180), Vector2(1120, 120))
	sub_lbl.add_theme_font_size_override("normal_font_size", 26)
	sub_lbl.add_theme_constant_override("outline_size", 8)
	sub_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub_lbl)
	choice_panel = PanelContainer.new()
	var cps = StyleBoxFlat.new()
	cps.bg_color = Color(0.04, 0.03, 0.02, 0.78)
	cps.border_color = Color(AMBER, 0.55)
	cps.border_width_left = 3
	cps.set_content_margin_all(16)
	cps.corner_radius_top_left = 2
	choice_panel.add_theme_stylebox_override("panel", cps)
	_place(choice_panel, Control.PRESET_CENTER_RIGHT, Vector2(-500, -190), Vector2(470, 10))
	choice_panel.visible = false
	root.add_child(choice_panel)
	var cv = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	choice_panel.add_child(cv)
	var hdr = _lbl("HOW DO YOU PLAY IT?", 17, Color(AMBER, 0.85), cv)
	hdr.add_theme_constant_override("outline_size", 0)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 6)
	cv.add_child(choices_box)
	var foot = _lbl("1-%d or click.  Your mood, your words.", 14, Color(1, 1, 1, 0.45), cv)
	foot.add_theme_constant_override("outline_size", 0)
	foot.name = "foot"
	# conversation name card (lower third, above the letterbox)
	name_lbl = _lbl("", 30, CREAM)
	_place(name_lbl, Control.PRESET_BOTTOM_LEFT, Vector2(60, -236), Vector2(800, 40))
	role_lbl = _lbl("", 17, Color(AMBER, 0.9))
	_place(role_lbl, Control.PRESET_BOTTOM_LEFT, Vector2(62, -198), Vector2(800, 26))
	react_lbl = _lbl("", 20, CREAM)
	_place(react_lbl, Control.PRESET_BOTTOM_LEFT, Vector2(62, -170), Vector2(800, 30))

	# radio
	radio_box = Control.new()
	_place(radio_box, Control.PRESET_CENTER_BOTTOM, Vector2(-260, -104), Vector2(520, 100))
	radio_box.visible = false
	radio_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(radio_box)
	radio_dial = RadioDial.new()
	radio_dial.size = Vector2(520, 76)
	radio_dial.stations = Game.radio.STATIONS if Game.radio else []
	radio_box.add_child(radio_dial)
	radio_info = _lbl("", 17, AMBER, radio_box)
	radio_info.position = Vector2(0, 78)
	radio_info.size = Vector2(520, 24)
	radio_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	radio_talk_lbl = _lbl("", 19, Color(0.9, 0.95, 1.0))
	_place(radio_talk_lbl, Control.PRESET_CENTER_BOTTOM, Vector2(-500, -190), Vector2(1000, 60))
	radio_talk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	radio_talk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# ledger
	ledger = PanelContainer.new()
	_place(ledger, Control.PRESET_CENTER, Vector2(-280, -230), Vector2(560, 460))
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.12, 0.08, 0.05, 0.94)
	ps.border_color = AMBER
	ps.set_border_width_all(2)
	ps.set_content_margin_all(24)
	ledger.add_theme_stylebox_override("panel", ps)
	ledger.visible = false
	root.add_child(ledger)
	ledger_lbl = _lbl("", 20, CREAM, ledger)

	# cinematic layers
	top_bar = ColorRect.new()
	top_bar.color = Color.BLACK
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.size.y = 0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	bot_bar = ColorRect.new()
	bot_bar.color = Color.BLACK
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bot_bar)
	root.move_child(sub_lbl, root.get_child_count() - 1)
	film = ColorRect.new()
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm = ShaderMaterial.new()
	var fsh = Shader.new()
	fsh.code = FILM_SHADER
	fm.shader = fsh
	film.material = fm
	film.visible = false
	root.add_child(film)
	fm.set_shader_parameter("amount", 0.0)
	root.move_child(film, 1)   # under every HUD label, over the 3D view
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	title_lbl = _lbl("", 44, CREAM)
	title_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	big_lbl = _lbl("", 96, Color(0.85, 0.12, 0.08))
	big_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big_sub = _lbl("", 26, CREAM)
	big_sub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big_sub.position.y = 90
	update_weapon()

func _process(delta: float) -> void:
	var p = Game.active_char
	if p:
		health_bar.value = p.health
		health_bar.max_value = p.max_health
		money_lbl.text = "$%s dirty\n$%s clean" % [Game.fmt_money(Game.dirty()), Game.fmt_money(Game.clean())]
		char_lbl.text = {"Johnny": "JOHNNY \"BOY\" TAYLOR", "Bobby": "BOBBY McCORMICK", "Frankie": "FRANKIE VINCHENZO"}.get(p.char_name, p.char_name)
		crosshair.visible = p.armed() and Game.vehicle == null and not Game.input_locked() and not p.dead
		crosshair.aiming = p.aiming
		crosshair.on_target = Game.cam.aim_target != null
		crosshair.queue_redraw()
	clock_lbl.text = Game.clock_text() + ("   1967" if Game.checkpoint == "freeroam" else "   DEC 11, 1978")
	_notify_t -= delta
	if _notify_t <= 0.0:
		notify_lbl.text = ""
	_flash_t -= delta
	if _flash_t <= 0.0:
		flash_lbl.text = ""
	_chatter_t -= delta
	chatter_lbl.modulate.a = clamp(_chatter_t, 0.0, 1.0)
	_title_t -= delta
	title_lbl.modulate.a = 0.0 if _convo and not (Game.cutscene and Game.cutscene.playing) else clamp(_title_t, 0.0, 1.0)
	_progress_t -= delta
	if _progress_t <= 0.0:
		progress_bar.visible = false
		progress_lbl.text = ""
	hurt.color.a = max(0.0, hurt.color.a - delta * 0.8)
	var hide_hud: bool = top_bar.size.y > 2.0 or title_screen != null
	obj_bg.visible = not hide_hud and objective_lbl.text != ""
	if obj_bg.visible:
		obj_bg.size.y = 52.0 + objective_lbl.get_line_count() * objective_lbl.get_line_height() + 14.0
	_react_t -= delta
	if _toast:
		_toast_t -= delta
		_toast.modulate.a = clamp(_toast_t, 0.0, 1.0)
	react_lbl.modulate.a = clamp(_react_t, 0.0, 1.0)
	var fa = film.material.get_shader_parameter("amount")
	var fw = 1.0 if (_convo or (Game.cutscene and Game.cutscene.playing)) else 0.0
	fa = move_toward(float(fa) if fa != null else 0.0, fw, delta * 1.5)
	film.material.set_shader_parameter("amount", fa)
	film.visible = fa > 0.01
	_hint_t -= delta
	_hint_armed_t -= delta
	if _hint_t <= 0.0:
		hint_lbl.text = ""
	for c in [money_lbl, clock_lbl, stars, health_bar, weapon_lbl, objective_lbl, char_lbl, help_lbl, minimap, notify_lbl, chatter_lbl, flash_lbl, hint_lbl]:
		c.visible = not hide_hud
	if Input.is_action_just_pressed("hint") and Game.vehicle == null and not Game.input_locked() and title_screen == null:
		if _hint_armed_t > 0.0:
			_hint_armed_t = 0.0
			Game.buy_hint()
		else:
			_hint_armed_t = 3.0
			show_hint("Want a hint? It will LOWER your Respect by %d (you have %d), and you'll have to earn it back from your crew. Press H again to confirm." % [Game.hint_cost(), Game.meters["respect"]], 4.0)
	if Input.is_action_just_pressed("ledger") and not Game.input_locked():
		ledger.visible = not ledger.visible
		_update_ledger()

# ------------------------------------------------------------------ api
func notify(text: String, secs := 4.0) -> void:
	notify_lbl.text = text
	_notify_t = secs

func show_hint(text: String, secs := 9.0) -> void:
	hint_lbl.text = text
	_hint_t = secs

func flash_money(text: String) -> void:
	flash_lbl.text = text
	_flash_t = 2.5

func radio_chatter(text: String) -> void:
	chatter_lbl.text = "[POLICE RADIO]  " + text
	_chatter_t = 7.0
	Game.sfx.play_ui(Game.sfx.noise_loop if false else Game.sfx.click, -14)

func set_objective(text: String) -> void:
	objective_lbl.text = text

func set_prompt(text: String) -> void:
	prompt_lbl.text = text

func set_heat(h: int, blink: bool) -> void:
	stars.heat = h
	stars.blink = blink

func update_weapon() -> void:
	var p = Game.active_char
	if p == null:
		weapon_lbl.text = ""
		return
	var w: Dictionary = p.cur_weapon()
	var def: Dictionary = Game.WEAPONS[w["key"]]
	if w["key"] == "fists":
		weapon_lbl.text = "Fists   (1-4 or wheel to switch, Q holster)"
	else:
		weapon_lbl.text = "%s   %d / %d%s" % [def["name"], w["ammo"], w["reserve"], "   [quiet]" if not def["loud"] else ""]

func show_progress(text: String, v: float) -> void:
	if v < 0.0:
		_progress_t = 0.0
		return
	progress_lbl.text = text
	progress_bar.value = clamp(v, 0.0, 1.0)
	progress_bar.visible = true
	_progress_t = 0.3

func hurt_flash() -> void:
	hurt.color.a = 0.35

## A visible notice whenever a meter moves. Losing points never restarts anything:
## it changes how people treat you until you earn it back.
var _toast: Label
var _toast_t = 0.0
func meter_toast(label: String, d: int, now: int) -> void:
	if _toast == null:
		_toast = _lbl("", 26, CREAM)
		_place(_toast, Control.PRESET_CENTER_TOP, Vector2(-450, 70), Vector2(900, 70))
		_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bad = d < 0
	if label == "Fed Pressure" or label == "Ego":
		bad = d > 0 if label == "Fed Pressure" else false
	var why = {"Respect": "Earn it back with your crew on the next jobs.", "Family": "Donna noticed. Make it up to her.", "Crew Trust": "The crew noticed.", "Fed Pressure": "Somebody downtown is taking notes."}
	_toast.text = "%s %s%d   (now %d)%s" % [label.to_upper(), "+" if d > 0 else "", d, now, ("\n" + why.get(label, "")) if bad else ""]
	_toast.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4) if bad else Color(0.6, 0.95, 0.55))
	_toast_t = 3.5

## Conversation look: subtitles move into the bottom letterbox bar, film grade on.
func convo_mode(on: bool) -> void:
	_convo = on
	if on:
		_place(sub_lbl, Control.PRESET_CENTER_BOTTOM, Vector2(-620, -100), Vector2(1240, 96))
	else:
		_place(sub_lbl, Control.PRESET_CENTER_BOTTOM, Vector2(-560, -180), Vector2(1120, 120))
		name_lbl.text = ""
		role_lbl.text = ""
		react_lbl.text = ""

func name_card(speaker: String, role: String) -> void:
	if not _convo:
		return
	if role == "":
		name_lbl.text = speaker.to_upper()
		role_lbl.text = ""
	else:
		var parts = role.split("|")
		name_lbl.text = parts[0]
		role_lbl.text = parts[1] if parts.size() > 1 else ""

func reaction(text: String, good: bool) -> void:
	if not _convo:
		notify(text, 2.5)
		return
	react_lbl.text = ("+ " if good else "- ") + text
	react_lbl.add_theme_color_override("font_color", Color(0.6, 0.95, 0.55) if good else Color(1.0, 0.55, 0.45))
	_react_t = 3.0

func show_subtitle(speaker: String, text: String) -> void:
	if text != "" and Game.vo:
		Game.vo.say(speaker, text)
	if not Game.settings["subtitles"] and text != "":
		sub_lbl.text = ""
		return
	if text == "":
		sub_lbl.text = ""
		return
	var cols = {"Johnny": "f2c15b", "Bobby": "8fc6ff", "Frankie": "ff8a6b", "Donna": "f7a8d0"}
	var col: String = cols.get(speaker.split(" ")[0], "e8e0c8")
	sub_lbl.text = "[center][color=#%s]%s:[/color]  %s[/center]" % [col, speaker.to_upper(), text] if speaker != "" else "[center]%s[/center]" % text

func hide_subtitle() -> void:
	sub_lbl.text = ""

func show_choices(opts: Array, greyed: Array, cb: Callable, hints: Array = []) -> void:
	hide_choices()
	_choice_cb = cb
	_choice_count = opts.size()
	for i in opts.size():
		var b = Button.new()
		var hint: String = hints[i] if i < hints.size() else ""
		b.text = ""
		b.custom_minimum_size = Vector2(436, 58 if hint != "" else 40)
		var tl = Label.new()
		tl.text = "%d    %s" % [i + 1, String(opts[i]).to_upper()]
		tl.add_theme_font_size_override("font_size", 21)
		tl.add_theme_color_override("font_color", AMBER if not greyed[i] else Color(0.45, 0.4, 0.36))
		tl.position = Vector2(14, 5)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tl)
		var st = StyleBoxFlat.new()
		st.bg_color = Color(0.1, 0.07, 0.04, 0.0)
		st.content_margin_left = 12
		st.content_margin_bottom = 16 if hint != "" else 4
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("disabled", st)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var hv = st.duplicate()
		hv.bg_color = Color(0.55, 0.32, 0.1, 0.55)
		hv.border_color = AMBER
		hv.border_width_left = 3
		b.add_theme_stylebox_override("hover", hv)
		b.add_theme_stylebox_override("pressed", hv)
		b.add_theme_color_override("font_color", AMBER if not greyed[i] else Color(0.45, 0.4, 0.36))
		b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.85))
		b.add_theme_color_override("font_disabled_color", Color(0.45, 0.4, 0.36))
		b.disabled = greyed[i]
		if hint != "":
			var hl = Label.new()
			hl.text = ("(tried it, no good)" if greyed[i] else hint)
			hl.add_theme_font_size_override("font_size", 15)
			hl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7, 0.6 if not greyed[i] else 0.35))
			hl.position = Vector2(40, 33)
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(hl)
		var idx = i
		b.pressed.connect(func(): _pick(idx))
		choices_box.add_child(b)
	var foot = choice_panel.find_child("foot", true, false)
	if foot:
		foot.text = "Press 1-%d or click.  You pick the mood, your guy picks the words." % opts.size()
	choice_panel.visible = true
	choice_panel.size.y = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _pick(i: int) -> void:
	if _choice_cb.is_valid():
		var cb = _choice_cb
		_choice_cb = Callable()
		cb.call(i)

func _unhandled_input(e: InputEvent) -> void:
	if _choice_cb.is_valid() and e is InputEventKey and e.pressed and not e.echo:
		var n: int = e.physical_keycode - KEY_1
		if n >= 0 and n < _choice_count:
			var b: Button = choices_box.get_child(n)
			if not b.disabled:
				_pick(n)

func hide_choices() -> void:
	choice_panel.visible = false
	for c in choices_box.get_children():
		c.queue_free()
	if _choice_count > 0 and title_screen == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_choice_count = 0

func letterbox(on: bool) -> void:
	var tw = create_tween().set_parallel(true)
	var h = 110.0 if on else 0.0
	tw.tween_property(top_bar, "size:y", h, 0.6)
	tw.tween_property(bot_bar, "offset_top", -h, 0.6)
	if on:
		prompt_lbl.text = ""

func title_card(text: String, secs := 3.5) -> void:
	title_lbl.text = text
	_title_t = secs

func fade_to(a: float, secs := 0.8) -> void:
	var tw = create_tween()
	tw.tween_property(fade, "color:a", a, secs)

func big_message(text: String, sub := "", col := Color(0.85, 0.12, 0.08)) -> void:
	if text != "":
		hide_subtitle()
		hide_choices()
		prompt_lbl.text = ""
	big_lbl.text = text
	big_lbl.add_theme_color_override("font_color", col)
	big_sub.text = sub

func update_radio(in_car: bool, on: bool, dial: float, st: int, warming: bool) -> void:
	radio_box.visible = in_car and top_bar.size.y < 2.0
	if not radio_box.visible:
		radio_talk_lbl.text = ""
		return
	radio_dial.dial = dial
	radio_dial.on = on
	radio_dial.station = st
	radio_dial.queue_redraw()
	if not on:
		radio_info.text = "Radio off   (C on/off, Z/X or mouse wheel to tune)"
	elif st >= 0:
		var s: Dictionary = Game.radio.STATIONS[st]
		radio_info.text = "%s %.1f  %s   |   %s" % [s["call"], s["freq"], s["name"], Game.radio.now_playing(st)]
	else:
		radio_info.text = "%.1f FM  ...static...   (Z/X or mouse wheel to tune)" % dial

func radio_talk(text: String) -> void:
	radio_talk_lbl.text = text

func _update_ledger() -> void:
	var m = Game.meters
	var lines = ["THE LEDGER\n"]
	for n in ["Johnny", "Bobby", "Frankie"]:
		lines.append("%-8s  dirty $%s   clean $%s" % [n, Game.fmt_money(Game.money[n]["dirty"]), Game.fmt_money(Game.money[n]["clean"])])
	lines.append("")
	lines.append("Respect            %d / 100" % m["respect"])
	lines.append("Family (Donna)     %d / 100" % m["family"])
	lines.append("Crew Trust         %d / 100" % m["crew_trust"])
	lines.append("Ego                %d / 100" % m["ego"])
	lines.append("Fed Pressure       %d / 100" % m["fed"])
	lines.append("")
	var inv: Array = Game.inventory.get(Game.cur_name(), [])
	lines.append("Carrying: " + (", ".join(inv) if not inv.is_empty() else "nothing"))
	lines.append("Bodies disposed: %d" % Game.flags.get("bodies_disposed", 0))
	lines.append("\nThese meters decide your ending.\n(TAB to close)")
	ledger_lbl.text = "\n".join(lines)

# ------------------------------------------------------------------ title screen
func show_title(on_pick: Callable) -> void:
	title_screen = Control.new()
	title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_screen)
	var shade = ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.01, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_screen.add_child(shade)
	var t = _lbl("WISE GUYS", 110, Color(0.95, 0.75, 0.3), title_screen)
	t.add_theme_constant_override("outline_size", 14)
	_place(t, Control.PRESET_CENTER_TOP, Vector2(-600, 90), Vector2(1200, 120))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st = _lbl("A Brooklyn crime saga, 1967 to 1980      prototype v0.5", 24, CREAM, title_screen)
	_place(st, Control.PRESET_CENTER_TOP, Vector2(-600, 210), Vector2(1200, 40))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box = VBoxContainer.new()
	_place(box, Control.PRESET_CENTER, Vector2(-260, -40), Vector2(520, 200))
	box.add_theme_constant_override("separation", 14)
	title_screen.add_child(box)
	for opt in [["New Game:  The Global Express Heist", "heist"], ["Skip to Brooklyn, 1967 (free roam)", "freeroam"], ["Quit", "quit"]]:
		var b = Button.new()
		b.text = opt[0]
		b.add_theme_font_size_override("font_size", 26)
		b.custom_minimum_size = Vector2(520, 56)
		var key: String = opt[1]
		b.pressed.connect(func(): _title_pick(key, on_pick))
		box.add_child(b)
	var controls = _lbl("WASD move   SHIFT sprint   SPACE jump/handbrake   MOUSE look   RMB aim   LMB shoot   R reload\nE interact/talk   F enter/exit car   G carry body   Q holster   1-4 weapons   TAB ledger   V first person\nIn the car: Z/X or wheel tune the radio, C radio on/off, H horn.   Aim a gun at a clerk to rob the till.\n1970s rules: cops only have radios in their cars, witnesses run to payphones. Silence them, or get gone.", 18, Color(1, 1, 1, 0.75), title_screen)
	_place(controls, Control.PRESET_CENTER_BOTTOM, Vector2(-700, -170), Vector2(1400, 140))
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _title_pick(key: String, cb: Callable) -> void:
	if key == "quit":
		get_tree().quit()
		return
	title_screen.queue_free()
	title_screen = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cb.call(key)
