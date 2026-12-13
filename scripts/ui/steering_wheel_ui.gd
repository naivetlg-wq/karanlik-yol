class_name SteeringWheelUI
extends Control
## Sanal dokunmatik direksiyon: parmakla çevrilir, bırakınca merkeze döner.

var angle := 0.0           # radyan, -MAX..MAX
const MAX := 2.0
var touching := false
var _start_angle := 0.0
var _grab_angle := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func value() -> float:
	return clampf(angle / MAX, -1.0, 1.0)

func begin(pos: Vector2) -> void:
	touching = true
	_grab_angle = (pos - size * 0.5).angle()
	_start_angle = angle

func drag(pos: Vector2) -> void:
	var a := (pos - size * 0.5).angle()
	angle = clampf(_start_angle + wrapf(a - _grab_angle, -PI, PI), -MAX, MAX)
	if absf(wrapf(a - _grab_angle, -PI, PI)) > 2.6:
		_grab_angle = a
		_start_angle = angle
	queue_redraw()

func end() -> void:
	touching = false

func _process(delta: float) -> void:
	if not touching and absf(angle) > 0.001:
		angle = move_toward(angle, 0.0, delta * 10.0)
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 6.0
	draw_circle(c, r + 4, Color(0, 0, 0, 0.35))
	draw_arc(c, r, 0, TAU, 48, Color(0.12, 0.12, 0.12, 0.85), 22.0)
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.25 if not touching else 0.6), 2.0)
	for k in [0.0, PI * 0.5, PI]:
		var a: float = k + angle
		draw_line(c, c + Vector2(cos(a), sin(a)) * (r - 10), Color(0.15, 0.15, 0.15, 0.9), 13.0)
	draw_circle(c, r * 0.28, Color(0.1, 0.1, 0.1, 0.95))
	var top := c + Vector2(cos(angle - PI * 0.5), sin(angle - PI * 0.5)) * r
	draw_circle(top, 7, Color(1, 0.55, 0.15, 0.9))
