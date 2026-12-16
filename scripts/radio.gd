extends Node
## Analog car radio. Every station is a "live" broadcast: a long pre-recorded program (songs,
## DJ breaks, ads) that runs on one shared clock whether you're listening or not. Tuning in
## joins the program wherever it is right now, so a song never restarts just because you
## flipped the dial. Programs are rendered offline by tools/gen_radio.py (all original music).

const STATIONS := [
	{"id": "doowop", "freq": 88.9, "call": "WDOO", "name": "Stoop Sounds"},
	{"id": "crooner", "freq": 92.7, "call": "WCRN", "name": "The Lounge"},
	{"id": "soul", "freq": 96.3, "call": "WSOL", "name": "Soul Express"},
	{"id": "country", "freq": 99.1, "call": "WTWG", "name": "Twang Country"},
	{"id": "disco", "freq": 101.5, "call": "WGLT", "name": "Glitter 101"},
	{"id": "rock", "freq": 104.3, "call": "WRCK", "name": "The Rock"},
	{"id": "talk", "freq": 107.5, "call": "WBRK", "name": "Brooklyn News Talk"},
]

var manifest = {}
var streams = []          # AudioStream per station (null if missing)
var lengths = []
var offsets = []          # each station started its program at a different moment
var player: AudioStreamPlayer
var player_st = -1
var static_player: AudioStreamPlayer
var ready_count = 0
var dial = 101.5
var on = true
var in_car = false
var clock = 0.0           # broadcast clock, seconds; always running
var news_t = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f = FileAccess.open("res://audio/radio/stations.json", FileAccess.READ)
	if f:
		manifest = JSON.parse_string(f.get_as_text())
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	for s in STATIONS:
		var m = manifest.get(s["id"], {})
		var st = load(m["file"]) if m.has("file") else null
		if st:
			st.loop = true
			ready_count += 1
		streams.append(st)
		lengths.append(float(m.get("length", 1.0)))
		offsets.append(rng.randf() * float(m.get("length", 1.0)))
	player = AudioStreamPlayer.new()
	player.bus = "Radio"
	player.volume_db = -80.0
	add_child(player)
	static_player = AudioStreamPlayer.new()
	static_player.stream = Game.sfx.noise_loop
	static_player.volume_db = -80.0
	static_player.bus = "Radio"
	add_child(static_player)

func set_in_car(v: bool) -> void:
	in_car = v
	if v and not static_player.playing:
		static_player.play()
	if not v:
		player.stop()
		player_st = -1

## Where station i's program is right now.
func position_of(i: int) -> float:
	return fmod(clock + offsets[i], max(lengths[i], 1.0))

func now_playing(i: int) -> String:
	var segs = manifest.get(STATIONS[i]["id"], {}).get("segments", [])
	var t = position_of(i)
	var title = ""
	for s in segs:
		if float(s["t"]) <= t:
			title = s["title"]
	return title

func nearest_station() -> int:
	var best = -1
	var bd = 0.5
	for i in STATIONS.size():
		var d: float = abs(dial - STATIONS[i]["freq"])
		if d < bd:
			bd = d
			best = i
	return best

func station_at_dial() -> int:
	var i = nearest_station()
	if i >= 0 and abs(dial - STATIONS[i]["freq"]) < 0.35:
		return i
	return -1

func _process(delta: float) -> void:
	clock += delta
	if in_car and not Game.input_locked():
		var step = 0.0
		if Input.is_action_pressed("radio_up"):
			step += 3.0 * delta
		if Input.is_action_pressed("radio_down"):
			step -= 3.0 * delta
		if Input.is_action_just_pressed("wheel_up"):
			step += 0.2
		if Input.is_action_just_pressed("wheel_down"):
			step -= 0.2
		dial = clamp(dial + step, 88.0, 108.0)
		if Input.is_action_just_pressed("radio_toggle"):
			on = not on
	var audible = in_car and on
	var i = nearest_station()
	var g = 0.0
	if audible and i >= 0 and streams[i] != null:
		g = clamp(1.0 - (abs(dial - STATIONS[i]["freq"]) - 0.12) / 0.4, 0.0, 1.0)
		if player_st != i:
			# join the broadcast in progress
			player.stream = streams[i]
			player.play(position_of(i))
			player_st = i
		elif absf(player.get_playback_position() - position_of(i)) > 1.5 and position_of(i) > 1.5:
			player.seek(position_of(i))
	elif player.playing:
		player.stop()
		player_st = -1
	if Game.music and Game.music.score_mode != "":
		g *= 0.4
	player.volume_db = linear_to_db(max(g, 0.0001)) - 3.0
	static_player.volume_db = linear_to_db(max((1.0 - g) * 0.35, 0.0001)) if audible else -80.0
	# the news desk breaks in when you're the story
	var st = station_at_dial()
	if audible and st >= 0 and STATIONS[st]["id"] == "talk" and Game.police and Game.police.heat > 0:
		news_t -= delta
		if news_t <= 0.0:
			news_t = 20.0
			Game.hud.radio_talk("NEWSDESK: This just in, police are searching for an armed man near %s. Stay off the streets, Brooklyn." % Game.street_name(Game.police.last_known))
	elif news_t > 0.0:
		news_t = 0.0
		Game.hud.radio_talk("")
	Game.hud.update_radio(in_car, on, dial, st, false)
