class_name ArcRobot
extends RigidBody3D
## A ground robot: raycast suspension, chassis drive model, gimbal and chassis power.
## A controller (player or AI) supplies a RobotCommand every physics tick.
##
## Frames: the robot origin is on the floor at the chassis centre. Forward is -Z (the
## robot's X axis in the manual), left is -X, up is +Y.

enum DriveMode { ROBOT, CHASSIS, FIELD }

const DRIVE_MODE_KEYS: PackedStringArray = ["robot", "chassis", "field"]
const DRIVE_MODE_LABELS: PackedStringArray = ["Robot-centric", "Chassis-centric", "Field-centric"]
## Suspension rays only see the world layer (floor, walls, props), not other robots.
const GROUND_MASK := 1
const TEAM_COLORS: Array[Color] = [Color(0.898, 0.282, 0.302), Color(0.243, 0.557, 1.0)]

@export var robot_profile: RobotProfile
@export var chassis_profile: ChassisProfile
@export_enum("Red", "Blue") var team: int = 0

## Object with get_command(robot: ArcRobot, dt: float) -> RobotCommand. Null = idle.
var controller: Object
## One of DriveMode. Robot-centric moves relative to the gimbal, like real infantry.
var drive_mode: int = DriveMode.ROBOT
## World yaw that counts as "forward" in field-centric mode, rad.
var field_forward_yaw := 0.0
var spawn_transform := Transform3D.IDENTITY
var floor_friction := 0.9
var rules: RobotRules

var gimbal := GimbalModel.new()
var power := PowerSystem.new()
var drive: DriveModel
var command := RobotCommand.new()

# Telemetry for the HUD and run statistics.
var chassis_power_w := 0.0
var planar_speed := 0.0
var distance_driven_m := 0.0
var wheel_contacts := 0

var _wheel_mounts: Array[Vector3] = []
var _wheel_reach := 0.2
var _desired_v := Vector2.ZERO
var _desired_w := 0.0
var _reset_pending := false
var _power_limiter := true
var _supercap_j := 0.0

@onready var _yaw_node: Node3D = $GimbalYaw
@onready var _pitch_node: Node3D = $GimbalYaw/GimbalPitch
@onready var _wheels_root: Node3D = $Visual/Wheels
## Where the first-person camera sits (on the gimbal, like the video transmitter camera).
@onready var fpv_mount: Node3D = $GimbalYaw/GimbalPitch/FpvMount
@onready var muzzle: Node3D = $GimbalYaw/GimbalPitch/Muzzle


func _ready() -> void:
	assert(robot_profile != null and chassis_profile != null, "ArcRobot needs a robot profile and a chassis profile")
	var all_rules := RulesConfig.get_default()
	rules = all_rules.robot(robot_profile.rules_key)
	floor_friction = all_rules.floor_friction
	mass = minf(robot_profile.mass_kg, rules.max_mass_kg)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = robot_profile.center_of_mass
	inertia = robot_profile.inertia
	can_sleep = false
	gimbal.configure(robot_profile)
	gimbal.reset(yaw_of(global_transform))
	_configure_power()
	set_chassis_profile(chassis_profile)
	_apply_team_color()


## Swap drivetrain. Safe to call while driving.
func set_chassis_profile(p: ChassisProfile) -> void:
	chassis_profile = p
	drive = DriveModel.new(p)
	var inset := p.wheel_inset
	var h := robot_profile.mount_height
	_wheel_mounts = [Vector3(inset, h, -inset), Vector3(-inset, h, -inset), Vector3(inset, h, inset), Vector3(-inset, h, inset)]
	# Ray length chosen so that the robot rests with its origin on the floor.
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_wheel_reach = h + mass * gravity / (_wheel_mounts.size() * robot_profile.spring_rate)
	if is_node_ready():
		_build_wheel_visuals()


## Power options are the team's build choice (README). Resets the buffer and supercap.
func configure_power(limiter: bool, supercap_j: float) -> void:
	_power_limiter = limiter
	_supercap_j = supercap_j
	if is_node_ready():
		_configure_power()


func reset_to_spawn() -> void:
	_reset_pending = true


static func drive_mode_from_key(key: String) -> int:
	return maxi(DRIVE_MODE_KEYS.find(key), 0)


## World yaw of a transform's forward (-Z) direction, rad.
static func yaw_of(xf: Transform3D) -> float:
	var f := -xf.basis.z
	return atan2(-f.x, -f.z)


static func forward_of_yaw(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


static func right_of_yaw(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func _physics_process(dt: float) -> void:
	if controller != null:
		command = controller.get_command(self, dt)
	else:
		command = RobotCommand.new()
	gimbal.add_input(command.aim_delta)
	gimbal.step(dt)
	_update_drive_targets(yaw_of(global_transform))
	# The physics step that follows turns the chassis by about w * dt; aim the turret
	# nodes for where the chassis will be, so the view does not lag while spinning.
	_update_gimbal_nodes(angular_velocity.dot(global_basis.y) * dt)


func _process(_dt: float) -> void:
	_update_gimbal_nodes(0.0)
	if chassis_profile.kind == ChassisProfile.Kind.SWERVE:
		for wheel in _wheels_root.get_children():
			(wheel as Node3D).rotation.y = drive.module_angle


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	if _reset_pending:
		_reset_pending = false
		state.transform = spawn_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		gimbal.reset(yaw_of(spawn_transform))
		power.reset()
		return
	var xf := state.transform
	var up := xf.basis.y
	var com := xf.origin + state.center_of_mass
	var lin := state.linear_velocity
	var ang := state.angular_velocity

	# Suspension: one spring-damper ray per wheel.
	var space := state.get_space_state()
	var normal_total := 0.0
	var contacts := 0
	for mount_local in _wheel_mounts:
		var mount := xf * mount_local
		var query := PhysicsRayQueryParameters3D.create(mount, mount - up * _wheel_reach, GROUND_MASK, [get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var hit_pos: Vector3 = hit["position"]
		var compression := _wheel_reach - mount.distance_to(hit_pos)
		var point_velocity := lin + ang.cross(mount - com)
		var spring := robot_profile.spring_rate * compression - robot_profile.damper_rate * point_velocity.dot(up)
		var force := clampf(spring, 0.0, robot_profile.max_wheel_force)
		state.apply_force(up * force, hit_pos - xf.origin)
		normal_total += force
		contacts += 1
	wheel_contacts = contacts

	# Drive: firmware request -> grip -> power limiter -> referee power check.
	var fwd := -xf.basis.z
	var left := -xf.basis.x
	var v := Vector2(lin.dot(fwd), lin.dot(left))
	var w := ang.dot(up)
	var drive_force := Vector2.ZERO
	var drive_torque := 0.0
	chassis_power_w = 0.0
	if power.is_chassis_powered():
		chassis_power_w = chassis_profile.idle_power
		if normal_total > 1.0:
			var out := drive.compute(_desired_v, _desired_w, v, w, normal_total, floor_friction, mass, robot_profile.inertia.y, dt)
			var s := drive.scale_for(out, power.allowed_chassis_w(command.boost))
			drive_force = drive.scaled_force(out, s)
			drive_torque = drive.scaled_torque(out, s)
			chassis_power_w = drive.power_at(out, s)
	var passive := drive.passive(v, w, normal_total, floor_friction, mass, dt)
	state.apply_central_force(fwd * (drive_force.x + passive.x) + left * (drive_force.y + passive.y))
	state.apply_torque(up * (drive_torque + passive.z))
	power.step(dt, chassis_power_w, command.boost)
	planar_speed = v.length()
	distance_driven_m += planar_speed * dt


## Turns the command into a wanted chassis-frame velocity and turn rate.
func _update_drive_targets(chassis_yaw: float) -> void:
	var p := chassis_profile
	var frame_yaw := chassis_yaw
	if drive_mode == DriveMode.ROBOT:
		frame_yaw = gimbal.yaw
	elif drive_mode == DriveMode.FIELD:
		frame_yaw = field_forward_yaw
	var world := right_of_yaw(frame_yaw) * command.move.x + forward_of_yaw(frame_yaw) * command.move.y
	# Intent in the chassis frame: x = forward, y = left.
	var intent := Vector2(world.dot(forward_of_yaw(chassis_yaw)), -world.dot(right_of_yaw(chassis_yaw)))
	var follow := _turn_rate_toward(gimbal.yaw - chassis_yaw)
	if p.can_strafe():
		_desired_v = Vector2(intent.x * p.max_speed_forward, intent.y * p.max_speed_lateral)
		_desired_w = p.spin_yaw_rate if command.spin else follow
		return
	# Tank, chassis-centric: arcade steering (stick Y = throttle, stick X = turn).
	if drive_mode == DriveMode.CHASSIS and not command.spin:
		_desired_v = Vector2(command.move.y * p.max_speed_forward, 0.0)
		_desired_w = -command.move.x * p.max_yaw_rate
		return
	# Tank, other modes: turn toward the wanted direction, drive once roughly lined up.
	if command.spin:
		_desired_v = Vector2(intent.x * p.max_speed_forward, 0.0)
		_desired_w = p.spin_yaw_rate
	elif intent.length() > 0.05:
		var heading_error := atan2(intent.y, intent.x)
		# Prefer driving forward; reverse only for directions well behind the robot.
		var reverse := absf(heading_error) > deg_to_rad(110.0)
		if reverse:
			heading_error = wrapf(heading_error + PI, -PI, PI)
		# Hold the throttle back until nearly lined up, so turning at speed doesn't skid.
		var speed := intent.length() * p.max_speed_forward * maxf(0.0, cos(heading_error)) ** 3
		_desired_v = Vector2(-speed if reverse else speed, 0.0)
		_desired_w = _turn_rate_toward(heading_error)
	else:
		_desired_v = Vector2.ZERO
		_desired_w = follow


## Turn rate that heads for angle_error and slows in time to stop on it, using the
## turning deceleration the floor grip allows (with a 40% margin for power limits).
func _turn_rate_toward(angle_error: float) -> float:
	var e := absf(wrapf(angle_error, -PI, PI))
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var brake := 0.6 * chassis_profile.grip_yaw * floor_friction * mass * gravity * DriveModel.YAW_RADIUS / robot_profile.inertia.y
	var rate := minf(minf(robot_profile.follow_gain * e, chassis_profile.max_yaw_rate), sqrt(2.0 * brake * e))
	return signf(wrapf(angle_error, -PI, PI)) * rate


func _update_gimbal_nodes(chassis_yaw_ahead: float) -> void:
	_yaw_node.rotation.y = wrapf(gimbal.yaw - (yaw_of(global_transform) + chassis_yaw_ahead), -PI, PI)
	_pitch_node.rotation.x = gimbal.pitch


func _configure_power() -> void:
	power.configure(RulesConfig.get_default(), rules, robot_profile, _power_limiter, _supercap_j)


func _build_wheel_visuals() -> void:
	for child in _wheels_root.get_children():
		child.queue_free()
	var p := chassis_profile
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.11)
	mat.roughness = 0.8
	if p.kind == ChassisProfile.Kind.TANK:
		for side in [-1.0, 1.0]:
			var box := BoxMesh.new()
			box.size = Vector3(0.07, p.wheel_radius * 2.0, (p.wheel_inset + p.wheel_radius) * 2.0)
			box.material = mat
			var track := MeshInstance3D.new()
			track.mesh = box
			track.position = Vector3(side * p.wheel_inset, p.wheel_radius, 0.0)
			_wheels_root.add_child(track)
		return
	for mount in _wheel_mounts:
		var cyl := CylinderMesh.new()
		cyl.top_radius = p.wheel_radius
		cyl.bottom_radius = p.wheel_radius
		cyl.height = 0.045
		cyl.material = mat
		var wheel := MeshInstance3D.new()
		wheel.mesh = cyl
		wheel.position = Vector3(mount.x, p.wheel_radius, mount.z)
		# Axle along X; omni wheels sit at the corners with axles pointing at the centre.
		var axle_yaw := atan2(-mount.z, mount.x) if p.kind == ChassisProfile.Kind.OMNI else 0.0
		wheel.rotation = Vector3(0.0, axle_yaw, PI * 0.5)
		_wheels_root.add_child(wheel)


func _apply_team_color() -> void:
	var mat := StandardMaterial3D.new()
	var c := TEAM_COLORS[clampi(team, 0, 1)]
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 2.0
	for strip in $Visual/LightStrips.get_children():
		(strip as MeshInstance3D).material_override = mat
