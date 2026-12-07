ARC Driver Trainer Design Doc


Scope
In:
1v1 arena (5x5 m, 2 bunkers)
Infantry robot with 4 drivetrain options
Referee System rules (HP, heat, power, launcher locks)
AI opponents and an autonomous Sentry
Level editor
Practice drills, stats and replays
2 player split screen
Windows build
Out for now: 3v3, online multiplayer, Mac/Linux. The physics doesn't need to be perfect, it just needs to feel close to our robot. The rules do need to be exact.
Tech
Godot 4.7, GDScript, Jolt physics. We went with Godot over Unity mostly because the scene and script files are plain text, so they're easy to review and merge in Git. It's also free and a small download.
Project structure
arc-driver-trainer/
  rules/          rules.tres + robot profiles
  scenes/  scripts/  ui/
  ai/             behavior trees
  scenarios/      built-in drills
  tests/          headless rule tests
  docs/           ARC manuals (gitignored)
Every rule number goes in rules/rules.tres with the manual section next to it. Robot tuning (speed, grip, turret speed, etc.) goes in a separate profile for each robot. No hardcoded numbers in gameplay code.
Robot
One RigidBody3D with a box collider (600 mm max per the specs). The drivetrain script turns stick input into a target velocity, runs it through mecanum, omni, swerve or tank kinematics, and applies force limited by grip and the 120 W power cap. Turret is a yaw node and a pitch node with the FPV camera on the pitch node. 4 armor plates.
Player input and the AI both output the same command, so the robot doesn't care who's driving.
Referee System
Runs at 10 Hz like the real one (Events Manual 3.3.1).
Hit = 20 HP. Only counts if it hits the plate faster than 12 m/s, with a 50 ms cooldown per plate
1v1: shooter heals 50% of damage dealt
Heat: +10 per shot, cools 12/s on Infantry. Over 80 locks the launcher and turns off FPV until heat is 0. Over 180 locks it for the rest of the match
Power: 60 J buffer, chassis shuts off for 5 s when it runs out
Shots over 25 m/s lock the launcher (15 s, 20 s or rest of match depending on how far over)
If time runs out, tiebreakers from section 4.4
Projectiles are simulated manually (gravity + drag) instead of as physics objects. Raycast from the old position to the new one every tick, otherwise fast shots can pass through plates. Cap at around 300 projectiles.
Controls
Move: left stick / WASD
Aim: right stick / mouse
Fire: R2 / left click
Spin: L2 / shift
Camera: L1, R1 / tab
Pause: options / esc
Field-centric and robot-centric drive modes. Default deadzone 0.1 since Godot's default of 0.5 is way too big for aiming. Sensitivity, curves and rumble are adjustable per player.
Cameras: FPV (default), chase, top-down. The HUD should look like the real client with HP, heat, buffer, ammo, timer and hit direction. Split screen is 2 viewports on the same world, with controllers assigned by device ID.
AI
Using LimboAI for behavior trees. Bots: stationary, strafe, bunker peek, spin and shoot, rush, kite, Sentry. Difficulty changes reaction time, aim error, how well it leads shots and heat management. The Sentry should only see what's in front of it, lose track behind bunkers and have some delay. Navmesh rebakes when a level loads.
Level editor
Top-down grid with 0.1 m snap and 15 degree rotation, plus a 3D preview. Place walls, bunkers, ramps, targets, bots, spawns and zones. Set the rules (time, HP, ammo, heat, power, video lag) and a win condition (kill N bots, survive X sec, hit N plates in Y sec, etc). One button switches between editing and playing.
Levels save as JSON so people can share them on Discord or GitHub:
{
  "format": 1,
  "name": "Bunker peek",
  "rules": {"time_s": 60, "hp": 200},
  "win": {"type": "defeat", "count": 1},
  "pieces": [
    {"type": "bunker", "pos": [1, 0, 1], "rot_y": 0},
    {"type": "ai_robot", "pos": [-1.5, 0, -1.5], "behavior": "peek"}
  ]
}
Stats and replays
Per run we track time, accuracy, damage dealt and taken, first hit, heat locks, power cutoffs, time in cover and distance, and save PBs for each drill. Replays record positions and events at 30 Hz. We can't just replay inputs because Godot physics isn't deterministic.
Built-in drills: driving course, target practice, heat discipline, bunker play, AI ladder, Sentry duel, full 1v1.
Testing
Headless rule tests (10 hits kills a 200 HP robot, heat 90 locks the launcher, a 150 W draw trips the power cut, tiebreak order)
Level save/load round trip
Playtest with a controller after each milestone
Compare speed, acceleration and shot drop to the real robot once we have one
Milestones
Driving: arena, robot, drivetrains, controls
Shooting: turret, projectiles, armor, ref system, HUD
AI and a full 1v1 match
Level editor
Drills, stats, replays
Split screen, settings, Windows build
Goal is to have drivers using it before the Final Assessment window (Apr 4 to May 2).
Risks
Manual updates mid season. All numbers are in one file so it's a quick change
Performance in split screen with a lot of projectiles
Open questions
Bunker dimensions: resolved. 1000 x 422 x 170 mm (Fig 4-4), positions from Fig 4-3, all in rules.tres
Armor plate size and height
Our robot specs (drivetrain, weight, speed, turret speed, launcher spread)
Video latency on the real system

