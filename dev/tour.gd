extends Node
## Tester tour: walks through the game's screens and saves a screenshot of each (dev only).
var M

func w(s: float) -> void:
	await get_tree().create_timer(s).timeout

func shot(n: String) -> void:
	await M._shot(n)

func run() -> void:
	M = Game.main
	M.god_mode = true
	if Game.checkpoint in ["", "title"]:
		await w(3.0)
		await shot("t00_title")
		get_tree().quit()
		return
	await w(2.5)
	await shot("a00_cutscene")
	var ci = 0
	while Game.cutscene.playing:
		await w(0.5)
		ci += 1
		if "--intro" in OS.get_cmdline_user_args() and ci % 6 == 0:
			await shot("a%02d_intro" % ci)
	if "--intro" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	await w(1.0)
	if Game.checkpoint == "freeroam":
		await freeroam()
	else:
		await heist()
	get_tree().quit()

func pick_all(i := 0) -> void:
	for k in 200:
		if not Game.dialogue.active: return
		Game.dialogue._skip = true
		if Game.hud._choice_cb.is_valid(): Game.hud._pick(i)
		await w(0.1)

func freeroam() -> void:
	var fr = Game.mission
	var p = Game.active_char
	if "--sal" in OS.get_cmdline_user_args():
		fr.flags["met_frankie"] = true
		fr.flags["met_bobby"] = true
		p.global_position = Game.world.points["sal_talk"] + Vector3(0, 0.2, 0)
		await w(0.5)
		Game.last_talker = fr.act1.sal
		fr.act1._talk_sal()
		await w(2.0)
		await shot("s01_sal_beat")
		for k in 80:
			if Game.hud._choice_count > 0: break
			Game.dialogue._skip = true
			await w(0.15)
		await shot("s02_sal_choice")
		return
	await shot("f01_hud_start")
	# conversation with choices
	p.global_position = Vector3(1.5, 0.2, 16.5)
	fr._talk_rocco()
	for k in 60:
		if Game.hud._choice_count > 0: break
		Game.dialogue._skip = true
		await w(0.15)
	await shot("f02_dialogue_choices")
	Game.hud._pick(1)
	await w(1.0)
	await shot("f02b_player_line")
	Game.dialogue._skip = true
	await w(0.8)
	await shot("f02c_reply")
	await pick_all(1)
	# a one-line bark, filmed cinematic
	p.global_position = fr.donna.global_position + Vector3(-1.6, 0.1, 1.2)
	await w(0.3)
	Game.last_talker = fr.donna
	fr.flags["dinner_done"] = true
	fr._talk_donna()
	await w(1.2)
	await shot("f02d_bark")
	await pick_all(0)
	fr.flags["dinner_done"] = false
	# ledger
	Game.hud.ledger.visible = true
	Game.hud._update_ledger()
	await w(0.3)
	await shot("f03_ledger")
	Game.hud.ledger.visible = false
	# pause menu tabs
	var pm = get_tree().get_first_node_in_group("pause_menu")
	for t in ["controls", "map", "settings"]:
		pm.open(t)
		for k in 4: await get_tree().process_frame
		await shot("f04_pause_" + t)
	pm.close()
	await w(0.3)
	# aim
	p.global_position = Vector3(8, 0.2, 30)
	p.weapon_idx = min(1, p.weapons.size() - 1)
	Input.action_press("aim")
	await w(0.8)
	await shot("f05_aiming")
	Game.cam.fp_foot = true
	await w(0.6)
	await shot("f05b_first_person_aim")
	Input.action_release("aim")
	await w(0.4)
	await shot("f05c_first_person")
	Game.cam.fp_foot = false
	# drive with radio
	var car = null
	for c in get_tree().get_nodes_in_group("car"):
		if not c.is_police and c.global_position.distance_to(p.global_position) < 40:
			car = c; break
	if car:
		p.global_position = car.global_position + car.global_transform.basis.x * 2.0
		M.enter_car(p, car)
		Game.radio.dial = 99.1
		Input.action_press("move_forward")
		await w(3.0)
		await shot("f06_driving_radio")
		Game.cam.fp_car = true
		await w(1.0)
		await shot("f06b_driver_seat")
		Game.cam.fp_car = false
		if "--quick" in OS.get_cmdline_user_args():
			return
		Input.action_release("move_forward")
		await w(1.0)
		M.exit_car()
	await w(0.5)
	# heat
	Game.police.report(2, p.global_position, "robbery")
	await w(6.0)
	await shot("f07_heat_two")
	Game.police.reset()
	await w(0.5)
	# Act I
	fr.flags["met_frankie"] = true
	fr.flags["dinner_done"] = true
	var a = fr.act1
	p.global_position = Game.world.points["sal_talk"] + Vector3(0, 0.2, -2.5)
	await w(1.0)
	await shot("f08_act1_next_job")
	a._talk_sal()
	for k in 80:
		if Game.hud._choice_count > 0: break
		Game.dialogue._skip = true
		await w(0.15)
	await shot("f09_sal_dialogue")
	await pick_all(0)
	await pick_all(0)
	await w(1.0)
	await shot("f10_numbers_objective")
	a._kearney_stop()
	for k in 60:
		if Game.hud._choice_count > 0: break
		Game.dialogue._skip = true
		await w(0.15)
	await shot("f11_kearney")
	await pick_all(0)
	a._finish("numbers", "test")
	await w(2.0)
	await shot("f12_job_done_card")
	await w(6.0)
	M.switch_to("Bobby")
	await w(1.0)
	await shot("f13_bobby_hud")
	Game.active_char.global_position = Game.world.points["pier"] + Vector3(0, 0.2, 2)
	await w(9.0)
	await shot("f14_truck_tail")
	a.active = ""
	a.done["truck"] = true
	if a.truck and is_instance_valid(a.truck): a.truck.queue_free()
	M.switch_to("Frankie")
	await w(1.0)
	a.start_card_if_ready()
	await w(3.0)
	await shot("f15_eddie_chase")
	# night
	Game.time_hours = 22.0
	M._update_time()
	M.switch_to("Johnny")
	Game.active_char.global_position = Vector3(-30, 0.2, 145)
	await w(2.0)
	await shot("f16_night_bayview")
	M.big_message_test = true
	Game.hud.big_message("BUSTED", "You'll be out by Christmas. Maybe.", Color(0.35, 0.55, 1.0))
	await w(1.5)
	await shot("f17_busted")

func heist() -> void:
	var h = Game.mission
	await shot("h01_hud_start")
	h.bobby.global_position = Game.world.points["terminal_inside"] + Vector3(0, 0.2, -6)
	await w(1.5)
	await shot("h02_inside")
	h._talk_walt()
	for k in 80:
		if Game.hud._choice_count > 0: break
		Game.dialogue._skip = true
		await w(0.15)
	await shot("h03_walt_choices")
	await pick_all(0)
	await w(2.0)
	await shot("h04_after_walt")
	for it in h.loot_items.duplicate():
		if is_instance_valid(it): it.use(h.bobby)
	await w(4.0)
	await shot("h05_guards")
	h.bobby.global_position = h.van.global_position - h.van.global_transform.basis.x * 2.0
	M.enter_car(h.bobby, h.van)
	await w(3.0)
	await shot("h06_van_escape")
