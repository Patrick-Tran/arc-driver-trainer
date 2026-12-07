class_name GimbalModel
extends RefCounted
## Yaw and pitch motors chasing target angles, limited in speed and acceleration.
## Yaw is held in the world frame (IMU-stabilised), so the turret keeps its heading while
## the chassis turns or spins. Pitch is relative to the chassis.

## World yaw, rad (+ = left / counter-clockwise from above).
var yaw := 0.0
## Rad, + = up.
var pitch := 0.0
var yaw_rate := 0.0
var pitch_rate := 0.0
var target_yaw := 0.0
var target_pitch := 0.0

var yaw_max_rate := 15.0
var yaw_max_accel := 300.0
var pitch_max_rate := 10.0
var pitch_max_accel := 200.0
var pitch_min := deg_to_rad(-20.0)
var pitch_max := deg_to_rad(30.0)
var response := 60.0


func configure(p: RobotProfile) -> void:
	yaw_max_rate = deg_to_rad(p.yaw_max_rate_dps)
	yaw_max_accel = deg_to_rad(p.yaw_max_accel_dps2)
	pitch_max_rate = deg_to_rad(p.pitch_max_rate_dps)
	pitch_max_accel = deg_to_rad(p.pitch_max_accel_dps2)
	pitch_min = deg_to_rad(p.pitch_min_deg)
	pitch_max = deg_to_rad(p.pitch_max_deg)
	response = p.gimbal_response


func reset(world_yaw: float) -> void:
	yaw = world_yaw
	target_yaw = world_yaw
	pitch = 0.0
	target_pitch = 0.0
	yaw_rate = 0.0
	pitch_rate = 0.0


## Move the targets by an aim input (radians).
func add_input(delta: Vector2) -> void:
	# Keep the target within half a turn of the gimbal so it never unwinds the long way.
	target_yaw = yaw + clampf(target_yaw + delta.x - yaw, -PI, PI)
	target_pitch = clampf(target_pitch + delta.y, pitch_min, pitch_max)


func step(dt: float) -> void:
	yaw_rate = _track(target_yaw - yaw, yaw_rate, yaw_max_rate, yaw_max_accel, dt)
	yaw += yaw_rate * dt
	pitch_rate = _track(target_pitch - pitch, pitch_rate, pitch_max_rate, pitch_max_accel, dt)
	pitch = clampf(pitch + pitch_rate * dt, pitch_min, pitch_max)
	# Keep the numbers small without changing the direction.
	if absf(yaw) > TAU * 4.0:
		var turns := TAU * roundf(yaw / TAU)
		yaw -= turns
		target_yaw -= turns


## Rate command that brakes in time to stop on target. The braking limit is the
## discrete-time form of sqrt(2 * a * e): decelerating by a*dt each tick from that speed
## covers the remaining error, so overshoot stays under a*dt*dt/8 (about 0.15 deg with
## the default build).
func _track(error: float, rate: float, max_rate: float, max_accel: float, dt: float) -> float:
	var e := absf(error)
	var dv := max_accel * dt
	var braking := dv * (sqrt(1.0 + 8.0 * e / (dt * dv)) - 1.0) * 0.5
	var speed := minf(minf(e * response, max_rate), braking)
	return move_toward(rate, signf(error) * speed, dv)
