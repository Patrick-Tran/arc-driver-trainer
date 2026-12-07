class_name CameraRig
extends Node3D
## The three views of one player: first person from the gimbal (what the pilot sees over
## the video link), a third-person chase view, and a top-down spectator view.
## The cameras live here rather than inside the robot so that each split-screen
## viewport (M6) can own its own rig.

signal mode_changed(mode: int)

enum Mode { FIRST_PERSON, THIRD_PERSON, TOP_DOWN }

const MODE_NAMES: PackedStringArray = ["First person", "Third person", "Top-down"]
const CHASE_DISTANCE := 1.6
const CHASE_HEIGHT := 0.8
const LOOK_HEIGHT := 0.45

var mode: int = Mode.FIRST_PERSON
var robot: ArcRobot
var fpv := Camera3D.new()
var chase := Camera3D.new()
var top := Camera3D.new()
var _chase_pos := Vector3.ZERO


func _ready() -> void:
	# Run after the robots so the first-person camera uses this frame's gimbal pose.
	process_priority = 100
	fpv.name = "FirstPerson"
	fpv.near = 0.03
	fpv.far = 60.0
	chase.name = "ThirdPerson"
	chase.fov = 70.0
	chase.near = 0.05
	top.name = "TopDown"
	top.projection = Camera3D.PROJECTION_ORTHOGONAL
	top.size = 6.4
	top.far = 40.0
	# Looking straight down with the top of Fig. 4-3 (Red end) at the top of the screen.
	top.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 15.0, 0.0))
	add_child(fpv)
	add_child(chase)
	add_child(top)


func attach(r: ArcRobot) -> void:
	robot = r
	fpv.fov = r.robot_profile.fpv_vertical_fov_deg
	_chase_pos = _chase_target()
	set_mode(mode)


func cycle(step: int) -> void:
	set_mode(posmod(mode + step, MODE_NAMES.size()))


func set_mode(new_mode: int) -> void:
	mode = new_mode
	match mode:
		Mode.FIRST_PERSON:
			fpv.make_current()
		Mode.THIRD_PERSON:
			chase.make_current()
		Mode.TOP_DOWN:
			top.make_current()
	mode_changed.emit(mode)


func current_camera() -> Camera3D:
	return [fpv, chase, top][mode]


func _process(dt: float) -> void:
	if robot == null or not is_instance_valid(robot):
		return
	fpv.global_transform = robot.fpv_mount.global_transform
	_chase_pos = _chase_pos.lerp(_chase_target(), 1.0 - exp(-12.0 * dt))
	var look := robot.global_position + Vector3(0.0, LOOK_HEIGHT, 0.0)
	chase.global_position = _clear_of_walls(look, _chase_pos)
	chase.look_at(look, Vector3.UP)


func _chase_target() -> Vector3:
	var back := -ArcRobot.forward_of_yaw(robot.gimbal.yaw) * CHASE_DISTANCE
	return robot.global_position + back + Vector3(0.0, CHASE_HEIGHT, 0.0)


## Pull the chase camera in front of any wall between it and the robot.
func _clear_of_walls(look: Vector3, wanted: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(look, wanted, ArenaBuilder.WORLD_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var hit_pos: Vector3 = hit["position"]
	return hit_pos + (look - wanted).normalized() * 0.08
