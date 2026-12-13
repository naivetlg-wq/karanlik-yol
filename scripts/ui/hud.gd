class_name Hud
extends CanvasLayer
## Mobil + PC arayüzü: 3 direksiyon kontrol yöntemi (telefonu eğme, sanal direksiyon, sağ/sol tuşları),
## gaz/fren pedalları, el freni, far, uzun far, sinyaller, radyo, kamera, etkileşim; bilgi göstergeleri,
## altyazı, diyalog/seçim paneli, benzinlik menüsü, duraklat menüsü ve korku efektleri.

signal choice_made(id: String)
signal dialogue_closed
signal request(what: String)

var car: PlayerCar
var root: Control
var buttons: Array = []
var btn := {}
var wheel_ui: SteeringWheelUI
var tilt_box: Control
var _touch_map := {}        # touch index -> TouchButton / "wheel" / {look}
var modal := false
var _vig: ColorRect
var _vig_mat: ShaderMaterial
var _flash := 0.0
var _fade := 0.0
var _fade_target := 0.0
var lbl_speed: Label
var lbl_money: Label
var lbl_obj: Label
var lbl_dist: Label
var lbl_msg: Label
var lbl_sub: Label
var lbl_race: Label
var race_offer_open := false
var fear_bar: ProgressBar
var fuel_bar: ProgressBar
var health_bar: ProgressBar
var _msg_t := 0.0
var _sub_t := 0.0
var dlg: PanelContainer
var dlg_name: Label
var dlg_text: Label
var dlg_choices: VBoxContainer
var dlg_next: Button
var _dlg_queue: Array = []
var _dlg_choices_pending: Array = []
var panel_station: PanelContainer
var panel_pause: PanelContainer
var panel_end: PanelContainer
var interact_btn: TouchButton
var interact_action := ""
var tilt_value := 0.0
var _tilt_ready := false
var _dir_test := 0.0
var _pops: Array = []
var fear := 0.0
var destination_z := 0.0
var show_objective := true

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_vig = ColorRect.new()
	_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = load("res://shaders/vignette.gdshader")
	_vig.material = _vig_mat
	root.add_child(_vig)
	_build_controls()
	_build_info()
	_build_dialogue()
	_build_station()
	_build_pause()
	_build_end()
	get_viewport().size_changed.connect(_layout)
	GameState.settings_changed.connect(_apply_control_mode)
	_layout()
	_apply_control_mode()

# ---------------- YAPI ----------------
func _tb(action: String, label: String, hold := false, sub := "") -> TouchButton:
	var b := TouchButton.new()
	b.action = action
	b.label = label
	b.sub = sub
	b.hold = hold
	root.add_child(b)
	buttons.append(b)
	btn[action] = b
	return b

func _build_controls() -> void:
	var g := _tb("accelerate", Lang.t("hud_gas"), true)
	g.shape = "pedal"
	g.font_size = 20
	var b := _tb("brake", Lang.t("hud_brake"), true)
	b.shape = "pedal"
	b.font_size = 20
	_tb("handbrake", Lang.t("hud_handbrake"), true)
	var gb := _tb("gear_dr", Lang.t("hud_gear"))
	gb.font_size = 20
	_tb("steer_left", "◀", true).font_size = 46
	_tb("steer_right", "▶", true).font_size = 46
	for a in [["headlights", "FAR"], ["high_beam", "UZUN"], ["signal_left", "◀"], ["hazard", "▲"], ["signal_right", "▶"],
			["wipers", "SİLECEK"], ["radio", "RADYO"], ["radio_next", "KANAL"], ["camera", "KAMERA"], ["look_back", "ARKA"],
			["horn", "KORNA"], ["ignition", "MOTOR"], ["seatbelt", "KEMER"], ["door_lock", "KİLİT"], ["window", "CAM"], ["pause", "II"]]:
		var tb := _tb(a[0], Lang.t("hud_" + a[0]) if Lang.has("hud_" + a[0]) else a[1])
		tb.font_size = 13
		if a[0] in ["signal_left", "signal_right", "hazard", "pause"]:
			tb.font_size = 22
	interact_btn = _tb("interact", Lang.t("hud_interact"))
	interact_btn.font_size = 17
	interact_btn.base_color = Color(0.6, 0.35, 0.05, 0.75)
	interact_btn.visible = false
	wheel_ui = SteeringWheelUI.new()
	root.add_child(wheel_ui)
	tilt_box = Control.new()
	tilt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tilt_box.draw.connect(_draw_tilt)
	root.add_child(tilt_box)
	var cal := _tb("calibrate", Lang.t("hud_calibrate"))
	cal.font_size = 12
	# yarış teklifi düğmeleri (sürüşü durdurmadan cevap verilir)
	for a in [["race_yes", Lang.t("btn_race_yes"), Color(0.1, 0.45, 0.1, 0.85)], ["race_no", Lang.t("btn_race_no"), Color(0.45, 0.08, 0.06, 0.85)]]:
		var rb := _tb(a[0], a[1])
		rb.font_size = 24
		rb.base_color = a[2]
		rb.visible = false
	lbl_race = _label(22, Color(1.0, 0.75, 0.2))
	lbl_race.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(fs: int, col := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l

func _bar(col: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 100
	p.custom_minimum_size = Vector2(150, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(4)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	return p

func _build_info() -> void:
	lbl_speed = _label(40)
	lbl_money = _label(20, Color(1.0, 0.85, 0.35))
	lbl_obj = _label(17, Color(0.9, 0.9, 0.85))
	lbl_dist = _label(17, Color(0.75, 0.85, 1.0))
	lbl_msg = _label(24, Color(1.0, 0.9, 0.6))
	lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub = _label(22, Color(1, 1, 1))
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fear_bar = _bar(Color(0.75, 0.05, 0.05))
	fuel_bar = _bar(Color(0.95, 0.65, 0.1))
	health_bar = _bar(Color(0.3, 0.8, 0.3))
	for pair in [[fear_bar, "hud_fear"], [fuel_bar, "hud_fuel"], [health_bar, "hud_health"]]:
		var l := _label(12, Color(0.85, 0.85, 0.85))
		l.text = Lang.t(pair[1])
		pair[0].set_meta("label", l)

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.04, 0.92)
	sb.border_color = Color(0.5, 0.1, 0.08, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	root.add_child(p)
	return p

func _button(parent: Node, text: String, cb: Callable, fs := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.custom_minimum_size = Vector2(0, 58)
	b.pressed.connect(func():
		Sfx.play("click", -8)
		cb.call()
	)
	parent.add_child(b)
	return b

func _build_dialogue() -> void:
	dlg = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dlg.add_child(v)
	dlg_name = Label.new()
	dlg_name.add_theme_font_size_override("font_size", 20)
	dlg_name.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
	v.add_child(dlg_name)
	dlg_text = Label.new()
	dlg_text.add_theme_font_size_override("font_size", 22)
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text.custom_minimum_size = Vector2(700, 0)
	v.add_child(dlg_text)
	dlg_choices = VBoxContainer.new()
	dlg_choices.add_theme_constant_override("separation", 8)
	v.add_child(dlg_choices)
	dlg_next = _button(v, Lang.t("dlg_next"), _dlg_advance, 20)

func _build_station() -> void:
	panel_station = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel_station.add_child(v)
	var t := Label.new()
	t.name = "Title"
	t.add_theme_font_size_override("font_size", 26)
	v.add_child(t)
	var info := Label.new()
	info.name = "Info"
	info.add_theme_font_size_override("font_size", 18)
	v.add_child(info)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	_button(h, Lang.t("st_fill"), func(): request.emit("fuel_fill"), 18)
	_button(h, Lang.t("st_5l"), func(): request.emit("fuel_5"), 18)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 8)
	v.add_child(h2)
	_button(h2, Lang.t("st_coffee"), func(): request.emit("coffee"), 18)
	_button(h2, Lang.t("st_food"), func(): request.emit("food"), 18)
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.custom_minimum_size = Vector2(500, 20)
	bar.show_percentage = false
	bar.visible = false
	v.add_child(bar)
	_button(v, Lang.t("st_leave"), func(): request.emit("station_close"), 20)

func _build_pause() -> void:
	panel_pause = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(520, 0)
	panel_pause.add_child(v)
	var t := Label.new()
	t.text = Lang.t("pause_title")
	t.add_theme_font_size_override("font_size", 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_button(v, Lang.t("pause_resume"), func(): request.emit("resume"))
	var ctl := OptionButton.new()
	ctl.add_theme_font_size_override("font_size", 20)
	ctl.custom_minimum_size = Vector2(0, 54)
	for k in ["tilt", "wheel", "buttons"]:
		ctl.add_item(Lang.t("ctl_" + k))
	ctl.selected = ["tilt", "wheel", "buttons"].find(GameState.settings.control)
	ctl.item_selected.connect(func(i): GameState.set_setting("control", ["tilt", "wheel", "buttons"][i]))
	v.add_child(ctl)
	var sl_row := HBoxContainer.new()
	v.add_child(sl_row)
	var sl_l := Label.new()
	sl_l.text = Lang.t("set_tilt_sens")
	sl_l.add_theme_font_size_override("font_size", 18)
	sl_row.add_child(sl_l)
	var sl := HSlider.new()
	sl.min_value = 0.4
	sl.max_value = 2.5
	sl.step = 0.05
	sl.value = GameState.settings.tilt_sens
	sl.custom_minimum_size = Vector2(260, 40)
	sl.value_changed.connect(func(x): GameState.set_setting("tilt_sens", x))
	sl_row.add_child(sl)
	_button(v, Lang.t("hud_calibrate"), func(): calibrate_tilt())
	_button(v, Lang.t("pause_restart"), func(): request.emit("restart"))
	_button(v, Lang.t("pause_menu"), func(): request.emit("main_menu"))

func _build_end() -> void:
	panel_end = _panel()
	var v := VBoxContainer.new()
	v.name = "V"
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(760, 0)
	panel_end.add_child(v)
	var t := Label.new()
	t.name = "Title"
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(1, 0.35, 0.25))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := Label.new()
	b.name = "Body"
	b.add_theme_font_size_override("font_size", 20)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var h := HBoxContainer.new()
	h.name = "Buttons"
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)

# ---------------- YERLEŞİM ----------------
func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var m := 18.0
	var pedal_w := 124.0
	btn.accelerate.position = Vector2(s.x - pedal_w - m, s.y - 250 - m)
	btn.accelerate.size = Vector2(pedal_w, 250)
	btn.brake.position = Vector2(s.x - pedal_w * 2 - m * 2, s.y - 180 - m)
	btn.brake.size = Vector2(pedal_w, 180)
	btn.handbrake.position = Vector2(s.x - pedal_w * 2 - m * 2, s.y - 180 - m - 78)
	btn.handbrake.size = Vector2(pedal_w, 66)
	btn.gear_dr.position = Vector2(s.x - pedal_w - m, s.y - 250 - m - 78)
	btn.gear_dr.size = Vector2(pedal_w, 66)
	interact_btn.position = Vector2(s.x - pedal_w * 2 - m * 2, s.y - 250 - m - 160)
	interact_btn.size = Vector2(pedal_w * 2 + m, 70)
	btn.steer_left.position = Vector2(m, s.y - 160 - m)
	btn.steer_left.size = Vector2(150, 160)
	btn.steer_right.position = Vector2(m + 165, s.y - 160 - m)
	btn.steer_right.size = Vector2(150, 160)
	wheel_ui.position = Vector2(m, s.y - 280 - m)
	wheel_ui.size = Vector2(280, 280)
	tilt_box.position = Vector2(m, s.y - 90 - m)
	tilt_box.size = Vector2(240, 90)
	btn.calibrate.position = Vector2(m + 250, s.y - 60 - m)
	btn.calibrate.size = Vector2(110, 52)
	var top := ["headlights", "high_beam", "signal_left", "hazard", "signal_right", "wipers", "radio", "radio_next",
		"camera", "look_back", "horn", "ignition", "seatbelt", "door_lock", "window"]
	var bw := minf(78.0, (s.x - 2 * m - 70.0) / top.size() - 5.0)
	var x := s.x * 0.5 - (top.size() * (bw + 5.0)) * 0.5
	for k in top:
		btn[k].position = Vector2(x, m * 0.5)
		btn[k].size = Vector2(bw, 52)
		x += bw + 5.0
	btn.pause.position = Vector2(s.x - 62 - m * 0.5, m * 0.5)
	btn.pause.size = Vector2(62, 52)
	lbl_speed.position = Vector2(s.x - 250, 140)
	lbl_money.position = Vector2(m, 74)
	lbl_dist.position = Vector2(m, 100)
	lbl_obj.position = Vector2(m, 124)
	lbl_obj.size = Vector2(s.x * 0.45, 60)
	lbl_obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var by := 74.0
	for p in [health_bar, fuel_bar, fear_bar]:
		var l: Label = p.get_meta("label")
		l.position = Vector2(s.x - 330, by - 3)
		p.position = Vector2(s.x - 240, by + 2)
		p.size = Vector2(200, 10)
		by += 20.0
	btn.race_yes.position = Vector2(s.x * 0.5 - 190, s.y * 0.36)
	btn.race_yes.size = Vector2(180, 70)
	btn.race_no.position = Vector2(s.x * 0.5 + 10, s.y * 0.36)
	btn.race_no.size = Vector2(180, 70)
	lbl_race.position = Vector2(0, 66)
	lbl_race.size = Vector2(s.x, 30)
	lbl_msg.position = Vector2(0, s.y * 0.24)
	lbl_msg.size = Vector2(s.x, 40)
	lbl_sub.position = Vector2(s.x * 0.15, s.y - 120)
	lbl_sub.size = Vector2(s.x * 0.5, 80)
	for p in [dlg, panel_station, panel_pause, panel_end]:
		p.reset_size()
		p.position = (s - p.size) * 0.5
	dlg.position.y = s.y - dlg.size.y - 20

func _apply_control_mode() -> void:
	var mode: String = GameState.settings.control
	btn.steer_left.visible = mode == "buttons"
	btn.steer_right.visible = mode == "buttons"
	wheel_ui.visible = mode == "wheel"
	tilt_box.visible = mode == "tilt"
	btn.calibrate.visible = mode == "tilt"

func show_race_offer(v: bool) -> void:
	race_offer_open = v
	btn.race_yes.visible = v
	btn.race_no.visible = v

func set_driving_visible(v: bool) -> void:
	for b in buttons:
		if b != interact_btn and not (b.action in ["race_yes", "race_no"]):
			b.visible = v
	btn.race_yes.visible = v and race_offer_open
	btn.race_no.visible = v and race_offer_open
	if v:
		_apply_control_mode()
	wheel_ui.visible = v and GameState.settings.control == "wheel"
	tilt_box.visible = v and GameState.settings.control == "tilt"

# ---------------- GİRİŞ ----------------
func _hit(pos: Vector2):
	if wheel_ui.visible and Rect2(wheel_ui.position, wheel_ui.size).has_point(pos) and pos.distance_to(wheel_ui.position + wheel_ui.size * 0.5) < wheel_ui.size.x * 0.5:
		return "wheel"
	for i in range(buttons.size() - 1, -1, -1):
		var b: TouchButton = buttons[i]
		if b.visible and Rect2(b.position, b.size).has_point(pos):
			return b
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		event = root.make_input_local(event)  # ekran ölçeklemesini (stretch) hesaba kat
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if modal:
				return
			var h = _hit(e.position)
			if h is String:
				_touch_map[e.index] = "wheel"
				wheel_ui.begin(e.position - wheel_ui.position)
			elif h is TouchButton:
				_touch_map[e.index] = h
				h.press()
				_on_button_down(h)
			else:
				_touch_map[e.index] = {"start": e.position, "last": e.position, "t": Time.get_ticks_msec(), "moved": 0.0}
		else:
			if not _touch_map.has(e.index):
				return
			var h = _touch_map[e.index]
			_touch_map.erase(e.index)
			if h is String:
				wheel_ui.end()
			elif h is TouchButton:
				h.release()
				_on_button_up(h)
			elif h is Dictionary:
				if h.moved < 18.0 and Time.get_ticks_msec() - h.t < 450:
					_tap_world(e.position)
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if not _touch_map.has(e.index):
			return
		var h = _touch_map[e.index]
		if h is String:
			wheel_ui.drag(e.position - wheel_ui.position)
		elif h is Dictionary and car:
			h.moved += e.relative.length()
			if car.cam_mode == 0:
				car.look_yaw = clampf(car.look_yaw - e.relative.x * 0.005, -2.0, 2.0)
				car.look_pitch = clampf(car.look_pitch - e.relative.y * 0.004, -0.7, 0.45)
	elif event is InputEventKey and event.pressed and not event.echo and car and not modal:
		for a in ["headlights", "high_beam", "signal_left", "signal_right", "hazard", "wipers", "radio", "radio_next",
				"radio_vol_up", "radio_vol_down", "camera", "ignition", "gear_up", "gear_down", "window", "door_lock",
				"interior_light", "seatbelt", "horn", "look_back"]:
			if event.is_action(a):
				car.do_action(a)
		if event.is_action("interact") and interact_btn.visible:
			request.emit(interact_action)
		if event.is_action("pause"):
			request.emit("pause")
	elif event is InputEventKey and event.pressed and not event.echo and event.is_action("pause") and modal:
		request.emit("resume")

func _on_button_down(b: TouchButton) -> void:
	if car == null:
		return
	match b.action:
		"accelerate", "brake", "handbrake", "steer_left", "steer_right":
			pass
		"interact":
			request.emit(interact_action)
		"pause":
			request.emit("pause")
		"calibrate":
			calibrate_tilt()
		"race_yes", "race_no":
			show_race_offer(false)
			request.emit(b.action)
		"gear_dr":
			car.do_action("gear_dr")
		"look_back":
			car.look_back = true
		_:
			car.do_action(b.action)

func _on_button_up(b: TouchButton) -> void:
	if car and b.action == "look_back":
		car.look_back = false

func _tap_world(pos: Vector2) -> void:
	if car == null:
		return
	var cam := car.active_camera()
	if cam == null or car.cam_mode != 0:
		return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2.2, 128)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	if OS.has_environment("KY_DBG"): print("tap ", pos, " hit=", hit.get("collider").get_meta("action") if hit else "yok")
	if hit and hit.collider.has_meta("action"):
		car.do_action(hit.collider.get_meta("action"))

## Kalibrasyon iki adımlı: 1) şu anki duruş düz kabul edilir, 2) oyuncu telefonu SAĞA yatırır,
## oyun bu hareketin yönünü öğrenir. Böylece her telefonda ve her tutuşta yön doğru olur.
func calibrate_tilt() -> void:
	var raw := _raw_tilt()
	if is_nan(raw):
		show_message(Lang.t("msg_no_sensor"))
		return
	_tilt_ready = true
	tilt_value = 0.0
	GameState.settings.tilt_center = raw
	_dir_test = 8.0
	show_message(Lang.t("msg_tilt_right"), 8.0)

func _update_dir_test(delta_angle: float, dt: float) -> void:
	_dir_test -= dt
	if absf(delta_angle) > deg_to_rad(14.0):
		# sağa yatırılan yön pozitif (sağ) olmalı
		GameState.settings.invert_tilt = delta_angle < 0.0
		GameState.settings.tilt_dir_known = true
		GameState.save_game()
		_dir_test = 0.0
		show_message(Lang.t("msg_calibrated"), 3.0)
	elif _dir_test <= 0.0:
		show_message(Lang.t("msg_tilt_timeout"), 4.0)

## Ekran düzlemindeki yerçekimi yönünün açısı. Telefon direksiyon gibi çevrildikçe bu açı değişir.
## Eksen düzeninden (iOS/Android, yatay sol/sağ) bağımsız çalışır; referans açı kalibrasyonda alınır.
func _raw_tilt() -> float:
	var g := Input.get_gravity()
	if g.length() < 0.1:
		g = Input.get_accelerometer()
	if Vector2(g.x, g.y).length() < 0.5:
		return NAN
	return atan2(g.x, g.y)

func _read_tilt() -> float:
	var raw := _raw_tilt()
	if is_nan(raw):
		return tilt_value
	if not _tilt_ready:
		_tilt_ready = true
		GameState.settings.tilt_center = raw  # oyuna girerken telefonun duruşu düz kabul edilir
		if not GameState.settings.get("tilt_dir_known", false):
			_dir_test = 10.0
			show_message(Lang.t("msg_tilt_right"), 10.0)
	var delta := wrapf(raw - float(GameState.settings.tilt_center), -PI, PI)
	if _dir_test > 0.0:
		_update_dir_test(delta, get_process_delta_time())
		tilt_value = 0.0
		return 0.0
	if GameState.settings.invert_tilt:
		delta = -delta
	var v := delta / deg_to_rad(40.0) * float(GameState.settings.tilt_sens)
	# küçük ölü bölge (atlama yapmadan), sonra kare hızından bağımsız hızlı süzgeç (~0.07 sn)
	v = signf(v) * maxf(0.0, absf(v) - 0.04) / 0.96
	var k := 1.0 - exp(-get_process_delta_time() / 0.07)
	tilt_value = lerpf(tilt_value, clampf(v, -1.0, 1.0), k)  # sensör gürültüsünü süz
	return tilt_value

func _draw_tilt() -> void:
	var s := tilt_box.size
	tilt_box.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	var c := s * 0.5
	var a := tilt_value * 0.8
	var d := Vector2(cos(a), sin(a)) * 80.0
	tilt_box.draw_line(c - d, c + d, Color(1, 0.55, 0.15, 0.9), 6.0)
	tilt_box.draw_circle(c, 6, Color(1, 1, 1, 0.9))
	tilt_box.draw_string(root.get_theme_default_font(), Vector2(8, 18), Lang.t("ctl_tilt"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.7))

# ---------------- GÜNCELLEME ----------------
func _process(delta: float) -> void:
	if car:
		var steer := 0.0
		match GameState.settings.control:
			"tilt":
				steer = _read_tilt()
				tilt_box.queue_redraw()
			"wheel":
				steer = wheel_ui.value()
			"buttons":
				steer = (1.0 if btn.steer_right.down else 0.0) - (1.0 if btn.steer_left.down else 0.0)
		if modal:
			steer = 0.0
		car.hud_steer = steer
		car.hud_throttle = 1.0 if btn.accelerate.down and not modal else 0.0
		car.hud_brake = 1.0 if btn.brake.down and not modal else 0.0
		car.hud_handbrake = btn.handbrake.down and not modal
		lbl_speed.text = "%d km/h" % int(car.speed_kmh)
		lbl_money.text = "%s %d TL" % [Lang.t("hud_money"), GameState.money]
		if destination_z > 0.0:
			lbl_dist.text = "%s %.1f km" % [Lang.t("hud_dest"), maxf(0.0, destination_z - car.global_position.z) / 1000.0]
		fuel_bar.value = car.fuel / GameState.TANK_CAPACITY * 100.0
		health_bar.value = car.health
		btn.headlights.set_active(car.lights == 2)
		btn.high_beam.set_active(car.high_beam)
		btn.signal_left.set_active(car.signal_l and car._blink_on)
		btn.signal_right.set_active(car.signal_r and car._blink_on)
		btn.hazard.set_active(car.hazard and car._blink_on)
		btn.wipers.set_active(car.wipers > 0)
		btn.radio.set_active(car.radio.on)
		btn.ignition.set_active(car.engine_on)
		btn.door_lock.set_active(car.locked)
		btn.seatbelt.set_active(car.seatbelt)
		btn.window.set_active(car.window_target > 0.5)
		btn.camera.set_active(car.cam_mode == 1)
		btn.handbrake.set_active(car.parking_brake)
		btn.ignition.sub = "" if car.engine_on else Lang.t("hud_engine_off")
		var gs := "R" if car.drive_mode == "R" else ("N" if car.drive_mode == "N" else "D")
		if btn.gear_dr.sub != gs:
			btn.gear_dr.sub = gs
			btn.gear_dr.set_active(gs == "R")
			btn.gear_dr.queue_redraw()
	fear_bar.value = fear
	_vig_mat.set_shader_parameter("fear", fear / 100.0)
	_flash = maxf(0.0, _flash - delta * 2.5)
	_vig_mat.set_shader_parameter("flash", _flash)
	_fade = move_toward(_fade, _fade_target, delta * 1.2)
	_vig_mat.set_shader_parameter("fade", _fade)
	if _msg_t > 0.0:
		_msg_t -= delta
		lbl_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)
	if _sub_t > 0.0:
		_sub_t -= delta
		lbl_sub.modulate.a = clampf(_sub_t * 2.0, 0.0, 1.0)
	for p in _pops.duplicate():
		var l: Label = p
		l.position.y -= delta * 40.0
		l.modulate.a -= delta * 0.6
		if l.modulate.a <= 0.0:
			_pops.erase(l)
			l.queue_free()

func show_message(t: String, secs := 3.0) -> void:
	lbl_msg.text = t
	_msg_t = secs

func show_subtitle(t: String, secs := 4.0) -> void:
	lbl_sub.text = t
	_sub_t = secs

func pop(t: String, col := Color(1, 0.85, 0.3)) -> void:
	var l := _label(26, col)
	l.text = t
	var s := get_viewport().get_visible_rect().size
	l.position = Vector2(s.x * 0.5 - 80 + randf_range(-40, 40), s.y * 0.38)
	_pops.append(l)

func flash(col := Color(1, 1, 1), strength := 1.0) -> void:
	_vig_mat.set_shader_parameter("flash_color", col)
	_flash = strength

func fade_to(v: float) -> void:
	_fade_target = v

func set_fade_instant(v: float) -> void:
	_fade = v
	_fade_target = v

func set_objective(t: String) -> void:
	lbl_obj.text = t

func set_interact(action: String, text: String) -> void:
	interact_action = action
	interact_btn.visible = action != ""
	interact_btn.label = text
	interact_btn.queue_redraw()

# ---------------- DİYALOG ----------------
## lines: [[konuşan, metin], ...]; choices: [[id, metin], ...] (son satırdan sonra gösterilir)
func dialogue(lines: Array, choices: Array = []) -> void:
	modal = true
	_release_all()
	_dlg_queue = lines.duplicate()
	_dlg_choices_pending = choices
	dlg.visible = true
	_dlg_advance()

func _dlg_advance() -> void:
	for c in dlg_choices.get_children():
		c.queue_free()
	if _dlg_queue.is_empty():
		if _dlg_choices_pending.size() > 0:
			return
		dlg.visible = false
		modal = false
		dialogue_closed.emit()
		return
	var line: Array = _dlg_queue.pop_front()
	dlg_name.text = line[0]
	dlg_text.text = line[1]
	var last := _dlg_queue.is_empty()
	if last and _dlg_choices_pending.size() > 0:
		dlg_next.visible = false
		for ch in _dlg_choices_pending:
			var id: String = ch[0]
			_button(dlg_choices, ch[1], func():
				dlg.visible = false
				modal = false
				_dlg_choices_pending = []
				choice_made.emit(id)
			, 20)
	else:
		dlg_next.visible = true
	await get_tree().process_frame
	_layout()

func _release_all() -> void:
	for k in _touch_map.keys():
		var h = _touch_map[k]
		if h is TouchButton:
			h.release()
		elif h is String:
			wheel_ui.end()
	_touch_map.clear()

func open_station(title: String, info: String) -> void:
	modal = true
	_release_all()
	_station_label("Title").text = title
	_station_label("Info").text = info
	panel_station.visible = true
	_layout()

func _station_label(n: String) -> Label:
	return panel_station.get_child(0).get_node(n)

func station_info(info: String) -> void:
	_station_label("Info").text = info

func station_progress(v: float) -> void:
	var p: ProgressBar = panel_station.get_child(0).get_node("Progress")
	p.visible = v >= 0.0
	p.value = v * 100.0

func close_station() -> void:
	panel_station.visible = false
	modal = false

func open_pause() -> void:
	modal = true
	_release_all()
	panel_pause.visible = true
	_layout()

func close_pause() -> void:
	panel_pause.visible = false
	modal = false

func close_end() -> void:
	panel_end.visible = false
	modal = false
	set_driving_visible(true)

func open_end(title: String, body: String, actions: Array) -> void:
	modal = true
	_release_all()
	set_driving_visible(false)
	var v := panel_end.get_child(0)
	v.get_node("Title").text = title
	v.get_node("Body").text = body
	var h := v.get_node("Buttons")
	for c in h.get_children():
		c.queue_free()
	for a in actions:
		var id: String = a[0]
		_button(h, a[1], func(): request.emit(id), 20)
	panel_end.visible = true
	await get_tree().process_frame
	_layout()
