extends Node
## Turns keyboard, mouse and joypads into RobotCommands, with one input slot per local
## player. Autoloaded as `InputRouter`.
##
## Each slot gets its own copy of every action in Godot's Input Map, named "p1_fire",
## "p1_move_left" and so on, built at runtime from the text bindings in Settings (so they
## can be saved and rebound). Tying a slot to one joypad id is how split screen (Week 16)
## will give each player their own controller. Godot does the device reading:
## Input.get_vector() for sticks and WASD, Input.is_action_pressed() for buttons.
## Mouse look isn't an action (it's movement, not a button), so _input() collects it.

signal action_just_pressed(slot: int, action: String)

enum DeviceKind { ANY, KEYBOARD_MOUSE, JOYPAD }

## Button-style actions reported once per press.
const EDGE_ACTIONS: PackedStringArray = ["camera_next", "camera_prev", "pause", "toggle_drive_mode", "reset_robot"]
## Actions read as stick directions. Their Input Map dead zone is the stick dead zone;
## every other action uses the trigger threshold (only matters for analog triggers).
const STICK_ACTIONS: PackedStringArray = [
	"move_forward", "move_back", "move_left", "move_right", "aim_up", "aim_down", "aim_left", "aim_right"]
## A stick pushed this far switches the on-screen hints to controller names.
const HINT_SWITCH_AXIS := 0.5


class Slot:
	## One of DeviceKind.
	var kind := 0
	## A specific joypad id, or -1 for every connected joypad.
	var joy_id := -1
	var mouse_delta := Vector2.ZERO


var slots: Array[Slot] = []
## "keyboard" or "joypad": whichever was used last, for on-screen hints.
var last_device := "keyboard"
var _registered: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	slots.append(Slot.new())
	Settings.changed.connect(rebuild_actions)
	rebuild_actions()


## Input Map action name for one slot: action_name(0, "fire") == &"p1_fire".
static func action_name(slot_index: int, action: String) -> StringName:
	return StringName("p%d_%s" % [slot_index + 1, action])


## Tie a slot to its devices: kind is a DeviceKind, joy_id a joypad id or -1 for any.
func set_slot_devices(slot_index: int, kind: int, joy_id: int = -1) -> void:
	while slots.size() <= slot_index:
		slots.append(Slot.new())
	slots[slot_index].kind = kind
	slots[slot_index].joy_id = joy_id
	rebuild_actions()


## (Re)create every slot's Input Map actions from Settings.bindings.
func rebuild_actions() -> void:
	for action_id in _registered:
		if InputMap.has_action(action_id):
			InputMap.erase_action(action_id)
	_registered.clear()
	for i in slots.size():
		var s := slots[i]
		for action: String in Settings.bindings:
			var action_id := action_name(i, action)
			var deadzone := Settings.stick_inner_deadzone if STICK_ACTIONS.has(action) else Settings.trigger_threshold
			InputMap.add_action(action_id, deadzone)
			_registered.append(action_id)
			for desc: Variant in Settings.bindings[action]:
				var b := Binding.parse(str(desc))
				if b.kind == Binding.Kind.NONE:
					continue
				if (b.is_joypad() and s.kind == DeviceKind.KEYBOARD_MOUSE) or (b.is_keyboard_mouse() and s.kind == DeviceKind.JOYPAD):
					continue
				InputMap.action_add_event(action_id, b.to_event(s.joy_id))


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
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > HINT_SWITCH_AXIS:
		last_device = "joypad"


func _process(_delta: float) -> void:
	for i in slots.size():
		for action in EDGE_ACTIONS:
			if Input.is_action_just_pressed(action_name(i, action)):
				action_just_pressed.emit(i, action)


func is_held(slot_index: int, action: String) -> bool:
	return Input.is_action_pressed(action_name(slot_index, action))


## A stick (or WASD) as a vector up to length 1: x = right, y = forward/up.
## Input.get_vector applies the Input Map dead zone; StickCurves.shape adds the outer
## dead zone and the response curve.
func stick(slot_index: int, left: String, right: String, down: String, up: String, curve: float) -> Vector2:
	var v := Input.get_vector(
		action_name(slot_index, left), action_name(slot_index, right),
		action_name(slot_index, down), action_name(slot_index, up))
	return StickCurves.shape(v, Settings.stick_inner_deadzone, Settings.stick_outer_deadzone, curve)


## Read this slot's devices for one physics tick. Consumes the mouse movement since the
## last call.
func poll_command(slot_index: int, dt: float) -> RobotCommand:
	var s := slots[slot_index]
	var cmd := RobotCommand.new()
	cmd.move = stick(slot_index, "move_left", "move_right", "move_back", "move_forward", Settings.move_curve)
	var aim_stick := stick(slot_index, "aim_left", "aim_right", "aim_down", "aim_up", Settings.aim_curve)
	var pitch_sign := -1.0 if Settings.invert_pitch else 1.0
	var aim := Vector2(
		-aim_stick.x * deg_to_rad(Settings.aim_yaw_rate_dps),
		pitch_sign * aim_stick.y * deg_to_rad(Settings.aim_pitch_rate_dps)) * dt
	if s.kind != DeviceKind.JOYPAD:
		# Screen y grows downward, so moving the mouse up (negative y) pitches up.
		var k := deg_to_rad(Settings.mouse_deg_per_count)
		aim += Vector2(-s.mouse_delta.x, -pitch_sign * s.mouse_delta.y) * k
		s.mouse_delta = Vector2.ZERO
	cmd.aim_delta = aim
	cmd.fire = is_held(slot_index, "fire")
	cmd.spin = is_held(slot_index, "spin")
	cmd.boost = is_held(slot_index, "boost")
	return cmd


## Vibrate this slot's joypads, scaled by Settings.rumble_strength. weak and strong are
## the two DualSense motors, 0-1.
func rumble(slot_index: int, weak: float, strong: float, duration_s: float) -> void:
	var k := Settings.rumble_strength
	if k <= 0.0:
		return
	for joy in joypads(slot_index):
		Input.start_joy_vibration(joy, weak * k, strong * k, duration_s)


## Connected joypad ids this slot listens to.
func joypads(slot_index: int) -> Array[int]:
	var s := slots[slot_index]
	if s.kind == DeviceKind.KEYBOARD_MOUSE:
		return []
	var connected := Input.get_connected_joypads()
	if s.joy_id >= 0:
		return [s.joy_id] if connected.has(s.joy_id) else []
	return connected


## Drop mouse movement collected while the cursor was being captured or released.
func clear_mouse() -> void:
	for s in slots:
		s.mouse_delta = Vector2.ZERO
