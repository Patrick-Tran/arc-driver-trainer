extends TestCase
## rules.tres: every number has a manual section and matches the manuals.

const ROBOT_SKIP: PackedStringArray = ["display_name", "sources"]


func test_rules_file_loads() -> void:
	var rules := RulesConfig.get_default()
	check(rules != null, "rules.tres loads as RulesConfig")
	check(rules.infantry != null and rules.sentry != null, "infantry and sentry blocks exist")


func test_every_rule_has_a_manual_section() -> void:
	var rules := RulesConfig.get_default()
	var missing := RulesConfig.missing_sources(rules, RulesConfig.NON_RULE_PROPERTIES)
	check(missing.is_empty(), "rules without a source: " + ", ".join(missing))
	for key in ["infantry", "sentry"]:
		var r := rules.robot(key)
		var m := RulesConfig.missing_sources(r, ROBOT_SKIP)
		check(m.is_empty(), "%s rules without a source: %s" % [key, ", ".join(m)])


func test_every_rule_is_set_in_the_file() -> void:
	# Script defaults are zero on purpose, so a zero/empty value means rules.tres left it out.
	var rules := RulesConfig.get_default()
	var targets := {"rules": [rules, RulesConfig.NON_RULE_PROPERTIES], "infantry": [rules.infantry, ROBOT_SKIP], "sentry": [rules.sentry, ROBOT_SKIP]}
	for label: String in targets:
		var res: Resource = targets[label][0]
		for prop in RulesConfig.rule_properties(res, targets[label][1]):
			var value: Variant = res.get(prop)
			var empty: bool = value == type_convert(null, typeof(value)) or (value is PackedVector2Array and (value as PackedVector2Array).is_empty()) or (value is PackedStringArray and (value as PackedStringArray).is_empty())
			check(not empty, "%s.%s is not set in rules.tres" % [label, prop])


func test_infantry_matches_the_manual() -> void:
	var r := RulesConfig.get_default().infantry
	check_eq(r.max_hp, 200, "HP (Events 4.1.1)")
	check_eq(r.chassis_power_limit_w, 120.0, "power limit")
	check_eq(r.barrel_heat_limit, 80.0, "heat limit")
	check_eq(r.barrel_cooling_per_s, 12.0, "cooling")
	check_eq(r.projectile_speed_limit_mps, 25.0, "speed limit")
	check_eq(r.projectile_allowance, 200, "allowance")
	check_eq(r.max_mass_kg, 28.0, "mass (Specs 2.4.3)")
	check_eq(r.storage_size_mm, Vector3(600, 600, 600), "storage size")


func test_sentry_matches_the_sentry_tournament() -> void:
	var r := RulesConfig.get_default().sentry
	check_eq(r.max_hp, 400, "HP")
	check_eq(r.chassis_power_limit_w, 120.0, "power limit (Events 5.1.1)")
	check_eq(r.barrel_heat_limit, 260.0, "heat limit")
	check_eq(r.barrel_cooling_per_s, 30.0, "cooling")
	check_eq(r.projectile_allowance, 250, "allowance (Events 5.1.1)")


func test_shared_rules_match_the_manual() -> void:
	var rules := RulesConfig.get_default()
	check_eq(rules.battle_duration_s, 120.0, "battle length")
	check_eq(rules.buffer_energy_j, 60.0, "buffer energy")
	check_eq(rules.power_cutoff_s, 5.0, "cut-off")
	check_eq(rules.damage_per_17mm_hit, 20, "damage per hit")
	check_eq(rules.hit_min_normal_speed_mps, 12.0, "hit threshold")
	check_eq(rules.heat_per_17mm_shot, 10.0, "heat per shot")
	check_eq(rules.heal_fraction_of_damage, 0.5, "heal")
	check_eq(rules.win_order.size(), 7, "seven win criteria (Events 4.4)")


func test_bunkers_are_one_metre_long_and_mirrored() -> void:
	var rules := RulesConfig.get_default()
	for seg in ArenaBuilder.bunker_segments(rules):
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		check_near(a.distance_to(b) * 1000.0, rules.bunker_size_mm.x, 0.5, "bunker length from Fig. 4-3 end points")
	var segs := ArenaBuilder.bunker_segments(rules)
	var a_mid: Vector3 = (segs[0][0] + segs[0][1]) * 0.5
	var b_mid: Vector3 = (segs[1][0] + segs[1][1]) * 0.5
	check(a_mid.is_equal_approx(-b_mid), "bunkers are point-symmetric about the centre")
	check_near(a_mid.x, -0.8, 1e-6, "bunker A centre x")
	check_near(a_mid.z, -0.05, 1e-6, "bunker A centre z")


func test_built_arena_matches_the_rules() -> void:
	var rules := RulesConfig.get_default()
	var root := Node3D.new()
	var arena := ArenaBuilder.build_arc_1v1(root, rules)
	var half := rules.arena_size_mm.x / 2000.0
	for wall_name in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
		var wall := arena.get_node(wall_name) as StaticBody3D
		var box := (wall.get_child(0) as CollisionShape3D).shape as BoxShape3D
		# Inner face of each wall lies on the edge of the 5 m x 5 m playing area (Events 4.2).
		var inner := absf(wall.position.x) + absf(wall.position.z) - minf(box.size.x, box.size.z) * 0.5
		check_near(inner, half, 1e-6, "%s inner face on the arena edge" % wall_name)
		check_near(wall.physics_material_override.friction, rules.wall_friction, 1e-6, "%s friction from rules.tres" % wall_name)
	var expected := Vector3(rules.bunker_size_mm.z, rules.bunker_size_mm.y, rules.bunker_size_mm.x) / 1000.0
	for bunker_name in ["BunkerA", "BunkerB"]:
		var bunker := arena.get_node(bunker_name) as StaticBody3D
		var box := (bunker.get_child(0) as CollisionShape3D).shape as BoxShape3D
		check(box.size.is_equal_approx(expected), "%s collider is 170 x 422 x 1000 mm (Fig. 4-4)" % bunker_name)
		check_near(bunker.position.y, expected.y * 0.5, 1e-6, "%s sits on the floor" % bunker_name)
		check_near(bunker.physics_material_override.friction, rules.wall_friction, 1e-6, "%s friction from rules.tres" % bunker_name)
	root.free()


func test_spawns_face_the_centre() -> void:
	var rules := RulesConfig.get_default()
	for team in 2:
		var xf := ArenaBuilder.spawn_transform(rules, team)
		var to_centre := (-xf.origin).normalized()
		check(ArcRobot.forward_of_yaw(ArcRobot.yaw_of(xf)).dot(to_centre) > 0.999, "team %d faces the centre" % team)
		check_near(absf(xf.origin.x), 2.0, 1e-6, "team %d zone centre x" % team)
