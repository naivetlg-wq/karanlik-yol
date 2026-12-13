extends Node
## Ekran görüntüsü testi (xvfb ile): KY_CP, KY_CAM, KY_HOUR, KY_W, KY_EVENT, KY_YAW, KY_OUT, KY_WAIT, KY_SPEED
var game
func env(k, d=""):
	var v = OS.get_environment(k)
	return v if v != "" else d
func _ready():
	GameState.settings.lang = env("KY_LANG", "tr")
	GameState.settings.control = env("KY_CTL", "wheel")
	GameState.settings.quality = int(env("KY_Q", "1"))
	if env("KY_MENU") != "":
		var m = load("res://scenes/main_menu.tscn").instantiate()
		add_child(m)
		await get_tree().create_timer(1.5).timeout
		_save()
		return
	if env("KY_CAR") != "":
		GameState.car_id = env("KY_CAR")
	GameState.next_mode = env("KY_MODE", "story")
	if env("KY_CP") != "":
		GameState.checkpoint = {"chapter": "ch1", "z": float(env("KY_CP")), "fuel": 20.0, "flags": {"tespih": true, "refueled": true}}
		GameState.use_checkpoint = true
	else:
		GameState.checkpoint = {}
		GameState.use_checkpoint = false
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var car = game.car
	if env("KY_CAM") == "1":
		car.do_action("camera")
	if env("KY_YAW") != "":
		car.look_yaw = float(env("KY_YAW"))
	if env("KY_PITCH") != "":
		car.look_pitch = float(env("KY_PITCH"))
	if env("KY_W") != "":
		game.env.set_weather(env("KY_W"), true)
	if env("KY_HIGH") != "":
		car.high_beam = true
	if env("KY_HIDEHUD") != "":
		game.hud.root.visible = false
	if env("KY_WIPER") != "":
		car.wipers = 1
		car.glass_wet = 0.8
	var spd = float(env("KY_SPEED", "0"))
	if spd > 0:
		car.linear_velocity = car.global_transform.basis.z * spd / 3.6
	var wait = float(env("KY_WAIT", "2.0"))
	var t = 0.0
	while t < wait:
		await get_tree().process_frame
		t += get_process_delta_time()
		if env("KY_HOUR") != "":
			game.env.hour = float(env("KY_HOUR"))
		if spd > 0:
			game.hud.btn.accelerate.down = car.speed_kmh < spd
		if env("KY_HIDEDLG") != "" and game.hud.dlg.visible and t > wait - 0.3:
			pass
	match env("KY_EVENT"):
		"woman":
			game.horror.woman_in_road("free")
			game.horror.woman_node.global_position = game.horror._ahead_pos(float(env("KY_WD", "18")), -1.8)
			game.horror._face_to(game.horror.woman_node, car.global_position)
		"figure":
			game.horror.shadow_figure(3)
			await get_tree().process_frame
			for a in game.horror.actors:
				a.node.global_position = game.horror._ahead_pos(25.0, -5.5)
		"creature":
			game.horror.creature_chase()
		"hands":
			game.horror.hands_on_car()
		"passenger":
			var p = Ghosts.passenger(car, MeshKit.L_WORLD | MeshKit.L_MIRROR_ONLY)
			p.position = Vector3(-0.35, 0.05, -1.08)
		"mirror":
			var p2 = Ghosts.passenger(car, MeshKit.L_MIRROR_ONLY)
			p2.position = Vector3(0.0, 0.05, -1.08)
		"station":
			game._open_station()
	await get_tree().create_timer(float(env("KY_EWAIT", "0.6"))).timeout
	if env("KY_VIEW") != "":   # aracı dışarıdan, çaprazdan göster (model kontrolü)
		var c3 := Camera3D.new()
		c3.fov = 45
		add_child(c3)
		var xf: Transform3D = car.global_transform
		var off := Vector3(3.6, 1.3, 4.2) if env("KY_VIEW") == "front" else Vector3(3.8, 1.4, -4.4)
		c3.global_position = xf * off
		c3.look_at(xf * Vector3(0, 0.3, 0))
		c3.current = true
		game.hud.root.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
	_save()
func _save():
	var img = get_viewport().get_texture().get_image()
	img.save_png(env("KY_OUT", "/tmp/shot.png"))
	print("saved ", env("KY_OUT"))
	get_tree().quit()
