extends TestCase
## Stick curves, binding text, settings file.


func test_inside_the_dead_zone_is_zero() -> void:
	check_eq(StickCurves.radial(Vector2(0.05, 0.05), 0.1, 0.04, 1.0), Vector2.ZERO, "small deflection")


func test_full_deflection_is_full_output() -> void:
	check_near(StickCurves.radial(Vector2(1, 0), 0.1, 0.04, 2.0).length(), 1.0, 1e-6, "full right")
	check_near(StickCurves.radial(Vector2(0.97, 0), 0.1, 0.04, 2.0).length(), 1.0, 1e-6, "outer dead zone")


func test_curve_is_monotonic_and_keeps_direction() -> void:
	var last := -1.0
	for i in 101:
		var v := StickCurves.radial(Vector2(i / 100.0, 0.0), 0.1, 0.04, 2.0).x
		check(v >= last, "output never decreases (at %d%%)" % i)
		last = v
	var d := Vector2(0.5, -0.3)
	check_near(StickCurves.radial(d, 0.1, 0.04, 2.0).angle(), d.angle(), 1e-6, "direction kept")


func test_default_bindings_all_parse() -> void:
	var defaults := Settings.default_bindings()
	for action: String in defaults:
		for desc: String in defaults[action]:
			check(Binding.parse(desc).kind != Binding.Kind.NONE, "%s: %s" % [action, desc])


func test_bad_bindings_are_ignored() -> void:
	check_eq(Binding.parse("key:NotAKey").kind, Binding.Kind.NONE, "unknown key")
	check_eq(Binding.parse("joy_button:nope").kind, Binding.Kind.NONE, "unknown button")
	check_eq(Binding.parse("garbage").kind, Binding.Kind.NONE, "no prefix")


func test_playstation_labels() -> void:
	check_eq(Binding.parse("joy_axis:trigger_right").label(), "R2", "R2")
	check_eq(Binding.parse("joy_button:start").label(), "Options", "Options")


func test_settings_round_trip() -> void:
	var path := "user://test_settings_roundtrip.cfg"
	var before_sens := Settings.mouse_deg_per_count
	var before_fire: Array = Settings.bindings["fire"]
	Settings.mouse_deg_per_count = 0.123
	Settings.bindings["fire"] = ["key:F"]
	Settings.save_settings(path)
	Settings.mouse_deg_per_count = 0.5
	Settings.bindings["fire"] = ["mouse:1"]
	Settings.load_settings(path)
	check_near(Settings.mouse_deg_per_count, 0.123, 1e-9, "sensitivity restored")
	check_eq(Settings.bindings["fire"], ["key:F"], "binding restored")
	Settings.mouse_deg_per_count = before_sens
	Settings.bindings["fire"] = before_fire
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
