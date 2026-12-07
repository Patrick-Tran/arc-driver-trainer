class_name RobotRules
extends Resource
## Rule limits for one robot type (Infantry or Sentry).
## The numbers are set in rules/rules.tres. Defaults here are zero on purpose so a
## missing value shows up in tests instead of silently using a number from code.
## `sources` maps each property to the manual section it comes from.

@export var display_name := ""
@export var max_hp := 0
@export var chassis_power_limit_w := 0.0
@export var barrel_heat_limit := 0.0
@export var barrel_cooling_per_s := 0.0
@export var projectile_speed_limit_mps := 0.0
@export var projectile_allowance := 0
@export var max_mass_kg := 0.0
## Length (X), width (Y), height (Z) the powered-on robot must fit in, mm.
@export var storage_size_mm := Vector3.ZERO
## Largest size the robot may ever expand to, mm.
@export var expansion_size_mm := Vector3.ZERO
@export var armor_module_count := 0
## Acute angle between an armor plate's normal and straight up, degrees.
@export var armor_normal_from_up_deg := 0.0
@export var armor_lower_edge_max_mm := 0.0
@export var armor_lower_edge_spread_max_mm := 0.0
@export var armor_center_offset_max_mm := 0.0
## Property name -> manual section. "ASSUMPTION: ..." marks values the manuals don't give.
@export var sources := {}
