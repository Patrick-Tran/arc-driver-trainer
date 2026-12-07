class_name DriveHud
extends CanvasLayer
## Milestone 1 driving HUD: chassis telemetry, power buffer and supercap, cut-off
## warning, a crosshair in first person, and control hints. M2 replaces this with the
## full referee-style HUD (HP, heat, ammo, timer, hit indicators).

var robot: ArcRobot
var rig: CameraRig
var _title: Label
var _speed: Label
var _power: Label
var _buffer: Meter
var _cap: Meter
var _warning: Label
var _hints: Label
var _crosshair: Control


class Crosshair:
	extends Control

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(1, 1, 1, 0.85)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 5.0, c + d * 14.0, col, 2.0)
		draw_circle(c, 1.5, col)


func attach(r: ArcRobot, camera_rig: CameraRig) -> void:
	robot = r
	rig = camera_rig


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.theme = UiTheme.make()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_crosshair = Crosshair.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.resized.connect(_crosshair.queue_redraw)
	root.add_child(_crosshair)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 14)
	_title.add_theme_color_override("font_color", UiTheme.MUTED)
	box.add_child(_title)
	_speed = _mono_label(box, 30)
	_power = _mono_label(box, 14)
	_buffer = Meter.new()
	_buffer.label = "BUFFER"
	_buffer.unit = "J"
	_buffer.fill_color = UiTheme.CYAN
	_buffer.warn_below = 15.0
	box.add_child(_buffer)
	_cap = Meter.new()
	_cap.label = "SUPERCAP"
	_cap.unit = "J"
	_cap.fill_color = UiTheme.AMBER
	box.add_child(_cap)

	_warning = Label.new()
	_warning.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_warning.offset_top = 90.0
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_font_size_override("font_size", 30)
	_warning.add_theme_color_override("font_color", UiTheme.RED)
	_warning.add_theme_color_override("font_outline_color", Color.BLACK)
	_warning.add_theme_constant_override("outline_size", 6)
	root.add_child(_warning)

	_hints = Label.new()
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hints.offset_top = -44.0
	_hints.offset_left = 20.0
	_hints.add_theme_font_size_override("font_size", 14)
	_hints.add_theme_color_override("font_color", UiTheme.MUTED)
	_hints.add_theme_color_override("font_outline_color", Color.BLACK)
	_hints.add_theme_constant_override("outline_size", 4)
	root.add_child(_hints)


func _process(_dt: float) -> void:
	if robot == null or not is_instance_valid(robot):
		return
	var p := robot.power
	_title.text = "%s  ·  %s  ·  %s" % [
		robot.chassis_profile.display_name.to_upper(),
		ArcRobot.DRIVE_MODE_LABELS[robot.drive_mode].to_upper(),
		CameraRig.MODE_NAMES[rig.mode].to_upper()]
	_speed.text = "%4.2f m/s" % robot.planar_speed
	_power.text = "CHASSIS %3d W   SUPPLY %3d W / %d W" % [roundi(robot.chassis_power_w), roundi(p.supply_w), roundi(p.limit_w)]
	if not p.limiter_enabled:
		_power.text += "   LIMITER OFF"
	_buffer.max_value = p.buffer_max_j
	_buffer.set_value(p.buffer_j)
	_cap.visible = p.has_supercap()
	_cap.max_value = maxf(p.cap_capacity_j, 1.0)
	_cap.set_value(p.cap_energy_j)
	_warning.text = "CHASSIS POWER CUT  %.1f s" % p.cutoff_left_s if not p.is_chassis_powered() else ""
	_crosshair.visible = rig.mode == CameraRig.Mode.FIRST_PERSON
	_hints.text = _hint_line(InputRouter.last_device == "joypad")


func _hint_line(joypad: bool) -> String:
	var move := "Left stick" if joypad else "WASD"
	var aim := "Right stick" if joypad else "Mouse"
	var cams := Settings.hint_for("camera_next", joypad)
	var prev := Settings.hint_for("camera_prev", joypad)
	if prev != "-":
		cams = "%s/%s" % [prev, cams]
	return "%s drive   ·   %s aim   ·   %s spin   ·   %s boost   ·   %s camera   ·   %s drive mode   ·   %s reset   ·   %s menu" % [
		move, aim, Settings.hint_for("spin", joypad), Settings.hint_for("boost", joypad), cams,
		Settings.hint_for("toggle_drive_mode", joypad), Settings.hint_for("reset_robot", joypad),
		Settings.hint_for("pause", joypad)]


func _mono_label(parent: Control, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UiTheme.mono_font())
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l
