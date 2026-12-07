class_name DriveModel
extends RefCounted
## Chassis-level drive model shared by every drivetrain type.
##
## Each physics tick the firmware speed loop asks for a force and a turning torque; floor
## grip limits what the wheels can deliver (forward, sideways and turning grip differ per
## chassis); the power limiter may scale the request down; and the electrical power is
## worked out for the referee's power check.
##
## Individual wheels and rollers are not simulated. A force-level model gives the right
## feel, keeps the physics stable, and produces the power numbers the referee needs.

## Distance from the centre at which turning grip acts, m.
const YAW_RADIUS := 0.25


class Output:
	## Drive force in the chassis frame (x forward, y left), N.
	var force := Vector2.ZERO
	## Turning torque (+ = left), N*m.
	var torque := 0.0
	## Per part (forward, sideways, turning): true if it pushes along the motion and so
	## costs power. Only these parts are scaled by the power limiter; braking parts are
	## always applied, so a power-limited robot can still stop hard.
	var driving: Array[bool] = [true, true, true]
	## Mechanical power of the driving parts at the full request, W.
	var mech_power := 0.0
	## Motor heating loss of the driving parts at the full request, W.
	var copper_scaled := 0.0
	## Motor heating loss of the braking parts, W.
	var copper_fixed := 0.0


var profile: ChassisProfile
## Swerve module heading in the chassis frame, rad (+ = left of forward).
var module_angle := 0.0


func _init(chassis: ChassisProfile) -> void:
	profile = chassis


## v_cmd / w_cmd: wanted chassis-frame velocity (m/s) and turn rate (rad/s).
## v / w: current ones. normal_n: total wheel load, N. mu: floor friction.
func compute(v_cmd: Vector2, w_cmd: float, v: Vector2, w: float, normal_n: float, mu: float, mass: float, inertia: float, dt: float) -> Output:
	var out := Output.new()
	if normal_n <= 1.0:
		return out
	var p := profile
	var f := (v_cmd - v) * (mass * p.velocity_gain)
	if not p.can_strafe():
		f.y = 0.0
	var t := (w_cmd - w) * inertia * p.yaw_rate_gain
	if p.module_steer_rate > 0.0:
		f = _steer_modules(f, dt)
	# Grip ellipse: forward, sideways and turning share the same tyre friction.
	var grip := mu * normal_n
	var fx_max := maxf(p.grip_forward * grip, 1e-3)
	var t_max := maxf(p.grip_yaw * grip * YAW_RADIUS, 1e-3)
	var usage := (f.x / fx_max) ** 2 + (t / t_max) ** 2
	if p.can_strafe():
		var fy_max := maxf(p.grip_lateral * grip, 1e-3)
		usage += (f.y / fy_max) ** 2
	if usage > 1.0:
		var k := 1.0 / sqrt(usage)
		f *= k
		t *= k
	out.force = f
	out.torque = t
	out.driving = [f.x * v.x >= 0.0, f.y * v.y >= 0.0, t * w >= 0.0]
	# Mechanical power and heating loss per part, with mecanum / skid penalties.
	var mech: Array[float] = [f.x * v.x, f.y * v.y * p.lateral_power_factor, t * w * p.yaw_power_factor]
	var effort: Array[float] = [f.x, f.y * p.lateral_power_factor, t / YAW_RADIUS * p.yaw_power_factor]
	for i in 3:
		var heat := p.copper_loss * effort[i] * effort[i]
		if out.driving[i]:
			out.mech_power += mech[i]
			out.copper_scaled += heat
		else:
			out.copper_fixed += heat
	return out


## Drive force after the power limiter scaled the driving parts by s (0-1).
func scaled_force(out: Output, s: float) -> Vector2:
	return Vector2(out.force.x * (s if out.driving[0] else 1.0), out.force.y * (s if out.driving[1] else 1.0))


func scaled_torque(out: Output, s: float) -> float:
	return out.torque * (s if out.driving[2] else 1.0)


## Electrical chassis power when the driving parts are scaled by s (0-1), W.
## Braking returns no energy (assumption, README).
func power_at(out: Output, s: float) -> float:
	return out.mech_power * s / profile.efficiency + out.copper_scaled * s * s + out.copper_fixed + profile.idle_power


## Largest scale in [0, 1] that keeps the chassis at or below allowed_w.
func scale_for(out: Output, allowed_w: float) -> float:
	if power_at(out, 1.0) <= allowed_w:
		return 1.0
	var a := out.copper_scaled
	var b := out.mech_power / profile.efficiency
	var c := out.copper_fixed + profile.idle_power - allowed_w
	if c >= 0.0:
		return 0.0
	if a < 1e-9:
		return clampf(-c / maxf(b, 1e-9), 0.0, 1.0)
	return clampf((-b + sqrt(b * b - 4.0 * a * c)) / (2.0 * a), 0.0, 1.0)


## Forces that need no motor power: rolling resistance, and the sideways grip of tracks
## or swerve wheels. Returns (forward N, left N, turning N*m) in the chassis frame.
func passive(v: Vector2, w: float, normal_n: float, mu: float, mass: float, dt: float) -> Vector3:
	if normal_n <= 1.0:
		return Vector3.ZERO
	var p := profile
	var rr := p.rolling_resistance * normal_n
	# Mecanum rollers resist sideways rolling more than forward rolling.
	var f := Vector2(-_soft_sign(v.x, 0.05) * rr, -_soft_sign(v.y, 0.05) * rr * p.lateral_power_factor)
	var t := -_soft_sign(w, 0.2) * rr * YAW_RADIUS
	if p.passive_lateral_grip > 0.0:
		var axis := Vector2(0.0, 1.0)
		if p.module_steer_rate > 0.0:
			axis = Vector2(-sin(module_angle), cos(module_angle))
		var slip := v.dot(axis)
		var limit := p.passive_lateral_grip * mu * normal_n
		f -= axis * clampf(mass * slip / dt * 0.5, -limit, limit)
	return Vector3(f.x, f.y, t)


func _steer_modules(f: Vector2, dt: float) -> Vector2:
	if f.length() < 1.0:
		return f
	var want := atan2(f.y, f.x)
	# A module can drive backwards, so it never needs to turn more than 90 degrees.
	var diff := wrapf(want - module_angle, -PI * 0.5, PI * 0.5)
	var max_step := profile.module_steer_rate * dt
	module_angle = wrapf(module_angle + clampf(diff, -max_step, max_step), -PI, PI)
	var dir := Vector2(cos(module_angle), sin(module_angle))
	return dir * f.dot(dir)


static func _soft_sign(x: float, width: float) -> float:
	return clampf(x / width, -1.0, 1.0)
