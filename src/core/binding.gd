class_name Binding
extends RefCounted
## One control binding written as readable text, as stored in user://settings.cfg:
##   "key:W"  "key:Space"  "mouse:1"  "joy_button:right_shoulder"  "joy_axis:trigger_right"
##   "joy_axis:left_y-"  (a stick direction: "-" = left/up, "+" = right/down, default "+")
## InputRouter turns each binding into an InputEvent (to_event) and adds it to a Godot
## Input Map action, so Godot does the device reading.
## Keys use physical positions (WASD stays put on other keyboard layouts).
## Joypad names follow Godot's SDL layout; PS_LABELS gives the PlayStation names.

enum Kind { NONE, KEY, MOUSE, JOY_BUTTON, JOY_AXIS }

const JOY_BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"back": JOY_BUTTON_BACK, "guide": JOY_BUTTON_GUIDE, "start": JOY_BUTTON_START,
	"left_stick": JOY_BUTTON_LEFT_STICK, "right_stick": JOY_BUTTON_RIGHT_STICK,
	"left_shoulder": JOY_BUTTON_LEFT_SHOULDER, "right_shoulder": JOY_BUTTON_RIGHT_SHOULDER,
	"dpad_up": JOY_BUTTON_DPAD_UP, "dpad_down": JOY_BUTTON_DPAD_DOWN,
	"dpad_left": JOY_BUTTON_DPAD_LEFT, "dpad_right": JOY_BUTTON_DPAD_RIGHT,
	"misc1": JOY_BUTTON_MISC1, "touchpad": JOY_BUTTON_TOUCHPAD,
}
const JOY_AXES := {
	"left_x": JOY_AXIS_LEFT_X, "left_y": JOY_AXIS_LEFT_Y,
	"right_x": JOY_AXIS_RIGHT_X, "right_y": JOY_AXIS_RIGHT_Y,
	"trigger_left": JOY_AXIS_TRIGGER_LEFT, "trigger_right": JOY_AXIS_TRIGGER_RIGHT,
}
## DualSense names for on-screen hints.
const PS_LABELS := {
	"a": "Cross", "b": "Circle", "x": "Square", "y": "Triangle",
	"back": "Create", "guide": "PS", "start": "Options",
	"left_stick": "L3", "right_stick": "R3", "left_shoulder": "L1", "right_shoulder": "R1",
	"dpad_up": "D-pad Up", "dpad_down": "D-pad Down", "dpad_left": "D-pad Left", "dpad_right": "D-pad Right",
	"misc1": "Mute", "touchpad": "Touchpad", "trigger_left": "L2", "trigger_right": "R2",
	"left_x": "Left stick", "left_y": "Left stick", "right_x": "Right stick", "right_y": "Right stick",
}
const MOUSE_LABELS := {1: "Left mouse", 2: "Right mouse", 3: "Middle mouse", 8: "Mouse 4", 9: "Mouse 5"}

var kind := Kind.NONE
var code := 0
## The original text, e.g. "joy_button:start".
var text := ""
## The part after the colon without any +/- sign, e.g. "start" or "left_y".
var value := ""
## Joystick axes only: +1 or -1, the direction of the axis that counts.
var axis_sign := 1.0


static func parse(desc: String) -> Binding:
	var b := Binding.new()
	b.text = desc
	var parts := desc.split(":", true, 1)
	if parts.size() != 2:
		return b
	var prefix := parts[0].strip_edges()
	b.value = parts[1].strip_edges()
	match prefix:
		"key":
			var keycode := OS.find_keycode_from_string(b.value)
			if keycode != KEY_NONE:
				b.kind = Kind.KEY
				b.code = keycode
		"mouse":
			if b.value.is_valid_int() and b.value.to_int() > 0:
				b.kind = Kind.MOUSE
				b.code = b.value.to_int()
		"joy_button":
			if JOY_BUTTONS.has(b.value):
				b.kind = Kind.JOY_BUTTON
				b.code = JOY_BUTTONS[b.value]
		"joy_axis":
			if b.value.ends_with("-") or b.value.ends_with("+"):
				b.axis_sign = -1.0 if b.value.ends_with("-") else 1.0
				b.value = b.value.left(-1)
			if JOY_AXES.has(b.value):
				b.kind = Kind.JOY_AXIS
				b.code = JOY_AXES[b.value]
	return b


func is_keyboard_mouse() -> bool:
	return kind == Kind.KEY or kind == Kind.MOUSE


func is_joypad() -> bool:
	return kind == Kind.JOY_BUTTON or kind == Kind.JOY_AXIS


## The Input Map event for this binding. `device` is a joypad id, or -1 for any device.
## Keyboard and mouse events always use -1 (Godot gives them no separate ids).
func to_event(device: int) -> InputEvent:
	match kind:
		Kind.KEY:
			var k := InputEventKey.new()
			k.physical_keycode = code as Key
			k.device = -1
			return k
		Kind.MOUSE:
			var m := InputEventMouseButton.new()
			m.button_index = code as MouseButton
			m.device = -1
			return m
		Kind.JOY_BUTTON:
			var jb := InputEventJoypadButton.new()
			jb.button_index = code as JoyButton
			jb.device = device
			return jb
		Kind.JOY_AXIS:
			var ja := InputEventJoypadMotion.new()
			ja.axis = code as JoyAxis
			ja.axis_value = axis_sign
			ja.device = device
			return ja
	return null


## Short name for HUD hints ("Space", "R2", "Left mouse").
func label() -> String:
	match kind:
		Kind.KEY:
			return OS.get_keycode_string(code)
		Kind.MOUSE:
			return MOUSE_LABELS.get(code, "Mouse %d" % code)
		Kind.JOY_BUTTON, Kind.JOY_AXIS:
			return PS_LABELS.get(value, value)
	return "?"
