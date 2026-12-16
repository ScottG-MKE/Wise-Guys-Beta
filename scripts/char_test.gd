extends Node3D
## Dev scene: lines up the cast for a screenshot. Run: godot res://scenes/char_test.tscn -- --out=/tmp/x.png
const Humanoid = preload("res://scripts/humanoid.gd")
const M = preload("res://scripts/main.gd")

func _ready() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.37, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we = WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.7, 0); sun.light_energy = 0.9; sun.shadow_enabled = true; add_child(sun)
	var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; add_child(fl)
	var names = ["Johnny", "Bobby", "Frankie"]
	var looks = []
	for n in names:
		looks.append(M.LOOKS[n])
	looks.append({"coat": Color(0.35, 0.5, 0.75), "dress": true, "hair": Color(0.35, 0.2, 0.1), "hair_style": "long", "tie_on": false, "height": 0.95, "skin": Color(0.93, 0.76, 0.66)})
	looks.append({"coat": Color(0.1, 0.13, 0.3), "pants": Color(0.08, 0.1, 0.22), "hat": "cop", "hat_color": Color(0.08, 0.1, 0.22), "tie": Color(0.05, 0.05, 0.1), "shirt": Color(0.3, 0.4, 0.7), "hair_style": "slick", "mustache": true})
	looks.append({"coat": Color(0.15, 0.15, 0.15), "shirt": Color(0.9, 0.9, 0.9), "tie": Color(0.6, 0.5, 0.1), "hair_style": "slick", "hair": Color(0.1, 0.1, 0.1), "bulk": 1.35, "height": 1.05, "hat": "fedora", "hat_color": Color(0.12, 0.12, 0.12)})
	if "--rocco" in OS.get_cmdline_user_args():
		looks[5] = {"outfit": "shirt", "coat": Color(0.95, 0.95, 0.95), "shirt": Color(0.95, 0.95, 0.95), "tie_on": false, "hair_style": "curly", "hair": Color(0.15, 0.12, 0.1), "mustache": true, "bulk": 1.25}
	var poses = ["normal", "aim", "normal", "normal", "hands_up", "normal"]
	var hs = []
	for i in looks.size():
		var h = Humanoid.new()
		add_child(h)
		h.setup(looks[i])
		h.position = Vector3((i - 2.5) * 0.9, 0, 0)
		h.rotation.y = PI   # face the camera (+Z)
		h.pose = poses[i]
		hs.append(h)
		if "--ids" in OS.get_cmdline_user_args():
			for mi in h._meshes(h.model):
				if mi.name.begins_with("body"): mi.material_override.set_shader_parameter("debug_ids", 1.0)
		if i == 1:
			h.gun.visible = true
	var cam = Camera3D.new(); add_child(cam)
	var close = "--close" in OS.get_cmdline_user_args()
	cam.position = Vector3(-2.2, 1.68, 1.1) if close else Vector3(0, 1.2, 5.6)
	if "--side" in OS.get_cmdline_user_args():
		cam.position = Vector3(-5.0, 1.1, 0.3)
		cam.fov = 22
	cam.fov = 35 if close else 48
	var cx = -2.25
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--idx="):
			cx = (int(a.substr(6)) - 2.5) * 0.9
	if close:
		cam.position.x = cx + 0.05
		cam.position.y = 1.62 * (1.05 if cx > 2 else 1.0) + 0.06
	cam.look_at(Vector3(cx, 1.62 * (1.05 if cx > 2 else 1.0), 0) if close else (Vector3(-2.25, 1.0, 0) if "--side" in OS.get_cmdline_user_args() else Vector3(0, 0.95, 0)))
	var walk = "--walk" in OS.get_cmdline_user_args()
	for f in 40:
		for h in hs:
			h.animate(3.5 if walk else 0.0, 0.016)
		await get_tree().process_frame
	if "--dbg" in OS.get_cmdline_user_args():
		var h = hs[4]; var sk = h.skel
		print("skel xform ", sk.transform, " parent ", sk.get_parent().name, " ", sk.get_parent().transform)
		for b in ["upperarm01.L", "lowerarm01.L", "upperarm02.L", "shoulder01.L", "clavicle.L", "root"]:
			print(b, " rest ", sk.get_bone_rest(sk.find_bone(b)), " pose ", sk.get_bone_pose_rotation(sk.find_bone(b)))
		print("rest_dir ", h.rest_dir["upperarm01.L"])
		var a = sk.get_bone_global_pose(sk.find_bone("upperarm01.L")).origin
		var b2 = sk.get_bone_global_pose(sk.find_bone("lowerarm01.L")).origin
		print("posed dir ", (b2 - a).normalized())
	var out = "/tmp/chars.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
