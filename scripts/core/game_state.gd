extends Node
## Oyunun kalıcı durumu: para, araç, geliştirmeler, ayarlar, hikâye ilerlemesi.
## Her şey user://save.cfg dosyasına kaydedilir; oyun kapanıp açılınca kaldığı yerden devam eder.

signal settings_changed
signal money_changed(value)

const SAVE_PATH := "user://save.cfg"
const TANK_CAPACITY := 45.0
const FUEL_PRICE := 44.5 # TL / litre

const PLAYER_NAMES := ["Murat", "Ahmet", "Mehmet", "Mustafa", "Ali", "Emre", "Hasan", "Hüseyin",
	"Kemal", "Burak", "Ayşe", "Fatma", "Zeynep", "Elif", "Selin", "Merve"]

## Geliştirme tanımları: her seviye aracın gerçek fizik değerlerini değiştirir.
const UPGRADES := {
	"engine":     {"max": 5, "base_cost": 900},   # tork +%9 / seviye
	"turbo":      {"max": 3, "base_cost": 2200},  # yüksek devirde tork +%12 / seviye
	"exhaust":    {"max": 3, "base_cost": 650},   # +%3 tork, ses
	"airfilter":  {"max": 3, "base_cost": 400},   # +%2 tork
	"brakes":     {"max": 4, "base_cost": 700},   # fren kuvveti +%15
	"tires":      {"max": 4, "base_cost": 800},   # tutuş +%8
	"suspension": {"max": 3, "base_cost": 750},   # sertlik / gövde salınımı
	"gearbox":    {"max": 3, "base_cost": 1100},  # daha hızlı vites, son hız
	"steering":   {"max": 3, "base_cost": 500},   # direksiyon tepkisi
}

const PAINTS := [
	{"id": "bordo", "color": Color(0.3, 0.025, 0.03), "cost": 0},
	{"id": "beyaz", "color": Color(0.85, 0.85, 0.82), "cost": 600},
	{"id": "siyah", "color": Color(0.03, 0.03, 0.035), "cost": 600},
	{"id": "lacivert", "color": Color(0.05, 0.09, 0.25), "cost": 600},
	{"id": "haki", "color": Color(0.27, 0.3, 0.18), "cost": 600},
	{"id": "gumus", "color": Color(0.55, 0.57, 0.6), "cost": 800},
]

## ARAÇLAR (gerçek markalar değil; eski Türk yollarının klasiklerinden esinlenen özgün tasarımlar)
## fiyat: TL ya da altın. fizik: kütle (kg), tork (Nm), son dişli oranı, tutuş çarpanı.
## gövde: CarBody parametreleri (stil, uzunluklar, far tipi...)
const CARS := {
	"doruk":  {"tl": 0, "gold": 0, "year": 1994, "mass": 1180.0, "torque": 132.0, "final": 3.9, "grip": 1.0,
		"body": {}},
	"serce":  {"tl": 6000, "gold": 30, "year": 1991, "mass": 860.0, "torque": 98.0, "final": 4.1, "grip": 1.02,
		"body": {"style": "hatch", "len_f": 1.78, "len_r": 1.62, "hw": 0.8, "belt": 0.5, "nose": 0.43, "lights": "rect_small", "grille": "slats", "cabin_r": -1.38}},
	"bozkir": {"tl": 9000, "gold": 45, "year": 1979, "mass": 1060.0, "torque": 118.0, "final": 4.1, "grip": 0.95,
		"body": {"style": "sedan", "len_f": 2.12, "len_r": 2.18, "nose": 0.44, "belt": 0.48, "trunk": 0.52, "lights": "round4", "grille": "chrome_big", "chrome_bumper": true}},
	"yayla":  {"tl": 11000, "gold": 55, "year": 1988, "mass": 1120.0, "torque": 125.0, "final": 3.9, "grip": 0.98,
		"body": {"style": "wagon", "len_f": 2.08, "len_r": 2.3, "nose": 0.42, "lights": "rect_wide", "grille": "slats", "cabin_r": -2.05}},
	"atmaca": {"tl": 16000, "gold": 80, "year": 1996, "mass": 1170.0, "torque": 150.0, "final": 4.0, "grip": 1.06,
		"body": {"style": "sedan", "lights": "rect4", "grille": "black_sport", "stripe": true, "spoiler": true}},
	"meltem": {"tl": 22000, "gold": 110, "year": 1997, "mass": 1220.0, "torque": 165.0, "final": 3.8, "grip": 1.1,
		"body": {"style": "sedan", "len_f": 2.28, "len_r": 2.3, "nose": 0.36, "belt": 0.5, "trunk": 0.58, "lights": "slim", "grille": "slim", "smooth": true}},
	"hamal":  {"tl": 18000, "gold": 90, "year": 1982, "mass": 1650.0, "torque": 185.0, "final": 3.6, "grip": 0.92,
		"body": {"style": "pickup", "len_f": 2.25, "len_r": 2.95, "hw": 0.92, "nose": 0.55, "belt": 0.55, "lights": "round2", "grille": "truck", "chrome_bumper": true, "rear_axle": -1.75, "ride": 0.08}},
}
const CAR_ORDER := ["doruk", "serce", "bozkir", "yayla", "atmaca", "hamal", "meltem"]
## Altın paketleri (mağaza). Gerçek ödeme Google Play / App Store yayınında bağlanır.
const GOLD_PACKS := [
	{"gold": 50, "price": "₺29,99"}, {"gold": 150, "price": "₺79,99"},
	{"gold": 400, "price": "₺179,99"}, {"gold": 1000, "price": "₺399,99"},
]
const CONTINUE_COST := 5   # kazadan sonra kaldığın yerden devam (her seferinde iki katına çıkar)

signal gold_changed(value)
var gold: int = 20
var car_id := "doruk"
var owned_cars := ["doruk"]
var last_daily := ""

var money: int = 1500
var xp: int = 0
var fuel: float = 9.0
var car_health: float = 100.0
var odometer_km: float = 187432.0
var paint: int = 0
var tint: int = 0 # cam filmi 0-2
var upgrades := {}
var chapters := {"ch1": {"done": false, "best_ending": ""}}
var checkpoint := {} # hikâye kayıt noktası
var stats := {"overtakes": 0, "km_total": 0.0, "crashes": 0}

# geçici (kaydedilmez): menüden oyuna geçişte kullanılır
var next_mode := "story"        # story | free
var free_time := "night"        # day | dusk | night
var free_weather := "clear"
var free_horror := true
var use_checkpoint := false

var settings := {
	"lang": "",
	"control": "tilt", # tilt | wheel | buttons
	"tilt_sens": 1.0,
	"tilt_center": 0.0,
	"quality": 1, # 0 düşük, 1 orta, 2 yüksek
	"fps": 60,
	"volume": 0.8,
	"music_volume": 0.7,
	"player_name": 0,
	"auto_gear": true,
	"mirrors": true,
	"camera_shake": false,
	"invert_tilt": false,
	"tilt_dir_known": false,
	"settings_rev": 3,
}

func _ready() -> void:
	for k in UPGRADES.keys():
		upgrades[k] = 0
	load_game()
	if settings.lang == "":
		settings.lang = "tr" if OS.get_locale_language() == "tr" else "en"
	_setup_input()
	apply_settings()

# ---------------- KAYIT ----------------
func save_game() -> void:
	var cf := ConfigFile.new()
	cf.set_value("player", "money", money)
	cf.set_value("player", "xp", xp)
	cf.set_value("car", "fuel", fuel)
	cf.set_value("car", "health", car_health)
	cf.set_value("car", "odometer", odometer_km)
	cf.set_value("car", "paint", paint)
	cf.set_value("car", "tint", tint)
	cf.set_value("car", "upgrades", upgrades)
	cf.set_value("story", "chapters", chapters)
	cf.set_value("story", "checkpoint", checkpoint)
	cf.set_value("player", "stats", stats)
	cf.set_value("player", "gold", gold)
	cf.set_value("player", "last_daily", last_daily)
	cf.set_value("car", "id", car_id)
	cf.set_value("car", "owned", owned_cars)
	cf.set_value("settings", "all", settings)
	cf.save(SAVE_PATH)

func load_game() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	money = cf.get_value("player", "money", money)
	xp = cf.get_value("player", "xp", xp)
	fuel = cf.get_value("car", "fuel", fuel)
	car_health = cf.get_value("car", "health", car_health)
	odometer_km = cf.get_value("car", "odometer", odometer_km)
	paint = cf.get_value("car", "paint", paint)
	tint = cf.get_value("car", "tint", tint)
	var up: Dictionary = cf.get_value("car", "upgrades", {})
	for k in up.keys():
		if upgrades.has(k):
			upgrades[k] = up[k]
	chapters = cf.get_value("story", "chapters", chapters)
	checkpoint = cf.get_value("story", "checkpoint", {})
	stats = cf.get_value("player", "stats", stats)
	gold = cf.get_value("player", "gold", gold)
	last_daily = cf.get_value("player", "last_daily", "")
	car_id = cf.get_value("car", "id", "doruk")
	owned_cars = cf.get_value("car", "owned", ["doruk"])
	if not CARS.has(car_id):
		car_id = "doruk"
	var s: Dictionary = cf.get_value("settings", "all", {})
	for k in s.keys():
		settings[k] = s[k]
	if int(s.get("settings_rev", 1)) < 2:
		# eski sürümdeki eğim ayarları geçersiz: yön testi yeniden yapılacak
		settings.invert_tilt = false
		settings.tilt_dir_known = false
		settings.settings_rev = 2
	if int(settings.get("settings_rev", 1)) < 3:
		settings.camera_shake = false   # titreme rahatsız ediciydi: varsayılan kapalı
		settings.settings_rev = 3

func reset_progress() -> void:
	money = 1500; xp = 0; fuel = 9.0; car_health = 100.0; paint = 0; tint = 0
	for k in upgrades.keys():
		upgrades[k] = 0
	chapters = {"ch1": {"done": false, "best_ending": ""}}
	checkpoint = {}
	save_game()

# ---------------- ALTIN ----------------
func add_gold(v: int) -> void:
	gold = max(0, gold + v)
	gold_changed.emit(gold)
	save_game()

func spend_gold(v: int) -> bool:
	if gold < v:
		return false
	gold -= v
	gold_changed.emit(gold)
	save_game()
	return true

## Günde bir kez giriş ödülü (3 altın). Verildiyse true döner.
func claim_daily() -> bool:
	var today := Time.get_date_string_from_system()
	if last_daily == today:
		return false
	last_daily = today
	add_gold(3)
	return true

# ---------------- ARAÇLAR ----------------
func car() -> Dictionary:
	return CARS.get(car_id, CARS["doruk"])

func owns(id: String) -> bool:
	return owned_cars.has(id)

func buy_car(id: String, with_gold: bool) -> bool:
	if owns(id):
		return true
	var c: Dictionary = CARS[id]
	var ok := spend_gold(int(c.gold)) if with_gold else spend(int(c.tl))
	if ok:
		owned_cars.append(id)
		car_id = id
		car_health = 100.0
		save_game()
	return ok

func select_car(id: String) -> void:
	if owns(id):
		car_id = id
		save_game()

# ---------------- PARA ----------------
func add_money(v: int) -> void:
	money = max(0, money + v)
	money_changed.emit(money)

func spend(v: int) -> bool:
	if money < v:
		return false
	money -= v
	money_changed.emit(money)
	save_game()
	return true

func upgrade_cost(key: String) -> int:
	var lvl: int = upgrades.get(key, 0)
	return int(UPGRADES[key].base_cost * pow(1.65, lvl))

func buy_upgrade(key: String) -> bool:
	if upgrades[key] >= UPGRADES[key].max:
		return false
	if not spend(upgrade_cost(key)):
		return false
	upgrades[key] += 1
	save_game()
	return true

func repair_cost() -> int:
	return int((100.0 - car_health) * 18.0)

func player_name() -> String:
	return PLAYER_NAMES[clampi(int(settings.player_name), 0, PLAYER_NAMES.size() - 1)]

func player_name_file_key() -> String:
	var n := player_name().to_lower()
	n = n.replace("ş", "s").replace("ü", "u").replace("ı", "i").replace("ğ", "g").replace("ç", "c").replace("ö", "o")
	return n

# ---------------- ARAÇ PERFORMANSI (geliştirmelerden) ----------------
func torque_mult() -> float:
	var h := 1.0 - (100.0 - car_health) / 100.0 * 0.35 # hasar gücü düşürür
	return (1.0 + upgrades.engine * 0.09 + upgrades.exhaust * 0.03 + upgrades.airfilter * 0.02) * h

func turbo_mult() -> float:
	return upgrades.turbo * 0.12

func brake_mult() -> float:
	return 1.0 + upgrades.brakes * 0.15

func grip_mult() -> float:
	return 1.0 + upgrades.tires * 0.08

func suspension_level() -> int:
	return upgrades.suspension

func gearbox_level() -> int:
	return upgrades.gearbox

func steering_mult() -> float:
	return 1.0 + upgrades.steering * 0.1

func paint_color() -> Color:
	return PAINTS[clampi(paint, 0, PAINTS.size() - 1)].color

# ---------------- AYARLAR ----------------
func set_setting(k: String, v) -> void:
	settings[k] = v
	apply_settings()
	save_game()
	settings_changed.emit()

func apply_settings() -> void:
	Engine.max_fps = int(settings.fps)
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master, linear_to_db(max(0.001, float(settings.volume))))
	Engine.physics_ticks_per_second = 60

func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)

func _setup_input() -> void:
	_add_key("accelerate", [KEY_W, KEY_UP])
	_add_key("brake", [KEY_S, KEY_DOWN])
	_add_key("steer_left", [KEY_A, KEY_LEFT])
	_add_key("steer_right", [KEY_D, KEY_RIGHT])
	_add_key("handbrake", [KEY_SPACE])
	_add_key("headlights", [KEY_L])
	_add_key("high_beam", [KEY_K])
	_add_key("signal_left", [KEY_Q])
	_add_key("signal_right", [KEY_E])
	_add_key("hazard", [KEY_H])
	_add_key("wipers", [KEY_I])
	_add_key("radio", [KEY_R])
	_add_key("radio_next", [KEY_T])
	_add_key("radio_vol_up", [KEY_EQUAL, KEY_KP_ADD])
	_add_key("radio_vol_down", [KEY_MINUS, KEY_KP_SUBTRACT])
	_add_key("camera", [KEY_C])
	_add_key("ignition", [KEY_G])
	_add_key("gear_up", [KEY_X])
	_add_key("gear_down", [KEY_Z])
	_add_key("window", [KEY_O])
	_add_key("door_lock", [KEY_U])
	_add_key("interior_light", [KEY_J])
	_add_key("seatbelt", [KEY_B])
	_add_key("look_back", [KEY_V])
	_add_key("horn", [KEY_Y])
	_add_key("interact", [KEY_F, KEY_ENTER])
	_add_key("pause", [KEY_ESCAPE, KEY_P])
