extends Node
## Player settings and control bindings, stored as readable text in user://settings.cfg
## (%APPDATA%\ARC Driver Trainer\settings.cfg on Windows). Autoloaded as `Settings`.

signal changed

const PATH := "user://settings.cfg"
const DRIVE_MODES: PackedStringArray = ["robot", "chassis", "field"]
const CHASSIS_KINDS: PackedStringArray = ["mecanum", "omni", "swerve", "tank"]
## Which file section each saved setting goes in.
const SAVED := {
	"controls": [
		"mouse_deg_per_count", "invert_pitch", "stick_inner_deadzone", "stick_outer_deadzone",
		"move_curve", "aim_curve", "aim_yaw_rate_dps", "aim_pitch_rate_dps", "trigger_threshold",
	],
	"robot": ["chassis", "drive_mode", "power_limiter", "supercap_j"],
}

# Controls
## Degrees of gimbal turn per mouse count. No mouse acceleration is applied.
var mouse_deg_per_count := 0.04
var invert_pitch := false
var stick_inner_deadzone := 0.10
var stick_outer_deadzone := 0.04
## Stick response: 1 = linear, higher = finer control near the centre.
var move_curve := 1.0
var aim_curve := 2.0
## Gimbal speed at full right-stick deflection, degrees per second.
var aim_yaw_rate_dps := 300.0
var aim_pitch_rate_dps := 180.0
## How far a trigger must be pulled to count as pressed (fire, spin).
var trigger_threshold := 0.35

# Robot
var chassis := "mecanum"
## "robot" = relative to the gimbal (like real infantry), "chassis" = relative to the
## chassis, "field" = relative to the heading the robot started with.
var drive_mode := "robot"
## Firmware power limiter on the robot (README: power model).
var power_limiter := true
## Supercapacitor bank in J, 0 = none. Robot Building Specs S6 allows up to 2000 J.
var supercap_j := 0.0

## action -> Array of binding strings (see Binding).
var bindings: Dictionary = {}


func _ready() -> void:
	bindings = default_bindings()
	load_settings()


static func default_bindings() -> Dictionary:
	return {
		"move_forward": ["key:W"],
		"move_back": ["key:S"],
		"move_left": ["key:A"],
		"move_right": ["key:D"],
		"fire": ["mouse:1", "joy_axis:trigger_right"],
		"spin": ["key:Space", "joy_axis:trigger_left"],
		"boost": ["key:Shift", "joy_button:left_stick"],
		"camera_next": ["key:E", "joy_button:right_shoulder"],
		"camera_prev": ["key:Q", "joy_button:left_shoulder"],
		"toggle_drive_mode": ["key:G", "joy_button:dpad_up"],
		"reset_robot": ["key:R", "joy_button:back"],
		"pause": ["key:Escape", "joy_button:start"],
	}


func load_settings(path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for section: String in SAVED:
		for key: String in SAVED[section]:
			if cfg.has_section_key(section, key):
				set(key, type_convert(cfg.get_value(section, key), typeof(get(key))))
	for action: String in bindings.keys():
		if cfg.has_section_key("bindings", action):
			var value: Variant = cfg.get_value("bindings", action)
			if value is Array:
				bindings[action] = (value as Array).map(func(v: Variant) -> String: return str(v))
	if not DRIVE_MODES.has(drive_mode):
		drive_mode = "robot"
	if not CHASSIS_KINDS.has(chassis):
		chassis = "mecanum"
	changed.emit()


func save_settings(path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	for section: String in SAVED:
		for key: String in SAVED[section]:
			cfg.set_value(section, key, get(key))
	for action: String in bindings.keys():
		cfg.set_value("bindings", action, bindings[action])
	var err := cfg.save(path)
	if err != OK:
		push_warning("Could not save settings to %s (error %d)" % [path, err])
	changed.emit()


## First binding of an action for the given device type, for HUD hints.
func hint_for(action: String, joypad: bool) -> String:
	for desc: Variant in bindings.get(action, []):
		var b := Binding.parse(str(desc))
		if b.kind != Binding.Kind.NONE and b.is_joypad() == joypad:
			return b.label()
	return "-"
