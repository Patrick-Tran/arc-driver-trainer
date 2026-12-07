extends TestCase
## Every script compiles, every scene loads, and the main scene runs.

const ROOTS: PackedStringArray = ["res://src", "res://rules", "res://scenes"]


func test_all_scripts_compile() -> void:
	for path in _files(".gd"):
		var script := load(path) as Script
		check(script != null and script.can_instantiate(), "%s compiles" % path)


func test_all_scenes_and_resources_load() -> void:
	for path in _files(".tscn"):
		var scene := load(path) as PackedScene
		check(scene != null and scene.can_instantiate(), "%s loads" % path)
	for path in _files(".tres"):
		check(load(path) != null, "%s loads" % path)


func test_robot_build_is_within_the_rules() -> void:
	var profile: RobotProfile = load("res://rules/robot_profiles/infantry.tres")
	check(profile.mass_kg <= RulesConfig.get_default().infantry.max_mass_kg, "mass within 28 kg")


func test_main_scene_runs() -> void:
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene: Node = (load(main_path) as PackedScene).instantiate()
	add_child(scene)
	await wait_ticks(240)
	var robot := scene.get_node_or_null("PlayerRobot") as ArcRobot
	check(robot != null, "player robot spawned")
	if robot != null:
		check_eq(robot.wheel_contacts, 4, "robot on the floor")
		check(robot.global_position.distance_to(ArenaBuilder.spawn_transform(RulesConfig.get_default(), 0).origin) < 0.05, "robot in the Red start zone")
	var sun := scene.get_node("Sun") as DirectionalLight3D
	check((-sun.global_basis.z).y < -0.5, "sun shines downward")
	get_tree().paused = false
	scene.queue_free()
	await wait_ticks(2)


func _files(ext: String) -> PackedStringArray:
	var out := PackedStringArray()
	for root in ROOTS:
		_collect(root, ext, out)
	return out


func _collect(dir: String, ext: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), ext, out)
