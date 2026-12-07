class_name PlayerController
extends RefCounted
## Feeds a robot from one local player's devices, through InputRouter.

var slot := 0


func _init(slot_index: int = 0) -> void:
	slot = slot_index


func get_command(_robot: ArcRobot, dt: float) -> RobotCommand:
	return InputRouter.poll_command(slot, dt)
