extends Node
## CHAPTER ONE (prototype): Crescent Avenue, Brooklyn, September 1967. Free roam as Johnny,
## with Bobby at the Evergreen Lounge and Frankie at Rocco's (7/8/9 to switch).

var johnny
var bobby
var frankie
var donna
var dutch
var rocco
var sy
var carm
var flags = {}
const Act1 = preload("res://scripts/act1.gd")
var act1
var _obj_t = 0.0
var _done_shown = false

func begin() -> void:
	Game.reset_state()
	Game.checkpoint = "freeroam"
	Game.time_hours = 18.5
	Game.time_running = true
	Game.police.enabled = true
	var w = Game.world
	var M = Game.main
	var P: Dictionary = w.points
	johnny = M.make_character("Johnny", ["snub38"], P["johnny_spawn"] + Vector3(0, 0.1, 0), 0.0)
	bobby = M.make_character("Bobby", ["auto45"], P["bar_stool"] + Vector3(0, 0.1, 0), -PI / 2)
	bobby.idle_pose = "sit"
	bobby.visual.position.y = 0.05
	frankie = M.make_character("Frankie", ["snub38", "sawedoff"], P["pizza_table"] + Vector3(0, 0.1, 0), PI)
	M.set_active(johnny)
	bobby.talk_prompt = "Talk to Bobby"
	bobby.talk_fn = func(_n): _talk_bobby()
	frankie.talk_prompt = "Talk to Frankie"
	frankie.talk_fn = func(_n): _talk_frankie()
	johnny.talk_prompt = "Talk to Johnny"
	johnny.talk_fn = func(_n): Game.dialogue.bark("Johnny: \"Whaddya want? I'm busy being handsome.\"")

	donna = M.spawn_npc("vip", {"coat": Color(0.35, 0.5, 0.75), "dress": true, "hair": Color(0.35, 0.2, 0.1), "hair_style": "long", "tie_on": false, "height": 0.95, "skin": Color(0.93, 0.76, 0.66)}, P["johnny_door"] + Vector3(1.6, 0.1, 0.2), 0.0, "Donna")
	donna.talk_prompt = "Talk to Donna"
	donna.talk_fn = func(_n): _talk_donna()
	donna.cowering_forever = false
	dutch = M.spawn_npc("vip", {"outfit": "shirt", "coat": Color(0.9, 0.9, 0.88), "shirt": Color(0.9, 0.9, 0.88), "tie": Color(0.1, 0.1, 0.1), "hair_style": "bald", "hair": Color(0.5, 0.45, 0.4), "bulk": 1.2, "mustache": true}, P["bartender"] + Vector3(0, 0.1, 0), -PI / 2, "Dutch")
	dutch.phone_point = P["bar_phone"]
	dutch.talk_prompt = "Talk to Dutch (bartender)"
	dutch.talk_fn = func(_n): _talk_dutch()
	rocco = M.spawn_npc("clerk", {"outfit": "shirt", "coat": Color(0.95, 0.95, 0.95), "shirt": Color(0.95, 0.95, 0.95), "tie_on": false, "hair_style": "curly", "hair": Color(0.15, 0.12, 0.1), "mustache": true, "bulk": 1.25}, P["pizzaiolo"] + Vector3(0, 0.1, 0), PI, "Rocco")
	rocco.phone_point = P["pizza_phone"]
	rocco.rob_amount = 140
	rocco.talk_prompt = "Talk to Rocco"
	rocco.talk_fn = func(_n): _talk_rocco()
	sy = M.spawn_npc("clerk", {"coat": Color(0.2, 0.2, 0.25), "shirt": Color(0.9, 0.9, 0.95), "tie": Color(0.3, 0.1, 0.3), "glasses": true, "hair_style": "bald", "hair": Color(0.7, 0.7, 0.7), "height": 0.95}, P["jeweler"] + Vector3(0, 0.1, 0), PI, "Sy")
	sy.phone_point = P["jewel_phone"]
	sy.rob_amount = 2400
	sy.talk_prompt = "Talk to Sy (jeweler)"
	sy.talk_fn = func(_n): _talk_sy()
	carm = M.spawn_npc("vip", {"coat": Color(0.15, 0.15, 0.15), "shirt": Color(0.9, 0.9, 0.9), "tie": Color(0.6, 0.5, 0.1), "hair_style": "slick", "hair": Color(0.1, 0.1, 0.1), "bulk": 1.35, "height": 1.05, "hat": "fedora", "hat_color": Color(0.12, 0.12, 0.12)}, Vector3(-10.75, 0.1, 9.5), -PI / 2, "Big Carm")
	carm.state = carm.SIT
	carm.visual.position.y = -0.25
	carm.talk_prompt = "Talk to Big Carm"
	carm.talk_fn = func(_n): _talk_carm()
	carm.health = 200.0

	act1 = Act1.new()
	add_child(act1)
	act1.setup(self)

	# the front door of 27 Crescent Ave
	var door = w.add_interact(P["johnny_door"] + Vector3(0, 0, 0.6), "Go inside", Callable(), 2.4)
	door.prompt_fn = func(_p): return "Go inside (home)" if Game.active_char == johnny else "Knock on Johnny's door"
	door.action = func(_p): _home_door()

	# neighborhood people
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	var pts: Array = w.sidewalk_points
	for i in 30:
		var p: Vector3 = pts[rng.randi() % pts.size()]
		if p.distance_to(Vector3(0, 0, 30)) > 90.0:
			p = pts[rng.randi() % pts.size()]
		var c = M.spawn_npc("civilian", M.random_look(rng), p + Vector3(0, 0.1, 0), rng.randf() * TAU)
		c.wander_t = rng.randf_range(0.0, 4.0)
	for p in [Vector3(-12.0, 0.1, 13.5), Vector3(-15.5, 0.1, 16.0)]:
		var pat = M.spawn_npc("civilian", M.random_look(rng), p, rng.randf() * TAU)
		pat.phone_point = P["bar_phone"]
		pat.wander_t = 9999.0

	# parked cars (fictional makes)
	M.spawn_car("Comet Sabre", Color(0.85, 0.45, 0.1), Vector3(4, 0.3, 35.2), -PI / 2, true)
	M.spawn_car("Dorado Brougham", Color(0.45, 0.08, 0.1), Vector3(-15, 0.3, 24.8), PI / 2, true)
	M.spawn_car("Marquis Taxi", Color(0.95, 0.78, 0.1), Vector3(16, 0.3, 24.8), PI / 2)
	M.spawn_car("Starliner 500", Color(0.2, 0.55, 0.55), Vector3(-48, 0.3, 35.2), -PI / 2)
	M.spawn_car("Lancaster Continental", Color(0.06, 0.06, 0.07), Vector3(-62, 0.3, 24.8), PI / 2)
	M.spawn_car("Hauler Box Van", Color(0.85, 0.85, 0.82), Vector3(58, 0.3, 35.2), -PI / 2)
	M.spawn_car("Comet Sabre", Color(0.15, 0.3, 0.6), Vector3(35.2, 0.3, 4), 0.0)
	M.spawn_car("Dorado Brougham", Color(0.9, 0.88, 0.8), Vector3(-24.8, 0.3, 60), PI)
	M.spawn_car("Starliner 500", Color(0.6, 0.15, 0.15), Vector3(24.8, 0.3, -62), PI)
	_park_cars()

	Game.cam.snap()
	Game.hud.fade_to(0.0, 1.5)
	Game.music.play_intro()
	Game.cutscene.play([
		# Johnny's opening narration (Scott's monologue), over the old neighborhood
		{"from": Vector3(-70, 3.5, -101), "to": Vector3(-46, 4.5, -104), "look": Vector3(10, 30, -420), "dur": 6.0,
			"title": "ELEVEN YEARS EARLIER", "title_secs": 3.5,
			"subs": [[3.8, "Johnny (V.O.)", "Ever since I was a boy, ever since I watched my pops lose everything, I knew I could never be an ordinary schmuck."]]},
		{"from": Vector3(-54.5, 1.9, -29.5), "to": Vector3(-56.3, 1.5, -26.6), "look": Vector3(-58.5, 1.2, -22.0), "dur": 5.0,
			"subs": [[0.4, "Johnny (V.O.)", "Guys like Uncle Sal and Big Carm? No one took shit from them."], [0.5, "Johnny (V.O.)", "People listened when they talked. They paid their cut, and they knew they had protection."]]},
		{"from": Vector3(-4, 2.6, 31), "to": Vector3(-9, 2.2, 27), "look": Vector3(-13.5, 2.0, 20), "dur": 5.0,
			"subs": [[0.4, "Johnny (V.O.)", "It was a symbiotic relationship. And everything was good... until we got greedy."], [0.5, "Johnny (V.O.)", "One thing about us wise guys: we make a big score, we don't trust no one with the cut, or with what we know."]]},
		{"from": Vector3(72, 1.4, 31), "to": Vector3(75.5, 1.9, 29.8), "look": Vector3(96, 5.5, 22), "dur": 5.0,
			"subs": [[0.4, "Johnny (V.O.)", "If I had to do it all over again, knowing the consequences... would I?"], [0.5, "Johnny (V.O.)", "No doubt."]]},
		{"from": Vector3(-34, 16, 66), "to": Vector3(-14, 9, 48), "look": Vector3(-6, 2, 20), "dur": 5.0,
			"subs": [[0.4, "Johnny (V.O.)", "But you keep your friends close, you keep your enemies closer, and you never mix the two."], [0.5, "Johnny (V.O.)", "Such is the life of a wise guy."]]},
		{"from": Vector3(26, 3, 27), "to": Vector3(6, 2.6, 27.5), "look": Vector3(-13, 2.6, 20), "dur": 8.0,
			"title": "CRESCENT AVENUE, BROOKLYN\nSeptember 1967", "title_secs": 3.5,
			"subs": [[3.6, "Johnny (V.O.)", "Where I grew up, nobody waited in line. Nobody paid full price."], [6.2, "Johnny (V.O.)", "And nobody, and I mean nobody, ever called a cop."]]},
		{"from": Vector3(2.5, 1.9, 33.0), "to": Vector3(0.8, 1.8, 33.6), "look": Vector3(-1.5, 1.6, 36.8), "dur": 7.0,
			"subs": [[0.3, "Johnny (V.O.)", "Me? I was twenty-two. I had a wife who could see through walls,"], [3.4, "Johnny (V.O.)", "a Comet Sabre with a busted muffler, and a crew that was going places."]]},
	], func():
		Game.music.fade_intro(5.0)
		if Game.tutorial:
			Game.tutorial.tip("ledger", 9.0)
			Game.tutorial.tip("map", 8.0)
		else:
			Game.notify("Tip: TAB opens the ledger. Your choices move those meters, and the meters decide your ending.", 7.0))

# ------------------------------------------------------------------ objectives
func _process(delta: float) -> void:
	_obj_t -= delta
	if _obj_t > 0.0 or Game.active_char == null:
		return
	_obj_t = 0.5
	var P: Dictionary = Game.world.points
	var lines = ["TONIGHT"]
	var marker = null
	var late = Game.time_hours >= 20.0 or Game.time_hours < 5.0
	if not flags.get("dinner_done", false):
		if Game.inventory["Johnny"].has("pie for Donna"):
			lines.append("- Bring the pie home to Donna%s" % (" (you're LATE)" if late else " before 8:00 PM"))
			marker = P["johnny_door"]
		else:
			lines.append("- Pick up a pie at Rocco's Pizzeria and get home to Donna before 8:00 PM")
			marker = P["pizza_door"]
	if not flags.get("met_bobby", false):
		lines.append("- Meet Bobby at the Evergreen Lounge")
		if marker == null:
			marker = P["lounge_door"]
	elif not flags.get("met_frankie", false):
		lines.append("- Bobby says: go see Frankie at Rocco's")
		if marker == null:
			marker = P["pizza_door"]
	lines.append("Optional: buy Donna something at Goldstar Jewelers... or don't pay for it.")
	if Game.active_char != johnny:
		lines = ["Free roam as %s. Press 7 to go back to Johnny." % Game.active_char.char_name]
		marker = null
	var night_done: bool = flags.get("dinner_done", false) and flags.get("met_frankie", false)
	if act1.active != "" or night_done:
		lines = ["ACT I: RISING"]
		marker = act1.objective(lines)
	# Frankie's card game starts when Frankie walks into the Lounge
	if Game.active_char == frankie and frankie.global_position.distance_to(P["lounge_inside"]) < 6.0:
		act1.start_card_if_ready()
	Game.main.set_marker(marker)
	var d: int = Game.main.marker_distance()
	if d > 4:
		lines.append("(next stop: %d m, follow the beam)" % d)
	Game.hud.set_objective("\n".join(lines))
	if flags.get("dinner_done", false) and flags.get("met_frankie", false) and not _done_shown:
		_done_shown = true
		Game.hud.title_card("ACT I: RISING\nUncle Sal wants to meet Johnny. Look for the $ on the map.", 7.0)

func _end_fatal(outcome: String, why: String) -> void:
	if outcome == "killed":
		Game.main.player_down("whacked", why)

# ------------------------------------------------------------------ conversations
func _talk_donna() -> void:
	var late = Game.time_hours >= 20.0 or Game.time_hours < 5.0
	if flags.get("kicked_out", false):
		Game.dialogue.bark("Donna: \"Don't even. Go sleep at your precious bar.\"")
		return
	if flags.get("dinner_done", false):
		Game.dialogue.bark("Donna: \"Go see your friends. Be home at a decent hour for once.\"")
		return
	if Game.active_char != johnny:
		Game.dialogue.bark("Donna: \"Johnny's not here. And if he sent you to make excuses, keep walking.\"")
		return
	var has_pie: bool = Game.inventory["Johnny"].has("pie for Donna")
	var has_necklace: bool = Game.inventory["Johnny"].has("gold necklace")
	var tree = {}
	if has_pie and not late:
		tree = {"_start": "a", "a": {"speaker": "Donna", "line": "Look who remembered he has a family. Is that Rocco's?", "choices": [
			{"vibe": "Charming", "say": "Extra cheese, the way you like it. For the most beautiful nurse in Bay Ridge.", "reply": "Flatterer. ...I'm on nights at Methodist the rest of the week, you know.", "next": "nights", "effects": {"family": 8}},
			{"vibe": "Come Clean", "say": "Honestly? I almost forgot. Rocco reminded me.", "reply": "...At least you're honest. Inside.", "result": "end", "effects": {"family": 5}, "do": _dinner},
			{"vibe": "Spoil Her", "cond": func(): return has_necklace, "say": "Pie's for the kids. This is for you.", "reply": "Johnny... it's beautiful. Where'd you get the money for this?", "next": "gift", "do": func(): Game.take_item("gold necklace")},
		]},
		"nights": {"speaker": "Donna", "line": "So you're putting the kids to bed. Both of them. Teeth too. Can you handle that, big man?", "choices": [
			{"vibe": "Promise", "hint": "give your word", "say": "Bath, teeth, one story, lights out. I swear on my mother.", "reply": "Don't swear on your mother, she's the one who taught you to lie. ...Inside.", "result": "end", "effects": {"family": 4}, "do": _dinner},
			{"vibe": "Deflect", "hint": "you've got a thing Thursday", "say": "Sure, babe. Except Thursday. I got a thing Thursday.", "reply": "You always got a thing. One of these days the thing is gonna be us. Inside.", "result": "end", "effects": {"family": -3}, "do": _dinner},
		]},
		"gift": {"speaker": "Donna", "line": "I asked you a question.", "choices": [
			{"vibe": "Lie", "say": "I've been putting a little away every week. For you.", "reply": "...You're sweet. Stupid, but sweet. Come inside.", "result": "end", "effects": {"family": 15}, "do": _dinner},
			{"vibe": "Wiseguy", "say": "Don't ask, don't tell, sweetheart.", "reply": "That's what my mother said about my father. Come inside.", "result": "end", "effects": {"family": 8, "fed": 2}, "do": _dinner},
		]}}
	else:
		tree = {"_start": "a", "a": {"speaker": "Donna", "line": "It's past eight, Johnny. The kids waited up. Where were you?", "choices": [
			{"vibe": "Lie", "say": "Work thing. Mr. Carbone needed me at the club.", "reply": "Mr. Carbone always needs you. Mr. Carbone doesn't eat dinner with my kids.", "result": "rebuttal", "effects": {"family": -5}},
			{"vibe": "Come Clean", "say": "I lost track of time at the Evergreen. I'm sorry, babe. I mean it.", "reply": "Sorry doesn't heat up dinner. ...Get inside before I change my mind.", "result": "end", "effects": {"family": -3}, "do": _dinner},
			{"vibe": "Play It Cool", "say": "What, I gotta punch a clock now? I'm out there making money for this family.", "reply": "Then go sleep with your money.", "result": "fatal", "outcome": "kicked_out", "effects": {"family": -15}},
			{"vibe": "Bring a Peace Offering", "cond": func(): return has_pie, "say": "Pie from Rocco's. Cold, but it's the thought that counts.", "reply": "Cold pizza and a warm excuse. Inside.", "result": "end", "effects": {"family": 2}, "do": _dinner},
			{"vibe": "Spoil Her", "cond": func(): return has_necklace, "say": "Close your eyes. ...I saw this and thought of you.", "reply": "You think jewelry fixes everything? ...It fixes tonight. Inside.", "result": "end", "effects": {"family": 6}, "do": func():
				Game.take_item("gold necklace")
				_dinner()},
		]}}
	Game.dialogue.start(tree, _donna_done, "Johnny")

func _donna_done(outcome: String) -> void:
	if outcome == "kicked_out":
		flags["kicked_out"] = true
		Game.hud.title_card("Donna locked the door.\nYou're sleeping at the Evergreen tonight.", 4.0)
		donna.visible = false
		donna.talk_prompt = ""
		flags["dinner_done"] = true

func _home_door() -> void:
	if Game.active_char != johnny:
		Game.notify("Nobody answers. Donna knows that knock means trouble.")
		return
	if flags.get("kicked_out", false):
		Game.notify("Locked. Donna wasn't kidding.")
		return
	if not flags.get("dinner_done", false):
		_talk_donna()
		return
	Game.hud.fade_to(1.0, 0.8)
	await get_tree().create_timer(1.0).timeout
	Game.time_hours = 8.0
	Game.laundered_tonight = 0
	johnny.health = johnny.max_health
	Game.meter_add("family", 2)
	Game.hud.title_card("Next morning", 2.5)
	Game.hud.fade_to(0.0, 1.0)

func get_hint() -> String:
	var P: Dictionary = Game.world.points
	if act1.active != "" and Game.police.heat == 0:
		return act1.get_hint()
	if Game.police.heat > 0:
		return "Cops head for the LAST place they heard about, the red circle on your map. Break line of sight, get out of the circle, and the flames go out. Ducking into an alley or a shop works on foot."
	if Game.active_char != johnny:
		return "This chapter's story is Johnny's. Press 7 to switch back to him."
	if not flags.get("dinner_done", false) and not Game.has_item("pie for Donna"):
		return "Rocco's Pizzeria is on Crescent Ave, the red-and-white checkered floor between the bar and the jeweler. Walk in through the open door and press E at the counter for a whole pie ($4)."
	if not flags.get("dinner_done", false):
		return "Home is 27 Crescent Ave, straight across the street from Rocco's. Donna is on the stoop. Charming or honest both work. Playing it cool gets you locked out."
	if not flags.get("met_bobby", false):
		return "Bobby is sitting at the bar in the Evergreen Lounge (green sign, Christmas lights). With Bobby, listen before you jump: Eager or Wiseguy both work."
	if not flags.get("met_frankie", false):
		return "Frankie is eating at a table in Rocco's. Pick Respectful. Whatever you do, don't call him short twice."
	var h = act1.get_hint()
	return h if h != "" else "Act I is done for this build. Try robbing Goldstar Jewelers with the quiet .22 from Dutch's back room, then hide the evidence."

func _dinner() -> void:
	flags["dinner_done"] = true
	Game.take_item("pie for Donna")
	Game.time_hours = max(Game.time_hours, 20.5) if Game.time_hours > 5.0 else Game.time_hours
	Game.notify("Dinner with the family. Johnny's a good husband... tonight.", 5.0)

func _talk_bobby() -> void:
	if Game.active_char != johnny:
		Game.dialogue.bark("Bobby: \"Sit down before you hurt somebody. Better yet, go get Johnny.\"")
		return
	var tree = {"_start": "a",
		"a": {"speaker": "Bobby", "lines": [["Dutch", "Bobby. Your friend's here. The skinny one."], ["Bobby", "Dutch, give the kid what I'm drinking. And don't water it."]],
			"line": "Johnny Boy. Sit down, have a drink. You know what a bill of lading is?", "choices": [
			{"vibe": "Eager", "say": "Whatever it is, Bobby, I'm in.", "reply": "Slow down. First thing you learn in this life: you listen before you jump.", "next": "b", "effects": {"crew_trust": 4}},
			{"vibe": "Wiseguy", "say": "A what now? Bobby, I'm from Brooklyn. We don't read, we got people for that.", "reply": "Ha! That's what I like about you, kid.", "next": "b", "effects": {"ego": 3, "crew_trust": 2}},
			{"vibe": "Play It Cool", "say": "Maybe. Depends who's asking.", "reply": "I'm asking. Don't ever do that with me again.", "result": "rebuttal", "effects": {"crew_trust": -3}},
		]},
		"b": {"speaker": "Bobby", "line": "Every morning, trucks roll off the piers on Shore Rd full of other people's merchandise. Cigarettes, whiskey, suits. A truck comes back empty, the insurance pays, everybody's happy. Go see Frankie at Rocco's. Then Uncle Sal wants a look at you.", "choices": [
			{"vibe": "Ask About Sal", "hint": "who exactly you'd be working for", "once": true, "say": "What's Uncle Sal like? Really.", "reply": "Sal's old school. He'll give you the shirt off his back, and if you cross him, he'll take yours and the skin under it. Be on time. Don't be cute.", "next": "b"},
			{"vibe": "Ask About the Trucks", "hint": "how the insurance angle works", "once": true, "say": "Who loses when a truck comes back empty?", "reply": "The insurance company. And insurance companies are the biggest crooks in this city, they just got better lawyers. Nobody we know gets hurt. That's the rule.", "next": "b", "effects": {"crew_trust": 1}},
			{"vibe": "Respectful", "say": "I'll go see him right now. Thanks, Bobby.", "reply": "And Johnny? Not a word. Not to Donna, not to your priest. Nobody.", "result": "end", "effects": {"crew_trust": 3}},
			{"vibe": "Greedy", "say": "What's my end?", "reply": "Your end is you get to keep breathing my air. Go.", "result": "end", "effects": {"ego": 2, "crew_trust": -2}},
		]}}
	Game.dialogue.start(tree, func(_o): flags["met_bobby"] = true, "Johnny")

func _talk_frankie() -> void:
	if Game.active_char != johnny:
		Game.dialogue.bark("Frankie: \"What? I'm eating. You never seen a man eat?\"")
		return
	var met: bool = flags.get("met_bobby", false)
	var tree = {"_start": "a",
		"a": {"speaker": "Frankie", "line": "Johnny! Siddown, eat something. You look like a broom with a mustache.", "choices": [
			{"vibe": "Bust His Chops", "say": "Says the guy who needs a phone book to reach the counter.", "reply": "...You think I'm short? Is that what you think?", "next": "short"},
			{"vibe": "Respectful", "cond": func(): return met, "say": "Bobby sent me. Said you got something for me.", "reply": "Uncle Sal wants to meet you. Tomorrow, his table outside the florist. You're gonna run his numbers.", "next": "walt"},
			{"vibe": "Respectful", "cond": func(): return not met, "say": "How's your mother, Frankie?", "reply": "She's a saint. She asks about you. Why, I don't know.", "result": "end", "effects": {"crew_trust": 2}},
		]},
		"short": {"speaker": "Frankie", "line": "Go ahead. Say it again. I want to hear it again.", "choices": [
			{"vibe": "Back Off", "say": "Frankie, come on, I'm kidding. You're a giant among men.", "reply": "...Ha! Look at his face! I'm bustin' YOUR chops! Siddown.", "next": "a", "effects": {"crew_trust": 1}},
			{"vibe": "Double Down", "say": "I think you're short, AND you owe me five bucks.", "reply": "(Frankie stands up. Nobody in Rocco's breathes.)", "result": "fatal", "outcome": "killed"},
		]},
		"walt": {"speaker": "Frankie", "line": "Numbers is how everybody starts. You do it right, Sal moves you up. Bobby's got bigger ideas. Bobby always got bigger ideas.", "choices": [
			{"vibe": "Curious", "say": "What kind of ideas?", "reply": "The kind where we all retire young. Now eat. Rocco, another slice for my friend!", "result": "end", "effects": {"crew_trust": 3}},
			{"vibe": "Nervous", "say": "Numbers? My mother's gonna kill me.", "reply": "Your mother plays the numbers, Johnny. Every Tuesday. Who do you think she gives the slip to?", "result": "end", "effects": {"ego": -2}},
		]}}
	Game.dialogue.start(tree, _frankie_done, "Johnny")

func _frankie_done(o: String) -> void:
	if o == "killed":
		_end_fatal("killed", "Frankie doesn't like being called short. Ever.")
	elif flags.get("met_bobby", false):
		flags["met_frankie"] = true

func _talk_carm() -> void:
	var tree = {"_start": "a",
		"a": {"speaker": "Big Carm", "line": "Hey. You. Get me a drink.", "choices": [
			{"vibe": "Respectful", "say": "Right away, Mr. Russo. What are you having?", "reply": "Anisette. ...Sit a minute. Who are your people?", "next": "who", "effects": {"ego": -2}},
			{"vibe": "Wiseguy", "say": "Get it yourself, you got legs.", "reply": "You're funny. Come back when you learn some manners.", "result": "rebuttal", "effects": {"ego": 2}},
			{"vibe": "Crack a Joke", "say": "Sure. Shirley Temple, extra cherries?", "reply": "...(Carm doesn't laugh. Nobody laughs.)", "result": "rebuttal"},
			{"vibe": "Threaten", "say": "Say that to me again and see what happens.", "reply": "(Big Carm reaches under the table.)", "result": "fatal", "outcome": "killed"},
		]},
		"who": {"speaker": "Big Carm", "line": "I asked you a question. Who do you run with?", "choices": [
			{"vibe": "Name Bobby", "hint": "tell the truth", "say": "Bobby McCormick. I'm with Bobby.", "reply": "The Irishman. Smart. Too smart, maybe. You tell Bobby Carm said hello. He'll know what it means.", "result": "end", "effects": {"crew_trust": 2}},
			{"vibe": "Name Uncle Sal", "hint": "aim high", "say": "I do a little work for Uncle Sal.", "reply": "Sal. Sal was good to my mother while I was away. You're all right, kid. Not like the rest of these animals.", "result": "end", "effects": {"respect": 3}},
			{"vibe": "Play It Cool", "hint": "give nothing away", "say": "I'm with whoever's buying.", "reply": "A free agent. In my day we had a word for free agents. Get me my drink.", "result": "end", "effects": {"respect": -1, "ego": 2}},
		]}}
	Game.dialogue.start(tree, func(o): _end_fatal(o, "You don't threaten a made man. Not in his own booth."))

func _talk_dutch() -> void:
	var tree = {"_start": "a", "a": {"speaker": "Dutch", "line": "What'll it be?", "choices": [
		{"vibe": "A cold beer ($2)", "say": "Gimme a cold one, Dutch.", "reply": "Two bucks. This ain't a church.", "result": "end", "do": func():
			if Game.spend(2):
				Game.meter_add("ego", 1)},
		{"vibe": "Wash my money (Dutch keeps 20%)", "cond": func(): return Game.dirty() > 0, "say": "Register looks light tonight, Dutch. Let's make it look busy.", "reply": "Busiest night we ever had. On paper.", "result": "end", "do": _launder},
		{"vibe": "The Back Room", "hint": "Dutch keeps hardware behind the kegs", "say": "Dutch. The back room.", "reply": "...Five minutes. And you never saw the inside of my walk-in.", "next": "back"},
		{"vibe": "Talk to Dutch", "hint": "bartenders know things", "say": "Slow night, Dutch?", "reply": "Every night's slow till it ain't. What do you want to know?", "next": "talk"},
		{"vibe": "Never mind", "say": "Nothing. Just warming the stool.", "reply": "Warm it with a drink in front of you, it looks better.", "result": "end"},
	]},
	"back": {"speaker": "Dutch", "line": "What are we shopping for?", "choices": [
		{"vibe": "The Quiet .22 ($400)", "hint": "suppressed: quiet kills bring no cops", "cond": func(): return not Game.active_char.has_weapon("silenced22"), "say": "I need something that doesn't make noise.", "reply": "Don't tell me what it's for. I don't wanna know. Ever.", "result": "end", "do": func():
			if Game.spend(400):
				Game.active_char.give_weapon("silenced22")
				Game.hud.update_weapon()
				Game.notify("Got the suppressed .22. Quiet kills don't bring the cops... if nobody sees.")},
		{"vibe": "The Tommy Gun ($2,500)", "hint": "fifty-round drum, very loud", "cond": func(): return not Game.active_char.has_weapon("drumsmg"), "say": "The violin case. The one nobody plays.", "reply": "That came over from Chicago in 1931 and it still works better than my marriage. Don't use it in my neighborhood.", "result": "end", "do": func():
			if Game.spend(2500):
				Game.active_char.give_weapon("drumsmg")
				Game.hud.update_weapon()
				Game.notify("Got the Tommy gun. Fifty rounds a drum. Every cop in Brooklyn will hear it.")},
		{"vibe": "Sawed-off ($600)", "hint": "two barrels, close work", "cond": func(): return not Game.active_char.has_weapon("sawedoff"), "say": "Something for close work.", "reply": "Two barrels. Both of 'em mean it.", "result": "end", "do": func():
			if Game.spend(600):
				Game.active_char.give_weapon("sawedoff")
				Game.hud.update_weapon()},
		{"vibe": "Never mind", "say": "Just looking.", "reply": "Then look on your way out.", "next": "a"},
	]},
	"talk": {"speaker": "Dutch", "line": "I pour, I listen, I forget. Mostly I forget.", "choices": [
		{"vibe": "Ask About the Booth", "hint": "who sits in the back", "once": true, "say": "Who gets the back booth?", "reply": "Carm Russo, when he's here. Nobody else sits there, not even when he ain't. Even the priest stands.", "next": "talk"},
		{"vibe": "Ask About Bobby", "hint": "what Dutch makes of him", "once": true, "say": "What do you make of Bobby McCormick?", "reply": "Bobby tips in fifties and drinks club soda when he thinks nobody's looking. A man who stays sober in a bar is working.", "next": "talk", "effects": {"crew_trust": 1}},
		{"vibe": "Ask About the Register", "hint": "how the washing works", "once": true, "say": "How does a bar this empty ring up so much?", "reply": "Weddings, wakes and Communions. On paper this place feeds half of Brooklyn. Dutch keeps twenty. Dutch sleeps fine.", "next": "talk"},
		{"vibe": "That's Enough", "hint": "back to the bar", "say": "Thanks, Dutch.", "reply": "Thank me with a tip.", "next": "a"},
	]}}
	Game.dialogue.start(tree, Callable())

func _launder() -> void:
	var cap: int = 5000 - Game.laundered_tonight
	if cap <= 0:
		Game.notify("Dutch: \"I already rang up a wedding and two funerals tonight. Come back tomorrow.\"")
		return
	var amt: int = min(Game.dirty(), cap)
	Game.money[Game.cur_name()]["dirty"] -= amt
	Game.add_clean(int(amt * 0.8))
	Game.laundered_tonight += amt

func _talk_rocco() -> void:
	var tree = {"_start": "a", "a": {"speaker": "Rocco", "line": "Ay! What can I get ya?", "choices": [
		{"vibe": "A slice ($1)", "say": "One slice, Rocco.", "reply": "Best slice on the avenue. Don't let nobody tell you different.", "result": "end", "do": func():
			if Game.spend(1):
				Game.active_char.health = Game.active_char.max_health},
		{"vibe": "Whole pie to go ($4)", "cond": func(): return not Game.has_item("pie for Donna"), "say": "Whole pie to go. Extra cheese. It's for Donna.", "reply": "For Donna, extra extra. Tell her I said hello.", "result": "end", "do": func():
			if Game.spend(4):
				Game.give_item("pie for Donna")},
		{"vibe": "Shoot the Breeze", "hint": "ask what's new on the avenue", "say": "Nothing yet. What's new on the avenue, Rocco?", "reply": "What's new? Nothing's new. Everything's old. Lean on the counter, I'll tell you.", "next": "news"},
		{"vibe": "Never mind", "say": "Just looking, Rocco.", "reply": "Looking's free. Smelling's free. Eating, that's a dollar.", "result": "end"},
	]},
	"news": {"speaker": "Rocco", "line": "So what do you wanna know? People talk to the pizza man like he's a priest.", "choices": [
		{"vibe": "Ask About Frankie", "hint": "the guy at the corner table", "once": true, "say": "What's Frankie's story? He's in here every night.", "reply": "Every night, same table, back to the wall. Tips good, never once asked for a menu. You do the math.", "next": "news"},
		{"vibe": "Ask About Big Carm", "hint": "the man in the Evergreen booth", "once": true, "say": "Who's the big guy in the back booth at the Evergreen?", "reply": "Carmine Russo. Big Carm, but not to his face. Home from upstate in the spring. He asks for a drink, you bring it. You don't ask him nothing.", "next": "news", "effects": {"respect": 1}},
		{"vibe": "Ask About Kearney", "hint": "the cop on the beat", "once": true, "say": "That beat cop, Kearney. He straight?", "reply": "Kearney's a cop who likes being a cop. That's worse than straight. Eats here free and still tickets my double-parkers.", "next": "news"},
		{"vibe": "Ask About Donna", "hint": "what the neighborhood says", "once": true, "cond": func(): return Game.active_char == johnny, "say": "Donna been in this week?", "reply": "Tuesday, with the kids. She asked me do you eat here at night. I said Johnny who? You owe me.", "next": "news", "effects": {"family": 1}},
		{"vibe": "That's Enough", "hint": "back to business", "say": "All right, Rocco. Back to work.", "reply": "Back to work, he says. Like he works.", "next": "a"},
	]}}
	Game.dialogue.start(tree, Callable())

func _talk_sy() -> void:
	var tree = {"_start": "a", "a": {"speaker": "Sy", "line": "Good evening, good evening. Something for the missus?", "choices": [
		{"vibe": "Gold necklace ($300)", "cond": func(): return not Game.has_item("gold necklace"), "say": "The gold necklace in the window. Wrap it nice.", "reply": "She has wonderful taste. Her husband, we'll see.", "result": "end", "do": func():
			if Game.spend(300):
				Game.give_item("gold necklace")},
		{"vibe": "A watch for me ($600)", "cond": func(): return not Game.has_item("gold watch"), "say": "Something for me. Something that says I arrived.", "reply": "This one says 'I arrived, and I parked in a no-standing zone.'", "result": "end", "do": func():
			if Game.spend(600):
				Game.give_item("gold watch")
				Game.meter_add("ego", 10)},
		{"vibe": "Just Browsing", "say": "Just looking, Sy.", "reply": "Look slower, please. My heart.", "result": "end"},
	]}}
	Game.dialogue.start(tree, Callable())

func autotest() -> void:
	print("FREEROAM TEST: buying a pie")
	Game.money["Johnny"]["dirty"] = 1000
	Game.give_item("pie for Donna")
	print("FREEROAM TEST: has pie=", Game.has_item("pie for Donna"))
	# rob the jeweler
	var p = Game.active_char
	p.global_position = sy.global_position + Vector3(0, 0.1, 3)
	Game.police.reset()
	sy.state = sy.IDLE
	for i in 200:
		sy.held_up(1.0 / 60.0, p)
	print("FREEROAM TEST: robbed=", sy.robbed, " dirty=", Game.dirty())
	p.global_position = Vector3(0, 0.2, 60)
	await get_tree().create_timer(12.0).timeout
	print("FREEROAM TEST: jeweler state=", sy.state, " heat=", Game.police.heat)
	if Game.main.shot_dir != "":
		Game.cam.target = p
		Game.cam.yaw = 0.0
		p.global_position = Vector3(-13.5, 0.2, 24)
		Game.cam.snap()
		await get_tree().create_timer(1.0).timeout
		await Game.main._shot("07_lounge_front")
		p.global_position = Vector3(-13.5, 0.2, 18.5)
		Game.cam.yaw = 0.3
		Game.cam.snap()
		await get_tree().create_timer(1.0).timeout
		await Game.main._shot("08_lounge_inside")
	# start a conversation and pick the first vibe
	_talk_rocco()
	await get_tree().create_timer(3.5).timeout
	Game.dialogue._skip = true
	await get_tree().create_timer(0.3).timeout
	if Game.main.shot_dir != "":
		await Game.main._shot("09_dialogue")
	if Game.hud._choice_cb.is_valid():
		Game.hud._pick(0)
	await get_tree().create_timer(6.0).timeout
	print("FREEROAM TEST: dialogue active=", Game.dialogue.active)
	await act1.autotest()


## Cars parked bumper to bumper along the curbs, like any Brooklyn side street.
func _park_cars() -> void:
	var W = Game.world
	var r = RandomNumberGenerator.new()
	r.seed = 1970
	var models = ["Dorado Brougham", "Lancaster Continental", "Comet Sabre", "Starliner 500", "Starliner 500", "Dorado Brougham", "Hauler Box Van"]
	var paints = [Color(0.75, 0.6, 0.15), Color(0.35, 0.42, 0.18), Color(0.35, 0.22, 0.12), Color(0.45, 0.08, 0.1), Color(0.55, 0.7, 0.85),
		Color(0.9, 0.88, 0.82), Color(0.06, 0.06, 0.07), Color(0.2, 0.3, 0.5), Color(0.6, 0.35, 0.15), Color(0.5, 0.5, 0.52)]
	var taken = []
	for c in get_tree().get_nodes_in_group("car"):
		taken.append(c.global_position)
	var count = 0
	for i in 400:
		if count >= 42:
			break
		var along_x = r.randf() < 0.5
		var p: Vector3
		var yaw: float
		var side = 1.0 if r.randf() < 0.5 else -1.0
		if along_x:
			var sz: float = W.STREETS_Z[r.randi() % W.STREETS_Z.size()]
			var x = r.randf_range(-235.0, 95.0)
			# keep clear of intersections
			var ok = true
			for sx in W.STREETS_X:
				if absf(x - sx) < 10.0: ok = false
			if not ok: continue
			p = Vector3(x, 0.3, sz + side * 5.2)
			yaw = PI / 2 if side < 0 else -PI / 2
		else:
			var sx2: float = W.STREETS_X[r.randi() % (W.STREETS_X.size() - 1)]   # not under the El
			var z = r.randf_range(-85.0, 205.0)
			var ok2 = true
			for szz in W.STREETS_Z:
				if absf(z - szz) < 10.0: ok2 = false
			if not ok2: continue
			p = Vector3(sx2 + side * 5.2, 0.3, z)
			yaw = 0.0 if side > 0 else PI
		var clear = true
		for t in taken:
			if t.distance_to(p) < 7.0: clear = false
		if not clear: continue
		taken.append(p)
		Game.main.spawn_car(models[r.randi() % models.size()], paints[r.randi() % paints.size()], p, yaw)
		count += 1
