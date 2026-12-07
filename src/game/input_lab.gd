extends Node3D
## Week 3 input lab. Shows what the controller sends and what the game makes of it, and
## drives a test robot by setting its velocity directly: no physics, mass, grip or power
## limit (those come in Week 4). Esc / Options goes back to the arena.
## Open it from the pause menu ("Controller test") or press F6 with this scene open.

const FREE_DRIVE := "res://scenes/free_drive.tscn"
const SLOT := 0
## Button actions shown as on/off lights.
const SHOWN_ACTIONS: PackedStringArray = [
	"fire", "spin", "boost", "camera_next", "camera_prev", "toggle_drive_mode", "reset_robot"]
## How long a one-press action stays lit, s.
const FLASH_S := 0.3
## Rumble test when fire is pressed: weak motor, strong motor, seconds.
const FIRE_RUMBLE := Vector3(0.3, 0.8, 0.2)

## Test robot speed at full stick, m/s.
@export var speed_mps := 2.0
## The robot stays inside +/- this many metres (the 5 m arena).
@export var half_extent_m := 2.25

var velocity := Vector3.ZERO
var _left: StickView
var _right: StickView
var _info: Label
var _flash_until := {}
var _fire_was_down := false

@onready var _bot: Node3D = $TestRobot
@onready var _turret: Node3D = $TestRobot/Turret


func _ready() -> void:
	_build_ui()
	InputRouter.action_just_pressed.connect(_on_action)
	_capture_mouse(true)


func _physics_process(dt: float) -> void:
	var cmd := InputRouter.poll_command(SLOT, dt)
	# Stick up = away from the camera (-Z). Direct velocity: we decide the speed, and the
	# position simply changes by velocity x time each tick. Nothing pushes back.
	velocity = Vector3(cmd.move.x, 0.0, -cmd.move.y) * speed_mps
	var p := _bot.position + velocity * dt
	p.x = clampf(p.x, -half_extent_m, half_extent_m)
	p.z = clampf(p.z, -half_extent_m, half_extent_m)
	_bot.position = p
	_turret.rotation.y += cmd.aim_delta.x
	if cmd.fire and not _fire_was_down:
		InputRouter.rumble(SLOT, FIRE_RUMBLE.x, FIRE_RUMBLE.y, FIRE_RUMBLE.z)
	_fire_was_down = cmd.fire


func _process(_dt: float) -> void:
	var joys := InputRouter.joypads(SLOT)
	var joy: int = joys[0] if not joys.is_empty() else -1
	var left_raw := Vector2.ZERO
	var right_raw := Vector2.ZERO
	if joy >= 0:
		left_raw = Vector2(Input.get_joy_axis(joy, JOY_AXIS_LEFT_X), Input.get_joy_axis(joy, JOY_AXIS_LEFT_Y))
		right_raw = Vector2(Input.get_joy_axis(joy, JOY_AXIS_RIGHT_X), Input.get_joy_axis(joy, JOY_AXIS_RIGHT_Y))
	var move := InputRouter.stick(SLOT, "move_left", "move_right", "move_back", "move_forward", Settings.move_curve)
	var aim := InputRouter.stick(SLOT, "aim_left", "aim_right", "aim_down", "aim_up", Settings.aim_curve)
	_left.show_values(left_raw, move, Settings.stick_inner_deadzone, Settings.stick_outer_deadzone)
	_right.show_values(right_raw, aim, Settings.stick_inner_deadzone, Settings.stick_outer_deadzone)

	var lines := PackedStringArray()
	if joy >= 0:
		lines.append("Controller  %s (id %d)" % [Input.get_joy_name(joy), joy])
	else:
		lines.append("Controller  none found, keyboard and mouse only")
	lines.append("Last used   %s" % InputRouter.last_device)
	lines.append("Left  raw %s  ->  move %s" % [_vec(left_raw), _vec(move)])
	lines.append("Right raw %s  ->  aim  %s" % [_vec(right_raw), _vec(aim)])
	if joy >= 0:
		lines.append("L2 %.2f   R2 %.2f   (counts as pressed above %.2f)" % [
			Input.get_joy_axis(joy, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(joy, JOY_AXIS_TRIGGER_RIGHT),
			Settings.trigger_threshold])
	lines.append("Dead zone   %.2f   (Godot's built-in ui_* actions use 0.5)" % Settings.stick_inner_deadzone)
	lines.append("Velocity    %.2f m/s   turret %4d deg" % [velocity.length(), roundi(rad_to_deg(wrapf(_turret.rotation.y, -PI, PI)))])
	var now := Time.get_ticks_msec() / 1000.0
	var lights := PackedStringArray()
	for action in SHOWN_ACTIONS:
		var on := InputRouter.is_held(SLOT, action) or now < float(_flash_until.get(action, 0.0))
		lights.append("%s %s" % ["■" if on else "□", action])
	lines.append("")
	lines.append("  ".join(lights))
	lines.append("")
	lines.append("%s: back to the arena   ·   fire: rumble test   ·   click: capture mouse" % Settings.hint_for("pause", InputRouter.last_device == "joypad"))
	_info.text = "\n".join(lines)


func _on_action(_slot: int, action: String) -> void:
	if action == "pause":
		get_tree().change_scene_to_file(FREE_DRIVE)
		return
	_flash_until[action] = Time.get_ticks_msec() / 1000.0 + FLASH_S


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_capture_mouse(true)


func _capture_mouse(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	InputRouter.clear_mouse()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = UiTheme.make()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.text = "INPUT LAB"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var sticks := HBoxContainer.new()
	box.add_child(sticks)
	_left = StickView.new()
	_left.title = "LEFT STICK  (move)"
	sticks.add_child(_left)
	_right = StickView.new()
	_right.title = "RIGHT STICK  (aim)"
	sticks.add_child(_right)
	_info = Label.new()
	_info.add_theme_font_override("font", UiTheme.mono_font())
	_info.add_theme_font_size_override("font_size", 13)
	box.add_child(_info)


static func _vec(v: Vector2) -> String:
	return "(%+.2f, %+.2f)" % [v.x, v.y]
