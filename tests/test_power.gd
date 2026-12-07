extends TestCase
## Chassis power buffer and cut-off (Events Manual 3.3.1.4), limiter and supercap.

const DT := 1.0 / 120.0
const INFANTRY := preload("res://rules/robot_profiles/infantry.tres")


func _power(limiter: bool, supercap_j := 0.0) -> PowerSystem:
	var p := PowerSystem.new()
	var rules := RulesConfig.get_default()
	p.configure(rules, rules.infantry, INFANTRY, limiter, supercap_j)
	return p


func _run(p: PowerSystem, seconds: float, chassis_w: float, boost := false) -> void:
	for i in roundi(seconds / DT):
		p.step(DT, chassis_w, boost)


func test_buffer_starts_full() -> void:
	check_near(_power(false).buffer_j, 60.0, 1e-9, "buffer at start")


func test_at_the_limit_the_buffer_holds() -> void:
	var p := _power(false)
	_run(p, 5.0, 120.0)
	check_near(p.buffer_j, 60.0, 1e-6, "buffer after 5 s at 120 W")
	check_eq(p.cutoff_count, 0, "cut-offs")


func test_180w_empties_60j_in_one_second() -> void:
	# (180 - 120) W * 0.1 s = 6 J per 10 Hz check, so 10 checks empty 60 J.
	var p := _power(false)
	_run(p, 0.95, 180.0)
	check_eq(p.cutoff_count, 0, "no cut-off after 9 checks")
	check_near(p.buffer_j, 6.0, 1e-6, "buffer after 9 checks")
	_run(p, 0.1, 180.0)
	check_eq(p.cutoff_count, 1, "cut-off on the 10th check")
	check(not p.is_chassis_powered(), "chassis is off")


func test_cutoff_lasts_five_seconds() -> void:
	var p := _power(false)
	_run(p, 1.05, 180.0)
	check(not p.is_chassis_powered(), "cut off after 1 s")
	_run(p, 4.9, 180.0)
	check(not p.is_chassis_powered(), "still off 4.95 s later")
	_run(p, 0.2, 0.0)
	check(p.is_chassis_powered(), "back on after 5 s")
	check_eq(p.cutoff_count, 1, "one cut-off")


func test_buffer_never_exceeds_its_limit() -> void:
	var p := _power(false)
	_run(p, 2.0, 0.0)
	check_near(p.buffer_j, 60.0, 1e-9, "buffer capped at 60 J")


func test_limiter_never_lets_the_buffer_run_out() -> void:
	var p := _power(true)
	for i in 1200:
		p.step(DT, p.allowed_chassis_w(false), false)
	check_eq(p.cutoff_count, 0, "cut-offs with the limiter on")
	check(p.buffer_j >= 9.0, "buffer stays near the reserve (got %.2f J)" % p.buffer_j)


func test_supercap_covers_boost_and_recharges() -> void:
	var p := _power(true, 1000.0)
	check_near(p.cap_energy_j, 1000.0, 1e-9, "cap starts full")
	_run(p, 2.0, 300.0, true)
	check_eq(p.cutoff_count, 0, "boosting from the cap leaves the buffer alone")
	check(p.supply_w <= 120.0 + 1e-6, "supply stays under the limit while boosting")
	var used := 1000.0 - p.cap_energy_j
	check_near(used, (300.0 - 116.0) * 2.0, 1.0, "cap supplies everything above the supply target")
	_run(p, 3.0, 20.0)
	check(p.cap_energy_j > 1000.0 - used + 200.0, "cap recharges from spare supply power")
	check(p.supply_w <= 120.0 + 1e-6, "charging stays under the limit")


func test_supercap_is_capped_by_the_rules() -> void:
	check_near(_power(true, 5000.0).cap_capacity_j, 2000.0, 1e-9, "Specs S6 limit")
