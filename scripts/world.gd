extends NavigationRegion3D
## Builds the playable map from primitives: a Brooklyn neighborhood grid, the three enterable
## shops, Johnny's house, a scrapyard, the waterfront, an elevated train and the Queens
## International Airport cargo area. Also owns the road graph the AI drivers use.

const Interactable = preload("res://scripts/interactable.gd")
const BUILDING_SHADER = preload("res://scripts/building.gdshader")

const STREETS_X := [-210.0, -150.0, -90.0, -30.0, 30.0, 90.0]
const STREETS_Z := [-90.0, -30.0, 30.0, 90.0, 150.0, 210.0]
const BLOCKS := [-60.0, 0.0, 60.0]               # the original Crescent Ave core
const BLOCKS_X := [-180.0, -120.0, -60.0, 0.0, 60.0]
const BLOCKS_Z := [-60.0, 0.0, 60.0, 120.0, 180.0]
const NAMES_X := {-210.0: "Marlowe St", -150.0: "Corwin St", -90.0: "Dorsey St", -30.0: "Flood St", 30.0: "Garrity St", 90.0: "Halloran St", 130.0: "Cargo Plaza Blvd"}
const NAMES_Z := {-90.0: "Shore Rd", -30.0: "Pike Ave", 30.0: "Crescent Ave", 90.0: "Kingsland Ave", 150.0: "Bayview Ave", 210.0: "Linden Pkwy"}
const WORLD_MIN := Vector2(-248.0, -111.2)
const WORLD_MAX := Vector2(309.0, 249.0)
const FACADES = {
	"brick_red": [0.8, [Color(1, 1, 1), Color(0.9, 0.85, 0.85), Color(1.05, 0.95, 0.9), Color(0.8, 0.75, 0.75)]],
	"brick_brown": [0.8, [Color(1, 1, 1), Color(0.85, 0.85, 0.85), Color(1.1, 1.05, 1.0)]],
	"brick_tan": [0.8, [Color(1, 1, 1), Color(0.9, 0.88, 0.85)]],
	"brownstone": [2.4, [Color(1, 1, 1), Color(0.85, 0.82, 0.8), Color(1.1, 1.0, 0.95)]],
	"limestone": [2.4, [Color(1, 1, 1), Color(0.9, 0.9, 0.88)]],
	"siding": [2.4, [Color(0.95, 0.95, 0.92), Color(0.78, 0.86, 0.78), Color(0.92, 0.86, 0.72), Color(0.75, 0.82, 0.9), Color(0.9, 0.8, 0.78), Color(0.7, 0.7, 0.68)]],
}

var rng = RandomNumberGenerator.new()
var rowhouse_mats = []
var siding_mats = []
var shingle_mat: StandardMaterial3D
var gate_mat: StandardMaterial3D
var building_mats: Array[ShaderMaterial] = []
var street_lights: Array[Light3D] = []
var night_emissives: Array[StandardMaterial3D] = []
var sidewalk_points: Array[Vector3] = []
var points = {}        # named positions used by missions
var nodes = {}         # named nodes used by missions
var astar = AStar3D.new()
var road_ids = {}      # Vector2 -> id
var map_buildings: Array = []   # Rect2 footprints (x, z) for the minimap
var map_sidewalks: Array = []
var map_icons: Array = []       # [Vector3, letter, Color]
var steel_mat: StandardMaterial3D

func build() -> void:
	rng.seed = 1967
	navigation_mesh = NavigationMesh.new()
	navigation_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navigation_mesh.agent_radius = 0.45
	navigation_mesh.agent_height = 1.8
	navigation_mesh.agent_max_climb = 0.3
	navigation_mesh.cell_size = 0.25
	navigation_mesh.cell_height = 0.25
	navigation_mesh.filter_baking_aabb = AABB(Vector3(-250, -2, -114), Vector3(560, 12, 366))
	_make_facades()
	_ground()
	_streets()
	block_reserved[Vector2(-180, -60)] = "skip"
	_blocks()
	_act1_sites()
	_waterfront()
	_el_train()
	_shops()
	_johnny_house()
	_scrapyard()
	_church()
	_airport()
	_street_furniture()
	_build_roads()
	bake_navigation_mesh(false)

# ======================================================================== materials
var facade_mats = {}     # facade name -> Array[ShaderMaterial] (tints, ground floor styles)
var storefront_mats: Array = []
var brownstone_mats: Array = []
var sidewalk_mat: StandardMaterial3D

func _facade(name: String, tint: Color, storefront: bool, ground: float, floor_h: float, frame: Color, seed_v: float, ww := -1.0) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = BUILDING_SHADER
	m.set_shader_parameter("albedo_tex", load("res://textures/%s_albedo.png" % name))
	m.set_shader_parameter("nrm_tex", load("res://textures/%s_nrm.png" % name))
	m.set_shader_parameter("tex_size", FACADES[name][0])
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("storefront", 1.0 if storefront else 0.0)
	m.set_shader_parameter("ground_floor", ground)
	m.set_shader_parameter("floor_h", floor_h)
	m.set_shader_parameter("frame", frame)
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("trim", Color(0.7, 0.66, 0.58) if name != "brownstone" else Color(0.42, 0.3, 0.23))
	m.set_shader_parameter("win_w", ww if ww > 0.0 else (2.4 if name != "brownstone" else 2.2))
	return m

func _make_facades() -> void:
	var frames = [Color(0.88, 0.87, 0.82), Color(0.2, 0.3, 0.22), Color(0.15, 0.13, 0.12), Color(0.55, 0.15, 0.1)]
	var k = 0
	for name in ["brick_red", "brick_brown", "brick_tan", "limestone"]:
		facade_mats[name] = []
		for tint in FACADES[name][1]:
			var fm = _facade(name, tint, false, 4.6, 3.2, frames[k % frames.size()], k * 3.7)
			facade_mats[name].append(fm)
			building_mats.append(fm)
			storefront_mats.append(_facade(name, tint, true, 4.6, 3.2, frames[(k + 1) % frames.size()], k * 5.1))
			building_mats.append(storefront_mats[-1])
			k += 1
	for tint in FACADES["brownstone"][1]:
		var bm = _facade("brownstone", tint, false, 1.9, 3.3, frames[k % 3], k * 2.3)
		brownstone_mats.append(bm)
		building_mats.append(bm)
		k += 1
	sidewalk_mat = _tex_mat("sidewalk", 1.0 / 3.0, true)
	# v0.4: low-rise Brooklyn housing stock
	for name in ["brick_red", "brick_brown", "brick_tan"]:
		for tint in FACADES[name][1]:
			var rm = _facade(name, tint, false, 1.1, 3.0, frames[k % frames.size()], k * 1.9, rng.randf_range(1.9, 2.3))
			rowhouse_mats.append(rm)
			building_mats.append(rm)
			k += 1
	for tint in FACADES["siding"][1]:
		var sm = _facade("siding", tint, false, 1.0, 3.0, [Color(0.95, 0.95, 0.92), Color(0.2, 0.3, 0.22), Color(0.45, 0.12, 0.1)][k % 3], k * 2.7, 2.6)
		sm.set_shader_parameter("trim", Color(0.92, 0.92, 0.9))
		siding_mats.append(sm)
		building_mats.append(sm)
		k += 1
	shingle_mat = _tex_mat("shingle", 0.5, true)
	gate_mat = _tex_mat("gate", 0.5, true)

## Textured StandardMaterial. world_uv: triplanar world-space mapping (for boxes).
func _tex_mat(name: String, uv_scale: float, world_uv: bool) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/%s_albedo.png" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/%s_nrm.png" % name)
	m.normal_scale = 0.8
	m.roughness_texture = m.normal_texture
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	m.roughness = 1.0
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	if world_uv:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# ======================================================================== helpers
func box(size: Vector3, pos: Vector3, color, collide := true, parent: Node3D = null, rot_y := 0.0, emission := 0.0) -> Node3D:
	var p: Node3D = parent if parent else self
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	if color is Material:
		mi.material_override = color
	else:
		mi.material_override = Game.mat(color, emission)
	if collide:
		var sb = StaticBody3D.new()
		sb.position = pos
		sb.rotation.y = rot_y
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.add_child(mi)
		p.add_child(sb)
		return sb
	mi.position = pos
	mi.rotation.y = rot_y
	p.add_child(mi)
	return mi

func cyl(radius: float, height: float, pos: Vector3, color, collide := false, parent: Node3D = null, sides := 12, top_r := -1.0) -> Node3D:
	var p: Node3D = parent if parent else self
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = radius if top_r < 0.0 else top_r
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = color if color is Material else Game.mat(color)
	if collide:
		var sb = StaticBody3D.new()
		sb.position = pos
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs = CollisionShape3D.new()
		var sh = CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		sb.add_child(cs)
		sb.add_child(mi)
		p.add_child(sb)
		return sb
	mi.position = pos
	p.add_child(mi)
	return mi

func label(text: String, pos: Vector3, color: Color, size := 96, rot_y := 0.0, parent: Node3D = null) -> Label3D:
	var l = Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.modulate = color
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = 18
	l.outline_modulate = Color(0, 0, 0, 0.8)
	(parent if parent else self).add_child(l)
	return l

func light(pos: Vector3, color: Color, energy := 1.5, rng_m := 12.0, parent: Node3D = null) -> OmniLight3D:
	var l = OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.2
	(parent if parent else self).add_child(l)
	return l

func building(x0: float, x1: float, z0: float, z1: float, h: float, mat_i := -1, face := 0, style := "tenement") -> void:
	if style == "rowhouse":
		_rowhouse(x0, x1, z0, z1, face)
		return
	if style == "frame":
		_frame_house(x0, x1, z0, z1, face)
		return
	var m: ShaderMaterial
	if mat_i >= 0:
		m = building_mats[mat_i % building_mats.size()]
	elif style == "brownstone":
		m = brownstone_mats[rng.randi() % brownstone_mats.size()]
	elif style == "commercial":
		m = storefront_mats[rng.randi() % storefront_mats.size()]
	else:
		var names = ["brick_red", "brick_red", "brick_brown", "brick_tan"]
		var list: Array = facade_mats[names[rng.randi() % names.size()]]
		m = list[rng.randi() % list.size()] if rng.randf() < 0.7 else storefront_mats[rng.randi() % storefront_mats.size()]
	var size = Vector3(x1 - x0, h, z1 - z0)
	box(size, Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), m)
	map_buildings.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	_roof_clutter(x0, x1, z0, z1, h + 0.6)
	var cx = (x0 + x1) * 0.5
	var cz = (z0 + z1) * 0.5
	var corn_c = Color(0.3, 0.27, 0.25) if style != "brownstone" else Color(0.26, 0.19, 0.15)
	# roof cornice with brackets on the street face
	box(Vector3(size.x + 0.5, 0.5, size.z + 0.5), Vector3(cx, h + 0.25, cz), corn_c, false)
	box(Vector3(size.x + 0.7, 0.15, size.z + 0.7), Vector3(cx, h + 0.55, cz), corn_c.darkened(0.2), false)
	if face != 0:
		var zf = z1 if face > 0 else z0
		var n = int(size.x / 1.2)
		for k in n:
			box(Vector3(0.18, 0.45, 0.35), Vector3(x0 + 0.6 + k * (size.x - 1.2) / max(n - 1, 1), h - 0.15, zf + face * 0.2), corn_c, false)
		if style == "brownstone":
			_stoop(cx + rng.randf_range(-1.0, 1.0) * 0.0 + (size.x * 0.25 if rng.randf() < 0.5 else -size.x * 0.25), zf, face)
		elif style == "commercial" or m in storefront_mats:
			if rng.randf() < 0.65:
				_awning(x0, x1, zf, face)
			_shop_sign(x0, x1, zf, face)
	if style != "brownstone":
		box(Vector3(size.x + 0.25, 0.25, size.z + 0.25), Vector3(cx, 4.6, cz), Color(0.33, 0.29, 0.26), false)
	if face != 0 and h > 9.0 and size.x >= 7.0 and rng.randf() < 0.55:
		_fire_escape((x0 + x1) * 0.5 + rng.randf_range(-1.0, 1.0), z1 if face > 0 else z0, face, h)
	if h > 12.0 and rng.randf() < 0.35:
		_water_tower(Vector3(rng.randf_range(x0 + 2.0, x1 - 2.0), h + 0.4, rng.randf_range(z0 + 2.0, z1 - 2.0)))

## Brownstone stoop: stone steps up to a raised parlor door, with iron railings.
func _stoop(cx: float, zf: float, face: int) -> void:
	var stone = Color(0.36, 0.26, 0.2)
	var iron = Color(0.06, 0.06, 0.06)
	var steps = 7
	for i in steps:
		var depth = (steps - i) * 0.32
		box(Vector3(2.0, 0.22, depth), Vector3(cx, 0.11 + i * 0.22, zf + face * depth * 0.5), stone, i == 0)
	var top = steps * 0.22
	# door with transom and surround
	box(Vector3(2.0, 3.2, 0.25), Vector3(cx, top + 1.6, zf + face * 0.12), stone.lightened(0.1), false)
	box(Vector3(1.2, 2.4, 0.1), Vector3(cx, top + 1.2, zf + face * 0.26), Color(0.22, 0.12, 0.07), false)
	box(Vector3(1.2, 0.45, 0.08), Vector3(cx, top + 2.7, zf + face * 0.26), Color(0.9, 0.75, 0.45), false, null, 0.0, 0.6)
	for sd in [-1.0, 1.0]:
		var rail = box(Vector3(0.05, 0.05, steps * 0.34), Vector3(cx + sd * 1.0, top * 0.5 + 0.95, zf + face * steps * 0.17), iron, false)
		rail.rotation.x = -atan2(top, steps * 0.32) * face
		for k in 4:
			box(Vector3(0.03, 0.9, 0.03), Vector3(cx + sd * 1.0, (steps - k * 2) * 0.22 * 0.5 + 0.5, zf + face * (0.3 + k * 0.6)), iron, false)
		box(Vector3(0.12, 1.1, 0.12), Vector3(cx + sd * 1.0, 0.55, zf + face * steps * 0.32), iron, false)
	# areaway fence in front of the garden level
	box(Vector3(0.04, 0.9, 0.04), Vector3(cx + 2.6, 0.45, zf + face * 1.6), iron, false)
	box(Vector3(3.0, 0.04, 0.04), Vector3(cx + 2.6 - 1.4 * 0.0, 0.9, zf + face * 1.6), iron, false)

## Striped canvas awning over a storefront.
func _awning(x0: float, x1: float, zf: float, face: int) -> void:
	var cols = [[Color(0.55, 0.1, 0.1), Color(0.85, 0.82, 0.75)], [Color(0.1, 0.3, 0.18), Color(0.85, 0.82, 0.75)], [Color(0.12, 0.18, 0.4), Color(0.8, 0.78, 0.7)], [Color(0.6, 0.4, 0.1), Color(0.3, 0.15, 0.08)]]
	var c = cols[rng.randi() % cols.size()]
	var w = x1 - x0 - 1.0
	var n = int(w / 0.5)
	for k in n:
		var a = box(Vector3(w / n, 0.05, 1.6), Vector3(x0 + 0.5 + (k + 0.5) * w / n, 3.6, zf + face * 0.75), c[k % 2], false)
		a.rotation.x = 0.35 * face
	box(Vector3(w, 0.3, 0.04), Vector3((x0 + x1) * 0.5, 3.2, zf + face * 1.52), c[0], false)

## Classic New York zig-zag fire escape bolted to a street-facing wall.
func _fire_escape(cx: float, zf: float, face: int, h: float) -> void:
	if steel_mat == null:
		steel_mat = Game.mat(Color(0.1, 0.1, 0.11), 0.0, 0.6, 0.6)
	var d := 0.62 * face
	var y := 4.9
	var flip := 1.0
	while y < h - 1.5:
		box(Vector3(3.4, 0.07, 1.25), Vector3(cx, y, zf + d), steel_mat, false)
		box(Vector3(3.4, 0.05, 0.05), Vector3(cx, y + 0.95, zf + d * 2.0), steel_mat, false)
		box(Vector3(3.4, 0.05, 0.05), Vector3(cx, y + 0.5, zf + d * 2.0), steel_mat, false)
		for sx in [-1.65, 1.65]:
			box(Vector3(0.05, 0.95, 1.25), Vector3(cx + sx, y + 0.48, zf + d), steel_mat, false)
		for k in 5:
			box(Vector3(0.03, 0.95, 0.03), Vector3(cx - 1.2 + k * 0.6, y + 0.48, zf + d * 2.0), steel_mat, false)
		if y + 3.2 < h - 1.5:
			var st = box(Vector3(3.7, 0.06, 0.55), Vector3(cx, y + 1.6, zf + d * 1.25), steel_mat, false)
			st.rotation.z = atan2(3.2, 3.2) * flip
		flip = -flip
		y += 3.2
	# drop ladder
	box(Vector3(0.5, 2.6, 0.05), Vector3(cx + 1.3, 3.5, zf + d * 2.0), steel_mat, false)

func _water_tower(p: Vector3) -> void:
	var wood = Game.mat(Color(0.42, 0.3, 0.2), 0.0, 0.95)
	for lx in [-0.9, 0.9]:
		for lz in [-0.9, 0.9]:
			box(Vector3(0.12, 2.2, 0.12), p + Vector3(lx, 1.1, lz), Color(0.12, 0.12, 0.12), false)
	box(Vector3(2.2, 0.12, 2.2), p + Vector3(0, 2.2, 0), Color(0.15, 0.13, 0.12), false)
	cyl(1.35, 3.0, p + Vector3(0, 3.75, 0), wood, false, null, 14)
	for k in 3:
		cyl(1.38, 0.08, p + Vector3(0, 2.6 + k * 1.0, 0), Color(0.1, 0.1, 0.1), false, null, 14)
	cyl(1.45, 1.1, p + Vector3(0, 5.8, 0), Color(0.18, 0.17, 0.16), false, null, 14, 0.05)

func add_interact(pos: Vector3, prompt: String, action: Callable, radius := 2.2, condition := Callable()) -> Node3D:
	var it = Interactable.new()
	it.prompt = prompt
	it.action = action
	it.radius = radius
	it.condition = condition
	add_child(it)
	it.position = pos
	return it

func _rect_overlap(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.01).intersects(b)

# ======================================================================== ground & streets
## Nearest safe spot on a sidewalk (used when anything falls through the world).
func safe_point(p: Vector3) -> Vector3:
	var best = Vector3(0, 0.1, 30)
	var bd = INF
	for sp in sidewalk_points:
		var d = Vector2(sp.x, sp.z).distance_squared_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = sp
	if bd > 60.0 * 60.0:
		# out at the airport or the edges: drop straight back onto the ground where you were
		best = Vector3(p.x, 0.1, p.z).clamp(Vector3(-245, 0.1, -108), Vector3(305, 0.1, 246))
	return best + Vector3(0, 0.1, 0)

func _ground() -> void:
	# one big collider, visual tiles so lights work well in every renderer
	var sb = StaticBody3D.new()
	sb.collision_layer = 1
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = Vector3(560, 1, 366)
	cs.shape = sh
	sb.position = Vector3(30, -0.5, 69)
	sb.add_child(cs)
	add_child(sb)
	var asphalt = _tex_mat("asphalt", 5.0, false)
	road_mat = asphalt
	var tarmac = _tex_mat("concrete", 4.0, false)
	# invisible walls around the edge of the world so nothing falls off
	for wall in [[Vector3(-248, 5, 69), Vector3(1, 12, 370)], [Vector3(309, 5, 69), Vector3(1, 12, 370)],
			[Vector3(30, 5, 249), Vector3(560, 12, 1)], [Vector3(30, 5, -111.2), Vector3(560, 12, 1)]]:
		var wb = StaticBody3D.new()
		wb.collision_layer = 1
		var wc = CollisionShape3D.new()
		var ws = BoxShape3D.new()
		ws.size = wall[1]
		wc.shape = ws
		wb.position = wall[0]
		wb.add_child(wc)
		add_child(wb)
	var x = -250.0
	while x < 310.0:
		var z = -114.0
		while z < 250.0:
			var mi = MeshInstance3D.new()
			var pm = PlaneMesh.new()
			pm.size = Vector2(40, 40)
			mi.mesh = pm
			mi.material_override = tarmac if x >= 140.0 else asphalt
			mi.position = Vector3(x + 20, 0, z + 20)
			add_child(mi)
			z += 40.0
		x += 40.0

## Asphalt-style material: noise breaks up the albedo, and low-roughness patches read as
## wet spots that catch the street lights.
func _noise_mat(base: Color, var_amt: float, seed_i: int) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	var n = FastNoiseLite.new()
	n.seed = seed_i
	n.frequency = 0.06
	n.fractal_octaves = 4
	var tex = NoiseTexture2D.new()
	tex.noise = n
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	var g = Gradient.new()
	g.set_color(0, base.darkened(var_amt * 2.0))
	g.set_color(1, base.lightened(var_amt * 1.5))
	tex.color_ramp = g
	m.albedo_texture = tex
	m.roughness = 0.92
	m.metallic_specular = 0.35
	m.uv1_scale = Vector3(4, 4, 4)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _streets() -> void:
	var yellow = Game.mat(Color(0.85, 0.7, 0.2), 0.0, 0.7)
	var white = Game.mat(Color(0.8, 0.8, 0.78), 0.0, 0.7)
	for sx in STREETS_X:
		for off in [-0.15, 0.15]:
			box(Vector3(0.12, 0.02, 314), Vector3(sx + off, 0.01, 60), yellow, false)
	for sz in STREETS_Z:
		for off in [-0.15, 0.15]:
			box(Vector3(314, 0.02, 0.12), Vector3(-60, 0.01, sz + off), yellow, false)
	# boulevard to the airport
	for off in [-0.15, 0.15]:
		box(Vector3(0.12, 0.02, 220), Vector3(130 + off, 0.01, 8), yellow, false)
	box(Vector3(40, 0.02, 0.12), Vector3(117, 0.01, -30), yellow, false)
	box(Vector3(40, 0.02, 0.12), Vector3(117, 0.01, 30), yellow, false)
	box(Vector3(70, 0.02, 0.12), Vector3(172, 0.01, 10), white, false)
	# crosswalk stripes on Crescent Ave near the shops
	for i in 7:
		box(Vector3(0.6, 0.02, 10), Vector3(-26 + i * 1.2 - 3.6 + 3.6, 0.012, 30), white, false)

func sidewalk(x0: float, x1: float, z0: float, z1: float) -> void:
	map_sidewalks.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	box(Vector3(x1 - x0, 0.08, z1 - z0), Vector3((x0 + x1) * 0.5, 0.04, (z0 + z1) * 0.5), sidewalk_mat, false)
	# curb
	box(Vector3(x1 - x0, 0.1, 0.2), Vector3((x0 + x1) * 0.5, 0.05, z0 + 0.1), Color(0.6, 0.58, 0.55), false)
	box(Vector3(x1 - x0, 0.1, 0.2), Vector3((x0 + x1) * 0.5, 0.05, z1 - 0.1), Color(0.6, 0.58, 0.55), false)

func fill_lots(x0: float, x1: float, z0: float, z1: float, reserved: Array, hmin := 7.0, hmax := 17.0, style := "tenement") -> void:
	# two rows of narrow lots like New York row buildings
	var zm = (z0 + z1) * 0.5
	for row in [[z0, zm, -1], [zm, z1, 1]]:
		var x = x0
		while x < x1 - 0.5:
			var w: float = min(rng.randf_range(6.0, 8.0) if style in ["brownstone", "mixed_res", "bayridge"] else rng.randf_range(7.0, 12.0), x1 - x)
			if x1 - (x + w) < 4.0:
				w = x1 - x
			var r = Rect2(x, row[0], w, row[1] - row[0])
			var blocked = false
			for rr in reserved:
				if _rect_overlap(r, rr):
					blocked = true
			if not blocked:
				var st = _lot_style(style)
				var hh = snappedf(rng.randf_range(hmin, hmax), 3.2) + 1.0
				if st == "brownstone":
					hh = 1.9 + 3.3 * rng.randi_range(3, 4) + 0.3
				building(x, x + w, row[0], row[1], hh, -1, row[2], st)
				if st in ["tenement", "commercial"] and hh > 11.0 and rng.randf() < 0.6:
					if x <= x0 + 0.01:
						_ghost_sign(x, row[0], row[1], hh, -1)
					elif x + w >= x1 - 0.01:
						_ghost_sign(x + w, row[0], row[1], hh, 1)
			x += w

## One row of lots facing a single street (face -1 = toward -z, +1 = toward +z).
func _row(x0: float, x1: float, z0: float, z1: float, face: int, reserved: Array, style: String, hmin: float, hmax: float) -> void:
	var x = x0
	while x < x1 - 0.5:
		var w: float = min(rng.randf_range(6.0, 10.0), x1 - x)
		if x1 - (x + w) < 4.0:
			w = x1 - x
		var r = Rect2(x, z0, w, z1 - z0)
		var blocked = false
		for rr in reserved:
			if _rect_overlap(r, rr):
				blocked = true
		if not blocked:
			building(x, x + w, z0, z1, snappedf(rng.randf_range(hmin, hmax), 3.2) + 1.0, -1, face, style)
		x += w

var block_reserved = {}   # Vector2(block) -> Array[Rect2] or "skip", filled by mission locations

func _blocks() -> void:
	for bx in BLOCKS:
		for bz in BLOCKS:
			sidewalk(bx - 23, bx + 23, bz - 23, bz + 23)
			for i in 10:
				var t = i / 10.0
				sidewalk_points.append(Vector3(bx - 21.5, 0, bz - 21 + t * 42))
				sidewalk_points.append(Vector3(bx + 21.5, 0, bz - 21 + t * 42))
				sidewalk_points.append(Vector3(bx - 21 + t * 42, 0, bz - 21.5))
				sidewalk_points.append(Vector3(bx - 21 + t * 42, 0, bz + 21.5))
			var reserved = []
			if bx == 0.0 and bz == 0.0:
				reserved.append(Rect2(-20, 6, 40, 14))
			if bx == 0.0 and bz == 60.0:
				reserved.append(Rect2(-5, 40, 10, 14))
			if bx == -60.0 and bz == -60.0:
				continue  # scrapyard
			if bx == 60.0 and bz == -60.0:
				reserved.append(Rect2(45, -78, 30, 36))
			fill_lots(bx - 20, bx + 20, bz - 20, bz + 20, reserved, 7.0, 17.0, "mixed_city")
	# the new neighborhoods: brownstone rows to the west and south, Bayview Ave shopping strip
	for bx in BLOCKS_X:
		for bz in BLOCKS_Z:
			if bx in BLOCKS and bz in BLOCKS:
				continue
			sidewalk(bx - 23, bx + 23, bz - 23, bz + 23)
			for i in 6:
				var t = i / 6.0
				sidewalk_points.append(Vector3(bx - 21.5, 0, bz - 21 + t * 42))
				sidewalk_points.append(Vector3(bx + 21.5, 0, bz - 21 + t * 42))
			var reserved = block_reserved.get(Vector2(bx, bz), [])
			if reserved is String:
				continue
			if bz == 120.0 or bz == 180.0:
				# north half of the 120 row and south half of the 180 row face Bayview Ave (z=150): shops
				var zm = bz
				if bz == 120.0:
					fill_lots(bx - 20, bx + 20, bz - 20, zm, reserved, 10, 16, "bayridge")
					_row(bx - 20, bx + 20, zm, bz + 20, 1, reserved, "commercial", 7, 14)
				else:
					_row(bx - 20, bx + 20, bz - 20, zm, -1, reserved, "commercial", 7, 14)
					fill_lots(bx - 20, bx + 20, zm, bz + 20, reserved, 10, 16, "bayridge")
			else:
				fill_lots(bx - 20, bx + 20, bz - 20, bz + 20, reserved, 10, 16, "mixed_res" if bx <= -120.0 else "mixed_city")
	# outer edge rows
	sidewalk(-243, -217, -97, 217)
	fill_lots(-245, -220, -97, 215, [], 9, 22)
	sidewalk(-217, 97, 217, 243)
	fill_lots(-217, 97, 220, 245, [], 9, 22)
	for seg in [[-97.0, -37.0], [-23.0, 23.0], [37.0, 97.0], [103.0, 143.0], [157.0, 203.0]]:
		sidewalk(97, 123, seg[0], seg[1])
		fill_lots(100, 121, seg[0] + 3, seg[1] - 3, [], 9, 20)
	# distant Manhattan skyline across the water
	var sky_rng = RandomNumberGenerator.new()
	sky_rng.seed = 7
	for i in 40:
		var w = sky_rng.randf_range(14, 30)
		var h = sky_rng.randf_range(40, 160) * (1.6 if i % 9 == 0 else 1.0)
		var bxp = -320.0 + i * 17.0 + sky_rng.randf_range(-4, 4)
		var bzp = -420.0 - sky_rng.randf_range(0, 120)
		var m: ShaderMaterial = building_mats[i % building_mats.size()]
		box(Vector3(w, h, w), Vector3(bxp, h * 0.5 - 2, bzp), m, false)

func _waterfront() -> void:
	sidewalk(-245, 137, -110, -97)
	# railing
	box(Vector3(382, 1.1, 0.15), Vector3(-54, 0.55, -110.2), Color(0.25, 0.3, 0.28))
	for i in 39:
		box(Vector3(0.12, 1.1, 0.12), Vector3(-244 + i * 10, 0.55, -110.2), Color(0.2, 0.25, 0.22), false)
	var water = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(1200, 700)
	water.mesh = pm
	var wm = StandardMaterial3D.new()
	wm.albedo_color = Color(0.05, 0.1, 0.13)
	wm.metallic = 0.6
	wm.roughness = 0.08
	water.material_override = wm
	water.position = Vector3(0, -1.2, -460)
	add_child(water)
	# sea wall face
	box(Vector3(382, 1.4, 0.6), Vector3(-54, -0.6, -112.3), Color(0.35, 0.33, 0.3), false)
	points["river"] = Vector3(0, 0, -108.5)
	label("EAST RIVER", Vector3(0, 0.2, -130), Color(0.7, 0.8, 0.9, 0.4), 400, 0)

func _el_train() -> void:
	var steel = Color(0.22, 0.25, 0.22)
	var z = -95.0
	while z <= 95.0:
		box(Vector3(0.6, 7.5, 0.6), Vector3(84.6, 3.75, z), steel)
		box(Vector3(0.6, 7.5, 0.6), Vector3(95.4, 3.75, z), steel)
		box(Vector3(11.4, 0.5, 0.5), Vector3(90, 7.3, z), steel, false)
		z += 19.0
	box(Vector3(12, 0.7, 196), Vector3(90, 7.9, 0), Color(0.18, 0.2, 0.18), false)
	box(Vector3(0.3, 1.0, 196), Vector3(84.2, 8.7, 0), steel, false)
	box(Vector3(0.3, 1.0, 196), Vector3(95.8, 8.7, 0), steel, false)
	# a parked train set on the El
	for i in 4:
		box(Vector3(3.0, 3.4, 15.0), Vector3(87.5, 10.0, -40 + i * 15.6), Color(0.45, 0.47, 0.5), false)
		box(Vector3(3.05, 0.6, 15.0), Vector3(87.5, 10.9, -40 + i * 15.6), Color(0.85, 0.75, 0.4), false, null, 0.0, 0.8)

# ======================================================================== shops
## Builds an enterable storefront facing +Z. Returns the interior root.
func shop(x0: float, x1: float, zf: float, depth: float, h: float, name_text: String, sign_color: Color, floor_color: Color, wall_color: Color, door_w := 2.2, floor_tex := "", wall_tex := "", wall_uv := 0.5) -> Node3D:
	var root = Node3D.new()
	root.name = name_text.replace(" ", "").replace("'", "")
	add_child(root)
	var zb = zf - depth
	var cx = (x0 + x1) * 0.5
	var wall = Game.mat(wall_color)
	if wall_tex != "":
		wall = _tex_mat(wall_tex, wall_uv, true)
		wall.albedo_color = wall_color.lerp(Color.WHITE, 0.6)
	var brick: ShaderMaterial = building_mats[2]
	var t = 0.3
	# the interior floor sits just above the block's sidewalk slab (which runs under every shop)
	var fmat = floor_color
	if floor_tex != "":
		fmat = _tex_mat(floor_tex, 0.4, true)
	box(Vector3(x1 - x0 - 0.1, 0.04, depth - 0.1), Vector3(cx, 0.1, zf - depth * 0.5), fmat, false, root)
	box(Vector3(x1 - x0, h, t), Vector3(cx, h * 0.5, zb + t * 0.5), wall, true, root)
	box(Vector3(t, h, depth), Vector3(x0 + t * 0.5, h * 0.5, zf - depth * 0.5), wall, true, root)
	box(Vector3(t, h, depth), Vector3(x1 - t * 0.5, h * 0.5, zf - depth * 0.5), wall, true, root)
	# front wall with a door and shop windows
	var dl = cx - door_w * 0.5
	var dr = cx + door_w * 0.5
	var glass = Game.mat(Color(0.6, 0.75, 0.8, 0.22), 0.0, 0.05)
	for seg in [[x0, dl], [dr, x1]]:
		var w: float = seg[1] - seg[0]
		var mx: float = (seg[0] + seg[1]) * 0.5
		box(Vector3(w, 0.9, t), Vector3(mx, 0.45, zf - t * 0.5), wall_color.darkened(0.2), true, root)
		box(Vector3(w, 2.3, 0.08), Vector3(mx, 2.05, zf - t * 0.5), glass, true, root)
		box(Vector3(w, h - 3.2, t), Vector3(mx, 3.2 + (h - 3.2) * 0.5, zf - t * 0.5), wall_color.darkened(0.2), true, root)
	box(Vector3(door_w, h - 2.7, t), Vector3(cx, 2.7 + (h - 2.7) * 0.5, zf - t * 0.5), wall_color.darkened(0.2), true, root)
	map_buildings.append(Rect2(x0, zf - depth, x1 - x0, depth))
	# door frame, a propped-open door, a doormat light and an OPEN sign so the way in is obvious
	var frame_c = Color(0.18, 0.1, 0.06)
	box(Vector3(0.15, 2.75, 0.4), Vector3(dl - 0.07, 1.37, zf), frame_c, false, root)
	box(Vector3(0.15, 2.75, 0.4), Vector3(dr + 0.07, 1.37, zf), frame_c, false, root)
	box(Vector3(door_w + 0.3, 0.15, 0.4), Vector3(cx, 2.75, zf), frame_c, false, root)
	var door_panel = box(Vector3(door_w * 0.95, 2.6, 0.06), Vector3(dl + 0.05, 1.32, zf - door_w * 0.47), Color(0.3, 0.17, 0.1), false, root)
	door_panel.rotation.y = PI / 2
	box(Vector3(door_w, 0.02, 1.0), Vector3(cx, 0.09, zf + 0.6), Color(0.35, 0.12, 0.1), false, root)
	var open_sign = label("OPEN", Vector3(dr + 0.9, 2.3, zf + 0.06), Color(1.0, 0.25, 0.2), 70, 0, root)
	open_sign.shaded = false
	var dl_light = light(Vector3(cx, 2.6, zf + 0.9), Color(1.0, 0.8, 0.5), 1.2, 5, root)
	dl_light.shadow_enabled = false
	# ceiling and upper floors (apartments above the shop)
	box(Vector3(x1 - x0, 0.3, depth), Vector3(cx, h + 0.15, zf - depth * 0.5), Color(0.25, 0.22, 0.2), true, root)
	var upper = rng.randf_range(6.4, 9.6)
	var m: ShaderMaterial = building_mats[rng.randi() % building_mats.size()]
	box(Vector3(x1 - x0, upper, depth), Vector3(cx, h + 0.3 + upper * 0.5, zf - depth * 0.5), m, true, root)
	# awning and sign
	box(Vector3(x1 - x0 - 0.4, 0.12, 1.6), Vector3(cx, 3.35, zf + 0.8), sign_color.darkened(0.35), false, root)
	var lbl = label(name_text, Vector3(cx, 3.95, zf + 0.06), sign_color, 110, 0, root)
	lbl.shaded = false
	var l = light(Vector3(cx, h - 0.6, zf - depth * 0.5), Color(1.0, 0.85, 0.65), 1.6, depth + 2, root)
	l.shadow_enabled = false
	return root

func _shops() -> void:
	# ---------------- The Evergreen Lounge: Christmas lights up all year round
	var lounge = shop(-20, -7, 20, 13, 4.4, "EVERGREEN LOUNGE", Color(0.3, 1.0, 0.45), Color(0.3, 0.12, 0.08), Color(0.32, 0.2, 0.13), 2.2, "floor_wood", "wall_panel", 0.6)
	_lounge_dressing(lounge)
	var wood = Color(0.28, 0.14, 0.07)
	box(Vector3(1.0, 1.1, 8.5), Vector3(-17.4, 0.55, 12.5), wood, true, lounge)       # bar counter
	box(Vector3(1.3, 0.08, 8.7), Vector3(-17.4, 1.14, 12.5), Color(0.15, 0.07, 0.03), false, lounge)
	box(Vector3(0.5, 2.0, 9.0), Vector3(-19.6, 1.6, 12.5), Color(0.2, 0.1, 0.05), false, lounge)  # back shelf
	var bottle_cols = [Color(0.2, 0.6, 0.2), Color(0.6, 0.35, 0.1), Color(0.8, 0.8, 0.85), Color(0.5, 0.1, 0.1)]
	for i in 18:
		box(Vector3(0.1, 0.32, 0.1), Vector3(-19.45, 1.85 + (i % 2) * 0.6, 8.6 + i * 0.45), bottle_cols[i % 4], false, lounge, 0, 0.4)
	for i in 5:
		cyl(0.22, 0.75, Vector3(-16.4, 0.38, 9.6 + i * 1.5), Color(0.6, 0.1, 0.1), true, lounge)
	for z in [8.6, 11.6]:
		box(Vector3(2.2, 0.75, 1.2), Vector3(-9.2, 0.38, z + 0.9), wood, true, lounge)       # booth table
		box(Vector3(2.4, 1.1, 0.4), Vector3(-9.2, 0.55, z), Color(0.5, 0.08, 0.08), true, lounge)
	box(Vector3(1.0, 1.6, 0.7), Vector3(-8.0, 0.8, 18.8), Color(0.7, 0.5, 0.2), true, lounge, 0, 0.6)  # jukebox
	# Christmas lights strung along the ceiling and the facade
	var xmas = [Color(1, 0.15, 0.1), Color(0.1, 1, 0.2), Color(0.2, 0.4, 1), Color(1, 0.8, 0.1)]
	var i2 = 0
	var x = -19.6
	while x < -7.4:
		for zz in [7.4, 19.5]:
			var s = cyl(0.06, 0.12, Vector3(x, 4.1 - 0.15 * sin((x + 20) * 0.9), zz), Game.mat(xmas[i2 % 4], 5.0), false, lounge, 6)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var f = cyl(0.07, 0.14, Vector3(x, 3.1 - 0.2 * abs(sin((x + 20) * 0.7)), 20.15), Game.mat(xmas[(i2 + 2) % 4], 6.0), false, lounge, 6)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x += 0.55
		i2 += 1
	light(Vector3(-16, 3.6, 10), Color(1, 0.25, 0.2), 1.2, 9, lounge)
	light(Vector3(-11, 3.6, 16), Color(0.2, 1, 0.35), 1.2, 9, lounge)
	light(Vector3(-13.5, 2.6, 21.5), Color(1, 0.6, 0.3), 1.5, 7, lounge)
	points["bartender"] = Vector3(-18.6, 0, 12.0)
	points["bar_stool"] = Vector3(-16.4, 0, 14.1)
	points["booth"] = Vector3(-9.2, 0, 9.6)
	points["lounge_inside"] = Vector3(-13.5, 0, 17.5)
	points["lounge_door"] = Vector3(-13.5, 0, 21.5)

	# ---------------- Rocco's Pizzeria
	var pizza = shop(-6, 6, 20, 13, 4.2, "ROCCO'S PIZZERIA", Color(1.0, 0.35, 0.2), Color(0.85, 0.82, 0.75), Color(0.85, 0.78, 0.6), 2.2, "floor_checker", "wall_tile", 0.5)
	_pizzeria_dressing(pizza)
	box(Vector3(8.5, 1.1, 0.8), Vector3(-1.0, 0.55, 12.6), Color(0.85, 0.85, 0.82), true, pizza)
	box(Vector3(8.5, 0.6, 0.8), Vector3(-1.0, 1.4, 12.6), Color(0.7, 0.85, 0.9, 0.3), false, pizza)
	box(Vector3(3.0, 2.2, 1.4), Vector3(-1.5, 1.1, 8.0), Color(0.3, 0.3, 0.32), true, pizza)   # oven
	box(Vector3(2.0, 0.4, 0.05), Vector3(-1.5, 1.0, 8.72), Color(1.0, 0.45, 0.1), false, pizza, 0, 4.0)
	light(Vector3(-1.5, 1.0, 9.4), Color(1.0, 0.5, 0.2), 1.0, 4, pizza)
	points["pizzaiolo"] = Vector3(-1.0, 0, 11.0)
	points["pizza_table"] = Vector3(2.5, 0, 17.6)
	points["pizza_door"] = Vector3(0, 0, 21.5)

	# ---------------- Goldstar Jewelers
	var jew = shop(7, 20, 20, 13, 4.2, "GOLDSTAR JEWELERS", Color(1.0, 0.85, 0.3), Color(0.25, 0.1, 0.12), Color(0.75, 0.7, 0.62), 2.2, "carpet", "wall_paper", 0.8)
	var glass_case = Game.mat(Color(0.7, 0.9, 1.0, 0.25), 0.0, 0.05)
	for c in [[Vector3(10.0, 0, 12.0), 0.0], [Vector3(13.5, 0, 10.5), 0.0], [Vector3(17.0, 0, 12.0), 0.0]]:
		var cp: Vector3 = c[0]
		box(Vector3(2.6, 0.8, 0.9), cp + Vector3(0, 0.4, 0), Color(0.25, 0.15, 0.1), true, jew)
		box(Vector3(2.6, 0.35, 0.9), cp + Vector3(0, 0.98, 0), glass_case, false, jew)
		for k in 5:
			box(Vector3(0.12, 0.05, 0.12), cp + Vector3(-1.0 + k * 0.5, 0.85, 0), Color(1, 0.8, 0.3), false, jew, 0, 2.0)
	box(Vector3(1.4, 1.8, 1.0), Vector3(18.8, 0.9, 7.9), Color(0.3, 0.32, 0.35), true, jew)   # safe
	box(Vector3(0.3, 0.4, 0.2), Vector3(8.0, 1.4, 7.3), Color(0.1, 0.1, 0.1), false, jew)  # wall phone
	# case lighting, brass trim, wall mirror, a regulator clock, velvet necklace busts
	var brass = Game.mat(Color(0.85, 0.65, 0.3), 0.0, 0.25, 0.9)
	for c in [Vector3(10.0, 0, 12.0), Vector3(13.5, 0, 10.5), Vector3(17.0, 0, 12.0)]:
		box(Vector3(2.64, 0.04, 0.94), c + Vector3(0, 1.17, 0), brass, false, jew)
		box(Vector3(2.4, 0.02, 0.7), c + Vector3(0, 0.83, 0), Color(0.12, 0.05, 0.25), false, jew)
		var cl = light(c + Vector3(0, 1.6, 0), Color(0.9, 0.95, 1.0), 0.9, 2.5, jew)
		cl.shadow_enabled = false
	for bx in [9.0, 18.0]:
		box(Vector3(0.9, 1.6, 0.04), Vector3(bx, 2.0, 7.24), Game.mat(Color(0.6, 0.62, 0.65), 0.0, 0.05, 0.95), false, jew)
		box(Vector3(1.0, 1.7, 0.03), Vector3(bx, 2.0, 7.22), brass, false, jew)
	box(Vector3(0.5, 1.1, 0.15), Vector3(13.5, 2.6, 7.3), Color(0.3, 0.16, 0.08), false, jew)
	cyl(0.18, 0.03, Vector3(13.5, 2.85, 7.39), Color(0.92, 0.9, 0.82), false, jew, 16).rotation.x = PI / 2
	for bz in [10.5]:
		for bxx in [12.9, 14.1]:
			box(Vector3(0.18, 0.3, 0.08), Vector3(bxx, 1.0, bz), Color(0.1, 0.05, 0.2), false, jew)
	box(Vector3(12.8, 0.12, 0.05), Vector3(13.5, 3.9, 7.24), brass, false, jew)
	points["jeweler"] = Vector3(13.5, 0, 9.0)
	points["jewel_phone"] = Vector3(8.2, 0, 8.2)
	points["jewel_door"] = Vector3(13.5, 0, 21.5)
	points["pizza_phone"] = Vector3(4.5, 0, 8.2)
	map_icons.append([Vector3(-13.5, 0, 14), "B", Color(0.3, 1.0, 0.45)])
	map_icons.append([Vector3(0, 0, 14), "P", Color(1.0, 0.45, 0.25)])
	map_icons.append([Vector3(13.5, 0, 14), "J", Color(1.0, 0.85, 0.3)])
	points["bar_phone"] = Vector3(-8.0, 0, 8.0)

func _johnny_house() -> void:
	# narrow three-story row house with a stoop, faces Crescent Ave (-Z side of block 0,60)
	var m: ShaderMaterial = building_mats[7]
	box(Vector3(10, 10.6, 14), Vector3(0, 5.3, 47), m)
	box(Vector3(10.4, 0.4, 14.4), Vector3(0, 10.8, 47), Color(0.28, 0.25, 0.22), false)
	for i in 4:
		box(Vector3(2.6, 0.25, 0.5), Vector3(0, 0.12 + i * 0.25, 38.8 + i * 0.4 - 1.2 + 1.2), Color(0.55, 0.52, 0.48), false)
	box(Vector3(1.5, 2.4, 0.1), Vector3(0, 2.1, 39.95), Color(0.35, 0.15, 0.1), false)
	box(Vector3(0.1, 0.1, 0.05), Vector3(0.55, 2.0, 39.88), Color(0.9, 0.8, 0.3), false, null, 0.0, 1.0)
	var porch = light(Vector3(0, 3.4, 39.2), Color(1.0, 0.8, 0.5), 1.2, 6)
	porch.shadow_enabled = false
	label("27", Vector3(0, 3.5, 39.9), Color(0.95, 0.9, 0.7), 80, PI)
	points["johnny_door"] = Vector3(0, 0, 38.6)
	map_buildings.append(Rect2(-5, 40, 10, 14))
	map_icons.append([Vector3(0, 0, 46), "H", Color(0.6, 0.8, 1.0)])
	points["johnny_spawn"] = Vector3(-1.5, 0, 36.8)

func _scrapyard() -> void:
	var fence = Color(0.35, 0.33, 0.3)
	# perimeter of block (-60,-60), gate opening on the east side
	box(Vector3(40, 3, 0.3), Vector3(-60, 1.5, -80), fence)
	box(Vector3(40, 3, 0.3), Vector3(-60, 1.5, -40), fence)
	box(Vector3(0.3, 3, 40), Vector3(-80, 1.5, -60), fence)
	box(Vector3(0.3, 3, 14), Vector3(-40, 1.5, -73), fence)
	box(Vector3(0.3, 3, 14), Vector3(-40, 1.5, -47), fence)
	label("KOWAL BROS. AUTO SALVAGE", Vector3(-39.7, 3.6, -60), Color(1, 0.6, 0.2), 90, PI / 2)
	var rust = [Color(0.45, 0.25, 0.15), Color(0.3, 0.35, 0.4), Color(0.5, 0.45, 0.2), Color(0.35, 0.15, 0.12)]
	for i in 14:
		var stack = rng.randi_range(1, 3)
		var px = -77.0 + (i % 7) * 5.5
		var pz = -77.0 if i < 7 else -43.0
		for s in stack:
			box(Vector3(4.6, 1.2, 2.0), Vector3(px, 0.6 + s * 1.2, pz), rust[(i + s) % 4], s == 0)
	# the crusher
	box(Vector3(7, 0.4, 4.4), Vector3(-62, 0.2, -60), Color(0.25, 0.25, 0.25), false)
	box(Vector3(1.0, 5.0, 4.4), Vector3(-66, 2.5, -60), Color(0.75, 0.6, 0.1))
	box(Vector3(1.0, 5.0, 4.4), Vector3(-58, 2.5, -60), Color(0.75, 0.6, 0.1))
	box(Vector3(9.0, 1.2, 4.6), Vector3(-62, 5.4, -60), Color(0.7, 0.55, 0.1), false)
	label("CRUSHER", Vector3(-62, 6.4, -57.6), Color(1, 0.9, 0.2), 80, 0)
	var l = light(Vector3(-62, 7.5, -56), Color(1, 0.75, 0.45), 2.0, 18)
	l.shadow_enabled = false
	points["crusher"] = Vector3(-62, 0, -60)
	map_icons.append([Vector3(-62, 0, -60), "S", Color(1.0, 0.6, 0.2)])
	points["scrap_gate"] = Vector3(-38, 0, -60)

## Places used by the Act I jobs: Uncle Sal's sidewalk table, Mickey's newsstand,
## the Pier 9 warehouse on Shore Rd and the Bayview Diner.
func _act1_sites() -> void:
	for sp in [Vector3(-58.5, 0, -22), Vector3(-60, 0, 21.4), Vector3(60, 0, 21.4), Vector3(-6, 0, 141), Vector3(-34.6, 0, 146),
			Vector3(50, 0, -20), Vector3(-48, 0, 40), Vector3(70, 0, 40)]:
		clear_signs_near(sp, 9.0)
	# Sal's table in front of Carbone Florist (Pike Ave side of block -60,0)
	var wood = Color(0.3, 0.18, 0.1)
	box(Vector3(0.8, 0.05, 0.8), Vector3(-59.3, 0.75, -21.7), Color(0.85, 0.85, 0.8), false)
	cyl(0.05, 0.75, Vector3(-59.3, 0.375, -21.7), Color(0.2, 0.2, 0.2), false)
	for cx in [-58.5, -60.1]:
		box(Vector3(0.45, 0.06, 0.45), Vector3(cx, 0.46, -21.9), wood, false)
		box(Vector3(0.45, 0.5, 0.06), Vector3(cx, 0.72, -21.68), wood, false)
	points["sal_seat"] = Vector3(-58.5, 0, -22.0)
	points["sal_talk"] = Vector3(-58.5, 0, -23.2)
	map_icons.append([Vector3(-59, 0, -21), "$", Color(1.0, 0.85, 0.3)])
	# flower buckets out front
	for k in 6:
		cyl(0.22, 0.35, Vector3(-63.5 + k * 0.5, 0.18, -20.6), Color(0.3, 0.35, 0.4), false)
		var fl = SphereMesh.new()
		var mi = MeshInstance3D.new()
		fl.radius = 0.24; fl.height = 0.3
		mi.mesh = fl
		mi.material_override = Game.mat([Color(0.9, 0.2, 0.25), Color(1, 0.85, 0.2), Color(0.95, 0.95, 0.9), Color(0.7, 0.3, 0.7)][k % 4])
		mi.position = Vector3(-63.5 + k * 0.5, 0.45, -20.6)
		add_child(mi)
	# numbers stops
	points["candy_store"] = Vector3(-60, 0, 21.4)
	points["barber"] = Vector3(60, 0, 21.4)
	# barber pole
	cyl(0.12, 1.2, Vector3(57.5, 2.4, 20.3), Color(0.9, 0.9, 0.9), false)
	cyl(0.125, 0.25, Vector3(57.5, 2.2, 20.3), Color(0.85, 0.1, 0.1), false)
	cyl(0.125, 0.25, Vector3(57.5, 2.7, 20.3), Color(0.15, 0.2, 0.7), false)
	# Mickey's newsstand on Bayview Ave
	box(Vector3(2.4, 2.3, 1.4), Vector3(-6, 1.15, 141.4), Color(0.2, 0.32, 0.22))
	box(Vector3(2.8, 0.12, 1.9), Vector3(-6, 2.36, 141.6), Color(0.15, 0.2, 0.15), false)
	box(Vector3(2.2, 0.6, 0.3), Vector3(-6, 1.0, 142.2), Color(0.85, 0.82, 0.75), false)
	var nl = label("NEWS", Vector3(-6, 2.0, 142.12), Color(1, 0.95, 0.7), 60, 0.0)
	nl.shaded = false
	points["newsstand"] = Vector3(-6, 0, 143.0)
	# Bayview Diner on the corner of Flood St
	var dl = label("BAYVIEW DINER", Vector3(-26, 4.2, 143.1), Color(0.3, 1.0, 0.9), 80, 0.0)
	dl.shaded = false
	points["diner_stop"] = Vector3(-34.6, 0.3, 146)
	# Pier 9 warehouse (block -180,-60) where the cigarette trucks load
	var wh = facade_mats["brick_brown"][0]
	box(Vector3(40, 11, 40), Vector3(-180, 5.5, -60), wh)
	map_buildings.append(Rect2(-200, -80, 40, 40))
	box(Vector3(41, 0.6, 41), Vector3(-180, 11.3, -60), Color(0.25, 0.22, 0.2), false)
	for k in 4:
		box(Vector3(4.2, 4.4, 0.2), Vector3(-194 + k * 9.3, 2.2, -80.1), Color(0.35, 0.33, 0.3), false)
		box(Vector3(4.6, 0.25, 1.4), Vector3(-194 + k * 9.3, 4.7, -80.7), Color(0.2, 0.2, 0.2), false)
	box(Vector3(38, 1.1, 2.2), Vector3(-180, 0.55, -81.2), Color(0.4, 0.38, 0.35))
	var pl = label("PIER 9  -  ATLANTIC FREIGHT TERMINAL", Vector3(-180, 8.5, -80.15), Color(0.95, 0.9, 0.75), 120, PI)
	pl.shaded = false
	points["pier"] = Vector3(-172, 0, -86)
	points["truck_spawn"] = Vector3(-188, 0.3, -92.6)
	map_icons.append([Vector3(-180, 0, -60), "9", Color(0.8, 0.9, 1.0)])
	# a short wooden pier out over the water
	box(Vector3(10, 0.4, 30), Vector3(-180, -0.2, -125), Color(0.35, 0.27, 0.2))
	for k in 6:
		cyl(0.25, 4.0, Vector3(-184.5 + (k % 2) * 9, -2.0, -114 - int(k / 2) * 10), Color(0.25, 0.2, 0.15), false)

func _church() -> void:
	var stone = Color(0.55, 0.52, 0.48)
	box(Vector3(22, 13, 30), Vector3(60, 6.5, -62), stone)
	map_buildings.append(Rect2(49, -77, 22, 30))
	map_icons.append([Vector3(60, 0, -62), "+", Color(1, 1, 1)])
	box(Vector3(23, 0.8, 31), Vector3(60, 13.4, -62), Color(0.35, 0.3, 0.3), false)
	box(Vector3(6, 26, 6), Vector3(60, 13, -45), stone)
	cyl(4.2, 10, Vector3(60, 31, -45), Color(0.3, 0.35, 0.33), false, null, 4, 0.0)
	label("ST. BRENDAN R.C. CHURCH", Vector3(60, 9, -41.9), Color(0.95, 0.9, 0.8), 70, 0)
	box(Vector3(3, 5, 0.2), Vector3(60, 2.5, -41.95), Color(0.3, 0.15, 0.08), false)
	box(Vector3(0.3, 2.5, 0.2), Vector3(60, 22, -41.9), Color(1, 0.9, 0.6), false, null, 0.0, 2.0)
	box(Vector3(1.6, 0.3, 0.2), Vector3(60, 22.5, -41.9), Color(1, 0.9, 0.6), false, null, 0.0, 2.0)

func _street_furniture() -> void:
	_trees_and_steam()
	# street lights at block corners (sodium-vapor orange)
	var pole = Color(0.2, 0.22, 0.2)
	var bulb = Game.mat(Color(1.0, 0.7, 0.35), 4.0)
	night_emissives.append(bulb)
	var idx = 0
	for bx in BLOCKS_X:
		for bz in BLOCKS_Z:
			for c in [Vector2(-21.8, -21.8), Vector2(21.8, -21.8), Vector2(-21.8, 21.8), Vector2(21.8, 21.8)]:
				var p = Vector3(bx + c.x, 0, bz + c.y)
				box(Vector3(0.18, 6.5, 0.18), p + Vector3(0, 3.25, 0), pole)
				var arm_dir = Vector3(sign(c.x), 0, 0) * 1.0
				box(Vector3(1.6, 0.12, 0.12), p + Vector3(arm_dir.x * 0.8, 6.4, 0), pole, false)
				var b = cyl(0.22, 0.25, p + Vector3(arm_dir.x * 1.5, 6.25, 0), bulb, false)
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if idx % 2 == 0:
					var l = light(p + Vector3(arm_dir.x * 1.8, 5.8, 0), Color(1.0, 0.62, 0.3), 2.2, 20)
					street_lights.append(l)
				idx += 1
	# payphones
	var phone_spots = [Vector3(-23.5 + 1.2, 0, 22.2), Vector3(22.2, 0, 22.6), Vector3(-22.2, 0, 37.6), Vector3(37.8, 0, -22.2),
		Vector3(-37.8, 0, 22.2), Vector3(22.2, 0, -37.8), Vector3(-82.2, 0, -37.8), Vector3(82.2, 0, 37.8),
		Vector3(-37.8, 0, 82.2), Vector3(0, 0, -99.0), Vector3(-82.2, 0, 22.2), Vector3(82.2, 0, -22.2), Vector3(37.8, 0, 82.2)]
	for p in phone_spots:
		_payphone(p)
	# dumpsters (body disposal)
	var dumps = [Vector3(21.5, 0, 3.0), Vector3(-21.5, 0, -6.0), Vector3(38.5, 0, 52.0), Vector3(-38.5, 0, 8.0),
		Vector3(-81.5, 0, 60.0), Vector3(81.5, 0, -50.0), Vector3(236.0, 0, -8.0), Vector3(21.5, 0, 68.0)]
	for p in dumps:
		_dumpster(p)
	# fire hydrants and newspaper boxes for flavor, and garbage piled at the curb
	var trash_rng = RandomNumberGenerator.new()
	trash_rng.seed = 77
	for bx in BLOCKS_X:
		for bz in BLOCKS_Z:
			for k in 2:
				var side = [Vector3(trash_rng.randf_range(-18, 18), 0, 22.4), Vector3(trash_rng.randf_range(-18, 18), 0, -22.4),
					Vector3(22.4, 0, trash_rng.randf_range(-18, 18)), Vector3(-22.4, 0, trash_rng.randf_range(-18, 18))][trash_rng.randi() % 4]
				_trash_pile(Vector3(bx, 0, bz) + side, trash_rng)
			cyl(0.16, 0.7, Vector3(bx + 10, 0.35, bz + 21.6), Color(0.75, 0.12, 0.1), false)
			box(Vector3(0.5, 1.0, 0.45), Vector3(bx - 8, 0.5, bz - 21.6), Color(0.2, 0.3, 0.6), false)
	# era storefront signs on regular buildings
	var signs = [["BARBER", Vector3(60, 3.6, 20.05), Color(0.9, 0.2, 0.2), 0.0], ["CANDY STORE", Vector3(-60, 3.6, 20.05), Color(1, 0.8, 0.3), 0.0],
		["OTB", Vector3(50, 3.6, -20.05), Color(0.2, 0.8, 1.0), PI], ["LAUNDROMAT", Vector3(-48, 3.6, 39.95), Color(0.6, 0.9, 1.0), PI],
		["CARBONE FLORIST - SOCIAL CLUB", Vector3(-60, 3.6, -20.05), Color(1.0, 0.5, 0.7), PI], ["HARDWARE", Vector3(70, 3.6, 39.95), Color(1.0, 0.6, 0.2), PI]]
	for s in signs:
		var lb = label(s[0], s[1], s[2], 90, s[3])
		lb.shaded = false

func _trees_and_steam() -> void:
	var bark = Game.mat(Color(0.3, 0.24, 0.18), 0.0, 1.0)
	var leaves = []
	for lc in [[Color(0.14, 0.27, 0.1), Color(0.33, 0.45, 0.16), 0.0], [Color(0.18, 0.3, 0.1), Color(0.4, 0.48, 0.18), 0.15], [Color(0.22, 0.28, 0.1), Color(0.5, 0.45, 0.15), 0.6]]:
		var fm = ShaderMaterial.new()
		fm.shader = preload("res://scripts/foliage.gdshader")
		fm.set_shader_parameter("leaf_a", lc[0])
		fm.set_shader_parameter("leaf_b", lc[1])
		fm.set_shader_parameter("autumn", lc[2])
		leaves.append(fm)
	for bx in BLOCKS_X:
		for bz in BLOCKS_Z:
			for side in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
				if bx == 0.0 and bz == 0.0 and side.y > 0:
					continue
				if bx == -60.0 and bz == -60.0 and side.x > 0:
					continue
				for off in [-12.0, 12.0]:
					var p: Vector3
					if side.y != 0:
						p = Vector3(bx + off, 0, bz + side.y * 22.2)
					else:
						p = Vector3(bx + side.x * 22.2, 0, bz + off)
					if bx == 0.0 and bz == 60.0 and side.y < 0 and abs(off) < 13.0:
						continue
					if rng.randf() < 0.25:
						continue
					cyl(0.16, 3.4, p + Vector3(0, 1.7, 0), bark, true, null, 8)
					box(Vector3(1.0, 0.05, 1.0), p + Vector3(0, 0.09, 0), Color(0.25, 0.2, 0.15), false)
					var lm = leaves[rng.randi() % leaves.size()]
					# a few low branches, then a clumpy canopy of overlapping leaf masses
					for bk in 3:
						var br = cyl(0.06, 1.4, p + Vector3(0, 3.2, 0), bark, false, null, 6)
						br.rotation = Vector3(0.7, bk * 2.1 + rng.randf(), 0)
					for k in 6:
						var sp = MeshInstance3D.new()
						var sm = SphereMesh.new()
						sm.radius = rng.randf_range(0.9, 1.35)
						sm.height = sm.radius * 1.6
						sm.radial_segments = 14
						sm.rings = 8
						sp.mesh = sm
						sp.material_override = lm
						var ang = k * 1.2 + rng.randf()
						var rr = 0.0 if k == 0 else rng.randf_range(0.6, 1.1)
						sp.position = p + Vector3(cos(ang) * rr, 4.1 + (0.9 if k == 0 else rng.randf_range(-0.2, 0.6)), sin(ang) * rr)
						add_child(sp)
	# manhole steam, the most New York thing there is
	var steam_mat = StandardMaterial3D.new()
	steam_mat.albedo_color = Color(0.85, 0.85, 0.85, 0.12)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	steam_mat.vertex_color_use_as_albedo = true
	steam_mat.albedo_color = Color(0.9, 0.9, 0.9, 0.16)
	var puff = GradientTexture2D.new()
	var pg = Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	pg.add_point(0.45, Color(1, 1, 1, 0.45))
	puff.gradient = pg
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	steam_mat.albedo_texture = puff
	steam_mat.proximity_fade_enabled = true
	steam_mat.proximity_fade_distance = 0.6
	for sp in [Vector3(-10, 0, 30), Vector3(30, 0, 12), Vector3(-30, 0, -50), Vector3(55, 0, 30), Vector3(-75, 0, 30), Vector3(10, 0, -30)]:
		cyl(0.45, 0.02, sp + Vector3(0, 0.01, 0), Color(0.12, 0.12, 0.12), false)
		var part = GPUParticles3D.new()
		part.amount = 24
		part.lifetime = 4.0
		var pm = ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 12.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 1.2
		pm.gravity = Vector3(0.3, 0.15, 0)
		pm.scale_min = 1.0
		pm.scale_max = 2.5
		var curve = Curve.new()
		curve.add_point(Vector2(0, 0.4))
		curve.add_point(Vector2(1, 1.6))
		var ct = CurveTexture.new()
		ct.curve = curve
		pm.scale_curve = ct
		var alpha = Gradient.new()
		alpha.set_color(0, Color(1, 1, 1, 0.9))
		alpha.set_color(1, Color(1, 1, 1, 0))
		var gt = GradientTexture1D.new()
		gt.gradient = alpha
		pm.color_ramp = gt
		part.process_material = pm
		var qm = QuadMesh.new()
		qm.size = Vector2(1.2, 1.2)
		qm.material = steam_mat
		part.draw_pass_1 = qm
		part.position = sp + Vector3(0, 0.1, 0)
		add_child(part)
	# trash cans
	for i in 20:
		var p2: Vector3 = sidewalk_points[rng.randi() % sidewalk_points.size()]
		cyl(0.3, 0.9, p2 + Vector3(0.6, 0.45, 0.6), Color(0.35, 0.37, 0.36), false, null, 10)

func _payphone(p: Vector3) -> void:
	box(Vector3(0.1, 1.6, 0.1), p + Vector3(0, 0.8, 0), Color(0.3, 0.3, 0.3), false)
	box(Vector3(0.45, 0.6, 0.3), p + Vector3(0, 1.4, 0), Color(0.6, 0.6, 0.62))
	box(Vector3(0.5, 0.14, 0.34), p + Vector3(0, 1.8, 0), Color(0.15, 0.35, 0.9), false, null, 0, 1.5)
	var marker = Node3D.new()
	marker.position = p
	marker.add_to_group("phone")
	add_child(marker)

func _dumpster(p: Vector3) -> void:
	box(Vector3(1.0, 1.2, 1.9), p + Vector3(0, 0.6, 0), Color(0.15, 0.35, 0.2))
	box(Vector3(1.1, 0.08, 2.0), p + Vector3(0, 1.25, 0), Color(0.1, 0.25, 0.14), false)
	var marker = Node3D.new()
	marker.position = p
	marker.add_to_group("dumpster")
	add_child(marker)

# ======================================================================== airport
func _airport() -> void:
	var chain = Game.mat(Color(0.6, 0.62, 0.6, 0.35), 0.0, 0.5)
	box(Vector3(0.15, 3.2, 104), Vector3(140, 1.6, -48), chain)
	box(Vector3(0.15, 3.2, 84), Vector3(140, 1.6, 58), chain)
	box(Vector3(160, 3.2, 0.15), Vector3(220, 1.6, -100), chain)
	box(Vector3(160, 3.2, 0.15), Vector3(220, 1.6, 100), chain)
	box(Vector3(0.15, 3.2, 200), Vector3(300, 1.6, 0), chain)
	for z in range(-100, 101, 10):
		if z > 2 and z < 18:
			continue
		box(Vector3(0.12, 3.4, 0.12), Vector3(140, 1.7, z), Color(0.4, 0.4, 0.4), false)
	label("QUEENS INTERNATIONAL AIRPORT  -  CARGO AREA", Vector3(139.8, 4.6, 10), Color(0.95, 0.95, 0.9), 90, -PI / 2).shaded = false
	# guard shack
	box(Vector3(3, 2.8, 3), Vector3(146, 1.4, 22), Color(0.75, 0.75, 0.7))
	box(Vector3(3.3, 0.2, 3.3), Vector3(146, 2.9, 22), Color(0.3, 0.3, 0.3), false)
	var gp = Node3D.new()
	gp.position = Vector3(146, 0, 19.8)
	gp.add_to_group("phone")
	add_child(gp)

	# ---------------- Global Express cargo terminal (building 261)
	_cargo_terminal()
	# hangar, a cargo plane and the tower
	building(240, 290, -95, -60, 16, 6)
	label("HANGAR 7", Vector3(265, 13, -59.9), Color(0.9, 0.9, 0.9), 160, 0).shaded = false
	var plane = Node3D.new()
	plane.position = Vector3(240, 0, 55)
	add_child(plane)
	var body_c = Color(0.85, 0.86, 0.88)
	var fus = cyl(2.4, 40, Vector3(0, 4.2, 0), body_c, false, plane, 16)
	fus.rotation.z = PI / 2
	var nose = cyl(2.4, 4, Vector3(-22, 4.2, 0), body_c, false, plane, 16, 0.6)
	nose.rotation.z = PI / 2
	box(Vector3(9, 0.5, 46), Vector3(2, 3.4, 0), body_c, false, plane)
	box(Vector3(5, 7, 0.4), Vector3(18, 8.5, 0), body_c, false, plane)
	box(Vector3(4, 0.4, 14), Vector3(18, 5.2, 0), body_c, false, plane)
	box(Vector3(40.2, 0.6, 4.9), Vector3(0, 4.2, 0), Color(0.75, 0.15, 0.1), false, plane)
	for e in [-11.0, 11.0]:
		var eng = cyl(1.0, 4.0, Vector3(-1, 2.6, e), Color(0.6, 0.6, 0.62), false, plane, 12)
		eng.rotation.z = PI / 2
	for g in [Vector3(-16, 0.9, 0), Vector3(2, 0.9, -3), Vector3(2, 0.9, 3)]:
		cyl(0.6, 1.8, g, Color(0.1, 0.1, 0.1), true, plane)
	label("GLOBAL EXPRESS", Vector3(-4, 5.4, 2.45), Color(0.75, 0.15, 0.1), 200, 0, plane)
	cyl(2.5, 26, Vector3(285, 13, 85), Color(0.7, 0.7, 0.68), true)
	cyl(4.5, 4, Vector3(285, 28, 85), Color(0.3, 0.6, 0.6, 0.7), false)
	for fp in [Vector3(160, 0, -60), Vector3(250, 0, 20), Vector3(175, 0, 60)]:
		box(Vector3(0.4, 12, 0.4), fp + Vector3(0, 6, 0), Color(0.3, 0.3, 0.3))
		var fl = light(fp + Vector3(0, 11, 0), Color(0.9, 0.95, 1.0), 4.0, 45)
		fl.shadow_enabled = false
		street_lights.append(fl)
	# runway edge lights
	for i in 30:
		var rl = cyl(0.15, 0.2, Vector3(150 + i * 5, 0.1, 92), Game.mat(Color(0.3, 0.5, 1.0), 6.0), false)
		rl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Building 261: a corrugated cargo shed with roll-up dock doors outside; inside, steel trusses
## and buzzing fluorescent rows, pallet racks, stenciled freight, the supervisor's glass office
## and the chain-link valuables cage in the back corner. Night shift, December 1978.
func _cargo_terminal() -> void:
	var x0 = 170.0
	var x1 = 230.0
	var zf = -14.0
	var zb = -50.0
	var h = 7.5
	var cx = 200.0
	var root = Node3D.new()
	root.name = "GlobalExpress261"
	add_child(root)
	nodes["terminal"] = root
	map_icons.append([Vector3(200, 0, -32), "G", Color(1.0, 0.8, 0.2)])
	map_buildings.append(Rect2(x0, zb, x1 - x0, zf - zb))
	map_buildings.append(Rect2(240, -95, 50, 35))
	var t = 0.3
	var conc = _tex_mat("concrete", 0.18, true)
	conc.albedo_color = Color(0.78, 0.78, 0.76)
	var shed = _tex_mat("concrete", 0.35, true)
	shed.albedo_color = Color(0.62, 0.66, 0.7)
	var inner = Game.mat(Color(0.55, 0.57, 0.56), 0.0, 0.9)
	# floor in four slabs (keeps each slab under the per-object light limit)
	for fx in [185.0, 215.0]:
		for fz in [-23.0, -41.0]:
			box(Vector3(30, 0.06, 18), Vector3(fx, 0.03, fz), conc, false, root)
	# walls: corrugated look = base wall + vertical ribs outside
	box(Vector3(x1 - x0, h, t), Vector3(cx, h * 0.5, zb + t * 0.5), inner, true, root)
	box(Vector3(t, h, zf - zb), Vector3(x0 + t * 0.5, h * 0.5, (zf + zb) * 0.5), inner, true, root)
	box(Vector3(t, h, zf - zb), Vector3(x1 - t * 0.5, h * 0.5, (zf + zb) * 0.5), inner, true, root)
	# front wall with three roll-up dock doors (closed) and a lit man door at x=200
	var gate = _tex_mat("gate", 1.0, false)
	gate.albedo_color = Color(0.8, 0.8, 0.78)
	var segs = [[x0, 176.0], [181.0, 186.0], [191.0, 198.9], [201.1, 209.0], [214.0, 219.0], [224.0, x1]]
	for sg in segs:
		box(Vector3(sg[1] - sg[0], h, t), Vector3((sg[0] + sg[1]) * 0.5, h * 0.5, zf - t * 0.5), shed, true, root)
	for dx in [178.5, 211.5, 221.5]:
		box(Vector3(5, 4.2, 0.12), Vector3(dx, 2.1, zf - 0.1), gate, true, root)
		box(Vector3(5, h - 4.2, t), Vector3(dx, 4.2 + (h - 4.2) * 0.5, zf - t * 0.5), shed, true, root)
		for sd in [-1, 1]:   # yellow-black bumper posts
			box(Vector3(0.3, 1.2, 0.3), Vector3(dx + sd * 2.65, 0.6, zf + 0.2), Color(0.95, 0.75, 0.1), false, root)
		box(Vector3(5.4, 0.35, 0.35), Vector3(dx, 1.0, zf + 0.25), Color(0.08, 0.08, 0.08), false, root)
		label("DOCK %d" % (1 + [178.5, 211.5, 221.5].find(dx)), Vector3(dx, 4.7, zf + 0.02), Color(0.95, 0.95, 0.9), 70, 0, root)
	# man door: frame, open door, lamp over it
	box(Vector3(2.2, h - 2.7, t), Vector3(cx, 2.7 + (h - 2.7) * 0.5, zf - t * 0.5), shed, true, root)
	box(Vector3(0.12, 2.7, 0.35), Vector3(cx - 1.06, 1.35, zf), Color(0.2, 0.2, 0.22), false, root)
	box(Vector3(0.12, 2.7, 0.35), Vector3(cx + 1.06, 1.35, zf), Color(0.2, 0.2, 0.22), false, root)
	var mdoor = box(Vector3(1.9, 2.6, 0.06), Vector3(cx - 1.0, 1.32, zf - 0.95), Color(0.45, 0.48, 0.5), false, root)
	mdoor.rotation.y = PI / 2
	label("EMPLOYEES ONLY", Vector3(cx, 3.0, zf + 0.03), Color(1, 1, 1), 40, 0, root)
	# outside ribs and a red/yellow company band
	var x = x0 + 0.5
	while x < x1:
		box(Vector3(0.08, h, 0.08), Vector3(x, h * 0.5, zf + 0.04), shed, false, root)
		x += 1.0
	box(Vector3(x1 - x0, 0.6, 0.1), Vector3(cx, 6.4, zf + 0.1), Color(0.7, 0.12, 0.08), false, root)
	box(Vector3(x1 - x0, 0.15, 0.1), Vector3(cx, 5.95, zf + 0.1), Color(0.95, 0.72, 0.1), false, root)
	var sign = label("GLOBAL EXPRESS AIR CARGO  -  BLDG 261", Vector3(cx, 6.42, zf + 0.17), Color(0.98, 0.95, 0.88), 64, 0, root)
	sign.shaded = false
	# roof with a parapet
	box(Vector3(x1 - x0 + 0.6, 0.4, zf - zb + 0.6), Vector3(cx, h + 0.2, (zf + zb) * 0.5), Color(0.25, 0.25, 0.26), true, root)
	box(Vector3(x1 - x0 + 0.6, 0.06, zf - zb), Vector3(cx, h - 0.02, (zf + zb) * 0.5), Color(0.12, 0.12, 0.13), false, root)   # dark underside
	# sodium wall packs outside
	for lx in [178.5, cx, 216.5]:
		box(Vector3(0.5, 0.3, 0.35), Vector3(lx, 5.2, zf + 0.2), Color(1.0, 0.7, 0.35), false, root, 0.0, 2.5)
		var sl = light(Vector3(lx, 5.0, zf + 1.6), Color(1.0, 0.62, 0.3), 2.2 if lx == cx else 1.4, 14, root)
		sl.shadow_enabled = lx == cx
	# ---- interior: trusses and fluorescent rows
	var steel = Game.mat(Color(0.22, 0.24, 0.27), 0.0, 0.6, 0.6)
	var zz = zf - 3.0
	while zz > zb:
		box(Vector3(x1 - x0, 0.35, 0.2), Vector3(cx, h - 0.4, zz), steel, false, root)
		box(Vector3(x1 - x0, 0.12, 0.12), Vector3(cx, h - 1.4, zz), steel, false, root)
		var xx = x0 + 2.0
		while xx < x1:
			var dg = box(Vector3(0.08, 1.25, 0.08), Vector3(xx, h - 0.9, zz), steel, false, root)
			dg.rotation.z = 0.6 if int(xx) % 4 == 0 else -0.6
			xx += 2.0
		zz -= 6.0
	var tube = Game.mat(Color(0.92, 0.97, 1.0), 3.0)
	var fl_i = 0
	for lz in [-19.0, -27.0, -35.0, -43.0]:
		for lx in [180.0, 192.0, 204.0, 216.0, 226.0]:
			box(Vector3(2.4, 0.08, 0.3), Vector3(lx, h - 1.6, lz), Color(0.3, 0.3, 0.32), false, root)
			var tb = box(Vector3(2.3, 0.05, 0.12), Vector3(lx, h - 1.66, lz), tube, false, root)
			tb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl_i += 1
	for lp in [Vector3(184, 5.6, -22), Vector3(205, 5.6, -22), Vector3(222, 5.6, -24), Vector3(186, 5.6, -40), Vector3(200, 5.6, -44)]:
		var tl = light(lp, Color(0.86, 0.95, 1.0), 2.4, 17, root)
		tl.shadow_enabled = false
	var cl = light(Vector3(215, 3.6, -44), Color(1.0, 0.85, 0.6), 1.8, 9, root)   # inside the cage
	cl.shadow_enabled = false
	# painted floor: aisle lines and hatched no-park zones
	var paint = Game.mat(Color(0.95, 0.75, 0.12), 0.0, 0.7)
	for lz in [-17.0, -33.0]:
		box(Vector3(x1 - x0 - 4, 0.012, 0.15), Vector3(cx, 0.065, lz), paint, false, root)
	for lx in [175.0, 205.0]:
		box(Vector3(0.15, 0.012, 30), Vector3(lx, 0.065, -32), paint, false, root)
	for i in 8:
		var hs = box(Vector3(0.15, 0.012, 2.2), Vector3(197 + i * 0.7, 0.066, -15.6), paint, false, root)
		hs.rotation.y = 0.7
	# pallet racks along the west and back walls, loaded with freight
	var upright = Color(0.85, 0.4, 0.08)
	var beam = Color(0.1, 0.25, 0.55)
	var cart = [Color(0.62, 0.48, 0.3), Color(0.55, 0.42, 0.26), Color(0.7, 0.58, 0.4), Color(0.5, 0.5, 0.48)]
	var stencils = ["FRAGILE", "THIS SIDE UP", "AIR FREIGHT", "BONDED", "FRANKFURT", "ROME", "TEL AVIV", "PERISHABLE", "MACHINE PARTS"]
	for rk in [[172.2, -20.0, PI / 2, 26.0], [189.0, -48.6, 0.0, 12.0]]:
		var rx: float = rk[0]
		var rz: float = rk[1]
		var rot: float = rk[2]
		var ln: float = rk[3]
		var dirv = Vector3(0, 0, -1) if rot != 0.0 else Vector3(1, 0, 0)
		var side = Vector3(1, 0, 0) if rot != 0.0 else Vector3(0, 0, 1)
		var n_bays = int(ln / 2.8)
		for bay in n_bays + 1:
			var bp = Vector3(rx, 0, rz) + dirv * (bay * 2.8 - ln * 0.5 + ln * 0.5)
			for sd in [-0.55, 0.55]:
				box(Vector3(0.1, 5.2, 0.1), bp + side * sd + Vector3(0, 2.6, 0), upright, false, root)
		for lvl in [0.15, 1.9, 3.6]:
			for sd in [-0.55, 0.55]:
				var bm = box(Vector3(0.1, 0.12, ln + 0.2) if rot != 0.0 else Vector3(ln + 0.2, 0.12, 0.1), Vector3(rx, lvl, rz) + dirv * (ln * 0.5) + side * sd, beam, false, root)
			for bay in n_bays:
				if rng.randf() < 0.18:
					continue
				var c = Vector3(rx, lvl + 0.1, rz) + dirv * (bay * 2.8 + 1.4)
				var ch = rng.randf_range(0.8, 1.4)
				var cs = Vector3(1.0, ch, 2.3) if rot != 0.0 else Vector3(2.3, ch, 1.0)
				box(Vector3(cs.x + 0.1, 0.12, cs.z + 0.1), c + Vector3(0, 0.06, 0), Color(0.45, 0.33, 0.2), false, root)
				box(cs, c + Vector3(0, 0.12 + ch * 0.5, 0), cart[rng.randi() % cart.size()], false, root)
				if rng.randf() < 0.5:
					var st = label(stencils[rng.randi() % stencils.size()], c + Vector3(0, 0.12 + ch * 0.5, 0) + side * 0.52 * (1 if rot != 0.0 else 1), Color(0.15, 0.1, 0.08), 28, (PI / 2 if rot != 0.0 else 0.0), root)
					st.outline_size = 0
	var rsb = StaticBody3D.new()
	rsb.position = Vector3(172.2, 2.6, -33)
	var rcs = CollisionShape3D.new()
	var rsh = BoxShape3D.new()
	rsh.size = Vector3(1.2, 5.2, 26)
	rcs.shape = rsh
	rsb.add_child(rcs)
	root.add_child(rsb)
	var rsb2 = StaticBody3D.new()
	rsb2.position = Vector3(195, 2.6, -48.6)
	var rcs2 = CollisionShape3D.new()
	var rsh2 = BoxShape3D.new()
	rsh2.size = Vector3(12, 5.2, 1.2)
	rcs2.shape = rsh2
	rsb2.add_child(rcs2)
	root.add_child(rsb2)
	# freight on the floor for cover: crates on pallets, wrapped stacks, drums
	var crate = Color(0.55, 0.42, 0.25)
	for c in [Vector3(180, 0, -22), Vector3(186, 0, -24), Vector3(178, 0, -36), Vector3(192, 0, -40), Vector3(220, 0, -22), Vector3(214, 0, -26), Vector3(200, 0, -30), Vector3(226, 0, -30)]:
		var hgt = rng.randf_range(1.2, 2.2)
		box(Vector3(2.3, 0.14, 1.9), c + Vector3(0, 0.07, 0), Color(0.45, 0.33, 0.2), false, root)
		box(Vector3(2.2, hgt, 1.8), c + Vector3(0, 0.14 + hgt * 0.5, 0), crate if rng.randf() < 0.6 else cart[rng.randi() % 4], true, root)
		for sd in [-1, 1]:
			box(Vector3(2.22, 0.1, 0.06), c + Vector3(0, 0.14 + hgt * (0.3 if sd < 0 else 0.75), 0.91), crate.darkened(0.35), false, root)
		var st2 = label(stencils[rng.randi() % stencils.size()], c + Vector3(0, 0.14 + hgt * 0.55, 0.92), Color(0.12, 0.08, 0.06), 36, 0, root)
		st2.outline_size = 0
	for d in [Vector3(226.5, 0, -16.5), Vector3(227.3, 0, -17.2), Vector3(226.2, 0, -17.6)]:
		cyl(0.3, 0.9, d + Vector3(0, 0.45, 0), Color(0.15, 0.3, 0.55), true, root)
	# forklift: body, counterweight, cage, mast, forks, wheels
	var fy = Color(0.95, 0.62, 0.08)
	box(Vector3(1.3, 0.9, 2.0), Vector3(196, 0.75, -22.2), fy, true, root)
	box(Vector3(1.3, 0.7, 0.5), Vector3(196, 0.65, -21.0), Color(0.15, 0.15, 0.15), false, root)
	for sx in [-0.6, 0.6]:
		for sz in [-0.8, 0.6]:
			box(Vector3(0.06, 1.3, 0.06), Vector3(196 + sx, 1.85, -22.2 + sz), Color(0.15, 0.15, 0.15), false, root)
	box(Vector3(1.3, 0.06, 1.5), Vector3(196, 2.5, -22.3), Color(0.15, 0.15, 0.15), false, root)
	box(Vector3(0.6, 0.5, 0.6), Vector3(196, 1.45, -21.9), Color(0.1, 0.1, 0.1), false, root)   # seat
	for sx in [-0.35, 0.35]:
		box(Vector3(0.12, 3.0, 0.12), Vector3(196 + sx, 1.5, -23.35), Color(0.2, 0.2, 0.22), false, root)
		box(Vector3(0.12, 0.06, 1.1), Vector3(196 + sx, 0.12, -23.95), Color(0.3, 0.3, 0.32), false, root)
	for wz in [-22.9, -21.4]:
		for sx in [-0.68, 0.68]:
			var wh = cyl(0.28, 0.25, Vector3(196 + sx, 0.28, wz), Color(0.06, 0.06, 0.06), false, root)
			wh.rotation.z = PI / 2
	# supervisor's office: half walls with windows, desk, lamp, files, clock and calendar
	var ow = Game.mat(Color(0.72, 0.68, 0.58), 0.0, 0.8)
	var og = Game.mat(Color(0.7, 0.8, 0.85, 0.18), 0.0, 0.05)
	box(Vector3(7, 1.0, 0.15), Vector3(184, 0.5, -27.6), ow, true, root)
	box(Vector3(7, 1.4, 0.05), Vector3(184, 1.7, -27.6), og, false, root)
	box(Vector3(7, 0.3, 0.15), Vector3(184, 2.55, -27.6), ow, false, root)
	box(Vector3(0.15, 2.7, 6), Vector3(187.6, 1.35, -30.6), ow, true, root)
	box(Vector3(0.05, 0.5, 1.6), Vector3(187.6, 2.2, -30.6), og, false, root)
	box(Vector3(2.4, 0.9, 1.2), Vector3(184, 0.45, -30), Color(0.4, 0.3, 0.2), true, root)
	box(Vector3(2.5, 0.05, 1.3), Vector3(184, 0.92, -30), Color(0.25, 0.4, 0.3), false, root)   # green blotter top
	box(Vector3(0.45, 0.35, 0.4), Vector3(183.2, 1.12, -30.2), Color(0.85, 0.85, 0.8), false, root)   # adding machine
	box(Vector3(0.3, 0.02, 0.4), Vector3(184.4, 0.96, -29.9), Color(0.95, 0.93, 0.85), false, root)  # manifests
	cyl(0.08, 0.04, Vector3(185, 0.96, -30.3), Color(0.15, 0.3, 0.15), false, root)
	box(Vector3(0.04, 0.35, 0.04), Vector3(185, 1.14, -30.3), Color(0.15, 0.3, 0.15), false, root)
	box(Vector3(0.25, 0.14, 0.18), Vector3(184.92, 1.33, -30.2), Color(0.15, 0.3, 0.15), false, root, 0.0, 0.0)
	var dlamp = light(Vector3(184.9, 1.25, -30.0), Color(1.0, 0.82, 0.55), 1.4, 4.0, root)
	dlamp.shadow_enabled = false
	for i in 3:
		box(Vector3(0.6, 1.4, 0.7), Vector3(181.2 + i * 0.65, 0.7, -33.0), Color(0.42, 0.45, 0.4), true, root)
	label("DECEMBER 1978", Vector3(182.0, 2.3, -49.82), Color(0.2, 0.15, 0.1), 30, 0, root).outline_size = 0
	box(Vector3(0.7, 0.9, 0.02), Vector3(182.0, 2.0, -49.84), Color(0.95, 0.93, 0.88), false, root)
	cyl(0.25, 0.05, Vector3(186.0, 3.0, -49.83), Color(0.95, 0.95, 0.92), false, root).rotation.x = PI / 2
	# wall signs
	for sg in [["NO SMOKING", Vector3(195, 3.2, -49.82), Color(0.85, 0.1, 0.08)], ["BONDED AREA - U.S. CUSTOMS", Vector3(209, 5.0, -49.82), Color(0.1, 0.2, 0.5)],
			["SAFETY FIRST - 211 DAYS WITHOUT AN ACCIDENT", Vector3(200, 4.6, -14.35), Color(0.1, 0.4, 0.15)]]:
		var bg = box(Vector3(len(sg[0]) * 0.24 + 0.6, 0.6, 0.03), sg[1] + Vector3(0, 0, 0.0 if sg[1].z < -20 else -0.02), Color(0.95, 0.94, 0.9), false, root)
		var sl2 = label(sg[0], sg[1] + Vector3(0, 0, 0.03 if sg[1].z < -20 else -0.05), sg[2], 40, 0.0 if sg[1].z < -20 else PI, root)
		sl2.outline_size = 0
	# the valuables cage: steel posts, chain-link bars, a heavy gate
	var bars = Game.mat(Color(0.3, 0.32, 0.35, 0.12), 0.0, 0.4, 0.6)
	box(Vector3(8, 4, 0.2), Vector3(209, 2, -38), bars, true, root)
	box(Vector3(8, 4, 0.2), Vector3(225, 2, -38), bars, true, root)
	box(Vector3(0.2, 4, 11.5), Vector3(205, 2, -43.8), bars, true, root)
	var mesh_c = Game.mat(Color(0.55, 0.57, 0.6), 0.0, 0.35, 0.8)
	for run in [[205.0, 213.0, -38.0, "x"], [221.0, 229.0, -38.0, "x"], [-38.0, -49.6, 205.0, "z"]]:
		var a0: float = run[0]
		var a1: float = run[1]
		var step = 0.25 if a1 > a0 else -0.25
		var v = a0
		while (step > 0 and v <= a1) or (step < 0 and v >= a1):
			if run[3] == "x":
				box(Vector3(0.02, 4.0, 0.02), Vector3(v, 2.0, run[2]), mesh_c, false, root)
			else:
				box(Vector3(0.02, 4.0, 0.02), Vector3(run[2], 2.0, v), mesh_c, false, root)
			v += step
		for hy in [0.05, 2.0, 3.95]:
			if run[3] == "x":
				box(Vector3(abs(a1 - a0), 0.06, 0.06), Vector3((a0 + a1) * 0.5, hy, run[2]), steel, false, root)
			else:
				box(Vector3(0.06, 0.06, abs(a1 - a0)), Vector3(run[2], hy, (a0 + a1) * 0.5), steel, false, root)
	var vd = box(Vector3(4, 4, 0.25), Vector3(217, 2, -38), Color(0.35, 0.37, 0.4), true, root)
	nodes["vault_door"] = vd
	for i in 13:
		var vb = MeshInstance3D.new()
		var bmm = BoxMesh.new()
		bmm.size = Vector3(0.05, 3.9, 0.3)
		vb.mesh = bmm
		vb.material_override = steel
		vb.position = Vector3(-1.8 + i * 0.3, 0, 0)
		vd.add_child(vb)
	label("VALUABLES ROOM - AUTHORIZED ONLY", Vector3(217, 4.4, -37.8), Color(1, 0.3, 0.2), 44, 0, root)
	# safes and shelving inside the cage
	for sp in [Vector3(228.4, 0, -42), Vector3(228.4, 0, -45.5)]:
		box(Vector3(1.0, 1.6, 1.2), sp + Vector3(0, 0.8, 0), Color(0.2, 0.25, 0.22), true, root)
		cyl(0.12, 0.05, sp + Vector3(-0.52, 1.0, 0), Color(0.75, 0.7, 0.5), false, root).rotation.z = PI / 2
	points["loot"] = [Vector3(209, 0, -44), Vector3(213, 0, -47), Vector3(219, 0, -45), Vector3(224, 0, -42)]
	points["walt"] = Vector3(185.5, 0, -31.5)
	points["workers"] = [Vector3(181, 0, -42), Vector3(194, 0, -46), Vector3(222, 0, -18)]
	points["terminal_door"] = Vector3(200, 0, -12)
	points["terminal_inside"] = Vector3(200, 0, -18)
	points["van_spawn"] = Vector3(196, 0, -3)
	points["heist_spawn"] = Vector3(200, 0, -6.5)
	points["guard_spawns"] = [Vector3(165, 0, 0), Vector3(168, 0, 6), Vector3(232, 0, 4), Vector3(236, 0, -4)]

## Rocco's: wainscot, menu board, framed photos, checkered tablecloths, chairs, Chianti bottles,
## a soda cooler and a ceiling fan. Warm light from the oven and two pendant lamps.
func _pizzeria_dressing(r: Node3D) -> void:
	var red = Color(0.62, 0.1, 0.08)
	box(Vector3(11.8, 1.1, 0.06), Vector3(0, 0.65, 7.2), Color(0.35, 0.18, 0.1), false, r)       # back wainscot
	for sx in [-5.85, 5.85]:
		box(Vector3(0.06, 1.1, 12.6), Vector3(sx, 0.65, 13.5), Color(0.35, 0.18, 0.1), false, r)
	# menu board over the counter
	box(Vector3(5.0, 1.5, 0.08), Vector3(2.4, 3.05, 7.25), Color(0.08, 0.07, 0.06), false, r)
	var mb = label("SLICE  .35     PIE  3.50\nSICILIAN  4.25     CALZONE  .85\nHERO  1.10     SODA  .25", Vector3(2.4, 2.85, 7.32), Color(0.95, 0.92, 0.8), 26, 0, r)
	mb.outline_size = 0
	label("ROCCO'S", Vector3(2.4, 3.5, 7.32), Color(1.0, 0.35, 0.2), 40, 0, r).outline_size = 0
	# framed photos on the side walls
	for i in 4:
		var pz = 10.0 + i * 2.4
		box(Vector3(0.04, 0.7, 0.55), Vector3(-5.8, 2.2, pz), Color(0.25, 0.18, 0.1), false, r)
		box(Vector3(0.05, 0.56, 0.42), Vector3(-5.78, 2.2, pz), Color(0.55, 0.5, 0.42).darkened(i * 0.1), false, r)
	# tables with checkered cloths, chairs, Chianti bottles
	var cloth = _tex_mat("floor_checker", 2.0, true)
	for tp in [Vector3(-3.5, 0, 16.5), Vector3(2.5, 0, 16.5), Vector3(-3.5, 0, 19.0)]:
		box(Vector3(1.1, 0.04, 1.1), tp + Vector3(0, 0.8, 0), cloth, false, r)
		box(Vector3(1.14, 0.18, 0.02), tp + Vector3(0, 0.7, 0.56), cloth, false, r)
		box(Vector3(1.14, 0.18, 0.02), tp + Vector3(0, 0.7, -0.56), cloth, false, r)
		box(Vector3(0.02, 0.18, 1.14), tp + Vector3(0.56, 0.7, 0), cloth, false, r)
		box(Vector3(0.02, 0.18, 1.14), tp + Vector3(-0.56, 0.7, 0), cloth, false, r)
		cyl(0.06, 0.78, tp + Vector3(0, 0.4, 0), Color(0.2, 0.2, 0.2), true, r)
		cyl(0.05, 0.22, tp + Vector3(0.25, 0.93, 0.1), Color(0.15, 0.3, 0.12), false, r, 8)
		cyl(0.07, 0.1, tp + Vector3(0.25, 0.87, 0.1), Color(0.75, 0.6, 0.35), false, r, 8)     # straw basket
		for cs in [-1, 1]:
			if cs > 0 and tp.x > 0.0:
				continue   # Frankie's seat
			var cp = tp + Vector3(0, 0, cs * 0.75)
			box(Vector3(0.42, 0.05, 0.42), cp + Vector3(0, 0.46, 0), red, false, r)
			box(Vector3(0.42, 0.5, 0.05), cp + Vector3(0, 0.72, cs * 0.2), Color(0.3, 0.15, 0.08), false, r)
			for lx in [-0.18, 0.18]:
				for lz in [-0.18, 0.18]:
					box(Vector3(0.03, 0.45, 0.03), cp + Vector3(lx, 0.23, lz), Color(0.25, 0.25, 0.27), false, r)
	# soda cooler with a lit front
	box(Vector3(1.0, 1.9, 0.7), Vector3(5.2, 0.95, 9.0), Color(0.75, 0.12, 0.1), true, r)
	box(Vector3(0.8, 1.2, 0.02), Vector3(5.2, 1.15, 9.36), Color(0.75, 0.9, 1.0), false, r, 0.0, 1.2)
	# counter top, register, pizzas under the glass
	box(Vector3(8.6, 0.06, 0.9), Vector3(-1.0, 1.13, 12.6), Color(0.6, 0.6, 0.62), false, r)
	box(Vector3(0.45, 0.3, 0.4), Vector3(2.6, 1.3, 12.6), Color(0.65, 0.6, 0.5), false, r)
	for px in [-4.0, -2.4, -0.8]:
		cyl(0.32, 0.03, Vector3(px, 1.18, 12.6), Color(0.85, 0.55, 0.2), false, r, 16)
		cyl(0.28, 0.035, Vector3(px, 1.185, 12.6), Color(0.8, 0.25, 0.1), false, r, 16)
	# pendant lamps and a ceiling fan
	for lp in [Vector3(-3.0, 3.4, 16.5), Vector3(3.0, 3.4, 16.5)]:
		box(Vector3(0.02, 0.8, 0.02), lp + Vector3(0, 0.45, 0), Color(0.1, 0.1, 0.1), false, r)
		cyl(0.25, 0.2, lp, Color(0.08, 0.2, 0.09), false, r, 12, 0.08)
		cyl(0.1, 0.05, lp - Vector3(0, 0.08, 0), Color(1, 0.9, 0.7), false, r, 8).material_override = Game.mat(Color(1, 0.9, 0.7), 3.0)
		var pl = light(lp - Vector3(0, 0.16, 0), Color(1.0, 0.82, 0.55), 1.2, 6, r)
		pl.shadow_enabled = true
	var fan = Node3D.new()
	fan.position = Vector3(0, 3.95, 12.0)
	r.add_child(fan)
	for a in 4:
		var bl = box(Vector3(1.1, 0.02, 0.16), Vector3(cos(a * PI / 2) * 0.55, 0, sin(a * PI / 2) * 0.55), Color(0.35, 0.2, 0.1), false, fan)
		bl.rotation.y = -a * PI / 2
	fan.add_to_group("spin")

## The Evergreen: brass foot rail, bar stools, mirror behind the bar, beer signs, framed fight
## posters, a cigarette machine and a pool table under a green lamp.
func _lounge_dressing(r: Node3D) -> void:
	var brass = Game.mat(Color(0.8, 0.6, 0.25), 0.0, 0.25, 0.9)
	box(Vector3(0.05, 0.05, 8.5), Vector3(-16.85, 0.3, 12.5), brass, false, r)
	box(Vector3(0.04, 1.2, 8.0), Vector3(-19.82, 2.3, 12.5), Game.mat(Color(0.55, 0.6, 0.62), 0.0, 0.05, 0.95), false, r)   # mirror
	for bs in [["SCHAEFFLER", Vector3(-19.78, 3.3, 9.5), Color(1, 0.2, 0.15)], ["BALLANTRY ALE", Vector3(-19.78, 3.3, 15.0), Color(0.3, 0.6, 1.0)]]:
		var bl = label(bs[0], bs[1], bs[2], 40, PI / 2, r)
		bl.shaded = false
	for i in 3:
		box(Vector3(0.6, 0.8, 0.04), Vector3(-15.0 + i * 3.0, 2.4, 7.25), Color(0.85, 0.8, 0.65), false, r)
		box(Vector3(0.5, 0.5, 0.05), Vector3(-15.0 + i * 3.0, 2.45, 7.26), Color(0.55, 0.15, 0.1).lerp(Color(0.1, 0.1, 0.3), i * 0.4), false, r)
	box(Vector3(0.8, 1.7, 0.5), Vector3(-7.6, 0.85, 8.0), Color(0.45, 0.4, 0.35), true, r)    # cigarette machine
	box(Vector3(0.6, 0.6, 0.02), Vector3(-7.6, 1.2, 8.26), Color(0.9, 0.85, 0.7), false, r, 0.0, 0.8)
	var felt = Color(0.08, 0.38, 0.18)
	box(Vector3(2.4, 0.2, 1.3), Vector3(-12.5, 0.82, 16.0), felt, false, r)
	box(Vector3(2.6, 0.12, 1.5), Vector3(-12.5, 0.9, 16.0), Color(0.3, 0.15, 0.07), false, r)
	box(Vector3(2.2, 0.7, 1.1), Vector3(-12.5, 0.38, 16.0), Color(0.3, 0.15, 0.07), true, r)
	box(Vector3(2.38, 0.02, 1.28), Vector3(-12.5, 0.93, 16.0), felt, false, r)
	for b in 6:
		var bc = [Color(0.9, 0.85, 0.7), Color(0.8, 0.1, 0.1), Color(0.1, 0.2, 0.7), Color(0.9, 0.7, 0.1), Color(0.05, 0.05, 0.05), Color(0.5, 0.1, 0.5)][b]
		var ball = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.03
		sm.height = 0.06
		ball.mesh = sm
		ball.material_override = Game.mat(bc, 0.0, 0.15)
		ball.position = Vector3(-13.2 + b * 0.25, 0.97, 15.8 + (b % 2) * 0.3)
		r.add_child(ball)
	var pl = light(Vector3(-12.5, 2.0, 16.0), Color(0.9, 1.0, 0.8), 1.4, 5, r)
	pl.shadow_enabled = true
	box(Vector3(1.6, 0.25, 0.6), Vector3(-12.5, 2.2, 16.0), Color(0.1, 0.35, 0.15), false, r)

# ======================================================================== road graph
func _rid(p: Vector3) -> int:
	var k = Vector2(p.x, p.z)
	if not road_ids.has(k):
		var id = road_ids.size()
		road_ids[k] = id
		astar.add_point(id, Vector3(p.x, 0, p.z))
	return road_ids[k]

func _link(a: Vector3, b: Vector3) -> void:
	astar.connect_points(_rid(a), _rid(b))

func _build_roads() -> void:
	for sz in STREETS_Z:
		for i in STREETS_X.size() - 1:
			_link(Vector3(STREETS_X[i], 0, sz), Vector3(STREETS_X[i + 1], 0, sz))
	for sx in STREETS_X:
		for i in STREETS_Z.size() - 1:
			_link(Vector3(sx, 0, STREETS_Z[i]), Vector3(sx, 0, STREETS_Z[i + 1]))
	_link(Vector3(90, 0, -30), Vector3(130, 0, -30))
	_link(Vector3(90, 0, 30), Vector3(130, 0, 30))
	var bz = [-90.0, -30.0, 10.0, 30.0, 90.0]
	for i in bz.size() - 1:
		_link(Vector3(130, 0, bz[i]), Vector3(130, 0, bz[i + 1]))
	_link(Vector3(130, 0, 10), Vector3(165, 0, 10))
	_link(Vector3(165, 0, 10), Vector3(205, 0, 10))
	_link(Vector3(205, 0, 10), Vector3(255, 0, 10))
	_link(Vector3(255, 0, 10), Vector3(255, 0, -40))

func nearest_road_node(p: Vector3) -> int:
	return astar.get_closest_point(Vector3(p.x, 0, p.z))

func random_road_node() -> int:
	var ids = astar.get_point_ids()
	return ids[rng.randi() % ids.size()]

## Lane-following waypoints (drive on the right) from a position to a road node.
func lane_path(from: Vector3, to_id: int) -> Array:
	var ids = astar.get_id_path(nearest_road_node(from), to_id)
	var pts: Array = []
	for i in ids.size() - 1:
		var a = astar.get_point_position(ids[i])
		var b = astar.get_point_position(ids[i + 1])
		var dir = (b - a).normalized()
		var right = dir.cross(Vector3.UP)
		var seg = a.distance_to(b)
		var inset: float = min(8.0, seg * 0.3)
		pts.append(a + dir * inset + right * 2.6)
		pts.append(b - dir * inset + right * 2.6)
	if pts.is_empty():
		pts.append(astar.get_point_position(to_id))
	return pts

func street_name(p: Vector3) -> String:
	var best_x = 0.0
	var dx = 1e9
	for sx in NAMES_X:
		if abs(p.x - sx) < dx:
			dx = abs(p.x - sx)
			best_x = sx
	var best_z = 0.0
	var dz = 1e9
	for sz in NAMES_Z:
		if abs(p.z - sz) < dz:
			dz = abs(p.z - sz)
			best_z = sz
	if p.x > 140.0:
		return "the Global Express terminal, Queens International"
	return "%s and %s" % [NAMES_Z[best_z], NAMES_X[best_x]]

var road_mat: StandardMaterial3D

func set_night(n: float) -> void:
	if road_mat:   # evening damp: the street picks up neon and headlight reflections
		road_mat.roughness = lerp(0.92, 0.62, n)
		road_mat.metallic_specular = lerp(0.35, 0.6, n)
	for m in building_mats:
		m.set_shader_parameter("night", n)
	for l in street_lights:
		l.visible = n > 0.3
	for m in night_emissives:
		m.emission_energy_multiplier = 0.2 + 4.0 * n

# ======================================================================== v0.4 Brooklyn housing stock
const SHOP_NAMES = [
	["LAUNDROMAT", Color(0.2, 0.5, 0.9)], ["SHOE REPAIR", Color(0.9, 0.8, 0.3)], ["DELICATESSEN", Color(0.95, 0.3, 0.2)],
	["PASTRY - CAFFE", Color(0.95, 0.85, 0.7)], ["LIQUORS", Color(1.0, 0.3, 0.3)], ["BAR & GRILL", Color(1.0, 0.35, 0.6)],
	["HARDWARE", Color(0.9, 0.9, 0.9)], ["FRUIT - VEGETABLES", Color(0.4, 0.9, 0.4)], ["CANDY - STATIONERY", Color(1.0, 0.6, 0.2)],
	["PORK STORE", Color(0.95, 0.3, 0.3)], ["FUNERAL HOME", Color(0.85, 0.85, 0.8)], ["RECORDS - TAPES", Color(0.9, 0.3, 0.9)],
	["BAKERY", Color(1.0, 0.85, 0.5)], ["LUNCHEONETTE", Color(0.3, 0.8, 1.0)], ["DRY CLEANERS", Color(0.6, 0.8, 1.0)],
	["TV REPAIR", Color(0.4, 1.0, 0.8)], ["OTB", Color(1.0, 0.9, 0.2)], ["SOCIAL CLUB", Color(0.85, 0.85, 0.85)],
	["FURNITURE", Color(0.9, 0.7, 0.4)], ["PHARMACY", Color(0.3, 0.9, 0.5)], ["BEAUTY SALON", Color(1.0, 0.5, 0.8)],
	["PIZZA", Color(1.0, 0.4, 0.2)], ["BARBER", Color(0.9, 0.2, 0.2)], ["JEWELRY - LOANS", Color(1.0, 0.85, 0.3)],
]
const OWNER_NAMES = ["DeLUCA'S", "KESSLER", "MARINO", "FISCHBEIN", "O'HARA'S", "GRECO", "ESPOSITO", "LEVINE", "CIRILLO", "TOMASSO",
	"WEISS", "CAPUTO", "FALCO", "BRODSKY", "RUSSO BROS.", "NAPOLI", "MANCUSO", "STERN", "ROMANO", "SAL'S"]
const GHOST_SIGNS = ["KESSLER'S FURNITURE\nEASY CREDIT", "DRINK FIZZ-O\nTHE 5 CENT COLA", "MORTON TRUNK & BAG CO.", "GRAND STORAGE\nFIREPROOF",
	"BROOKLYN BREWING\nLAGER BEER", "ZAZZI CIGARS\n2 FOR 5", "REX DRY GOODS\nWHOLESALE", "DIAMOND COAL & ICE"]

func _lot_style(style: String) -> String:
	var r = rng.randf()
	match style:
		"mixed_res":
			return "brownstone" if r < 0.45 else ("rowhouse" if r < 0.85 else "frame")
		"bayridge":
			return "rowhouse" if r < 0.45 else ("frame" if r < 0.85 else "brownstone")
		"mixed_city":
			return "tenement" if r < 0.7 else ("commercial" if r < 0.85 else "rowhouse")
	return style

## Shop sign board over a storefront: a name on a painted board, sometimes in neon.
func _shop_sign(x0: float, x1: float, zf: float, face: int) -> void:
	var w = x1 - x0
	if w < 4.0:
		return
	var pick = SHOP_NAMES[rng.randi() % SHOP_NAMES.size()]
	var txt: String = pick[0]
	if rng.randf() < 0.55 and not txt in ["OTB", "SOCIAL CLUB", "FUNERAL HOME"]:
		txt = OWNER_NAMES[rng.randi() % OWNER_NAMES.size()] + " " + txt
	if txt == "FUNERAL HOME":
		txt = OWNER_NAMES[rng.randi() % OWNER_NAMES.size()] + "\nFUNERAL HOME"
	var neon = rng.randf() < 0.4
	var board_c = [Color(0.08, 0.08, 0.1), Color(0.5, 0.08, 0.06), Color(0.1, 0.2, 0.12), Color(0.85, 0.82, 0.75), Color(0.12, 0.15, 0.3)][rng.randi() % 5]
	var cx = (x0 + x1) * 0.5
	var sb = box(Vector3(w - 0.6, 0.9, 0.15), Vector3(cx, 4.05, zf + face * 0.1), board_c, false)
	shop_signs.append(sb)
	var col: Color = pick[1] if neon else (Color(0.95, 0.92, 0.85) if board_c.v < 0.6 else Color(0.15, 0.1, 0.08))
	var l = label(txt, Vector3(cx, 4.05, zf + face * 0.19), col, int(clamp(w * 13.0, 60.0, 110.0)), 0.0 if face > 0 else PI)
	shop_signs.append(l)
	l.outline_size = 6 if neon else 0
	l.shaded = not neon
	if neon:
		l.modulate = col * 1.6
		neon_labels.append(l)
	# a quarter of the shops are closed up behind their roll-down gates
	if rng.randf() < 0.25:
		var g = box(Vector3(w - 1.0, 3.0, 0.1), Vector3(cx, 1.5, zf + face * 0.08), gate_mat, false)
		if rng.randf() < 0.5:
			var tags = ["MIKE 74", "LOCO", "DUKE 2", "SPIDER", "TONY B", "KOOL", "RICO 75", "SLY"]
			var tg = label(tags[rng.randi() % tags.size()], Vector3(cx + rng.randf_range(-1, 1), 1.4, zf + face * 0.15),
				[Color(1.0, 0.2, 0.3), Color(0.2, 0.6, 1.0), Color(0.1, 0.9, 0.4), Color(1.0, 0.9, 0.2)][rng.randi() % 4], 120, 0.0 if face > 0 else PI)
			tg.outline_size = 10
			tg.outline_modulate = Color(0.05, 0.05, 0.05)
	# produce stand on the sidewalk in front of the fruit stores
	if "FRUIT" in txt:
		for k in 3:
			var bx = cx - 1.5 + k * 1.5
			box(Vector3(1.2, 0.8, 0.9), Vector3(bx, 0.4, zf + face * 0.7), Color(0.4, 0.3, 0.2), false)
			box(Vector3(1.1, 0.15, 0.8), Vector3(bx, 0.85, zf + face * 0.7), [Color(0.8, 0.15, 0.1), Color(0.95, 0.6, 0.1), Color(0.3, 0.6, 0.15)][k], false)

var neon_labels = []
var shop_signs = []

## Story locations put up their own signs: take generic ones down around them.
func clear_signs_near(p: Vector3, r: float) -> void:
	for n in shop_signs:
		if is_instance_valid(n) and Vector2(n.position.x - p.x, n.position.z - p.z).length() < r:
			n.queue_free()

## 2-3 story brick row house with a full-height bay window, raised entry and aluminum door awning.
func _rowhouse(x0: float, x1: float, z0: float, z1: float, face: int) -> void:
	var m: ShaderMaterial = rowhouse_mats[rng.randi() % rowhouse_mats.size()]
	var floors = rng.randi_range(2, 3)
	var h = 1.1 + 3.0 * floors + 0.5
	var size = Vector3(x1 - x0, h, z1 - z0)
	var cx = (x0 + x1) * 0.5
	var cz = (z0 + z1) * 0.5
	box(size, Vector3(cx, h * 0.5, cz), m)
	map_buildings.append(Rect2(x0, z0, size.x, size.z))
	var trim_c = [Color(0.85, 0.83, 0.78), Color(0.35, 0.32, 0.3), Color(0.55, 0.5, 0.42)][rng.randi() % 3]
	# flat roof with a pressed-metal cornice
	box(Vector3(size.x + 0.3, 0.55, size.z + 0.3), Vector3(cx, h + 0.27, cz), trim_c.darkened(0.3), false)
	_roof_clutter(x0, x1, z0, z1, h + 0.55)
	if face == 0:
		return
	var zf = z1 if face > 0 else z0
	var bay_left = rng.randf() < 0.5
	var bw = min(3.4, size.x * 0.48)
	var bcx = (x0 + 0.4 + bw * 0.5) if bay_left else (x1 - 0.4 - bw * 0.5)
	# the bay: a three-sided projection all the way up
	var bd = 0.95
	box(Vector3(bw, h - 1.1, bd), Vector3(bcx, 1.1 + (h - 1.1) * 0.5, zf + face * bd * 0.5), m, false)
	box(Vector3(bw + 0.25, 0.35, bd + 0.2), Vector3(bcx, h + 0.1, zf + face * bd * 0.5), trim_c.darkened(0.3), false)
	box(Vector3(bw + 0.1, 1.1, bd + 0.05), Vector3(bcx, 0.55, zf + face * bd * 0.5), Color(0.45, 0.42, 0.4), false)
	# entry: three steps, a door, an aluminum awning
	var dcx = (x1 - 1.3) if bay_left else (x0 + 1.3)
	for i in 3:
		box(Vector3(1.6, 0.36, 0.9 - i * 0.28), Vector3(dcx, 0.18 + i * 0.36, zf + face * (0.45 - i * 0.14)), Color(0.55, 0.52, 0.5), i == 0)
	box(Vector3(1.1, 2.2, 0.08), Vector3(dcx, 1.1 + 1.1, zf + face * 0.05), [Color(0.35, 0.2, 0.1), Color(0.85, 0.85, 0.82), Color(0.15, 0.25, 0.18)][rng.randi() % 3], false)
	var aw_c = [Color(0.9, 0.9, 0.88), Color(0.3, 0.5, 0.3), Color(0.75, 0.6, 0.3)][rng.randi() % 3]
	var aw = box(Vector3(1.9, 0.06, 1.1), Vector3(dcx, 3.45, zf + face * 0.55), aw_c, false)
	aw.rotation.x = 0.25 * face
	for k in 4:
		box(Vector3(1.9, 0.02, 0.03), Vector3(dcx, 3.43 - k * 0.0, zf + face * (0.15 + k * 0.26)), aw_c.darkened(0.25), false)
	# railings and a low iron fence or chain link round the front yard
	var iron = Color(0.06, 0.06, 0.06)
	box(Vector3(0.04, 0.9, 0.9), Vector3(dcx - 0.8, 1.2, zf + face * 0.45), iron, false)
	box(Vector3(0.04, 0.9, 0.9), Vector3(dcx + 0.8, 1.2, zf + face * 0.45), iron, false)
	if rng.randf() < 0.5:
		box(Vector3(bw + 0.3, 0.7, 0.04), Vector3(bcx, 0.35, zf + face * 1.2), iron, false)

## Two-and-a-half story frame house: aluminum siding, a gable roof facing the street, and a front porch.
func _frame_house(x0: float, x1: float, z0: float, z1: float, face: int) -> void:
	var m: ShaderMaterial = siding_mats[rng.randi() % siding_mats.size()]
	var h = 1.0 + 3.0 * 2 + 0.3
	var size = Vector3(x1 - x0, h, z1 - z0)
	var cx = (x0 + x1) * 0.5
	var cz = (z0 + z1) * 0.5
	box(size, Vector3(cx, h * 0.5, cz), m)
	map_buildings.append(Rect2(x0, z0, size.x, size.z))
	# gable roof: ridge runs back from the street so the triangle faces the sidewalk
	var roof = MeshInstance3D.new()
	var pm = PrismMesh.new()
	pm.size = Vector3(size.x + 0.5, min(3.2, size.x * 0.45), size.z + 0.4)
	roof.mesh = pm
	roof.material_override = shingle_mat
	roof.position = Vector3(cx, h + pm.size.y * 0.5, cz)
	add_child(roof)
	if rng.randf() < 0.8:
		_antenna(Vector3(cx, h + pm.size.y - 0.1, cz + rng.randf_range(-2.0, 2.0)))
	if face == 0:
		return
	var zf = z1 if face > 0 else z0
	# gable end wall + attic window
	var gable = MeshInstance3D.new()
	var gm = PrismMesh.new()
	gm.size = Vector3(size.x, pm.size.y * 0.92, 0.12)
	gable.mesh = gm
	gable.material_override = m
	gable.position = Vector3(cx, h + gm.size.y * 0.5, zf + face * 0.21)
	add_child(gable)
	box(Vector3(0.9, 0.9, 0.06), Vector3(cx, h + 0.9, zf + face * 0.3), Color(0.1, 0.12, 0.14), false)
	box(Vector3(1.05, 1.05, 0.04), Vector3(cx, h + 0.9, zf + face * 0.27), Color(0.92, 0.92, 0.9), false)
	# porch across the front: deck, posts, roof, steps
	var pd = 2.0
	var wood = Color(0.9, 0.9, 0.86) if rng.randf() < 0.6 else Color(0.35, 0.25, 0.18)
	box(Vector3(size.x - 0.2, 0.25, pd), Vector3(cx, 0.85, zf + face * pd * 0.5), Color(0.45, 0.42, 0.4), true)
	box(Vector3(size.x - 0.2, 0.15, pd + 0.2), Vector3(cx, 3.45, zf + face * pd * 0.5), wood.darkened(0.1), false)
	for k in 3:
		var px = x0 + 0.3 + k * (size.x - 0.6) / 2.0
		box(Vector3(0.16, 2.5, 0.16), Vector3(px, 2.2, zf + face * (pd - 0.15)), wood, false)
	box(Vector3(size.x - 0.4, 0.06, 0.06), Vector3(cx, 1.85, zf + face * (pd - 0.15)), wood, false)
	for i in 3:
		box(Vector3(1.4, 0.28, 0.35), Vector3(cx, 0.14 + i * 0.28, zf + face * (pd + 0.5 - i * 0.3)), Color(0.5, 0.48, 0.46), false)
	box(Vector3(1.0, 2.1, 0.06), Vector3(cx + size.x * 0.25, 1.0 + 1.05, zf + face * 0.04), Color(0.3, 0.18, 0.1), false)

## Faded painted advertisement on a tall blank side wall.
func _ghost_sign(x: float, z0: float, z1: float, h: float, side: int) -> void:
	var txt: String = GHOST_SIGNS[rng.randi() % GHOST_SIGNS.size()]
	var l = label(txt, Vector3(x + side * 0.03, h * 0.62, (z0 + z1) * 0.5), Color(0.92, 0.88, 0.75, 0.55), 260, PI / 2 * side)
	l.outline_size = 0
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED


## Chimneys, vent stacks and the forest of 1970s TV antennas on every roof.
func _roof_clutter(x0: float, x1: float, z0: float, z1: float, top: float) -> void:
	if rng.randf() < 0.6:
		var cxp = rng.randf_range(x0 + 0.8, x1 - 0.8)
		var czp = rng.randf_range(z0 + 1.0, z1 - 1.0)
		box(Vector3(0.7, 1.4, 0.9), Vector3(cxp, top + 0.7, czp), Color(0.42, 0.22, 0.16), false)
		box(Vector3(0.8, 0.12, 1.0), Vector3(cxp, top + 1.45, czp), Color(0.3, 0.28, 0.26), false)
	if rng.randf() < 0.75:
		_antenna(Vector3(rng.randf_range(x0 + 1.0, x1 - 1.0), top, rng.randf_range(z0 + 1.5, z1 - 1.5)))
	if rng.randf() < 0.3:
		cyl(0.12, 1.0, Vector3(rng.randf_range(x0 + 1.0, x1 - 1.0), top + 0.5, rng.randf_range(z0 + 1.0, z1 - 1.0)), Color(0.5, 0.5, 0.52), false, null, 6)

func _antenna(base: Vector3) -> void:
	var c = Color(0.55, 0.56, 0.58)
	var mh = rng.randf_range(2.0, 3.6)
	box(Vector3(0.05, mh, 0.05), base + Vector3(0, mh * 0.5, 0), c, false)
	var rot = rng.randf_range(0, PI)
	var n = rng.randi_range(3, 5)
	for k in n:
		var w = 1.6 - k * 0.2
		box(Vector3(w, 0.03, 0.03), base + Vector3(0, mh - k * 0.3, 0), c, false, null, rot)
	box(Vector3(0.03, 0.03, 1.2), base + Vector3(0, mh - 0.1, 0), c, false, null, rot)


func _trash_pile(p: Vector3, r: RandomNumberGenerator) -> void:
	var n = r.randi_range(3, 7)
	for i in n:
		var mi = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.6
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = Game.mat([Color(0.04, 0.04, 0.045), Color(0.08, 0.12, 0.08), Color(0.05, 0.05, 0.06)][r.randi() % 3], 0.0, 0.25)
		mi.position = p + Vector3(r.randf_range(-0.8, 0.8), 0.25 + (0.3 if i > 3 else 0.0), r.randf_range(-0.5, 0.5))
		mi.scale = Vector3(r.randf_range(0.8, 1.2), r.randf_range(0.8, 1.1), r.randf_range(0.8, 1.2))
		mi.rotation.y = r.randf() * TAU
		add_child(mi)
	if r.randf() < 0.5:
		cyl(0.3, 0.85, p + Vector3(1.2, 0.42, 0), Color(0.45, 0.45, 0.47), false, null, 10)
