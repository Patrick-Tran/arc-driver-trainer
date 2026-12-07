extends Node
## Turns keyboard, mouse and joypads into RobotCommands, with one input slot per local
## player. Device-aware, so split screen (M6) can give each player their own controller.
## Autoloaded as `InputRouter`.

signal action_just_pressed(slot: int, action: String)

enum DeviceKind { ANY, KEYBOARD_MOUSE, JOYPAD }

## Button-style actions reported once per press.
const EDGE_ACTIONS: PackedStringArray = ["camera_next", "camera_prev", "pause", "toggle_drive_mode", "reset_robot"]


class Slot:
	## One of DeviceKind.
	var kind := 0
	## A specific joypad id, or -1 for every connected joypad.
	var joy_id := -1
	var mouse_delta := Vector2.ZERO
	var held := {}


var slots: Array[Slot] = []
## "keyboard" or "joypad": whichever was used last, for on-screen hints.
var last_device := "keyboard"
var _parsed := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	slots.append(Slot.new())
	Settings.changed.connect(_parse_bindings)
	_parse_bindings()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var delta: Vector2 = (event as InputEventMouseMotion).screen_relative
			for s in slots:
				if s.kind != DeviceKind.JOYPAD:
					s.mouse_delta += delta
			last_device = "keyboard"
	elif event is InputEventKey or event is InputEventMouseButton:
		last_device = "keyboard"
	elif event is InputEventJoypadButton:
		last_device = "joypad"
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		last_device = "joypad"


func _process(_delta: float) -> void:
	for i in slots.size():
		var s := slots[i]
		for action in EDGE_ACTIONS:
			var down := is_held(i, action)
			if down and not s.held.get(action, false):
				action_just_pressed.emit(i, action)
			s.held[action] = down


func is_held(slot_index: int, action: String) -> bool:
	return strength(slot_index, action) > 0.0


func strength(slot_index: int, action: String) -> float:
	var s := slots[slot_index]
	var joys := _joys(s)
	var allow_kbm := s.kind != DeviceKind.JOYPAD
	var best := 0.0
	for b: Binding in _parsed.get(action, []):
		best = maxf(best, b.strength(joys, allow_kbm, Settings.trigger_threshold))
	return best


## Read this slot's devices for one physics tick. Consumes the mouse movement since the
## last call.
func poll_command(slot_index: int, dt: float) -> RobotCommand:
	var s := slots[slot_index]
	var cmd := RobotCommand.new()
	var move := Vector2(
		strength(slot_index, "move_right") - strength(slot_index, "move_left"),
		strength(slot_index, "move_forward") - strength(slot_index, "move_back"))
	var aim := Vector2.ZERO
	var pitch_sign := 1.0 if Settings.invert_pitch else -1.0
	if s.kind != DeviceKind.JOYPAD:
		var k := deg_to_rad(Settings.mouse_deg_per_count)
		aim += Vector2(-s.mouse_delta.x, pitch_sign * s.mouse_delta.y) * k
		s.mouse_delta = Vector2.ZERO
	for joy in _joys(s):
		var left_raw := Vector2(Input.get_joy_axis(joy, JOY_AXIS_LEFT_X), Input.get_joy_axis(joy, JOY_AXIS_LEFT_Y))
		var left := StickCurves.radial(left_raw, Settings.stick_inner_deadzone, Settings.stick_outer_deadzone, Settings.move_curve)
		move += Vector2(left.x, -left.y)
		var right_raw := Vector2(Input.get_joy_axis(joy, JOY_AXIS_RIGHT_X), Input.get_joy_axis(joy, JOY_AXIS_RIGHT_Y))
		var right := StickCurves.radial(right_raw, Settings.stick_inner_deadzone, Settings.stick_outer_deadzone, Settings.aim_curve)
		aim += Vector2(
			-right.x * deg_to_rad(Settings.aim_yaw_rate_dps),
			pitch_sign * right.y * deg_to_rad(Settings.aim_pitch_rate_dps)) * dt
	cmd.move = move.limit_length(1.0)
	cmd.aim_delta = aim
	cmd.fire = is_held(slot_index, "fire")
	cmd.spin = is_held(slot_index, "spin")
	cmd.boost = is_held(slot_index, "boost")
	return cmd


## Drop mouse movement collected while the cursor was being captured or released.
func clear_mouse() -> void:
	for s in slots:
		s.mouse_delta = Vector2.ZERO


func _joys(s: Slot) -> Array[int]:
	if s.kind == DeviceKind.KEYBOARD_MOUSE:
		return []
	var connected := Input.get_connected_joypads()
	if s.joy_id >= 0:
		return [s.joy_id] if connected.has(s.joy_id) else []
	return connected


func _parse_bindings() -> void:
	_parsed.clear()
	for action: String in Settings.bindings:
		var list: Array[Binding] = []
		for desc: Variant in Settings.bindings[action]:
			var b := Binding.parse(str(desc))
			if b.kind != Binding.Kind.NONE:
				list.append(b)
		_parsed[action] = list
