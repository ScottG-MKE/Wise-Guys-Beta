extends Node3D
## Third-person camera. On foot it sits over the right shoulder and follows tightly (no
## floaty lag), zooms in when aiming, and can softly lock onto targets (auto-aim setting).
## In a car it becomes a chase cam that swings in behind you.
## V toggles first person (remembered separately on foot and in the car). In the car you sit
## behind the wheel and can glance around with the mouse; the view settles back to the road.

var target: Node3D
var yaw = 0.0
var pitch = -0.18
var arm: SpringArm3D
var cam: Camera3D
var aiming = false
var mouse_idle = 0.0
var shake = 0.0
var aim_target = null       # node the auto-aim is holding
var _was_aiming = false
var fp_foot = false
var fp_car = false
var _fp_off = Vector2.ZERO       # glance offset in the driver's seat
var _hidden_node = null
var _hidden_meshes = []
var _interior_car = null
var viewmodel: Node3D
const FP_LAYER = 1 << 10
var _recenter_t = 0.0
var _recenter_to = Vector2.ZERO   # (yaw, pitch)
var _focus_lbl = ""

const BASE_SENS = 0.0022

func _ready() -> void:
	arm = SpringArm3D.new()
	arm.spring_length = 3.6
	arm.collision_mask = 1
	arm.margin = 0.25
	var s = SphereShape3D.new()
	s.radius = 0.25
	arm.shape = s
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 1200.0
	arm.add_child(cam)
	cam.current = true
	_build_viewmodel()

func _build_viewmodel() -> void:
	## A .38 in your right hand: barrel, cylinder, frame, wood grip, hand and cuff.
	viewmodel = Node3D.new()
	cam.add_child(viewmodel)
	viewmodel.position = Vector3(0.24, -0.22, -0.55)
	var blue = Color(0.09, 0.09, 0.1)
	var parts = [
		["box", Vector3(0.026, 0.034, 0.12), Vector3(0, 0.012, -0.1), blue, 0.3, 0.85],          # frame top / barrel shroud
		["cyl", Vector3(0.011, 0.0, 0.1), Vector3(0, 0.006, -0.14), blue, 0.25, 0.9],            # barrel
		["cyl", Vector3(0.022, 0.0, 0.042), Vector3(0, -0.004, -0.045), blue, 0.3, 0.85],        # cylinder
		["box", Vector3(0.024, 0.03, 0.05), Vector3(0, 0.004, 0.0), blue, 0.3, 0.85],            # frame
		["box", Vector3(0.028, 0.085, 0.034), Vector3(0, -0.045, 0.028), Color(0.3, 0.17, 0.08), 0.5, 0.0],   # grip
		["box", Vector3(0.006, 0.012, 0.008), Vector3(0, 0.034, -0.15), blue, 0.3, 0.85],        # front sight
		["box", Vector3(0.045, 0.05, 0.06), Vector3(0.004, -0.045, 0.035), Color(0.7, 0.52, 0.4), 0.7, 0.0],    # hand
		["box", Vector3(0.016, 0.016, 0.045), Vector3(-0.02, -0.01, -0.005), Color(0.7, 0.52, 0.4), 0.7, 0.0],  # trigger finger
		["box", Vector3(0.075, 0.075, 0.4), Vector3(0.01, -0.09, 0.28), Color(0.2, 0.14, 0.09), 0.85, 0.0],     # coat sleeve
	]
	for d in parts:
		var mi = MeshInstance3D.new()
		if d[0] == "box":
			var b = BoxMesh.new()
			b.size = d[1]
			mi.mesh = b
		else:
			var c = CylinderMesh.new()
			c.top_radius = d[1].x
			c.bottom_radius = d[1].x
			c.height = d[1].z
			c.radial_segments = 12
			mi.mesh = c
			mi.rotation.x = PI / 2
		mi.position = d[2]
		mi.material_override = Game.mat(d[3], 0.0, d[4], d[5])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		viewmodel.add_child(mi)
	viewmodel.rotation = Vector3(0.05, 0.12, 0.0)
	viewmodel.visible = false

func in_first_person() -> bool:
	return fp_car if Game.vehicle else fp_foot

## T or the middle mouse button: swing the view onto the nearest threat, or the mission
## target when nobody's shooting at you, or straight ahead of your guy.
func recenter() -> void:
	var from: Vector3 = target.global_position + Vector3(0, 1.6, 0) if target else global_position
	var tp = null
	var t = _find_aim_target_wide()
	if t != null:
		tp = t.global_position + Vector3(0, 1.3, 0)
		_focus_lbl = "Target: " + (t.display_name if t.display_name != "" else t.role.capitalize())
	elif Game.main and Game.main.get("_marker") and Game.main._marker and Game.main._marker.visible:
		tp = Game.main._marker.global_position - Vector3(0, 34.0, 0)
		_focus_lbl = "Mission target"
	if tp == null:
		var fy = target.rotation.y if target else yaw
		_recenter_to = Vector2(fy, -0.15)
		_focus_lbl = ""
	else:
		var to: Vector3 = tp - from
		_recenter_to = Vector2(atan2(-to.x, -to.z), clamp(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.4))
	_recenter_t = 0.3
	if _focus_lbl != "":
		Game.notify(_focus_lbl, 1.5)

func _find_aim_target_wide():
	var best = null
	var bd = 1e9
	var from = target.global_position if target else global_position
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or n.role == "crew":
			continue
		var hostile: bool = n.hostile or n.state == n.COMBAT
		if not hostile:
			continue
		var d = n.global_position.distance_to(from)
		if d < 50.0 and d < bd:
			bd = d
			best = n
	return best

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("recenter") and not Game.input_locked():
		recenter()
	if e.is_action_pressed("view") and not Game.input_locked():
		if Game.vehicle:
			fp_car = not fp_car
		else:
			fp_foot = not fp_foot
		Game.notify("First-person view" if in_first_person() else "Third-person view", 1.5)
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.input_locked() and Game.vehicle and fp_car:
		var sens2: float = BASE_SENS * float(Game.settings["sensitivity"])
		_fp_off.x = clamp(_fp_off.x - e.relative.x * sens2, -1.9, 1.9)
		_fp_off.y = clamp(_fp_off.y - e.relative.y * sens2 * (-1.0 if Game.settings["invert_y"] else 1.0), -0.6, 0.5)
		mouse_idle = 0.0
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.input_locked():
		var sens: float = BASE_SENS * float(Game.settings["sensitivity"]) * (0.5 if aiming else 1.0)
		var dy: float = e.relative.y * (-1.0 if Game.settings["invert_y"] else 1.0)
		yaw -= e.relative.x * sens
		pitch = clamp(pitch - dy * sens, -1.25, 0.75)
		mouse_idle = 0.0
		if aiming and e.relative.length() > 25.0:
			aim_target = null   # a big flick breaks the lock

func kick(amount: float) -> void:
	shake = max(shake, amount)
	if aiming:
		pitch = min(pitch + amount * 0.6, 0.75)   # recoil

func snap() -> void:
	if target:
		global_position = target.global_position + Vector3(0, 1.6, 0)

## Picks the closest visible threat near the crosshair (cops, guards, anyone you can rob).
func _find_aim_target():
	var best = null
	var best_score = 1e9
	var fwd = -cam.global_transform.basis.z
	var from = cam.global_position
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or n.role == "crew":
			continue
		var p: Vector3 = n.global_position + Vector3(0, 1.3, 0)
		var to = p - from
		var d = to.length()
		if d > 45.0 or d < 1.0:
			continue
		var ang = fwd.angle_to(to / d)
		if ang > 0.42:
			continue
		var hostile_bonus = 0.0 if (n.role in ["cop", "guard"] and n.hostile) else 0.25
		var score = ang + d * 0.004 + hostile_bonus
		if score < best_score:
			var q = PhysicsRayQueryParameters3D.create(from, p, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_score = score
				best = n
	return best

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	mouse_idle += delta
	var car = Game.vehicle
	_update_hidden(car)
	if car and fp_car:
		_driver_view(car, delta)
		return
	if car == null and fp_foot:
		_foot_view(delta)
		return
	viewmodel.visible = false
	var classic: bool = Game.settings.get("classic_cam", false)
	# default: a close over-the-shoulder action camera; classic: the old wide chase view
	var height = 1.65 if classic else 1.58
	var length = 3.6 if classic else 2.4
	var side = 0.55 if classic else 0.72
	if car:
		height = 2.4 if car.kind != "van" else 3.2
		length = 8.0
		side = 0.0
		if mouse_idle > 1.0 and abs(car.speed) > 2.0:
			var behind: float = car.rotation.y if car.speed >= 0.0 else car.rotation.y + PI
			yaw = lerp_angle(yaw, behind, delta * 2.5)
			pitch = lerp(pitch, -0.18, delta * 1.5)
	elif aiming:
		length = 1.6 if classic else 1.35
		side = 0.7 if classic else 0.78
		height = 1.6
	if _recenter_t > 0.0:
		_recenter_t -= delta
		yaw = lerp_angle(yaw, _recenter_to.x, min(delta * 14.0, 1.0))
		pitch = lerp(pitch, _recenter_to.y, min(delta * 14.0, 1.0))
	elif car == null and not classic and not aiming and mouse_idle > 1.5 and target is CharacterBody3D:
		# the camera drifts back behind you when you run and leave the mouse alone
		var hv = Vector2(target.velocity.x, target.velocity.z)
		if hv.length() > 2.0:
			yaw = lerp_angle(yaw, atan2(-hv.x, -hv.y), delta * 1.2)
	# auto-aim: on the first frame of aiming, grab a target and ease the view onto it
	if aiming and car == null and (Game.settings["auto_aim"] and not Game.og()):
		if not _was_aiming or (aim_target != null and (not is_instance_valid(aim_target) or not aim_target.alive)):
			aim_target = _find_aim_target()
		if aim_target != null and is_instance_valid(aim_target):
			var to: Vector3 = aim_target.global_position + Vector3(0, 1.35, 0) - cam.global_position
			var want_yaw = atan2(-to.x, -to.z)
			var want_pitch = atan2(to.y, Vector2(to.x, to.z).length())
			yaw = lerp_angle(yaw, want_yaw, delta * 14.0)
			pitch = lerp(pitch, want_pitch, delta * 14.0)
	else:
		aim_target = null
	_was_aiming = aiming
	var goal = target.global_position + Vector3(0, height, 0)
	if car:
		global_position = global_position.lerp(goal, 1.0 - exp(-delta * 12.0))
	else:
		global_position = goal   # tight follow on foot: no rubber-banding while aiming
	rotation = Vector3(pitch, yaw, 0)
	arm.spring_length = lerp(arm.spring_length, length, delta * 12.0)
	arm.position = arm.position.lerp(Vector3(side, 0, 0), delta * 12.0)
	var base_fov: float = Game.settings["fov"]
	var want_fov = base_fov - 18.0 if aiming else base_fov + (min(abs(car.speed), 30.0) * 0.3 if car else 0.0)
	cam.fov = lerp(cam.fov, want_fov, delta * 10.0)
	if shake > 0.0:
		cam.h_offset = randf_range(-shake, shake)
		cam.v_offset = randf_range(-shake, shake)
		shake = max(0.0, shake - delta * 0.6)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

## Hide the active character's own body from the lens in first person (shadow stays), and
## show the car's dashboard and wheel when you're in the driver's seat.
func _update_hidden(car) -> void:
	var want = null
	if (car == null and fp_foot) or (car != null and fp_car):
		want = target if car == null else Game.active_char
	if want != _hidden_node:
		for m in _hidden_meshes:
			if is_instance_valid(m):
				m.layers = 1
		_hidden_meshes = []
		_hidden_node = want
		if want and want.get("visual"):
			_collect(want.visual, _hidden_meshes)
			for m in _hidden_meshes:
				m.layers = FP_LAYER
	cam.cull_mask = 0xFFFFF & ~FP_LAYER
	var ic = car if (car != null and fp_car) else null
	if ic != _interior_car:
		if _interior_car and is_instance_valid(_interior_car):
			_interior_car.set_interior(false)
		_interior_car = ic
		if ic:
			ic.set_interior(true)

func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

func _driver_view(car, delta: float) -> void:
	viewmodel.visible = false
	if mouse_idle > 1.2:
		_fp_off = _fp_off.lerp(Vector2.ZERO, min(delta * 2.5, 1.0))
	var eye: Vector3 = car.global_transform * car.fp_eye
	global_position = eye
	var cy: float = car.global_rotation.y
	rotation = Vector3(-0.06 + _fp_off.y, cy + _fp_off.x, 0)
	yaw = cy   # third person picks up behind the car when you switch back
	arm.spring_length = 0.0
	arm.position = Vector3.ZERO
	var base_fov: float = Game.settings["fov"]
	cam.fov = lerp(cam.fov, base_fov + 4.0 + min(abs(car.speed), 30.0) * 0.25, delta * 6.0)
	cam.h_offset = randf_range(-shake, shake) * 0.3
	cam.v_offset = sin(Time.get_ticks_msec() * 0.03) * min(abs(car.speed), 25.0) * 0.00015 + randf_range(-shake, shake) * 0.3
	shake = max(0.0, shake - delta * 0.6)

func _foot_view(delta: float) -> void:
	var p = target
	var eye: Vector3 = p.visual.eye_pos() if p.get("visual") else p.global_position + Vector3(0, 1.62, 0)
	var fwd = Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	global_position = eye + fwd * 0.12
	rotation = Vector3(pitch, yaw, 0)
	arm.spring_length = 0.0
	arm.position = Vector3.ZERO
	var base_fov: float = Game.settings["fov"]
	cam.fov = lerp(cam.fov, base_fov - 22.0 if aiming else base_fov + 2.0, delta * 10.0)
	var armed: bool = p.has_method("armed") and p.armed() and not p.get("dead")
	viewmodel.visible = armed and not Game.input_locked()
	var bobv = Vector2(p.velocity.x, p.velocity.z).length() if p is CharacterBody3D else 0.0
	var tb = Time.get_ticks_msec() * 0.001
	var want = Vector3(0.1, -0.11, -0.5) if aiming else Vector3(0.24, -0.22, -0.55)
	viewmodel.rotation = viewmodel.rotation.lerp(Vector3(0.0, 0.0, 0.0) if aiming else Vector3(0.05, 0.12, 0.0), min(delta * 14.0, 1.0))
	want += Vector3(sin(tb * 7.0) * 0.006, abs(cos(tb * 7.0)) * -0.008, 0) * min(bobv, 5.0)
	viewmodel.position = viewmodel.position.lerp(want + Vector3(0, 0, shake * 0.8), min(delta * 14.0, 1.0))
	cam.h_offset = randf_range(-shake, shake) * 0.4
	cam.v_offset = randf_range(-shake, shake) * 0.4
	shake = max(0.0, shake - delta * 0.6)
	# auto-aim still works in first person
	if aiming and (Game.settings["auto_aim"] and not Game.og()):
		if not _was_aiming or (aim_target != null and (not is_instance_valid(aim_target) or not aim_target.alive)):
			aim_target = _find_aim_target()
		if aim_target != null and is_instance_valid(aim_target):
			var to: Vector3 = aim_target.global_position + Vector3(0, 1.35, 0) - cam.global_position
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), delta * 14.0)
			pitch = lerp(pitch, atan2(to.y, Vector2(to.x, to.z).length()), delta * 14.0)
	else:
		aim_target = null
	_was_aiming = aiming
