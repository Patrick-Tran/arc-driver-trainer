class_name UiTheme
extends RefCounted
## Visual direction: inspired by the referee player client, not copied from it.
## Dark translucent panels with a 3 px accent edge, DIN-style labels (Bahnschrift on
## Windows), fixed-width numbers, team red and blue, amber for warnings and focus.

const PANEL_BG := Color(0.05, 0.06, 0.08, 0.82)
const TEXT := Color(0.91, 0.92, 0.93)
const MUTED := Color(0.6, 0.63, 0.66)
const RED := Color(0.898, 0.282, 0.302)
const BLUE := Color(0.243, 0.557, 1.0)
const AMBER := Color(1.0, 0.69, 0.125)
const CYAN := Color(0.22, 0.77, 0.73)

static var _theme: Theme


static func ui_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial", "sans-serif"])
	return f


static func mono_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New", "monospace"])
	return f


static func make() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = ui_font()
	t.default_font_size = 17
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_BG
	panel.border_color = AMBER
	panel.border_width_left = 3
	panel.set_content_margin_all(14.0)
	t.set_stylebox("panel", "PanelContainer", panel)
	# Visible keyboard / controller focus everywhere.
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = AMBER
	focus.set_border_width_all(2)
	focus.set_content_margin_all(8.0)
	for type in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", type, _flat(Color(1, 1, 1, 0.06)))
		t.set_stylebox("hover", type, _flat(Color(1, 1, 1, 0.12)))
		t.set_stylebox("pressed", type, _flat(Color(1, 1, 1, 0.18)))
		t.set_stylebox("hover_pressed", type, _flat(Color(1, 1, 1, 0.18)))
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, Color.WHITE)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("slider", "HSlider", _flat(Color(1, 1, 1, 0.12)))
	_theme = t
	return t


static func _flat(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(8.0)
	return s
