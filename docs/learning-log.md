# Learning log

## 2026-12-07 - Week 2: the arena and the rules file
- A Resource is a data object Godot can save as a .tres file. RulesConfig is a
  custom Resource, so every rule number sits in one text file with its manual
  section, and a rule change means editing one line, not hunting through code.
- Walls and bunkers are StaticBody3D nodes: a body that never moves, with a
  CollisionShape3D child (what physics sees) and a MeshInstance3D child (what
  you see). The two are separate, so they can differ.
- A PhysicsMaterial sets friction and bounce for a body. Wall friction is now
  a rule value; values the manual doesn't give are marked ASSUMPTION.
- The arena is built in code (ArenaBuilder) from rules.tres, so it shows up
  only in the Remote scene tree while the game runs, not in the editor.
- Tests build the arena without running the game and check it against the
  rules, so a typo in rules.tres or the builder fails a test.

## 2026-12-07 - Week 3: input and controllers
- The Input Map gives names to inputs ("p1_fire" = left click or R2). Code asks
  about the action, not the device, so rebinding never touches gameplay code.
- A dead zone ignores small stick movement near the centre, because sticks
  never rest at exactly zero. Godot's built-in ui_* actions use 0.5, which
  throws away half the stick travel: fine for menus, far too coarse for aiming.
  Ours is 0.1.
- Input.get_vector(left, right, down, up) reads a stick (or WASD) as one vector,
  applies a round dead zone, and stops diagonals going faster than straight.
- Each player gets their own copy of the actions, tied to one controller id.
  That's how split screen will tell two DualSenses apart.
- Direct velocity (position += velocity x delta) moves something exactly as
  told, with nothing pushing back. Week 4 replaces it with forces.
