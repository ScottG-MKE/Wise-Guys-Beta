extends CharacterBody3D
## A playable crew member (Johnny, Bobby or Frankie). Only the active one reads input;
## the others stand around in the world and can be talked to.

const Humanoid = preload("res://scripts/humanoid.gd")

var char_name = "Johnny"
var active = false
var health = 100.0
var max_health = 100.0
var weapons: Array = []
var weapon_idx = 0
var cooldown = 0.0
var carrying = null
var visual
var dead = false
var in_car = null
var aiming = false
var regen_delay = 0.0
var idle_pose = "normal"
var talk_prompt = ""
var talk_fn: Callable
var radius = 2.4
var alive = true   # so NPC code can treat us like any other target

func setup(n: String, cfg: Dictionary, weapon_keys: Array) -> void:
	char_name = n
	name = n
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	visual = Humanoid.new()
	add_child(visual)
	visual.setup(cfg)
	weapons = [{"key": "fists", "ammo": 0, "reserve": 0}]
	for k in weapon_keys:
		give_weapon(k)
	add_to_group("player_char")
	add_to_group("interactable")

func give_weapon(key: String) -> void:
	for w in weapons:
		if w["key"] == key:
			w["reserve"] += Game.WEAPONS[key]["reserve"]
			return
	weapons.append({"key": key, "ammo": Game.WEAPONS[key]["mag"], "reserve": Game.WEAPONS[key]["reserve"]})

func has_weapon(key: String) -> bool:
	for w in weapons:
		if w["key"] == key:
			return true
	return false

func cur_weapon() -> Dictionary:
	return weapons[weapon_idx]

func weapon_def() -> Dictionary:
	return Game.WEAPONS[cur_weapon()["key"]]

func armed() -> bool:
	return cur_weapon()["key"] != "fists"

# ------------------------------------------------------------------ talk (when not active)
func get_prompt(_p) -> String:
	return talk_prompt

func can_use(_p) -> bool:
	return not active and talk_fn.is_valid() and talk_prompt != "" and not dead

func use(_p) -> void:
	talk_fn.call(self)

# ------------------------------------------------------------------ movement
func _physics_process(delta: float) -> void:
	if in_car or dead:
		return
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	var input_dir = Vector2.ZERO
	var can_move: bool = active and not Game.input_locked()
	if can_move:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw: float = Game.cam.yaw if Game.cam else 0.0
	var dir = Vector3(input_dir.x, 0, input_dir.y).rotated(Vector3.UP, yaw)
	var spd = 4.2
	if can_move and Input.is_action_pressed("sprint") and not aiming and carrying == null:
		spd = 7.4
	if aiming:
		spd = 2.6
	if carrying != null:
		spd = 2.3
	var target_v = dir * spd
	velocity.x = move_toward(velocity.x, target_v.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, target_v.z, 30.0 * delta)
	if can_move and Input.is_action_just_pressed("jump") and is_on_floor() and carrying == null:
		velocity.y = 6.0
	if aiming:
		rotation.y = lerp_angle(rotation.y, yaw, delta * 20.0)
	elif dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), delta * 10.0)
	move_and_slide()
	var hspeed = Vector2(velocity.x, velocity.z).length()
	if active:
		visual.pose = "aim" if aiming and armed() else "normal"
	else:
		visual.pose = idle_pose
	visual.gun.visible = armed() and (aiming or active)
	visual.animate(hspeed, delta)
	if carrying != null and is_instance_valid(carrying):
		carrying.global_position = global_position + Vector3(0, 1.25, 0) + global_transform.basis.z * 0.1
		carrying.rotation = Vector3(0, rotation.y + PI / 2, 0)
	if global_position.y < -5.0:
		# safety net: never leave Johnny falling forever; put him on the nearest sidewalk
		global_position = Game.world.safe_point(global_position) + Vector3(0, 0.3, 0)
		velocity = Vector3.ZERO

# ------------------------------------------------------------------ actions
func _process(delta: float) -> void:
	cooldown -= delta
	regen_delay -= delta
	if regen_delay < 0.0 and health < max_health * 0.6 and not dead:
		health = min(health + 4.0 * delta, max_health * 0.6)
	if not active or dead or in_car:
		return
	if Game.input_locked():
		aiming = false
		return
	aiming = Input.is_action_pressed("aim") and carrying == null
	Game.cam.aiming = aiming
	for i in 4:
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)) and i < weapons.size():
			weapon_idx = i
			Game.hud.update_weapon()
	if Input.is_action_just_pressed("holster"):
		weapon_idx = 0 if weapon_idx != 0 else min(1, weapons.size() - 1)
		Game.hud.update_weapon()
	if Input.is_action_just_pressed("wheel_up") and Game.vehicle == null:
		weapon_idx = (weapon_idx + 1) % weapons.size()
		Game.hud.update_weapon()
	if Input.is_action_just_pressed("wheel_down") and Game.vehicle == null:
		weapon_idx = (weapon_idx - 1 + weapons.size()) % weapons.size()
		Game.hud.update_weapon()
	var def = weapon_def()
	var fire: bool = Input.is_action_pressed("fire") if def["auto"] else Input.is_action_just_pressed("fire")
	if fire and cooldown <= 0.0 and carrying == null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.recently_unlocked():
		if armed():
			shoot()
		else:
			punch()
	if Input.is_action_just_pressed("reload"):
		reload()
	if aiming and armed():
		_check_holdup(delta)
	_update_prompts()

func _cam_ray(dist: float) -> Dictionary:
	var cam: Camera3D = Game.cam.cam
	var from = cam.global_position
	var fwd = -cam.global_transform.basis.z
	var skip: float = max(0.0, (global_position + Vector3(0, 1.4, 0) - from).dot(fwd))
	var q = PhysicsRayQueryParameters3D.create(from + fwd * skip, from + fwd * (skip + dist), 1 | 2 | 4, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func shoot() -> void:
	var w = cur_weapon()
	var def = weapon_def()
	if w["ammo"] <= 0:
		Game.sfx.play_ui(Game.sfx.click)
		reload()
		cooldown = 0.3
		return
	w["ammo"] -= 1
	cooldown = def["rate"]
	rotation.y = Game.cam.yaw
	var cam: Camera3D = Game.cam.cam
	var from = cam.global_position
	var fwd = -cam.global_transform.basis.z
	var at = Game.cam.aim_target
	if not Game.og() and at != null and is_instance_valid(at) and at.alive:
		var to_t: Vector3 = (at.global_position + Vector3(0, 1.25, 0) - from).normalized()
		if fwd.angle_to(to_t) < 0.12:
			fwd = to_t   # story mode: a locked shot goes where you meant it
	var skip: float = max(0.0, (global_position + Vector3(0, 1.4, 0) - from).dot(fwd))
	var muzzle = global_position + Vector3(0, 1.45, 0) - global_transform.basis.z * 0.7 + global_transform.basis.x * 0.3
	var space = get_world_3d().direct_space_state
	for i in def["pellets"]:
		var spread: float = def["spread"] * (0.5 if aiming else 1.6)
		var d = (fwd + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
		var start = from + fwd * skip
		var q = PhysicsRayQueryParameters3D.create(start, start + d * def["range"], 1 | 2 | 4, [get_rid()])
		var hit = space.intersect_ray(q)
		var end: Vector3 = start + d * def["range"]
		if hit:
			end = hit["position"]
			var c = hit["collider"]
			if c and c.has_method("take_damage"):
				c.take_damage(def["damage"], self)
		Game.sfx.tracer(muzzle, end)
	Game.sfx.muzzle_flash(muzzle)
	var stream = Game.sfx.gunshot
	if not def["loud"]:
		stream = Game.sfx.suppressed
	elif def["pellets"] > 1:
		stream = Game.sfx.shotgun
	Game.sfx.play_at(stream, muzzle, 4.0 if def["loud"] else -8.0, randf_range(0.92, 1.08))
	Game.crime("gunshot", global_position, 1, def["loud"])
	if def["loud"] and Game.music:
		Game.music.on_fight()
	Game.cam.kick(0.04 if def["loud"] else 0.015)
	Game.hud.update_weapon()

func punch() -> void:
	cooldown = 0.45
	var fwd = -global_transform.basis.z
	if Game.cam:
		rotation.y = Game.cam.yaw
		fwd = Vector3(0, 0, -1).rotated(Vector3.UP, Game.cam.yaw)
	var from = global_position + Vector3(0, 1.3, 0)
	var q = PhysicsRayQueryParameters3D.create(from, from + fwd * 1.9, 2, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	visual.punch()
	if hit and hit["collider"].has_method("take_damage"):
		Game.sfx.play_at(Game.sfx.punch, hit["position"], 0.0)
		hit["collider"].take_damage(Game.WEAPONS["fists"]["damage"], self)
		# roughing up a guy who's already swinging at you (or a mission heavy) isn't a crime anyone phones in
		var c = hit["collider"]
		var fair_fight: bool = ("hostile" in c and c.hostile) or ("street" in c and not c.street)
		if not fair_fight:
			Game.crime("assault", global_position, 1, false)

func reload() -> void:
	var w = cur_weapon()
	var def = weapon_def()
	if not armed() or w["reserve"] <= 0 or w["ammo"] >= def["mag"]:
		return
	var need: int = def["mag"] - w["ammo"]
	var take: int = min(need, w["reserve"])
	w["ammo"] += take
	w["reserve"] -= take
	cooldown = 1.1
	Game.sfx.play_ui(Game.sfx.click, -10)
	Game.hud.update_weapon()

func _check_holdup(delta: float) -> void:
	var hit = _cam_ray(14.0)
	if hit and hit["collider"].has_method("held_up"):
		hit["collider"].held_up(delta, self)

# ------------------------------------------------------------------ prompts / interaction
func _nearest_in_group(group: String, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd = max_d
	for n in get_tree().get_nodes_in_group(group):
		var d: float = n.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = n
	return best

func _update_prompts() -> void:
	var lines: Array[String] = []
	# carrying a body: disposal options
	if carrying != null:
		var dump = _nearest_in_group("dumpster", 2.6)
		var car = _nearest_in_group("car", 3.8)
		if dump:
			lines.append("[G] Toss the body in the dumpster")
		elif car and not car.is_police:
			lines.append("[G] Stash the body in the trunk")
		elif global_position.z < -105.0:
			lines.append("[G] Dump the body in the river")
		else:
			lines.append("[G] Drop the body")
		if Input.is_action_just_pressed("carry"):
			_handle_body(dump, car)
		Game.hud.set_prompt("\n".join(lines))
		return
	var body = _nearest_body(2.2)
	if body:
		lines.append("[G] Pick up the body")
		if Input.is_action_just_pressed("carry"):
			pick_up(body)
	var it = _best_interactable()
	if it:
		lines.append("[E] " + it.get_prompt(self))
		if Input.is_action_just_pressed("interact"):
			Game.last_talker = it if it.get("visual") else null
			it.use(self)
	var car2 = _nearest_in_group("car", 3.6)
	if car2 and car2.can_enter():
		lines.append("[F] Get in the %s" % car2.model)
		if Input.is_action_just_pressed("enter_car"):
			Game.main.enter_car(self, car2)
	Game.hud.set_prompt("\n".join(lines))

func _best_interactable():
	var best = null
	var bd = 99.0
	for n in get_tree().get_nodes_in_group("interactable"):
		if n == self or not n.can_use(self):
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < n.radius and d < bd:
			bd = d
			best = n
	return best

func _nearest_body(max_d: float):
	var best = null
	var bd = max_d
	for b in get_tree().get_nodes_in_group("body"):
		if b.carried:
			continue
		var d: float = b.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = b
	return best

func pick_up(body) -> void:
	carrying = body
	body.set_carried(true)
	weapon_idx = 0
	Game.hud.update_weapon()

func _handle_body(dump, car) -> void:
	var b = carrying
	carrying = null
	if dump:
		b.dispose()
		Game.notify("Body's in the dumpster. Garbage pickup is Thursday.")
	elif car and not car.is_police:
		car.trunk += 1
		b.dispose()
		Game.notify("Body's in the trunk. Get this car to the crusher, or the Jersey marsh.")
	elif global_position.z < -105.0:
		b.dispose()
		Game.notify("The river takes it. Nobody saw. Probably.")
	else:
		b.set_carried(false)
		b.global_position = global_position - global_transform.basis.z * 0.8 + Vector3(0, 0.0, 0)

# ------------------------------------------------------------------ damage
func take_damage(amount: float, _attacker = null) -> void:
	if dead:
		return
	if Game.main.god_mode:
		amount *= 0.0
	health -= amount
	regen_delay = 5.0
	Game.hud.hurt_flash()
	if health <= 0.0:
		health = 0.0
		die()

func die() -> void:
	dead = true
	alive = false
	if carrying:
		carrying.set_carried(false)
		carrying = null
	visual.set_dead()
	Game.main.player_down("whacked")

func revive(pos: Vector3) -> void:
	dead = false
	alive = true
	health = max_health
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	visual.pose = "normal"
	global_position = pos
	velocity = Vector3.ZERO
