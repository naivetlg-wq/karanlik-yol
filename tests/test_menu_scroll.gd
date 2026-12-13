extends Node
## Menü kaydırma testi: galeri/garajda parmakla sürükleme kaydırmalı, düğmeye basmış sayılmamalı
func _ready():
	GameState.money = 50000
	GameState.gold = 500
	GameState.owned_cars = ["doruk"]
	GameState.car_id = "doruk"
	var m = load("res://scenes/main_menu.tscn").instantiate()
	add_child(m)
	await get_tree().process_frame
	for page in ["cars", "garage"]:
		m._show(page)
		await get_tree().process_frame
		await get_tree().process_frame
		var sc = m._active_scroll()
		var y0 = sc.scroll_vertical
		var p = Vector2(640, 600)
		_ev(true, p)
		for i in 20:
			p.y -= 15
			var d = InputEventScreenDrag.new(); d.position = p; d.relative = Vector2(0, -15)
			Input.parse_input_event(d)
			await get_tree().process_frame
		_ev(false, p)
		for i in 20:
			await get_tree().process_frame
		print(page, ": kaydırma ", y0, " -> ", sc.scroll_vertical, "  para=", GameState.money, " altın=", GameState.gold, " araçlar=", GameState.owned_cars)
	get_tree().quit()
func _ev(pressed, pos):
	var t = InputEventScreenTouch.new(); t.pressed = pressed; t.position = pos
	Input.parse_input_event(t)
