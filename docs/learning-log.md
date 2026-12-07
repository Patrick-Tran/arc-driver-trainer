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
