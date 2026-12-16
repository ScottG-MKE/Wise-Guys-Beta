extends Node
## Plays camera shots with letterboxing, title cards and subtitles. Space/Enter skips a shot.

var playing = false
var cam: Camera3D
var _skip = false

func _unhandled_input(e: InputEvent) -> void:
	if playing and (e.is_action_pressed("skip") or e.is_action_pressed("jump")):
		_skip = true

## shots: [{from, to, look, look_to?, dur, title?, subs?: [[t, speaker, text]], call?: Callable, fov?}]
func play(shots: Array, done: Callable = Callable()) -> void:
	playing = true
	Game.ui_lock += 1
	cam = Camera3D.new()
	cam.far = 1200.0
	var attrs = CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_amount = 0.06
	attrs.dof_blur_far_transition = 12.0
	cam.attributes = attrs
	Game.main.add_child(cam)
	cam.current = true
	Game.hud.letterbox(true)
	Game.hud.convo_mode(true)
	Game.hud.set_prompt("")
	for s in shots:
		_skip = false
		if s.has("call"):
			s["call"].call()
		if s.has("title"):
			Game.hud.title_card(s["title"], s.get("title_secs", 3.5))
		cam.fov = s.get("fov", 50.0)
		var dur: float = s["dur"]
		var t = 0.0
		var subs: Array = s.get("subs", [])
		var si = 0
		var look_to: Vector3 = s.get("look_to", s["look"])
		var hold = 0.0
		while (t < dur or si < subs.size() or t < hold) and not _skip:
			var k = smoothstep(0.0, 1.0, min(t / dur, 1.0))
			var p: Vector3 = s["from"].lerp(s["to"], k)
			var l: Vector3 = s["look"].lerp(look_to, k)
			cam.global_position = p
			if not p.is_equal_approx(l):
				cam.look_at(l, Vector3.UP)
			attrs.dof_blur_far_distance = p.distance_to(l) + 6.0
			if si < subs.size() and t >= subs[si][0] and t >= hold:
				Game.hud.show_subtitle(subs[si][1], subs[si][2])
				var vlen = Game.vo.last_len if Game.vo else 0.0
				hold = t + (vlen + 0.3 if vlen > 0.0 else 2.5)
				if Game.convo:
					Game.convo._talk_anyone(subs[si][1], hold - t - 0.3)
				si += 1
			await get_tree().process_frame
			t += get_process_delta_time()
		if _skip and Game.vo:
			Game.vo.stop()
		Game.hud.hide_subtitle()
	Game.hud.letterbox(false)
	Game.hud.convo_mode(false)
	cam.queue_free()
	Game.cam.cam.current = true
	playing = false
	Game.ui_lock -= 1
	if done.is_valid():
		done.call()
