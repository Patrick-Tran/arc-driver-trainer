extends Node3D
## Milestone 1 session: free driving in the ARC 1v1 arena with one robot.
## Esc / Options opens the pause menu (chassis, drive mode, power options, aiming).

const ROBOT_SCENE := preload("res://scenes/robot/robot.tscn")
const INFANTRY := preload("res://rules/robot_profiles/infantry.tres")
const INPUT_LAB := "res://scenes/input_lab.tscn"
## Controller buzz when the referee cuts chassis power: weak motor, strong motor, seconds.
const CUTOFF_RUMBLE := Vector3(0.6, 1.0, 0.6)

var rules: RulesConfig
var robot: ArcRobot
var rig: CameraRig
var hud: DriveHud
var pause_menu: PauseMenu
var _cutoffs_seen := 0


func _ready() -> void:
	rules = RulesConfig.get_default()
	ArenaBuilder.build_arc_1v1(self, rules)
	_spawn_robot()
	rig = CameraRig.new()
	rig.name = "CameraRig"
	add_child(rig)
	rig.attach(robot)
	hud = DriveHud.new()
	add_child(hud)
	hud.attach(robot, rig)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_set_paused.bind(false))
	pause_menu.reset_requested.connect(_on_reset_requested)
	pause_menu.quit_requested.connect(_on_quit_requested)
	pause_menu.robot_settings_changed.connect(_apply_robot_settings)
	pause_menu.input_lab_requested.connect(_open_input_lab)
	InputRouter.action_just_pressed.connect(_on_action)
	_set_paused(false)


func _spawn_robot() -> void:
	robot = ROBOT_SCENE.instantiate() as ArcRobot
	robot.name = "PlayerRobot"
	robot.robot_profile = INFANTRY
	robot.chassis_profile = ChassisProfile.for_kind(Settings.chassis)
	robot.team = 0
	var spawn := ArenaBuilder.spawn_transform(rules, 0)
	robot.spawn_transform = spawn
	robot.transform = spawn
	robot.field_forward_yaw = ArcRobot.yaw_of(spawn)
	robot.drive_mode = ArcRobot.drive_mode_from_key(Settings.drive_mode)
	robot.configure_power(Settings.power_limiter, Settings.supercap_j)
	robot.controller = PlayerController.new(0)
	add_child(robot)


func _apply_robot_settings() -> void:
	robot.set_chassis_profile(ChassisProfile.for_kind(Settings.chassis))
	robot.configure_power(Settings.power_limiter, Settings.supercap_j)
	robot.drive_mode = ArcRobot.drive_mode_from_key(Settings.drive_mode)


func _on_action(_slot: int, action: String) -> void:
	if action == "pause":
		_set_paused(not get_tree().paused)
		return
	if get_tree().paused:
		return
	match action:
		"camera_next":
			rig.cycle(1)
		"camera_prev":
			rig.cycle(-1)
		"reset_robot":
			robot.reset_to_spawn()
		"toggle_drive_mode":
			var next := (robot.drive_mode + 1) % ArcRobot.DRIVE_MODE_KEYS.size()
			Settings.drive_mode = ArcRobot.DRIVE_MODE_KEYS[next]
			Settings.save_settings()
			robot.drive_mode = next


func _process(_dt: float) -> void:
	# Power cut-off (Events 3.3.1.4): let the driver feel it, not just see it.
	if robot.power.cutoff_count > _cutoffs_seen:
		InputRouter.rumble(0, CUTOFF_RUMBLE.x, CUTOFF_RUMBLE.y, CUTOFF_RUMBLE.z)
	_cutoffs_seen = robot.power.cutoff_count


func _open_input_lab() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(INPUT_LAB)


func _on_reset_requested() -> void:
	robot.reset_to_spawn()
	_set_paused(false)


func _on_quit_requested() -> void:
	get_tree().quit()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		pause_menu.open()
	else:
		pause_menu.close()
	_capture_mouse(not paused)


func _capture_mouse(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	InputRouter.clear_mouse()


func _unhandled_input(event: InputEvent) -> void:
	# Clicking back into the window re-captures the mouse for aiming.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_capture_mouse(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not get_tree().paused:
		_set_paused(true)
