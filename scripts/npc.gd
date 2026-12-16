extends CharacterBody3D
## Non-player characters: civilians, shop clerks, cops, guards and crew.
## 1970s rules: nobody has a radio on their belt. Civilians run to a payphone (or the shop
## phone) to report, beat cops run back to their patrol car. Stop them first and the
## crime never reaches dispatch.

const Humanoid = preload("res://scripts/humanoid.gd")
enum { IDLE, WANDER, FLEE, REPORT, COMBAT, ARREST, HANDS_UP, DEAD, RETURN_CAR, FOLLOW, COWER, CARRIED, SIT }

var role = "civilian"   # civilian, clerk, worker, vip, cop, guard, crew
var display_name = ""
var state = IDLE
var health = 60.0
var alive = true
var home_pos = Vector3.ZERO
var home_yaw = 0.0
var agent: NavigationAgent3D
var visual
var walk_speed = 1.4
var run_speed = 5.0
var cur_speed = 1.4
var target = Vector3.ZERO
var has_target = false
var report = {}
var report_point = Vector3.ZERO
var report_wait = 0.0
var perceive_t = 0.0
var fire_cd = 1.0
var accuracy = 0.3
var damage = 8.0
var patrol_car = null
var discovered = false
var carried = false
var talk_prompt = ""
var talk_fn: Callable
var radius = 2.4
var phone_point = null
var holdup_t = 0.0
var robbed = false
var rob_amount = 0
var robbed_timer = 0.0
var wander_t = 0.0
var hostile = false
var target_npc = null
var state_t = 0.0
var on_death: Callable
var invulnerable = false
var stationary = false
var last_pos = Vector3.ZERO
var stuck_t = 0.0
var follow_offset = Vector3(2, 0, 2)
var cowering_forever = false
var street = true   # false for mission enemies: their bodies don't need hiding

func setup(r: String, cfg: Dictionary, n := "") -> void:
	role = r
	display_name = n
	street = r not in ["guard", "crew"]
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	visual = Humanoid.new()
	add_child(visual)
	visual.setup(cfg)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.9
	agent.target_desired_distance = 1.0
	agent.radius = 0.45
	agent.height = 1.8
	add_child(agent)
	add_to_group("npc")
	add_to_group("interactable")
	match role:
		"cop":
			health = 90.0; accuracy = 0.4; damage = 10.0; run_speed = 5.4
		"guard":
			health = 75.0; accuracy = 0.33; damage = 9.0
		"crew":
			health = 400.0; accuracy = 0.55; damage = 30.0; run_speed = 6.5
		"clerk", "vip", "worker":
			stationary = true
	if role == "civilian":
		walk_speed = randf_range(1.1, 1.7)
	perceive_t = randf() * 0.3

func place(pos: Vector3, yaw := 0.0) -> void:
	global_position = pos
	rotation.y = yaw
	home_pos = pos
	home_yaw = yaw

func move_to(p: Vector3, spd: float) -> void:
	target = p
	has_target = true
	cur_speed = spd
	agent.target_position = p

func stop() -> void:
	has_target = false

# ------------------------------------------------------------------ talk
func get_prompt(_p) -> String:
	return talk_prompt

func can_use(_p) -> bool:
	return alive and talk_fn.is_valid() and talk_prompt != "" and state in [IDLE, WANDER, SIT, FOLLOW, COWER]

func use(_p) -> void:
	talk_fn.call(self)

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if not alive:
		return
	state_t += delta
	if global_position.y < -5.0:
		global_position = Game.world.safe_point(global_position) + Vector3(0, 0.3, 0)
		velocity = Vector3.ZERO
	perceive_t -= delta
	if perceive_t <= 0.0:
		perceive_t = 0.25 + randf() * 0.1
		_perceive()
	match state:
		IDLE:
			stop()
			visual.pose = "normal"
			if role == "civilian":
				wander_t -= delta
				if wander_t <= 0.0:
					_pick_wander()
			elif stationary:
				rotation.y = lerp_angle(rotation.y, home_yaw, delta * 3.0)
		SIT:
			stop()
			visual.pose = "sit"
		WANDER:
			if not has_target:
				state = IDLE
				wander_t = randf_range(2.0, 7.0)
		FLEE:
			visual.pose = "normal"
			if not has_target or state_t > 12.0:
				_set_state(COWER)
		COWER:
			stop()
			visual.pose = "hands_up"
			if state_t > 14.0 and not cowering_forever:
				visual.set_status("")
				_set_state(IDLE)
		REPORT:
			_do_report(delta)
		COMBAT:
			_combat(delta)
		ARREST:
			_arrest(delta)
		HANDS_UP:
			stop()
			visual.pose = "hands_up"
			if robbed:
				robbed_timer += delta
				var p = Game.active_char
				var far: bool = p == null or p.global_position.distance_to(global_position) > 9.0
				if (far and robbed_timer > 2.0) or robbed_timer > 9.0:
					witness("robbery", global_position, 2)
			elif state_t > 1.5:
				holdup_t = max(0.0, holdup_t - delta)
				if state_t > 6.0:
					_set_state(IDLE)
		RETURN_CAR:
			if patrol_car == null or not is_instance_valid(patrol_car):
				queue_free()
				return
			move_to(patrol_car.global_position + patrol_car.global_transform.basis.x * 1.6, walk_speed * 1.5)
			if global_position.distance_to(patrol_car.global_position) < 3.2:
				patrol_car.officer_returned(self)
				queue_free()
				return
		FOLLOW:
			_follow(delta)
	_move(delta)

func _set_state(s: int) -> void:
	state = s
	state_t = 0.0

func _move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	var hv = Vector3.ZERO
	if has_target:
		var to = target - global_position
		to.y = 0
		if to.length() < 1.0:
			has_target = false
		else:
			var nxt = agent.get_next_path_position()
			var d = nxt - global_position
			d.y = 0
			if d.length() < 0.05 or stuck_t > 1.5:
				d = to
			hv = d.normalized() * cur_speed
			if state != COMBAT or not _target_visible_cache:
				rotation.y = lerp_angle(rotation.y, atan2(-hv.x, -hv.z), delta * 8.0)
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()
	var moved = global_position.distance_to(last_pos)
	if has_target and moved < cur_speed * delta * 0.2:
		stuck_t += delta
	else:
		stuck_t = max(0.0, stuck_t - delta)
	if stuck_t > 4.0:
		stuck_t = 0.0
		has_target = false
	last_pos = global_position
	visual.animate(Vector2(velocity.x, velocity.z).length(), delta)

func _pick_wander() -> void:
	var pts: Array = Game.world.sidewalk_points
	var best = home_pos
	for i in 6:
		var p: Vector3 = pts[randi() % pts.size()]
		if p.distance_to(home_pos) < 45.0:
			best = p
			break
	move_to(best, walk_speed)
	_set_state(WANDER)

# ------------------------------------------------------------------ perception
var _target_visible_cache = false

func eye() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)

func can_see(p: Vector3, max_d := 60.0) -> bool:
	var e = eye()
	var tp = p + Vector3(0, 1.1, 0)
	if e.distance_to(tp) > max_d:
		return false
	var q = PhysicsRayQueryParameters3D.create(e, tp, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _player_pos() -> Vector3:
	if Game.vehicle:
		return Game.vehicle.global_position
	return Game.active_char.global_position if Game.active_char else Vector3.ZERO

func _perceive() -> void:
	var p = Game.active_char
	if p == null or p.dead:
		_target_visible_cache = false
		return
	var ppos = _player_pos()
	match role:
		"cop":
			if Game.police.heat > 0 or hostile:
				_target_visible_cache = can_see(ppos, 65.0)
				if _target_visible_cache:
					Game.police.spotted(ppos)
					if state not in [REPORT, COMBAT, ARREST]:
						_set_state(ARREST if Game.police.heat <= 2 and not hostile else COMBAT)
				elif state in [IDLE, WANDER]:
					_set_state(COMBAT)
			_check_bodies()
		"guard":
			if hostile:
				_target_visible_cache = can_see(ppos, 70.0)
				if state != COMBAT:
					_set_state(COMBAT)
		"crew":
			_pick_crew_target()
		_:
			if state in [IDLE, WANDER, SIT]:
				var d = ppos.distance_to(global_position)
				if p.carrying != null and d < 22.0 and can_see(ppos):
					witness("body", ppos, 2)
				elif Game.vehicle == null and p.aiming and p.armed() and d < 14.0 and can_see(ppos) and role == "civilian":
					witness("brandish", ppos, 1)
				else:
					_check_bodies()

func _check_bodies() -> void:
	for b in get_tree().get_nodes_in_group("body"):
		if b.discovered or b.carried or not b.street:
			continue
		if b.global_position.distance_to(global_position) < 16.0 and can_see(b.global_position + Vector3(0, -0.9, 0), 16.0):
			b.discovered = true
			witness("body", b.global_position, 2)
			return

func _nearest_phone(max_d: float):
	var best = null
	var bd = max_d
	for ph in get_tree().get_nodes_in_group("phone"):
		var d: float = ph.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = ph.global_position
	return best

## Something happened that this NPC saw or heard.
func witness(kind: String, pos: Vector3, sev: int) -> void:
	if not alive:
		return
	match role:
		"civilian", "worker", "clerk", "vip":
			if state == REPORT:
				report["sev"] = max(report["sev"], sev)
				return
			if cowering_forever:
				_set_state(COWER)
				return
			var phone = phone_point if phone_point != null else _nearest_phone(150.0)
			report = {"kind": kind, "pos": pos, "sev": sev}
			if phone != null:
				report_point = phone
				report_wait = 0.0
				_set_state(REPORT)
				move_to(phone, run_speed)
				visual.set_status("!", Color(1, 0.3, 0.2))
			else:
				_flee(pos)
		"cop":
			hostile = hostile or sev >= 2
			if Game.police.heat >= sev or state == REPORT:
				if state not in [COMBAT, ARREST, REPORT]:
					_set_state(COMBAT if hostile else ARREST)
				return
			report = {"kind": kind, "pos": pos, "sev": sev}
			if patrol_car and is_instance_valid(patrol_car) and patrol_car.global_position.distance_to(global_position) < 120.0:
				report_point = patrol_car.global_position + patrol_car.global_transform.basis.x * 1.4
				report_wait = 0.0
				_set_state(REPORT)
				move_to(report_point, run_speed)
				visual.set_status("RADIO!", Color(0.4, 0.6, 1.0))
			else:
				_set_state(COMBAT)
		"guard":
			hostile = true
			_set_state(COMBAT)

func _flee(from: Vector3) -> void:
	var away = (global_position - from)
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	move_to(global_position + away.normalized() * 25.0, run_speed)
	_set_state(FLEE)

func _do_report(delta: float) -> void:
	if role == "cop" and patrol_car and is_instance_valid(patrol_car):
		report_point = patrol_car.global_position + patrol_car.global_transform.basis.x * 1.4
		if not has_target or target.distance_to(report_point) > 2.0:
			move_to(report_point, run_speed)
	if global_position.distance_to(report_point) < 1.8:
		stop()
		report_wait += delta
		visual.set_status("CALLING IT IN..." if role != "cop" else "RADIOING DISPATCH...", Color(1, 0.4, 0.3))
		if report_wait > (2.5 if role == "cop" else 3.5):
			Game.police.report(report["sev"], report["pos"], report["kind"], role == "cop")
			visual.set_status("")
			if role == "cop":
				hostile = true
				_set_state(COMBAT)
			else:
				_flee(report["pos"])
	elif not has_target:
		move_to(report_point, run_speed)

# ------------------------------------------------------------------ combat
func _combat_target():
	if role == "crew":
		return target_npc if target_npc and is_instance_valid(target_npc) and target_npc.alive else null
	return Game.active_char

func _combat(delta: float) -> void:
	var tgt = _combat_target()
	if tgt == null or (tgt == Game.active_char and tgt.dead):
		if role == "crew":
			_set_state(FOLLOW)
		else:
			stop()
		return
	var tp: Vector3 = _player_pos() if tgt == Game.active_char else tgt.global_position
	var vis = can_see(tp, 75.0)
	_target_visible_cache = vis
	var d = tp.distance_to(global_position)
	if vis:
		visual.pose = "aim"
		visual.gun.visible = true
		var to = tp - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 10.0)
		if d > 16.0:
			move_to(tp, run_speed)
		elif d < 5.0 and role != "crew":
			stop()
		else:
			stop()
		fire_cd -= delta
		if fire_cd <= 0.0:
			fire_cd = randf_range(0.7, 1.5) if role != "crew" else randf_range(0.4, 0.9)
			_shoot_at(tgt, tp)
	else:
		visual.pose = "normal"
		if role == "cop":
			move_to(Game.police.last_known, run_speed)
		elif role == "crew":
			_set_state(FOLLOW)
		else:
			move_to(tp, run_speed)

func _shoot_at(tgt, tp: Vector3) -> void:
	var muzzle = global_position + Vector3(0, 1.45, 0) - global_transform.basis.z * 0.6
	var d = tp.distance_to(global_position)
	var chance: float = accuracy * clamp(1.3 - d / 45.0, 0.15, 1.0) * (1.25 if Game.og() else 0.75)
	if tgt == Game.active_char and Game.vehicle:
		chance *= 0.5
	var end = tp + Vector3(0, 1.2, 0)
	if randf() < chance:
		tgt.take_damage(damage * (1.3 if Game.og() else 0.65) if tgt == Game.active_char else damage, self)
	else:
		end += Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.0), randf_range(-1.5, 1.5))
	Game.sfx.tracer(muzzle, end)
	Game.sfx.muzzle_flash(muzzle)
	Game.sfx.play_at(Game.sfx.gunshot if role != "guard" else Game.sfx.shotgun, muzzle, 0.0, randf_range(0.9, 1.1))

func _arrest(delta: float) -> void:
	var tp = _player_pos()
	_target_visible_cache = can_see(tp, 65.0)
	visual.pose = "aim"
	visual.gun.visible = true
	visual.set_status("FREEZE! POLICE!", Color(0.5, 0.7, 1.0))
	if Game.vehicle != null or Game.police.heat >= 3 or hostile:
		visual.set_status("")
		_set_state(COMBAT)
		return
	if tp.distance_to(global_position) > 1.6:
		move_to(tp, run_speed * 0.8)
	else:
		stop()
	if state_t > 25.0:
		_set_state(COMBAT)

func _pick_crew_target() -> void:
	var best = null
	var bd = 40.0
	for n in get_tree().get_nodes_in_group("npc"):
		if n == self or not n.alive or not (n.role in ["cop", "guard"]) or not n.hostile:
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < bd and can_see(n.global_position, 40.0):
			bd = d
			best = n
	target_npc = best
	if best and state == FOLLOW:
		_set_state(COMBAT)

func _follow(_delta: float) -> void:
	var p = Game.active_char
	if p == null:
		return
	if Game.vehicle:
		stop()
		return
	var goal: Vector3 = p.global_position + follow_offset.rotated(Vector3.UP, p.rotation.y)
	if goal.distance_to(global_position) > 2.5:
		move_to(goal, run_speed if goal.distance_to(global_position) > 6.0 else walk_speed * 2.2)
	else:
		stop()
	visual.pose = "normal"
	visual.gun.visible = true

# ------------------------------------------------------------------ robbery
func held_up(delta: float, by) -> void:
	if not alive or robbed or role not in ["clerk", "civilian"]:
		return
	if state not in [HANDS_UP, IDLE, WANDER, SIT]:
		return
	if state != HANDS_UP:
		_set_state(HANDS_UP)
		visual.set_status("DON'T SHOOT!", Color(1, 0.9, 0.4))
	state_t = 0.0
	holdup_t += delta
	var need = 2.5 if role == "clerk" else 1.2
	Game.hud.show_progress("Emptying the register..." if role == "clerk" else "Shaking him down...", holdup_t / need)
	if holdup_t >= need:
		robbed = true
		state_t = 0.0
		var amt = rob_amount if role == "clerk" else randi_range(15, 90)
		Game.add_dirty(amt)
		Game.sfx.play_ui(Game.sfx.cash)
		Game.hud.show_progress("", -1)
		visual.set_status("")
		Game.meter_add("ego", 2)
		Game.notify("Took $%s. He'll be on the phone the second you're out the door." % Game.fmt_money(amt))
		Game.crime("robbery", global_position, 2, false)

# ------------------------------------------------------------------ damage
var _last_shoved = -100.0

func take_damage(amount: float, attacker = null) -> void:
	if not alive or invulnerable:
		return
	var by_player: bool = attacker != null and attacker == Game.active_char
	if role == "crew" and by_player:
		return
	health -= amount
	visual.set_status("")
	if health <= 0.0:
		die(attacker)
		return
	if by_player:
		match role:
			"civilian", "worker", "clerk", "vip":
				# one shove with bare hands gets a warning, not a phone call
				var now = Time.get_ticks_msec() / 1000.0
				if not attacker.armed() and now - _last_shoved > 12.0 and health > 0.0:
					_last_shoved = now
					visual.set_status("HEY!", Color(1, 0.8, 0.3))
					Game.notify("%s: \"Ay! What's the matter with you?! Do that again, I call the cops.\"" % (display_name if display_name != "" else "Guy"))
					return
				if state != REPORT:
					witness("assault", global_position, 2)
			"cop":
				hostile = true
				Game.police.escalate(3, global_position)
				_set_state(COMBAT)
			"guard":
				hostile = true
				_set_state(COMBAT)

func die(attacker = null) -> void:
	alive = false
	state = DEAD
	has_target = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 1
	visual.set_dead()
	remove_from_group("interactable")
	remove_from_group("npc")
	add_to_group("body")
	Game.sfx.blood(global_position)
	var by_player: bool = attacker != null and (attacker == Game.active_char or attacker == Game.vehicle)
	if on_death.is_valid():
		on_death.call(self)
	if by_player:
		if role == "cop":
			Game.meter_add("fed", 8)
		# mission business stays mission business: only street killings get phoned in as murders
		# (the gunshot itself is still heard)
		if street or role == "cop":
			Game.crime("murder", global_position, 3, false)

func set_carried(on: bool) -> void:
	carried = on
	if on:
		discovered = true
		collision_mask = 0
		visual.rotation = Vector3(0, 0, PI / 2)
		visual.position = Vector3(0, -0.2, 0)
	else:
		collision_mask = 1
		visual.rotation = Vector3(-PI / 2, 0, 0)
		visual.position = Vector3(0, 0.15, 0)
		rotation = Vector3(0, rotation.y, 0)
		global_position.y = 0.0
		discovered = false

func dispose() -> void:
	remove_from_group("body")
	Game.flags["bodies_disposed"] = Game.flags.get("bodies_disposed", 0) + 1
	queue_free()
