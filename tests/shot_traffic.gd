extends Node
## Yeni trafik araçlarının (motosiklet, traktör, biçerdöver, yarışçı) ve 3 şeritli yolun görüntüsü
func _ready():
	GameState.next_mode = "free"
	GameState.free_time = "day"
	GameState.use_checkpoint = false
	var game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.5).timeout
	game.traffic.density = 0.0
	game.traffic.racers_enabled = false
	game.traffic.clear()
	game.env.hour = 13.0
	var car = game.car
	var z0 = car.global_position.z
	var rng = RandomNumberGenerator.new()
	var specs = [["combine", 1, 26.0, Road.LANE_SLOW], ["tractor", 1, 14.0, Road.LANE_FAST], ["moto", -1, 12.0, Road.LANE_ONCOMING], ["racer", 1, 7.0, Road.LANE_FAST], ["moto", 1, 5.0, Road.LANE_SLOW]]
	for s in specs:
		var tc = TrafficCar.new()
		game.traffic.add_child(tc)
		tc.setup(game.road, s[0], s[1], z0 + s[2], rng, false, s[3])
		tc.speed = 0.0; tc.cruise = 0.0
		print("after setup ", s[0], tc.global_position)
	await get_tree().create_timer(0.6).timeout
	for ch in game.traffic.get_children():
		if ch is TrafficCar: print(ch.kind, " z=", ch.z - z0, " lx=", ch.lx, " pos=", ch.global_position, " kids=", ch.get_child_count())
	print("player ", car.global_position)
	var c3 = Camera3D.new()
	c3.fov = 55
	add_child(c3)
	var xf = car.global_transform
	c3.global_position = xf * Vector3(-3.0, 1.6, 9.5)
	c3.look_at(xf * Vector3(0.0, 0.8, 5.0))
	c3.current = true
	game.hud.root.visible = false
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/traffic.png")
	get_tree().quit()
