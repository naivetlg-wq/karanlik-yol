extends Node
## Otomatik test sürücüsü: hikâyeyi baştan sona oynar (diyalogları seçer, sollar, benzinlikte yakıt alır),
## ölçümleri ve hataları yazdırır. Ortam değişkenleri: KY_MODE, KY_TIME, KY_SCALE, KY_WOMAN(stop/hit), KY_CHOICE(take/refuse)
var game
var t := 0.0
var log_t := 0.0
var phase := "intro"
var t0 := 0.0
var mark := {}
var lane := Road.LANE_SLOW
var station_state := ""
var dlg_t := 0.0
func _ready():
	process_physics_priority = -100
	GameState.settings.control = "buttons"
	if OS.get_environment("KY_CAR") != "": GameState.car_id = OS.get_environment("KY_CAR")
	GameState.settings.lang = "tr"
	GameState.money = 750
	GameState.next_mode = OS.get_environment("KY_MODE") if OS.get_environment("KY_MODE") != "" else "story"
	GameState.checkpoint = {}
	GameState.use_checkpoint = false
	if OS.get_environment("KY_CP") != "":
		GameState.checkpoint = {"chapter": "ch1", "z": float(OS.get_environment("KY_CP")), "fuel": 20.0, "flags": {"tespih": OS.get_environment("KY_CHOICE") != "refuse", "refueled": true}}
		GameState.use_checkpoint = true
	if OS.get_environment("KY_WEATHER") != "": GameState.free_weather = OS.get_environment("KY_WEATHER")
	var sc := float(OS.get_environment("KY_SCALE")) if OS.get_environment("KY_SCALE") != "" else 1.0
	Engine.time_scale = sc
	Engine.max_physics_steps_per_frame = 16
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	game.horror.subtitle.connect(func(tx, _s): print("  [ALTYAZI] ", tx))
	game.hud.choice_made.connect(func(id): print("  [SEÇİM] ", id))
	game.horror.jumpscare.connect(func(k): print("  [KORKU] jumpscare ", k))
	if OS.get_environment("KY_RACE") != "":
		game.traffic._racer_t = 8.0
	game.traffic.race_offer.connect(func(_r): print("  [YARIŞ] teklif geldi"))
	game.traffic.race_finished.connect(func(w): print("  [YARIŞ] bitti, kazandı=", w))
	game.car.crashed.connect(func(st, b): print("  [KAZA] güç=%.0f %s" % [st, b.get_class()]))
	_intro()
func _intro():
	if GameState.next_mode != "story" or GameState.use_checkpoint:
		phase = "drive"
		return
	while game.hud.dlg.visible or not game.hud.lbl_obj.text.length():
		await get_tree().create_timer(0.3).timeout
	var car = game.car
	for a in ["seatbelt", "ignition"]:
		car.do_action(a)
		await get_tree().create_timer(1.5).timeout
	car.do_action("headlights"); car.do_action("headlights")
	await get_tree().create_timer(0.2).timeout
	car.do_action("handbrake")
	car.do_action("radio")
	phase = "drive"
	t0 = t
func _process(delta):
	# açık diyalogları otomatik geç / seç
	if game and game.hud.dlg.visible:
		dlg_t += delta
		if dlg_t > 0.4:
			dlg_t = 0
			if game.hud.dlg_next.visible:
				print("  [DİYALOG] ", game.hud.dlg_name.text, ": ", game.hud.dlg_text.text.left(70))
				game.hud._dlg_advance()
			else:
				var pref := OS.get_environment("KY_CHOICE")
				var bs = game.hud.dlg_choices.get_children()
				var pick = bs[0]
				for b in bs:
					if pref == "refuse" and (b.text.contains("inanmam") or b.text.contains("kilitle")):
						pick = b
				print("  [DİYALOG] ", game.hud.dlg_text.text.left(70), " -> ", pick.text)
				pick.pressed.emit()
func _physics_process(delta):
	t += delta
	if phase == "intro" or game == null:
		return
	var car = game.car
	var road = game.road
	var z = car.global_position.z
	var want_speed := 105.0
	# önde araç varsa sol şeritten sollama
	var blocked := false
	for c in game.traffic.cars:
		if not is_instance_valid(c): continue
		var dz = c.z - z
		if c.lane == 1 and abs(c.lx - lane) < 1.6 and dz > 0 and dz < 55 and c.speed < 27.0: blocked = true
	if blocked:
		var other = Road.LANE_FAST if lane < -1.7 else Road.LANE_SLOW
		var free := true
		for c in game.traffic.cars:
			if is_instance_valid(c) and c.lane == 1 and abs(c.lx - other) < 1.6 and c.z - z > -15 and c.z - z < 60: free = false
		if free: lane = other
		else: want_speed = 40.0
	if OS.get_environment("KY_RACE") != "" and game.traffic.race_state == "offer":
		game._on_request("race_yes")
	# benzinlik
	if GameState.next_mode == "story" and z > 3900 and z < 4100 and station_state != "done":
		want_speed = 30.0
		if z > 4000: 
			lane = -13.5
			want_speed = 0.0
			if car.speed_kmh < 3 and station_state == "":
				station_state = "busy"
				_refuel()
	if game.horror.woman_node and is_instance_valid(game.horror.woman_node) and OS.get_environment("KY_WOMAN") == "stop":
		var wd = game.horror.woman_node.global_position.z - z
		if wd > 0 and wd < 60: want_speed = 0.0 if wd < 35 else 25.0; lane = Road.LANE_SLOW
	var look = z + 10.0 + car.speed_kmh * 0.18
	var tx = road.center_x(look) + lane
	var local = car.to_local(Vector3(tx, car.global_position.y, look))
	car.hud_steer = clamp(-local.x * 0.15, -1, 1)
	if not car.engine_on and car.cranking <= 0.0 and car.fuel > 0.1:
		car.toggle_engine()
	game.hud.btn.accelerate.down = car.speed_kmh < want_speed - 2
	game.hud.btn.brake.down = car.speed_kmh > want_speed + 8 or (want_speed == 0.0 and car.speed_kmh > 0.5)
	if OS.get_environment("KY_BRAKE") != "" and (mark.has("100") or mark.has("b0")):
		if not mark.has("b0"): mark["b0"] = z
		game.hud.btn.accelerate.down = false
		game.hud.btn.brake.down = true
		if car.speed_kmh < 0.5:
			print("FREN 100-0 mesafe: %.1f m (yağmur=%.2f)" % [z - mark["b0"], game.env.cur.rain]); get_tree().quit()
	if not mark.has("100") and car.speed_kmh >= 100: mark["100"] = t - t0; print("0-100 km/h: %.1f s" % mark["100"])
	log_t += delta
	if log_t > 5.0:
		log_t = 0
		print("t=%5.1f z=%7.1f v=%5.1f rpm=%4d g=%s fuel=%.2f lat=%+.2f hp=%.0f korku=%.0f trafik=%d para=%d saat=%.1f %s" % [t, z, car.speed_kmh, car.rpm, car.gear, car.fuel, road.lateral(car.global_position), car.health, game.horror.fear, game.traffic.cars.size(), GameState.money, game.env.hour, game.env.weather])
	var lim := float(OS.get_environment("KY_TIME")) if OS.get_environment("KY_TIME") != "" else 60.0
	if game.hud.panel_end.visible and not mark.has("end"):
		mark["end"] = true
		print("SON EKRANI: ", game.hud.panel_end.get_child(0).get_node("Title").text, " | ", game.hud.panel_end.get_child(0).get_node("Body").text.left(160))
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()
	if t > lim:
		print("END z=", z, " sollama=", GameState.stats.overtakes, " para=", GameState.money)
		get_tree().quit()
func _refuel():
	print("  [BENZİNLİK] etkileşim görünür=", game.hud.interact_btn.visible)
	game._on_request("station")
	await get_tree().create_timer(0.5).timeout
	game._on_request("fuel_fill")
	await get_tree().create_timer(6.0).timeout
	game._on_request("coffee")
	print("  [BENZİNLİK] yakıt=%.1f para=%d" % [game.car.fuel, GameState.money])
	game._on_request("station_close")
	await get_tree().create_timer(5.0).timeout
	station_state = "done"
	lane = Road.LANE_SLOW
	game.car.parking_brake = false
