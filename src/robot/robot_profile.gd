class_name RobotProfile
extends Resource
## Physical build of one robot: mass, suspension, gimbal, camera and power hardware.
## Rule limits (HP, power limit, heat...) live in rules/rules.tres. This holds the
## team-build choices the manuals leave open (README, Assumptions).

@export var display_name := ""
## Which RobotRules block of rules.tres applies.
@export_enum("infantry", "sentry") var rules_key: String = "infantry"

@export_group("Body")
## Must not exceed the rules' max mass.
@export var mass_kg := 0.0
## Relative to the robot origin (floor level, centre), m.
@export var center_of_mass := Vector3.ZERO
## Principal moments, kg*m^2.
@export var inertia := Vector3.ZERO

@export_group("Suspension")
## Height of the wheel mounts above the floor at rest, m.
@export var mount_height := 0.0
## Per wheel, N/m.
@export var spring_rate := 0.0
## Per wheel, N*s/m.
@export var damper_rate := 0.0
## Per wheel cap, N.
@export var max_wheel_force := 0.0

@export_group("Chassis control")
## How hard the chassis turns to face the gimbal, 1/s.
@export var follow_gain := 0.0

@export_group("Gimbal")
@export var yaw_max_rate_dps := 0.0
@export var yaw_max_accel_dps2 := 0.0
@export var pitch_max_rate_dps := 0.0
@export var pitch_max_accel_dps2 := 0.0
@export var pitch_min_deg := 0.0
@export var pitch_max_deg := 0.0
## Position loop gain, 1/s. Higher = tighter aim, less lag.
@export var gimbal_response := 0.0

@export_group("Camera")
@export var fpv_vertical_fov_deg := 0.0

@export_group("Power hardware")
## The firmware limiter keeps the buffer above this, J.
@export var limiter_reserve_j := 0.0
## How fast the limiter spends buffer above the reserve, 1/s.
@export var limiter_spend_rate := 0.0
## Total chassis power allowed while boosting from the supercap, W.
@export var boost_power_w := 0.0
## Most power the supercap board takes from the supply to recharge, W.
@export var cap_charge_w := 0.0
## Supply power the supercap board leaves unused as a safety margin, W.
@export var cap_supply_margin_w := 0.0
