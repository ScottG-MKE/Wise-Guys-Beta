extends CharacterBody3D
## Arcade car with fictional 1960s/70s models. Driven by the player or by AI along the road
## graph. Police cars carry two officers who can get out, and the only police radio in town.

const NPC = preload("res://scripts/npc.gd")

const MODELS := {
	"Dorado Brougham":       {"kind": "sedan", "len": 5.6, "max": 31.0, "accel": 8.0},
	"Lancaster Continental": {"kind": "sedan", "len": 5.8, "max": 32.0, "accel": 8.5},
	"Comet Sabre":           {"kind": "coupe", "len": 4.8, "max": 38.0, "accel": 12.0},
	"Starliner 500":         {"kind": "sedan", "len": 5.2, "max": 30.0, "accel": 8.0},
	"Marquis Taxi":          {"kind": "taxi", "len": 5.2, "max": 30.0, "accel": 8.5},
	"Paragon Fury":          {"kind": "police", "len": 5.3, "max": 36.0, "accel": 11.0},
	"Hauler Box Van":        {"kind": "van", "len": 5.4, "max": 27.0, "accel": 7.0},
	"Port Authority Cruiser": {"kind": "police", "len": 5.3, "max": 35.0, "accel": 10.5},
}

var model = "Comet Sabre"
var paint = Color(0.7, 0.3, 0.1)
var is_police = false
var kind = "sedan"
var driver = ""          # "", "player", "ai"
var speed = 0.0
var max_speed = 30.0
var accel = 9.0
var path: Array = []
var path_i = 0
var ai_mode = "parked"   # parked, patrol, respond, deployed, chase, leave
var siren_on = false
var officers: Array = []
var officers_inside = 0
var trunk = 0
var owned = false
var crushed = false
var unit_name = "6-8 Adam"
var ambient = false
var mission_car = false
var route_speed = 10.0
var engine_snd: AudioStreamPlayer3D
var siren_snd: AudioStreamPlayer3D
var beacon: OmniLight3D
var beacon_mesh: MeshInstance3D
var headlight: SpotLight3D
var blocked_t = 0.0
var perceive_t = 0.0
var repath_t = 0.0
var flash_t = 0.0
var lost_t = 0.0
var length = 5.2
var body_root: Node3D
var interior: Node3D
var fp_eye = Vector3(-0.42, 1.33, 0.0)   # driver's eye, car-local
var _steer_s = 0.0
var _last_hit_t = 0.0

func setup(m: String, color: Color) -> void:
	model = m
	paint = color
	var d: Dictionary = MODELS[m]
	kind = d["kind"]
	length = d["len"]
	max_speed = d["max"]
	accel = d["accel"]
	is_police = kind == "police"
	officers_inside = 2 if is_police else 0
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.5
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	var h = 2.3 if kind == "van" else 1.35
	sh.size = Vector3(2.0, h, length)
	cs.shape = sh
	cs.position.y = h * 0.5 + 0.02
	add_child(cs)
	body_root = Node3D.new()
	add_child(body_root)
	_build_visual()
	_build_interior()
	engine_snd = AudioStreamPlayer3D.new()
	engine_snd.stream = Game.sfx.engine
	engine_snd.unit_size = 6.0
	engine_snd.max_distance = 70.0
	engine_snd.volume_db = -10.0
	add_child(engine_snd)
	if is_police:
		siren_snd = AudioStreamPlayer3D.new()
		siren_snd.stream = Game.sfx.siren
		siren_snd.unit_size = 25.0
		siren_snd.max_distance = 220.0
		siren_snd.volume_db = -4.0
		add_child(siren_snd)
	add_to_group("car")
	if is_police:
		add_to_group("police_car")

func _part(size: Vector3, pos: Vector3, color: Color, emission := 0.0) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = Game.mat(color, emission, 0.35, 0.25)
	body_root.add_child(mi)
	return mi

func _build_visual() -> void:
	var L = length
	var chrome = Color(0.8, 0.8, 0.82)
	var glass = Color(0.12, 0.16, 0.2, 0.85)
	var lower = paint
	var upper = paint
	if kind == "police":
		if model == "Paragon Fury":
			lower = Color(0.12, 0.38, 0.24)   # green-and-white radio car
			upper = Color(0.92, 0.92, 0.9)
		else:
			lower = Color(0.9, 0.9, 0.88)
			upper = Color(0.1, 0.15, 0.35)
	if kind == "van":
		_part(Vector3(2.05, 1.9, L - 1.4), Vector3(0, 1.35, 0.7), paint)
		_part(Vector3(2.05, 1.1, 1.5), Vector3(0, 0.9, -L * 0.5 + 0.75), paint)
		_part(Vector3(1.9, 0.6, 0.05), Vector3(0, 1.7, -L * 0.5 + 1.42), glass)
		_part(Vector3(2.1, 0.7, 1.2), Vector3(0, 1.75, -L * 0.5 + 0.95), glass)
	else:
		_part(Vector3(2.0, 0.62, L), Vector3(0, 0.72, 0), lower)
		var cab_len = L * (0.36 if kind == "coupe" else 0.42)
		var cab_z = 0.25 if kind == "coupe" else 0.15
		_part(Vector3(1.82, 0.55, cab_len), Vector3(0, 1.3, cab_z), glass)
		_part(Vector3(1.86, 0.07, cab_len + 0.1), Vector3(0, 1.6, cab_z), upper)
		_part(Vector3(0.08, 0.5, cab_len * 0.2), Vector3(0.9, 1.3, cab_z + cab_len * 0.4), upper)
		_part(Vector3(0.08, 0.5, cab_len * 0.2), Vector3(-0.9, 1.3, cab_z + cab_len * 0.4), upper)
		if kind == "police" or model == "Starliner 500":
			_part(Vector3(2.02, 0.3, L * 0.45), Vector3(0, 0.82, 0.1), upper)
		if model == "Starliner 500":
			_part(Vector3(0.1, 0.25, 1.2), Vector3(0.95, 0.95, L * 0.5 - 0.6), lower.lightened(0.3))
			_part(Vector3(0.1, 0.25, 1.2), Vector3(-0.95, 0.95, L * 0.5 - 0.6), lower.lightened(0.3))
	# chrome bumpers, grille, lights
	_part(Vector3(2.1, 0.2, 0.18), Vector3(0, 0.5, -L * 0.5 - 0.05), chrome)
	_part(Vector3(2.1, 0.2, 0.18), Vector3(0, 0.5, L * 0.5 + 0.05), chrome)
	_part(Vector3(1.2, 0.28, 0.05), Vector3(0, 0.78, -L * 0.5 - 0.01), chrome.darkened(0.3))
	for x in [-0.72, 0.72]:
		_part(Vector3(0.3, 0.2, 0.05), Vector3(x, 0.8, -L * 0.5 - 0.02), Color(1, 0.95, 0.8), 2.0)
		_part(Vector3(0.35, 0.15, 0.05), Vector3(x, 0.8, L * 0.5 + 0.02), Color(0.9, 0.1, 0.05), 1.5)
	# body detail: chrome belt-line trim, door seams, wheel arches, mirrors, round lamps
	if kind != "van":
		for sd in [-1, 1]:
			_part(Vector3(0.03, 0.04, L * 0.92), Vector3(sd * 1.005, 0.86, 0), chrome)              # side trim
			_part(Vector3(0.02, 0.5, 0.02), Vector3(sd * 1.004, 0.72, 0.15 - L * 0.12), Color(0.05, 0.05, 0.05))   # door seam
			_part(Vector3(0.02, 0.5, 0.02), Vector3(sd * 1.004, 0.72, 0.15 + L * 0.16), Color(0.05, 0.05, 0.05))
			_part(Vector3(0.02, 0.03, 0.12), Vector3(sd * 1.01, 0.95, 0.15 + L * 0.02), chrome)     # door handle
			var mir = _part(Vector3(0.14, 0.08, 0.1), Vector3(sd * 1.07, 1.12, -L * 0.08), chrome)
			mir.rotation.y = sd * 0.3
		_part(Vector3(1.6, 0.03, 0.03), Vector3(0, 1.04, -L * 0.5 + 0.02), chrome)               # hood lip
		_part(Vector3(0.04, 0.025, L * 0.3), Vector3(0, 1.035, -L * 0.33), lower.lightened(0.15))  # hood crease
	for sd in [-1, 1]:
		for wz in [-L * 0.32, L * 0.32]:
			_part(Vector3(0.06, 0.5, 1.0), Vector3(sd * 0.99, 0.55, wz), Color(0.03, 0.03, 0.03))   # wheel arch shadow
	for x in [-0.72, 0.72]:
		var hl = MeshInstance3D.new()
		var hc = CylinderMesh.new(); hc.top_radius = 0.12; hc.bottom_radius = 0.13; hc.height = 0.06; hc.radial_segments = 14
		hl.mesh = hc
		hl.rotation.x = PI / 2
		hl.position = Vector3(x, 0.8, -L * 0.5 - 0.05)
		hl.material_override = Game.mat(Color(1, 0.96, 0.85), 2.5)
		body_root.add_child(hl)
	var whitewall = model in ["Dorado Brougham", "Lancaster Continental", "Marquis Taxi"]
	# wheels
	for wx in [-0.95, 0.95]:
		for wz in [-L * 0.32, L * 0.32]:
			var w = MeshInstance3D.new()
			var cm = CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.36
			cm.height = 0.28
			w.mesh = cm
			w.rotation.z = PI / 2
			w.position = Vector3(wx, 0.36, wz)
			w.material_override = Game.mat(Color(0.06, 0.06, 0.06))
			body_root.add_child(w)
			var hub = MeshInstance3D.new()
			var hm = CylinderMesh.new()
			hm.top_radius = 0.18
			hm.bottom_radius = 0.18
			hm.height = 0.3
			hub.mesh = hm
			hub.rotation.z = PI / 2
			hub.position = w.position
			hub.material_override = Game.mat(chrome, 0.0, 0.2, 0.8)
			body_root.add_child(hub)
			if whitewall:
				var ww = MeshInstance3D.new()
				var wm = CylinderMesh.new(); wm.top_radius = 0.28; wm.bottom_radius = 0.28; wm.height = 0.29
				ww.mesh = wm
				ww.rotation.z = PI / 2
				ww.position = w.position
				ww.material_override = Game.mat(Color(0.92, 0.92, 0.88))
				body_root.add_child(ww)
	if kind == "taxi":
		_part(Vector3(0.8, 0.25, 0.3), Vector3(0, 1.78, 0.1), Color(1, 0.95, 0.6), 1.5)
	if kind == "police":
		beacon_mesh = MeshInstance3D.new()
		var cm2 = CylinderMesh.new()
		cm2.top_radius = 0.14
		cm2.bottom_radius = 0.18
		cm2.height = 0.28
		beacon_mesh.mesh = cm2
		beacon_mesh.position = Vector3(0, 1.78, 0.1)
		beacon_mesh.material_override = Game.mat(Color(0.6, 0.05, 0.05))
		body_root.add_child(beacon_mesh)
		beacon = OmniLight3D.new()
		beacon.light_color = Color(1, 0.1, 0.05)
		beacon.light_energy = 0.0
		beacon.omni_range = 14.0
		beacon.position = Vector3(0, 2.1, 0)
		add_child(beacon)
		var lbl = Label3D.new()
		lbl.text = "POLICE" if model == "Paragon Fury" else "PORT AUTHORITY"
		lbl.font_size = 48
		lbl.pixel_size = 0.008
		lbl.position = Vector3(1.03, 0.85, 0)
		lbl.rotation.y = PI / 2
		lbl.modulate = Color(0.1, 0.15, 0.3) if model != "Paragon Fury" else Color(0.95, 0.95, 0.95)
		body_root.add_child(lbl)
	headlight = SpotLight3D.new()
	headlight.light_color = Color(1, 0.92, 0.75)
	headlight.light_energy = 3.0
	headlight.spot_range = 30.0
	headlight.spot_angle = 32.0
	headlight.position = Vector3(0, 0.9, -L * 0.5 - 0.2)
	headlight.rotation.x = -0.08
	headlight.visible = false
	add_child(headlight)

# ------------------------------------------------------------------ main loop
var _idle_t = 0.0

func _physics_process(delta: float) -> void:
	if crushed:
		return
	# parked and settled: nothing to simulate
	if driver == "" and absf(speed) < 0.01:
		_idle_t += delta
		if _idle_t > 1.5:
			return
	else:
		_idle_t = 0.0
	if global_position.y < -4.0:
		# safety net: never let a car fall out of the world
		var id = Game.world.nearest_road_node(global_position)
		global_position = Game.world.astar.get_point_position(id) + Vector3(0, 0.6, 0)
		velocity = Vector3.ZERO
		speed = 0.0
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -1.0
	match driver:
		"player":
			_player_drive(delta)
		"ai":
			_ai_drive(delta)
		_:
			speed = move_toward(speed, 0.0, 14.0 * delta)
	rotation.x = 0
	rotation.z = 0
	var fwd = -global_transform.basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	var pre_speed = speed
	move_and_slide()
	_handle_collisions(pre_speed)
	# sound + lights
	var moving: bool = driver != ""
	if moving and not engine_snd.playing:
		engine_snd.play()
	elif not moving and engine_snd.playing:
		engine_snd.stop()
	engine_snd.pitch_scale = 0.55 + abs(speed) / max_speed * 1.5
	engine_snd.volume_db = -4.0 if driver == "player" else -12.0
	headlight.visible = moving and Game.main.night_amount > 0.4
	if is_police:
		if siren_on:
			flash_t += delta
			var on = fmod(flash_t, 0.5) < 0.25
			beacon.light_energy = 6.0 if on else 0.5
			beacon_mesh.material_override = Game.mat(Color(1, 0.1, 0.05), 6.0 if on else 0.5)
			if not siren_snd.playing:
				siren_snd.play()
		else:
			beacon.light_energy = 0.0
			beacon_mesh.material_override = Game.mat(Color(0.6, 0.05, 0.05))
			if siren_snd.playing:
				siren_snd.stop()

func _handle_collisions(pre_speed: float) -> void:
	_last_hit_t -= get_physics_process_delta_time()
	for i in get_slide_collision_count():
		var c = get_slide_collision(i)
		var col = c.get_collider()
		if col == null:
			continue
		if col.has_method("take_damage") and col.get("alive") and abs(pre_speed) > 4.0:
			if col == Game.active_char:
				if driver != "player":
					col.take_damage(abs(pre_speed) * 2.0, self)
			else:
				col.take_damage(abs(pre_speed) * 7.0, Game.vehicle if driver == "player" else self)
		elif c.get_normal().y < 0.5 and abs(pre_speed) > 6.0 and _last_hit_t <= 0.0:
			var fwd = -global_transform.basis.z
			if fwd.dot(c.get_normal()) < -0.4:
				speed *= 0.3
				_last_hit_t = 0.4
				Game.sfx.play_at(Game.sfx.punch, c.get_position(), 6.0, 0.5)
				if driver == "player":
					Game.cam.kick(0.08)

func _player_drive(delta: float) -> void:
	var locked = Game.input_locked()
	var throttle = 0.0 if locked else Input.get_axis("move_back", "move_forward")
	var steer = 0.0 if locked else Input.get_axis("move_right", "move_left")
	var hb = not locked and Input.is_action_pressed("jump")
	if throttle > 0.0:
		speed = speed + 22.0 * delta if speed < 0.0 else move_toward(speed, max_speed, accel * delta)
	elif throttle < 0.0:
		speed = speed - 20.0 * delta if speed > 0.5 else move_toward(speed, -9.0, 6.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 3.5 * delta)
	if hb:
		speed = move_toward(speed, 0.0, 22.0 * delta)
	var grip: float = clamp(abs(speed) / 5.0, 0.0, 1.0) * (1.0 - 0.45 * clamp(abs(speed) / max_speed, 0.0, 1.0))
	var assist = Game.settings.get("drive_assist", true) and not Game.og()
	if assist:
		# gentler steering at speed, and the wheel eases in instead of snapping
		var lim = lerp(1.0, 0.55, clamp(abs(speed) / max_speed, 0.0, 1.0))
		steer = steer * lim
		_steer_s = lerp(_steer_s, steer, min(delta * 8.0, 1.0))
		steer = _steer_s
	var turn = steer * 1.9 * grip * (1.4 if hb else 1.0)
	rotation.y += turn * delta * sign(speed if abs(speed) > 0.1 else 1.0)
	if not locked and Input.is_action_just_pressed("horn"):
		Game.sfx.play_at(Game.sfx.horn, global_position, 2.0)

# ------------------------------------------------------------------ AI driving
func can_enter() -> bool:
	return not crushed and (driver == "" or (driver == "ai" and officers_inside == 0))

func set_path_to(node_id: int) -> void:
	path = Game.world.lane_path(global_position, node_id)
	path_i = 0

func _ai_drive(delta: float) -> void:
	perceive_t -= delta
	if is_police and perceive_t <= 0.0:
		perceive_t = 0.3
		_police_perceive()
	var target_speed = 0.0
	var tgt = global_position
	match ai_mode:
		"route":
			if path_i >= path.size():
				ai_mode = "parked"
				speed = 0.0
				return
			target_speed = route_speed
		"patrol", "leave":
			if path_i >= path.size():
				if ai_mode == "leave":
					queue_free()
					return
				set_path_to(Game.world.random_road_node())
			target_speed = 11.0
		"respond":
			repath_t -= delta
			if repath_t <= 0.0 or path_i >= path.size():
				repath_t = 3.0
				set_path_to(Game.world.nearest_road_node(Game.police.last_known))
			target_speed = 23.0
			var dist = global_position.distance_to(Game.police.last_known)
			if dist < 22.0 or (path_i >= path.size() and dist < 45.0):
				if Game.vehicle == null:
					deploy()
					return
		"chase":
			target_speed = 30.0
		"deployed", "parked":
			speed = move_toward(speed, 0.0, 16.0 * delta)
			return
	if ai_mode == "chase":
		tgt = Game.vehicle.global_position if Game.vehicle else Game.police.last_known
	elif path_i < path.size():
		tgt = path[path_i]
		if Vector2(tgt.x - global_position.x, tgt.z - global_position.z).length() < 4.5:
			path_i += 1
	var to = tgt - global_position
	to.y = 0
	if to.length() > 0.5:
		var desired = atan2(-to.x, -to.z)
		var diff = wrapf(desired - rotation.y, -PI, PI)
		var max_turn = 1.8 * delta * clamp(abs(speed) / 5.0, 0.3, 1.0)
		rotation.y += clamp(diff, -max_turn, max_turn)
		if abs(diff) > 0.6:
			target_speed = min(target_speed, 7.0)
	# don't plow through people and cars (unless chasing)
	var front = global_position + Vector3(0, 0.9, 0) - global_transform.basis.z * (length * 0.5 + 0.3)
	var ahead = front - global_transform.basis.z * (6.0 + abs(speed) * 0.4)
	var q = PhysicsRayQueryParameters3D.create(front, ahead, 2 | 4, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if hit and ai_mode != "chase":
		blocked_t += delta
		if blocked_t < 3.0:
			target_speed = 0.0 if not siren_on else 3.0
		elif blocked_t > 5.0:
			blocked_t = 0.0
	else:
		blocked_t = 0.0
	speed = move_toward(speed, target_speed, (accel if target_speed > speed else 16.0) * delta)

func _police_perceive() -> void:
	var p = Game.active_char
	if p == null or p.dead or officers_inside == 0:
		return
	var ppos: Vector3 = Game.vehicle.global_position if Game.vehicle else p.global_position
	var d = ppos.distance_to(global_position)
	if Game.police.heat > 0 and d < 70.0 and can_see(ppos):
		Game.police.spotted(ppos, self)
		lost_t = 0.0
		if Game.vehicle:
			ai_mode = "chase"
			siren_on = true
		elif d < 30.0 and ai_mode != "deployed":
			deploy()
	elif ai_mode == "chase":
		lost_t += 0.3
		if lost_t > 4.0:
			ai_mode = "respond"
			repath_t = 0.0

func can_see(p: Vector3) -> bool:
	var from = global_position + Vector3(0, 1.4, 0)
	var q = PhysicsRayQueryParameters3D.create(from, p + Vector3(0, 1.0, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func respond() -> void:
	if ai_mode in ["respond", "deployed", "chase"]:
		return
	if officers_inside == 0:
		return
	ai_mode = "respond"
	siren_on = true
	repath_t = 0.0
	driver = "ai"

func deploy() -> void:
	ai_mode = "deployed"
	speed = 0.0
	if officers_inside <= 0:
		return
	var looks = [
		{"coat": Color(0.1, 0.13, 0.3), "pants": Color(0.08, 0.1, 0.22), "hat": "cop", "hat_color": Color(0.08, 0.1, 0.22), "tie": Color(0.05, 0.05, 0.1), "shirt": Color(0.3, 0.4, 0.7), "hair_style": "slick", "mustache": true},
		{"coat": Color(0.1, 0.13, 0.3), "pants": Color(0.08, 0.1, 0.22), "hat": "cop", "hat_color": Color(0.08, 0.1, 0.22), "tie": Color(0.05, 0.05, 0.1), "shirt": Color(0.3, 0.4, 0.7), "hair_style": "slick", "skin": Color(0.55, 0.38, 0.27)},
	]
	if model == "Port Authority Cruiser":
		for l in looks:
			l["coat"] = Color(0.25, 0.27, 0.3)
			l["hat_color"] = Color(0.2, 0.22, 0.25)
	for i in officers_inside:
		var cop = NPC.new()
		Game.main.add_child(cop)
		cop.setup("cop", looks[i % 2], "Officer")
		var side = global_transform.basis.x * (1.7 if i == 0 else -1.7)
		cop.place(global_position + side + Vector3(0, 0.1, 0), rotation.y)
		cop.patrol_car = self
		cop.hostile = Game.police.heat >= 3
		cop.state = cop.COMBAT
		officers.append(cop)
	officers_inside = 0

func recall() -> void:
	for o in officers:
		if is_instance_valid(o) and o.alive:
			o.state = o.RETURN_CAR
			o.hostile = false
			o.visual.set_status("")
	siren_on = false
	if officers.is_empty() or _officers_alive() == 0:
		_resume()

func _officers_alive() -> int:
	var n = 0
	for o in officers:
		if is_instance_valid(o) and o.alive:
			n += 1
	return n

func officer_returned(o) -> void:
	officers.erase(o)
	officers_inside += 1
	if _officers_alive() == 0:
		_resume()

func _resume() -> void:
	officers.clear()
	siren_on = false
	if officers_inside == 0:
		ai_mode = "parked"
		driver = ""
		return
	ai_mode = "patrol" if ambient else "leave"
	path = []
	path_i = 0

func set_interior(on: bool) -> void:
	if interior:
		interior.visible = on

func _ipart(size: Vector3, pos: Vector3, color: Color, emission := 0.0, rough := 0.7, metal := 0.0) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = Game.mat(color, emission, rough, metal)
	interior.add_child(mi)
	return mi

## Driver's-seat view: dash, lit gauges, wheel, pillars, bench seat, door cards, mirror.
## Built for every car but only shown while you drive it in first person.
func _build_interior() -> void:
	interior = Node3D.new()
	interior.visible = false
	body_root.add_child(interior)
	var L = length
	var front: float
	var dash_y: float
	var half_w = 0.9
	if kind == "van":
		front = -L * 0.5 + 1.45
		dash_y = 1.52
		fp_eye = Vector3(-0.5, 2.02, front + 1.0)
		half_w = 0.98
	else:
		var cab_len = L * (0.36 if kind == "coupe" else 0.42)
		var cab_z = 0.25 if kind == "coupe" else 0.15
		front = cab_z - cab_len * 0.5
		dash_y = 1.1
		fp_eye = Vector3(-0.42, 1.41, front + 1.08)
		# windshield pillars (seen from outside too)
		for sd in [-1, 1]:
			var pl = _part(Vector3(0.07, 0.62, 0.07), Vector3(sd * 0.88, 1.31, front + 0.14), paint)
			pl.rotation.x = 0.45
	var vinyl = Color(0.35, 0.12, 0.1) if paint.v > 0.55 else Color(0.62, 0.52, 0.38)
	if kind == "police":
		vinyl = Color(0.12, 0.13, 0.15)
	var dash_c = Color(0.07, 0.065, 0.06)
	_ipart(Vector3(half_w * 2.0 - 0.06, 0.22, 0.42), Vector3(0, dash_y, front + 0.16), dash_c, 0.0, 0.85)
	_ipart(Vector3(half_w * 2.0 - 0.06, 0.04, 0.5), Vector3(0, dash_y + 0.12, front + 0.2), Color(0.03, 0.03, 0.03), 0.0, 0.6)
	_ipart(Vector3(half_w * 1.6, 0.03, 0.02), Vector3(0.05, dash_y - 0.02, front + 0.375), Color(0.75, 0.75, 0.78), 0.0, 0.25, 0.9)   # chrome strip
	var ex = fp_eye.x
	# instrument binnacle with two lit dials
	_ipart(Vector3(0.48, 0.13, 0.14), Vector3(ex, dash_y + 0.1, front + 0.36), Color(0.02, 0.02, 0.02), 0.0, 0.5)
	for gx in [-0.11, 0.11]:
		var g = MeshInstance3D.new()
		var cm = CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.045
		cm.height = 0.01
		g.mesh = cm
		g.rotation.x = PI / 2
		g.position = Vector3(ex + gx, dash_y + 0.08, front + 0.434)
		g.material_override = Game.mat(Color(0.16, 0.11, 0.06), 0.0, 0.3)
		var bez = MeshInstance3D.new()
		var bt = TorusMesh.new()
		bt.inner_radius = 0.043
		bt.outer_radius = 0.05
		bez.mesh = bt
		bez.rotation.x = PI / 2
		bez.position = g.position + Vector3(0, 0, 0.003)
		bez.material_override = Game.mat(Color(0.8, 0.8, 0.82), 0.0, 0.2, 0.9)
		interior.add_child(bez)
		for tk in 7:
			var ta = -2.2 + tk * 0.73
			var tick = _ipart(Vector3(0.004, 0.012, 0.003), g.position + Vector3(sin(ta) * 0.034, cos(ta) * 0.034, 0.007), Color(1.0, 0.75, 0.35), 1.5)
			tick.rotation.z = -ta
		interior.add_child(g)
		var nd = _ipart(Vector3(0.005, 0.036, 0.003), Vector3(ex + gx, dash_y + 0.088, front + 0.44), Color(1.0, 0.3, 0.1), 1.2)
		nd.rotation.z = 0.7 if gx < 0 else -0.4
	# radio with glowing dial on the center stack
	_ipart(Vector3(0.36, 0.1, 0.03), Vector3(0.05, dash_y - 0.03, front + 0.375), Color(0.75, 0.75, 0.78), 0.0, 0.25, 0.9)
	_ipart(Vector3(0.24, 0.045, 0.03), Vector3(0.05, dash_y - 0.025, front + 0.385), Color(0.7, 0.5, 0.25), 0.35, 0.4)
	# steering column and wheel
	var col = _ipart(Vector3(0.06, 0.06, 0.4), Vector3(ex, dash_y - 0.02, front + 0.5), Color(0.05, 0.05, 0.05), 0.0, 0.4)
	col.rotation.x = 0.45
	var wheel = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.165
	tm.outer_radius = 0.185
	tm.rings = 28
	wheel.mesh = tm
	wheel.position = Vector3(ex, dash_y + 0.03, front + 0.72)
	wheel.rotation.x = PI / 2 - 0.5
	wheel.material_override = Game.mat(Color(0.05, 0.04, 0.035), 0.0, 0.45)
	interior.add_child(wheel)
	for a in [0.0, 2.2, -2.2]:
		var sp = MeshInstance3D.new()
		var sb = BoxMesh.new()
		sb.size = Vector3(0.025, 0.012, 0.17)
		sp.mesh = sb
		sp.material_override = Game.mat(Color(0.7, 0.7, 0.72), 0.0, 0.3, 0.8)
		wheel.add_child(sp)
		sp.rotation.y = a
		sp.position = Vector3(sin(a), 0, cos(a)) * 0.085
	var horn = MeshInstance3D.new()
	var hc = CylinderMesh.new()
	hc.top_radius = 0.045
	hc.bottom_radius = 0.05
	hc.height = 0.03
	horn.mesh = hc
	horn.material_override = Game.mat(Color(0.75, 0.75, 0.78), 0.0, 0.25, 0.9)
	wheel.add_child(horn)
	# rear-view mirror
	_ipart(Vector3(0.26, 0.07, 0.02), Vector3(0.0, fp_eye.y + 0.16, front + 0.2), Color(0.15, 0.16, 0.18), 0.0, 0.1, 0.6)
	_ipart(Vector3(0.02, 0.08, 0.02), Vector3(0.0, fp_eye.y + 0.22, front + 0.2), Color(0.05, 0.05, 0.05))
	# bench seat, door cards, floor
	_ipart(Vector3(half_w * 1.9, 0.16, 0.62), Vector3(0, fp_eye.y - 0.68, fp_eye.z + 0.12), vinyl, 0.0, 0.55)
	_ipart(Vector3(half_w * 1.9, 0.62, 0.14), Vector3(0, fp_eye.y - 0.32, fp_eye.z + 0.48), vinyl, 0.0, 0.55)
	_ipart(Vector3(half_w * 1.9, 0.04, 1.8), Vector3(0, fp_eye.y - 0.92, fp_eye.z - 0.2), Color(0.1, 0.08, 0.07), 0.0, 1.0)
	for sd in [-1, 1]:
		_ipart(Vector3(0.05, 0.5, 1.7), Vector3(sd * (half_w - 0.04), dash_y - 0.28, fp_eye.z - 0.1), vinyl.darkened(0.2), 0.0, 0.6)
		_ipart(Vector3(0.06, 0.03, 1.7), Vector3(sd * (half_w - 0.05), dash_y - 0.05, fp_eye.z - 0.1), Color(0.75, 0.75, 0.78), 0.0, 0.25, 0.9)
	if kind != "van":
		# hood ornament out on the nose
		_part(Vector3(0.035, 0.06, 0.14), Vector3(0, 1.07, -L * 0.5 + 0.3), Color(0.85, 0.85, 0.88)).material_override = Game.mat(Color(0.85, 0.85, 0.88), 0.0, 0.15, 0.95)
