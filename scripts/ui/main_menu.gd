extends Control
## Ana menü: Hikâye modu, Serbest sürüş, Garaj (geliştirme/tamir/boya), Ayarlar.

var _pages := {}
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
	_build_settings()
	GameState.money_changed.connect(func(_v): _update_money())
	_update_money()
	if GameState.has_meta("open_garage"):
		GameState.remove_meta("open_garage")
		_show("garage")
	else:
		_show("main")
	Sfx.set_radio_volume(0.6)

func _update_money() -> void:
	_money_lbl.text = "%s %d TL" % [Lang.t("hud_money"), GameState.money]

func _page(id: String, title: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 600)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
	b.pressed.connect(func():
		Sfx.play("click", -6)
		cb.call()
	)
	parent.add_child(b)
	return b

func _show(id: String) -> void:
	for k in _pages.keys():
		(_pages[k] as Control).visible = k == id
	if id == "garage":
		_refresh_garage()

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
	car_lbl.text = Lang.t("garage_car") % [int(GameState.car_health), GameState.fuel]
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
		b.pressed.connect(func():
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
