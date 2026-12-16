extends Node3D
## A person: CC0 MakeHuman-based body (see tools/gen_chars.py) dressed by the outfit shader and
## posed procedurally on its skeleton. Origin at the feet, facing -Z.

const BODIES = {
	"male_a": preload("res://models/chars/male_a.glb"),
	"male_b": preload("res://models/chars/male_b.glb"),
	"male_c": preload("res://models/chars/male_c.glb"),
	"male_heavy": preload("res://models/chars/male_heavy.glb"),
	"female_a": preload("res://models/chars/female_a.glb"),
}
const OUTFIT = preload("res://scripts/outfit.gdshader")
const HAIR = preload("res://scripts/hair.gdshader")
const EYE = preload("res://scripts/eye.gdshader")
static var _masks = {}
static var _eye_mat: ShaderMaterial

var gun: Node3D
var status_label: Label3D
var t = 0.0
var pose = "normal"   # normal, aim, hands_up, dead, sit, carried
var body = "male_a"
var model: Node3D
var skel: Skeleton3D
var B = {}            # bone name -> index
var rest_dir = {}     # bone -> model-space rest direction to its child
var punch_t = 0.0
var talk_t = 0.0
var head_y = 1.7
var _aim_blend = 0.0
var _up_blend = 0.0
var body_mat: ShaderMaterial
var outfit = "suit"   # suit, leather, shirt
var look_at_pt = null  # global point the head turns toward (conversations)
var _look = Vector2.ZERO

func _pick_body(cfg: Dictionary) -> String:
	if cfg.has("body"):
		return cfg["body"]
	if cfg.get("dress", false):
		return "female_a"
	if float(cfg.get("bulk", 1.0)) >= 1.2:
		return "male_heavy"
	if float(cfg.get("height", 1.0)) < 0.96:
		return "male_c"
	var hc: Color = cfg.get("hair", Color(0.12, 0.08, 0.05))
	if cfg.get("glasses", false) or hc.v > 0.35 or float(cfg.get("bulk", 1.0)) > 1.05:
		return "male_b"
	return ["male_a", "male_b", "male_c"][abs(str(cfg).hash()) % 3]

func setup(cfg: Dictionary) -> void:
	body = _pick_body(cfg)
	model = BODIES[body].instantiate()
	model.rotation.y = PI          # MakeHuman faces +Z, the game faces -Z
	var sc = float(cfg.get("height", 1.0))
	sc = 1.0 + (sc - 1.0) * 0.6
	model.scale = Vector3.ONE * sc
	add_child(model)
	skel = _find_skel(model)
	for i in skel.get_bone_count():
		B[skel.get_bone_name(i)] = i
	head_y = skel.get_bone_global_rest(B["head"]).origin.y * sc
	for pair in [["upperarm01.L", "lowerarm01.L"], ["upperarm01.R", "lowerarm01.R"], ["lowerarm01.L", "wrist.L"], ["lowerarm01.R", "wrist.R"],
			["upperleg01.L", "lowerleg01.L"], ["upperleg01.R", "lowerleg01.R"]]:
		rest_dir[pair[0]] = (skel.get_bone_global_rest(B[pair[1]]).origin - skel.get_bone_global_rest(B[pair[0]]).origin).normalized()

	var hs: String = cfg.get("hair_style", "slick")
	hs = {"bald": "balding", "": "slick"}.get(hs, hs)
	var hats = cfg.get("hat", "")
	var has_hair_mesh = false
	for mi in _meshes(model):
		var nm: String = mi.name
		if nm.begins_with("body"):
			var m = ShaderMaterial.new()
			m.shader = OUTFIT
			m.set_shader_parameter("mask", _mask(body))
			m.set_shader_parameter("skin", cfg.get("skin", Color(0.87, 0.68, 0.55)))
			var coat: Color = cfg.get("coat", Color(0.35, 0.25, 0.2))
			m.set_shader_parameter("jacket", coat)
			m.set_shader_parameter("shirt", cfg.get("shirt", Color(0.88, 0.86, 0.8)))
			m.set_shader_parameter("tie", cfg.get("tie", Color(0.5, 0.1, 0.1)))
			m.set_shader_parameter("pants", cfg.get("pants", coat.darkened(0.15) if cfg.get("dress", false) else Color(0.2, 0.2, 0.22)))
			m.set_shader_parameter("hair", cfg.get("hair", Color(0.12, 0.08, 0.05)))
			m.set_shader_parameter("wide_collar", 0.0 if cfg.get("tie_on", true) else 1.0)
			m.set_shader_parameter("stubble", 0.0 if body == "female_a" else (0.75 if cfg.get("mustache", false) else 0.5))
			m.set_shader_parameter("pinstripe", 1.0 if cfg.get("pinstripe", false) else 0.0)
			m.set_shader_parameter("plaid", 1.0 if cfg.get("plaid", false) else 0.0)
			if cfg.get("dress", false):
				m.set_shader_parameter("pants", coat)
				m.set_shader_parameter("shoes", Color(0.3, 0.05, 0.05))
			if hats == "ski":
				m.set_shader_parameter("skin", cfg.get("hat_color", Color(0.2, 0.1, 0.08)))
				m.set_shader_parameter("hair", cfg.get("hat_color", Color(0.2, 0.1, 0.08)))
				m.set_shader_parameter("stubble", 0.0)
			mi.material_override = m
			body_mat = m
		elif nm.begins_with("hair_"):
			var want = nm.substr(5)
			mi.visible = want == hs and hats != "ski"
			if mi.visible:
				has_hair_mesh = true
				var hm = ShaderMaterial.new()
				hm.shader = HAIR
				hm.set_shader_parameter("hair", cfg.get("hair", Color(0.12, 0.08, 0.05)))
				hm.set_shader_parameter("shine", 0.8 if hs in ["slick", "pompadour"] else 0.3)
				mi.material_override = hm
		elif nm.begins_with("skirt"):
			var sm = StandardMaterial3D.new()
			sm.albedo_color = cfg.get("coat", Color(0.35, 0.5, 0.75))
			sm.roughness = 0.8
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = sm
		elif nm.begins_with("eyes"):
			if _eye_mat == null:
				_eye_mat = ShaderMaterial.new()
				_eye_mat.shader = EYE
			mi.material_override = _eye_mat
			mi.visible = hats != "ski"
	if not has_hair_mesh and hats != "ski":
		for mi in _meshes(model):
			if mi.name.begins_with("hair_"):
				mi.visible = true
				var hm = ShaderMaterial.new()
				hm.shader = HAIR
				hm.set_shader_parameter("hair", cfg.get("hair", Color(0.12, 0.08, 0.05)))
				mi.material_override = hm
				break

	_dress(cfg)

	# head props (hats, glasses, mustache) ride on the head bone
	var ha = BoneAttachment3D.new()
	ha.bone_name = "head"
	skel.add_child(ha)
	var hr = skel.get_bone_global_rest(B["head"]).origin
	var eye_off = 0.04   # eyes sit this far above the head joint (measured from the eye meshes)
	var top = Node3D.new()
	ha.add_child(top)
	var hat_dy = -0.055 if body == "male_heavy" else 0.0   # the heavy body has a lower crown
	var hat_c: Color = cfg.get("hat_color", Color(0.1, 0.12, 0.25))
	if hats == "cop":
		var cyl = CylinderMesh.new(); cyl.top_radius = 0.125; cyl.bottom_radius = 0.105; cyl.height = 0.1
		_prop(top, cyl, Vector3(0, 0.2 + hat_dy, -0.015), hat_c, 0.6)
		var visor = CylinderMesh.new(); visor.top_radius = 0.07; visor.bottom_radius = 0.07; visor.height = 0.012
		var v = _prop(top, visor, Vector3(0, 0.16 + hat_dy, 0.1), Color(0.04, 0.04, 0.04), 0.2)
		v.scale = Vector3(1.4, 1, 0.9)
		var badge = BoxMesh.new(); badge.size = Vector3(0.035, 0.04, 0.01)
		_prop(top, badge, Vector3(0, 0.205 + hat_dy, 0.112), Color(0.9, 0.8, 0.35), 0.2, 0.9)
	elif hats == "fedora":
		var brim = CylinderMesh.new(); brim.top_radius = 0.19; brim.bottom_radius = 0.2; brim.height = 0.012
		_prop(top, brim, Vector3(0, 0.165 + hat_dy, -0.01), hat_c, 0.7)
		var crown = CylinderMesh.new(); crown.top_radius = 0.09; crown.bottom_radius = 0.115; crown.height = 0.11
		_prop(top, crown, Vector3(0, 0.22 + hat_dy, -0.01), hat_c, 0.7)
		var band = CylinderMesh.new(); band.top_radius = 0.116; band.bottom_radius = 0.116; band.height = 0.025
		_prop(top, band, Vector3(0, 0.18 + hat_dy, -0.01), hat_c.darkened(0.6), 0.5)
	if cfg.get("glasses", false):
		var fr = BoxMesh.new(); fr.size = Vector3(0.13, 0.008, 0.008)
		_prop(top, fr, Vector3(0, eye_off + 0.012, 0.113), Color(0.05, 0.05, 0.05), 0.3)
		for sd in [-1, 1]:
			var ln = BoxMesh.new(); ln.size = Vector3(0.05, 0.035, 0.004)
			_prop(top, ln, Vector3(sd * 0.032, eye_off, 0.112), Color(0.85, 0.9, 0.95, 0.12), 0.05)
	if cfg.get("mustache", false):
		# a full 70s mustache: a thick bar across the lip with ends that droop toward the jaw
		var mu = CapsuleMesh.new(); mu.radius = 0.011; mu.height = 0.05
		var mcol = cfg.get("hair", Color(0.1, 0.08, 0.05))
		var mm = _prop(top, mu, Vector3(0, eye_off - 0.062, 0.108), mcol, 0.85)
		mm.rotation.z = PI / 2
		mm.scale = Vector3(0.6, 1, 0.8)
		for sd in [-1, 1]:
			var me = CapsuleMesh.new(); me.radius = 0.008; me.height = 0.03
			var mx = _prop(top, me, Vector3(sd * 0.026, eye_off - 0.07, 0.1), mcol, 0.85)
			mx.rotation.z = sd * 0.5
			mx.scale = Vector3(0.7, 1, 0.8)

	# gun in the right hand
	var wa = BoneAttachment3D.new()
	wa.bone_name = "wrist.R"
	skel.add_child(wa)
	gun = Node3D.new()
	wa.add_child(gun)
	var fwd: Vector3 = rest_dir["lowerarm01.R"]
	var upv = (Vector3.UP - fwd * fwd.dot(Vector3.UP)).normalized()
	gun.transform = Transform3D(Basis(fwd.cross(upv).normalized(), upv, fwd), fwd * 0.085 + upv * 0.0)
	var g1 = BoxMesh.new(); g1.size = Vector3(0.028, 0.045, 0.17)
	_prop(gun, g1, Vector3(0, 0.0, 0.05), Color(0.08, 0.08, 0.09), 0.35, 0.8)
	var g2 = BoxMesh.new(); g2.size = Vector3(0.026, 0.09, 0.04)
	var gr = _prop(gun, g2, Vector3(0, -0.04, -0.01), Color(0.22, 0.13, 0.07), 0.6)
	gr.rotation.x = -0.25
	gun.visible = false

	status_label = Label3D.new()
	status_label.position = Vector3(0, head_y + 0.45, 0)
	status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_label.font_size = 64
	status_label.pixel_size = 0.004
	status_label.outline_size = 12
	status_label.no_depth_test = true
	add_child(status_label)
	_apply_pose(0.0, 0.016)

func _prop(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rough := 0.7, metal := 0.0) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = Game.mat(color, 0.0, rough, metal)
	parent.add_child(mi)
	return mi

static func _mask(b: String) -> Texture2D:
	if not _masks.has(b):
		_masks[b] = load("res://models/chars/%s_mask.png" % b)
	return _masks[b]

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s = _find_skel(c)
		if s:
			return s
	return null

func _meshes(n: Node, out := []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

func set_status(text: String, color := Color(1, 0.85, 0.3)) -> void:
	if status_label:
		status_label.text = text
		status_label.modulate = color

func punch() -> void:
	punch_t = 0.3

## Point between the eyes, following the skeleton (works seated, standing, turning).
func eye_pos() -> Vector3:
	if skel == null:
		return global_position + Vector3(0, head_y + 0.07, 0)
	var o: Vector3 = skel.get_bone_global_pose(B["head"]).origin
	return skel.global_transform * (o + Vector3(0, 0.075, 0.07))

func talk(secs: float) -> void:
	talk_t = secs

# ------------------------------------------------------------------ posing
func _rot(bone: String, q: Quaternion) -> void:
	if B.has(bone):
		skel.set_bone_pose_rotation(B[bone], q)

func _aim_limb(bone: String, dir: Vector3) -> Quaternion:
	return Quaternion(rest_dir[bone], dir.normalized())

func animate(speed: float, delta: float) -> void:
	if pose == "dead" or pose == "carried" or skel == null:
		return
	_apply_pose(speed, delta)

func _apply_pose(speed: float, delta: float) -> void:
	t += delta * (2.0 + speed * 1.55)
	var amt: float = clamp(speed / 4.0, 0.0, 1.0)
	var run: float = clamp((speed - 4.0) / 3.0, 0.0, 1.0)
	var s = sin(t)
	_aim_blend = move_toward(_aim_blend, 1.0 if pose == "aim" else 0.0, delta * 8.0)
	_up_blend = move_toward(_up_blend, 1.0 if pose == "hands_up" else 0.0, delta * 6.0)
	punch_t = max(punch_t - delta, 0.0)
	# legs (model space: +Z is forward; negative X-rotation swings a leg forward)
	var X = Vector3.RIGHT
	if pose == "sit":
		for sd in ["L", "R"]:
			_rot("upperleg01." + sd, Quaternion(X, -1.45))
			_rot("lowerleg01." + sd, Quaternion(X, 1.45))
			_rot("foot." + sd, Quaternion.IDENTITY)
	else:
		var A = 0.45 + run * 0.25
		for k in 2:
			var sd = ["L", "R"][k]
			var ph = s if k == 0 else -s
			var c = cos(t) if k == 0 else -cos(t)
			_rot("upperleg01." + sd, Quaternion(X, -ph * A * amt))
			_rot("lowerleg01." + sd, Quaternion(X, max(c, 0.0) * (0.7 + run * 0.6) * amt + 0.05))
			_rot("foot." + sd, Quaternion(X, -max(-c, 0.0) * 0.25 * amt))
	# hips and spine bob/twist
	var bob = abs(cos(t)) * 0.03 * amt
	skel.set_bone_pose_position(B["root"], skel.get_bone_rest(B["root"]).origin + Vector3(0, -bob - (0.42 if pose == "sit" else 0.0), 0))
	_rot("spine05", Quaternion(Vector3.UP, s * 0.08 * amt) * Quaternion(X, (0.12 * run) * amt))
	_rot("spine03", Quaternion(Vector3.UP, -s * 0.06 * amt))
	# arms: each arm gets an upper-arm direction and a forearm direction in model space
	for k in 2:
		var sd = ["L", "R"][k]
		var side = 1.0 if sd == "L" else -1.0
		var hang = Vector3(side * 0.16, -1, -0.03).normalized()
		var swing = (-s if k == 0 else s) * (0.35 + run * 0.4) * amt
		var dir = hang.rotated(X, -swing)
		var fdir = dir.rotated(X, -0.3 - 0.9 * run * amt)
		if _aim_blend > 0.0:
			# two-handed pistol grip, arms out toward the target
			var ad = Vector3(0.04, 0.12, 1.0) if sd == "R" else Vector3(-0.45, 0.0, 1.0)
			var af = Vector3(0.0, 0.1, 1.0) if sd == "R" else Vector3(-0.75, 0.15, 1.0)
			dir = dir.slerp(ad.normalized(), _aim_blend)
			fdir = fdir.slerp(af.normalized(), _aim_blend)
		if _up_blend > 0.0:
			dir = dir.slerp(Vector3(side * 0.5, 1.0, 0.05).normalized(), _up_blend)
			fdir = fdir.slerp(Vector3(side * 0.05, 1.0, 0.1).normalized(), _up_blend)
		if sd == "R" and punch_t > 0.0:
			var p = sin(punch_t / 0.3 * PI)
			dir = dir.slerp(Vector3(-0.05, 0.15, 1.0).normalized(), p)
			fdir = fdir.slerp(Vector3(-0.1, 0.15, 1.0).normalized(), p)
		if pose == "sit":
			dir = Vector3(side * 0.15, -0.6, 0.75).normalized()
			fdir = Vector3(side * 0.05, -0.25, 1.0).normalized()
		var qu = _aim_limb("upperarm01." + sd, dir)
		_rot("upperarm01." + sd, qu)
		_rot("lowerarm01." + sd, Quaternion(rest_dir["lowerarm01." + sd], (qu.inverse() * fdir).normalized()))
	# head: slight look-around when idle, jaw moves while talking
	var want = Vector2(sin(t * 0.13) * 0.15 * (1.0 - amt), 0.0)
	if look_at_pt != null:
		var hp: Vector3 = global_transform * Vector3(0, head_y, 0)
		var d: Vector3 = global_transform.basis.inverse() * (look_at_pt - hp)
		want = Vector2(clamp(atan2(-d.x, -d.z), -1.0, 1.0), clamp(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.45))
	_look = _look.lerp(want, min(delta * 5.0, 1.0))
	_rot("neck02", Quaternion(Vector3.UP, _look.x * 0.6) * Quaternion(X, -_look.y * 0.5))
	_rot("head", Quaternion(Vector3.UP, _look.x * 0.4) * Quaternion(X, -_look.y * 0.5))
	talk_t = max(talk_t - delta, 0.0)
	var jaw = 0.0
	if talk_t > 0.0:
		jaw = 0.05 + 0.06 * abs(sin(t * 7.3) * sin(t * 2.9 + 1.0))
	_rot("jaw", Quaternion(X, jaw))

func set_dead() -> void:
	pose = "dead"
	rotation.x = -PI / 2
	position.y = 0.15
	if skel:
		var X = Vector3.RIGHT
		_rot("upperleg01.L", Quaternion(X, 0.1))
		_rot("upperleg01.R", Quaternion(X, -0.15) * Quaternion(Vector3.FORWARD, 0.2))
		_rot("lowerleg01.L", Quaternion(X, 0.3))
		_rot("upperarm01.L", _aim_limb("upperarm01.L", Vector3(0.9, 0.3, 0.1)))
		_rot("upperarm01.R", _aim_limb("upperarm01.R", Vector3(-0.8, 0.5, 0.0)))
		_rot("lowerarm01.R", Quaternion(X, -0.7))
		_rot("neck02", Quaternion(Vector3.UP, 0.6))
	gun.visible = false
	set_status("")


## Men wear real garment meshes (jacket, lapels, collar, trousers) generated with the body.
func _dress(cfg: Dictionary) -> void:
	outfit = cfg.get("outfit", "leather" if cfg.get("leather", false) else ("shirt" if cfg.get("no_jacket", false) else "suit"))
	var tie_on: bool = cfg.get("tie_on", true)
	var show = {
		"garment_jacket_suit": outfit == "suit",
		"garment_lapels": outfit == "suit",
		"garment_jacket_leather": outfit == "leather",
		"garment_collar_leather": outfit == "leather",
		"garment_collar_tie": outfit != "leather" and tie_on,
		"garment_collar_wide": outfit != "leather" and not tie_on,
		"garment_pants": true,
	}
	for mi in _meshes(model):
		var nm: String = mi.name
		if not nm.begins_with("garment_"):
			continue
		mi.visible = show.get(nm, false) and body_mat != null
		if not mi.visible:
			continue
		var g: ShaderMaterial = body_mat.duplicate()
		var fid = 1
		if nm.begins_with("garment_collar_wide") or nm.begins_with("garment_collar_tie"):
			fid = 2
		elif nm == "garment_pants":
			fid = 4
		g.set_shader_parameter("force_id", fid)
		if nm in ["garment_lapels", "garment_collar_wide", "garment_collar_tie", "garment_collar_leather"]:
			g.set_shader_parameter("use_mask_ao", 0.0)
		if outfit == "leather" and fid == 1:
			g.set_shader_parameter("leather", 1.0)
			g.set_shader_parameter("jacket", cfg.get("leather_color", cfg.get("coat", Color(0.09, 0.06, 0.045))))
		mi.material_override = g
	if body_mat and body != "female_a":
		var hb = 4
		if outfit == "suit": hb |= 1
		elif outfit == "leather": hb |= 2
		body_mat.set_shader_parameter("hide_bits", hb)
