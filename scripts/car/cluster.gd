extends Control
## Gösterge paneli: hız, devir, yakıt, motor sıcaklığı, kilometre sayacı ve uyarı lambaları.
## Bir SubViewport içinde çizilir ve araç içindeki panele doku olarak uygulanır.

var speed := 0.0
var rpm := 0.0
var fuel := 0.5
var temp := 20.0
var odo := 0.0
var trip := 0.0
var gear := "N"
var power := false        # kontak açık mı
var backlight := false    # farlar açıkken panel aydınlatması
var flicker := 1.0        # korku olaylarında panel titremesi
var ind := {"left": false, "right": false, "high": false, "low": false, "belt": false, "hand": false,
	"oil": false, "battery": false, "engine": false, "fuel": false, "door": false, "temp": false}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_d: float) -> void:
	queue_redraw()

func _gauge(center: Vector2, radius: float, value: float, max_v: float, major: int, label: String, red_from := -1.0, scale_div := 1.0) -> void:
	var a0 := deg_to_rad(135.0)
	var a1 := deg_to_rad(405.0)
	var lit := backlight and power
	var face_col := Color(0.02, 0.02, 0.025)
	draw_circle(center, radius + 6, Color(0.25, 0.25, 0.27))
	draw_circle(center, radius + 2, face_col)
	var tick_col := Color(1.0, 0.55, 0.15) if lit else Color(0.75, 0.75, 0.72)
	tick_col = tick_col * Color(1, 1, 1, flicker)
	if red_from > 0.0:
		var ar := a0 + (a1 - a0) * (red_from / max_v)
		draw_arc(center, radius - 6, ar, a1, 24, Color(0.8, 0.05, 0.05, flicker), 7.0)
	var steps := int(max_v / major)
	for i in range(steps + 1):
		var a := a0 + (a1 - a0) * float(i) / steps
		var dir := Vector2(cos(a), sin(a))
		draw_line(center + dir * (radius - 16), center + dir * (radius - 2), tick_col, 3.0)
		var txt := str(int(i * major / scale_div))
		draw_string(get_theme_default_font(), center + dir * (radius - 34) - Vector2(10, -6), txt, HORIZONTAL_ALIGNMENT_CENTER, 22, 15, tick_col)
		if i < steps:
			var am := a + (a1 - a0) / steps * 0.5
			var dm := Vector2(cos(am), sin(am))
			draw_line(center + dm * (radius - 9), center + dm * (radius - 2), tick_col, 1.5)
	draw_string(get_theme_default_font(), center + Vector2(-30, 40), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 13, tick_col)
	var v := clampf(value / max_v, 0.0, 1.03)
	var an := a0 + (a1 - a0) * v
	var nd := Vector2(cos(an), sin(an))
	draw_line(center - nd * 12, center + nd * (radius - 8), Color(1, 0.25, 0.1, flicker), 4.0)
	draw_circle(center, 9, Color(0.15, 0.15, 0.15))

func _small_gauge(center: Vector2, value: float, label_lo: String, label_hi: String, icon: String, warn: bool) -> void:
	var lit := backlight and power
	var col := Color(1.0, 0.55, 0.15, flicker) if lit else Color(0.75, 0.75, 0.72, flicker)
	draw_arc(center, 42, deg_to_rad(200), deg_to_rad(340), 20, col, 3.0)
	var a := deg_to_rad(200 + 140 * clampf(value, 0.0, 1.0))
	draw_line(center, center + Vector2(cos(a), sin(a)) * 40, Color(1, 0.25, 0.1, flicker), 3.0)
	draw_circle(center, 6, Color(0.15, 0.15, 0.15))
	draw_string(get_theme_default_font(), center + Vector2(-48, -2), label_lo, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	draw_string(get_theme_default_font(), center + Vector2(36, -2), label_hi, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	draw_string(get_theme_default_font(), center + Vector2(-14, 26), icon, HORIZONTAL_ALIGNMENT_CENTER, 28, 15, Color(1, 0.2, 0.1, flicker) if warn and power else col)

func _lamp(pos: Vector2, txt: String, on: bool, color: Color) -> void:
	var c := color if on and power else Color(0.12, 0.12, 0.12)
	draw_rect(Rect2(pos, Vector2(46, 24)), Color(0.04, 0.04, 0.04))
	draw_string(get_theme_default_font(), pos + Vector2(3, 18), txt, HORIZONTAL_ALIGNMENT_CENTER, 40, 14, c)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.01, 0.012))
	var shown_speed := speed if power else 0.0
	var shown_rpm := rpm if power else 0.0
	_gauge(Vector2(150, 140), 112, shown_rpm, 7000, 1000, "x1000 RPM", 6000, 1000.0)
	_gauge(Vector2(362, 140), 112, shown_speed, 220, 20, "km/h")
	_small_gauge(Vector2(470, 75), fuel if power else 0.0, "E", "F", "YKT", fuel < 0.12)
	_small_gauge(Vector2(470, 190), clampf((temp - 40.0) / 90.0, 0, 1) if power else 0.0, "C", "H", "°C", temp > 112.0)
	var lit := backlight and power
	var dcol := Color(0.3, 1.0, 0.5, flicker) if power else Color(0.05, 0.1, 0.06)
	draw_rect(Rect2(310, 196, 104, 26), Color(0.0, 0.03, 0.01))
	draw_string(get_theme_default_font(), Vector2(314, 215), "%06d" % int(odo), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, dcol)
	draw_rect(Rect2(110, 196, 80, 26), Color(0.0, 0.03, 0.01))
	draw_string(get_theme_default_font(), Vector2(114, 215), "%5.1f" % trip, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, dcol)
	draw_string(get_theme_default_font(), Vector2(242, 238), gear, HORIZONTAL_ALIGNMENT_CENTER, 30, 26, dcol)
	var blink := int(Time.get_ticks_msec() / 400) % 2 == 0
	_lamp(Vector2(208, 6), "◀", ind.left and blink, Color(0.2, 1, 0.2))
	_lamp(Vector2(258, 6), "▶", ind.right and blink, Color(0.2, 1, 0.2))
	_lamp(Vector2(8, 4), "≣D", ind.high, Color(0.25, 0.45, 1))
	_lamp(Vector2(8, 30), "≡D", ind.low, Color(0.2, 1, 0.2))
	_lamp(Vector2(8, 236), "KEMER", ind.belt, Color(1, 0.15, 0.1))
	_lamp(Vector2(58, 236), "(P)", ind.hand, Color(1, 0.15, 0.1))
	_lamp(Vector2(410, 236), "YAĞ", ind.oil, Color(1, 0.15, 0.1))
	_lamp(Vector2(460, 236), "AKÜ", ind.battery, Color(1, 0.15, 0.1))
	_lamp(Vector2(410, 6), "MOTOR", ind.engine, Color(1, 0.6, 0.0))
	_lamp(Vector2(460, 6), "KAPI", ind.door, Color(1, 0.15, 0.1))
	if not lit and power:
		pass
