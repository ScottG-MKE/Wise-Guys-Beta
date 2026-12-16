extends Node
## ACT I: RISING (1967-1968). The early jobs that turn three neighborhood guys into a crew.
## Runs inside the free-roam chapter once Johnny has met Bobby and Frankie.
##   1. "The Numbers"           Johnny, October 1967: run Uncle Sal's policy slips.
##   2. "Off the Back of a Truck" Bobby, April 1968: tail a cigarette truck off Pier 9.
##   3. "Sore Loser"            Frankie, August 1968: collect from a welsher at the card game.
## Every job builds toward the airport score ten years later, but nobody says "airport" yet.

var fr            # the freeroam chapter (characters, flags)
var active = ""   # id of the job in progress, "" when free roaming
var stage = ""
var done = {}
var sal
var kearney
var stops = {}    # numbers stops: id -> npc
var collected = {}
var truck
var driver
var eddie
var eddie_path: Array = []
var eddie_i = 0
var close_t = 0.0
var stopped_by_cop = false
var _t = 0.0

const JOBS = {
	"numbers": {"title": "THE NUMBERS", "date": "October 1967", "who": "Johnny"},
	"truck": {"title": "OFF THE BACK OF A TRUCK", "date": "April 1968", "who": "Bobby"},
	"card": {"title": "SORE LOSER", "date": "August 1968", "who": "Frankie"},
}

func setup(freeroam) -> void:
	fr = freeroam
	var M = Game.main
	var P: Dictionary = Game.world.points
	# Uncle Sal at his sidewalk table in front of Carbone Florist
	sal = M.spawn_npc("vip", {"coat": Color(0.32, 0.3, 0.28), "pants": Color(0.25, 0.24, 0.22), "shirt": Color(0.85, 0.82, 0.75), "tie_on": false,
		"hair_style": "bald", "hair": Color(0.75, 0.75, 0.75), "glasses": true, "bulk": 1.25, "hat": "fedora", "hat_color": Color(0.35, 0.33, 0.3), "skin": Color(0.82, 0.64, 0.52)},
		P["sal_seat"] + Vector3(0, 0.1, 0), 0.0, "Uncle Sal")
	sal.state = sal.SIT
	sal.visual.position.y = -0.02
	sal.talk_prompt = "Talk to Uncle Sal"
	sal.talk_fn = func(_n): _talk_sal()
	# the numbers stops
	var looks = {
		"candy": {"coat": Color(0.55, 0.45, 0.5), "dress": true, "hair": Color(0.6, 0.6, 0.6), "hair_style": "curly", "tie_on": false, "skin": Color(0.88, 0.7, 0.6)},
		"barber": {"coat": Color(0.95, 0.95, 0.95), "shirt": Color(0.9, 0.9, 0.9), "tie": Color(0.1, 0.1, 0.3), "hair_style": "slick", "hair": Color(0.1, 0.08, 0.06), "mustache": true},
		"news": {"coat": Color(0.4, 0.35, 0.25), "pants": Color(0.25, 0.22, 0.2), "tie_on": false, "hair_style": "curly", "hair": Color(0.4, 0.25, 0.12), "hat": "fedora", "hat_color": Color(0.3, 0.25, 0.2)},
	}
	var spots = {"candy": [P["candy_store"], PI, "Mrs. Tedesco"], "barber": [P["barber"], PI, "Augie"], "news": [P["newsstand"], PI, "Mickey"]}
	for id in spots:
		var n = M.spawn_npc("clerk", looks[id], spots[id][0] + Vector3(0, 0.1, 0), spots[id][1], spots[id][2])
		n.talk_prompt = ""
		var key = id
		n.talk_fn = func(_n): _talk_stop(key)
		stops[id] = n
	# Officer Kearney walks the Crescent Ave beat
	kearney = M.spawn_npc("cop", {"coat": Color(0.1, 0.13, 0.3), "pants": Color(0.08, 0.1, 0.22), "hat": "cop", "hat_color": Color(0.08, 0.1, 0.22), "tie": Color(0.05, 0.05, 0.1), "shirt": Color(0.3, 0.4, 0.7), "hair_style": "slick", "hair": Color(0.55, 0.3, 0.15), "skin": Color(0.95, 0.78, 0.68)},
		Vector3(30, 0.1, 22.0), -PI / 2, "Officer Kearney")
	kearney.walk_speed = 1.3
	kearney.talk_prompt = "Talk to Officer Kearney"
	kearney.talk_fn = func(_n): Game.dialogue.bark("Officer Kearney: \"Move along, Taylor. Go help your mother.\"")

func available() -> String:
	## next job not yet done, or ""
	for id in ["numbers", "truck", "card"]:
		if not done.get(id, false):
			return id
	return ""

func giver_pos(id: String) -> Vector3:
	var P: Dictionary = Game.world.points
	match id:
		"numbers":
			return P["sal_talk"]
		"truck":
			return P["pier"]
		"card":
			return Game.characters["Frankie"].global_position
	return Vector3.ZERO

# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	_t += delta
	_beat_cop(delta)
	match active:
		"numbers":
			_numbers_tick(delta)
		"truck":
			_truck_tick(delta)
		"card":
			_card_tick(delta)
	# Bobby's job starts when Bobby walks up to Pier 9
	if active == "" and available() == "truck" and done.get("numbers", false) and Game.active_char == Game.characters["Bobby"]:
		if Game.active_char.global_position.distance_to(Game.world.points["pier"]) < 6.0 and not Game.ui_lock:
			_start_truck()

func objective(lines: Array) -> Variant:
	## Called by freeroam to fill the objective panel. Returns the marker position or null.
	if active == "":
		var nxt = available()
		if nxt == "" or not fr.flags.get("met_frankie", false):
			return null
		var j = JOBS[nxt]
		lines.append("NEXT JOB: %s (%s, %s)" % [j["title"], j["who"], j["date"]])
		match nxt:
			"numbers":
				lines.append("- Uncle Sal wants to see Johnny. His table is outside Carbone Florist on Pike Ave ($ on the map).")
				return Game.world.points["sal_talk"] if Game.active_char == fr.johnny else null
			"truck":
				if Game.active_char != fr.bobby:
					lines.append("- This one is Bobby's. Press 8 to play as Bobby.")
					return null
				lines.append("- Meet the boys at Pier 9 on Shore Rd (9 on the map). Bring the Starliner.")
				return Game.world.points["pier"]
			"card":
				if Game.active_char != fr.frankie:
					lines.append("- This one is Frankie's. Press 9 to play as Frankie.")
					return null
				lines.append("- Frankie's running a card game at the Evergreen Lounge tonight. Go sit in.")
				return Game.world.points["lounge_door"]
		return null
	lines.append("%s  (%s)" % [JOBS[active]["title"], JOBS[active]["date"]])
	match active:
		"numbers":
			return _numbers_obj(lines)
		"truck":
			return _truck_obj(lines)
		"card":
			return _card_obj(lines)
	return null

func get_hint() -> String:
	match active:
		"numbers":
			if collected.size() < 3:
				return "Three stops: Mrs. Tedesco's candy store and Augie's barbershop are both on Crescent Ave; Mickey's newsstand is on Bayview Ave, down south. Walk, don't run, when Officer Kearney is around: a running kid with a pocket full of paper is a kid he stops."
			return "Bring the slips and the cash back to Uncle Sal's table outside Carbone Florist on Pike Ave."
		"truck":
			if stage == "tail":
				return "Stay behind the truck, between about 15 and 80 meters. Too close and the driver gets spooked; too far and you lose him. He's going to make a stop."
			if stage == "talk":
				return "Walk up to the driver and talk. Lunch money is the quiet way. A gun works too, but people see guns."
			return "Drive the truck to Kowal Bros. Auto Salvage (S on the map). Stosh pays cash, no questions."
		"card":
			if stage == "chase":
				return "Sprint (Shift) after Eddie and get right up on him. Don't shoot: dead men don't pay."
			return "Talk to Eddie and decide how Frankie collects."
	if available() == "numbers" and fr.flags.get("met_frankie", false):
		return "Uncle Sal's table is on the sidewalk outside Carbone Florist, on Pike Ave (the $ on the map). Johnny has to be the one who goes."
	if available() == "truck":
		return "Press 8 to play as Bobby, then drive to Pier 9 on Shore Rd, the 9 on the map."
	if available() == "card":
		return "Press 9 to play as Frankie and walk into the Evergreen Lounge."
	return ""

func _job_card(id: String) -> void:
	Game.music.play_intro()
	Game.hud.title_card("%s\n%s" % [JOBS[id]["date"], JOBS[id]["title"]], 4.0)
	get_tree().create_timer(10.0).timeout.connect(func(): Game.music.fade_intro(5.0))

func _finish(id: String, text: String) -> void:
	done[id] = true
	active = ""
	stage = ""
	Game.main.set_marker(null)
	Game.hud.title_card("JOB DONE\n" + text, 5.0)
	if Game.tutorial:
		Game.tutorial.tip("money", 12.0)
		Game.tutorial.tip("hint", 8.0)
	if available() == "":
		get_tree().create_timer(6.0).timeout.connect(func():
			Game.hud.title_card("END OF ACT I\nThree guys from Crescent Avenue just became a crew.", 7.0)
			get_tree().create_timer(8.0).timeout.connect(func():
				if Game.tutorial and Game.settings.get("tips", true):
					Game.tutorial.ask_keep()))

func _fail(text: String) -> void:
	Game.hud.title_card("JOB FAILED\n" + text, 4.5)
	active = ""
	stage = ""
	Game.main.set_marker(null)

# ================================================================== 1. THE NUMBERS
func _talk_sal() -> void:
	if Game.active_char != fr.johnny:
		Game.dialogue.bark("Uncle Sal: \"I don't know you. Sit somewhere else.\"")
		return
	if active == "numbers":
		if collected.size() < 3:
			Game.dialogue.bark("Uncle Sal: \"Three stops. You got %d. I can count, kid.\"" % collected.size())
			return
		_numbers_turn_in()
		return
	if done.get("numbers", false):
		Game.dialogue.bark("Uncle Sal: \"Go on. And tell your mother I said hello.\"")
		return
	if not fr.flags.get("met_frankie", false):
		Game.dialogue.bark("Uncle Sal: \"You're the Taylor kid. Go see Bobby first. Then we'll talk.\"")
		return
	var tree = {"_start": "a",
		"a": {"speaker": "Uncle Sal", "lines": [["Johnny", "Uncle Sal? Bobby said you wanted to see me."], ["Uncle Sal", "(Sal folds the racing form, very slowly.) Bobby says a lot of things."]],
			"line": "You're Annie Taylor's boy. The one with the mouth. Sit.", "choices": [
			{"vibe": "Respectful", "say": "Thank you, Mr. Carbone. It's an honor.", "reply": "Mister Carbone was my father. Everybody calls me Uncle Sal. You call me Uncle Sal.", "next": "b", "effects": {"crew_trust": 3}},
			{"vibe": "Wiseguy", "say": "The mouth's my best feature, Uncle Sal. Ask anybody.", "reply": "Your best feature is you're still young. Don't waste it.", "next": "b", "effects": {"ego": 2}},
			{"vibe": "Eager", "say": "Whatever you need, I'll do it. Anything.", "reply": "Anything is a big word. Little words, kid. Little words keep you out of trouble.", "result": "rebuttal", "effects": {"crew_trust": -1}},
		]},
		"b": {"speaker": "Uncle Sal", "line": "Three people in this neighborhood hold paper for me. Mrs. Tedesco at the candy store, Augie the barber, and Mickey at the newsstand on Bayview. You pick up, you bring it here. You don't read it, you don't count it, and you don't run.", "choices": [
			{"vibe": "Why Me?", "hint": "ask the obvious", "once": true, "say": "Can I ask why me, Uncle Sal? There's a hundred kids on this avenue.", "reply": "A hundred kids, ninety of 'em can't count and nine of 'em can't keep their mouth shut. You, I'm finding out.", "next": "b", "effects": {"respect": 1}},
			{"vibe": "The Last Guy", "hint": "who had this route before", "once": true, "say": "Who did this before me?", "reply": "Petey Leone. Petey started reading the slips. Now Petey sells shoes in Albany. Any other questions?", "next": "b"},
			{"vibe": "Simple Question", "say": "Why not run?", "reply": "Because Kearney's on the beat. A kid running with his pockets full is a kid Kearney stops. Walk like you're going to Mass.", "result": "end", "outcome": "go"},
			{"vibe": "Just Go", "say": "I'll be back before your coffee's cold.", "reply": "My coffee's always cold. Go.", "result": "end", "outcome": "go"},
		]}}
	Game.dialogue.start(tree, func(o):
		if o == "go":
			_start_numbers(), "Johnny")

func _start_numbers() -> void:
	active = "numbers"
	stage = "collect"
	collected = {}
	stopped_by_cop = false
	Game.time_hours = 10.0
	_job_card("numbers")
	for id in stops:
		stops[id].talk_prompt = {"candy": "Pick up from Mrs. Tedesco", "barber": "Pick up from Augie", "news": "Pick up from Mickey"}[id]

func _numbers_obj(lines: Array):
	var P: Dictionary = Game.world.points
	if Game.active_char != fr.johnny:
		lines.append("- Press 7: this is Johnny's job.")
		return null
	var best = null
	var bd = 1e9
	for id in ["candy", "barber", "news"]:
		var name = {"candy": "Mrs. Tedesco's candy store (Crescent Ave)", "barber": "Augie's barbershop (Crescent Ave)", "news": "Mickey's newsstand (Bayview Ave)"}[id]
		lines.append(("  [x] " if collected.has(id) else "  [ ] ") + name)
		if not collected.has(id):
			var d = Game.active_char.global_position.distance_to(stops[id].global_position)
			if d < bd:
				bd = d
				best = stops[id].global_position
	if collected.size() >= 3:
		lines.append("- Bring it all back to Uncle Sal. Walk.")
		return P["sal_talk"]
	lines.append("- Don't run near Officer Kearney.")
	return best

func _talk_stop(id: String) -> void:
	if active != "numbers" or collected.has(id):
		var idle = {"candy": "Mrs. Tedesco: \"Egg cream's a nickel. Slips are none of your business.\"", "barber": "Augie: \"Sit down, I'll take a little off the sides.\"", "news": "Mickey: \"Post, News, Mirror. Pick one or move along.\""}
		Game.notify(idle[id])
		return
	if Game.active_char != fr.johnny:
		Game.notify("They don't know this guy. Press 7 for Johnny.")
		return
	var tree = {}
	match id:
		"candy":
			tree = {"_start": "a", "a": {"speaker": "Mrs. Tedesco", "line": "Johnny Taylor. Your mother know you're doing this?", "choices": [
				{"vibe": "Sweet Talk", "say": "My mother thinks I'm buying you out of licorice, Mrs. T.", "reply": "Ha. Here. Inside the Daily News. Tell Sal the Rizzo girl hit, he owes her forty.", "result": "end", "outcome": "ok", "effects": {"family": 1}},
				{"vibe": "Straight", "say": "She knows I'm working. That's all she needs to know.", "reply": "That's what my husband used to say. Here. Go.", "result": "end", "outcome": "ok"},
			]}}
		"barber":
			tree = {"_start": "a", "a": {"speaker": "Augie", "line": "There he is. Sit, sit, I'm almost done with Mr. Lombardo. You hear Big Carm Russo's getting out of Dannemora next spring?", "choices": [
				{"vibe": "Gossip", "say": "Carm's coming home? Frankie's gonna love that.", "reply": "Frankie and Carm in the same bar. Somebody's gonna need a priest. Here's the envelope.", "result": "end", "outcome": "ok", "effects": {"crew_trust": 1}},
				{"vibe": "All Business", "say": "Just the envelope, Augie. I'm on a clock.", "reply": "On a clock. Twenty-two years old and he's on a clock. Here.", "result": "end", "outcome": "ok"},
			]}}
		"news":
			tree = {"_start": "a", "a": {"speaker": "Mickey", "line": "Johnny, listen, it's light this week. Forty short. My kid had the croup, I had to get the doctor.", "choices": [
				{"vibe": "Lean On Him", "say": "Sal don't do croup, Mickey. Find the forty.", "reply": "All right, all right! Here. That was the rent. Happy?", "result": "end", "outcome": "ok", "effects": {"ego": 2, "family": -2}},
				{"vibe": "Cover It ($40)", "cond": func(): return Game.clean() + Game.dirty() >= 40, "say": "Forget it. I'll put the forty in myself. Buy the kid some oranges.", "reply": "You're a good kid, Johnny. I won't forget this.", "result": "end", "outcome": "cover", "effects": {"crew_trust": 2, "family": 1}},
				{"vibe": "Let It Slide", "say": "I'll tell Sal you're short. He'll understand.", "reply": "He won't. But thanks for saying it.", "result": "end", "outcome": "short", "effects": {"respect": -2}},
			]}}
	Game.dialogue.start(tree, func(o):
		if o == "cover":
			Game.spend(40)
		if o in ["ok", "cover", "short"]:
			collected[id] = o
			stops[id].talk_prompt = ""
			Game.give_item("numbers slips")
			Game.notify("Picked up the slips. %d of 3." % collected.size())
			if collected.size() == 3:
				Game.notify("That's all three. Walk them back to Uncle Sal.", 5.0), "Johnny")

func _numbers_tick(_delta: float) -> void:
	if Game.active_char != fr.johnny or stopped_by_cop or Game.ui_lock or kearney == null or not kearney.alive:
		return
	if collected.size() == 0:
		return
	var p = Game.active_char
	var d = p.global_position.distance_to(kearney.global_position)
	var running = Input.is_action_pressed("sprint") and Vector2(p.velocity.x, p.velocity.z).length() > 4.5
	if d < 11.0 and (running or p.armed() and p.aiming) and kearney.can_see(p.eye() if p.has_method("eye") else p.global_position + Vector3(0, 1.6, 0), 14.0):
		stopped_by_cop = true
		_kearney_stop()

func _kearney_stop() -> void:
	kearney.stop()
	kearney.look_at(Game.active_char.global_position, Vector3.UP)
	kearney.rotation.x = 0
	var tree = {"_start": "a", "a": {"speaker": "Officer Kearney", "line": "Whoa, whoa. Where's the fire, Taylor? What've you got in the pockets?", "choices": [
		{"vibe": "Choirboy", "say": "Late for Mass, Officer. Father Doyle locks the doors.", "reply": "Mass is Sunday, genius. ...Go on. Walk. I see you running again, I empty those pockets.", "result": "end", "outcome": "free", "effects": {"ego": -1}},
		{"vibe": "Grease Him ($20)", "cond": func(): return Game.clean() + Game.dirty() >= 20, "say": "Here. For the Policemen's Ball. I hear the band's terrific.", "reply": "Very generous. The Ball thanks you. Walk, don't run.", "result": "end", "outcome": "bribe", "effects": {"fed": 1}},
		{"vibe": "Wiseguy", "say": "Pockets? I got lint and a picture of your wife.", "reply": "Hands on the wall.", "result": "rebuttal", "effects": {"ego": 2}},
		{"vibe": "Bolt", "say": "(Johnny runs.)", "result": "end", "outcome": "run"},
	]}}
	Game.dialogue.start(tree, func(o):
		if o == "bribe":
			Game.spend(20)
		if o == "run":
			Game.crime("assault", kearney.global_position, 1, false)
			kearney.witness("fleeing", Game.active_char.global_position, 1)
		get_tree().create_timer(4.0).timeout.connect(func(): stopped_by_cop = false), "Johnny")

func _numbers_turn_in() -> void:
	var short = collected.values().has("short")
	var covered = collected.values().has("cover")
	var tree = {"_start": "a", "a": {"speaker": "Uncle Sal", "line": "Sit. Don't hand it to me, put it under the paper. ...Mickey's light." if short else "Sit. Don't hand it to me, put it under the paper. ...It's all here." , "choices": [
		{"vibe": "Explain", "cond": func(): return short, "say": "His kid was sick, Uncle Sal. He'll make it up.", "reply": "Everybody's kid is sick. Next time, you make it up. Out of your end. That's how you learn.", "result": "end", "outcome": "paid", "effects": {"respect": -1}},
		{"vibe": "Modest", "cond": func(): return not short, "say": "Just did what you said. Walked the whole way.", "reply": "Fifty dollars. And something better than money: I know your face now.", "result": "end", "outcome": "paid", "effects": {"respect": 5, "crew_trust": 3}},
		{"vibe": "Mention Mickey", "cond": func(): return covered, "say": "Mickey was forty short. I covered it. His kid was sick.", "reply": "You covered it. ...With your own money. Bobby said you had a heart. That's good and bad. Here, fifty, and twenty for Mickey's kid.", "result": "end", "outcome": "paid_more", "effects": {"respect": 6}},
	]}}
	Game.dialogue.start(tree, func(o):
		if o == "paid" or o == "paid_more":
			Game.take_item("numbers slips")
			Game.take_item("numbers slips")
			Game.take_item("numbers slips")
			Game.money["Johnny"]["clean"] += 70 if o == "paid_more" else 50
			_finish("numbers", "Johnny is on Uncle Sal's payroll.\nNext: Bobby has a job on the waterfront. Press 8."), "Johnny")

func _beat_cop(_delta: float) -> void:
	if kearney == null or not is_instance_valid(kearney) or not kearney.alive:
		return
	if kearney.state != kearney.IDLE or stopped_by_cop:
		return
	if not kearney.has_target:
		var a = Vector3(-70, 0, 22.0)
		var b = Vector3(70, 0, 22.0)
		var goal = a if kearney.global_position.x > 0.0 else b
		kearney.move_to(goal, kearney.walk_speed)

# ================================================================== 2. OFF THE BACK OF A TRUCK
func _start_truck() -> void:
	active = "truck"
	stage = "intro"
	Game.time_hours = 5.5
	_job_card("truck")
	var P: Dictionary = Game.world.points
	truck = Game.main.spawn_car("Hauler Box Van", Color(0.9, 0.88, 0.82), P["truck_spawn"], -PI / 2)
	truck.mission_car = true
	truck.driver = "ai"
	truck.route_speed = 9.0
	truck.ai_mode = "parked"
	var lbl = Label3D.new()
	lbl.text = "LUCKY STAR TOBACCO"
	lbl.font_size = 90
	lbl.pixel_size = 0.01
	lbl.modulate = Color(0.7, 0.1, 0.1)
	lbl.position = Vector3(1.08, 1.6, 0.5)
	lbl.rotation.y = PI / 2
	truck.add_child(lbl)
	var l2 = lbl.duplicate()
	l2.position = Vector3(-1.08, 1.6, 0.5)
	l2.rotation.y = -PI / 2
	truck.add_child(l2)
	Game.notify("Bobby (V.O.): Lucky Star tobacco. Forty thousand cartons a week come off Pier 9.", 6.0)
	Game.hud.show_subtitle("Bobby", "Lucky Star tobacco. Forty thousand cartons a week come off this pier. Nobody misses one truck.")
	get_tree().create_timer(6.0).timeout.connect(func():
		if active != "truck":
			return
		var dest = Game.world.nearest_road_node(Vector3(-30, 0, 150))
		truck.set_path_to(dest)
		truck.ai_mode = "route"
		stage = "tail"
		Game.hud.show_subtitle("Bobby", "There he goes. Not too close. Let him think he's alone.")
		Game.notify("Follow the truck. Not too close, not too far.", 5.0))

func _truck_obj(lines: Array):
	match stage:
		"intro":
			lines.append("- Wait for the truck to pull out.")
			return truck.global_position if truck else null
		"tail":
			var d = Game.active_char.global_position.distance_to(truck.global_position) if Game.vehicle == null else Game.vehicle.global_position.distance_to(truck.global_position)
			lines.append("- Tail the Lucky Star truck: %d m%s" % [int(d), "  (TOO CLOSE)" if d < 15.0 else ("  (falling behind)" if d > 70.0 else "")])
			return truck.global_position
		"talk":
			lines.append("- The driver stopped for coffee. Have a word with him.")
			return driver.global_position if driver else truck.global_position
		"deliver":
			lines.append("- Drive the truck to Kowal Bros. Auto Salvage. Stosh is waiting.")
			return Game.world.points["scrap_gate"]
	return null

func _truck_tick(delta: float) -> void:
	if truck == null or not is_instance_valid(truck):
		_fail("The truck's gone.")
		return
	var me: Vector3 = Game.vehicle.global_position if Game.vehicle else Game.active_char.global_position
	match stage:
		"tail":
			var d = me.distance_to(truck.global_position)
			if d < 15.0:
				close_t += delta
				if close_t > 6.0:
					_fail("The driver made you and floored it to the nearest precinct house.")
					truck.ai_mode = "leave"
					truck.set_path_to(Game.world.random_road_node())
					return
			else:
				close_t = max(close_t - delta * 0.5, 0.0)
			if d > 110.0:
				_fail("You lost the truck.")
				return
			if truck.ai_mode == "parked":
				stage = "talk"
				driver = Game.main.spawn_npc("worker", {"coat": Color(0.55, 0.5, 0.4), "pants": Color(0.3, 0.3, 0.32), "tie_on": false, "hair_style": "balding", "hair": Color(0.35, 0.25, 0.15), "bulk": 1.2, "skin": Color(0.9, 0.72, 0.62)},
					truck.global_position + truck.global_transform.basis.x * 2.2 + Vector3(0, 0.1, 0), truck.rotation.y, "Truck Driver")
				driver.talk_prompt = "Talk to the driver"
				driver.talk_fn = func(_n): _talk_driver()
				truck.driver = "ai"
				Game.hud.show_subtitle("Bobby", "Coffee break. Every morning, same diner, same twenty minutes. Let's go say hello.")
		"deliver":
			if truck.global_position.distance_to(Game.world.points["scrap_gate"]) < 9.0 and Game.vehicle == truck:
				stage = "done"
				_truck_payday()

func _talk_driver() -> void:
	if Game.active_char != fr.bobby:
		Game.dialogue.bark("Truck Driver: \"Do I know you?\"")
		return
	var tree = {"_start": "a", "a": {"speaker": "Truck Driver", "line": "Help you with something, pal?", "choices": [
		{"vibe": "Lunch Money ($200)", "cond": func(): return Game.clean() + Game.dirty() >= 200, "say": "Long morning. Here's two hundred. Take a long lunch. Real long. The keys stay in the truck.", "reply": "Two hundred... I was in the men's room twenty minutes. Didn't see nothing. Never seen you.", "result": "end", "outcome": "paid", "effects": {"crew_trust": 2}},
		{"vibe": "Union Talk", "say": "Your local's got a problem with this truck. You don't want to be in it when the problem shows up.", "reply": "My local? I'm Teamsters thirty years, pal. Who are you?", "result": "rebuttal"},
		{"vibe": "Show the Gun", "say": "(Bobby opens his coat.) Keys. Now. Then go eat your eggs.", "reply": "Okay! Okay. They're in it. I don't want no trouble.", "result": "end", "outcome": "gun", "effects": {"ego": 2, "fed": 1}},
	]}}
	Game.dialogue.start(tree, func(o):
		if o == "paid":
			Game.spend(200)
		if o == "gun":
			Game.crime("assault", Game.active_char.global_position, 1, false)
		if o in ["paid", "gun"]:
			driver.talk_prompt = ""
			driver.move_to(Game.world.points["diner_stop"] + Vector3(6, 0, -4), 1.4)
			truck.driver = ""
			truck.ai_mode = "parked"
			stage = "deliver"
			Game.notify("Take the truck (F) to Kowal's scrapyard.", 5.0), "Bobby")

func _truck_payday() -> void:
	Game.main.exit_car()
	var tree = {"_start": "a", "a": {"speaker": "Stosh", "lines": [["Stosh", "(wiping his hands on a rag) Bobby McCormick. Whose truck is that?"], ["Bobby", "Yours, Stosh. For the right number."]], "line": "Lucky Star. Nice. Pull it in the back, my boys unload, you never saw me. Twenty-five hundred.", "choices": [
		{"vibe": "Take It", "say": "Pleasure doing business, Stosh.", "reply": "Pleasure's mine. Bring me another one, I pay the same.", "result": "end", "outcome": "ok", "effects": {"crew_trust": 3}},
		{"vibe": "Haggle", "say": "Forty thousand cartons, Stosh. Thirty-five hundred.", "reply": "Three thousand and you don't insult me again.", "result": "end", "outcome": "more", "effects": {"ego": 2}},
	]}}
	Game.dialogue.start(tree, func(o):
		Game.money["Bobby"]["dirty"] += 3000 if o == "more" else 2500
		if truck and is_instance_valid(truck):
			truck.queue_free()
		_finish("truck", "Bobby moved his first truck. He split it with Johnny and Frankie down to the dollar.\nNext: Frankie's card game. Press 9."), "Bobby")

# ================================================================== 3. SORE LOSER
func _card_obj(lines: Array):
	match stage:
		"chase":
			var d = Game.active_char.global_position.distance_to(eddie.global_position)
			lines.append("- Catch Eddie Fusco before he gets away (%d m)" % int(d))
			return eddie.global_position
		"talk":
			lines.append("- Have a word with Eddie.")
			return eddie.global_position
	return null

func _card_tick(_delta: float) -> void:
	if eddie == null or not is_instance_valid(eddie):
		return
	if not eddie.alive and stage != "dead":
		stage = "dead"
		Game.meter_add("respect", -8)
		_fail("Eddie's dead. Dead men don't pay, Frankie. Now there's a body on the avenue and Sal is going to hear about it.")
		return
	if stage == "chase":
		var d = Game.active_char.global_position.distance_to(eddie.global_position)
		if d < 2.2:
			stage = "talk"
			eddie.stop()
			eddie._set_state(eddie.COWER)
			eddie.cowering_forever = true
			eddie.talk_prompt = "Collect from Eddie"
			eddie.state = eddie.IDLE
			eddie.visual.pose = "hands_up"
			Game.hud.show_subtitle("Eddie", "Okay! Okay, Frankie! I give up! Don't hit me in the face, I got a wedding Saturday!")
			return
		if d > 140.0:
			_fail("Eddie got away. Frankie writes his name in the little green notebook.")
			eddie.queue_free()
			return
		if not eddie.has_target and eddie_i < eddie_path.size():
			eddie.move_to(eddie_path[eddie_i], 5.2)
			eddie_i += 1
		elif not eddie.has_target:
			eddie_i = 0

func start_card_if_ready() -> void:
	## called by freeroam when Frankie walks into the Lounge
	if active != "" or available() != "card" or Game.active_char != fr.frankie:
		return
	active = "card"
	stage = "chase"
	Game.time_hours = 23.0
	_job_card("card")
	var P: Dictionary = Game.world.points
	eddie = Game.main.spawn_npc("civilian", {"coat": Color(0.6, 0.45, 0.25), "pants": Color(0.35, 0.3, 0.25), "shirt": Color(0.85, 0.75, 0.55), "tie_on": false, "plaid": true,
		"hair_style": "pompadour", "hair": Color(0.15, 0.1, 0.06), "body": "male_c", "skin": Color(0.88, 0.7, 0.58)}, P["lounge_inside"] + Vector3(-1.5, 0.1, -3.0), 0.0, "Eddie")
	eddie.wander_t = 99999.0
	eddie.talk_fn = func(_n): _talk_eddie()
	eddie.talk_prompt = ""
	eddie_path = [P["lounge_door"] + Vector3(0, 0, 3), Vector3(-30, 0, 22.5), Vector3(-30, 0, 60), Vector3(-37.5, 0, 82), Vector3(-82, 0, 82.5),
		Vector3(-82.5, 0, 140), Vector3(-37.5, 0, 142.5), Vector3(-23, 0, 100)]
	eddie_i = 0
	Game.hud.show_subtitle("Eddie", "Frankie! I was just... my mother's sick! I'll bring it Tuesday!")
	Game.notify("Eddie Fusco owes the game eight hundred. He's running. Catch him.", 5.0)

func _talk_eddie() -> void:
	if stage != "talk":
		return
	var tree = {"_start": "a", "a": {"speaker": "Eddie", "lines": [["Frankie", "Eddie. Eddie, Eddie, Eddie. Where you going, Eddie? The game's that way."], ["Eddie", "Frankie! Hey! I was just getting cigarettes!"], ["Frankie", "You don't smoke, Eddie."]], "line": "Frankie, I swear on my mother, I was gonna pay. Eight hundred, I know, I know!", "choices": [
		{"vibe": "Frankie's Way", "say": "Your mother's at bingo, Eddie. I just saw her. Empty your pockets. All of them. The shoe too.", "reply": "Here! Here's six-forty and the watch! It's a good watch!", "result": "end", "outcome": "rough", "effects": {"ego": 3, "crew_trust": 1}},
		{"vibe": "Friendly Reminder", "say": "Eddie. Eddie. Relax. Four hundred tonight, four hundred Friday. Then we're friends again.", "reply": "Four tonight. Here. Friday, Frankie, I swear. You're a gentleman.", "result": "end", "outcome": "split", "effects": {"crew_trust": 3}},
		{"vibe": "Let It Go", "say": "Get outta here. And don't ever sit at my table again.", "reply": "God bless you, Frankie! God bless you!", "result": "end", "outcome": "free", "effects": {"respect": -4}},
	]}}
	Game.dialogue.start(tree, func(o):
		match o:
			"rough":
				Game.money["Frankie"]["dirty"] += 640
				Game.give_item("Eddie's watch")
				if Game.police and eddie.can_see(Game.active_char.global_position + Vector3(0, 1.6, 0), 5.0):
					pass
			"split":
				Game.money["Frankie"]["dirty"] += 400
			"free":
				pass
		eddie.talk_prompt = ""
		eddie.cowering_forever = false
		eddie.visual.pose = "normal"
		eddie.move_to(Vector3(-82, 0, 140), 4.0)
		var msg = {"rough": "Frankie got his money, a watch, and a story he'll tell for twenty years.", "split": "Frankie got half now. Eddie paid the rest Friday, early.", "free": "Frankie let him walk. He wrote Eddie's name in the little green notebook anyway."}
		_finish("card", msg.get(o, "")), "Frankie")

# ------------------------------------------------------------------ autotest
func autotest() -> void:
	## Runs each job's logic end to end without a player at the keyboard.
	var M = Game.main
	await _drive_dialogue(0)
	fr.flags["met_frankie"] = true
	Game.police.reset()
	M.switch_to("Johnny")
	var lines = []
	var mk = objective(lines)
	print("ACT1 TEST: next=", available(), " marker=", mk, " lines=", lines)
	_start_numbers()
	for id in stops:
		collected[id] = "short" if id == "news" else "ok"
		Game.give_item("numbers slips")
	lines = []
	print("ACT1 TEST: numbers obj marker=", objective(lines), " ", lines)
	print("ACT1 TEST: hint=", get_hint().left(40))
	Game.money["Johnny"]["clean"] += 50
	_finish("numbers", "test")
	print("ACT1 TEST: numbers done=", done.get("numbers", false), " next=", available())
	# truck
	_start_truck()
	await get_tree().create_timer(8.0).timeout
	print("ACT1 TEST: truck stage=", stage, " mode=", truck.ai_mode, " pos=", truck.global_position)
	await get_tree().create_timer(6.0).timeout
	print("ACT1 TEST: truck moved to ", truck.global_position, " speed=", truck.speed, " active=", active)
	if active == "":
		print("ACT1 TEST: (truck failed as expected with no tailing player)")
		active = "truck"
	stage = "deliver"
	_truck_payday()
	await _drive_dialogue(1)
	print("ACT1 TEST: truck done=", done.get("truck", false), " bobby dirty=", Game.money["Bobby"]["dirty"])
	# card
	var fk = Game.characters["Frankie"]
	Game.police.reset()
	M.switch_to("Frankie")
	start_card_if_ready()
	print("ACT1 TEST: card active=", active, " eddie=", eddie != null)
	await get_tree().create_timer(4.0).timeout
	print("ACT1 TEST: eddie ran to ", eddie.global_position, " stage=", stage)
	fk.global_position = eddie.global_position + Vector3(1.0, 0.1, 0)
	await get_tree().create_timer(0.5).timeout
	print("ACT1 TEST: caught stage=", stage)
	_talk_eddie()
	await _drive_dialogue(1)
	print("ACT1 TEST: card done=", done.get("card", false), " frankie dirty=", Game.money["Frankie"]["dirty"])
	Game.police.reset()
	M.switch_to("Johnny")

func _drive_dialogue(pick: int) -> void:
	## test helper: skip lines and pick a choice until the conversation ends
	for i in 300:
		if not Game.dialogue.active:
			return
		Game.dialogue._skip = true
		if Game.hud._choice_cb.is_valid():
			Game.hud._pick(pick)
		await get_tree().create_timer(0.1).timeout
