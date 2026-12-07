extends TestCase
## Drive model maths, without physics.

const MASS := 25.0
const NORMAL := 25.0 * 9.8
const MU := 0.9
const INERTIA := 1.3
const DT := 1.0 / 120.0


func test_tank_cannot_push_sideways() -> void:
	var d := DriveModel.new(ChassisProfile.for_kind("tank"))
	var out := d.compute(Vector2(0, 2), 0.0, Vector2.ZERO, 0.0, NORMAL, MU, MASS, INERTIA, DT)
	check_near(out.force.y, 0.0, 1e-9, "tank sideways drive force")


func test_requests_stay_inside_the_grip_ellipse() -> void:
	for kind: String in ChassisProfile.PATHS:
		var p := ChassisProfile.for_kind(kind)
		var d := DriveModel.new(p)
		var out := d.compute(Vector2(5, 5), 20.0, Vector2.ZERO, 0.0, NORMAL, MU, MASS, INERTIA, DT)
		var grip := MU * NORMAL
		var usage := (out.force.x / (p.grip_forward * grip)) ** 2 + (out.torque / (p.grip_yaw * grip * DriveModel.YAW_RADIUS)) ** 2
		if p.can_strafe():
			usage += (out.force.y / (p.grip_lateral * grip)) ** 2
		check(usage <= 1.0001, "%s grip usage %.3f" % [kind, usage])


func test_power_scale_meets_the_allowance() -> void:
	var d := DriveModel.new(ChassisProfile.for_kind("mecanum"))
	var out := d.compute(Vector2(3, 0), 0.0, Vector2(1.5, 0), 0.0, NORMAL, MU, MASS, INERTIA, DT)
	check(d.power_at(out, 1.0) > 120.0, "full request is above 120 W")
	var s := d.scale_for(out, 120.0)
	check_near(d.power_at(out, s), 120.0, 0.01, "scaled request draws 120 W")


func test_mecanum_strafes_slower_than_it_drives() -> void:
	var p := ChassisProfile.for_kind("mecanum")
	check(p.max_speed_lateral < p.max_speed_forward, "lateral top speed")
	check(p.grip_lateral < p.grip_forward, "lateral grip")


func test_swerve_modules_take_time_to_turn() -> void:
	var d := DriveModel.new(ChassisProfile.for_kind("swerve"))
	d.compute(Vector2(2, 0), 0.0, Vector2.ZERO, 0.0, NORMAL, MU, MASS, INERTIA, DT)
	d.compute(Vector2(0, 2), 0.0, Vector2.ZERO, 0.0, NORMAL, MU, MASS, INERTIA, DT)
	check(absf(d.module_angle) < PI / 4.0, "modules still turning after one tick")
	for i in 24:
		d.compute(Vector2(0, 2), 0.0, Vector2.ZERO, 0.0, NORMAL, MU, MASS, INERTIA, DT)
	check_near(absf(d.module_angle), PI / 2.0, 0.01, "modules point sideways after 0.2 s")


func test_tank_has_passive_side_grip_and_omni_does_not() -> void:
	var tank := DriveModel.new(ChassisProfile.for_kind("tank")).passive(Vector2(0, 1), 0.0, NORMAL, MU, MASS, DT)
	var omni := DriveModel.new(ChassisProfile.for_kind("omni")).passive(Vector2(0, 1), 0.0, NORMAL, MU, MASS, DT)
	check(tank.y < -100.0, "tank resists sliding sideways (%.1f N)" % tank.y)
	check(absf(omni.y) < 20.0, "omni only has rolling resistance sideways (%.1f N)" % omni.y)


func test_gimbal_tracks_without_overshoot() -> void:
	var g := GimbalModel.new()
	g.configure(preload("res://rules/robot_profiles/infantry.tres"))
	g.reset(0.0)
	g.add_input(Vector2(0.5, 0.0))
	var peak := 0.0
	for i in 60:
		g.step(DT)
		peak = maxf(peak, g.yaw)
	check_near(g.yaw, 0.5, 1e-3, "reaches the target in 0.5 s")
	check(peak <= 0.5 + deg_to_rad(0.2), "overshoot under 0.2 deg (peak %.4f rad)" % peak)
	# A small aim correction should also settle quickly (mouse micro-adjustments).
	g.add_input(Vector2(0.01, 0.0))
	for i in 6:
		g.step(DT)
	check_near(g.yaw, 0.51, 1e-3, "a 0.6 deg correction settles within 50 ms")
	g.add_input(Vector2(0.0, 2.0))
	check_near(g.target_pitch, deg_to_rad(30.0), 1e-6, "pitch target clamped to +30 deg")
