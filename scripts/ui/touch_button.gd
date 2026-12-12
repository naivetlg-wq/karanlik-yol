class_name TouchButton
extends Control
## Çoklu dokunmatik destekli ekran tuşu (pedallar, far, sinyal...). HUD tarafından yönetilir.

signal pressed_down
signal released

var action := ""
var label := ""
var sub := ""
var hold := false          # basılı tutulan tuş (pedal)
var down := false
var active := false        # açık/kapalı durum göstergesi
var base_color := Color(0.08, 0.08, 0.09, 0.55)
var active_color := Color(0.95, 0.55, 0.15, 0.75)
var font_size := 18
var shape := "rect"        # rect | pedal | round

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func press() -> void:
	down = true
	pressed_down.emit()
	queue_redraw()

func release() -> void:
	down = false
	released.emit()
	queue_redraw()

func set_active(v: bool) -> void:
	if v != active:
		active = v
		queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var c := base_color
	if active:
		c = active_color
	if down:
		c = c.lightened(0.35)
		c.a = 0.85
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = Color(1, 1, 1, 0.35 if not down else 0.8)
	sb.set_border_width_all(2)
	var rad := 14
	if shape == "round":
		rad = int(min(size.x, size.y) / 2)
	sb.set_corner_radius_all(rad)
	draw_style_box(sb, r)
	if shape == "pedal":
		for i in 5:
			var y := size.y * (0.2 + i * 0.15)
			draw_line(Vector2(size.x * 0.18, y), Vector2(size.x * 0.82, y), Color(0, 0, 0, 0.45), 4.0)
	var f := get_theme_default_font()
	var fs := font_size
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ty := size.y * 0.5 + fs * 0.35
	if sub != "":
		ty -= 8
	draw_string(f, Vector2((size.x - tw) * 0.5, ty), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
	if sub != "":
		var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(f, Vector2((size.x - sw) * 0.5, ty + 17), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.7))
