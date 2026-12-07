# ARC Driver Trainer: design

Approved 2026-11-09. This is the plan the milestones follow. README.md lists the assumptions.

## Sources

- Events Manual v1.0:
  - §3.1–3.3: robots, area, HP, heat, power, overspeed
  - §4: 1v1 Tournament
  - §5: Sentry Tournament
  - §3.2.5–3.2.6: bumpy road and limbo bars, for the editor
  - §9.6: 5-second countdown
- Robot Building Specifications v1.0:
  - §2.4.3–2.4.4: Infantry and Sentry limits
  - §3.6: armor modules
  - S6: supercapacitor energy limit
- Participant Manual: nothing that affects gameplay.

## Arena (Events Fig. 4-3 and 4-4)

- **Size and frame:** 5 m x 5 m. World origin is the arena centre, +Y up, and -Z is the top of Fig. 4-3 (the Red end).
- **Starting zones:** 1 m x 1 m. Red is top-left and Blue bottom-right.
- **Bunkers:** two, each 1000 x 170 x 422 mm, set diagonally (600 mm by 800 mm offset) and point-symmetric about the centre. Centres are (-0.80, +0.05) m and (+0.80, -0.05) m.

## Architecture

- **One command type.** Players and AI both produce a `RobotCommand` each physics tick (move, aim change, fire, spin, boost). The AI drives the same robot and referee code as a human, and replays only store commands.
- **Physics:** Jolt at 120 ticks per second; units are metres.
- **Robot body:** `ArcRobot` is a `RigidBody3D` of at most 28 kg with raycast spring-damper suspension (handles ramps and bumps).
- **Drive model** (`DriveModel`, chassis-level, not per roller), each tick:
  1. The firmware speed loop asks for a force and a turning torque.
  2. A grip ellipse caps them (forward, sideways and turning grip differ per chassis).
  3. The power limiter scales only the parts that push along the motion.
  4. Electrical power is computed and fed to the referee.

  This gives the right feel, stable physics, and real power numbers.
- **Chassis power** (`PowerSystem`):
  - The referee check follows §3.3.1.4 exactly: at 10 Hz, Z -= (Pr - 120) x 0.1. At 0 J, the chassis is off for 5 s.
  - It also models the team-built limiter and an optional supercap.
- **Gimbal** (`GimbalModel`): yaw and pitch motors with speed and acceleration limits. Yaw is held in the world frame, so the turret keeps its heading while the chassis spins.
- **Cameras** (`CameraRig`): first person from the gimbal, third-person chase, and top-down. The cameras live outside the robot so each split-screen viewport can own a rig.
- **Input** (`InputRouter`): device-aware slots (keyboard/mouse, a specific joypad, or any). Mouse uses raw counts x degrees per count, with no acceleration. Sticks use a radial dead zone, outer dead zone and power curve. Bindings are text in `user://settings.cfg`.
- **Rules** (`rules/rules.tres`): every number has a manual section. Script defaults are zero, so tests catch anything missing.

### Planned (M2–M6)

- **Projectiles:** one pooled system with no per-ball physics objects, drawn in a single batch.
  - Each tick applies gravity, drag (3.2 g, 16.8 mm), wind and spread, and checks the path swept since the last tick, so nothing tunnels through a plate.
  - Balls inherit the robot's own motion.
  - A plate registers a hit if the speed normal to it is over 12 m/s and that plate's 50 ms window has passed. Otherwise the ball bounces.
- **Referee:** HP, heat (10 Hz cooling; unlock only at 0; permanent lock above limit + 100), overspeed locks, 50% heal, the 5 s countdown, and the §4.4 win order.
- **Video link:**
  - *Latency:* a ring of N render views. Each frame only one renders, and the screen shows the one from N frames ago, so you get real delay for the cost of one render.
  - *Effects:* dropouts and the overheat video cut.
- **AI:** sight-based detection (field of view, range, line of sight, plate facing). Difficulty sets reaction time, aim error, target-lead quality and heat discipline.
  - Behaviours: stationary, strafing, bunker peeker, spin-and-shoot, rusher, kiter, and Sentry.
  - All randomness is seeded.
- **Replays:** each run saves the scenario, seed, settings and per-tick commands, plus a state snapshot every second. Physics should replay exactly on the same PC; the snapshots correct drift across machines.

## Scenario JSON (M4)

Saved to `user://scenarios/`, with an "Open folder" button for sharing.

- **Coordinates:** metres, origin at the arena centre, +y toward the Red end.
- **`rot_deg`:** a compass heading.
- **`rules`:** lists only changes from `rules.tres`.

```json
{
  "format": "arc-driver-trainer/scenario", "version": 1,
  "meta": {"id": "uuid", "name": "Bunker Peek 1", "author": "Coach", "description": "Peek, 3 shots, back to cover.", "tags": ["cover"]},
  "seed": 4127,
  "arena": {"size_m": [5, 5], "preset": "arc_1v1", "floor_friction": 1.0},
  "rules": {"time_limit_s": 90, "player": {"hp": 200, "ammo": 60, "heat": 0, "power_limit_w": 120},
            "video": {"latency_ms": 80, "dropouts_per_min": 2, "dropout_ms": 300},
            "wind": {"heading_deg": 90, "speed_mps": 1.5}, "spread_scale": 1.0},
  "spawns": [{"player": 1, "pos": [-2.0, 2.0], "rot_deg": 135}],
  "objects": [
    {"type": "limbo_bar", "pos": [0, -1.5], "rot_deg": 0, "clearance_mm": 300, "opening_mm": 1000},
    {"type": "target", "path": [[1, 1], [2, 1]], "speed_mps": 0.8, "spin_dps": 0, "loop": "pingpong"},
    {"type": "opponent", "robot": "infantry", "chassis": "omni", "behaviour": "bunker_peeker",
     "difficulty": "hard", "pos": [2.0, -2.0], "rot_deg": 315},
    {"type": "zone", "id": "goal", "pos": [2, 2], "size_m": [1, 1]}
  ],
  "win": {"objectives": [{"type": "defeat", "count": 1}],
          "constraints": [{"type": "max_heat", "value": 70}], "on_timeout": "fail"}
}
```

- **Objectives:**
  - `defeat{count}`
  - `survive{seconds}`
  - `hit_plates{count, within_s}`
  - `reach_zone{zone, no_damage}`
  - `pass_gates{in_order}`
- **Constraints** (breaking one fails the run):
  - `max_heat`
  - `no_heat_lock`
  - `no_damage`
  - `no_wall_contact`
  - `no_power_cutoff`
- **Versioning:** `version` allows later upgrades. Unknown keys are kept and flagged with a warning.

## Milestones

Each milestone is checked with `tools/check.ps1`: import, the tests, and a boot of the main scene.

| | Delivers |
|---|---|
| M1 | Real-scale arena; robot with 4 chassis; DualSense + keyboard/mouse; drive modes; spin; 3 cameras; chassis power (moved up from M2 because drive feel depends on it) |
| M2 | Gimbal firing, projectiles, plates, referee (HP, heat, overspeed, heal), referee-style HUD, rumble on hits |
| M3 | AI controller, sight-based detection, 7 behaviours including Sentry, difficulty levels, full 1v1 with countdown and tie-breaks |
| M4 | Editor (grid, 3D preview, all items, rules, win conditions), play-test, save/load, scenario browser |
| M5 | 7 built-in drills, run stats, personal bests, progress chart, replays |
| M6 | Split screen per controller, settings and rebinding UI, Windows export preset |

## Decisions taken with the user

- **Power model:** firmware limiter (on by default, can be switched off) plus an optional supercap of 0–2000 J (default none), with a boost button.
- **Firing:** hold R2 or left mouse for full auto at the robot's fire rate. A single-shot option goes in settings.
- **Files:** the manual PDFs stay out of git (`docs/*.pdf` in `.gitignore`).
