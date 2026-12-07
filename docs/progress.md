# Progress

Current: Week 3 (input and controllers), not started

## Done
- Week 1: project tour, Lesson 1 (nodes, scenes, Remote scene tree).
- Week 2 (2026-12-07, built by Claude at Patrick's request): the arena and
  rules file were already in place from M1. Closed the gaps:
  - robot tuning moved from data/ to rules/robot_profiles/ (CLAUDE.md layout)
  - wall/bunker friction 0.4 moved from arena_builder.gd into rules.tres as
    `wall_friction` (ASSUMPTION, not in the manual)
  - new test: the built arena's walls, bunkers and friction match rules.tres
  - all checks pass (44 tests)

## In progress
- Week 1 checkpoint: explain _process vs _physics_process, and what a signal is.
- Week 2 checkpoint: explain what a Resource is and why the rules live in one.
- Lesson 1 quiz (3 questions) still unanswered.

## Next
- Week 3: Input Map, dead zones, DualSense, InputRouter. Most of it exists in
  src/core/; the gap is design.md's controls (spin on Shift/L2, camera on
  Tab/L1/R1, dead zone 0.1) vs the current bindings.
