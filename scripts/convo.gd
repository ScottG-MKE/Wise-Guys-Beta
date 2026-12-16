extends Node
## Conversation director.
## Decision moments play in FIRST PERSON: the character talks straight into the lens, framed
## head-and-shoulders, with a slow push-in and a little hand-held drift (an interactive-movie
## feel). When YOU talk, it cuts to a reverse over-the-shoulder so you see your guy deliver
## the line. Beats with no choices are shot like a movie scene: over-the-shoulders, two-shots
## and close-ups, keeping both cameras on the same side of the line.
## A soft key light and a warm rim light ride with each shot so faces read day or night.

const HIDE_LAYER = 1 << 9

var active = false
var cam: Camera3D
var attrs: CameraAttributesPractical
var key: OmniLight3D
var rim: OmniLight3D
var player: Node3D
var partner: Node3D
var player_name = ""
var cast = {}
var _hidden_meshes = []
var _cine_i = 0
var _shot = {}
var _shot_t = 0.0
var _noise_t = 0.0
var focus: Node3D = null

const ROLES = {
	"Uncle Sal": "UNCLE SAL CARBONE|capo, Carbone Florist, Pike Ave",
	"Donna": "DONNA TAYLOR|Johnny's wife, night nurse",
	"Bobby": "BOBBY McCORMICK|the one with the ideas",
	"Frankie": "FRANKIE VINCHENZO|the one with the temper",
	"Johnny": "JOHNNY \"BOY\" TAYLOR|twenty-two, going places",
	"Big Carm": "CARMINE \"BIG CARM\" RUSSO|made man, home from Dannemora",
	"Dutch": "DUTCH|bartender, the Evergreen Lounge",
	"Rocco": "ROCCO|Rocco's Pizzeria, since 1951",
	"Sy": "SY|Goldstar Jewelers",
	"Officer Kearney": "OFFICER KEARNEY|62nd Precinct, the Crescent Ave beat",
	"Mrs. Tedesco": "MRS. TEDESCO|Tedesco's Candy & Soda",
	"Augie": "AUGIE|Augie's Barbershop",
	"Mickey": "MICKEY|newsstand, Bayview Ave",
	"Stosh": "STOSH|Kowal Bros. Auto Salvage",
	"Eddie": "EDDIE FUSCO|owes the card game $800",
	"Truck Driver": "THE DRIVER|Lucky Star cigarettes, Pier 9",
	"Walt": "WALT|night supervisor, Global Express Bldg 261",
	"Nicky": "NICKY TWO-TIMES|wheelman",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

## Starts directing. Returns false (and does nothing) when there is nobody to frame,
## e.g. talking over the car radio.
func begin(who: String, speakers: Array) -> bool:
	end()
	player = Game.active_char
	player_name = who
	if player == null or Game.vehicle != null or not player.get("visual"):
		return false
	partner = null
	var lt = Game.last_talker
	if lt != null and is_instance_valid(lt) and lt != player and lt.get("visual") and lt.global_position.distance_to(player.global_position) < 9.0:
		partner = lt
	cast = {}
	cast[who] = player
	for s in speakers:
		if s == who or cast.has(s):
			continue
		var n = _find(s)
		if n:
			cast[s] = n
			if partner == null:
				partner = n
	if partner == null:
		return false
	if not cast.values().has(partner):
		for s in speakers:
			if s != who and not cast.has(s):
				cast[s] = partner
				break
	active = true
	# face each other
	_face(player, partner.global_position)
	if partner.visual.pose != "sit" and partner.get("role") != "crew":
		_face(partner, player.global_position)
	for n in cast.values():
		n.visual.look_at_pt = null
	partner.visual.look_at_pt = _eye(player)
	player.visual.look_at_pt = _eye(partner)
	# hide our own body from the first-person lens (it still casts its shadow)
	_hidden_meshes = []
	_collect(player.visual, _hidden_meshes)
	for m in _hidden_meshes:
		m.layers = HIDE_LAYER
	cam = Camera3D.new()
	cam.far = 900.0
	attrs = CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_amount = 0.09
	attrs.dof_blur_far_transition = 3.0
	cam.attributes = attrs
	Game.main.add_child(cam)
	key = OmniLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.85)
	key.omni_range = 3.2
	key.light_energy = 0.9
	key.omni_attenuation = 1.4
	key.light_specular = 0.25
	Game.main.add_child(key)
	rim = OmniLight3D.new()
	rim.light_color = Color(1.0, 0.78, 0.5)
	rim.omni_range = 2.0
	rim.light_energy = 1.6
	rim.light_specular = 0.8
	Game.main.add_child(rim)
	cam.current = true
	Game.hud.letterbox(true)
	Game.hud.convo_mode(true)
	_cine_i = 0
	shot("fp", partner, 6.0)
	return true

func end() -> void:
	if not active:
		return
	active = false
	for m in _hidden_meshes:
		if is_instance_valid(m):
			m.layers = 1
	_hidden_meshes = []
	for n in cast.values():
		if is_instance_valid(n) and n.get("visual"):
			n.visual.look_at_pt = null
	for x in [cam, key, rim]:
		if x and is_instance_valid(x):
			x.queue_free()
	cam = null
	if Game.cam and Game.cam.cam:
		Game.cam.cam.current = true
	Game.hud.letterbox(false)
	Game.hud.convo_mode(false)

func node_for(speaker: String) -> Node3D:
	if cast.has(speaker):
		return cast[speaker]
	var base = speaker.split(" (")[0]
	if base == player_name:
		return player
	return partner

## A line is about to be spoken. choice_node: the line belongs to a decision.
func on_line(speaker: String, dur: float, choice_node: bool) -> void:
	if not active:
		_talk_anyone(speaker, dur)
		return
	var n = node_for(speaker)
	if n and n.get("visual"):
		n.visual.talk(dur - 0.25)
	Game.hud.name_card(speaker, ROLES.get(speaker.split(" (")[0], ""))
	if n == player:
		shot("ots", player, dur + 0.5)
	elif choice_node:
		shot("fp", n, dur + 4.0)
	else:
		var kinds = ["ots", "close", "two", "ots"]
		shot(kinds[_cine_i % kinds.size()], n, dur + 0.5)
		_cine_i += 1

func on_choices() -> void:
	if active and partner:
		shot("fp", focus if focus and focus != player else partner, 30.0)

## Cutscenes and barks: move the right mouth even when nobody is being filmed.
func _talk_anyone(speaker: String, dur: float) -> void:
	var n = _find(speaker.split(" (")[0])
	if n and n.get("visual"):
		n.visual.talk(dur)

func _find(s: String) -> Node3D:
	var base = s.split(" (")[0]
	if Game.characters.has(base):
		return Game.characters[base]
	var best = null
	var bd = 40.0
	var from: Vector3 = Game.active_char.global_position if Game.active_char else Vector3.ZERO
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive:
			continue
		if n.display_name == base or n.display_name.ends_with(base) or base.ends_with(n.display_name) and n.display_name != "":
			var d = n.global_position.distance_to(from)
			if d < bd:
				bd = d
				best = n
	return best

func _face(n: Node3D, p: Vector3) -> void:
	var d = p - n.global_position
	if Vector2(d.x, d.z).length() > 0.2:
		n.rotation.y = atan2(-d.x, -d.z)

func _eye(n: Node3D) -> Vector3:
	return n.visual.eye_pos()

func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

# ------------------------------------------------------------------ shots
func shot(kind: String, subject: Node3D, dur: float) -> void:
	if not active or subject == null:
		return
	focus = subject
	var other: Node3D = partner if subject == player else player
	var se = _eye(subject)
	var oe = _eye(other)
	var axis = se - oe
	axis.y = 0.0
	var dist = max(axis.length(), 0.6)
	axis = axis.normalized()
	var R = axis.cross(Vector3.UP).normalized()     # same side of the line for every angle
	if subject == player:
		R = -R
	var from: Vector3
	var to: Vector3
	var look: Vector3 = se + Vector3(0, -0.05, 0)
	var frame = 0.8    # meters of subject visible vertically
	match kind:
		"fp":
			# you step up to them: never film from further than about two meters
			from = oe + axis * max(0.08, dist - 1.9)
			if subject.visual.pose == "sit" or abs(oe.y - se.y) > 0.35:
				# he's sitting: so are you. Film from across the table, at his eye line.
				from = se - axis * min(dist, 1.5) + Vector3(0, 0.06, 0)
			to = from + axis * min(0.3, dist * 0.2)
			frame = 0.72
			look = se + Vector3(0, -0.09, 0)
		"ots":
			from = oe - axis * 0.7 + R * 0.4 + Vector3(0, 0.12, 0)
			to = from + axis * 0.12 + R * 0.05
			frame = 0.9
		"close":
			from = se - axis * min(1.3, dist * 0.7) + R * 0.25
			to = from + axis * 0.1
			frame = 0.45
		"two":
			var mid = (se + oe) * 0.5
			from = mid + R * (dist * 1.2 + 1.4) + Vector3(0, -0.15, 0)
			to = from - R * 0.3
			look = mid + Vector3(0, -0.15, 0)
			frame = dist + 1.6
	if OS.get_cmdline_user_args().has("--convo-debug"):
		print("CONVO ", kind, " subj=", subject.name, " se=", se, " oe=", oe, " from=", from, " look=", look)
	_shot = {"kind": kind, "from": _unblock(look, from), "to": _unblock(look, to), "look": look, "frame": frame, "dur": max(dur, 1.0)}
	_shot_t = 0.0
	if cam:
		cam.cull_mask = 0xFFFFF & ~HIDE_LAYER if kind == "fp" else 0xFFFFF
		for m in _hidden_meshes:
			m.layers = HIDE_LAYER if kind == "fp" else 1
	_apply(0.0)

func _unblock(look: Vector3, p: Vector3) -> Vector3:
	var q = PhysicsRayQueryParameters3D.create(look, p, 1)
	var hit = player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return p
	return look + (hit["position"] - look) * 0.85

func _process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(partner) or not is_instance_valid(player):
		end()
		return
	_shot_t += delta
	_noise_t += delta
	_apply(delta)

func _apply(_delta: float) -> void:
	if cam == null or _shot.is_empty():
		return
	var k = smoothstep(0.0, 1.0, min(_shot_t / _shot["dur"], 1.0))
	var p: Vector3 = _shot["from"].lerp(_shot["to"], k)
	var look: Vector3 = _shot["look"]
	# breathing, hand-held drift
	var amp = 0.012 if _shot["kind"] == "fp" else 0.006
	p += Vector3(sin(_noise_t * 0.7) * amp, sin(_noise_t * 0.93 + 1.3) * amp * 0.7, 0)
	look += Vector3(sin(_noise_t * 0.51 + 0.4) * amp * 0.6, sin(_noise_t * 0.77) * amp * 0.5, 0)
	cam.global_position = p
	if not p.is_equal_approx(look):
		cam.look_at(look, Vector3.UP)
	var d = max(p.distance_to(look), 0.3)
	var fov = rad_to_deg(2.0 * atan(_shot["frame"] * 0.5 / d))
	cam.fov = clamp(fov * (1.04 - 0.06 * k), 8.0, 60.0)
	attrs.dof_blur_far_distance = d + 0.6
	# lights: key from camera-left and above, rim behind the subject on the far side
	var fwd = (look - p).normalized()
	var right = fwd.cross(Vector3.UP).normalized()
	key.global_position = look - fwd * 1.1 - right * 0.7 + Vector3(0, 0.55, 0)
	rim.global_position = look + fwd * 0.6 + right * 0.55 + Vector3(0, 0.45, 0)
