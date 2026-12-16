extends Node3D
func _ready():
	var m = load("res://models/chars/male_a.glb").instantiate()
	add_child(m)
	var only = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.visible = only == "" or mi.name == only
	var cam = Camera3D.new(); add_child(cam)
	cam.position = Vector3(0, 1.1, 3.2); cam.look_at(Vector3(0, 1.0, 0))
	var l = DirectionalLight3D.new(); add_child(l); l.rotation = Vector3(-0.6, 0.5, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/garm.png")
	get_tree().quit()
