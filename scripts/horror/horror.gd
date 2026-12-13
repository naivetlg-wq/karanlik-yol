class_name Horror
extends Node3D
## Korku yönetmeni: paranormal olayları gerçek oyun mekanikleri olarak çalıştırır.
## Olaylar hikâye tarafından (mesafe/durum) veya gece serbest sürüşte yoğunluğa göre tetiklenir.
## Her olayın kendi sesi, animasyonu ve davranışı vardır; oyuncunun tepkisi sonucu değiştirir.

signal fear_changed(v: float)
signal subtitle(text: String, secs: float)
signal woman_stopped          # oyuncu yoldaki kadının yanında durdu
signal woman_hit
signal event_done(id: String)
signal jumpscare(kind: String)

var car: PlayerCar
var road: Road
var env: WorldEnv
var fear := 0.0
var has_tespih := false
var auto_events := false       # serbest sürüş: rastgele olaylar
var intensity := 0.0           # 0..1
var busy := false
var actors: Array = []         # {node, t, fn}
var _auto_t := 25.0
var _heart: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var woman_node: Node3D
var _woman_mode := ""

func _ready() -> void:
	_rng.randomize()
	_heart = Sfx.make_loop("heartbeat", self, "Master")
	_drone = Sfx.make_loop("drone_loop", self, "Horror")

func add_fear(v: float) -> void:
	fear = clampf(fear + v, 0.0, 100.0)
	fear_changed.emit(fear)

func _process(delta: float) -> void:
	fear = maxf(0.0, fear - delta * 0.6)
	fear_changed.emit(fear)
	_heart.volume_db = linear_to_db(maxf(0.001, clampf((fear - 35.0) / 50.0, 0.0, 1.0))) - 2.0
	_heart.pitch_scale = 1.0 + fear / 140.0
	_drone.volume_db = linear_to_db(maxf(0.001, clampf(intensity * 0.6 + fear / 200.0, 0.0, 1.0))) - 10.0
	var keep := []
	for a in actors:
		if not is_instance_valid(a.node):
			continue
		a.t += delta
		var alive: bool = a.fn.call(a, delta)
		if alive:
			keep.append(a)
		else:
			(a.node as Node).queue_free()
	actors = keep
	# panik: korku çok yükselirse direksiyon titrer
	if fear > 85.0 and car:
		car.hud_steer += sin(Time.get_ticks_msec() * 0.013) * 0.04
	# terk edilmiş köydeki pencerelerde gözler
	if road:
		var on := env and env.night_factor() > 0.5 and intensity > 0.2
		for e in road.abandoned_eyes:
			if is_instance_valid(e):
				(e as Node3D).visible = on and fmod(Time.get_ticks_msec() / 1000.0 + e.get_instance_id() % 7, 9.0) < 6.0
	if auto_events and not busy and car and car.speed_kmh > 20.0:
		_auto_t -= delta * (0.4 + intensity)
		if _auto_t <= 0.0:
			_auto_t = _rng.randf_range(35.0, 70.0)
			if env and env.night_factor() > 0.45:
				random_event()

func _actor(node: Node3D, fn: Callable) -> Dictionary:
	var a := {"node": node, "t": 0.0, "fn": fn}
	actors.append(a)
	return a

func _ahead_pos(dist: float, lateral := 0.0) -> Vector3:
	var z := car.global_position.z + dist
	return Vector3(road.center_x(z) + lateral, 0, z)

func _face_to(n: Node3D, target: Vector3) -> void:
	var d := target - n.global_position
	n.rotation.y = atan2(d.x, d.z)

func random_event() -> void:
	var list := ["radio_name", "flicker", "shadow_figure", "mirror_face", "hands", "strangers", "creature", "window_face", "backseat_voice", "deer", "lights_out"]
	if intensity > 0.6:
		list.append_array(["stall", "backseat_passenger", "woman"])
	trigger(list[_rng.randi() % list.size()])

func trigger(id: String) -> void:
	if car == null:
		return
	match id:
		"radio_cut": radio_cut()
		"radio_name": radio_name()
		"radio_mystery": radio_voice("mystery", 9.0)
		"radio_numbers": radio_voice("numbers", 10.0)
		"radio_deep": radio_voice("deep", 6.0)
		"flicker": headlight_flicker(3.0)
		"lights_out": lights_out(4.0)
		"strangers": roadside_strangers()
		"shadow_figure": shadow_figure()
		"mirror_face": mirror_face()
		"backseat_voice": backseat_voice()
		"backseat_passenger": backseat_passenger()
		"woman": woman_in_road()
		"hands": hands_on_car()
		"creature": creature_chase()
		"stall": engine_stall()
		"window_face": window_face()
		"deer": animal_on_road()

# ======================= RADYO =======================
func radio_cut() -> void:
	car.radio.cut(5.0)
	car.radio.interference = 0.6
	headlight_flicker(1.0)
	subtitle.emit(Lang.t("hs_radio_cut"), 3.0)
	add_fear(6)
	await get_tree().create_timer(5.0).timeout
	car.radio.interference = 0.0

func radio_name() -> void:
	var st := Sfx.get_stream("name_%s_%s" % [GameState.player_name_file_key(), GameState.settings.lang])
	car.radio.horror_broadcast(st, 7.0)
	add_fear(14)
	_tespih_glow()
	jumpscare.emit("soft")
	event_done.emit("radio_name")

func radio_voice(key: String, secs: float) -> void:
	car.radio.horror_broadcast(Sfx.voice(key), secs)
	add_fear(10)

func _tespih_glow() -> void:
	if has_tespih and car.tespih:
		car.tespih.glow = 1.0

# ======================= FARLAR =======================
func headlight_flicker(secs: float) -> void:
	var a := _actor(Node3D.new(), func(a, _d):
		car.light_flicker = 1.0 if randf() > 0.35 else randf_range(0.0, 0.3)
		if a.t > secs:
			car.light_flicker = 1.0
			return false
		return true)
	add_child(a.node)
	Sfx.play("flicker", -6)
	add_fear(4)

func lights_out(secs: float) -> void:
	car.headlights_dead = secs
	car.radio.cut(secs)
	Sfx.play("flicker", -4, 0.7)
	Sfx.play("sting", -10, 0.8)
	subtitle.emit(Lang.t("hs_lights_out"), 3.0)
	add_fear(15)
	# karanlıkta önde bir figür belirir, farlar geri gelince yok olur
	var f := Ghosts.shadow_figure(self)
	f.global_position = _ahead_pos(22.0, Road.LANE_SLOW)
	_face_to(f, car.global_position)
	_actor(f, func(a, _d):
		return a.t < secs)

# ======================= YOL KENARI =======================
func roadside_strangers() -> void:
	var n := 4
	for k in n:
		var s := Ghosts.stranger(self, _rng)
		var side := -1.0 if k % 2 == 0 else 1.0
		s.global_position = _ahead_pos(140.0 + k * 45.0, side * (Road.HALF_W + 1.2 + _rng.randf() * 2.0))
		_face_to(s, car.global_position)
		_actor(s, func(a, _d):
			var head: Node3D = a.node.get_node("Head")
			var to_car: Vector3 = car.global_position - (a.node as Node3D).global_position
			var target := atan2(to_car.x, to_car.z) - (a.node as Node3D).rotation.y
			head.rotation.y = lerp_angle(head.rotation.y, target, 0.05)
			return (a.node as Node3D).global_position.z > car.global_position.z - 25.0 and a.t < 60.0)
	subtitle.emit(Lang.t("hs_strangers"), 3.0)
	add_fear(8)

func shadow_figure(repeats := 3) -> void:
	var f := Ghosts.shadow_figure(self)
	f.global_position = _ahead_pos(170.0, -(Road.HALF_W + 2.0))
	_face_to(f, car.global_position)
	var state := {"left": repeats}
	_actor(f, func(a, d):
		var node: Node3D = a.node
		var dist := node.global_position.z - car.global_position.z
		var head: Node3D = node.get_node("Head")
		var to_car: Vector3 = car.global_position - node.global_position
		head.rotation.y = lerp_angle(head.rotation.y, atan2(to_car.x, to_car.z) - node.rotation.y, 0.08)
		if dist < 22.0:
			state.left -= 1
			if state.left <= 0:
				Sfx.play("sting", -12, 0.7)
				return false
			# yok olur ve ileride yeniden belirir
			Sfx.play_3d("growl", self, node.global_position, -6)
			var side := -1.0 if state.left % 2 == 0 else 1.0
			node.global_position = _ahead_pos(randf_range(220.0, 320.0), side * (Road.HALF_W + 2.0))
			_face_to(node, car.global_position)
			add_fear(7)
		return a.t < 90.0)
	add_fear(6)

func animal_on_road() -> void:
	var d := Ghosts.deer(self)
	var lat := Road.HALF_W + 3.0
	d.global_position = _ahead_pos(85.0 + car.speed_kmh * 0.3, -lat)
	d.rotation.y = road.heading(d.global_position.z) - PI / 2
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.6, 1.5, 1.6)
	cs.shape = sh
	cs.position = Vector3(0, 1.0, 0)
	body.add_child(cs)
	d.add_child(body)
	var st := {"lat": -lat, "speed": 3.2}
	_actor(d, func(a, dt):
		var node: Node3D = a.node
		if a.t < 0.6:
			return true
		st.lat += st.speed * dt
		var z := node.global_position.z
		node.global_position = Vector3(road.center_x(z) + st.lat, 0, z)
		node.position.y = absf(sin(a.t * 9.0)) * 0.15
		return st.lat < Road.HALF_W + 8.0 and a.t < 20.0)
	add_fear(3)

# ======================= ARAÇ İÇİ =======================
func mirror_face() -> void:
	# yalnızca dikiz aynasında görünen yolcu (katman 2)
	var p := Ghosts.passenger(car, MeshKit.L_MIRROR_ONLY)
	p.position = Vector3(-0.2 + randf() * 0.4, 0.05, -1.08)
	p.rotation.y = 0.0
	Sfx.play("sting", -14, 0.6)
	add_fear(12)
	_tespih_glow()
	subtitle.emit(Lang.t("hs_mirror"), 3.0)
	var dur := 3.0 if not has_tespih else 1.8
	_actor(p, func(a, _d):
		var head: Node3D = a.node.get_node("Head")
		head.rotation.x = lerpf(0.35, -0.1, clampf(a.t / 1.5, 0, 1))
		return a.t < dur)

func backseat_voice() -> void:
	Sfx.play_3d("knock_glass", car, car.to_global(Vector3(0.6, 0.6, -1.4)), -4)
	await get_tree().create_timer(0.8).timeout
	if car:
		var p := AudioStreamPlayer3D.new()
		p.stream = Sfx.voice("backseat")
		p.bus = "Horror"
		p.unit_size = 3.0
		car.add_child(p)
		p.position = Vector3(-0.3, 0.6, -1.1)
		p.play()
		p.finished.connect(p.queue_free)
	subtitle.emit(Lang.t("hs_backseat_voice"), 3.0)
	add_fear(10)

func backseat_passenger() -> void:
	if busy:
		return
	busy = true
	var p := Ghosts.passenger(car, MeshKit.L_WORLD | MeshKit.L_MIRROR_ONLY)
	p.position = Vector3(-0.35, 0.05, -1.08)
	var st := {"phase": 0, "whisper_t": 0.0}
	subtitle.emit(Lang.t("hs_passenger"), 4.0)
	Sfx.play("sting", -16, 0.5)
	add_fear(10)
	_actor(p, func(a, d):
		var node: Node3D = a.node
		st.whisper_t -= d
		if st.whisper_t <= 0.0 and st.phase == 0:
			st.whisper_t = 4.0
			var w := Sfx.voice("backseat")
			var pl := AudioStreamPlayer3D.new()
			pl.stream = w
			pl.bus = "Horror"
			pl.unit_size = 2.5
			pl.volume_db = -4.0 + a.t * 0.5
			car.add_child(pl)
			pl.position = node.position + Vector3(0, 0.7, 0)
			pl.play()
			pl.finished.connect(pl.queue_free)
		if st.phase == 0:
			if car.is_looking_back():
				st.phase = 1
				a.t = 0.0
				Sfx.play("scream", 0)
				jumpscare.emit("passenger")
				add_fear(25)
				car.cam_shake = 0.8
			elif a.t > 14.0:
				# yolcuya bakılmadı: omzundan tutar, direksiyon savrulur
				st.phase = 2
				a.t = 0.0
				Sfx.play("scream", -2, 0.8)
				jumpscare.emit("grab")
				car.health = maxf(0.0, car.health - (4.0 if has_tespih else 10.0))
				car.cam_shake = 1.0
				add_fear(30)
		elif st.phase == 1:
			node.position = node.position.lerp(Vector3(0.25, 0.45, -0.55), 0.2)
			if a.t > 0.5:
				busy = false
				event_done.emit("backseat_passenger")
				return false
		elif st.phase == 2:
			car.hud_steer = sin(a.t * 18.0) * 0.6
			if a.t > 1.6:
				car.hud_steer = 0.0
				busy = false
				event_done.emit("backseat_passenger")
				return false
		return true)

func window_face() -> void:
	var f := Ghosts.face(car, MeshKit.L_WORLD | MeshKit.L_MIRROR_ONLY)
	f.position = Vector3(0.92, 0.66, -0.15)
	f.rotation.y = -PI / 2
	Sfx.play("knock_glass", -2)
	Sfx.play("sting", -8)
	jumpscare.emit("window")
	add_fear(18)
	_actor(f, func(a, _d):
		(a.node as Node3D).position.z = -0.15 - a.t * 0.4
		return a.t < 1.1)

func hands_on_car() -> void:
	if busy:
		return
	busy = true
	var spots := [
		[Vector3(0.84, 0.7, 0.1), Vector3(0, PI / 2, 0)], [Vector3(0.0, 0.75, 0.45), Vector3(0.95, 0, 0)],
		[Vector3(-0.84, 0.68, -0.1), Vector3(0, -PI / 2, 0)], [Vector3(0.84, 0.66, -0.8), Vector3(0, PI / 2, 0)],
		[Vector3(0.3, 0.7, 0.4), Vector3(0.95, 0, 0)], [Vector3(-0.2, 0.72, -1.36), Vector3(-0.8, 0, 0)],
		[Vector3(0.84, 0.75, -0.2), Vector3(0, PI / 2, 0)]]
	subtitle.emit(Lang.t("hs_hands"), 4.0)
	var holder := Node3D.new()
	car.add_child(holder)
	var st := {"i": 0, "next": 0.0, "door_t": -1.0, "opened": false}
	add_fear(12)
	_actor(holder, func(a, d):
		st.next -= d
		if st.i < spots.size() and st.next <= 0.0:
			st.next = randf_range(0.35, 0.8)
			var s: Array = spots[st.i]
			var hp := Ghosts.hand_print(holder, s[0], s[1])
			hp.position += (s[0] as Vector3).normalized() * 0.03
			Sfx.play_3d("bang" if st.i % 2 == 0 else "knock_glass", car, car.to_global(s[0]), 2.0)
			car.cam_shake = 0.3
			st.i += 1
			add_fear(4)
			if st.i == 4:
				st.door_t = 3.5
				subtitle.emit(Lang.t("hs_door_handle"), 3.5)
				Sfx.play("lock", 0, 0.6)
		if st.door_t > 0.0:
			st.door_t -= d
			if st.door_t <= 0.0:
				if car.locked or has_tespih:
					if has_tespih and not car.locked:
						_tespih_glow()
						subtitle.emit(Lang.t("hs_tespih_saved"), 3.0)
					else:
						subtitle.emit(Lang.t("hs_locked_saved"), 3.0)
					Sfx.play("bang", 0, 0.8)
				else:
					st.opened = true
					Sfx.play("door_open", 2)
					Sfx.play("scream", -2)
					jumpscare.emit("door")
					car.health = maxf(0.0, car.health - 12.0)
					car.locked = true
					add_fear(30)
					subtitle.emit(Lang.t("hs_door_opened"), 3.0)
		if a.t > 9.0:
			busy = false
			event_done.emit("hands")
			return a.t < 40.0  # izler bir süre camda kalır
		return true)

# ======================= YOLDAKİ KADIN =======================
func woman_in_road(mode := "story") -> void:
	if is_instance_valid(woman_node):
		woman_node.queue_free()
	_woman_mode = mode
	var w := Ghosts.woman(self)
	woman_node = w
	w.global_position = _ahead_pos(maxf(150.0, car.speed_kmh * 2.2), Road.LANE_SLOW)
	_face_to(w, car.global_position)
	var st := {"stopped_t": 0.0, "flick": false, "done": false}
	_actor(w, func(a, d):
		var node: Node3D = a.node
		var to_car: Vector3 = car.global_position - node.global_position
		var dist := to_car.length()
		var head: Node3D = node.get_node("Head")
		head.rotation.y = lerp_angle(head.rotation.y, atan2(to_car.x, to_car.z) - node.rotation.y, 0.1)
		node.position.y = sin(a.t * 1.3) * 0.03
		if dist < 60.0 and not st.flick:
			st.flick = true
			headlight_flicker(2.0)
			car.radio.cut(6.0)
			Sfx.play("sting", -10, 0.7)
			add_fear(10)
		if st.done:
			return false
		# çarpma / içinden geçme
		var lp := car.to_local(node.global_position)
		if absf(lp.x) < 1.1 and absf(lp.z) < 2.4 and car.speed_kmh > 8.0:
			st.done = true
			Sfx.play("scream", 0)
			jumpscare.emit("woman")
			car.cam_shake = 1.0
			add_fear(30)
			woman_hit.emit()
			if _woman_mode != "story":
				engine_stall()
			return false
		# yanında durma
		if dist < 45.0 and car.speed_kmh < 6.0 and lp.z > 0.0:
			st.stopped_t += d
			if st.stopped_t > 1.2:
				st.done = true
				woman_stopped.emit()
				return true
		# kadını geçtikten sonra arkada kalırsa aynada belirir
		if node.global_position.z < car.global_position.z - 12.0:
			mirror_face()
			return false
		return a.t < 120.0)

func remove_woman() -> void:
	if is_instance_valid(woman_node):
		woman_node.queue_free()

# ======================= YARATIK KOVALAMACASI =======================
func creature_chase(duration := 30.0) -> void:
	if busy:
		return
	busy = true
	var c := Ghosts.creature(self, MeshKit.L_WORLD)
	var st := {"dist": 55.0, "hits": 0, "cool": 0.0}
	c.global_position = car.global_position - car.global_transform.basis.z * st.dist
	Sfx.play_3d("growl", self, c.global_position, 4.0)
	subtitle.emit(Lang.t("hs_creature"), 4.0)
	add_fear(15)
	_actor(c, func(a, d):
		var node: Node3D = a.node
		var cspeed := 21.0 if car.speed_kmh < 75.0 else 14.0
		if a.t > duration:
			cspeed = 6.0
		st.dist -= (cspeed - car.fwd_speed) * d
		st.cool = maxf(0.0, st.cool - d)
		var back := car.global_transform.basis.z
		var pos: Vector3 = car.global_position - back * st.dist
		var lat := sin(a.t * 0.7) * 1.2
		pos += car.global_transform.basis.x * lat
		pos.y = 0.0
		node.global_position = pos
		node.rotation.y = atan2(back.x, back.z)
		for k in 4:
			var leg: Node3D = node.get_node("Leg%d" % k)
			leg.rotation.x = sin(a.t * 16.0 + k * PI * 0.5) * 0.8
		if st.dist < 3.2 and st.cool <= 0.0:
			st.cool = 2.0
			st.hits += 1
			st.dist = 9.0
			Sfx.play("bang", 4.0)
			Sfx.play("growl", 0, 1.2)
			car.apply_impulse(Vector3(randf_range(-600, 600), 300, 0), Vector3(0, 0.3, -2.0))
			car.health = maxf(0.0, car.health - 8.0)
			car.cam_shake = 0.9
			jumpscare.emit("creature")
			add_fear(15)
		if fmod(a.t, 3.0) < d:
			Sfx.play_3d("growl", self, node.global_position, -2.0, randf_range(0.8, 1.2))
		if st.dist > 140.0 or a.t > duration + 10.0:
			busy = false
			event_done.emit("creature")
			return false
		return true)

# ======================= MOTOR DURMASI =======================
func engine_stall() -> void:
	if not car.engine_on:
		return
	car.stall(2)
	car.radio.cut(6.0)
	headlight_flicker(2.5)
	subtitle.emit(Lang.t("hs_stall"), 4.0)
	add_fear(15)
	var holder := Node3D.new()
	add_child(holder)
	var st := {"step_d": 30.0, "next": 1.5}
	_actor(holder, func(a, d):
		if car.engine_on:
			event_done.emit("stall")
			return false
		st.next -= d
		if st.next <= 0.0 and st.step_d > 1.5:
			st.next = 0.7
			st.step_d -= 2.5
			var p: Vector3 = car.global_position - car.global_transform.basis.z * st.step_d + car.global_transform.basis.x * 2.0
			Sfx.play_3d("step", self, p, 0.0, randf_range(0.9, 1.1))
			add_fear(1.5)
		if st.step_d <= 1.5 and st.next <= 0.0:
			st.next = 2.5
			Sfx.play("knock_glass", 2)
			car.cam_shake = 0.4
		return a.t < 120.0)
