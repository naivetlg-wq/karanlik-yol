extends Node
## Altın testi: kaza -> altınla devam, araç satın alma
func _ready():
	GameState.gold = 20
	GameState.next_mode = "free"
	GameState.use_checkpoint = false
	var game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.0).timeout
	game.car.health = 0.0
	await get_tree().create_timer(0.5).timeout
	print("ended=", game._ended, " panel=", game.hud.panel_end.visible)
	game._on_request("continue_gold")
	await get_tree().create_timer(0.5).timeout
	print("after continue ended=", game._ended, " panel=", game.hud.panel_end.visible, " gold=", GameState.gold, " hp=", game.car.health, " input=", game.car.input_enabled)
	print("buy serce gold:", GameState.buy_car("serce", true), " gold=", GameState.gold, " car=", GameState.car_id)
	get_tree().quit()
