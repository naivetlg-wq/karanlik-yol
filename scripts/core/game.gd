extends Node3D
## Oyun sahnesi yöneticisi: dünyayı, aracı, trafiği, havayı, korku sistemini, arayüzü ve
## hikâye bölümünü kurar; benzinlik, radar, kaza, yakıt bitmesi, duraklatma ve kayıt işlerini yürütür.

var road: Road
var env: WorldEnv
var traffic: Traffic
var horror: Horror
var car: PlayerCar
var hud: Hud
var station: GasStation
var chapter: Node
var mode := "story"
var radars: Array = []
var _radar_done := {}
var _night_warn_t := 10.0
var _station_open := false
var _fueling := false
var _ended := false
var _next_station_z := 3000.0
var _limit_warn_t := 0.0

func _ready() -> void:
	mode = GameState.next_mode
	env = WorldEnv.new()
	add_child(env)
	road = Road.new()
	add_child(road)
	car = PlayerCar.new()
	add_child(car)
	car.road = road
	road.player = car
	env.follow = car
	traffic = Traffic.new()
	traffic.road = road
	traffic.player = car
	add_child(traffic)
	horror = Horror.new()
	horror.car = car
	horror.road = road
	horror.env = env
	add_child(horror)
	hud = Hud.new()
	hud.car = car
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	# sinyaller
	car.crashed.connect(_on_crash)
	car.message.connect(func(t): hud.show_message(t))
	car.fuel_empty.connect(_on_fuel_empty)
	traffic.overtake.connect(_on_overtake)
	traffic.near_miss.connect(func(b):
		GameState.add_money(b)
		hud.pop(Lang.t("pop_near") + " +%d" % b, Color(0.5, 0.9, 1.0)))
	traffic.accident.connect(_on_accident)
	traffic.race_offer.connect(func(_r):
		Sfx.play("horn", -4)
		hud.show_message(Lang.t("race_offer"), 6.0)
		hud.show_race_offer(true))
	traffic.race_finished.connect(_on_race_finished)
	horror.subtitle.connect(func(t, s): hud.show_subtitle(t, s))
	horror.fear_changed.connect(func(v): hud.fear = v)
	horror.jumpscare.connect(_on_jumpscare)
	env.lightning.connect(func(): hud.flash(Color(0.85, 0.9, 1.0), 0.35))
	hud.request.connect(_on_request)
	if mode == "story":
		chapter = Chapter1.new()
		chapter.g = self
		add_child(chapter)
		var cp: Dictionary = GameState.checkpoint if GameState.use_checkpoint else {}
		chapter.start(cp)
	else:
		_start_free()

func _start_free() -> void:
	road.endless = true
	hud.destination_z = 0.0
	hud.set_objective(Lang.t("free_obj"))
	place_car(20.0, false)
	car.engine_on = true
	car.seatbelt = true
	car.fuel = maxf(GameState.fuel, 12.0)
	match GameState.free_time:
		"day": env.hour = 12.5
		"dusk": env.hour = 17.8
		_: env.hour = 22.5
	env.time_speed = 0.02
	env.set_weather(GameState.free_weather, true)
	car.lights = 2 if GameState.free_time != "day" else 0
	horror.auto_events = GameState.free_horror
	horror.intensity = 0.35
	traffic.density = 1.0
	traffic.racers_enabled = true
	_next_station_z = 2500.0
	hud.set_fade_instant(1.0)
	hud.fade_to(0.0)

## Aracı yolda belirtilen mesafeye yerleştirir (lane_offset: yol merkezine göre)
func place_car(z: float, story: bool, lane_offset := Road.LANE_SLOW) -> void:
	var x := road.center_x(z) + lane_offset
	car.global_transform = Transform3D(Basis(Vector3.UP, road.heading(z)), Vector3(x, 0.55, z))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car._crash_cool = 2.5
	car.reset_physics_interpolation()
	road.player = car
	road._process(0.0)

func make_station(z: float) -> void:
	station = GasStation.new()
	road.add_child(station)
	station.setup(road, z)

func _process(delta: float) -> void:
	if car == null:
		return
	var n := env.night_factor()
	car.weather_grip = env.grip_factor()
	car.weather_rain = env.cur.rain
	car.night_amb = n if road.zone_at(car.global_position.z).type not in ["town", "tunnel"] else 0.0
	road.set_weather(clampf(env.cur.rain * 1.3 + env.cur.snow * 0.3, 0.0, 1.0), env.cur.snow)
	road.set_night(n)
	traffic.night = n > 0.45
	# yarış göstergesi
	var rd := traffic.race_distance_left()
	if rd.is_empty():
		if hud.lbl_race.text != "" and traffic.race_state != "racing":
			hud.lbl_race.text = ""
		if hud.race_offer_open and traffic.race_state != "offer":
			hud.show_race_offer(false)
	else:
		var g: float = rd.gap
		var pos := Lang.t("race_ahead") % int(g) if g >= 0.0 else Lang.t("race_behind") % int(-g)
		hud.lbl_race.text = Lang.t("race_hud") % [maxf(0.0, rd.left) / 1000.0, pos]
	# gece farsız sürüş uyarısı
	if n > 0.55 and car.lights < 2 and car.speed_kmh > 20.0:
		_night_warn_t -= delta
		if _night_warn_t <= 0.0:
			_night_warn_t = 15.0
			hud.show_message(Lang.t("msg_lights_night"))
	# hız sınırı ve radar
	var zn := road.zone_at(car.global_position.z)
	_limit_warn_t -= delta
	if car.speed_kmh > float(zn.limit) + 20.0 and _limit_warn_t <= 0.0:
		_limit_warn_t = 12.0
		hud.show_message(Lang.t("msg_speed_limit") % int(zn.limit))
	for r in radars:
		if not _radar_done.has(r) and car.global_position.z > r:
			_radar_done[r] = true
			if car.speed_kmh > float(road.zone_at(r).limit) + 10.0:
				var fine := 350
				GameState.add_money(-fine)
				hud.flash(Color(1, 1, 1), 0.7)
				hud.show_message(Lang.t("msg_radar") % [int(car.speed_kmh), fine], 4.0)
	# serbest sürüşte benzinlik üret
	if mode == "free":
		var pz := car.global_position.z
		if station == null and pz > _next_station_z - 700.0:
			make_station(_next_station_z)
		elif station and pz > station.z_center + 300.0:
			station.queue_free()
			road.pads.clear()
			station = null
			_next_station_z += randf_range(5000.0, 7000.0)
	# benzinlik etkileşimi
	if station and not _station_open and station.player_inside(car.global_position) and car.speed_kmh < 5.0:
		hud.set_interact("station", Lang.t("hud_station"))
	elif not _station_open:
		hud.set_interact("", "")
	if car.health <= 0.0 and not _ended:
		_fail(Lang.t("fail_wreck"))

func _on_request(what: String) -> void:
	match what:
		"station":
			_open_station()
		"station_close":
			_station_open = false
			hud.close_station()
			if mode == "story" and chapter and chapter.flags.refueled:
				chapter.on_refueled()
		"fuel_fill":
			_buy_fuel(GameState.TANK_CAPACITY - car.fuel)
		"fuel_5":
			_buy_fuel(5.0)
		"coffee":
			if GameState.spend(35):
				horror.add_fear(-30)
				hud.station_info(Lang.t("st_coffee_done"))
			else:
				hud.station_info(Lang.t("st_no_money"))
		"food":
			if GameState.spend(60):
				horror.add_fear(-15)
				car.health = minf(100.0, car.health + 0.0)
				hud.station_info(Lang.t("st_food_done"))
			else:
				hud.station_info(Lang.t("st_no_money"))
		"pause":
			get_tree().paused = true
			hud.open_pause()
		"resume":
			get_tree().paused = false
			hud.close_pause()
		"restart":
			get_tree().paused = false
			GameState.car_health = maxf(GameState.car_health, 70.0)
			GameState.use_checkpoint = mode == "story" and GameState.checkpoint.has("z")
			_save()
			get_tree().reload_current_scene()
		"main_menu":
			get_tree().paused = false
			_save()
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		"garage":
			get_tree().paused = false
			_save()
			GameState.set_meta("open_garage", true)
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		"race_yes":
			traffic.accept_race()
			hud.show_message(Lang.t("race_go"), 3.0)
		"race_no":
			traffic.decline_race()
			hud.show_message(Lang.t("race_declined"), 3.0)
		"continue_gold":
			get_tree().paused = false
			_continue_with_gold()
		"retry":
			get_tree().paused = false
			# çekici + acil tamir: araç yeniden kullanılabilir hale gelir
			GameState.car_health = maxf(GameState.car_health, 70.0)
			GameState.fuel = maxf(GameState.fuel, 10.0)
			GameState.save_game()
			GameState.use_checkpoint = GameState.checkpoint.has("z")
			get_tree().reload_current_scene()

func _open_station() -> void:
	_station_open = true
	car.engine_on = false
	car.parking_brake = true
	hud.set_interact("", "")
	hud.open_station(Lang.t("st_title"), _station_text())

func _station_text() -> String:
	return Lang.t("st_info") % [car.fuel, GameState.TANK_CAPACITY, GameState.FUEL_PRICE, GameState.money]

func _buy_fuel(liters: float) -> void:
	if _fueling:
		return
	liters = minf(liters, GameState.TANK_CAPACITY - car.fuel)
	var affordable := floorf(GameState.money / GameState.FUEL_PRICE)
	liters = minf(liters, affordable)
	if liters < 0.5:
		hud.station_info(Lang.t("st_no_money") if affordable < 0.5 else Lang.t("st_full"))
		return
	_fueling = true
	var cost := int(ceil(liters * GameState.FUEL_PRICE))
	GameState.spend(cost)
	var pump := Sfx.play("fuel_pump", -4)
	var start := car.fuel
	var secs := clampf(liters / 6.0, 1.5, 5.0)
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		car.fuel = lerpf(start, start + liters, t / secs)
		hud.station_progress(t / secs)
		hud.station_info(_station_text())
	car.fuel = start + liters
	if pump:
		pump.stop()
		pump.queue_free()
	Sfx.play("coin", -6)
	hud.station_progress(-1.0)
	hud.station_info(_station_text() + "\n" + Lang.t("st_paid") % cost)
	_fueling = false
	if mode == "story" and chapter:
		chapter.flags.refueled = true

func _on_overtake(bonus: int, opposite: bool) -> void:
	GameState.add_money(bonus)
	GameState.stats.overtakes += 1
	if GameState.stats.overtakes % 10 == 0:
		GameState.add_gold(1)
		hud.pop(Lang.t("pop_gold"))
	hud.pop((Lang.t("pop_overtake_opp") if opposite else Lang.t("pop_overtake")) + " +%d" % bonus)

func _on_crash(strength: float, body: Node) -> void:
	hud.flash(Color(1, 0.2, 0.1), clampf(strength / 80.0, 0.2, 0.7))
	if body is TrafficCar:
		traffic.on_player_hit(body)
	if strength > 70.0 and not car.seatbelt and not _ended:
		_fail(Lang.t("fail_no_belt"))

func _on_accident(_tc: TrafficCar) -> void:
	var fine := 250
	GameState.add_money(-fine)
	hud.show_message(Lang.t("msg_accident") % fine, 4.0)

func _on_jumpscare(kind: String) -> void:
	match kind:
		"soft":
			hud.flash(Color(0.4, 0.0, 0.0), 0.25)
		_:
			hud.flash(Color(1, 1, 1) if kind != "creature" else Color(0.6, 0, 0), 0.75)
			Input.vibrate_handheld(250)

func _on_fuel_empty() -> void:
	if _ended:
		return
	hud.show_subtitle(Lang.t("hs_fuel_empty"), 6.0)
	if mode == "story":
		await get_tree().create_timer(6.0).timeout
		if car.fuel <= 0.0 and car.speed_kmh < 3.0 and not _ended:
			horror.trigger("hands")
			await get_tree().create_timer(9.0).timeout
			if car.fuel <= 0.0:
				_fail(Lang.t("fail_fuel"))

func _fail(reason: String) -> void:
	if _ended:
		return
	_ended = true
	car.input_enabled = false
	Sfx.play("sting", -2, 0.6)
	_save()
	var cost := GameState.CONTINUE_COST * int(pow(2, _continues))
	var acts := [["continue_gold", Lang.t("btn_continue_gold") % cost], ["retry", Lang.t("btn_retry")], ["main_menu", Lang.t("pause_menu")]]
	hud.open_end(Lang.t("fail_title"), reason + ("" if GameState.gold >= cost else "\n" + Lang.t("no_gold") % cost), acts)

func _on_race_finished(won: bool) -> void:
	hud.lbl_race.text = ""
	hud.show_race_offer(false)
	if won:
		var prize := 500
		GameState.add_money(prize)
		GameState.add_gold(3)
		Sfx.play("coin", -2)
		hud.show_message(Lang.t("race_won") % prize, 5.0)
	else:
		hud.show_message(Lang.t("race_lost"), 4.0)

## Altınla kaldığın yerden devam: araç yolun ortasına, şeride geri konur, tamir edilir.
var _continues := 0
func _continue_with_gold() -> void:
	var cost := GameState.CONTINUE_COST * int(pow(2, _continues))
	if not GameState.spend_gold(cost):
		return
	_continues += 1
	_ended = false
	hud.close_end()
	car.health = maxf(car.health, 60.0)
	car.fuel = maxf(car.fuel, 8.0)
	car.seatbelt = true
	var z := car.global_position.z - 12.0   # kaza yerinin biraz gerisinden, kendi şeridinde
	place_car(z, mode == "story")
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.input_enabled = true
	if not car.engine_on:
		car.toggle_engine()
	Sfx.play("coin", -2)

func finish_chapter() -> void:
	GameState.add_gold(10)
	_ended = true
	hud.fade_to(0.55)
	_save()

func _save() -> void:
	car.save_state()
	if GameState.car_health <= 0.0:
		GameState.car_health = 70.0
	GameState.save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if car:
			_save()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_request("pause")
