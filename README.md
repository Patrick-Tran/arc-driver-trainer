# ARC Driver Trainer

A 3D driver-training game for the **ARC Championship Season 2** 1v1 and Sentry rules
(arc-robotics.org). Drivers get seat time without a real robot or arena; coaches will be
able to build and share custom drills ("Mario Maker for robot drivers").

Built with **Godot 4.7.2** (standard GDScript build, Jolt physics). Everything in the repo
is text (`.gd`, `.tscn`, `.tres`) so it can be reviewed in git. Shapes and colours are
placeholders; there are no DJI/RoboMaster assets.

See [DESIGN.md](DESIGN.md) for the architecture and milestone plan.

## Status

| Milestone | Contents | State |
|---|---|---|
| M1 | Robot driving in the arena, DualSense + keyboard/mouse, 4 chassis, drive modes, spin, 3 cameras, chassis power | **done** |
| M2 | Turret firing, projectiles, armor plates, HP, heat, referee HUD | next |
| M3 | AI opponents, full 1v1 match | |
| M4 | Scenario editor, save/load | |
| M5 | Built-in drills, stats, replays | |
| M6 | Split screen, settings menu, Windows export | |

## Running

1. Open Godot 4.7.2, choose **Import**, and select `project.godot` in this folder.
2. Press **F5**. You start in the Red starting zone of the 5 m x 5 m arena.

The mouse is captured for aiming; press **Esc** (or **Options**) for the pause menu, where
you can switch chassis, drive mode, power limiter and supercap, and mouse sensitivity.

### Headless checks

```powershell
powershell -ExecutionPolicy Bypass -File tools\check.ps1 -Godot "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"
```

Runs a project import, the test suite (`tests/`), and a 5-second boot of the main scene.
Use the `_console.exe` build so output reaches the terminal. You can set `$env:GODOT`
instead of passing `-Godot`. To run some tests only:
`Godot_console.exe --headless --path . --fixed-fps 120 -s res://tests/run_tests.gd -- test_power`.

## Controls (from docs/design.md)

| Action | Keyboard / mouse | DualSense |
|---|---|---|
| Drive | W A S D | Left stick |
| Aim (gimbal) | Mouse | Right stick |
| Spin chassis (hold) | Shift | L2 |
| Supercap boost (hold) | Space | L3 |
| Fire (M2) | Left mouse | R2 |
| Next camera (previous on pad) | Tab | R1 (L1) |
| Cycle drive mode | G | D-pad up |
| Reset robot to start zone | R | Create |
| Pause menu | Esc | Options (Circle closes it) |

Stick dead zone (default 0.1) and rumble strength are in the pause menu, under
CONTROLLER. **Controller test** there opens the input lab
([scenes/input_lab.tscn](scenes/input_lab.tscn)): it draws each stick's raw position
next to what the game uses, lights up each button action, and drives a test box.

InputRouter turns the bindings into Godot Input Map actions per player
(`p1_move_left`, `p1_fire`, ...), so Godot handles the dead zone and device reading.

**Drive modes:**

- **Robot-centric** (default, like real infantry): forward is where the turret points, and the chassis turns to follow the gimbal.
- **Chassis-centric:** forward is where the chassis points. On a tank this becomes arcade steering (stick X turns).
- **Field-centric:** forward is the heading you started with.

**Cameras:** first person from the gimbal (the video-link view), third-person chase, and a top-down view with the Red end at the top, as in Fig. 4-3.

Settings and bindings are saved as plain text in
`%APPDATA%\ARC Driver Trainer\settings.cfg`. Bindings use readable names such as
`fire=["mouse:1", "joy_axis:trigger_right"]`; stick directions carry a sign, such as
`"joy_axis:left_y-"` for left stick up. The in-game rebinding screen comes in M6;
until then you can edit the file directly.

## Rules

Every rule number is in [rules/rules.tres](rules/rules.tres), with the manual section it
comes from in each `sources` entry ("Events 4.1.1 Table 4-2", "Specs 2.4.3 Table 2-7",
...). The script defaults are zero on purpose, and the tests fail if a rule is missing
from the file or has no source. Highlights that drivers often get wrong:

- **Heat lock:** above the limit, the launcher stays locked and the video stays cut until heat falls all the way to **0** (Events 3.3.1.3). Above limit + 100, the launcher is locked for the rest of the game.
- **Hits:** count only if the speed component **normal to the plate** is over 12 m/s (3.3.1.1). Plates lean back 15° (Specs S106), so glancing and long-range shots can fail.
- **Power:** the referee checks power 10 times a second. Each check drains the buffer by (power - 120 W) x 0.1 s. At 0 J, the chassis is off for 5 s (3.3.1.4).
- **Sentry numbers:** these come from the Sentry Tournament (5.1.1): 120 W and 250 rounds, not the 3v3 values.

## Assumptions

The manuals do not settle these. Correct any you know better; most are one line in a
`.tres` file.

**Arena** ([rules/rules.tres](rules/rules.tres), marked `ASSUMPTION`)

- The perimeter wall is 600 mm high and 100 mm thick. Fig. 4-3 draws the wall but gives no dimensions.
- Floor friction coefficient is 0.9; walls and bunkers use 0.4.
- The dimension dots in Fig. 4-3 are read as each bunker's centre-line end points. This gives 1000 mm bunkers, matching Fig. 4-4. The real bunker's slight taper is modelled as a plain box.

**Robot build** ([rules/robot_profiles/infantry.tres](rules/robot_profiles/infantry.tres))

- Mass is 25 kg (rule limit 28 kg), with the centre of mass 0.16 m above the floor.
- The robot is a 560 mm square chassis with bumpers. The gimbal pitch axis is at 0.42 m and the camera at about 0.5 m, all inside the 600 mm cube.
- Gimbal: up to 900°/s yaw and 600°/s pitch, pitch range -20° to +30°, and overshoot under 0.2°.
- First-person view has a 60° vertical field of view (camera specs aren't given).
- Wheels use raycast spring-damper suspension (9 kN/m per wheel).

**Chassis feel** ([rules/robot_profiles/chassis/](rules/robot_profiles/chassis/))

These are tuned values, not measurements:

- **Mecanum:** strafes at 80% speed, with less side grip and higher power cost sideways.
- **Omni/X:** equal speed in all directions, low grip, easily pushed.
- **Swerve:** full grip, but modules take about 0.1 s to turn.
- **Tank:** no strafing, high side grip, and turning costs 2.5x power.

**Power** (the team-build side of 3.3.1.4)

- **Power limiter:**
  - On by default; it can be switched off in the pause menu.
  - Real robots run firmware that keeps power under the limit. This limiter spends buffer energy above 10 J, at up to 2 x (buffer - 10) W over the limit.
  - It only scales the parts of the drive request that push along the motion, so braking is never limited.
- **Supercap:**
  - Optional: 0 / 500 / 1000 / 2000 J (Specs S6 caps it at 2000 J). Default is none.
  - Boost allows 300 W of chassis power. The supercap covers everything above 116 W, so the referee-measured supply stays under the limit.
  - It recharges from spare supply power at up to 100 W.
- **During a cut-off:** the supercap cannot drive the motors either, because the chassis port is off.
- **Braking:** returns no energy.
- **Referee reading:** the referee samples the instantaneous supply power at each 10 Hz check.

**Planned for later milestones** (listed now so you can object early)

- Armor plates are 135 x 125 mm, since no manual gives the size.
- Fire rate is up to 15 shots/s (hold to fire). Muzzle speed is 24.0 ± 0.3 m/s and spread is 0.5°.
- The 2 HP collision damage applies only when a plate is hit at more than 1 m/s.
- Healing can't exceed max HP.
- Pickups are editor-only (the 1v1 rules have none).
- There is no auto-aim.

## Project layout

```
rules/        rules.tres (every rule number + manual section), RulesConfig / RobotRules
rules/robot_profiles/  infantry.tres (robot build), chassis/*.tres (drivetrain feel)
src/core/     Settings and InputRouter (autoloads), Binding, StickCurves
src/robot/    ArcRobot (body + suspension), DriveModel, PowerSystem, GimbalModel, controllers
src/arena/    ArenaBuilder (1v1 Battlefield from rules.tres)
src/camera/   CameraRig (first person, third person, top-down)
src/game/     free_drive.gd (M1 session), input_lab.gd (Week 3 controller test)
src/ui/       DriveHud, PauseMenu, Meter, StickView, UiTheme
scenes/       free_drive.tscn (main), input_lab.tscn, robot/robot.tscn
shaders/      floor_grid.gdshader
tests/        run_tests.gd + test_*.gd (headless)
tools/        check.ps1
```
