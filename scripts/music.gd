extends Node
## Score + venue music. The act intro is a one-shot orchestral cue for chapter openings;
## venue tracks loop inside shops/bars and fade in as you walk through the door.

const TRACKS = {"lounge": "res://audio/music/lounge.ogg", "pizzeria": "res://audio/music/pizzeria.ogg", "jeweler": "res://audio/music/jeweler.ogg"}

var intro: AudioStreamPlayer
var zones = []   # [{"rect": Rect2 (x,z), "player": AudioStreamPlayer, "level": float}]
var duck = 1.0
# action score: "combat" when a fight is on, "chase" when the cops are after you
var score = {}
var score_level = {"combat": 0.0, "chase": 0.0}
var combat_hold = 0.0
var score_mode = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	intro = AudioStreamPlayer.new()
	intro.bus = "Music"
	add_child(intro)
	for k in ["combat", "chase"]:
		var st = load("res://audio/music/%s.ogg" % k)
		if st == null:
			continue
		st.loop = true
		var p = AudioStreamPlayer.new()
		p.bus = "Music"
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		score[k] = p

## Something violent just happened near the player (shots, a punch-up): hold the fight cue a while.
func on_fight() -> void:
	combat_hold = 12.0

func _want_score(delta: float) -> String:
	combat_hold -= delta
	var me = _listener_pos()
	if Game.cutscene and Game.cutscene.playing:
		return ""
	for n in get_tree().get_nodes_in_group("npc"):
		if n.alive and n.state == n.COMBAT and n.global_position.distance_to(me) < 70.0:
			combat_hold = max(combat_hold, 6.0)
			break
	if combat_hold > 0.0:
		return "combat"
	if Game.police and Game.police.heat >= 1:
		return "chase"
	return ""

func _update_score(delta: float) -> void:
	var want = _want_score(delta)
	score_mode = want
	for k in score:
		var target = 1.0 if k == want else 0.0
		score_level[k] = move_toward(score_level[k], target, delta * (0.6 if target > 0.0 else 0.25))
		var p: AudioStreamPlayer = score[k]
		if score_level[k] > 0.01:
			if not p.playing:
				p.play()
			p.volume_db = linear_to_db(score_level[k]) - 3.0
		elif p.playing:
			p.stop()

func play_intro() -> void:
	var st = load("res://audio/music/act_intro.ogg")
	if st == null:
		return
	intro.stream = st
	intro.volume_db = 0.0
	intro.play()

func fade_intro(secs := 4.0) -> void:
	if not intro.playing:
		return
	var tw = create_tween()
	tw.tween_property(intro, "volume_db", -40.0, secs)
	tw.tween_callback(intro.stop)

func add_zone(kind: String, x0: float, x1: float, z0: float, z1: float) -> void:
	if not TRACKS.has(kind):
		return
	var st = load(TRACKS[kind])
	if st == null:
		return
	st.loop = true
	var p = AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = st
	p.volume_db = -80.0
	add_child(p)
	zones.append({"rect": Rect2(min(x0, x1), min(z0, z1), abs(x1 - x0), abs(z1 - z0)), "player": p, "level": 0.0})

func _listener_pos() -> Vector3:
	if Game.active_char and is_instance_valid(Game.active_char):
		return Game.active_char.global_position
	return Vector3(9999, 0, 9999)

func _process(delta: float) -> void:
	_update_score(delta)
	var pos = _listener_pos()
	var q = Vector2(pos.x, pos.z)
	# the act intro and cutscenes duck the venue music
	var want_duck = 0.15 if intro.playing or (Game.cutscene and Game.cutscene.playing) or score_mode != "" else 1.0
	duck = move_toward(duck, want_duck, delta * 0.8)
	for z in zones:
		var r: Rect2 = z["rect"]
		var dx = max(max(r.position.x - q.x, 0.0), q.x - r.end.x)
		var dz = max(max(r.position.y - q.y, 0.0), q.y - r.end.y)
		var d = sqrt(dx * dx + dz * dz)
		var target = clamp(1.0 - d / 5.0, 0.0, 1.0)
		if d > 0.0:
			target *= 0.35   # muffled through the door
		z["level"] = move_toward(z["level"], target, delta * 0.7)
		var p: AudioStreamPlayer = z["player"]
		var lv: float = z["level"] * duck
		if lv > 0.01:
			if not p.playing:
				p.play()
			p.volume_db = linear_to_db(lv) - 4.0
		elif p.playing:
			p.stop()
