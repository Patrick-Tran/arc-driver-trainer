class_name ChassisProfile
extends Resource
## Feel of one drivetrain type. These are tuning values, not rules: the manuals do not
## specify drivetrain performance (README, Assumptions). Values live in rules/robot_profiles/chassis/*.tres.

enum Kind { MECANUM, OMNI, SWERVE, TANK }

const PATHS := {
	"mecanum": "res://rules/robot_profiles/chassis/mecanum.tres",
	"omni": "res://rules/robot_profiles/chassis/omni.tres",
	"swerve": "res://rules/robot_profiles/chassis/swerve.tres",
	"tank": "res://rules/robot_profiles/chassis/tank.tres",
}

@export var display_name := ""
@export var kind := Kind.MECANUM
@export_multiline var notes := ""

@export_group("Speed")
## Top speed forward/back along the robot's X axis, m/s.
@export var max_speed_forward := 0.0
## Top sideways speed, m/s. 0 = cannot strafe.
@export var max_speed_lateral := 0.0
## Fastest turn while following the gimbal, rad/s.
@export var max_yaw_rate := 0.0
## Target turn rate while spinning, rad/s.
@export var spin_yaw_rate := 0.0

@export_group("Grip")
## Share of floor friction usable as drive force forward/back (0-1).
@export var grip_forward := 0.0
## Share usable sideways under power (0 = none).
@export var grip_lateral := 0.0
## Share usable for turning.
@export var grip_yaw := 0.0
## Unpowered sideways friction (tracks, swerve wheels). Costs no power.
@export var passive_lateral_grip := 0.0
## Rolling resistance coefficient.
@export var rolling_resistance := 0.0

@export_group("Response")
## Firmware speed loop gain, 1/s.
@export var velocity_gain := 0.0
## Firmware turn-rate loop gain, 1/s.
@export var yaw_rate_gain := 0.0
## Swerve module steering speed, rad/s. 0 = not a swerve.
@export var module_steer_rate := 0.0

@export_group("Power")
## Mechanical power out / electrical power in.
@export var efficiency := 0.0
## Extra cost of sideways motion (mecanum rollers). 1 = none.
@export var lateral_power_factor := 0.0
## Extra cost of turning (tank skid). 1 = none.
@export var yaw_power_factor := 0.0
## Motor heating loss, W per N^2 of drive force.
@export var copper_loss := 0.0
## Electronics and motor idle draw, W.
@export var idle_power := 0.0

@export_group("Geometry")
@export var wheel_radius := 0.0
## Wheel contact points sit at (+/-inset, +/-inset) from the centre, m.
@export var wheel_inset := 0.0


static func for_kind(kind_name: String) -> ChassisProfile:
	var path: String = PATHS.get(kind_name, PATHS["mecanum"])
	return load(path) as ChassisProfile


func can_strafe() -> bool:
	return max_speed_lateral > 0.0
