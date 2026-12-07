class_name PowerSystem
extends RefCounted
## Chassis power: the referee's buffer check (Events Manual 3.3.1.4) plus the robot-side
## parts teams build themselves, a firmware power limiter and an optional supercap bank.
##
## Referee, every 1 / power_check_hz seconds:
##     Z -= (Pr - Pl) * period
##     if Z <= 0: Z = 0 and the chassis is powered off for power_cutoff_s
##     elif Z > Q: Z = Q
## Pr is the power drawn from the supply at that instant: chassis use not covered by the
## supercap, plus supercap charging. While the chassis is cut off nothing is drawn.

var limit_w := 0.0
var buffer_max_j := 0.0
var check_period_s := 0.1
var cutoff_duration_s := 0.0

var limiter_enabled := true
var limiter_reserve_j := 0.0
var limiter_spend_rate := 0.0

var cap_capacity_j := 0.0
var boost_power_w := 0.0
var cap_charge_w := 0.0
var cap_supply_margin_w := 0.0

# State
var buffer_j := 0.0
var cap_energy_j := 0.0
var cutoff_left_s := 0.0
var cutoff_count := 0
## Pr: what the referee measures, W.
var supply_w := 0.0
var from_cap_w := 0.0
var charge_w := 0.0
var _clock := 0.0


func configure(rules: RulesConfig, robot_rules: RobotRules, profile: RobotProfile, limiter: bool, supercap_j: float) -> void:
	limit_w = robot_rules.chassis_power_limit_w
	buffer_max_j = rules.buffer_energy_j
	check_period_s = 1.0 / rules.power_check_hz
	cutoff_duration_s = rules.power_cutoff_s
	limiter_enabled = limiter
	limiter_reserve_j = profile.limiter_reserve_j
	limiter_spend_rate = profile.limiter_spend_rate
	cap_capacity_j = clampf(supercap_j, 0.0, rules.supercap_max_nominal_j)
	boost_power_w = profile.boost_power_w
	cap_charge_w = profile.cap_charge_w
	cap_supply_margin_w = profile.cap_supply_margin_w
	reset()


## Full buffer and supercap, no cut-off. Cut-off count is kept (it is run statistics).
func reset() -> void:
	buffer_j = buffer_max_j
	cap_energy_j = cap_capacity_j
	cutoff_left_s = 0.0
	supply_w = 0.0
	from_cap_w = 0.0
	charge_w = 0.0
	_clock = 0.0


func is_chassis_powered() -> bool:
	return cutoff_left_s <= 0.0


func has_supercap() -> bool:
	return cap_capacity_j > 0.0


## Most chassis power the robot's firmware lets the motors draw right now, W.
func allowed_chassis_w(boost: bool) -> float:
	if not is_chassis_powered():
		return 0.0
	if not limiter_enabled:
		return INF
	var allowed := limit_w + maxf(0.0, buffer_j - limiter_reserve_j) * limiter_spend_rate
	if boost and cap_energy_j > 0.0:
		allowed = maxf(allowed, boost_power_w)
	return allowed


## Advance by dt with the motors drawing chassis_w. Runs the referee check at its own rate.
func step(dt: float, chassis_w: float, boost: bool) -> void:
	from_cap_w = 0.0
	charge_w = 0.0
	if not is_chassis_powered():
		supply_w = 0.0
	else:
		if has_supercap():
			var supply_target := limit_w - cap_supply_margin_w
			if boost and cap_energy_j > 0.0:
				from_cap_w = clampf(chassis_w - supply_target, 0.0, cap_energy_j / dt)
			elif cap_energy_j < cap_capacity_j:
				charge_w = clampf(supply_target - chassis_w, 0.0, cap_charge_w)
				charge_w = minf(charge_w, (cap_capacity_j - cap_energy_j) / dt)
			cap_energy_j = clampf(cap_energy_j + (charge_w - from_cap_w) * dt, 0.0, cap_capacity_j)
		supply_w = chassis_w - from_cap_w + charge_w
	if cutoff_left_s > 0.0:
		cutoff_left_s = maxf(0.0, cutoff_left_s - dt)
	_clock += dt
	while _clock >= check_period_s - 1e-9:
		_clock -= check_period_s
		_referee_check()


func _referee_check() -> void:
	buffer_j -= (supply_w - limit_w) * check_period_s
	if buffer_j <= 0.0:
		buffer_j = 0.0
		if cutoff_left_s <= 0.0:
			cutoff_left_s = cutoff_duration_s
			cutoff_count += 1
	elif buffer_j > buffer_max_j:
		buffer_j = buffer_max_j
