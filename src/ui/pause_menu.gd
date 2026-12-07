class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Options): chassis, drive mode, power options, aiming and controller.
## Works with mouse, keyboard and controller (D-pad / stick to move, Cross to select,
## Circle to close). Changes are saved to user://settings.cfg straight away.

signal resume_requested
signal reset_requested
signal quit_requested
## Chassis, drive mode or power options changed; the session applies them to the robot.
signal robot_settings_changed
## "Controller test" pressed: open the input lab.
signal input_lab_requested

const CHASSIS_LABELS: PackedStringArray = ["Mecanum", "Omni / X-drive", "Swerve", "Tank"]
const DRIVE_MODE_LABELS: PackedStringArray = [
	"Robot-centric (relative to gimbal)", "Chassis-centric", "Field-centric (start heading)"]
const SUPERCAP_OPTIONS: Array[float] = [0.0, 500.0, 1000.0, 2000.0]
const SUPERCAP_LABELS: PackedStringArray = ["None", "500 J", "1000 J", "2000 J (rules max)"]

var _resume: Button
var _chassis: OptionButton
var _drive: OptionButton
var _limiter: CheckButton
var _supercap: OptionButton
var _sens: HSlider
var _invert: CheckButton
var _deadzone: HSlider
var _rumble: HSlider
var _loading := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open() -> void:
	_load_values()
	visible = true
	_resume.grab_focus()


func close() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func _build() -> void:
	var root := Control.new()
	root.theme = UiTheme.make()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	_resume = _button(box, "Resume", _on_resume)

	_section(box, "ROBOT")
	_chassis = _option(box, "Chassis", CHASSIS_LABELS)
	_chassis.item_selected.connect(_on_chassis_selected)
	_drive = _option(box, "Drive mode", DRIVE_MODE_LABELS)
	_drive.item_selected.connect(_on_drive_selected)
	_limiter = _check(box, "Firmware power limiter")
	_limiter.toggled.connect(_on_limiter_toggled)
	_supercap = _option(box, "Supercapacitor", SUPERCAP_LABELS)
	_supercap.item_selected.connect(_on_supercap_selected)

	_section(box, "AIM")
	_sens = _slider(box, "Mouse (deg / count)", 0.005, 0.2, 0.001, "%.3f")
	_sens.value_changed.connect(_on_sens_changed)
	_invert = _check(box, "Invert pitch")
	_invert.toggled.connect(_on_invert_toggled)

	_section(box, "CONTROLLER")
	_deadzone = _slider(box, "Stick dead zone", 0.0, 0.3, 0.01, "%.2f")
	_deadzone.value_changed.connect(_on_deadzone_changed)
	_rumble = _slider(box, "Rumble", 0.0, 1.0, 0.05, "%.2f")
	_rumble.value_changed.connect(_on_rumble_changed)
	_button(box, "Controller test", func() -> void: input_lab_requested.emit())

	box.add_child(HSeparator.new())
	_button(box, "Reset robot to start zone", _on_reset)
	_button(box, "Quit", _on_quit)


func _load_values() -> void:
	_loading = true
	_chassis.select(maxi(Settings.CHASSIS_KINDS.find(Settings.chassis), 0))
	_drive.select(maxi(Settings.DRIVE_MODES.find(Settings.drive_mode), 0))
	_limiter.button_pressed = Settings.power_limiter
	var cap_index := SUPERCAP_OPTIONS.find(Settings.supercap_j)
	_supercap.select(cap_index if cap_index >= 0 else 0)
	_sens.value = Settings.mouse_deg_per_count
	_invert.button_pressed = Settings.invert_pitch
	_deadzone.value = Settings.stick_inner_deadzone
	_rumble.value = Settings.rumble_strength
	_loading = false


func _commit(robot_changed: bool) -> void:
	if _loading:
		return
	Settings.save_settings()
	if robot_changed:
		robot_settings_changed.emit()


func _on_resume() -> void:
	resume_requested.emit()


func _on_reset() -> void:
	reset_requested.emit()


func _on_quit() -> void:
	quit_requested.emit()


func _on_chassis_selected(index: int) -> void:
	Settings.chassis = Settings.CHASSIS_KINDS[index]
	_commit(true)


func _on_drive_selected(index: int) -> void:
	Settings.drive_mode = Settings.DRIVE_MODES[index]
	_commit(true)


func _on_limiter_toggled(on: bool) -> void:
	Settings.power_limiter = on
	_commit(true)


func _on_supercap_selected(index: int) -> void:
	Settings.supercap_j = SUPERCAP_OPTIONS[index]
	_commit(true)


func _on_sens_changed(v: float) -> void:
	if _loading:
		return
	Settings.mouse_deg_per_count = v
	_commit(false)


func _on_deadzone_changed(v: float) -> void:
	if _loading:
		return
	Settings.stick_inner_deadzone = v
	_commit(false)


func _on_rumble_changed(v: float) -> void:
	if _loading:
		return
	Settings.rumble_strength = v
	_commit(false)
	# A short buzz so the player feels the new strength.
	InputRouter.rumble(0, 0.5, 0.5, 0.15)


func _on_invert_toggled(on: bool) -> void:
	Settings.invert_pitch = on
	_commit(false)


func _section(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", UiTheme.MUTED)
	parent.add_child(l)


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(190, 0)
	row.add_child(l)
	parent.add_child(row)
	return row


func _option(parent: Control, text: String, items: PackedStringArray) -> OptionButton:
	var o := OptionButton.new()
	for item in items:
		o.add_item(item)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row(parent, text).add_child(o)
	return o


## A labelled slider with its value shown next to it.
func _slider(parent: Control, text: String, min_v: float, max_v: float, step: float, fmt: String) -> HSlider:
	var row := _row(parent, text)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size = Vector2(170, 0)
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size = Vector2(56, 0)
	value.add_theme_font_override("font", UiTheme.mono_font())
	value.text = fmt % min_v
	row.add_child(value)
	slider.value_changed.connect(func(v: float) -> void: value.text = fmt % v)
	return slider


func _check(parent: Control, text: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	parent.add_child(c)
	return c


func _button(parent: Control, text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(handler)
	parent.add_child(b)
	return b
