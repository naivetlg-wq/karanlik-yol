class_name Chapter1
extends Node
## BÖLÜM 1 – KUYULU YOLU
## Oyuncu gece yolculuğuna çıkmadan önce bir imamla karşılaşır; imam lanetli Kuyulu köyünü anlatır.
## Yolculuk normal başlar, ilerledikçe olaylar korkunçlaşır. Oyuncunun seçimleri sonu değiştirir.

const DEST := 9800.0
const STATION_Z := 4050.0
const CHECKPOINT_Z := 4300.0

var g: Node                 # Game
var flags := {"tespih": false, "helped": false, "refused": false, "hit": false, "ignored": false,
	"refueled": false, "met_attendant": false, "woman_done": false}
var phase := "intro"
var beats: Array = []
var _finished := false
var _start_z := 0.0
var _woman_triggered := false
var imam: Node3D
var _hint_t := 0.0

func setup_world() -> void:
	var road: Road = g.road
	road.zones = [
		{"from": -200.0, "to": 600.0, "type": "village_start", "limit": 50, "broken": 0.0, "dirt": 0.0},
		{"from": 600.0, "to": 2200.0, "type": "field", "limit": 90, "broken": 0.0, "dirt": 0.0},
		{"from": 2200.0, "to": 3800.0, "type": "forest", "limit": 90, "broken": 0.0, "dirt": 0.0},
		{"from": 3800.0, "to": 4300.0, "type": "station", "limit": 70, "broken": 0.0, "dirt": 0.0},
		{"from": 4300.0, "to": 5000.0, "type": "forest", "limit": 90, "broken": 0.2, "dirt": 0.0},
		{"from": 5000.0, "to": 5400.0, "type": "abandoned", "limit": 50, "broken": 0.6, "dirt": 0.0},
		{"from": 5400.0, "to": 5800.0, "type": "abandoned", "limit": 50, "broken": 0.3, "dirt": 0.85},
		{"from": 5800.0, "to": 6200.0, "type": "abandoned", "limit": 50, "broken": 0.7, "dirt": 0.0},
		{"from": 6200.0, "to": 7200.0, "type": "mountain", "limit": 70, "broken": 0.3, "dirt": 0.0},
		{"from": 7200.0, "to": 7700.0, "type": "tunnel", "limit": 70, "broken": 0.0, "dirt": 0.0},
		{"from": 7700.0, "to": 8600.0, "type": "mountain", "limit": 70, "broken": 0.5, "dirt": 0.0},
		{"from": 8600.0, "to": 9000.0, "type": "bridge", "limit": 70, "broken": 0.0, "dirt": 0.0},
		{"from": 9000.0, "to": 12000.0, "type": "town", "limit": 50, "broken": 0.0, "dirt": 0.0},
	]
	road.add_sign(150.0, "KARAÇAM 10")
	road.add_sign(3750.0, "PETROL 300 m", Color(0.6, 0.08, 0.06))
	road.add_sign(4950.0, "KUYULU", Color(0.35, 0.3, 0.25))
	road.add_sign(6150.0, "KARAÇAM 4", Color(0.1, 0.25, 0.6))
	road.add_sign(8950.0, "KARAÇAM", Color(0.1, 0.25, 0.6))
	road.limit_sign(40.0, 50)
	road.limit_sign(650.0, 90)
	road.limit_sign(3820.0, 70)
	road.limit_sign(5020.0, 50)
	road.limit_sign(9020.0, 50)
	g.radars = [1500.0, 9300.0]
	g.make_station(STATION_Z)
	_build_mosque()
	# varış noktası: kasaba girişi kemer
	var arch := Node3D.new()
	road.add_child(arch)
	var c := road.center_x(DEST)
	var stone := MeshKit.mat(Color(0.5, 0.47, 0.42), 0.9)
	MeshKit.box(arch, Vector3(1.2, 6, 1.2), Vector3(c - 6.0, 3, DEST), stone)
	MeshKit.box(arch, Vector3(1.2, 6, 1.2), Vector3(c + 6.0, 3, DEST), stone)
	MeshKit.box(arch, Vector3(13.2, 1.4, 1.2), Vector3(c, 6.6, DEST), stone)
	var l := Label3D.new()
	l.text = "KARAÇAM'A HOŞ GELDİNİZ"
	l.font_size = 72
	l.pixel_size = 0.009
	l.modulate = Color(1, 0.9, 0.6)
	l.position = Vector3(c, 6.6, DEST - 0.65)
	l.rotation.y = PI
	arch.add_child(l)
	_add_beats()

func _build_mosque() -> void:
	var road: Road = g.road
	var n := Node3D.new()
	road.add_child(n)
	var z := 30.0
	var c := road.center_x(z)
	var base := Vector3(c - 24.0, 0, z)
	var wall := MeshKit.mat(Color(0.82, 0.8, 0.74), 0.9)
	var dome := MeshKit.mat(Color(0.35, 0.4, 0.45), 0.5, 0.4)
	MeshKit.box(n, Vector3(12, 6, 12), base + Vector3(0, 3, 0), wall)
	MeshKit.sphere(n, 5.2, base + Vector3(0, 6.2, 0), dome, 1, Vector3(1, 0.75, 1))
	MeshKit.cyl(n, 0.75, 20.0, base + Vector3(7.5, 10, -5), wall)
	MeshKit.cyl(n, 1.0, 0.5, base + Vector3(7.5, 15.5, -5), wall)
	MeshKit.cyl(n, 0.78, 3.0, base + Vector3(7.5, 21.5, -5), dome, Vector3.ZERO, 1, 12, 0.02)
	for k in 3:
		MeshKit.box(n, Vector3(0.05, 2.2, 1.2), base + Vector3(6.02, 2.5, -3.5 + k * 3.5), MeshKit.glow(Color(1.0, 0.8, 0.5), 1.5))
	var lamp := OmniLight3D.new()
	lamp.position = base + Vector3(8, 4, 0)
	lamp.omni_range = 16
	lamp.light_energy = 1.4
	lamp.light_color = Color(1, 0.8, 0.55)
	n.add_child(lamp)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(12, 6, 12)
	cs.shape = sh
	cs.position = base + Vector3(0, 3, 0)
	body.add_child(cs)
	n.add_child(body)

func _add_beats() -> void:
	beats = [
		[350.0, func(): g.hud.show_message(Lang.t("c1_hint_radio"), 5.0)],
		[1100.0, func(): g.hud.show_message(Lang.t("c1_hint_overtake"), 5.0)],
		[1900.0, func(): g.env.set_weather("cloudy")],
		[2450.0, func(): g.horror.trigger("radio_cut")],
		[2950.0, func(): g.horror.trigger("strangers")],
		[3450.0, func(): g.horror.shadow_figure(2)],
		[4600.0, func():
			g.env.set_weather("rain")
			g.horror.trigger("radio_name")
			g.hud.show_subtitle(Lang.t("c1_name_voice"), 5.0)],
		[4980.0, func():
			g.env.extra_fog = 0.7
			g.traffic.density = 0.0
			g.horror.intensity = 0.55
			g.car.radio.cursed = true
			g.hud.show_subtitle(Lang.t("c1_kuyulu"), 5.0)],
		[5250.0, func(): g.horror.trigger("mirror_face")],
		[5520.0, func(): _woman()],
		[6100.0, func():
			g.env.extra_fog = 0.25
			g.car.radio.cursed = false],
		[6400.0, func(): g.horror.creature_chase(26.0)],
		[7000.0, func():
			if flags.helped:
				g.horror.trigger("backseat_voice")
			else:
				g.horror.trigger("backseat_passenger")],
		[7380.0, func():
			g.horror.trigger("stall")
			g.horror.lights_out(3.0)],
		[7900.0, func():
			g.env.set_weather("storm")
			g.horror.trigger("radio_deep" if not flags.helped else "radio_mystery")],
		[8350.0, func(): g.horror.trigger("deer")],
		[8750.0, func(): g.horror.trigger("window_face")],
		[9050.0, func():
			g.env.set_weather("rain")
			g.env.extra_fog = 0.0
			g.horror.intensity = 0.1
			g.traffic.density = 0.4
			g.hud.show_subtitle(Lang.t("c1_town"), 4.0)],
	]

func start(checkpoint: Dictionary) -> void:
	setup_world()
	var car: PlayerCar = g.car
	g.hud.destination_z = DEST
	if checkpoint.has("z"):
		_start_z = checkpoint.z
		for k in checkpoint.flags.keys():
			flags[k] = checkpoint.flags[k]
		car.fuel = checkpoint.fuel
		g.place_car(_start_z, true)
		car.engine_on = true
		car.lights = 2
		car.seatbelt = true
		car.parking_brake = false
		g.horror.has_tespih = flags.tespih
		_set_tespih(flags.tespih)
		for b in beats:
			if b[0] < _start_z:
				b[0] = -1.0
		g.env.set_weather("cloudy", true)
		phase = "drive"
		g.hud.set_objective(Lang.t("c1_obj_drive"))
		g.hud.set_fade_instant(1.0)
		g.hud.fade_to(0.0)
		return
	# yeni başlangıç: araba yol kenarında park halinde, motor kapalı
	car.fuel = 5.5
	car.engine_on = false
	car.parking_brake = true
	car.seatbelt = false
	car.lights = 0
	g.place_car(18.0, true, -5.0)
	g.env.set_weather("clear", true)
	imam = Ghosts.imam(g.road)
	var ip := car.to_global(Vector3(1.7, -0.45, 0.4))
	imam.global_position = Vector3(ip.x, 0, ip.z)
	imam.rotation.y = car.rotation.y - PI / 2
	car.look_yaw = 1.05
	car.look_pitch = 0.02
	g.hud.set_fade_instant(1.0)
	g.hud.fade_to(0.0)
	g.hud.set_driving_visible(false)
	await get_tree().create_timer(1.3).timeout
	_intro()

func _intro() -> void:
	var hud: Hud = g.hud
	var I := Lang.t("c1_imam")
	var P := GameState.player_name()
	hud.dialogue([[I, Lang.t("c1_i1")]], [["go", Lang.t("c1_p1")]])
	await hud.choice_made
	hud.dialogue([[I, Lang.t("c1_i2")], [I, Lang.t("c1_i3")], [I, Lang.t("c1_i4")], [I, Lang.t("c1_i5")]],
		[["take", Lang.t("c1_take")], ["refuse", Lang.t("c1_refuse")]])
	var ch: String = await hud.choice_made
	flags.tespih = ch == "take"
	g.horror.has_tespih = flags.tespih
	_set_tespih(flags.tespih)
	if flags.tespih:
		hud.dialogue([[I, Lang.t("c1_i6a")]])
	else:
		hud.dialogue([[I, Lang.t("c1_i6b")]])
	await hud.dialogue_closed
	g.car.look_yaw = 0.0
	g.car.look_pitch = -0.08
	hud.set_driving_visible(true)
	phase = "belt"
	hud.set_objective(Lang.t("c1_obj_belt"))
	var tw := create_tween()
	tw.tween_property(imam, "position:x", imam.position.x - 10.0, 9.0)
	tw.tween_callback(imam.queue_free)

func _set_tespih(v: bool) -> void:
	var car: PlayerCar = g.car
	if v and car.tespih == null:
		var t := Node3D.new()
		t.set_script(load("res://scripts/car/tespih.gd"))
		t.position = car.parts.tespih_anchor
		car.add_child(t)
		t.car = car
		car.tespih = t

func _woman() -> void:
	_woman_triggered = true
	g.horror.woman_in_road("story")
	if not g.horror.woman_stopped.is_connected(_on_woman_stopped):
		g.horror.woman_stopped.connect(_on_woman_stopped)
		g.horror.woman_hit.connect(_on_woman_hit)

func _on_woman_stopped() -> void:
	if flags.woman_done:
		return
	flags.woman_done = true
	var hud: Hud = g.hud
	var W := Lang.t("c1_woman")
	hud.dialogue([[W, Lang.t("c1_w1")], [W, Lang.t("c1_w2")]], [["help", Lang.t("c1_help")], ["lock", Lang.t("c1_lock")]])
	var ch: String = await hud.choice_made
	g.horror.remove_woman()
	if ch == "help":
		flags.helped = true
		Sfx.play("door_open", -2)
		var p := Ghosts.passenger(g.car, MeshKit.L_WORLD | MeshKit.L_MIRROR_ONLY)
		p.position = Vector3(-0.35, 0.05, -1.08)
		hud.show_subtitle(Lang.t("c1_helped"), 5.0)
		g.horror.add_fear(10)
		var pl := AudioStreamPlayer3D.new()
		pl.stream = Sfx.voice("mystery")
		pl.bus = "Horror"
		pl.unit_size = 2.0
		g.car.add_child(pl)
		pl.position = Vector3(-0.35, 0.7, -1.0)
		await get_tree().create_timer(4.0).timeout
		pl.play()
		await get_tree().create_timer(22.0).timeout
		if is_instance_valid(p):
			Sfx.play("sting", -8, 0.6)
			g.hud.flash(Color(1, 1, 1), 0.6)
			p.queue_free()
			g.hud.show_subtitle(Lang.t("c1_vanished"), 5.0)
		pl.queue_free()
	else:
		flags.refused = true
		g.car.locked = true
		Sfx.play("lock", 0)
		g.horror.hands_on_car()

func _on_woman_hit() -> void:
	if flags.woman_done:
		return
	flags.woman_done = true
	flags.hit = true
	g.horror.engine_stall()
	g.hud.show_subtitle(Lang.t("c1_hit"), 5.0)

func _process(delta: float) -> void:
	if g == null or g.car == null:
		return
	var car: PlayerCar = g.car
	var z := car.global_position.z
	# zaman: yolculuk ilerledikçe gece çöker
	if z < 3000.0:
		g.env.hour = 17.6 + clampf(z / 3000.0, 0.0, 1.0) * 1.8
	else:
		g.env.hour = 19.4 + clampf((z - 3000.0) / 7000.0, 0.0, 1.0) * 2.6
	g.horror.intensity = maxf(g.horror.intensity, 0.0) if z > 4980.0 and z < 9050.0 else clampf(z / 9000.0 * 0.4, 0.0, 0.4)
	match phase:
		"belt":
			if car.seatbelt:
				phase = "engine"
				g.hud.set_objective(Lang.t("c1_obj_engine"))
		"engine":
			if car.engine_on:
				phase = "lights"
				g.hud.set_objective(Lang.t("c1_obj_lights"))
		"lights":
			if car.lights == 2:
				phase = "handbrake"
				g.hud.set_objective(Lang.t("c1_obj_handbrake"))
		"handbrake":
			if not car.parking_brake and car.speed_kmh > 15.0:
				phase = "drive"
				g.hud.set_objective(Lang.t("c1_obj_drive"))
				GameState.checkpoint = {"chapter": "ch1", "z": 30.0, "fuel": car.fuel, "flags": flags.duplicate()}
		"drive":
			if not flags.refueled and z > 3300.0 and z < STATION_Z:
				_hint_t -= delta
				if _hint_t <= 0.0 and car.fuel < 10.0:
					_hint_t = 20.0
					g.hud.show_message(Lang.t("c1_hint_station"), 5.0)
			if z > CHECKPOINT_Z and not GameState.checkpoint.has("passed_station"):
				GameState.checkpoint = {"chapter": "ch1", "z": CHECKPOINT_Z + 20.0, "fuel": maxf(car.fuel, 12.0), "flags": flags.duplicate(), "passed_station": true}
				GameState.save_game()
				g.hud.show_message(Lang.t("msg_checkpoint"), 2.5)
			if z > DEST - 5.0 and not _finished:
				_finished = true
				_ending()
	for b in beats:
		if b[0] > 0.0 and z > b[0]:
			b[0] = -1.0
			(b[1] as Callable).call()

## Benzinlik görevlisi ile ilk konuşma (yakıt alındıktan sonra)
func on_refueled() -> void:
	if flags.met_attendant:
		return
	flags.refueled = true
	flags.met_attendant = true
	var A := Lang.t("c1_attendant")
	g.hud.dialogue([[A, Lang.t("c1_a1")], [A, Lang.t("c1_a2")], [A, Lang.t("c1_a3")]])
	await g.hud.dialogue_closed
	# görevli ortadan kaybolur, ışıklar titrer
	await get_tree().create_timer(2.5).timeout
	if g.station:
		var st: GasStation = g.station
		var tw := create_tween()
		for k in 12:
			tw.tween_callback(st.flicker.bind(randf() * 2.0))
			tw.tween_interval(0.12)
		tw.tween_callback(st.lights_normal)
		Sfx.play("flicker", -4)
		await get_tree().create_timer(0.8).timeout
		if is_instance_valid(st.attendant):
			st.attendant.visible = false
		g.hud.show_subtitle(Lang.t("c1_attendant_gone"), 4.0)
		g.horror.add_fear(12)

func _ending() -> void:
	var car: PlayerCar = g.car
	car.input_enabled = false
	var key := "normal"
	var reward := 1500
	if flags.helped and flags.tespih:
		key = "peace"
		reward = 2600
	elif flags.hit and not flags.tespih:
		key = "cursed"
		reward = 900
	elif flags.helped:
		key = "peace_half"
		reward = 2000
	await get_tree().create_timer(2.0).timeout
	if key == "cursed":
		Sfx.play("scream", -4, 0.7)
		var p := Ghosts.passenger(car, MeshKit.L_WORLD | MeshKit.L_MIRROR_ONLY)
		p.position = Vector3(0.0, 0.05, -1.08)
		car.look_back = true
		await get_tree().create_timer(1.5).timeout
	GameState.add_money(reward)
	GameState.xp += 100
	var prev: Dictionary = GameState.chapters.get("ch1", {})
	prev.done = true
	prev.best_ending = key
	GameState.chapters["ch1"] = prev
	GameState.checkpoint = {}
	g.finish_chapter()
	g.hud.open_end(Lang.t("end_" + key + "_t"), Lang.t("end_" + key) + "\n\n" + Lang.t("end_reward") % reward,
		[["main_menu", Lang.t("pause_menu")], ["garage", Lang.t("menu_garage")]])
