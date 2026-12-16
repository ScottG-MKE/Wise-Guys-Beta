extends Node3D
## Boots the game: environment, world, systems, characters and the current chapter.

const World = preload("res://scripts/world.gd")
const Hud = preload("res://scripts/hud.gd")
const CamRig = preload("res://scripts/cam_rig.gd")
const Police = preload("res://scripts/police.gd")
const Radio = preload("res://scripts/radio.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Dialogue = preload("res://scripts/dialogue.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Convo = preload("res://scripts/convo.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const PlayerChar = preload("res://scripts/player.gd")
const NPC = preload("res://scripts/npc.gd")
const Car = preload("res://scripts/car.gd")
const Heist = preload("res://scripts/heist.gd")
const Freeroam = preload("res://scripts/freeroam.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const MusicNode = preload("res://scripts/music.gd")
const VO = preload("res://scripts/vo.gd")

const LOOKS := {
	# Johnny, 22 in 1967: lean, quick, a salesman's smile. Camel sport coat, open wide-collar shirt, slicked-back dark hair.
	"Johnny": {"body": "male_a", "coat": Color(0.55, 0.38, 0.22), "pants": Color(0.2, 0.16, 0.13), "shirt": Color(0.86, 0.8, 0.66), "tie_on": false,
		"hair": Color(0.13, 0.08, 0.05), "hair_style": "slick", "skin": Color(0.9, 0.73, 0.62)},
	# Bobby, late 30s: Irish, solid, quiet money. Navy three-season suit, burgundy tie, sandy hair going grey.
	"Bobby": {"body": "male_b", "coat": Color(0.11, 0.13, 0.22), "pants": Color(0.11, 0.13, 0.21), "shirt": Color(0.83, 0.86, 0.9), "tie": Color(0.42, 0.07, 0.1),
		"hair": Color(0.52, 0.45, 0.36), "hair_style": "slick", "skin": Color(0.93, 0.76, 0.66)},
	# Frankie: short, loud, Sicilian. Black leather car coat, open maroon shirt, black curls and a mustache.
	"Frankie": {"body": "male_c", "outfit": "leather", "coat": Color(0.08, 0.06, 0.05), "pants": Color(0.12, 0.1, 0.1), "shirt": Color(0.42, 0.08, 0.1), "tie_on": false,
		"hair": Color(0.05, 0.04, 0.04), "hair_style": "curly", "mustache": true, "height": 0.95, "skin": Color(0.82, 0.62, 0.48)},
}

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var world
var hud
var night_amount = 0.0
var god_mode = false
var _down = false
var autotest = false
var shot_dir = ""
var snap_mode = false
var tour_mode = false
var big_message_test = false

func _ready() -> void:
	Game.main = self
	Game.ui_lock = 0
	Game.vehicle = null
	Game.active_char = null
	Game.characters = {}
	randomize()
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a == "--freeroam":
			Game.checkpoint = "freeroam"
		elif a == "--heist":
			Game.checkpoint = "heist"
		elif a == "--autotest":
			autotest = true
			god_mode = true
		elif a.begins_with("--shots="):
			shot_dir = a.substr(8)
		elif a.begins_with("--tour="):
			shot_dir = a.substr(7)
			tour_mode = true
		elif a.begins_with("--snap="):
			shot_dir = a.substr(7)
			snap_mode = true
	var sfx = Sfx.new()
	add_child(sfx)
	Game.sfx = sfx
	_build_env()
	world = World.new()
	world.name = "World"
	add_child(world)
	Game.world = world
	world.build()
	world.label("62ND PRECINCT", Vector3(70, 3.6, -20.05), Color(0.4, 0.6, 1.0), 90, PI).shaded = false
	world.box(Vector3(1.2, 0.5, 0.2), Vector3(66, 2.8, -20.05), Color(0.2, 0.9, 0.3), false, null, 0.0, 3.0)
	var radio = Radio.new()
	add_child(radio)
	Game.radio = radio
	hud = Hud.new()
	add_child(hud)
	Game.hud = hud
	var rig = CamRig.new()
	add_child(rig)
	Game.cam = rig
	var police = Police.new()
	add_child(police)
	Game.police = police
	var dlg = Dialogue.new()
	add_child(dlg)
	Game.dialogue = dlg
	var cv = Convo.new()
	add_child(cv)
	Game.convo = cv
	var tut = Tutorial.new()
	add_child(tut)
	Game.tutorial = tut
	var cs = Cutscene.new()
	add_child(cs)
	Game.cutscene = cs
	var vo = VO.new()
	add_child(vo)
	Game.vo = vo
	var mus = MusicNode.new()
	add_child(mus)
	Game.music = mus
	mus.add_zone("lounge", -20, -7, 7, 20)
	mus.add_zone("pizzeria", -6, 6, 7, 20)
	mus.add_zone("jeweler", 7, 20, 7, 20)
	add_child(PauseMenu.new())
	get_tree().paused = false
	match Game.checkpoint:
		"heist":
			_start_mission(Heist.new())
		"freeroam":
			_start_mission(Freeroam.new())
		_:
			_title()
	if autotest:
		_run_autotest()
	elif snap_mode:
		_run_snaps()
	elif tour_mode:
		var tr = load("res://dev/tour.gd").new()
		add_child(tr)
		tr.run()

func _start_mission(m: Node) -> void:
	add_child(m)
	Game.mission = m
	m.begin()

func _title() -> void:
	Game.time_hours = 21.5
	_update_time()
	var c = Camera3D.new()
	add_child(c)
	c.current = true
	c.far = 1200.0
	var t = 0.0
	hud.show_title(func(key):
		Game.checkpoint = key
		c.queue_free()
		Game.cam.cam.current = true
		_start_mission(Heist.new() if key == "heist" else Freeroam.new()))
	while is_instance_valid(c):
		t += get_process_delta_time()
		c.global_position = Vector3(-13.5 + sin(t * 0.08) * 30.0, 9.0, 52.0 + cos(t * 0.08) * 8.0)
		c.look_at(Vector3(-5, 3, 18), Vector3.UP)
		await get_tree().process_frame

# ------------------------------------------------------------------ environment
func apply_quality() -> void:
	if env == null:
		return
	var hq: bool = Game.settings.get("hq_lighting", true)
	env.ssr_enabled = hq          # wet streets and shop windows reflect neon
	env.ssil_enabled = hq         # colored bounce light inside bars and shops
	env.volumetric_fog_enabled = hq
	if sun:
		sun.shadow_blur = 1.5 if hq else 1.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if hq else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://scripts/sky.gdshader")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.3
	env.ssao_enabled = true
	env.ssao_intensity = 1.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.88
	env.adjustment_contrast = 1.1
	env.set_glow_level(1, 0.6 )
	env.set_glow_level(3, 0.6)
	env.set_glow_level(5, 0.4)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.9
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_albedo = Color(0.8, 0.78, 0.75)
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 1.5
	apply_quality()
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)

func _update_time() -> void:
	var h = Game.time_hours
	var n = 0.0
	if h < 5.0 or h > 20.0:
		n = 1.0
	elif h < 7.0:
		n = 1.0 - (h - 5.0) / 2.0
	elif h > 18.0:
		n = (h - 18.0) / 2.0
	night_amount = n
	var dusk: float = clamp(1.0 - abs(h - 18.8) / 1.6, 0.0, 1.0) + clamp(1.0 - abs(h - 6.2) / 1.2, 0.0, 1.0)
	var day_top = Color(0.22, 0.42, 0.78)
	var night_top = Color(0.015, 0.02, 0.05)
	sky_mat.set_shader_parameter("sky_top_color", day_top.lerp(night_top, n))
	var hor = Color(0.66, 0.7, 0.74).lerp(Color(0.14, 0.09, 0.11), n)
	hor = hor.lerp(Color(0.95, 0.5, 0.25), dusk * 0.7)
	sky_mat.set_shader_parameter("sky_horizon_color", hor)
	sky_mat.set_shader_parameter("ground_horizon_color", hor.darkened(0.2))
	sky_mat.set_shader_parameter("ground_bottom_color", Color(0.05, 0.05, 0.06))
	sky_mat.set_shader_parameter("night", n)
	var ang = (h - 6.0) / 12.0 * PI
	if n < 0.95:
		sun.rotation = Vector3(-max(sin(ang), 0.08) * 1.2, ang * 0.6 + 0.9, 0)
		sun.light_color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.6, 0.35), dusk)
		sun.light_energy = lerp(1.3, 0.15, n)
	else:
		sun.rotation = Vector3(-0.9, 2.4, 0)
		sun.light_color = Color(0.62, 0.66, 0.8)
		sun.light_energy = 0.25
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.74).lerp(Color(0.25, 0.24, 0.28), n)
	env.ambient_light_energy = lerp(0.85, 0.75, n)
	env.fog_light_color = hor.lerp(Color(0.12, 0.1, 0.1), n * 0.5)
	# night haze so street lamps and neon get light shafts
	env.volumetric_fog_density = lerp(0.002, 0.012, n)
	env.glow_intensity = lerp(0.6, 1.0, n)
	world.set_night(n)

# ------------------------------------------------------------------ spawning helpers
func make_character(n: String, weapons: Array, pos: Vector3, yaw := 0.0, look_override := {}) -> Node:
	var p = PlayerChar.new()
	add_child(p)
	var look: Dictionary = LOOKS[n].duplicate()
	look.merge(look_override, true)
	p.setup(n, look, weapons)
	p.global_position = pos
	p.rotation.y = yaw
	Game.characters[n] = p
	return p

func spawn_npc(role: String, look: Dictionary, pos: Vector3, yaw := 0.0, n := "") -> Node:
	var npc = NPC.new()
	add_child(npc)
	npc.setup(role, look, n)
	npc.place(pos, yaw)
	return npc

func spawn_car(model: String, color: Color, pos: Vector3, yaw: float, owned := false) -> Node:
	var c = Car.new()
	add_child(c)
	c.setup(model, color)
	c.global_position = pos
	c.rotation.y = yaw
	c.owned = owned
	return c

func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var coats = [Color(0.35, 0.25, 0.2), Color(0.2, 0.25, 0.35), Color(0.45, 0.4, 0.3), Color(0.5, 0.2, 0.15), Color(0.25, 0.3, 0.2), Color(0.55, 0.45, 0.35), Color(0.3, 0.3, 0.32), Color(0.6, 0.35, 0.5)]
	var hairs = [Color(0.1, 0.07, 0.05), Color(0.3, 0.2, 0.1), Color(0.55, 0.4, 0.2), Color(0.6, 0.6, 0.6), Color(0.05, 0.04, 0.04)]
	var skins = [Color(0.9, 0.72, 0.6), Color(0.82, 0.62, 0.48), Color(0.6, 0.42, 0.3), Color(0.42, 0.28, 0.2), Color(0.95, 0.8, 0.7)]
	var woman = rng.randf() < 0.45
	var d = {
		"coat": coats[rng.randi() % coats.size()], "pants": Color(0.15, 0.15, 0.18).lerp(Color(0.4, 0.35, 0.3), rng.randf()),
		"hair": hairs[rng.randi() % hairs.size()], "skin": skins[rng.randi() % skins.size()],
		"hair_style": ["slick", "curly", "bald", "slick", "pompadour"][rng.randi() % 5], "tie_on": rng.randf() < 0.4,
		"height": rng.randf_range(0.92, 1.06), "long_coat": rng.randf() < 0.3, "mustache": rng.randf() < 0.25,
	}
	if woman:
		d["hair_style"] = ["long", "curly"][rng.randi() % 2]
		d["dress"] = true
		d["tie_on"] = false
		d["mustache"] = false
		d["height"] = rng.randf_range(0.88, 0.98)
	if not woman:
		var r = rng.randf()
		d["outfit"] = "suit" if r < 0.5 else ("leather" if r < 0.75 else "shirt")
		if d["outfit"] != "suit":
			d["tie_on"] = false
			d["shirt"] = [Color(0.85, 0.8, 0.7), Color(0.5, 0.6, 0.75), Color(0.75, 0.6, 0.4), Color(0.45, 0.15, 0.12), Color(0.9, 0.9, 0.88)][rng.randi() % 5]
		if d["outfit"] == "leather":
			d["leather_color"] = [Color(0.09, 0.06, 0.045), Color(0.25, 0.14, 0.07), Color(0.05, 0.05, 0.05)][rng.randi() % 3]
	if rng.randf() < 0.15:
		d["hat"] = "fedora"
		d["hat_color"] = Color(0.2, 0.18, 0.15)
	return d

# ------------------------------------------------------------------ objective marker
var _marker: MeshInstance3D

func set_marker(pos) -> void:
	if _marker == null:
		_marker = MeshInstance3D.new()
		var c = CylinderMesh.new()
		c.top_radius = 0.9
		c.bottom_radius = 0.9
		c.height = 70.0
		_marker.mesh = c
		var m = ShaderMaterial.new()
		m.shader = preload("res://scripts/beam.gdshader")
		_marker.material_override = m
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_marker)
	if pos == null:
		_marker.visible = false
	else:
		_marker.visible = true
		_marker.global_position = pos + Vector3(0, 35.0, 0)

func _fade_marker() -> void:
	if _marker and _marker.visible:
		var d = marker_distance()
		_marker.transparency = clamp(1.0 - (d - 6.0) / 14.0, 0.0, 1.0) if d >= 0 else 0.0

func marker_distance() -> int:
	if _marker == null or not _marker.visible or Game.active_char == null:
		return -1
	var a: Vector3 = _marker.global_position
	return int(Vector2(a.x, a.z).distance_to(Vector2(Game.active_char.global_position.x, Game.active_char.global_position.z)))

# ------------------------------------------------------------------ cars
func enter_car(p, car) -> void:
	if not car.can_enter():
		return
	if not car.owned and not car.mission_car:
		Game.crime("car_theft", car.global_position, 2 if car.is_police else 1, false)
		car.owned = true
		Game.notify("Hot-wired the %s." % car.model, 2.5)
	if p.carrying:
		return
	p.in_car = car
	p.visible = false
	p.collision_layer = 0
	p.collision_mask = 0
	p.velocity = Vector3.ZERO
	car.driver = "player"
	car.ai_mode = "parked"
	car.siren_on = false
	Game.vehicle = car
	Game.cam.target = car
	Game.radio.set_in_car(true)
	Game.hud.set_prompt("")
	if Game.mission and Game.mission.has_method("on_enter_car"):
		Game.mission.on_enter_car(car)

func exit_car() -> void:
	var car = Game.vehicle
	var p = Game.active_char
	if car == null or p == null:
		return
	car.driver = ""
	Game.vehicle = null
	p.in_car = null
	p.visible = true
	p.collision_layer = 2
	p.collision_mask = 1 | 2 | 4
	var side: Vector3 = -car.global_transform.basis.x * 1.8
	p.global_position = car.global_position + side + Vector3(0, 0.2, 0)
	p.rotation.y = car.rotation.y
	Game.cam.target = p
	Game.radio.set_in_car(false)
	if Game.mission and Game.mission.has_method("on_exit_car"):
		Game.mission.on_exit_car(car)

func crush_car(car) -> void:
	exit_car()
	Game.active_char.global_position = world.points["crusher"] + Vector3(6, 0.2, 4)
	car.crushed = true
	car.global_position = world.points["crusher"] + Vector3(0, 0.4, 0)
	car.collision_layer = 0
	var tw = create_tween()
	tw.tween_property(car.body_root, "scale", Vector3(1.0, 0.22, 0.75), 2.0).set_trans(Tween.TRANS_BOUNCE)
	for i in 5:
		get_tree().create_timer(i * 0.4).timeout.connect(func(): Game.sfx.play_at(Game.sfx.punch, car.global_position, 10.0, 0.4))
	if car.trunk > 0:
		Game.flags["bodies_disposed"] = Game.flags.get("bodies_disposed", 0) + car.trunk
	Game.notify("Crushed into a cube. That car never existed.")
	if Game.mission and Game.mission.has_method("on_car_crushed"):
		Game.mission.on_car_crushed(car)

# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	_update_time()
	_fade_marker()
	for sp in get_tree().get_nodes_in_group("spin"):
		sp.rotation.y += delta * 2.2
	var p = Game.active_char
	if p == null:
		return
	if Game.vehicle and is_instance_valid(Game.vehicle):
		p.global_position = Game.vehicle.global_position
		var lines = []
		if not Game.input_locked():
			if world.points.has("crusher") and Game.vehicle.global_position.distance_to(world.points["crusher"]) < 6.0 and abs(Game.vehicle.speed) < 3.0:
				lines.append("[E] Crush the %s" % Game.vehicle.model)
				if Input.is_action_just_pressed("interact"):
					crush_car(Game.vehicle)
					return
			lines.append("[F] Get out")
			if Input.is_action_just_pressed("enter_car") and abs(Game.vehicle.speed) < 9.0:
				exit_car()
		hud.set_prompt("\n".join(lines) if not Game.input_locked() else "")
	if Game.checkpoint == "freeroam" and not Game.input_locked():
		for pair in [["char_johnny", "Johnny"], ["char_bobby", "Bobby"], ["char_frankie", "Frankie"]]:
			if Input.is_action_just_pressed(pair[0]):
				switch_to(pair[1])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and hud.title_screen == null and hud._choice_count == 0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# the click that grabs the mouse must not also throw a punch or fire
		Game.last_unlock_ms = Time.get_ticks_msec()
		get_viewport().set_input_as_handled()

func set_active(p) -> void:
	if Game.active_char:
		Game.active_char.active = false
	Game.active_char = p
	p.active = true
	Game.cam.target = p
	Game.cam.yaw = p.rotation.y
	hud.update_weapon()

func switch_to(n: String) -> void:
	if not Game.characters.has(n) or Game.active_char == Game.characters[n]:
		return
	if Game.vehicle:
		Game.notify("Park the car first.")
		return
	if Game.police.heat > 0:
		Game.notify("Can't switch with the cops on you.")
		return
	var old = Game.active_char
	old.visual.pose = "normal"
	set_active(Game.characters[n])
	if Game.mission and Game.mission.has_method("on_switch"):
		Game.mission.on_switch(old, Game.active_char)
	Game.notify("Now playing as %s." % n, 2.0)

# ------------------------------------------------------------------ failure states
func player_down(kind: String, why := "") -> void:
	if _down:
		return
	_down = true
	Game.ui_lock += 1
	if Game.vehicle:
		exit_car()
	var sub = why
	if sub == "":
		sub = "Should've kept your head down." if kind == "whacked" else "You'll be out by Christmas. Maybe."
	hud.big_message("WHACKED" if kind == "whacked" else "BUSTED", sub, Color(0.85, 0.12, 0.08) if kind == "whacked" else Color(0.35, 0.55, 1.0))
	hud.fade_to(0.6, 1.5)
	await get_tree().create_timer(3.5).timeout
	hud.big_message("")
	if Game.checkpoint == "heist":
		Game.ui_lock = 0
		get_tree().reload_current_scene()
		return
	var p = Game.active_char
	Game.police.reset()
	if kind == "busted":
		var lost = Game.dirty()
		Game.money[Game.cur_name()]["dirty"] = 0
		p.weapons = [{"key": "fists", "ammo": 0, "reserve": 0}]
		p.weapon_idx = 0
		p.revive(Vector3(70, 0.2, -23.5))
		Game.meter_add("fed", 5)
		Game.notify("Released from the 62nd Precinct. They kept your guns and $%s in dirty cash." % Game.fmt_money(lost), 6.0)
	else:
		var fee: int = min(200, Game.dirty() + Game.clean())
		if fee > 0:
			Game.spend(fee)
		p.revive(Vector3(60, 0.2, -36.5))
		Game.notify("Patched up by a doctor who doesn't ask questions. That cost $%s." % fee, 6.0)
	Game.cam.snap()
	hud.update_weapon()
	hud.fade_to(0.0, 1.0)
	Game.ui_lock -= 1
	_down = false

# ------------------------------------------------------------------ autotest (headless smoke test)
func _run_autotest() -> void:
	await get_tree().create_timer(1.0).timeout
	print("AUTOTEST: checkpoint=", Game.checkpoint, " chars=", Game.characters.keys())
	if shot_dir != "":
		await _shot("01_start")
	var p = Game.active_char
	if p == null:
		await get_tree().create_timer(3.0).timeout
		p = Game.active_char
	print("AUTOTEST: active=", p.char_name if p else "none", " npcs=", get_tree().get_nodes_in_group("npc").size(), " cars=", get_tree().get_nodes_in_group("car").size())
	# skip any cutscene
	while Game.cutscene.playing:
		Game.cutscene._skip = true
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	if shot_dir != "":
		await _shot("02_gameplay")
	p = Game.active_char
	# fire a loud gun near people and see if somebody runs for a phone
	if p.weapons.size() > 1:
		p.weapon_idx = 1
		p.shoot()
	await get_tree().create_timer(0.6).timeout
	var reporting = 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.state == n.REPORT:
			reporting += 1
	print("AUTOTEST: npcs running to report after gunshot = ", reporting)
	await get_tree().create_timer(8.0).timeout
	print("AUTOTEST: heat after reports = ", Game.police.heat, " police cars=", get_tree().get_nodes_in_group("police_car").size())
	if shot_dir != "":
		await _shot("03_after_shot")
	# hop in the nearest car and drive
	var car = null
	var bd = 1e9
	for c in get_tree().get_nodes_in_group("car"):
		var d: float = c.global_position.distance_to(p.global_position)
		if d < bd and c.can_enter():
			bd = d
			car = c
	if car:
		p.global_position = car.global_position - car.global_transform.basis.x * 2.0
		enter_car(p, car)
		Game.radio.dial = 101.5
		for i in 120:
			Input.action_press("move_forward")
			await get_tree().physics_frame
		Input.action_release("move_forward")
		print("AUTOTEST: drove car ", car.model, " speed=", car.speed, " radio stations ready=", Game.radio.ready_count)
		if shot_dir != "":
			await _shot("04_driving")
		exit_car()
	await get_tree().create_timer(12.0).timeout
	print("AUTOTEST: radio ready=", Game.radio.ready_count, " heat=", Game.police.heat)
	if Game.mission and Game.mission.has_method("autotest"):
		await Game.mission.autotest()
	print("AUTOTEST: done")
	get_tree().quit()

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	if img:
		img.save_png("%s/%s_%s.png" % [shot_dir, Game.checkpoint, n])
		print("AUTOTEST: saved shot ", n)

## Quick screenshots from a few fixed spots (used to check the look without playing).
func _run_snaps() -> void:
	god_mode = true
	for i in 3:
		await get_tree().process_frame
	while Game.cutscene.playing:
		Game.cutscene._skip = true
		await get_tree().process_frame
	var p = Game.active_char
	var spots := []
	if Game.checkpoint == "freeroam":
		spots = [
			["crescent_ave", Vector3(8, 0.2, 33), 0.9, -0.12],
			["lounge_inside", Vector3(-11.5, 0.2, 18.5), 0.6, -0.15],
			["pizzeria", Vector3(1.5, 0.2, 18.5), 0.2, -0.1],
			["jeweler", Vector3(13.5, 0.2, 18), 0.0, -0.1],
			["el_train", Vector3(78, 0.2, 30), -1.2, 0.05],
			["sal_table", Vector3(-55, 0.2, -27), PI + 0.35, -0.1],
			["bayview_ave", Vector3(-28, 0.2, 153), 0.5, -0.05],
			["pier9", Vector3(-160, 0.2, -95), PI - 0.6, -0.05],
			["bayridge_st", Vector3(-80, 0.2, 92), -1.25, -0.02],
			["westside_st", Vector3(-165, 0.2, 32), -1.25, -0.02],
		]
	else:
		spots = [["terminal", Vector3(200, 0.2, 4), 0.0, -0.05], ["inside_terminal", Vector3(196, 0.2, -18), 0.4, -0.1]]
	for s in spots:
		p.global_position = s[1]
		p.rotation.y = s[2]
		Game.cam.yaw = s[2]
		Game.cam.pitch = s[3]
		Game.cam.snap()
		for i in 4:
			await get_tree().process_frame
		await _shot(s[0])
	if Game.checkpoint == "freeroam":
		# Johnny turned toward the camera, then the same street at night
		p.global_position = Vector3(3, 0.2, 30)
		p.rotation.y = 0.9 + PI
		Game.cam.yaw = 0.9
		Game.cam.pitch = -0.05
		Game.cam.snap()
		for i in 4:
			await get_tree().process_frame
		await _shot("johnny_face")
		Game.time_hours = 22.0
		_update_time()
		p.global_position = Vector3(10, 0.2, 31)
		p.rotation.y = 0.5
		Game.cam.yaw = 0.5
		Game.cam.pitch = -0.08
		Game.cam.snap()
		for i in 30:
			await get_tree().process_frame
		await _shot("crescent_night")
		var pm = get_tree().get_first_node_in_group("pause_menu")
		if pm:
			pm.open("map")
			for i in 4:
				await get_tree().process_frame
			await _shot("pause_map")
			pm.open("settings")
			for i in 4:
				await get_tree().process_frame
			await _shot("pause_settings")
	get_tree().quit()
