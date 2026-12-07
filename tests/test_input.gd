extends TestCase
## Stick curves, binding text, the Input Map actions, settings file.
## Key presses and stick moves are simulated with Input.parse_input_event, so they go
## through Godot's Input Map exactly like a real controller.

const DT := 1.0 / 120.0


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
	# Tell InputRouter, or the Input Map keeps "key:F" for the tests after this one.
	Settings.changed.emit()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_signed_stick_bindings() -> void:
	var b := Binding.parse("joy_axis:left_y-")
	check_eq(b.kind, Binding.Kind.JOY_AXIS, "stick direction parses")
	check_eq(b.axis_sign, -1.0, "minus = up")
	check_eq(b.label(), "Left stick", "label has no sign")
	var ev := b.to_event(-1) as InputEventJoypadMotion
	check(ev != null and ev.axis == JOY_AXIS_LEFT_Y and ev.axis_value < 0.0, "Input Map event points up")
	check_eq(Binding.parse("joy_axis:trigger_right").axis_sign, 1.0, "no sign = +")


func test_every_action_works_on_a_controller_and_the_keyboard() -> void:
	var defaults := Settings.default_bindings()
	for action: String in defaults:
		var kbm := false
		var pad := false
		for desc: String in defaults[action]:
			var b := Binding.parse(desc)
			kbm = kbm or b.is_keyboard_mouse()
			pad = pad or b.is_joypad()
		check(pad, "%s has a controller binding" % action)
		# Aiming on keyboard is the mouse; Tab alone cycles the cameras.
		if not action.begins_with("aim_") and action != "camera_prev":
			check(kbm, "%s has a keyboard/mouse binding" % action)


func test_controls_match_the_design_doc() -> void:
	var d := Settings.default_bindings()
	check(d["spin"].has("key:Shift") and d["spin"].has("joy_axis:trigger_left"), "spin: L2 / Shift")
	check(d["camera_next"].has("key:Tab"), "camera: Tab")
	check(d["fire"].has("joy_axis:trigger_right") and d["fire"].has("mouse:1"), "fire: R2 / left click")
	check(d["pause"].has("key:Escape") and d["pause"].has("joy_button:start"), "pause: Esc / Options")
	check_near(Settings.stick_inner_deadzone, 0.1, 1e-9, "default dead zone 0.1")


func test_input_map_actions_use_our_dead_zone() -> void:
	check(InputMap.has_action(&"p1_move_forward"), "player 1 actions exist")
	check_near(InputMap.action_get_deadzone(&"p1_move_forward"), Settings.stick_inner_deadzone, 1e-6, "stick dead zone from Settings")
	check_near(InputMap.action_get_deadzone(&"p1_fire"), Settings.trigger_threshold, 1e-6, "trigger threshold")
	check_near(InputMap.action_get_deadzone(&"ui_left"), 0.5, 1e-6, "Godot's own ui_ actions use 0.5")


func test_stick_through_the_input_map_matches_the_formula() -> void:
	for r: float in [0.05, 0.3, 0.6, 0.97, 1.0]:
		_axis(JOY_AXIS_LEFT_Y, -r)
		var move := InputRouter.poll_command(0, DT).move
		var expected := StickCurves.radial(Vector2(0.0, r), Settings.stick_inner_deadzone, Settings.stick_outer_deadzone, Settings.move_curve).y
		check_near(move.y, expected, 1e-4, "stick %.2f up" % r)
		check_near(move.x, 0.0, 1e-6, "no sideways at %.2f" % r)
	check_eq(InputRouter.poll_command(0, DT).move.y > 0.99, true, "full stick = full speed")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	check_eq(InputRouter.poll_command(0, DT).move, Vector2.ZERO, "released stick stops")


func test_keyboard_drives_and_shift_spins() -> void:
	_key(KEY_W, true)
	_key(KEY_D, true)
	_key(KEY_SHIFT, true)
	var cmd := InputRouter.poll_command(0, DT)
	check_near(cmd.move.length(), 1.0, 1e-5, "diagonal is not faster than straight")
	check(cmd.move.x > 0.0 and cmd.move.y > 0.0, "W + D = forward right")
	check(cmd.spin, "Shift spins")
	_key(KEY_W, false)
	_key(KEY_D, false)
	_key(KEY_SHIFT, false)
	cmd = InputRouter.poll_command(0, DT)
	check(cmd.move == Vector2.ZERO and not cmd.spin, "all released")


func test_trigger_counts_past_the_threshold() -> void:
	var t := Settings.trigger_threshold
	_axis(JOY_AXIS_TRIGGER_RIGHT, t * 0.5)
	check(not InputRouter.poll_command(0, DT).fire, "light pull doesn't fire")
	_axis(JOY_AXIS_TRIGGER_RIGHT, minf(t + 0.2, 1.0))
	check(InputRouter.poll_command(0, DT).fire, "pull past the threshold fires")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func test_button_actions_fire_once_per_press() -> void:
	var seen: Array[String] = []
	var record := func(_slot: int, action: String) -> void: seen.append(action)
	InputRouter.action_just_pressed.connect(record)
	_key(KEY_TAB, true)
	await wait_ticks(5)
	_key(KEY_TAB, false)
	await wait_ticks(2)
	InputRouter.action_just_pressed.disconnect(record)
	check_eq(seen.count("camera_next"), 1, "one press, one camera change")


func test_old_saved_bindings_are_dropped() -> void:
	var path := "user://test_old_bindings.cfg"
	var cfg := ConfigFile.new()
	# A settings file from before Week 3: no version, move without the stick.
	cfg.set_value("bindings", "move_forward", ["key:W"])
	cfg.save(path)
	Settings.load_settings(path)
	check(Settings.bindings["move_forward"].has("joy_axis:left_y-"), "stick binding kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_input_lab_moves_the_test_robot_directly() -> void:
	var lab: Node3D = (load("res://scenes/input_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await wait_ticks(2)
	var bot := lab.get_node("TestRobot") as Node3D
	var start := bot.position
	_key(KEY_W, true)
	await wait_ticks(60)
	_key(KEY_W, false)
	var moved := bot.position - start
	var speed: float = lab.get("speed_mps")
	check_near(moved.z, -speed * 60.0 * DT, 0.05, "half a second at full speed, away from the camera")
	check_near(moved.x, 0.0, 1e-6, "no drift")
	lab.queue_free()
	await wait_ticks(2)


func _axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
