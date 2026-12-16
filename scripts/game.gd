extends Node
## Global game state (autoload "Game"): money, meters, time of day, input map,
## shared materials, and references to the main systems.

const WEAPONS := {
	"fists":    {"name": "Fists", "damage": 18.0, "rate": 0.45, "mag": 0, "reserve": 0, "pellets": 1, "spread": 0.0, "range": 2.2, "loud": false, "auto": false},
	"snub38":   {"name": ".38 Snubnose", "damage": 34.0, "rate": 0.32, "mag": 6, "reserve": 36, "pellets": 1, "spread": 0.012, "range": 120.0, "loud": true, "auto": false},
	"silenced22": {"name": ".22 Target Pistol (suppressed)", "damage": 24.0, "rate": 0.28, "mag": 10, "reserve": 50, "pellets": 1, "spread": 0.008, "range": 90.0, "loud": false, "auto": false},
	"auto45":   {"name": ".45 Service Automatic", "damage": 42.0, "rate": 0.25, "mag": 7, "reserve": 42, "pellets": 1, "spread": 0.014, "range": 130.0, "loud": true, "auto": false},
	"sawedoff": {"name": "Sawed-off Double Barrel", "damage": 16.0, "rate": 0.55, "mag": 2, "reserve": 24, "pellets": 9, "spread": 0.09, "range": 30.0, "loud": true, "auto": false},
	"pump":     {"name": "Pump Shotgun", "damage": 14.0, "rate": 0.8, "mag": 6, "reserve": 30, "pellets": 8, "spread": 0.06, "range": 45.0, "loud": true, "auto": false},
	"drumsmg":  {"name": "Tommy Gun (50-round drum)", "damage": 20.0, "rate": 0.085, "mag": 50, "reserve": 150, "pellets": 1, "spread": 0.03, "range": 100.0, "loud": true, "auto": true},
}

var main: Node = null
var hud = null
var police = null
var radio = null
var cam = null
var sfx = null
var dialogue = null
var cutscene = null
var world = null
var roads = null
var mission = null
var vo = null
var convo = null
var last_talker = null
var tutorial = null
var music = null

var checkpoint = "title"   # title, heist, freeroam
var time_hours = 18.5
var time_running = true
const GAME_HOURS_PER_SEC := 1.0 / 60.0   # one game minute per real second

var characters = {}          # name -> player node
var active_char: Node = null
var vehicle: Node = null      # car the active character is driving

var money = {}
var meters = {}
var flags = {}
var inventory = {}
var laundered_tonight = 0
var _mats = {}
var ui_lock = 0:              # >0 while dialogue/cutscene/menus own the input
	set(v):
		if v <= 0 and ui_lock > 0:
			last_unlock_ms = Time.get_ticks_msec()
		ui_lock = max(v, 0)
var last_unlock_ms = 0
var settings = {"sensitivity": 1.0, "invert_y": false, "auto_aim": true, "fov": 70.0, "music": 0.8, "voice": 1.0, "sfx": 0.9, "radio": 0.8, "subtitles": true, "hq_lighting": true, "og_mode": false, "classic_cam": false, "drive_assist": true, "tips": true}
const SETTINGS_PATH = "user://settings.cfg"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_setup_buses()
	load_settings()
	reset_state()

func _setup_buses() -> void:
	for b in ["Music", "Voice", "SFX", "Radio"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")

func apply_settings() -> void:
	for pair in [["Music", "music"], ["Voice", "voice"], ["SFX", "sfx"], ["Radio", "radio"]]:
		var i = AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(max(float(settings[pair[1]]), 0.0001)))
	if main and main.has_method("apply_quality"):
		main.apply_quality()

func load_settings() -> void:
	var cf = ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k in settings:
			settings[k] = cf.get_value("settings", k, settings[k])
	apply_settings()

func save_settings() -> void:
	var cf = ConfigFile.new()
	for k in settings:
		cf.set_value("settings", k, settings[k])
	cf.save(SETTINGS_PATH)
	apply_settings()

## Mouse clicks that close a menu or a conversation must not also fire a gun.
func recently_unlocked() -> bool:
	return Time.get_ticks_msec() - last_unlock_ms < 450

func og() -> bool:
	return bool(settings.get("og_mode", false))

func hint_cost() -> int:
	return 2 if og() else 1

## Paid hint: costs Respect (2 in OG mode), and the game says so.
func buy_hint() -> void:
	var text := ""
	if mission and mission.has_method("get_hint"):
		text = mission.get_hint()
	if text == "":
		notify("No hint right now. Explore, you're doing fine.")
		return
	meter_add("respect", -hint_cost())
	if hud:
		hud.show_hint("HINT (cost you %d Respect, now %d. Earn it back on the job):\n%s" % [hint_cost(), meters["respect"], text])

func reset_state() -> void:
	money = {
		"Johnny": {"dirty": 250, "clean": 120},
		"Bobby": {"dirty": 1500, "clean": 900},
		"Frankie": {"dirty": 400, "clean": 60},
	}
	meters = {"respect": 50, "family": 55, "crew_trust": 50, "ego": 25, "fed": 5}
	flags = {}
	inventory = {"Johnny": [], "Bobby": [], "Frankie": []}
	laundered_tonight = 0
	time_hours = 18.5

func _process(delta: float) -> void:
	if checkpoint == "freeroam" and time_running and ui_lock == 0 and not get_tree().paused:
		time_hours = fmod(time_hours + delta * GAME_HOURS_PER_SEC, 24.0)

# ---------------------------------------------------------------- input
func _setup_input() -> void:
	var keys = {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E],
		"enter_car": [KEY_F], "reload": [KEY_R], "carry": [KEY_G],
		"holster": [KEY_Q], "radio_down": [KEY_Z], "radio_up": [KEY_X],
		"radio_toggle": [KEY_C], "ledger": [KEY_TAB], "skip": [KEY_ENTER, KEY_KP_ENTER],
		"pause": [KEY_ESCAPE], "char_johnny": [KEY_7], "char_bobby": [KEY_8], "char_frankie": [KEY_9],
		"weapon_1": [KEY_1], "weapon_2": [KEY_2], "weapon_3": [KEY_3], "weapon_4": [KEY_4],
		"horn": [KEY_H], "hint": [KEY_H], "map": [KEY_M], "view": [KEY_V], "recenter": [KEY_T],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var e = InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["wheel_up", MOUSE_BUTTON_WHEEL_UP], ["wheel_down", MOUSE_BUTTON_WHEEL_DOWN], ["recenter", MOUSE_BUTTON_MIDDLE]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var m = InputEventMouseButton.new()
		m.button_index = pair[1]
		InputMap.action_add_event(pair[0], m)

func input_locked() -> bool:
	return ui_lock > 0

# ---------------------------------------------------------------- materials
func mat(color: Color, emission: float = 0.0, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key = "%s|%s|%s|%s" % [color.to_html(), emission, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m

# ---------------------------------------------------------------- money
func cur_name() -> String:
	return active_char.char_name if active_char else "Johnny"

func dirty() -> int:
	return money[cur_name()]["dirty"]

func clean() -> int:
	return money[cur_name()]["clean"]

func add_dirty(amount: int) -> void:
	money[cur_name()]["dirty"] += amount
	if hud: hud.flash_money("+$%s dirty" % fmt_money(amount))

func add_clean(amount: int) -> void:
	money[cur_name()]["clean"] += amount
	if hud: hud.flash_money("+$%s clean" % fmt_money(amount))

## Pay for something. Street purchases take dirty cash first, then clean.
func spend(amount: int) -> bool:
	var m: Dictionary = money[cur_name()]
	if m["dirty"] + m["clean"] < amount:
		notify("You can't cover that. You need $%s." % fmt_money(amount))
		return false
	var from_dirty: int = min(m["dirty"], amount)
	m["dirty"] -= from_dirty
	m["clean"] -= amount - from_dirty
	if hud: hud.flash_money("-$%s" % fmt_money(amount))
	return true

func fmt_money(v: int) -> String:
	var s = str(abs(v))
	var out = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

# ---------------------------------------------------------------- meters / misc
func meter_add(meter: String, d: int) -> void:
	meters[meter] = clamp(meters[meter] + d, 0, 100)
	var labels = {"respect": "Respect", "family": "Family", "crew_trust": "Crew Trust", "ego": "Ego", "fed": "Fed Pressure"}
	if hud and d != 0:
		hud.flash_money("%s %s%d" % [labels.get(meter, meter), "+" if d > 0 else "", d])
		hud.meter_toast(labels.get(meter, meter), d, meters[meter])

func has_item(item: String) -> bool:
	return item in inventory.get(cur_name(), [])

func give_item(item: String) -> void:
	if not has_item(item):
		inventory[cur_name()].append(item)

func take_item(item: String) -> void:
	inventory[cur_name()].erase(item)

func notify(text: String, secs: float = 4.0) -> void:
	if hud: hud.notify(text, secs)

func clock_text() -> String:
	var h = int(time_hours)
	var m = int((time_hours - h) * 60.0)
	var ampm = "AM" if h < 12 else "PM"
	var h12 = h % 12
	if h12 == 0: h12 = 12
	return "%d:%02d %s" % [h12, m, ampm]

## Report something the player did. The police manager decides who saw or heard it.
func crime(kind: String, pos: Vector3, severity: int, loud: bool) -> void:
	if police:
		police.crime_event(kind, pos, severity, loud)

func street_name(pos: Vector3) -> String:
	if world and world.has_method("street_name"):
		return world.street_name(pos)
	return "Brooklyn"
