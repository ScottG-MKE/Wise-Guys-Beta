extends Node
## Built-in tutorial. Teaches the controls in the moment you first need them, Uncharted-style:
## a small card on the left with the keys, shown once per topic, never during conversations or
## cutscenes. Mission scripts can call tip() for scripted beats; everything else is spotted by
## watching what the player is doing (near a door, first time in a car, first enemy, first heat...).
## After Act I the player chooses "Keep the tips" or "I got it" (Game.settings["tips"]).

var seen = {}            # topic -> true once shown
var _queue: Array = []   # [key, title, body, secs]
var _panel: PanelContainer
var _title: Label
var _body: Label
var _t = 0.0
var _poll = 0.0
var _forced = false

const TIPS = {
	# on foot
	"move": ["MOVING", "W A S D  move     MOUSE  look\nSHIFT  run     SPACE  jump"],
	"interact": ["DOORS AND PEOPLE", "E  open, talk, use or pick up\nWalk up to it until the prompt shows at the bottom."],
	"talk": ["TALKING", "You pick a MOOD, not the words. Press 1-4 or click one.\nThe hint under each mood says what it risks. Wrong vibe and they shut you down."],
	"pickup": ["GRABBING THE TAKE", "Walk up to each bag or box and press E.\nThe yellow beam always marks where to go next."],
	"aim": ["SHOOTING", "RIGHT MOUSE  aim (it locks on)     LEFT MOUSE  shoot\nR  reload     1-4 or WHEEL  switch guns\nT  swing the camera onto the nearest threat"],
	"cover": ["STAYING ALIVE", "Crates, cars and walls stop bullets. Duck behind one,\nthen pop out and aim. Your health comes back if you stay out of fire."],
	"car": ["GETTING IN", "F  get in or out of a car\nAny parked car can be hot-wired, but people may phone it in."],
	"drive": ["DRIVING", "W / S  gas and brake     A / D  steer\nSPACE  handbrake     H  horn     V  first person behind the wheel"],
	"radio": ["CAR RADIO", "Z / X or WHEEL  tune     C  radio on or off"],
	"heat": ["HEAT", "Back then no cop had a radio on his belt. People run to a payphone,\ncops run back to their car. Cops search the LAST REPORTED spot (red circle).\nGet out of sight and out of the area to cool off."],
	"escape": ["LOSING THE COPS", "Break their line of sight: turn corners between buildings.\nOnce the circle on the map is behind you, the flames fade."],
	"body": ["BODIES", "G  pick up or drop a body. Street bodies get found:\ndump them in a dumpster, a car trunk (then the crusher) or the river.\nBodies from a job don't need cleaning up."],
	"ledger": ["THE LEDGER", "TAB  money and meters. Respect, Family, Crew Trust, Ego and Heat\nmove with every choice. They decide your ending."],
	"map": ["FINDING YOUR WAY", "M  full map     The minimap shows your next stop.\nESC  menu: controls, the story so far, settings."],
	"crew": ["THE CREW", "7  Johnny     8  Bobby     9  Frankie\nSome jobs belong to one guy. The objective tells you who."],
	"hint": ["STUCK?", "H  hint. It costs Respect, so the crew knows you needed help.\nPress twice to confirm."],
	"money": ["DIRTY MONEY", "Jobs pay DIRTY cash. Bars, card games and fences take it.\nLegit things (clothes, gifts, a car on the books) need CLEAN money:\nwash it through a business first."],
	"fp": ["FIRST PERSON", "V  switch to first person on foot or in a car, and back."],
}

func _ready() -> void:
	_panel = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.035, 0.82)
	sb.border_color = Color(0.95, 0.72, 0.3, 0.9)
	sb.border_width_left = 4
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", sb)
	var vb = VBoxContainer.new()
	_panel.add_child(vb)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color(0.95, 0.72, 0.3))
	vb.add_child(_title)
	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 19)
	_body.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	vb.add_child(_body)
	_panel.visible = false
	_panel.position = Vector2(18, 330)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Game.hud and Game.hud.root:
		Game.hud.root.add_child(_panel)

func enabled() -> bool:
	return bool(Game.settings.get("tips", true))

## Show a tip once. key must be in TIPS unless title/body are given.
## now = show it right away, even over a conversation (used for the first mood choice).
func tip(key: String, secs := 9.0, title := "", body := "", now := false) -> void:
	if seen.has(key) or not enabled():
		return
	seen[key] = true
	if title == "" and TIPS.has(key):
		title = TIPS[key][0]
		body = TIPS[key][1]
	if title == "":
		return
	if now:
		_show([key, title, body, secs])
		_forced = true
		return
	_queue.append([key, title, body, secs])

func _show(q: Array) -> void:
	_title.text = "HOW TO:  " + q[1]
	_body.text = q[2]
	_t = q[3]
	_panel.visible = true
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.3)

func _busy() -> bool:
	return Game.cutscene.playing or Game.dialogue.active or Game.hud._convo or Game.ui_lock > 0

func _process(delta: float) -> void:
	if _panel.get_parent() == null and Game.hud and Game.hud.root:
		Game.hud.root.add_child(_panel)
	# the current card
	if _panel.visible:
		_t -= delta
		if _busy() and not _forced:
			_panel.visible = false   # comes back when the scene is over
			_queue.push_front(["", _title.text.trim_prefix("HOW TO:  "), _body.text, max(_t, 3.0)])
		elif _t <= 0.0 or (_forced and not Game.dialogue.active):
			_panel.visible = false
			_forced = false
	elif not _queue.is_empty() and not _busy():
		_show(_queue.pop_front())
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.3
	_watch()

## Spot the moments that need a tip.
func _watch() -> void:
	var p = Game.active_char
	if p == null or not enabled() or _busy():
		return
	if Game.vehicle:
		tip("drive", 10.0)
		if Game.checkpoint != "heist":
			tip("radio", 7.0)
			tip("fp", 6.0)
	if Game.checkpoint == "freeroam" and Game.mission and "flags" in Game.mission and Game.mission.flags.get("met_bobby", false):
		tip("crew", 9.0)
	if Game.police and Game.police.heat > 0:
		tip("heat", 11.0)
	if Game.hud.prompt_lbl and Game.hud.prompt_lbl.visible and Game.hud.prompt_lbl.text != "":
		var t: String = Game.hud.prompt_lbl.text
		if "[F]" in t:
			tip("car", 7.0)
		elif "[G]" in t:
			tip("body", 11.0)
		elif "[E]" in t:
			tip("interact", 7.0)
	if "aim_target" in p and p.aim_target != null:
		tip("aim", 11.0)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.alive and n.hostile and n.global_position.distance_to(p.global_position) < 30.0:
			tip("aim", 11.0)
			tip("cover", 9.0)
			break

## Asked once, after Act I: keep the tips or not.
func ask_keep(done: Callable = Callable()) -> void:
	Game.ui_lock += 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.hud.show_choices(["Keep the tips coming", "I got it"], [false, false], func(i):
		Game.ui_lock -= 1
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Game.settings["tips"] = (i == 0)
		Game.save_settings()
		Game.notify("Tips stay on. You can switch them off in Esc > Settings." if i == 0 else "No more tips. Turn them back on any time in Esc > Settings.", 5.0)
		if done.is_valid():
			done.call(),
		["Show a how-to card the first time each new thing comes up.", "Turn tips off. You can bring them back in Settings."])
