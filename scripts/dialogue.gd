extends Node
## Conversation runner. The player picks a MOOD, not a line; the character then says what that
## mood means in the moment. Choices can continue the scene, get rebutted (the conversation
## restarts with that vibe greyed out), or be fatal. Game.convo films it (first person at
## decisions, cinematic angles otherwise).
##
## Tree format: { "_start": "a", "a": { "speaker": "Donna", "line": "...",
##   "lines": [["Bobby", "..."], ["Johnny", "..."]],   # optional cinematic beat before "line"
##   "next": "b",                                       # auto-continue when there are no choices
##   "choices": [
##   { "vibe": "Charming", "hint": "flatter her", "say": "...", "reply": "...",
##     "result": "continue|rebuttal|fatal|end", "next": "b", "once": true (topic: asked once),
##     "effects": {"family": 5}, "cond": Callable, "do": Callable, "outcome": "ok" } ] } }

signal finished(outcome: String)

const VIBE_HINTS = {
	"Respectful": "mind your manners", "Wiseguy": "crack wise", "Eager": "jump at it", "Play It Cool": "give nothing away",
	"Charming": "lay on the charm", "Come Clean": "tell the truth", "Lie": "spin a story", "Spoil Her": "bring out the gift",
	"Greedy": "ask about the money", "Bust His Chops": "needle him", "Back Off": "take it back", "Double Down": "push it",
	"Curious": "ask", "Nervous": "show your nerves", "Threaten": "make it a threat", "Crack a Joke": "lighten it up",
	"Choirboy": "play innocent", "Bolt": "run for it", "Explain": "make his case", "Modest": "keep it humble",
	"Lean On Him": "squeeze", "Let It Slide": "let it go", "Gossip": "trade news", "All Business": "just the envelope",
	"Sweet Talk": "charm the old lady", "Straight": "no games", "Simple Question": "ask why", "Just Go": "get moving",
	"Calm & Professional": "low voice, no drama", "Psycho": "scare him stupid", "Just Browsing": "look around",
	"Never mind": "leave it", "Bring a Peace Offering": "lead with the pie", "Mention Mickey": "tell him what you did",
	"Ask About": "change the subject", "Sympathize": "be human about it", "Tough Love": "straight talk",
	"Promise": "give your word", "Deflect": "change the subject", "Flatter": "butter him up", "Stall": "buy time",
}

var active = false
var tree: Dictionary
var disabled = {}
var used = {}
var on_end: Callable
var player_name = "Johnny"
var _skip = false
var _chosen = -1
var _filmed = false
var _cur_choice_node = false

func start(t: Dictionary, end_cb: Callable = Callable(), who := "") -> void:
	if active:
		return
	active = true
	Game.ui_lock += 1
	tree = t
	disabled = {}
	used = {}
	on_end = end_cb
	player_name = who if who != "" else Game.cur_name()
	var speakers = []
	for k in t:
		if t[k] is Dictionary:
			if t[k].has("speaker") and not speakers.has(t[k]["speaker"]):
				speakers.append(t[k]["speaker"])
			for l in t[k].get("lines", []):
				if not speakers.has(l[0]):
					speakers.append(l[0])
			for c in t[k].get("choices", []):
				if c.has("reply_speaker") and not speakers.has(c["reply_speaker"]):
					speakers.append(c["reply_speaker"])
	_filmed = Game.convo != null and Game.convo.begin(player_name, speakers)
	if _filmed:
		await get_tree().create_timer(0.45).timeout
	_run(t.get("_start", "start"))

func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e.is_action_pressed("skip") or e.is_action_pressed("jump"):
		_skip = true

func _say(speaker: String, text: String) -> void:
	_skip = false
	Game.hud.show_subtitle(speaker, text)
	var dur = 1.4 + text.length() * 0.045
	if Game.vo and Game.vo.last_len > 0.0:
		dur = Game.vo.last_len + 0.35
	if Game.convo:
		Game.convo.on_line(speaker, dur, _cur_choice_node)
	var t = 0.0
	await get_tree().process_frame
	while t < dur and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()
	if _skip and Game.vo:
		Game.vo.stop()
	_skip = false

func _choose(opts: Array, hints: Array, greyed: Array) -> int:
	_chosen = -1
	if Game.convo:
		Game.convo.on_choices()
	Game.hud.show_choices(opts, greyed, func(i): _chosen = i, hints)
	if Game.tutorial:
		Game.tutorial.tip("talk", 60.0, "", "", true)
	while _chosen < 0:
		await get_tree().process_frame
	Game.hud.hide_choices()
	return _chosen

func _visible_choices(id: String, n: Dictionary) -> Array:
	var out = []
	var choices: Array = n.get("choices", [])
	for i in choices.size():
		var c: Dictionary = choices[i]
		if c.has("cond") and not c["cond"].call():
			continue
		if c.get("once", false) and used.has("%s/%d" % [id, i]):
			continue
		out.append(i)
	return out

func _run(id: String) -> void:
	var n: Dictionary = tree[id]
	var idxs = _visible_choices(id, n)
	_cur_choice_node = not idxs.is_empty()
	for l in n.get("lines", []):
		await _say(l[0], l[1])
	if n.has("line"):
		var line: String = n["line"].call() if n["line"] is Callable else n["line"]
		await _say(n["speaker"], line)
	if n.has("do"):
		n["do"].call()
	if idxs.is_empty():
		if n.has("next"):
			_run(n["next"])
		else:
			_finish(n.get("outcome", "ok"))
		return
	var choices: Array = n["choices"]
	var opts = []
	var hints = []
	var greyed = []
	for i in idxs:
		var c: Dictionary = choices[i]
		opts.append(c["vibe"])
		hints.append(c.get("hint", VIBE_HINTS.get(c["vibe"], "")))
		greyed.append(i in disabled.get(id, []))
	var pick = await _choose(opts, hints, greyed)
	var ci: int = idxs[pick]
	var c: Dictionary = choices[ci]
	if c.get("once", false):
		used["%s/%d" % [id, ci]] = true
	Game.hud.show_subtitle("", "")
	if c.has("say"):
		await _say(player_name, c["say"])
	if c.has("reply"):
		await _say(c.get("reply_speaker", n["speaker"]), c["reply"])
	var mood = 0
	for k in c.get("effects", {}):
		Game.meter_add(k, c["effects"][k])
		if k in ["crew_trust", "respect", "family"]:
			mood += int(c["effects"][k])
	var who: String = c.get("reply_speaker", n.get("speaker", ""))
	if c.get("result", "continue") == "rebuttal":
		Game.hud.reaction("%s isn't buying it." % who.split(" (")[0], false)
	elif mood > 0:
		Game.hud.reaction("%s liked that." % who.split(" (")[0], true)
	elif mood < 0:
		Game.hud.reaction("%s didn't like that." % who.split(" (")[0], false)
	if c.has("do"):
		c["do"].call()
	match c.get("result", "continue"):
		"continue":
			if c.has("next"):
				_run(c["next"])
			else:
				_finish(c.get("outcome", "ok"))
		"rebuttal":
			if not disabled.has(id):
				disabled[id] = []
			disabled[id].append(ci)
			Game.notify("Wrong vibe. They shut you down... try again.", 3.0)
			_run(c.get("next", tree.get("_start", id)))
		"fatal":
			_finish(c.get("outcome", "killed"))
		"end":
			_finish(c.get("outcome", "ok"))

func _finish(outcome: String) -> void:
	Game.hud.hide_subtitle()
	Game.hud.hide_choices()
	if Game.convo:
		Game.convo.end()
	active = false
	Game.ui_lock -= 1
	finished.emit(outcome)
	if on_end.is_valid():
		on_end.call(outcome)

## One-liner from somebody you just walked up to: filmed as a short cinematic beat.
## Text like  Donna: "Go see your friends."  Falls back to a notification if nobody is near.
func bark(text: String) -> void:
	var i = text.find(": \"")
	if active or i < 0 or Game.vehicle != null:
		Game.notify(text)
		return
	var speaker = text.substr(0, i)
	var line = text.substr(i + 3).trim_suffix("\"")
	start({"_start": "a", "a": {"speaker": speaker, "line": line}})
