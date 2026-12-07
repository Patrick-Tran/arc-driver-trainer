class_name FixedController
extends RefCounted
## Gives a robot the same command every tick. Used by tests and stationary targets.

var command := RobotCommand.new()


func get_command(_robot: ArcRobot, _dt: float) -> RobotCommand:
	return command
