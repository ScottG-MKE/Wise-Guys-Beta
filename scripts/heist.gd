extends Node
## COLD OPEN: The Global Express Heist. December 11, 1978, 3:12 AM.
## Play as Bobby: get inside, handle the night supervisor (vibe dialogue), grab the take,
## shoot it out with Port Authority guards, lose the cops, crush the van.

var stage = "intro"
var bobby
var frankie
var nicky
var walt
var workers: Array = []
var van
var loot_items: Array = []
var loot_taken = 0
var loot_needed = 4
var take = 0
var guard_timer = -1.0
var guards_spawned = false
var _obj_t = 0.0
var _base_obj = ""

const MASK := {"hat": "ski", "hat_color": Color(0.07, 0.07, 0.08)}

func begin() -> void:
	Game.reset_state()
	Game.checkpoint = "heist"
	Game.time_hours = 3.2
	Game.time_running = false
	var w = Game.world
	var M = Game.main
	van = M.spawn_car("Hauler Box Van", Color(0.2, 0.23, 0.26), w.points["van_spawn"] + Vector3(0, 0.3, 0), PI / 2, true)
	van.mission_car = true
	bobby = M.make_character("Bobby", ["pump", "auto45"], w.points["heist_spawn"] + Vector3(0, 0.1, 0), 0.0, MASK)
	M.set_active(bobby)
	frankie = M.spawn_npc("crew", M.LOOKS["Frankie"].merged(MASK, true), Vector3(202.5, 0.1, -5.5), 0.0, "Frankie")
	frankie.state = frankie.FOLLOW
	frankie.follow_offset = Vector3(1.8, 0, 1.6)
	nicky = M.spawn_npc("crew", {"coat": Color(0.3, 0.32, 0.25), "pants": Color(0.2, 0.2, 0.2), "hair_style": "slick", "hat": "ski", "hat_color": Color(0.25, 0.1, 0.08), "height": 1.04}, Vector3(194.5, 0.1, -0.5), PI, "Nicky")
	nicky.state = nicky.IDLE
	nicky.stationary = true
	walt = M.spawn_npc("vip", {"coat": Color(0.55, 0.55, 0.5), "shirt": Color(0.8, 0.8, 0.9), "tie": Color(0.2, 0.25, 0.5), "hair": Color(0.6, 0.6, 0.6), "hair_style": "bald", "glasses": true, "bulk": 1.15}, w.points["walt"], PI, "Walt")
	walt.on_death = func(_n): _fail("Walt was the only one who could open the cage.")
	walt.cowering_forever = true
	var i = 0
	for p in w.points["workers"]:
		var wk = M.spawn_npc("worker", {"coat": Color(0.3, 0.35, 0.45), "pants": Color(0.25, 0.28, 0.35), "tie_on": false, "hair_style": ["curly", "slick", "pompadour"][i % 3], "skin": [Color(0.6, 0.42, 0.3), Color(0.9, 0.72, 0.6), Color(0.45, 0.3, 0.22)][i % 3]}, p, randf() * TAU, "Night shift")
		workers.append(wk)
		i += 1
	Game.cam.snap()
	Game.police.enabled = true
	Game.music.play_intro()
	Game.cutscene.play([
		{"from": Vector3(150, 26, 60), "to": Vector3(166, 18, 42), "look": Vector3(200, 3, -20), "dur": 6.0,
			"title": "QUEENS INTERNATIONAL AIRPORT\nDecember 11, 1978  -  3:12 A.M.", "title_secs": 5.0},
		{"from": Vector3(188, 2.2, 5), "to": Vector3(190.5, 1.9, 3.0), "look": Vector3(196, 1.5, -2.5), "dur": 7.5,
			"subs": [[0.4, "Nicky", "Three minutes, Bobby. In and out. Three minutes, I swear to God."], [4.0, "Bobby", "No names. Not inside, not out here, not ever."]]},
		{"from": Vector3(205, 1.8, -1.5), "to": Vector3(204, 1.75, -2.5), "look": Vector3(200, 1.6, -6), "dur": 8.5,
			"subs": [[0.3, "Frankie", "So what do I call you then, Santa Claus?"], [3.2, "Bobby", "You call me nothing. You say nothing. Masks on."], [6.4, "Frankie", "Ho. Ho. Ho."]]},
	], func():
		Game.music.fade_intro()
		_set_stage("enter"))

func _mission_bodies() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		n.street = false

func _set_stage(s: String) -> void:
	_mission_bodies()
	stage = s
	var w = Game.world
	var T = Game.tutorial
	match s:
		"enter":
			_obj("Get inside the Global Express cargo terminal.", w.points["terminal_door"])
			if T:
				T.tip("move", 9.0)
				T.tip("map", 8.0)
		"talk":
			_obj("Make the night supervisor (Walt) open the valuables cage.", walt.global_position)
		"loot":
			_obj("Grab the take: %d / %d" % [loot_taken, loot_needed], w.points["loot"][0] if loot_needed == 4 else Vector3(183, 0, -23))
			if T:
				T.tip("pickup", 9.0)
		"to_van":
			_obj("Port Authority is here! Fight your way back to the van.", van.global_position)
			if T:
				T.tip("aim", 11.0)
				T.tip("cover", 9.0)
		"escape":
			_obj("Lose the cops. Break their line of sight and get out of the area.", null)
			if T:
				T.tip("escape", 10.0)
		"dump":
			_obj("Ditch the van in the crusher at Kowal Bros. Auto Salvage (Shore Rd and Flood St, Brooklyn).", w.points["crusher"])
		"outro":
			_obj("", null)

func _obj(text: String, marker) -> void:
	_base_obj = text
	Game.hud.set_objective(text)
	Game.main.set_marker(marker)

func _process(delta: float) -> void:
	if bobby == null or stage == "outro":
		return
	_obj_t -= delta
	if _obj_t <= 0.0 and _base_obj != "":
		_obj_t = 0.5
		var d: int = Game.main.marker_distance()
		Game.hud.set_objective(_base_obj + ("\n(%d m)" % d if d > 4 else ""))
	match stage:
		"enter":
			var p: Vector3 = bobby.global_position
			if p.x > 171 and p.x < 229 and p.z < -15 and p.z > -49:
				_storm_in()
		"loot", "to_van":
			if guard_timer > 0.0:
				guard_timer -= delta
				if guard_timer <= 0.0:
					_spawn_guards()
		"dump":
			if Game.vehicle == van:
				Game.main.set_marker(Game.world.points["crusher"])
			else:
				Game.main.set_marker(van.global_position)

func _storm_in() -> void:
	_set_stage("talk")
	Game.hud.show_subtitle("Frankie", "EVERYBODY ON THE FLOOR! Hands where I can see 'em! Nobody's a hero tonight!")
	get_tree().create_timer(3.5).timeout.connect(Game.hud.hide_subtitle)
	for wk in workers:
		wk.cowering_forever = true
		wk.state = wk.COWER
		wk.state_t = 0.0
	walt.state = walt.COWER
	walt.state_t = 0.0
	walt.talk_prompt = "Talk to Walt, the night supervisor"
	walt.talk_fn = func(_n): _talk_walt()

func _talk_walt() -> void:
	walt.talk_prompt = ""
	var tree = {
		"_start": "a",
		"a": {"speaker": "Walt", "line": "Wh-who are you people? This is a federal bonded facility! You can't be in here!", "choices": [
			{"vibe": "Calm & Professional", "say": "Walt. Breathe. Nobody gets hurt tonight. We know your name, we know your shift, we know your wife's name is Marie. Open the cage.", "reply": "...Okay. Okay. Just... nobody touches my guys.", "next": "b", "effects": {"crew_trust": 3}},
			{"vibe": "Psycho", "say": "OPEN IT! OPEN THE CAGE OR I PAINT THESE WALLS WITH YOU!", "reply": "(Walt panics and slams the silent alarm under his desk.) It's open! It's open! Oh God, oh God...", "result": "end", "outcome": "alarm", "effects": {"ego": 5}},
			{"vibe": "Crack a Joke", "say": "Relax, pal. We're from the Christmas Club. Came to make a withdrawal.", "reply": "You think this is funny?! I got a heart condition!", "result": "rebuttal"},
			{"vibe": "Lie", "say": "Port Authority audit, Walt. Surprise inspection.", "reply": "At three in the morning? In ski masks? I'm tired, mister, I ain't stupid.", "result": "rebuttal"},
		]},
		"b": {"speaker": "Walt", "line": "The cage takes two keys. I got one. The other's in the dispatch office. Gus's desk, top drawer.", "choices": [
			{"vibe": "Ask About the Floor", "hint": "who else is in the building", "once": true, "say": "How many on the floor tonight, Walt? Don't round down.", "reply": "Four on the loading dock. Two Port Authority on the gate. They switch at four. That's the truth, mister.", "next": "b", "effects": {"crew_trust": 1}},
			{"vibe": "Patient", "say": "Then you're gonna walk my friend to Eddie's desk, real slow, and walk right back. Nice and easy.", "reply": "(The second key turns.) It's open. God help me, it's open.", "result": "end", "outcome": "smooth", "effects": {"crew_trust": 5}},
			{"vibe": "Threaten", "say": "(Bobby presses the shotgun to Walt's chest.) You got two seconds to stop lying to me.", "reply": "Okay! It's on my keyring! Both of 'em! I'm sorry, I'm sorry!", "result": "end", "outcome": "smooth", "effects": {"ego": 3}},
			{"vibe": "Walk Away", "say": "Forget the cage. Load whatever's on the pallets out front. We're on a clock.", "reply": "Frankie: Are you kidding me? The whole score's in that cage!", "reply_speaker": "Frankie", "result": "end", "outcome": "lazy", "effects": {"crew_trust": -5}},
		]},
	}
	Game.dialogue.start(tree, _walt_done, "Bobby")

func _walt_done(outcome: String) -> void:
	var w = Game.world
	match outcome:
		"alarm":
			Game.police.report(2, w.points["terminal_inside"], "alarm")
			guard_timer = 14.0
			_open_cage()
			Game.notify("Walt hit the alarm. You've got maybe fifteen seconds.", 5.0)
		"lazy":
			loot_needed = 2
			guard_timer = 45.0
			_make_loot([Vector3(180, 2.0, -22), Vector3(186, 2.0, -24)], [180000, 140000])
			Game.notify("Pallet freight only. A fraction of the score.", 4.0)
		_:
			guard_timer = 55.0
			_open_cage()
	_set_stage("loot")

func _open_cage() -> void:
	var door = Game.world.nodes["vault_door"]
	if is_instance_valid(door):
		var tw = create_tween()
		tw.tween_property(door, "position:y", 6.5, 1.5)
		tw.tween_callback(door.queue_free)
	var pts: Array = Game.world.points["loot"]
	_make_loot(pts, [2100000, 1450000, 1300000, 950000])

func _make_loot(pts: Array, values: Array) -> void:
	var w = Game.world
	for i in pts.size():
		var p: Vector3 = pts[i]
		var is_cash = i % 2 == 0
		var m = w.box(Vector3(0.9, 0.6, 0.7) if is_cash else Vector3(0.7, 0.45, 0.5), p + Vector3(0, 0.3, 0), Color(0.25, 0.3, 0.2) if is_cash else Color(0.35, 0.2, 0.1), false, null, 0.0, 0.0)
		var it = w.add_interact(p, "Grab the %s" % ("cash bags" if is_cash else "jewelry box"), Callable(), 2.4)
		var val: int = values[i]
		it.action = func(_p):
			it.queue_free()
			m.queue_free()
			_take(val)
		loot_items.append(it)

func _take(val: int) -> void:
	loot_taken += 1
	take += val
	Game.sfx.play_ui(Game.sfx.cash)
	Game.notify("The take so far: $%s" % Game.fmt_money(take), 3.0)
	if loot_taken >= loot_needed:
		_set_stage("to_van")
		if not guards_spawned:
			guard_timer = 2.0
	else:
		_set_stage("loot")

func _spawn_guards() -> void:
	if guards_spawned:
		return
	guards_spawned = true
	var M = Game.main
	var look = {"coat": Color(0.25, 0.27, 0.3), "pants": Color(0.2, 0.22, 0.25), "hat": "cop", "hat_color": Color(0.2, 0.22, 0.25), "tie": Color(0.05, 0.05, 0.08), "shirt": Color(0.6, 0.65, 0.75)}
	for p in Game.world.points["guard_spawns"]:
		var g = M.spawn_npc("guard", look, p + Vector3(0, 0.1, 0), PI / 2, "Port Authority guard")
		g.hostile = true
		g.state = g.COMBAT
	var c = Game.police.spawn_unit(true, Game.world.points["terminal_inside"])
	Game.hud.radio_chatter("PORT AUTHORITY: Units to Building 261, armed robbery in progress! Seal the cargo gate!")
	Game.hud.show_subtitle("Frankie", "We got company! Bobby, the van! Go, go, go!")
	get_tree().create_timer(3.0).timeout.connect(Game.hud.hide_subtitle)
	if stage == "loot":
		_set_stage("loot")

func on_enter_car(car) -> void:
	if car != van:
		return
	if stage in ["enter", "talk"]:
		Game.notify("You didn't come here for a drive. Get inside first.")
		return
	if stage == "loot":
		Game.notify("Not without the take! (%d / %d)" % [loot_taken, loot_needed])
		return
	if stage == "to_van":
		for c in [frankie, nicky]:
			if is_instance_valid(c):
				c.queue_free()
		Game.hud.show_subtitle("Nicky", "GO GO GO! Get us outta here!")
		get_tree().create_timer(2.5).timeout.connect(Game.hud.hide_subtitle)
		Game.police.report(3, van.global_position, "robbery", true)
		Game.radio.dial = 104.3
		_set_stage("escape")

func on_heat_cleared() -> void:
	if stage == "escape":
		_set_stage("dump")
		Game.hud.show_subtitle("Nicky", "We lost 'em! We lost 'em! Kowal's yard, the crusher. Nobody ever sees this van again.")
		get_tree().create_timer(5.0).timeout.connect(Game.hud.hide_subtitle)

func on_car_crushed(car) -> void:
	if car != van:
		return
	if stage not in ["dump", "escape"]:
		return
	_set_stage("outro")
	Game.police.enabled = false
	Game.police.reset()
	Game.money["Bobby"]["dirty"] += take
	await get_tree().create_timer(2.5).timeout
	var c: Vector3 = Game.world.points["crusher"]
	Game.cutscene.play([
		{"from": c + Vector3(12, 7, 12), "to": c + Vector3(7, 4, 8), "look": c + Vector3(0, 1, 0), "dur": 7.0,
			"subs": [[0.3, "Bobby (V.O.)", "Five point eight million. Cash, gold and stones. Biggest score this country ever saw."], [4.0, "Bobby (V.O.)", "Everybody in that van was gonna be rich."]]},
		{"from": c + Vector3(-4, 1.5, 10), "to": c + Vector3(-6, 2.0, 14), "look": c + Vector3(0, 1, 0), "dur": 7.5,
			"subs": [[0.3, "Bobby (V.O.)", "But money like that doesn't make you rich. It makes you nervous."], [4.2, "Bobby (V.O.)", "And nervous men talk."]]},
		{"from": c + Vector3(0, 30, 30), "to": c + Vector3(0, 60, 60), "look": c, "dur": 5.0, "title": "ELEVEN YEARS EARLIER", "title_secs": 5.0,
			"call": func(): Game.hud.fade_to(1.0, 4.5)},
	], func():
		Game.checkpoint = "freeroam"
		get_tree().reload_current_scene())

func get_hint() -> String:
	match stage:
		"enter":
			return "Walk through the open door of Building 261, right in front of the van. Frankie follows you in."
		"talk":
			return "Walt is at the desk on the left. Talk to him (E). Calm & Professional gets the cage open quietly. Psycho works too, but he hits the alarm."
		"loot":
			return "The take is in the cage at the back right. Walk up to each bag or box and press E. The yellow beam marks the next one."
		"to_van":
			return "Port Authority guards are outside. Use crates for cover, aim with right mouse (auto-aim helps), then get to the black van and press F."
		"escape":
			return "Drive away from the red circle on the map and out of the cops' sight. Turning corners between buildings shakes them fastest."
		"dump":
			return "Kowal Bros. Auto Salvage is the S on the map, on Flood St near the river. Drive into the yard, stop on the crusher, press E."
	return ""

func _fail(why: String) -> void:
	if stage == "outro":
		return
	Game.main.player_down("whacked", "MISSION FAILED: " + why)

func autotest() -> void:
	# drive the mission end to end without a human: storm in, talk, loot, van, escape, crush
	print("HEIST TEST: stage=", stage)
	bobby.global_position = Game.world.points["terminal_inside"] + Vector3(0, 0.2, -6)
	await get_tree().create_timer(0.5).timeout
	print("HEIST TEST: after entering, stage=", stage)
	_walt_done("smooth")
	for it in loot_items.duplicate():
		if is_instance_valid(it):
			it.use(bobby)
	print("HEIST TEST: take=", take, " stage=", stage)
	await get_tree().create_timer(3.0).timeout
	var guards = 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role == "guard":
			guards += 1
	print("HEIST TEST: guards spawned=", guards)
	bobby.global_position = van.global_position - van.global_transform.basis.x * 2.0
	Game.main.enter_car(bobby, van)
	print("HEIST TEST: in van, stage=", stage, " heat=", Game.police.heat)
	Game.police.clear_heat()
	print("HEIST TEST: after losing cops, stage=", stage)
	van.global_position = Game.world.points["crusher"] + Vector3(0, 0.4, 0)
	van.speed = 0.0
	await get_tree().create_timer(0.3).timeout
	if Game.main.shot_dir != "":
		await Game.main._shot("05_heist_at_crusher")
	Game.main.crush_car(van)
	print("HEIST TEST: crushed, stage=", stage, " bobby dirty=", Game.money["Bobby"]["dirty"])
	await get_tree().create_timer(4.0).timeout
	if Game.main.shot_dir != "":
		await Game.main._shot("06_outro")
