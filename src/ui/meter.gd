class_name Meter
extends Control
## A labelled horizontal bar: power buffer and supercap now, barrel heat in M2.

var label := ""
var unit := ""
var max_value := 1.0
var value := 0.0
var fill_color := Color.WHITE
## The fill turns warn_color below this value (-1 = never).
var warn_below := -1.0
var warn_color := UiTheme.RED
var _font: Font


func _init() -> void:
	custom_minimum_size = Vector2(260, 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiTheme.mono_font()


func set_value(v: float) -> void:
	if not is_equal_approx(v, value):
		value = v
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(1, 1, 1, 0.08))
	var t := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	var c := warn_color if value < warn_below else fill_color
	draw_rect(Rect2(0.0, 0.0, size.x * t, size.y), Color(c, 0.85))
	var baseline := size.y * 0.5 + 5.0
	draw_string(_font, Vector2(6.0, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.TEXT)
	draw_string(_font, Vector2(0.0, baseline), "%d %s" % [roundi(value), unit], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6.0, 13, UiTheme.TEXT)
