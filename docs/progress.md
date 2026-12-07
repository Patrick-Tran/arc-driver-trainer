# Progress

Current: Week 4 (physics and tank drive), not started

## Done
- Week 1: project tour, Lesson 1 (nodes, scenes, Remote scene tree).
- Week 2 (2026-12-07, built by Claude at Patrick's request): robot tuning moved
  to rules/robot_profiles/, wall friction moved into rules.tres (ASSUMPTION),
  test that the built arena matches rules.tres.
- Week 3 (2026-12-07, built by Claude at Patrick's request):
  - Input now goes through Godot's Input Map. InputRouter builds actions per
    player ("p1_fire", "p1_move_left", ...) from the text bindings in Settings.
    Sticks are read with Input.get_vector, buttons with is_action_pressed.
  - Stick directions are bindings too ("joy_axis:left_y-"), so they can be rebound.
  - Controls match docs/design.md: spin Shift/L2, camera Tab/L1/R1, dead zone 0.1.
    Boost moved to Space/L3 (not in the design doc).
  - Rumble: strength setting, buzz on a chassis power cut, test buzz in the menu.
  - Pause menu: CONTROLLER section (dead zone, rumble, Controller test button).
  - Input lab (scenes/input_lab.tscn): raw vs processed sticks, action lights,
    a test robot moved by direct velocity (no physics).
  - Saved bindings carry a version; old ones are dropped instead of breaking sticks.
  - 10 new input tests (54 total), all checks pass.

## In progress
- Checkpoints not yet answered: Week 1 (_process vs _physics_process, signals),
  Week 2 (what a Resource is), Week 3 (dead zones, and why 0.5 is wrong for aiming).
- Try the input lab with a real DualSense (only simulated input was tested).

## Next
- Week 4: RigidBody3D, forces vs setting velocity, Jolt settings, tank drive,
  chase camera. Most exists in src/robot/; the input lab's direct-velocity box
  is the "before" picture for why we use forces.
