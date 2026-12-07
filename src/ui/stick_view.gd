class_name StickView
extends Control
## Draws one analog stick for the input lab:
##   outer circle   = the stick's full travel
##   amber disc     = the dead zone (raw positions inside it give no output)
##   cyan ring      = where output reaches 100% (the outer dead zone)
##   grey dot       = the raw position Godot reads from the controller
##   cyan dot       = what the game actually uses after dead zone and curve

const RADIUS := 70.0

var title := ""
## Raw stick, as Godot reports it: x right, y down.
var raw := Vector2.ZERO
## Game output: x right, y up (forward).
var output := Vector2.ZERO
var inner := 0.0
var outer := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(2.0 * RADIUS + 30.0, 2.0 * RADIUS + 40.0)


func show_values(raw_v: Vector2, output_v: Vector2, inner_dz: float, outer_dz: float) -> void:
	raw = raw_v
	output = output_v
	inner = inner_dz
	outer = outer_dz
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, RADIUS + 26.0)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0.0, 14.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UiTheme.MUTED)
	draw_circle(c, RADIUS, Color(0.0, 0.0, 0.0, 0.35))
	draw_arc(c, RADIUS, 0.0, TAU, 64, UiTheme.MUTED, 1.5, true)
	draw_circle(c, RADIUS * inner, Color(UiTheme.AMBER, 0.35))
	draw_arc(c, RADIUS * inner, 0.0, TAU, 32, UiTheme.AMBER, 1.0, true)
	draw_arc(c, RADIUS * (1.0 - outer), 0.0, TAU, 64, Color(UiTheme.CYAN, 0.5), 1.0, true)
	draw_line(c + Vector2(-RADIUS, 0.0), c + Vector2(RADIUS, 0.0), Color(UiTheme.MUTED, 0.25))
	draw_line(c + Vector2(0.0, -RADIUS), c + Vector2(0.0, RADIUS), Color(UiTheme.MUTED, 0.25))
	draw_circle(c + raw.limit_length(1.0) * RADIUS, 5.0, UiTheme.MUTED)
	draw_circle(c + Vector2(output.x, -output.y) * RADIUS, 6.0, UiTheme.CYAN)
