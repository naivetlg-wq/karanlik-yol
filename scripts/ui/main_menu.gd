extends Control
## Ana menü: Hikâye modu, Serbest sürüş, Garaj (geliştirme/tamir/boya), Ayarlar.

var _pages := {}
var _scrolls := {}
var _current := "main"
# --- parmakla kaydırma (akıcı, ataletli) ---
var _touching := false
var _dragging := false
var _drag_start := Vector2.ZERO
var _scroll_start := 0.0
var _last_y := 0.0
var _vel := 0.0
var _blocked_until := 0
var _money_lbl: Label

func _ready() -> void:
	get_tree().paused = false
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.015, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var img := TextureRect.new()
	img.texture = load("res://textures/menu_bg.png")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.modulate = Color(0.8, 0.8, 0.85)
	add_child(img)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_money_lbl = Label.new()
	_money_lbl.add_theme_font_size_override("font_size", 22)
	_money_lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	_money_lbl.position = Vector2(24, 18)
	add_child(_money_lbl)
	_build_main()
	_build_story()
	_build_free()
	_build_garage()
	_build_cars()
	_build_gold()
	_build_settings()
	GameState.money_changed.connect(func(_v): _update_money())
	GameState.gold_changed.connect(func(_v): _update_money())
	if GameState.claim_daily():
		_toast(Lang.t("daily_gold"))
	_update_money()
	if GameState.has_meta("open_garage"):
		GameState.remove_meta("open_garage")
		_show("garage")
	else:
		_show("main")
	Sfx.set_radio_volume(0.6)

func _update_money() -> void:
	_money_lbl.text = "%s %d TL     %s: %d" % [Lang.t("hud_money"), GameState.money, Lang.t("gold"), GameState.gold]

func _toast(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.position = Vector2(24, 56)
	add_child(l)
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func _page(id: String, title: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.set_meta("menu_scroll", true)
	_scrolls[id] = scroll
	center.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 40 if id == "main" else 30)
	t.add_theme_color_override("font_color", Color(0.85, 0.12, 0.08))
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	t.add_theme_constant_override("outline_size", 8)
	v.add_child(t)
	_pages[id] = center
	return v

func _btn(parent: Node, text: String, cb: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_size_override("font_size", 22)
	b.disabled = disabled
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func():
		if _dragging or Time.get_ticks_msec() < _blocked_until:
			return   # parmak kaydırıyordu: düğmeye basılmış sayılmaz
		Sfx.play("click", -6)
		cb.call()
	)
	parent.add_child(b)
	return b

func _active_scroll() -> ScrollContainer:
	return _scrolls.get(_current, null)

func _input(event: InputEvent) -> void:
	var sc := _active_scroll()
	if sc == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touching = true
			_dragging = false
			_drag_start = event.position
			_scroll_start = sc.scroll_vertical
			_last_y = event.position.y
			_vel = 0.0
		else:
			_touching = false
			if _dragging:
				_blocked_until = Time.get_ticks_msec() + 120
				get_viewport().set_input_as_handled()
			_dragging = false
	elif event is InputEventScreenDrag and _touching:
		if not _dragging and absf(event.position.y - _drag_start.y) > 14.0:
			_dragging = true
			_drag_start = event.position
			_scroll_start = sc.scroll_vertical
		if _dragging:
			sc.scroll_vertical = int(_scroll_start - (event.position.y - _drag_start.y))
			var dt := maxf(get_process_delta_time(), 0.001)
			_vel = lerpf(_vel, -(event.position.y - _last_y) / dt, 0.4)
			_last_y = event.position.y
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			sc.scroll_vertical += 60
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			sc.scroll_vertical -= 60

func _process(delta: float) -> void:
	# parmak bırakılınca kayma yavaşça durur
	if not _touching and absf(_vel) > 20.0:
		var sc := _active_scroll()
		if sc:
			sc.scroll_vertical = int(sc.scroll_vertical + _vel * delta)
		_vel *= exp(-delta * 4.0)
	elif not _touching:
		_vel = 0.0

func _show(id: String) -> void:
	_current = id
	_vel = 0.0
	for k in _pages.keys():
		(_pages[k] as Control).visible = k == id
	if id == "garage":
		_refresh_garage()
	if id == "cars":
		_refresh_cars()

func _start(mode: String, checkpoint := false) -> void:
	GameState.next_mode = mode
	GameState.use_checkpoint = checkpoint
	get_tree().change_scene_to_file("res://scenes/game.tscn")

# ---------------- SAYFALAR ----------------
func _build_main() -> void:
	var v := _page("main", Lang.t("title"))
	var sub := Label.new()
	sub.text = Lang.t("subtitle")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	v.add_child(sub)
	_btn(v, Lang.t("menu_story"), func(): _show("story"))
	_btn(v, Lang.t("menu_free"), func(): _show("free"))
	_btn(v, Lang.t("menu_garage"), func(): _show("garage"))
	_btn(v, Lang.t("menu_cars"), func(): _show("cars"))
	_btn(v, Lang.t("menu_gold"), func(): _show("gold"))
	_btn(v, Lang.t("menu_settings"), func(): _show("settings"))
	_btn(v, Lang.t("menu_quit"), func():
		GameState.save_game()
		get_tree().quit())

func _build_story() -> void:
	var v := _page("story", Lang.t("menu_story"))
	var info := Label.new()
	var ch: Dictionary = GameState.chapters.get("ch1", {})
	info.text = Lang.t("ch1_title") + "\n" + Lang.t("ch1_desc")
	if ch.get("done", false):
		info.text += "\n" + Lang.t("ch1_done") % Lang.t("end_" + str(ch.get("best_ending", "normal")) + "_t")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 18)
	v.add_child(info)
	var has_cp: bool = GameState.checkpoint.has("z")
	if has_cp:
		_btn(v, Lang.t("menu_continue"), func(): _start("story", true))
	_btn(v, Lang.t("menu_new_story"), func():
		GameState.checkpoint = {}
		_start("story", false))
	var ch2 := Label.new()
	ch2.text = Lang.t("ch2_locked")
	ch2.add_theme_font_size_override("font_size", 16)
	ch2.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	v.add_child(ch2)
	_btn(v, Lang.t("back"), func(): _show("main"))

func _option(parent: Node, label: String, items: Array, current: int, cb: Callable) -> OptionButton:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", 19)
	h.add_child(l)
	var o := OptionButton.new()
	o.mouse_filter = Control.MOUSE_FILTER_PASS
	o.custom_minimum_size = Vector2(340, 52)
	o.add_theme_font_size_override("font_size", 19)
	for it in items:
		o.add_item(it)
	o.selected = current
	o.item_selected.connect(func(i): cb.call(i))
	h.add_child(o)
	return o

func _build_free() -> void:
	var v := _page("free", Lang.t("menu_free"))
	var times := ["day", "dusk", "night"]
	_option(v, Lang.t("free_time"), times.map(func(x): return Lang.t("time_" + x)), times.find(GameState.free_time), func(i): GameState.free_time = times[i])
	var ws := WorldEnv.WEATHERS
	_option(v, Lang.t("free_weather"), ws.map(func(x): return Lang.t("w_" + x)), ws.find(GameState.free_weather), func(i): GameState.free_weather = ws[i])
	var hc := CheckButton.new()
	hc.text = Lang.t("free_horror")
	hc.button_pressed = GameState.free_horror
	hc.add_theme_font_size_override("font_size", 19)
	hc.toggled.connect(func(x): GameState.free_horror = x)
	v.add_child(hc)
	_btn(v, Lang.t("free_start"), func(): _start("free"))
	_btn(v, Lang.t("back"), func(): _show("main"))

var _garage_box: VBoxContainer
func _build_garage() -> void:
	var v := _page("garage", Lang.t("menu_garage"))
	_garage_box = VBoxContainer.new()
	_garage_box.add_theme_constant_override("separation", 6)
	v.add_child(_garage_box)
	_btn(v, Lang.t("back"), func(): _show("main"))

func _refresh_garage() -> void:
	for c in _garage_box.get_children():
		c.queue_free()
	var car_lbl := Label.new()
	car_lbl.text = Lang.t("garage_car") % [Lang.t("car_" + GameState.car_id), int(GameState.car().year), int(GameState.car_health), GameState.fuel]
	car_lbl.add_theme_font_size_override("font_size", 18)
	car_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_garage_box.add_child(car_lbl)
	var rc := GameState.repair_cost()
	_btn(_garage_box, Lang.t("garage_repair") % rc if rc > 0 else Lang.t("garage_no_repair"), func():
		if GameState.spend(rc):
			GameState.car_health = 100.0
			GameState.save_game()
		_refresh_garage(), rc <= 0 or GameState.money < rc)
	for key in GameState.UPGRADES.keys():
		var lvl: int = GameState.upgrades[key]
		var mx: int = GameState.UPGRADES[key].max
		var cost := GameState.upgrade_cost(key)
		var txt := "%s  [%d/%d]  %s" % [Lang.t("up_" + key), lvl, mx, (Lang.t("garage_cost") % cost) if lvl < mx else Lang.t("garage_max")]
		_btn(_garage_box, txt, func():
			if GameState.buy_upgrade(key):
				Sfx.play("coin", -6)
			_refresh_garage(), lvl >= mx or GameState.money < cost)
	var pl := Label.new()
	pl.text = Lang.t("garage_paint")
	pl.add_theme_font_size_override("font_size", 20)
	_garage_box.add_child(pl)
	var h := HFlowContainer.new()
	_garage_box.add_child(h)
	for i in GameState.PAINTS.size():
		var p: Dictionary = GameState.PAINTS[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 56)
		b.text = ("✓ " if GameState.paint == i else "") + ("%d TL" % p.cost if p.cost > 0 else Lang.t("free"))
		var sb := StyleBoxFlat.new()
		sb.bg_color = p.color
		sb.set_corner_radius_all(8)
		sb.border_color = Color(1, 1, 1) if GameState.paint == i else Color(0.3, 0.3, 0.3)
		sb.set_border_width_all(3)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_color_override("font_color", Color(1, 1, 1) if p.color.get_luminance() < 0.5 else Color(0, 0, 0))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func():
			if _dragging or Time.get_ticks_msec() < _blocked_until:
				return
			if GameState.paint != i and GameState.spend(p.cost):
				GameState.paint = i
				GameState.save_game()
			_refresh_garage())
		h.add_child(b)
	var tints := [Lang.t("tint_0"), Lang.t("tint_1"), Lang.t("tint_2")]
	_option(_garage_box, Lang.t("garage_tint"), tints, GameState.tint, func(i):
		if i != GameState.tint and GameState.spend(400 if i > 0 else 0):
			GameState.tint = i
			GameState.save_game()
		_refresh_garage())

# ---------------- GALERİ ----------------
var _cars_box: VBoxContainer
func _build_cars() -> void:
	var v := _page("cars", Lang.t("menu_cars"))
	_cars_box = VBoxContainer.new()
	_cars_box.add_theme_constant_override("separation", 8)
	v.add_child(_cars_box)
	_btn(v, Lang.t("back"), func(): _show("main"))

func _refresh_cars() -> void:
	for c in _cars_box.get_children():
		c.queue_free()
	for id in GameState.CAR_ORDER:
		var c: Dictionary = GameState.CARS[id]
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.07, 0.9)
		sb.border_color = Color(1, 0.6, 0.2) if GameState.car_id == id else Color(0.25, 0.25, 0.25)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(12)
		card.add_theme_stylebox_override("panel", sb)
		_cars_box.add_child(card)
		var cv := VBoxContainer.new()
		card.add_child(cv)
		var t := Label.new()
		t.text = "%s  (%d)" % [Lang.t("car_" + id), int(c.year)]
		t.add_theme_font_size_override("font_size", 24)
		t.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
		cv.add_child(t)
		var d := Label.new()
		d.text = Lang.t("desc_" + id) + "\n" + Lang.t("car_stats") % [int(c.mass), int(c.torque)]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 17)
		cv.add_child(d)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		cv.add_child(row)
		if GameState.owns(id):
			var b := _btn(row, Lang.t("car_in_use") if GameState.car_id == id else Lang.t("car_use"), func():
				GameState.select_car(id)
				_refresh_cars(), GameState.car_id == id)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			var b1 := _btn(row, Lang.t("car_buy_tl") % int(c.tl), func():
				if GameState.buy_car(id, false):
					Sfx.play("coin", -4)
				_refresh_cars(), GameState.money < int(c.tl))
			b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var b2 := _btn(row, Lang.t("car_buy_gold") % int(c.gold), func():
				if GameState.buy_car(id, true):
					Sfx.play("coin", -4)
				_refresh_cars(), GameState.gold < int(c.gold))
			b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL

# ---------------- ALTIN MAĞAZASI ----------------
func _build_gold() -> void:
	var v := _page("gold", Lang.t("menu_gold"))
	var info := Label.new()
	info.text = Lang.t("gold_info")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 18)
	v.add_child(info)
	var test := Label.new()
	test.text = Lang.t("gold_test")
	test.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	test.add_theme_font_size_override("font_size", 16)
	test.add_theme_color_override("font_color", Color(1, 0.5, 0.3))
	v.add_child(test)
	for pack in GameState.GOLD_PACKS:
		var g: int = pack.gold
		_btn(v, Lang.t("gold_pack") % [g, pack.price], func():
			# TODO yayın: Google Play Billing / App Store satın alımı burada başlatılacak
			GameState.add_gold(g)
			Sfx.play("coin", -2)
			_toast(Lang.t("gold_added") % g))
	_btn(v, Lang.t("back"), func(): _show("main"))

func _build_settings() -> void:
	var v := _page("settings", Lang.t("menu_settings"))
	var S := GameState.settings
	_option(v, Lang.t("set_lang"), ["Türkçe", "English"], 0 if S.lang == "tr" else 1, func(i):
		GameState.set_setting("lang", "tr" if i == 0 else "en")
		get_tree().reload_current_scene())
	var ctl := ["tilt", "wheel", "buttons"]
	_option(v, Lang.t("set_control"), ctl.map(func(x): return Lang.t("ctl_" + x)), ctl.find(S.control), func(i): GameState.set_setting("control", ctl[i]))
	_slider(v, Lang.t("set_tilt_sens"), 0.4, 2.5, S.tilt_sens, func(x): GameState.set_setting("tilt_sens", x))
	_check(v, Lang.t("set_invert_tilt"), S.invert_tilt, func(x):
		GameState.settings.tilt_dir_known = true
		GameState.set_setting("invert_tilt", x))
	_option(v, Lang.t("set_quality"), [Lang.t("q_low"), Lang.t("q_mid"), Lang.t("q_high")], int(S.quality), func(i): GameState.set_setting("quality", i))
	_option(v, Lang.t("set_fps"), ["30 FPS", "60 FPS"], 0 if int(S.fps) == 30 else 1, func(i): GameState.set_setting("fps", 30 if i == 0 else 60))
	_slider(v, Lang.t("set_volume"), 0.0, 1.0, S.volume, func(x): GameState.set_setting("volume", x))
	_option(v, Lang.t("set_name"), GameState.PLAYER_NAMES, int(S.player_name), func(i): GameState.set_setting("player_name", i))
	_check(v, Lang.t("set_auto_gear"), S.auto_gear, func(x): GameState.set_setting("auto_gear", x))
	_check(v, Lang.t("set_mirrors"), S.mirrors, func(x): GameState.set_setting("mirrors", x))
	_check(v, Lang.t("set_shake"), S.camera_shake, func(x): GameState.set_setting("camera_shake", x))
	var info := Label.new()
	info.text = Lang.t("set_keys")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	v.add_child(info)
	_btn(v, Lang.t("set_reset"), func():
		GameState.reset_progress()
		get_tree().reload_current_scene())
	_btn(v, Lang.t("back"), func(): _show("main"))

func _slider(parent: Node, label: String, mn: float, mx: float, val: float, cb: Callable) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", 19)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(340, 44)
	s.value_changed.connect(func(x): cb.call(x))
	h.add_child(s)

func _check(parent: Node, label: String, val: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = val
	c.add_theme_font_size_override("font_size", 19)
	c.toggled.connect(func(x): cb.call(x))
	parent.add_child(c)
