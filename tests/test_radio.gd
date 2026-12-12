extends Node
func _ready():
	GameState.next_mode = "free"
	var g = load("res://scenes/game.tscn").instantiate()
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.car.do_action("radio")
	await get_tree().create_timer(0.5).timeout
	var p0 = g.car.radio._music.get_playback_position()
	await get_tree().create_timer(2.0).timeout
	print("radyo açık=", g.car.radio.on, " çalıyor=", g.car.radio._music.playing, " konum ", snappedf(p0,0.01), " -> ", snappedf(g.car.radio._music.get_playback_position(),0.01), " ses=", g.car.radio._music.volume_db)
	g.car.health = 0.0
	await get_tree().create_timer(0.5).timeout
	print("son ekranı=", g.hud.panel_end.visible)
	g._on_request("retry")
	print("retry sonrası sağlık kaydı=", GameState.car_health)
	get_tree().quit()
