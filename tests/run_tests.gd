extends SceneTree
## Headless test runner.
##   Godot_console.exe --headless --path . --fixed-fps 120 -s res://tests/run_tests.gd
## Optional filter after "--", e.g. "-- test_power" runs only matching tests.
## Exit code 0 = all passed.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter := ""
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0:
		filter = user_args[0]
	var files := Array(DirAccess.get_files_at("res://tests")).filter(
		func(f: String) -> bool: return f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd")
	files.sort()
	var passed := 0
	var failed := 0
	for file: String in files:
		var script := load("res://tests/" + file) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: does not compile" % file)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test_id := "%s:%s" % [file.get_basename(), method_name]
			if filter != "" and not test_id.contains(filter):
				continue
			var suite: TestCase = script.new()
			suite.name = method_name
			suite.current_test = test_id
			root.add_child(suite)
			await suite.call(method_name)
			if suite.failures.is_empty():
				passed += 1
				print("  ok    %s" % test_id)
			else:
				failed += 1
				for f in suite.failures:
					printerr("  FAIL  %s  %s" % [test_id, f])
			suite.queue_free()
			await process_frame
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
