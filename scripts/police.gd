extends Node
## 1970s police heat. Reports reach dispatch only through payphones and patrol-car radios.
## Units then converge on the LAST REPORTED location, not on you.

const Car = preload("res://scripts/car.gd")

var heat = 0
var last_known = Vector3.ZERO
var unseen_t = 0.0
var bust_t = 0.0
var chatter_t = 0.0
var enabled = true
var ambient_target = 2
var unit_counter = 1
var last_report_t = -100.0

const CHATTER := {
	"gunshot": "CENTRAL: Units in the six-two, report of shots fired, vicinity of %s.",
	"murder": "CENTRAL: Ten-thirteen... caller reports a man shot down at %s. All units respond, use caution.",
	"robbery": "CENTRAL: Ten-thirty, robbery just occurred, %s. Perp is armed.",
	"body": "CENTRAL: Caller reports a body, %s. Units to investigate.",
	"assault": "CENTRAL: Report of an assault in progress, %s.",
	"car_theft": "CENTRAL: Ten-sixteen, auto stolen at %s. Late-model sedan.",
	"brandish": "CENTRAL: Caller reports a man waving a gun around, %s.",
	"alarm": "PORT AUTHORITY: Alarm at %s. All available units.",
}

func crime_event(kind: String, pos: Vector3, sev: int, loud: bool) -> void:
	if not enabled:
		return
	var hear_r = 75.0 if loud else 7.0
	for npc in get_tree().get_nodes_in_group("npc"):
		if not npc.alive or npc.role == "crew":
			continue
		var d: float = npc.global_position.distance_to(pos)
		if d > 80.0:
			continue
		var s = sev
		var aware = false
		if kind == "gunshot":
			if d < hear_r:
				aware = true
			if d < 50.0 and npc.can_see(pos, 50.0):
				aware = true
				s = 3 if npc.role == "cop" else 2
		elif d < 40.0 and npc.can_see(pos, 40.0):
			aware = true
		if aware:
			npc.witness(kind, pos, s)
	# a cop sitting in his radio car reports instantly
	for car in get_tree().get_nodes_in_group("police_car"):
		if car.officers_inside > 0 and car.driver == "ai" and car.global_position.distance_to(pos) < 55.0 and car.can_see(pos):
			report(max(sev, 2) if kind != "gunshot" else 2, pos, kind, true)
			break

func report(sev: int, pos: Vector3, kind: String, by_unit := false) -> void:
	if not enabled:
		return
	var old = heat
	var now = Time.get_ticks_msec() / 1000.0
	var same_incident: bool = now - last_report_t < 20.0 and pos.distance_to(last_known) < 40.0
	if sev > heat:
		heat = sev
	elif sev >= 2 and not same_incident:
		heat = min(5, heat + 1)
	heat = clamp(heat, 0, 5)
	last_known = pos
	unseen_t = 0.0
	last_report_t = now
	if same_incident and heat == old and not by_unit:
		return
	var line: String = CHATTER.get(kind, "CENTRAL: All units, %s.") % Game.street_name(pos)
	if by_unit:
		line = "UNIT %s: Central, I'm at %s, we got a situation here! Send me a backup!" % [_unit(), Game.street_name(pos)]
	Game.hud.radio_chatter(line)
	if heat != old:
		Game.hud.set_heat(heat, false)
	_dispatch()

func _unit() -> String:
	return ["6-2 Adam", "6-2 Boy", "6-8 Charlie", "6-8 David", "PA 4"][randi() % 5]

func spotted(pos: Vector3, _by = null) -> void:
	if heat == 0:
		return
	last_known = pos
	unseen_t = 0.0
	chatter_t -= 0.3
	if chatter_t <= 0.0:
		chatter_t = 18.0
		Game.hud.radio_chatter("UNIT %s: Central, we got eyes on him, %s!" % [_unit(), Game.street_name(pos)])

func escalate(to: int, pos: Vector3) -> void:
	if heat < to:
		report(to, pos, "assault", true)
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc.role == "cop" and npc.alive:
			npc.hostile = true

func _dispatch() -> void:
	var desired: int = [0, 1, 2, 3, 4, 6][heat]
	var busy = 0
	var cars = get_tree().get_nodes_in_group("police_car")
	for c in cars:
		if c.ai_mode in ["respond", "deployed", "chase"]:
			busy += 1
	for c in cars:
		if busy >= desired:
			break
		if c.ai_mode in ["patrol", "leave"] and c.officers_inside > 0:
			c.respond()
			busy += 1
	while busy < desired:
		spawn_unit(true)
		busy += 1

func spawn_unit(responding: bool, near := Vector3.INF) -> Node:
	var w = Game.world
	var center: Vector3 = last_known if near == Vector3.INF else near
	var ids: Array = w.astar.get_point_ids()
	var best_id: int = ids[0]
	var best_score = 1e9
	for id in ids:
		var p: Vector3 = w.astar.get_point_position(id)
		var d = p.distance_to(center)
		var score: float = abs(d - 110.0) + randf() * 30.0
		if center.x < 140.0 and p.x > 140.0:
			score += 200.0
		if score < best_score:
			best_score = score
			best_id = id
	var car = Car.new()
	Game.main.add_child(car)
	var m = "Port Authority Cruiser" if center.x > 140.0 else "Paragon Fury"
	car.setup(m, Color.WHITE)
	car.global_position = w.astar.get_point_position(best_id) + Vector3(0, 0.3, 0)
	car.driver = "ai"
	if responding:
		car.respond()
	else:
		car.ai_mode = "patrol"
		car.ambient = true
	return car

func _process(delta: float) -> void:
	if Game.active_char == null:
		return
	if heat > 0:
		unseen_t += delta
		var p: Vector3 = Game.vehicle.global_position if Game.vehicle else Game.active_char.global_position
		var cool_time = 7.0 + heat * 4.0
		var dist = p.distance_to(last_known)
		Game.hud.set_heat(heat, unseen_t > 2.5)
		if unseen_t > cool_time and dist > 30.0 + heat * 12.0:
			clear_heat()
		# low heat: cops try to put the cuffs on you
		if heat <= 2 and Game.vehicle == null and not Game.input_locked():
			var near = false
			for npc in get_tree().get_nodes_in_group("npc"):
				if npc.role == "cop" and npc.alive and npc.state == npc.ARREST and npc.global_position.distance_to(p) < 2.2:
					near = true
			if near:
				bust_t += delta
				Game.hud.show_progress("BEING ARRESTED - shoot, run or get in a car!", bust_t / 2.5)
				if bust_t > 2.5:
					bust_t = 0.0
					Game.hud.show_progress("", -1)
					Game.main.player_down("busted")
			elif bust_t > 0.0:
				bust_t = max(0.0, bust_t - delta * 2.0)
				if bust_t == 0.0:
					Game.hud.show_progress("", -1)
	# keep a couple of radio cars cruising the neighborhood
	if enabled and Game.checkpoint == "freeroam":
		var amb = 0
		for c in get_tree().get_nodes_in_group("police_car"):
			if c.ambient:
				amb += 1
			elif heat == 0 and c.ai_mode == "leave" and c.global_position.distance_to(Game.active_char.global_position) > 130.0:
				c.queue_free()
		if amb < ambient_target:
			var c = spawn_unit(false, Game.active_char.global_position)
			c.ambient = true

func clear_heat() -> void:
	heat = 0
	bust_t = 0.0
	Game.hud.set_heat(0, false)
	Game.hud.radio_chatter("CENTRAL: All units, suspect's in the wind. Resume patrol.")
	Game.notify("You lost them.")
	for c in get_tree().get_nodes_in_group("police_car"):
		if c.ai_mode in ["respond", "chase"]:
			c.siren_on = false
			c.ai_mode = "patrol" if c.ambient else "leave"
			c.path = []
		elif c.ai_mode == "deployed":
			c.recall()
	if Game.mission and Game.mission.has_method("on_heat_cleared"):
		Game.mission.on_heat_cleared()

func reset() -> void:
	heat = 0
	bust_t = 0.0
	unseen_t = 0.0
	Game.hud.set_heat(0, false)
	for c in get_tree().get_nodes_in_group("police_car"):
		for o in c.officers:
			if is_instance_valid(o):
				o.queue_free()
		c.queue_free()
