extends TestCase
## Physics simulations of the robot in the real arena (Jolt, 120 Hz).

const ROBOT_SCENE := preload("res://scenes/robot/robot.tscn")
const INFANTRY := preload("res://rules/robot_profiles/infantry.tres")
## Open lane across the arena, clear of both bunkers, facing +X (yaw -90 deg).
const LANE_START := Vector3(-2.0, 0.0, 1.0)
const FACE_EAST := -PI * 0.5


func _robot(kind: String, pos: Vector3 = LANE_START, yaw: float = FACE_EAST, limiter := true) -> ArcRobot:
	var world := Node3D.new()
	add_child(world)
	ArenaBuilder.build_arc_1v1(world, RulesConfig.get_default())
	var r := ROBOT_SCENE.instantiate() as ArcRobot
	r.robot_profile = INFANTRY
	r.chassis_profile = ChassisProfile.for_kind(kind)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	r.spawn_transform = xf
	r.transform = xf
	r.drive_mode = ArcRobot.DriveMode.CHASSIS
	r.configure_power(limiter, 0.0)
	r.controller = FixedController.new()
	world.add_child(r)
	return r


func _command(r: ArcRobot) -> RobotCommand:
	return (r.controller as FixedController).command


func _lateral_speed(r: ArcRobot) -> float:
	return r.linear_velocity.dot(-r.global_basis.x)


func test_robot_settles_on_four_wheels() -> void:
	var r := _robot("mecanum")
	await wait_ticks(120)
	check_eq(r.wheel_contacts, 4, "wheel contacts")
	check_near(r.global_position.y, 0.0, 0.01, "rests with its origin on the floor")
	check(r.global_basis.y.dot(Vector3.UP) > 0.999, "upright")
	check(r.linear_velocity.length() < 0.02, "at rest (%.3f m/s)" % r.linear_velocity.length())


func test_mecanum_drives_forward() -> void:
	var r := _robot("mecanum")
	await wait_ticks(30)
	_command(r).move = Vector2(0, 1)
	await wait_ticks(180)
	var travelled := r.global_position.x - LANE_START.x
	check(travelled > 1.5, "travelled %.2f m forward in 1.5 s" % travelled)
	check(absf(r.global_position.z - LANE_START.z) < 0.1, "kept its line (z drift %.3f)" % (r.global_position.z - LANE_START.z))
	check(r.global_basis.y.dot(Vector3.UP) > 0.98, "stayed upright")
	check_eq(r.power.cutoff_count, 0, "no power cut-off with the limiter on")


func test_mecanum_strafes_slower_than_forward() -> void:
	var fwd := _robot("mecanum", LANE_START)
	# Faces +Z (yaw 180 deg), so strafing right moves along -X, across the open top lane.
	var side := _robot("mecanum", Vector3(2.0, 0.0, -1.6), PI)
	await wait_ticks(30)
	_command(fwd).move = Vector2(0, 1)
	_command(side).move = Vector2(1, 0)
	# Peak speeds, so a robot reaching the far wall does not spoil the comparison.
	var fwd_peak := 0.0
	var side_peak := 0.0
	for i in 240:
		await wait_ticks(1)
		fwd_peak = maxf(fwd_peak, fwd.planar_speed)
		side_peak = maxf(side_peak, side.planar_speed)
	check(fwd_peak > side_peak + 0.2, "forward peak %.2f m/s vs strafe peak %.2f m/s" % [fwd_peak, side_peak])
	check(side_peak > 1.0, "strafe still reaches %.2f m/s" % side_peak)


func test_tank_turns_instead_of_sliding_sideways() -> void:
	# Robot-centric, stick right: the tank turns to face south and drives; it never slides.
	var r := _robot("tank", Vector3(-2.0, 0.0, -1.0))
	r.drive_mode = ArcRobot.DriveMode.ROBOT
	await wait_ticks(30)
	_command(r).move = Vector2(1, 0)
	var worst_slide := 0.0
	var worst_slide_lined_up := 0.0
	var peak_speed := 0.0
	for i in 180:
		await wait_ticks(1)
		var slide := absf(_lateral_speed(r))
		worst_slide = maxf(worst_slide, slide)
		if ArcRobot.forward_of_yaw(ArcRobot.yaw_of(r.global_transform)).dot(Vector3.BACK) > 0.99:
			worst_slide_lined_up = maxf(worst_slide_lined_up, slide)
		peak_speed = maxf(peak_speed, r.planar_speed)
	check(worst_slide < 0.2, "max sideways speed while turning %.3f m/s" % worst_slide)
	check(worst_slide_lined_up < 0.05, "max sideways speed once lined up %.3f m/s" % worst_slide_lined_up)
	check(peak_speed > 1.0, "drives off at %.2f m/s" % peak_speed)
	var heading := ArcRobot.forward_of_yaw(ArcRobot.yaw_of(r.global_transform))
	check(heading.dot(Vector3.BACK) > 0.95, "now faces south (+Z)")


func test_tank_chassis_mode_is_arcade_steering() -> void:
	var r := _robot("tank")
	await wait_ticks(30)
	_command(r).move = Vector2(1, 0)
	await wait_ticks(120)
	check(r.angular_velocity.y < -2.0, "stick right turns right (%.2f rad/s)" % r.angular_velocity.y)
	check(r.planar_speed < 0.2, "turns on the spot (%.2f m/s)" % r.planar_speed)


func test_spin_keeps_the_gimbal_on_target() -> void:
	var r := _robot("omni", Vector3(0.0, 0.0, 1.5))
	await wait_ticks(30)
	var aim_yaw := r.gimbal.yaw
	_command(r).spin = true
	await wait_ticks(360)
	var spin_rate := r.angular_velocity.dot(Vector3.UP)
	check(spin_rate > 5.0, "chassis spins at %.1f rad/s" % spin_rate)
	check(absf(wrapf(r.gimbal.yaw - aim_yaw, -PI, PI)) < deg_to_rad(1.0), "gimbal holds its world heading")
	var turret_yaw := ArcRobot.yaw_of(r.get_node("GimbalYaw").global_transform)
	check(absf(wrapf(turret_yaw - aim_yaw, -PI, PI)) < deg_to_rad(5.0), "turret node points at the target (off by %.1f deg)" % rad_to_deg(absf(wrapf(turret_yaw - aim_yaw, -PI, PI))))


func test_no_limiter_full_throttle_gets_cut_off() -> void:
	var r := _robot("mecanum", LANE_START, FACE_EAST, false)
	await wait_ticks(30)
	_command(r).move = Vector2(0, 1)
	await wait_ticks(120)
	check(r.power.cutoff_count >= 1, "flat-out acceleration without a limiter empties the 60 J buffer")


func test_wall_stops_the_robot() -> void:
	# Drive north into the perimeter wall at z = -2.5 for 3 s.
	var r := _robot("swerve", Vector3(1.8, 0.0, -1.0), 0.0)
	await wait_ticks(30)
	_command(r).move = Vector2(0, 1)
	await wait_ticks(360)
	check(r.global_position.z > -2.5 + 0.25, "stays inside the wall (z = %.3f)" % r.global_position.z)
	check(r.global_basis.y.dot(Vector3.UP) > 0.95, "did not climb or flip")


func test_reset_returns_to_spawn() -> void:
	var r := _robot("mecanum")
	await wait_ticks(30)
	_command(r).move = Vector2(0, 1)
	await wait_ticks(120)
	_command(r).move = Vector2.ZERO
	r.reset_to_spawn()
	await wait_ticks(2)
	check(r.global_position.distance_to(LANE_START) < 0.02, "back at spawn")
