class_name PlayerCar
extends VehicleBody3D
## Oyuncu aracı: gerçekçi sürüş fiziği (tork eğrisi, vites, sürtünme, ağırlık, süspansiyon),
## çalışan iç mekân sistemleri (far, sinyal, silecek, cam, kilit, kemer, radyo, el freni, kontak),
## yakıt, motor sıcaklığı, hasar ve kameralar.

signal crashed(strength: float, with_body: Node)
signal engine_changed(running: bool)
signal message(text: String)
signal fuel_empty

const WHEEL_RADIUS := 0.3
const IDLE_RPM := 850.0
const REDLINE := 6300.0
const GEARS := [3.45, 2.05, 1.38, 1.03, 0.82]
const REVERSE := 3.3
## Araca göre değişir (GameState.CARS): son dişli ve en yüksek tork
var FINAL_DRIVE := 3.9
var MAX_TORQUE := 132.0  # Nm
var _car_grip := 1.0

# --- dış referanslar ---
var road: Node = null          # Road: yol dışı / bozuk zemin bilgisi
var weather_grip := 1.0        # hava durumu tutuş çarpanı (yağmur, kar)
var weather_rain := 0.0
var night_amb := 0.0           # gece ortam sesi (cırcır böcekleri)
var input_enabled := true

# --- girişler (HUD ve klavye) ---
var hud_throttle := 0.0
var hud_brake := 0.0
var hud_steer := 0.0
var hud_handbrake := false
var throttle := 0.0
var brake_in := 0.0
var steer_in := 0.0

# --- motor / şanzıman ---
var engine_on := true
var cranking := 0.0
var crank_fail := 0            # korku: motor birkaç kez çalışmaz
var rpm := IDLE_RPM
var gear := 1                  # -1 geri, 0 boş, 1..5
var drive_mode := "D"          # D / R / N (otomatik kol)
var shift_timer := 0.0
var speed_kmh := 0.0
var fwd_speed := 0.0
var engine_temp := 22.0
var power_cut := 0.0            # korku: farlar/elektrik kesintisi süresi

# --- araç durumu ---
var fuel := 9.0
var health := 100.0
var odometer := 0.0
var trip := 0.0
var lights := 0                 # 0 kapalı, 1 park, 2 kısa far
var high_beam := false
var signal_l := false
var signal_r := false
var hazard := false
var wipers := 0                 # 0 kapalı, 1 yavaş, 2 hızlı
var wiper_phase := 0.0
var window_open := 0.0
var window_target := 0.0
var locked := false
var interior_light := false
var seatbelt := false
var parking_brake := false
var glass_wet := 0.0
var light_flicker := 1.0        # 1 normal, korku olaylarında 0..1
var headlights_dead := 0.0      # korku: farlar tamamen söner
var smoke := 0.0

# --- düğümler ---
var parts := {}
var radio: Node
var fp_cam: Camera3D
var tp_cam: Camera3D
var cam_mode := 0               # 0 sürücü, 1 dış
var look_yaw := 0.0
var look_pitch := -0.08
var look_back := false
var cam_shake := 0.0
var _cam_yaw := 0.0
var _cam_tilt := Quaternion.IDENTITY
var _cam_tilt_ok := false
var _tp_yaw := 0.0
var _tp_ok := false
var head_light_l: SpotLight3D
var head_light_r: SpotLight3D
var interior_omni: OmniLight3D
var tail_glow: SpotLight3D
var dash_light: OmniLight3D
var wheels := []
var mirror_cams := []           # [{cam, marker, vp}]
var tespih: Node3D
var _snd := {}
var _blink_t := 0.0
var _blink_on := false
var _belt_warn_t := 0.0
var _last_speed := 0.0
var _crash_cool := 2.5
var _steer_peak := 0.0
var _rough_t := 0.0
var _smoke_fx: CPUParticles3D
var _fuel_warned := false

func _ready() -> void:
	var spec: Dictionary = GameState.car()
	CarBody.set_model(spec.body)
	mass = float(spec.mass)
	MAX_TORQUE = float(spec.torque)
	FINAL_DRIVE = float(spec.final)
	_car_grip = float(spec.grip)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.12, 0.15)
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = true
	can_sleep = false
	body_entered.connect(_on_body_entered)
	angular_damp = 1.2
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_build_collision()
	parts = CarBuilder.build(self, GameState.paint_color())
	_build_wheels()
	_build_lights()
	_build_cameras()
	_build_audio()
	radio = Node.new()
	radio.set_script(load("res://scripts/car/radio.gd"))
	add_child(radio)
	radio.display_changed.connect(func(t): parts.radio_label.text = t)
	fuel = GameState.fuel
	health = GameState.car_health
	odometer = GameState.odometer_km
	_smoke_fx = CPUParticles3D.new()
	_smoke_fx.amount = 24
	_smoke_fx.lifetime = 1.6
	_smoke_fx.emitting = false
	_smoke_fx.position = Vector3(0, 0.45, 1.9)
	_smoke_fx.direction = Vector3(0, 1, -0.3)
	_smoke_fx.spread = 25
	_smoke_fx.initial_velocity_min = 0.6
	_smoke_fx.initial_velocity_max = 1.4
	_smoke_fx.scale_amount_min = 0.4
	_smoke_fx.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.material = MeshKit.unshaded(Color(0.3, 0.3, 0.3, 0.35))
	_smoke_fx.mesh = sm
	add_child(_smoke_fx)
	_apply_upgrades()
	_update_lights()
	_update_interior_visuals(0.0)

func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	var lf := CarBody.lf()
	var lr := CarBody.lr()
	b.size = Vector3(float(CarBody.M.hw) * 2.0 - 0.02, 0.55, lf + lr - 0.18)
	cs.shape = b
	cs.position = Vector3(0, 0.15, (lf - lr) * 0.5)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(1.4, 0.5, 2.0)
	cs2.shape = b2
	cs2.position = Vector3(0, 0.65, -0.4)
	add_child(cs2)

func _build_wheels() -> void:
	var ra := float(CarBody.M.rear_axle)
	var tx := float(CarBody.M.hw) - 0.14
	var positions := [Vector3(tx, 0.0, 1.3), Vector3(-tx, 0.0, 1.3), Vector3(tx, 0.0, ra), Vector3(-tx, 0.0, ra)]
	for i in 4:
		var w := VehicleWheel3D.new()
		w.position = positions[i]
		w.wheel_radius = WHEEL_RADIUS
		w.wheel_rest_length = 0.16
		w.suspension_travel = 0.18
		w.suspension_max_force = 24000.0
		w.use_as_steering = i < 2
		w.use_as_traction = i < 2      # önden çekiş
		add_child(w)
		CarBuilder.wheel_visual(w, positions[i].x > 0.0)
		wheels.append(w)

func _apply_upgrades() -> void:
	var sl := GameState.suspension_level()
	for w in wheels:
		w.suspension_stiffness = 34.0 + sl * 7.0
		w.damping_compression = 1.9 + sl * 0.35
		w.damping_relaxation = 2.4 + sl * 0.4
	_update_grip(1.0)

func _update_grip(surface_mult: float) -> void:
	var g := 1.3 * GameState.grip_mult() * weather_grip * surface_mult * _car_grip
	for i in wheels.size():
		var w: VehicleWheel3D = wheels[i]
		var rear_hb := 0.45 if (i >= 2 and (hud_handbrake or Input.is_action_pressed("handbrake"))) else 1.0
		w.wheel_friction_slip = g * rear_hb

func _build_lights() -> void:
	head_light_l = SpotLight3D.new()
	head_light_r = SpotLight3D.new()
	for pair in [[head_light_l, 0.55], [head_light_r, -0.55]]:
		var l: SpotLight3D = pair[0]
		l.position = Vector3(pair[1], 0.28, 2.22)
		l.rotation = Vector3(deg_to_rad(-4), PI, 0)
		l.light_color = Color(1.0, 0.93, 0.78)
		l.spot_attenuation = 0.5
		l.light_specular = 0.6
		l.shadow_enabled = false
		l.light_cull_mask = 0xFFFFF ^ 0
		add_child(l)
	interior_omni = OmniLight3D.new()
	interior_omni.position = Vector3(0, 0.85, -0.3)
	interior_omni.omni_range = 2.2
	interior_omni.light_energy = 0.0
	interior_omni.light_color = Color(1, 0.88, 0.7)
	add_child(interior_omni)
	dash_light = OmniLight3D.new()
	dash_light.position = Vector3(0.2, 0.5, 0.25)
	dash_light.omni_range = 1.1
	dash_light.light_color = Color(1.0, 0.75, 0.55)
	dash_light.light_energy = 0.0
	add_child(dash_light)
	tail_glow = SpotLight3D.new()
	tail_glow.position = Vector3(0, 0.3, -2.3)
	tail_glow.spot_range = 6.0
	tail_glow.spot_angle = 70.0
	tail_glow.light_color = Color(1, 0.05, 0.03)
	tail_glow.light_energy = 0.0
	add_child(tail_glow)

func _build_cameras() -> void:
	fp_cam = Camera3D.new()
	fp_cam.position = CarBuilder.EYE
	fp_cam.fov = 66
	fp_cam.near = 0.03
	fp_cam.far = 900
	fp_cam.cull_mask = 0xFFFFF & ~MeshKit.L_SHELL & ~MeshKit.L_MIRROR_ONLY
	fp_cam.top_level = true   # sürücü kamerası gövdenin sarsıntısını süzerek takip eder
	fp_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fp_cam)
	fp_cam.current = true
	tp_cam = Camera3D.new()
	tp_cam.fov = 65
	tp_cam.far = 900
	tp_cam.cull_mask = 0xFFFFF & ~MeshKit.L_MIRROR_ONLY
	tp_cam.top_level = true
	tp_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(tp_cam)
	_setup_mirrors()

func _setup_mirrors() -> void:
	var q := int(GameState.settings.quality)
	var enabled: bool = GameState.settings.mirrors
	var defs := [
		{"glass": parts.rear_mirror_glass, "pos": Vector3(0, 0.86, 0.12), "fov": 32.0, "size": Vector2i(320, 80), "yaw": 0.0},
		{"glass": parts.side_mirror_glass.left, "pos": Vector3(0.95, 0.5, 0.68), "fov": 30.0, "size": Vector2i(160, 96), "yaw": -0.12},
		{"glass": parts.side_mirror_glass.right, "pos": Vector3(-0.95, 0.5, 0.68), "fov": 30.0, "size": Vector2i(160, 96), "yaw": 0.12},
	]
	for i in defs.size():
		var d: Dictionary = defs[i]
		if not enabled or (q == 0 and i > 0):
			continue
		var vp := SubViewport.new()
		var mul := 1.0 if q < 2 else 1.6
		vp.size = Vector2i(int(d.size.x * mul), int(d.size.y * mul))
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.positional_shadow_atlas_size = 0
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = d.fov
		cam.near = 0.05
		cam.far = 400
		cam.cull_mask = 0xFFFFF
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		vp.add_child(cam)
		var marker := Node3D.new()
		marker.position = d.pos
		marker.rotation.y = d.yaw  # +Z ileri; kamera -Z'ye bakar, yani geriye
		add_child(marker)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture()
		m.uv1_scale = Vector3(-1, 1, 1)
		m.uv1_offset = Vector3(1, 0, 0)
		(d.glass as MeshInstance3D).material_override = m
		mirror_cams.append({"cam": cam, "marker": marker, "vp": vp})

func _build_audio() -> void:
	_snd.engine_low = Sfx.make_loop("engine_low", self, "Outside")
	_snd.engine_high = Sfx.make_loop("engine_high", self, "Outside")
	_snd.road = Sfx.make_loop("road_loop", self, "Outside")
	_snd.skid = Sfx.make_loop("skid_loop", self, "Outside")
	_snd.wind = Sfx.make_loop("wind_loop", self, "Outside")
	_snd.rain = Sfx.make_loop("rain_loop", self, "Master")
	_snd.night = Sfx.make_loop("night_ambience", self, "Outside")

# ======================= ETKİLEŞİMLER =======================
func do_action(action: String) -> void:
	match action:
		"headlights":
			lights = (lights + 1) % 3
			if lights < 2:
				high_beam = false
			Sfx.play("click", -6)
			if lights == 2 and GameState.settings.lang == "tr":
				pass
		"high_beam":
			if lights == 2:
				high_beam = not high_beam
			else:
				_flash_high()
			Sfx.play("click", -6)
		"signal_left":
			signal_l = not signal_l
			signal_r = false
			_steer_peak = 0.0
			Sfx.play("click", -8)
		"signal_right":
			signal_r = not signal_r
			signal_l = false
			_steer_peak = 0.0
			Sfx.play("click", -8)
		"signal_cycle":
			if not signal_l and not signal_r:
				do_action("signal_left")
			elif signal_l:
				do_action("signal_right")
			else:
				signal_r = false
				Sfx.play("click", -8)
		"hazard":
			hazard = not hazard
			Sfx.play("click", -4)
		"wipers":
			wipers = (wipers + 1) % 3
			Sfx.play("click", -8)
		"radio":
			radio.toggle()
			Sfx.play("click", -8)
		"radio_next":
			radio.next_station()
			Sfx.play("click", -10)
		"radio_vol":
			radio.cycle_volume()
		"radio_vol_up":
			radio.change_volume(0.1)
		"radio_vol_down":
			radio.change_volume(-0.1)
		"window":
			window_target = 0.0 if window_target > 0.5 else 1.0
			Sfx.play("window_motor", -6)
		"door_lock":
			locked = not locked
			Sfx.play("lock", -2)
		"interior_light":
			interior_light = not interior_light
			Sfx.play("click", -8)
		"seatbelt":
			seatbelt = not seatbelt
			Sfx.play("lock", -8, 1.4)
		"ignition":
			toggle_engine()
		"handbrake":
			parking_brake = not parking_brake
			Sfx.play("click", -4, 0.6)
		"gear_cycle":
			_cycle_drive_mode()
		"gear_dr":
			if absf(fwd_speed) > 1.5:
				emit_signal("message", Lang.t("msg_stop_to_shift"))
			else:
				drive_mode = "R" if drive_mode != "R" else "D"
				gear = -1 if drive_mode == "R" else 1
				Sfx.play("tock", -4)
				emit_signal("message", Lang.t("msg_reverse") if drive_mode == "R" else Lang.t("msg_drive"))
		"gear_up":
			_manual_shift(1)
		"gear_down":
			_manual_shift(-1)
		"horn":
			Sfx.play("horn", -2)
		"camera":
			cam_mode = 1 - cam_mode
			fp_cam.current = cam_mode == 0
			tp_cam.current = cam_mode == 1
		"look_back":
			look_back = not look_back

func _flash_high() -> void:
	high_beam = true
	await get_tree().create_timer(0.35).timeout
	if lights < 2:
		high_beam = false

func _cycle_drive_mode() -> void:
	if absf(fwd_speed) > 2.0:
		emit_signal("message", Lang.t("msg_stop_to_shift"))
		return
	var order := ["D", "N", "R"]
	drive_mode = order[(order.find(drive_mode) + 1) % 3]
	gear = 1 if drive_mode == "D" else (0 if drive_mode == "N" else -1)
	Sfx.play("tock", -4)

func _manual_shift(dir: int) -> void:
	if GameState.settings.auto_gear:
		if dir < 0 and drive_mode == "D" and absf(fwd_speed) < 2.0:
			_cycle_drive_mode()
		return
	if drive_mode != "D":
		return
	gear = clampi(gear + dir, 1, GEARS.size())
	shift_timer = _shift_time()
	Sfx.play("tock", -10)

func _shift_time() -> float:
	return 0.32 - GameState.gearbox_level() * 0.07

func toggle_engine() -> void:
	if engine_on:
		engine_on = false
		Sfx.play("stall", -4, 1.3)
		engine_changed.emit(false)
		return
	if cranking > 0.0:
		return
	if fuel <= 0.05:
		Sfx.play("crank", -2)
		emit_signal("message", Lang.t("msg_no_fuel"))
		return
	cranking = 1.1
	if crank_fail > 0:
		crank_fail -= 1
		Sfx.play("crank", -2)
		await get_tree().create_timer(1.15).timeout
		cranking = 0.0
		emit_signal("message", Lang.t("msg_wont_start"))
		return
	Sfx.play("engine_start", -2)
	await get_tree().create_timer(0.85).timeout
	cranking = 0.0
	engine_on = true
	rpm = 1300.0
	engine_changed.emit(true)

## Korku olayı: motor aniden stop eder; tekrar çalıştırmak için kontak gerekir.
func stall(fail_count := 2) -> void:
	if not engine_on:
		return
	engine_on = false
	crank_fail = fail_count
	Sfx.play("stall", 0)
	engine_changed.emit(false)

# ======================= FİZİK =======================
func _read_inputs(delta: float) -> void:
	var kb_t := Input.get_action_strength("accelerate")
	var kb_b := Input.get_action_strength("brake")
	var kb_s := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	var t := clampf(maxf(kb_t, hud_throttle), 0.0, 1.0)
	var b := clampf(maxf(kb_b, hud_brake), 0.0, 1.0)
	var s := clampf(kb_s + hud_steer, -1.0, 1.0)
	if not input_enabled:
		t = 0.0; b = 0.6; s = 0.0
	throttle = move_toward(throttle, t, delta * 4.0)
	brake_in = move_toward(brake_in, b, delta * 6.0)
	# Gerçekçi direksiyon: girdiye yumuşak eğri (küçük hareket = küçük dönüş),
	# direksiyon simidi belirli bir hızla döner, bırakınca yavaşça merkeze gelir.
	s = signf(s) * pow(absf(s), 1.25)
	# Tuşlarda direksiyon yumuşak döner; eğme/simit zaten analog olduğundan hemen tepki verir.
	var analog: bool = GameState.settings.control != "buttons"
	var turn_rate := (6.0 if analog else 3.2) * GameState.steering_mult()
	var back_rate := 6.0 if analog else 4.5              # merkeze dönüş (bırakınca araç hemen düzelir)
	var r := back_rate if absf(s) < absf(steer_in) or signf(s) != signf(steer_in) else turn_rate
	steer_in = move_toward(steer_in, s, delta * r)

func _physics_process(delta: float) -> void:
	_read_inputs(delta)
	var vel := linear_velocity
	fwd_speed = vel.dot(global_transform.basis.z)
	speed_kmh = absf(fwd_speed) * 3.6
	# --- yüzey ve tutuş ---
	var surface := 1.0
	var off := false
	if road and road.has_method("surface_info"):
		var info: Dictionary = road.surface_info(global_position)
		surface = info.grip
		off = info.offroad
		if info.rough > 0.0 and speed_kmh > 15.0:
			_rough_t -= delta
			if _rough_t <= 0.0:
				_rough_t = randf_range(0.15, 0.6) / info.rough
				apply_impulse(Vector3(randf_range(-1, 1) * 5.0, randf_range(15.0, 40.0) * info.rough, 0), Vector3(randf_range(-0.7, 0.7), -0.3, randf_range(-1.5, 1.5)))
				cam_shake = maxf(cam_shake, 0.08 * info.rough)
	_update_grip(surface)
	# --- direksiyon (hıza duyarlı) ---
	# hız arttıkça tekerlek açısı azalır: 0 km/s 0.55, 50 km/s ~0.24, 100 km/s ~0.15 rad (virajları dönebilecek kadar)
	var max_steer := 0.55 / (1.0 + speed_kmh / 38.0)
	steering = -steer_in * max_steer
	if absf(steer_in) > absf(_steer_peak):
		_steer_peak = steer_in
	if (signal_l or signal_r) and absf(_steer_peak) > 0.35 and absf(steer_in) < 0.08:
		signal_l = false; signal_r = false; _steer_peak = 0.0  # sinyal otomatik kapanır
	# --- motor ve şanzıman ---
	if shift_timer > 0.0:
		shift_timer -= delta
	var wheel_rpm := absf(fwd_speed) / WHEEL_RADIUS * 60.0 / TAU
	var ratio := 0.0
	if gear > 0:
		ratio = GEARS[gear - 1] * FINAL_DRIVE
	elif gear < 0:
		ratio = REVERSE * FINAL_DRIVE
	var target_rpm := IDLE_RPM
	if engine_on:
		if gear == 0 or parking_brake and speed_kmh < 1.0 and false:
			target_rpm = IDLE_RPM + throttle * 5200.0
		else:
			var coupled := wheel_rpm * ratio
			var slip_rpm := IDLE_RPM + throttle * 2400.0
			target_rpm = maxf(coupled, slip_rpm if coupled < slip_rpm and gear <= 1 else IDLE_RPM)
			target_rpm = maxf(target_rpm, coupled)
		target_rpm = minf(target_rpm, REDLINE + 150.0)
	else:
		target_rpm = 0.0 if cranking <= 0.0 else 280.0
	rpm = lerpf(rpm, target_rpm, clampf(delta * 9.0, 0.0, 1.0))
	if engine_on and GameState.settings.auto_gear and drive_mode == "D" and shift_timer <= 0.0:
		var up_at := 5600.0 if throttle > 0.85 else 2600.0 + throttle * 2600.0
		if rpm > up_at and gear < GEARS.size() and wheel_rpm * GEARS[gear] * FINAL_DRIVE > 1500.0:
			gear += 1
			shift_timer = _shift_time()
		elif gear > 1 and wheel_rpm * ratio < 1500.0 + throttle * 900.0:
			gear -= 1
			shift_timer = _shift_time() * 0.7
	# --- tork ---
	var force := 0.0
	if engine_on and gear != 0 and shift_timer <= 0.0 and fuel > 0.0:
		var tq := _torque_at(rpm) * throttle
		if rpm >= REDLINE:
			tq = 0.0
		force = tq * ratio * 0.86 / WHEEL_RADIUS * 0.5  # Godot her çekiş tekerine tam kuvvet uygular (2 teker)
		if gear < 0:
			force = -force
	# motor freni
	if engine_on and gear > 0 and throttle < 0.05 and fwd_speed > 1.0:
		force -= 0.011 * rpm * ratio / FINAL_DRIVE
	if parking_brake:
		force *= 0.15
	engine_force = force
	# --- fren ---
	var bforce := brake_in * 75.0 * GameState.brake_mult()
	if parking_brake:
		bforce = maxf(bforce, 18.0)
	if not engine_on and speed_kmh < 0.5 and gear != 0:
		bforce = maxf(bforce, 4.0)
	# otomatikte fren pedalı durunca geri vitese geçmez; sadece durur
	brake = bforce
	var hand := hud_handbrake or Input.is_action_pressed("handbrake")
	for i in range(2, 4):
		(wheels[i] as VehicleWheel3D).brake = bforce + (40.0 if hand else 0.0)
	if throttle < 0.02 and brake_in < 0.02 and engine_on and gear != 0 and speed_kmh < 6.0:
		engine_force += (330.0 if gear > 0 else -330.0) * (1.0 - speed_kmh / 6.0)  # rölantide sürünme
	# --- aerodinamik sürükleme ve yuvarlanma direnci ---
	var sp := vel.length()
	if sp > 0.5:
		apply_central_force(-vel.normalized() * (0.42 * sp * sp + 170.0 * (1.6 if off else 1.0)))
	# --- yakıt ---
	if engine_on:
		var lps := (0.0004 + 0.0000021 * rpm * (0.25 + throttle)) * 1.9
		fuel = maxf(0.0, fuel - lps * delta)
		if fuel < 4.0 and not _fuel_warned:
			_fuel_warned = true
			emit_signal("message", Lang.t("msg_low_fuel"))
		if fuel <= 0.0:
			engine_on = false
			Sfx.play("stall", -2)
			engine_changed.emit(false)
			fuel_empty.emit()
	# --- motor sıcaklığı ---
	var temp_target := 22.0
	if engine_on:
		temp_target = 88.0 + maxf(0.0, rpm - 4500.0) * 0.012 + (100.0 - health) * 0.25
	engine_temp = move_toward(engine_temp, temp_target, delta * (1.6 if engine_on else 0.4))
	if engine_temp > 125.0 and engine_on:
		stall(0)
		emit_signal("message", Lang.t("msg_overheat"))
	# --- kilometre ---
	var dist := absf(fwd_speed) * delta / 1000.0
	odometer += dist
	trip += dist
	GameState.stats.km_total += dist
	_crash_cool = maxf(0.0, _crash_cool - delta)
	_last_speed = speed_kmh

func _torque_at(r: float) -> float:
	# eski benzinli motor tork eğrisi + turbo (yüksek devirde)
	var curve := [[0.0, 0.0], [800.0, 0.55], [1500.0, 0.72], [2500.0, 0.9], [3500.0, 1.0], [4500.0, 0.97], [5500.0, 0.86], [6400.0, 0.7]]
	var k := 0.0
	for i in range(curve.size() - 1):
		if r >= curve[i][0] and r <= curve[i + 1][0]:
			var f: float = (r - curve[i][0]) / (curve[i + 1][0] - curve[i][0])
			k = lerpf(curve[i][1], curve[i + 1][1], f)
			break
	var turbo := GameState.turbo_mult() * smoothstep(2400.0, 3600.0, r)
	return MAX_TORQUE * k * (GameState.torque_mult() + turbo)

func _on_body_entered(body: Node) -> void:
	if _crash_cool > 0.0:
		return
	var rel := linear_velocity
	if body is RigidBody3D:
		rel -= (body as RigidBody3D).linear_velocity
	elif body.has_method("get_velocity_vec"):
		rel -= body.get_velocity_vec()
	var strength := rel.length() * 3.6
	if strength < 8.0:
		return
	_crash_cool = 0.8
	var dmg := strength * 0.35 * (1.0 if seatbelt else 1.6)
	health = maxf(0.0, health - dmg)
	cam_shake = clampf(strength / 40.0, 0.3, 1.2)
	if strength < 22.0:
		Sfx.play("crash_light", clampf(-12.0 + strength * 0.25, -12.0, -2.0), randf_range(0.9, 1.1))
	else:
		Sfx.play("crash", clampf(-8.0 + strength * 0.15, -8.0, 3.0), randf_range(0.92, 1.06))
	GameState.stats.crashes += 1
	crashed.emit(strength, body)

# ======================= GÖRSEL / SES GÜNCELLEME =======================
func _process(delta: float) -> void:
	_blink_t += delta
	if _blink_t > 0.4:
		_blink_t = 0.0
		_blink_on = not _blink_on
		if (signal_l or signal_r or hazard) and battery_ok():
			Sfx.play("tick" if _blink_on else "tock", -14)
	window_open = move_toward(window_open, window_target, delta * 0.5)
	Sfx.set_window_open(window_open)
	power_cut = maxf(0.0, power_cut - delta)
	headlights_dead = maxf(0.0, headlights_dead - delta)
	radio.set_powered(battery_ok())
	_update_lights()
	_update_interior_visuals(delta)
	_update_audio(delta)
	_update_cameras(delta)
	_update_mirrors()
	# yağmur camda birikir, silecek temizler
	var wiper_speed: float = [0.0, 1.3, 2.6][wipers]
	if wipers > 0 and battery_ok():
		var prev := wiper_phase
		wiper_phase += delta * wiper_speed
		if int(prev * 2.0) != int(wiper_phase * 2.0):
			glass_wet = glass_wet * 0.15
			Sfx.play("wiper", -13, randf_range(0.96, 1.04))
	else:
		wiper_phase = 0.0 if fmod(wiper_phase, 1.0) < 0.05 else wiper_phase + delta * 1.3
	glass_wet = clampf(glass_wet + weather_rain * delta * (0.18 + speed_kmh * 0.002), 0.0, 1.0)
	if weather_rain <= 0.0:
		glass_wet = maxf(0.0, glass_wet - delta * 0.03)
	var wm: ShaderMaterial = parts.windshield_mat
	wm.set_shader_parameter("wet", glass_wet)
	wm.set_shader_parameter("raining", weather_rain)
	wm.set_shader_parameter("speed", speed_kmh)
	smoke = clampf((60.0 - health) / 60.0, 0.0, 1.0)
	_smoke_fx.emitting = smoke > 0.05 and engine_on
	_smoke_fx.amount = 24

func battery_ok() -> bool:
	return power_cut <= 0.0

func _update_lights() -> void:
	var on := battery_ok() and headlights_dead <= 0.0
	var f := light_flicker
	var low := lights == 2 and on
	var hi := high_beam and on and (lights == 2 or high_beam)
	for l in [head_light_l, head_light_r]:
		l.visible = low or hi
		if hi:
			l.spot_range = 140.0
			l.spot_angle = 26.0
			l.light_energy = 16.0 * f
		else:
			l.spot_range = 70.0
			l.spot_angle = 36.0
			l.light_energy = 9.0 * f
		l.rotation.x = deg_to_rad(-1.0 if hi else -5.0)
	for m in parts.headlight_meshes:
		(m.material_override as StandardMaterial3D).emission_energy_multiplier = (3.0 if (low or hi) else (0.6 if lights == 1 and on else 0.0)) * f
	var tail := 0.0
	if lights >= 1 and battery_ok():
		tail = 1.2
	if brake_in > 0.1 and battery_ok():
		tail = 4.0
	parts.tail_mat.emission_energy_multiplier = tail
	tail_glow.light_energy = tail * 0.35
	parts.reverse_mat.emission_energy_multiplier = 3.0 if gear < 0 and battery_ok() else 0.0
	var sig_on := _blink_on and battery_ok()
	parts.signal_mats.left.emission_energy_multiplier = 4.0 if sig_on and (signal_l or hazard) else 0.0
	parts.signal_mats.right.emission_energy_multiplier = 4.0 if sig_on and (signal_r or hazard) else 0.0
	var il := interior_light and battery_ok()
	parts.dome_mat.emission_energy_multiplier = 2.0 if il else 0.0
	interior_omni.light_energy = (0.9 if il else 0.0) * f
	dash_light.light_energy = (0.14 if lights >= 1 and battery_ok() else 0.0) * f

func _update_interior_visuals(delta: float) -> void:
	# direksiyon simidi gerçek direksiyon açısıyla döner (yaklaşık 14:1 oran)
	(parts.steering_wheel as Node3D).rotation.y = -steering * 7.5
	(parts.stalk_left as Node3D).rotation.z = 0.12 if signal_l else (-0.12 if signal_r else 0.0)
	(parts.stalk_left as Node3D).rotation.x = -0.1 if high_beam else 0.0
	(parts.stalk_right as Node3D).rotation.z = -0.06 * wipers
	(parts.light_knob as Node3D).rotation.y = lights * 0.6
	(parts.highbeam_btn as Node3D).position.z = 0.45 + (0.008 if high_beam else 0.0)
	(parts.hazard_btn as Node3D).position.z = 0.445 + (0.008 if hazard else 0.0)
	(parts.ignition_key as Node3D).rotation.z = (0.9 if engine_on else 0.0) + (0.5 if cranking > 0.0 else 0.0)
	(parts.lock_pin as Node3D).position.y = 0.41 if locked else 0.43
	(parts.driver_window as Node3D).position.y = -window_open * 0.5
	(parts.belt_strap as Node3D).visible = seatbelt
	(parts.handbrake as Node3D).rotation.x = -0.45 if (parking_brake or hud_handbrake) else 0.0
	var gl: Node3D = parts.gear_lever
	var gz := 0.0
	match drive_mode:
		"R": gz = 0.07
		"N": gz = 0.0
		"D": gz = -0.07
	gl.position.z = lerpf(gl.position.z, 0.1 + gz, clampf(delta * 12.0, 0, 1))
	(parts.pedal_gas as Node3D).rotation.x = -0.4 + throttle * 0.35
	(parts.pedal_brake as Node3D).rotation.x = -0.3 + brake_in * 0.35
	# sürücünün kolları: dirsek sabit, bilek direksiyondaki eli takip eder
	for a in parts.arms:
		var hp: Vector3 = to_local((a.hand as Node3D).global_position)
		var el: Vector3 = a.elbow
		var wr: Vector3 = el.lerp(hp, 0.78)
		_orient(a.arm, el, wr)
		_orient(a.wrist, wr, hp)
	# silecek kolları
	var wang := 0.0
	if wiper_phase > 0.0:
		var p := fmod(wiper_phase, 1.0)
		wang = sin(p * PI) * deg_to_rad(105)
	for a in parts.wipers:
		(a as Node3D).rotation.z = -wang
	# gösterge paneli
	var cl = parts.cluster
	cl.speed = speed_kmh
	cl.rpm = rpm
	cl.fuel = fuel / GameState.TANK_CAPACITY
	cl.temp = engine_temp
	cl.odo = odometer
	cl.trip = trip
	cl.gear = ("D%d" % gear if GameState.settings.auto_gear else str(gear)) if drive_mode == "D" else drive_mode
	cl.power = battery_ok()
	cl.backlight = lights >= 1
	cl.flicker = light_flicker
	cl.ind.left = signal_l or hazard
	cl.ind.right = signal_r or hazard
	cl.ind.high = high_beam
	cl.ind.low = lights == 2
	cl.ind.belt = not seatbelt
	cl.ind.hand = parking_brake
	cl.ind.oil = not engine_on
	cl.ind.battery = not engine_on
	cl.ind.engine = health < 40.0
	cl.ind.door = not locked and false
	cl.ind.fuel = fuel < 4.0
	cl.ind.temp = engine_temp > 112.0
	# kemer uyarısı
	if not seatbelt and speed_kmh > 15.0 and engine_on:
		_belt_warn_t -= delta
		if _belt_warn_t <= 0.0:
			_belt_warn_t = 3.0
			Sfx.play("chime", -10)

func _orient(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var up := b - a
	var l := up.length()
	if l < 0.001:
		return
	up /= l
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var fwd := side.cross(up).normalized()
	node.transform = Transform3D(Basis(side, up * l, fwd), (a + b) * 0.5)

func _update_audio(_delta: float) -> void:
	var on := engine_on or cranking > 0.0
	var r := maxf(rpm, 1.0)
	var e_low: AudioStreamPlayer = _snd.engine_low
	var e_high: AudioStreamPlayer = _snd.engine_high
	var blend := smoothstep(1800.0, 4200.0, r)
	e_low.pitch_scale = clampf(pow(r / 1000.0, 0.85), 0.5, 3.0)
	e_high.pitch_scale = clampf(pow(r / 3500.0, 0.85), 0.5, 1.8)
	var load := 0.6 + throttle * 0.4
	var exh: float = GameState.upgrades.exhaust * 1.5
	e_low.volume_db = (linear_to_db(maxf(0.001, (1.0 - blend) * load)) - 9.0 + exh) if on and rpm > 100.0 else -80.0
	e_high.volume_db = (linear_to_db(maxf(0.001, blend * load)) - 13.0 + exh) if on and rpm > 100.0 else -80.0
	var sp := speed_kmh
	(_snd.road as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, clampf(sp / 110.0, 0.0, 1.0))) - 12.0
	(_snd.road as AudioStreamPlayer).pitch_scale = clampf(0.7 + sp / 150.0, 0.5, 1.8)
	(_snd.wind as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, clampf((sp - 40.0) / 120.0, 0.0, 1.0))) - 14.0 + window_open * 9.0
	var slip := 0.0
	for w in wheels:
		var vw: VehicleWheel3D = w
		if vw.is_in_contact():
			slip = maxf(slip, 1.0 - vw.get_skidinfo())
	(_snd.skid as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, clampf((slip - 0.35) * 1.4, 0.0, 1.0))) - 10.0 if sp > 15.0 else -80.0
	(_snd.rain as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, weather_rain)) - 8.0 + window_open * 4.0
	(_snd.night as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.001, night_amb * (1.0 - weather_rain))) - 16.0 + window_open * 8.0

func _update_cameras(delta: float) -> void:
	cam_shake = maxf(0.0, cam_shake - delta * 1.5)
	var shake_on: bool = GameState.settings.camera_shake
	var road_vib := 0.0
	if shake_on:
		road_vib = 0.0
	var target_yaw := look_yaw
	if look_back:
		target_yaw = deg_to_rad(-150.0)
	_cam_yaw = lerp_angle(_cam_yaw, target_yaw, clampf(delta * 7.0, 0.0, 1.0))
	var sh := cam_shake if shake_on else 0.0
	var wob := sin(Time.get_ticks_msec() * 0.017) * sh  # yumuşak sallantı (rastgele titreme yok)
	# Aracın ekranda çizilen (ara kareleri hesaplanmış) konumu: 120 Hz ekranlarda titreme olmaz
	var xf := get_global_transform_interpolated()
	var fwd := xf.basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length() < 0.01:
		flat = Vector3.BACK
	var level := Basis.looking_at(-flat.normalized(), Vector3.UP)  # gövdenin yatay hali
	# Gövdenin yalpalaması/ön-arka sallanması kameraya sadece %30 geçer (insan başı gibi dengeler)
	var body_q := xf.basis.orthonormalized().get_rotation_quaternion()
	var lvl_q := level.get_rotation_quaternion()
	var tilt_q := lvl_q.slerp(body_q, 0.3)
	_cam_tilt = _cam_tilt.slerp(tilt_q, clampf(delta * 6.0, 0.0, 1.0)) if _cam_tilt_ok else tilt_q
	_cam_tilt_ok = true
	# yön (sağ-sol) hemen takip edilir, sadece eğim süzülür
	var yaw_fix := Quaternion(Vector3.UP, Basis(_cam_tilt).get_euler().y)
	var keep := Quaternion(Vector3.UP, Basis(tilt_q).get_euler().y)
	var cam_q := keep * yaw_fix.inverse() * _cam_tilt
	var look := Basis(Vector3.UP, _cam_yaw + PI) * Basis(Vector3.RIGHT, look_pitch + wob * 0.02)
	var eye := CarBuilder.EYE + Vector3(-0.08 if look_back else 0.0, 0.0, 0.0)
	fp_cam.global_transform = Transform3D(Basis(cam_q) * look, xf * eye)
	# üçüncü şahıs takip kamerası: araca sabit mesafede kilitli (hızlanınca geride kalmaz),
	# sadece yön değişimi yumuşatılır
	var car_yaw := atan2(flat.x, flat.z)
	_tp_yaw = lerp_angle(_tp_yaw, car_yaw, clampf(delta * 8.0, 0.0, 1.0)) if _tp_ok else car_yaw
	_tp_ok = true
	var dir := Vector3(sin(_tp_yaw), 0.0, cos(_tp_yaw))
	tp_cam.global_position = xf.origin - dir * 4.5 + Vector3.UP * 1.75
	tp_cam.look_at(xf.origin + Vector3.UP * 0.9 + dir * 3.0)

func _update_mirrors() -> void:
	for m in mirror_cams:
		(m.cam as Camera3D).global_transform = (m.marker as Node3D).get_global_transform_interpolated()

func active_camera() -> Camera3D:
	return fp_cam if cam_mode == 0 else tp_cam

func is_looking_back() -> bool:
	return cam_mode == 0 and (look_back or absf(wrapf(look_yaw, -PI, PI)) > deg_to_rad(110))

func save_state() -> void:
	GameState.fuel = fuel
	GameState.car_health = health
	GameState.odometer_km = odometer
