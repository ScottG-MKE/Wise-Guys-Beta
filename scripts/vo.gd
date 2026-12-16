extends Node
## Voice-over playback. Every spoken line has a pre-generated clip named by the MD5 of its
## text (res://audio/vo/<md5>.ogg). Lines without a clip just show subtitles.

var player: AudioStreamPlayer
var last_len = 0.0

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	add_child(player)

static func path_for(text: String) -> String:
	return "res://audio/vo/%s.ogg" % text.md5_text()

func say(_speaker: String, text: String) -> float:
	last_len = 0.0
	var p = path_for(text)
	if not ResourceLoader.exists(p):
		return 0.0
	var st = load(p)
	if st == null:
		return 0.0
	player.stream = st
	player.play()
	last_len = st.get_length()
	return last_len

func stop() -> void:
	player.stop()

func speaking() -> bool:
	return player.playing
