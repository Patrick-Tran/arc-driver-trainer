class_name RulesConfig
extends Resource
## ARC Championship Season 2 rules used by the game (1v1 and Sentry Tournament).
##
## Every number lives in rules/rules.tres with an entry in `sources` naming the manual
## section (Events Manual or Robot Building Specifications, v1.0, 1 Nov 2026).
## Values marked "ASSUMPTION" are not in the manuals; README.md lists them.
## Defaults here are zero on purpose: tests fail if rules.tres leaves a value out.

const DEFAULT_PATH := "res://rules/rules.tres"
## Properties that are not rule numbers, so they need no manual section.
const NON_RULE_PROPERTIES: PackedStringArray = ["manual_edition", "sources", "infantry", "sentry"]

static var _default: RulesConfig

@export var manual_edition := ""

@export_group("Battle")
@export var battle_duration_s := 0.0
@export var countdown_s := 0.0
## Tie-break order, first decisive criterion wins.
@export var win_order := PackedStringArray()

@export_group("Arena")
@export var arena_size_mm := Vector2.ZERO
@export var start_zone_size_mm := Vector2.ZERO
## Length (along the bunker), height, thickness, mm.
@export var bunker_size_mm := Vector3.ZERO
## Bunker end points in Fig. 4-3 drawing coordinates: mm from the top-left (Red) corner, y downward.
@export var bunker_a_ends_mm := PackedVector2Array()
@export var bunker_b_ends_mm := PackedVector2Array()
## Allowed build error of Battlefield components (fraction).
@export var dimension_tolerance := 0.0
@export var wall_height_mm := 0.0
@export var wall_thickness_mm := 0.0
## Friction coefficient between wheels and floor.
@export var floor_friction := 0.0
## Friction coefficient of the perimeter walls and bunkers (robot or ball sliding along them).
@export var wall_friction := 0.0
@export var bumpy_tile_size_mm := 0.0
@export var bumpy_tile_thickness_mm := 0.0
@export var bumpy_bump_height_mm := 0.0
@export var limbo_central_clearance_mm := 0.0
@export var limbo_central_opening_mm := 0.0
@export var limbo_side_clearance_mm := 0.0
@export var limbo_side_opening_mm := 0.0
## Bar cross-section (height, depth), mm.
@export var limbo_central_bar_section_mm := Vector2.ZERO
@export var limbo_side_bar_section_mm := Vector2.ZERO

@export_group("Projectiles and damage")
@export var projectile_diameter_mm := 0.0
@export var projectile_mass_g := 0.0
## A hit only counts if the speed component normal to the plate is above this.
@export var hit_min_normal_speed_mps := 0.0
@export var damage_per_17mm_hit := 0
@export var collision_damage := 0
## Shortest time between two hits registered by one armor plate, s.
@export var armor_detect_interval_s := 0.0

@export_group("Barrel heat")
@export var heat_per_17mm_shot := 0.0
@export var heat_check_hz := 0.0
## Heat above (limit + this) locks the launcher for the rest of the game.
@export var heat_permanent_lock_margin := 0.0

@export_group("Projectile speed limit")
## Excess speed below this: tier 1 lock. Below tier 2 value: tier 2 lock. Above: rest of game.
@export var overspeed_tier1_excess_mps := 0.0
@export var overspeed_tier2_excess_mps := 0.0
@export var overspeed_tier1_lock_s := 0.0
@export var overspeed_tier2_lock_s := 0.0

@export_group("Chassis power")
@export var power_check_hz := 0.0
@export var buffer_energy_j := 0.0
@export var power_cutoff_s := 0.0
@export var supercap_max_nominal_j := 0.0
@export var supercap_max_measured_j := 0.0

@export_group("1v1 Tournament")
## HP recovered as a share of projectile damage dealt.
@export var heal_fraction_of_damage := 0.0

@export_group("Robots")
@export var infantry: RobotRules
@export var sentry: RobotRules

## Property name -> manual section. "ASSUMPTION: ..." marks values the manuals don't give.
@export var sources := {}


static func get_default() -> RulesConfig:
	if _default == null:
		_default = load(DEFAULT_PATH) as RulesConfig
	return _default


func robot(key: String) -> RobotRules:
	return sentry if key == "sentry" else infantry


## Rule properties of `res` that have no manual section in its `sources`.
static func missing_sources(res: Resource, skip: PackedStringArray) -> PackedStringArray:
	var missing := PackedStringArray()
	var src: Dictionary = res.get("sources")
	for prop_name in rule_properties(res, skip):
		if not src.has(prop_name) or str(src[prop_name]).strip_edges() == "":
			missing.append(prop_name)
	return missing


## Names of the script properties of `res` that hold rule values.
static func rule_properties(res: Resource, skip: PackedStringArray) -> PackedStringArray:
	var names := PackedStringArray()
	for p in res.get_property_list():
		var usage: int = p["usage"]
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var prop_name: String = p["name"]
		if not skip.has(prop_name):
			names.append(prop_name)
	return names
