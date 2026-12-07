class_name RobotCommand
extends RefCounted
## What a pilot (or AI) asks a robot to do during one physics tick.
## Players and AI produce the same command, so both drive identical robot code and a
## replay only has to store these.

## Translation intent, length <= 1. x = right, y = forward, in the robot's drive-mode frame.
var move := Vector2.ZERO
## Gimbal change this tick, radians. x = yaw (+ = left), y = pitch (+ = up).
var aim_delta := Vector2.ZERO
var fire := false
var spin := false
## Draw extra power from the supercapacitor (if fitted).
var boost := false


func duplicate_command() -> RobotCommand:
	var c := RobotCommand.new()
	c.move = move
	c.aim_delta = aim_delta
	c.fire = fire
	c.spin = spin
	c.boost = boost
	return c
