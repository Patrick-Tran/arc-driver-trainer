class_name TestCase
extends Node
## Base class for headless tests. tests/run_tests.gd runs every method named test_*,
## each on a fresh instance added to the scene tree (so tests can build scenes and wait
## for physics ticks).

var failures: PackedStringArray = []
var current_test := ""


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s: got %s, expected %s" % [message, str(actual), str(expected)])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s: got %.4f, expected %.4f +/- %.4f" % [message, actual, expected, tolerance])


## Wait for n physics ticks (run with --fixed-fps 120 so this is fast and exact).
func wait_ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
