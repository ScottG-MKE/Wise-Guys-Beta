extends CanvasLayer
## Pause menu (Esc): resume, full map, controls, settings, paid hints, restart, quit.

const HudScript = preload("res://scripts/hud.gd")
const AMBER = Color(1.0, 0.78, 0.35)
const CREAM = Color(0.97, 0.93, 0.82)

var panel: PanelContainer
var content: VBoxContainer
var is_open = false

func _ready() -> void:
	add_to_group("pause_menu")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade = ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_top = 80
	panel.offset_bottom = -80
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.06, 0.04, 0.96)
	ps.border_color = AMBER
	ps.set_border_width_all(2)
	ps.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", ps)
	add_child(panel)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	panel.add_child(h)
	var left = VBoxContainer.new()
	left.custom_minimum_size = Vector2(280, 0)
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	var title = Label.new()
	title.text = "WISE GUYS"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", AMBER)
	left.add_child(title)
	for item in [["Resume", "resume"], ["The Story", "story"], ["Map", "map"], ["Controls", "controls"], ["Settings", "settings"], ["Hint (lowers Respect)", "hint"], ["Restart chapter", "restart"], ["Quit to title", "title"], ["Quit game", "quit"]]:
		var b = Button.new()
		b.text = item[0]
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size = Vector2(280, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var key: String = item[1]
		b.pressed.connect(func(): _pick(key))
		left.add_child(b)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	h.add_child(content)
	visible = false

func _unhandled_input(e: InputEvent) -> void:
	if Game.hud == null or Game.hud.title_screen != null:
		return
	if e.is_action_pressed("pause"):
		if is_open:
			close()
		else:
			open("controls")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("map") and not is_open and not Game.input_locked():
		open("map")
		get_viewport().set_input_as_handled()

func open(tab: String) -> void:
	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show(tab)

func close() -> void:
	is_open = false
	visible = false
	get_tree().paused = false
	Game.last_unlock_ms = Time.get_ticks_msec()
	if Game.hud and Game.hud._choice_count == 0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pick(key: String) -> void:
	match key:
		"resume":
			close()
		"hint":
			close()
			Game.buy_hint()
		"restart":
			close()
			Game.ui_lock = 0
			get_tree().reload_current_scene()
		"title":
			close()
			Game.checkpoint = "title"
			Game.ui_lock = 0
			get_tree().reload_current_scene()
		"quit":
			get_tree().quit()
		_:
			_show(key)

func _clear() -> void:
	for c in content.get_children():
		c.queue_free()

func _label(text: String, size := 20, col := CREAM) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(l)
	return l

func _show(tab: String) -> void:
	_clear()
	match tab:
		"map":
			_label("MAP   (M opens this any time)", 26, AMBER)
			var m = HudScript.Minimap.new()
			m.full = true
			m.size_flags_vertical = Control.SIZE_EXPAND_FILL
			m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m.custom_minimum_size = Vector2(700, 420)
			m.clip_contents = true
			content.add_child(m)
			_label("B Evergreen Lounge   P Rocco's Pizzeria   J Goldstar Jewelers   H Johnny's house   S Kowal Bros. crusher   + St. Brendan's   G Global Express terminal   Yellow dot: your objective", 16)
		"controls":
			_label("CONTROLS", 26, AMBER)
			_label("On foot:  WASD move,  Shift sprint,  Space jump,  Mouse look\nRight mouse aim (auto-aim locks on if it's turned on),  Left mouse shoot,  R reload\n1-4 or mouse wheel switch weapon,  Q holster\nE talk / buy / use,  F get in a car,  G pick up or dump a body\nH hint (lowers Respect),  M map,  Tab ledger,  V first person,  T or middle mouse: center the view on the enemy or mission target,  Esc this menu\n7 / 8 / 9 switch between Johnny, Bobby and Frankie (Brooklyn only)", 19)
			_label("In a car:  WASD drive,  Space handbrake,  H horn,  F get out\nRadio:  Z / X or mouse wheel tune,  C on/off", 19)
			_label("Conversations:  press 1-4 or click a mood.  Space or Enter skips a line.\nThe wrong vibe gets you shut down and the conversation restarts. Some vibes get you killed.", 19)
			_label("Robbing:  aim a gun at a clerk and hold it until he empties the register.\nCops:  nobody has a radio on his belt. Witnesses run to payphones, beat cops run back to their car. Stop them first and nothing reaches dispatch. Lose them by breaking line of sight and leaving the red circle on the map.", 19)
		"story":
			_label("THE STORY SO FAR", 26, AMBER)
			_label("Brooklyn, 1967. Johnny \"Boy\" Taylor is twenty-two, married to Donna, and running errands for Uncle Sal Carbone with his two best friends: Bobby McCormick, the one with the ideas, and Frankie Vinchenzo, the one with the temper. Eleven years from now the three of them will pull the biggest cash robbery in American history at the Global Express terminal. Everything you do between now and then decides who walks away from it.", 19)
			_label("YOUR CHOICES COUNT", 22, AMBER)
			_label("What you say in conversations and how you handle every job moves the meters in your ledger (Tab). You'll see a notice every time one moves. Losing points never restarts anything: people just treat you differently until you earn it back on the next jobs.", 19)
			_label("Respect: what the crew and the bosses think of you. Hints cost Respect.\nMoney: dirty cash from jobs, clean cash after Dutch washes it.\nFamily: Donna and the kids. Lie too often or come home late and it drops.\nCrew Trust: whether Bobby and Frankie will back you when it counts.\nEgo: how big your head is getting. Big egos make enemies.\nHeat and Fed Pressure: the cops tonight, and the government's long memory.", 19)
			_label("Six endings are waiting at the end of the road, and these meters, plus a few choices you can't take back, decide which one is yours.", 19)
			_label("Difficulty: Story mode helps you aim and drive. OG Gangster mode (Settings) turns that off, makes enemies deadlier and hints cost 2 Respect. Made for replays.", 17, Color(1, 1, 1, 0.7))
		"settings":
			_label("SETTINGS", 26, AMBER)
			_check("OG Gangster mode (harder: no aim help, deadlier enemies, hints cost 2 Respect)", "og_mode")
			_check("Driving assist (steadier steering)", "drive_assist")
			_check("Classic wide camera (off = close over-the-shoulder view)", "classic_cam")
			_slider("Mouse sensitivity", "sensitivity", 0.2, 3.0, 0.05)
			_slider("Field of view", "fov", 55.0, 95.0, 1.0)
			_check("How-to tips (show the controls the first time you need them)", "tips")
			_check("Auto-aim (lock on when you aim)", "auto_aim")
			_check("Invert mouse Y", "invert_y")
			_check("Subtitles", "subtitles")
			_check("High quality lighting (turn off if it stutters)", "hq_lighting")
			_slider("Music volume", "music", 0.0, 1.0, 0.05)
			_slider("Voice volume", "voice", 0.0, 1.0, 0.05)
			_slider("Car radio volume", "radio", 0.0, 1.0, 0.05)
			_slider("Effects volume", "sfx", 0.0, 1.0, 0.05)
			_label("Settings save automatically.", 16, Color(1, 1, 1, 0.6))

func _slider(text: String, key: String, lo: float, hi: float, step: float) -> void:
	var row = HBoxContainer.new()
	var l = Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(300, 0)
	l.add_theme_font_size_override("font_size", 20)
	row.add_child(l)
	var sl = HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = float(Game.settings[key])
	sl.custom_minimum_size = Vector2(320, 30)
	var val = Label.new()
	val.text = "%.2f" % sl.value
	val.add_theme_font_size_override("font_size", 18)
	sl.value_changed.connect(func(v):
		Game.settings[key] = v
		val.text = "%.2f" % v
		Game.save_settings())
	row.add_child(sl)
	row.add_child(val)
	content.add_child(row)

func _check(text: String, key: String) -> void:
	var cb = CheckBox.new()
	cb.text = text
	cb.add_theme_font_size_override("font_size", 20)
	cb.button_pressed = bool(Game.settings[key])
	cb.toggled.connect(func(v):
		Game.settings[key] = v
		Game.save_settings())
	content.add_child(cb)
