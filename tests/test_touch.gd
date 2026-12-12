extends Node
var game
func _ready():
	GameState.next_mode = "free"
	GameState.settings.control = "wheel"
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.0).timeout
	var hud = game.hud
	var gas = hud.btn.accelerate
	var far = hud.btn.headlights
	var wheel = hud.wheel_ui
	var lights0 = game.car.lights
	_touch(0, gas.position + gas.size * 0.5, true)
	_touch(1, wheel.position + Vector2(wheel.size.x * 0.5, 20), true)
	await get_tree().create_timer(0.2).timeout
	_drag(1, wheel.position + Vector2(wheel.size.x - 20, wheel.size.y * 0.5))
	await get_tree().create_timer(0.3).timeout
	print("gaz basili throttle=", game.car.hud_throttle, " direksiyon=", snappedf(game.car.hud_steer, 0.01))
	_touch(2, far.position + far.size * 0.5, true)
	_touch(2, far.position + far.size * 0.5, false)
	await get_tree().create_timer(0.1).timeout
	print("far: ", lights0, " -> ", game.car.lights)
	_touch(0, gas.position + gas.size * 0.5, false)
	_touch(1, Vector2.ZERO, false)
	await get_tree().create_timer(0.3).timeout
	print("birakinca throttle=", game.car.hud_throttle, " direksiyon=", snappedf(game.car.hud_steer, 0.01))
	# araç içi düğmeye dokunma: kontak anahtarı ekran konumu
	var cam = game.car.fp_cam
	var key_pos = game.car.to_global(Vector3(0.37 - 0.22, 0.2, 0.45))
	var sp = cam.unproject_position(key_pos)
	var eng0 = game.car.engine_on
	_touch(3, sp, true)
	_touch(3, sp, false)
	await get_tree().create_timer(1.5).timeout
	print("kontak dokunuşu ", sp, ": motor ", eng0, " -> ", game.car.engine_on)
	get_tree().quit()
func _touch(i, p, pressed):
	var e = InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; e.pressed = pressed
	Input.parse_input_event(e)
func _drag(i, p):
	var e = InputEventScreenDrag.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; e.relative = Vector2(50, 0)
	Input.parse_input_event(e)
